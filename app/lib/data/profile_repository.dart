import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/rounding.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

/// A complete set of onboarding answers.
class ProfileAnswers {
  const ProfileAnswers({
    required this.goal,
    required this.birthDate,
    required this.sex,
    required this.heightCm,
    required this.weightKg,
    required this.activity,
    this.diet,
    this.trainingPlace,
    this.experience,
  });

  final GoalType goal;
  final DateTime birthDate;

  /// Null when the person would rather not say.
  final Sex? sex;
  final double heightCm;
  final double weightKg;
  final ActivityLevel activity;
  final DietType? diet;
  final TrainingPlace? trainingPlace;
  final Experience? experience;
}

/// The active goal, with the working behind its numbers when this build knows
/// the goal's formula version, when they were worked out, and [all] the
/// goals there have been, for the targets of any day (services/day_targets).
typedef ExplainedGoal = ({
  GoalRow goal,
  Targets? targets,
  DateTime workedOut,
  List<GoalRow> all,
});

/// The profile, the weigh-ins and the goals, on this phone.
class ProfileRepository {
  ProfileRepository(this._db);

  final AppDatabase _db;
  static const _uuid = Uuid();

  Future<bool> hasProfile() async => await profile() != null;

  Future<ProfileRow?> profile() => _profileQuery().getSingleOrNull();

  Future<GoalRow?> activeGoal() => _activeGoalQuery().getSingleOrNull();

  /// The most recent weigh-in.
  Future<WeightLogRow?> latestWeight() =>
      (_db.select(_db.weightLogs)
            ..where((w) => w.deletedAt.isNull())
            ..orderBy([(w) => OrderingTerm.desc(w.day)])
            ..limit(1))
          .getSingleOrNull();

  /// The active goal and how its numbers were reached, kept up to date.
  Stream<ExplainedGoal?> watchExplainedGoal() =>
      (_db.select(
        _db.goals,
      )..where((g) => g.deletedAt.isNull())).watch().asyncMap((all) async {
        final goal = all.where((g) => g.endedAt == null).firstOrNull;
        if (goal == null) return null;
        final profile = await this.profile();
        if (profile == null) return null;
        final workedOut = workedOutAt(goal, all);
        return (
          goal: goal,
          targets: explain(profile, goal, workedOut: workedOut),
          workedOut: workedOut,
          all: all,
        );
      });

  /// Works the goal's numbers out again, the way they were reached: with
  /// its own formula version, weight and goal type, and the age on the day
  /// they were [workedOut], which is the day it started unless weekend flex
  /// was turned on or off since. Null when the goal came from a newer app
  /// build whose formula this phone doesn't know yet.
  Targets? explain(ProfileRow profile, GoalRow goal, {DateTime? workedOut}) {
    final day = (workedOut ?? goal.startedAt).toLocal();
    return calculateTargetsForVersion(
      goal.formulaVersion,
      TargetInputs(
        age: ageOn(profile.birthDate, DateTime(day.year, day.month, day.day)),
        sex: profile.sex,
        heightCm: profile.heightCm,
        weightKg: goal.basisWeightKg,
        activity: profile.activityLevel,
        goal: goal.goalType,
      ),
    );
  }

  /// [explain] for a goal that has ended. The details may have changed since
  /// then, so it's null unless they still come to the goal's own numbers.
  Targets? explainPast(ProfileRow profile, GoalRow goal, List<GoalRow> all) {
    final targets = explain(profile, goal, workedOut: workedOutAt(goal, all));
    return targets != null &&
            _whole(targets.caloriesKcal) == goal.caloriesKcal &&
            _whole(targets.proteinG) == goal.proteinG &&
            targets.steps == goal.steps
        ? targets
        : null;
  }

  /// Saves what onboarding collected, all at once: the profile, today's
  /// weight and new targets. Editing the details saves through here too;
  /// when the targets come out different, the old goal ends and stays.
  ///
  /// Not [weighed], the weight is only the last one known, to work the
  /// targets out from. It isn't one for today: a day with a weigh-in nobody
  /// made would sit in their progress, and count for the streak.
  ///
  /// Diet and training left empty weren't asked or were skipped, so what's
  /// saved of them stays, unless no diet is what they picked ([dietPicked]).
  Future<GoalRow> saveProfile(
    ProfileAnswers answers, {
    bool weighed = true,
    bool dietPicked = false,
  }) => _db.transaction(() async {
    final now = clock.now();
    final today = DateTime(now.year, now.month, now.day);
    // Stored to 1 decimal place, as the server's numeric(4, 1) holds them.
    final heightCm = roundHalfEven(answers.heightCm, 1);
    final weightKg = roundHalfEven(answers.weightKg, 1);

    final existing = await profile();
    final profileRow = ProfilesCompanion(
      birthDate: Value(answers.birthDate),
      sex: Value(answers.sex),
      heightCm: Value(heightCm),
      activityLevel: Value(answers.activity),
      dietType: dietPicked
          ? Value(answers.diet)
          : Value.absentIfNull(answers.diet),
      trainingPlace: Value.absentIfNull(answers.trainingPlace),
      experience: Value.absentIfNull(answers.experience),
      updatedAt: Value(now),
      dirty: const Value(true),
    );
    if (existing == null) {
      await _db
          .into(_db.profiles)
          .insert(profileRow.copyWith(createdAt: Value(now)));
    } else {
      await _db.update(_db.profiles).write(profileRow);
    }

    if (weighed) await _saveWeight(today, weightKg, now);

    final targets = calculateTargets(
      TargetInputs(
        age: ageOn(answers.birthDate, today),
        sex: answers.sex,
        heightCm: heightCm,
        weightKg: weightKg,
        activity: answers.activity,
        goal: answers.goal,
      ),
    );
    final active = await activeGoal();
    // Weekend flex stays on, with the room the new targets leave it.
    final weekdayCut = active?.weekdayCutKcal == null ? null : _roomIn(targets);
    final newGoal = GoalsCompanion.insert(
      id: _uuid.v7(),
      goalType: answers.goal,
      basisWeightKg: weightKg,
      caloriesKcal: _whole(targets.caloriesKcal),
      proteinG: _whole(targets.proteinG),
      carbsG: _whole(targets.carbsG),
      fatG: _whole(targets.fatG),
      waterMl: _whole(targets.waterL * 1000),
      steps: targets.steps,
      formulaVersion: targets.version,
      weekdayCutKcal: Value(weekdayCut),
      startedAt: now,
      createdAt: now,
      updatedAt: now,
    );
    if (active != null) {
      if (_sameTargets(active, newGoal)) return active;
      await _end(active, now);
    }
    await _db.into(_db.goals).insert(newGoal);
    return (await activeGoal())!;
  });

  /// Turns weekend flex on or off, from today on. A goal from an earlier day
  /// ends, and one with the same numbers takes over: past days keep the
  /// target they had. Without room above the safe minimum it stays off.
  Future<void> setWeekendFlex({required bool on}) => _db.transaction(() async {
    final active = await activeGoal();
    final profile = await this.profile();
    if (active == null || profile == null) return;
    if (on == (active.weekdayCutKcal != null)) return;
    final cut = on
        ? weekdayRoomKcal(
            caloriesKcal: active.caloriesKcal,
            carbsG: active.carbsG,
            floorKcal: calorieFloorKcal(profile.sex),
          )
        : null;
    if (cut == 0) return;
    final now = clock.now();
    // A goal that started today isn't any past day's yet.
    if (!active.startedAt.isBefore(DateTime(now.year, now.month, now.day))) {
      await (_db.update(_db.goals)..where((g) => g.id.equals(active.id))).write(
        GoalsCompanion(
          weekdayCutKcal: Value(cut),
          updatedAt: Value(now),
          dirty: const Value(true),
        ),
      );
      return;
    }
    await _end(active, now);
    await _db
        .into(_db.goals)
        .insert(
          active.copyWith(
            id: _uuid.v7(),
            weekdayCutKcal: Value(cut),
            startedAt: now,
            createdAt: now,
            updatedAt: now,
            dirty: true,
          ),
        );
  });

  /// Ends the active goal, which stays as history.
  Future<void> _end(GoalRow active, DateTime now) async {
    final endedAt = now.isBefore(active.startedAt) ? active.startedAt : now;
    await (_db.update(_db.goals)..where((g) => g.id.equals(active.id))).write(
      GoalsCompanion(
        endedAt: Value(endedAt),
        updatedAt: Value(endedAt),
        dirty: const Value(true),
      ),
    );
  }

  /// Where and how often to train, and for how long it's been. Targets
  /// don't change with training, so the goal stays as it is. A different
  /// setup is a new plan from Josh, so the person's own changes to the old
  /// one go.
  Future<void> saveTraining({
    required TrainingPlace place,
    required int days,
    required Experience? experience,
  }) async {
    final before = await (_db.select(_db.profiles)).getSingleOrNull();
    final same =
        before != null &&
        before.trainingPlace == place &&
        before.trainingDays == days.clamp(3, 6) &&
        before.experience == experience;
    await _db
        .update(_db.profiles)
        .write(
          ProfilesCompanion(
            trainingPlace: Value(place),
            trainingDays: Value(days.clamp(3, 6)),
            experience: Value(experience),
            routine: same ? const Value.absent() : const Value(null),
            updatedAt: Value(clock.now()),
            dirty: const Value(true),
          ),
        );
  }

  /// The person's own changes to the plan's workouts, as JSON text, or
  /// null for Josh's plan as it is.
  Future<void> saveRoutine(Routine? routine) async {
    await _db
        .update(_db.profiles)
        .write(
          ProfilesCompanion(
            routine: Value(routine?.toJson()),
            updatedAt: Value(clock.now()),
            dirty: const Value(true),
          ),
        );
  }

  /// One weigh-in a day: a second one today replaces the first.
  Future<void> _saveWeight(
    DateTime today,
    double weightKg,
    DateTime now,
  ) async {
    final todays =
        await (_db.select(_db.weightLogs)
              ..where((w) => w.day.equalsValue(today) & w.deletedAt.isNull()))
            .getSingleOrNull();
    if (todays == null) {
      await _db
          .into(_db.weightLogs)
          .insert(
            WeightLogsCompanion.insert(
              id: _uuid.v7(),
              day: today,
              weightKg: weightKg,
              createdAt: now,
              updatedAt: now,
            ),
          );
    } else if (todays.weightKg != weightKg) {
      await (_db.update(
        _db.weightLogs,
      )..where((w) => w.id.equals(todays.id))).write(
        WeightLogsCompanion(
          weightKg: Value(weightKg),
          updatedAt: Value(now),
          dirty: const Value(true),
        ),
      );
    }
  }

  SimpleSelectStatement<$ProfilesTable, ProfileRow> _profileQuery() =>
      _db.select(_db.profiles)..where((p) => p.deletedAt.isNull());

  SimpleSelectStatement<$GoalsTable, GoalRow> _activeGoalQuery() =>
      _db.select(_db.goals)
        ..where((g) => g.endedAt.isNull() & g.deletedAt.isNull());
}

/// What weekend flex can take off a weekday of [targets].
int _roomIn(Targets targets) => weekdayRoomKcal(
  caloriesKcal: _whole(targets.caloriesKcal),
  carbsG: _whole(targets.carbsG),
  floorKcal: targets.floorKcal,
);

int _whole(double x) => roundHalfEven(x, 0).toInt();

bool _sameTargets(GoalRow active, GoalsCompanion next) =>
    active.goalType == next.goalType.value &&
    active.basisWeightKg == next.basisWeightKg.value &&
    active.caloriesKcal == next.caloriesKcal.value &&
    active.proteinG == next.proteinG.value &&
    active.carbsG == next.carbsG.value &&
    active.fatG == next.fatG.value &&
    active.waterMl == next.waterMl.value &&
    active.steps == next.steps.value &&
    active.formulaVersion == next.formulaVersion.value &&
    active.weekdayCutKcal == next.weekdayCutKcal.value;
