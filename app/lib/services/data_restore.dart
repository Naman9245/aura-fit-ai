import 'dart:convert';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/db/converters.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart';
import 'package:drift/isolate.dart' show DriftRemoteException;
import 'package:drift/native.dart' show SqliteException;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

/// The file isn't an AURA FIT AI export.
class NotABackupException implements Exception {
  const NotABackupException();
}

/// The file holds more than any diary could.
class BackupTooBigException implements Exception {
  const BackupTooBigException();
}

/// What a backup is made of.
enum RestoreKind {
  profile('your details', 'your details'),
  meal('meal', 'meals'),
  weighIn('weigh-in', 'weigh-ins'),
  workout('workout', 'workouts'),
  savedMeal('saved meal', 'saved meals'),

  /// Goals, water and steps.
  other('other entry', 'other entries');

  const RestoreKind(this.one, this.many);

  final String one;
  final String many;
}

/// What became of one thing in the file.
enum RestoreOutcome {
  added,

  /// The very same one is on this phone.
  alreadyHere,

  /// It was here, and was removed on this phone. It stays removed.
  removedHere,

  /// This phone has its own in that place: a weigh-in or steps for the day,
  /// or an active goal.
  clash,

  /// It holds a choice this version of the app doesn't know.
  newer,

  /// What the file says of it makes no sense, like a set with no exercise.
  damaged,
}

/// What a restore did with everything in the file.
@immutable
class RestoreReport {
  const RestoreReport(this._counts);

  final Map<(RestoreOutcome, RestoreKind), int> _counts;

  int count(RestoreOutcome outcome, [RestoreKind? kind]) =>
      _counts.entries.fold(
        0,
        (sum, entry) =>
            entry.key.$1 == outcome && (kind == null || entry.key.$2 == kind)
            ? sum + entry.value
            : sum,
      );

  int get meals => count(RestoreOutcome.added, RestoreKind.meal);
  int get weighIns => count(RestoreOutcome.added, RestoreKind.weighIn);
  int get workouts => count(RestoreOutcome.added, RestoreKind.workout);
  int get savedMeals => count(RestoreOutcome.added, RestoreKind.savedMeal);

  /// The profile came from the backup: there wasn't one here.
  bool get profile => count(RestoreOutcome.added, RestoreKind.profile) > 0;

  /// Everything that wasn't on this phone and is now.
  int get added => count(RestoreOutcome.added);

  /// Everything the file has that could have come back and didn't.
  int get leftOut =>
      count(RestoreOutcome.newer) + count(RestoreOutcome.damaged);

  String get title => switch ((added > 0, leftOut > 0)) {
    (true, false) => 'Restored',
    (true, true) => 'Partly restored',
    (false, true) => 'Nothing added',
    (false, false) => 'Already here',
  };

  /// "Added 412 meals, 30 weigh-ins and 6 workouts." Then a sentence for
  /// everything that wasn't, by why.
  String get summary {
    String entries(int n) => n == 1 ? '1 entry' : '$n entries';
    final here = count(RestoreOutcome.alreadyHere);
    final removed = count(RestoreOutcome.removedHere);
    final clash = count(RestoreOutcome.clash);
    final damaged = count(RestoreOutcome.damaged);
    final newer = count(RestoreOutcome.newer);
    return [
      added == 0
          ? 'Nothing new to add.'
          : 'Added ${_of(RestoreOutcome.added)}.',
      if (here > 0)
        '${entries(here)} ${here == 1 ? 'was' : 'were'} already on this phone.',
      if (removed > 0)
        '${entries(removed)} you removed on this phone '
            '${removed == 1 ? 'stays' : 'stay'} removed.',
      if (clash > 0)
        '${entries(clash)} ${clash == 1 ? 'was' : 'were'} left out because '
            'this phone has its own for that day or goal.',
      if (newer > 0)
        '${_of(RestoreOutcome.newer)} came from a newer version of the app '
            'and ${newer == 1 ? 'was' : 'were'} left out. Update the app, '
            'then restore again.',
      if (damaged > 0)
        '${_of(RestoreOutcome.damaged)} in the file '
            '${damaged == 1 ? 'is damaged, so it was' : 'are damaged, so they were'} '
            'left out.',
    ].map((line) => line[0].toUpperCase() + line.substring(1)).join(' ');
  }

  /// "5 meals and 1 workout"
  String _of(RestoreOutcome outcome) {
    final parts = [
      for (final kind in RestoreKind.values)
        if (count(outcome, kind) case final n when n > 0)
          kind == RestoreKind.profile
              ? kind.one
              : '$n ${n == 1 ? kind.one : kind.many}',
    ];
    return parts.length < 2
        ? parts.join()
        : '${parts.take(parts.length - 1).join(', ')} and ${parts.last}';
  }
}

/// A choice in the file that this version of the app doesn't have.
class _MadeByNewerApp implements Exception {
  const _MadeByNewerApp();
}

/// Puts an AURA FIT AI export (the JSON from "Export my data") back on this
/// phone. It only adds: nothing here is replaced, so restoring the same file
/// twice adds nothing the second time. What clashes with this phone is
/// skipped: a second weigh-in on a day, a second active goal, or steps for
/// a day that has them. Everything added is marked to go to the account.
///
/// A row that can't be read is left out and counted ([RestoreOutcome]). When
/// the phone itself can't write, say because it's full, the restore stops,
/// throws, and leaves the diary as it was.
class DataRestorer {
  const DataRestorer(this._db);

  final AppDatabase _db;
  static const _dates = DateConverter();

  /// The most rows a file may hold: thirty years of a very full diary.
  static const maxRows = 250000;

  Future<RestoreReport> restore(String text) async {
    final Map<String, Object?> json;
    try {
      json = jsonDecode(text) as Map<String, Object?>;
    } on Object {
      throw const NotABackupException();
    }
    if (json['app'] != 'AURA FIT AI') throw const NotABackupException();
    final size = json.values.fold(
      0,
      (sum, rows) => sum + (rows is List<Object?> ? rows.length : 0),
    );
    if (size > maxRows) throw const BackupTooBigException();
    final at = switch (json['exported_at']) {
      final String text => DateTime.tryParse(text),
      _ => null,
    };
    final exportedAt = at ?? clock.now().toUtc();

    final counts = <(RestoreOutcome, RestoreKind), int>{};
    void tally(RestoreKind kind, RestoreOutcome outcome) =>
        counts.update((outcome, kind), (n) => n + 1, ifAbsent: () => 1);

    /// Puts each row of [key] back with [put], one at a time, so one that
    /// can't be read is left out, not the whole file.
    Future<void> each(
      String key,
      RestoreKind kind,
      Future<RestoreOutcome> Function(Map<String, Object?> row) put,
    ) async {
      final rows = switch (json[key]) {
        null => const <Object?>[],
        final List<Object?> rows => rows,
        final other => [other],
      };
      for (final row in rows) {
        tally(
          kind,
          row is Map<String, Object?>
              ? await _outcomeOf(() => put(row))
              : RestoreOutcome.damaged,
        );
      }
    }

    // All of it or, if the phone can't write, nothing.
    await _db.transaction(() async {
      // The profile: kept as it is here; a missing one comes from the
      // backup, and so do training choices this phone doesn't have yet.
      final profile = json['profile'];
      if (profile is Map<String, Object?>) {
        final outcome = await _outcomeOf(
          () => _putProfile(profile, exportedAt),
        );
        // It says something only when it's more than the plan already here.
        if (outcome != RestoreOutcome.alreadyHere) {
          tally(RestoreKind.profile, outcome);
        }
      }

      // Goals: the history comes back. The backup's active goal comes back
      // as ended when this phone has its own, from when that one started.
      final activeHere =
          await (_db.select(_db.goals)
                ..where((g) => g.endedAt.isNull() & g.deletedAt.isNull()))
              .getSingleOrNull();
      await each('goals', RestoreKind.other, (g) async {
        final id = g['id']! as String;
        if (await _known(_db.goals, id) case final known?) return known;
        final startedAt = DateTime.parse(g['started_at']! as String);
        var endedAt = _time(g['ended_at']);
        if (endedAt == null && activeHere != null) {
          if (!startedAt.isBefore(activeHere.startedAt)) {
            return RestoreOutcome.clash;
          }
          endedAt = activeHere.startedAt;
        }
        await _db
            .into(_db.goals)
            .insert(
              GoalsCompanion.insert(
                id: id,
                goalType: _one(GoalType.values, g['goal_type']),
                targetWeightKg: Value(_real(g['target_weight_kg'])),
                basisWeightKg: _real(g['basis_weight_kg'])!,
                caloriesKcal: g['calories_kcal']! as int,
                proteinG: g['protein_g']! as int,
                carbsG: g['carbs_g']! as int,
                fatG: g['fat_g']! as int,
                waterMl: g['water_ml']! as int,
                steps: g['steps']! as int,
                formulaVersion: g['formula_version']! as String,
                // Exports from before weekend flex don't have it: off.
                weekdayCutKcal: Value(g['weekday_cut_kcal'] as int?),
                startedAt: startedAt,
                endedAt: Value(endedAt),
                createdAt: exportedAt,
                updatedAt: exportedAt,
              ),
            );
        return RestoreOutcome.added;
      });

      // Weigh-ins: one a day, so a day this phone already has stays.
      await each('weight_logs', RestoreKind.weighIn, (w) async {
        final id = w['id']! as String;
        final day = _day(w['day'])!;
        if (await _known(_db.weightLogs, id) case final known?) return known;
        if (await _liveOn(_db.weightLogs, day)) return RestoreOutcome.clash;
        await _db
            .into(_db.weightLogs)
            .insert(
              WeightLogsCompanion.insert(
                id: id,
                day: day,
                weightKg: _real(w['weight_kg'])!,
                createdAt: exportedAt,
                updatedAt: exportedAt,
              ),
            );
        return RestoreOutcome.added;
      });

      await each('meal_entries', RestoreKind.meal, (m) async {
        final id = m['id']! as String;
        if (await _known(_db.mealEntries, id) case final known?) return known;
        await _db
            .into(_db.mealEntries)
            .insert(
              MealEntriesCompanion.insert(
                id: id,
                foodId: Value(m['food_id'] as String?),
                name: m['name']! as String,
                meal: _one(Meal.values, m['meal']),
                day: _day(m['day'])!,
                portionUnit: Value(m['portion_unit'] as String?),
                portionCount: Value(_real(m['portion_count'])),
                oilLevel: Value(_option(OilLevel.values, m['oil_level'])),
                grams: _real(m['grams'])!,
                kcal: _real(m['kcal'])!,
                proteinG: _real(m['protein_g'])!,
                carbsG: _real(m['carbs_g'])!,
                fatG: _real(m['fat_g'])!,
                eatenAt: DateTime.parse(m['eaten_at']! as String),
                source: _one(EntrySource.values, m['source']),
                createdAt: exportedAt,
                updatedAt: exportedAt,
              ),
            );
        return RestoreOutcome.added;
      });

      await each('saved_meals', RestoreKind.savedMeal, (sm) async {
        final id = sm['id']! as String;
        if (await _known(_db.savedMeals, id) case final known?) return known;
        final items = (sm['items'] as List<Object?>? ?? const [])
            .cast<Map<String, Object?>>();
        // A saved meal comes back whole, with its items, or not at all.
        await _db.transaction(() async {
          await _db
              .into(_db.savedMeals)
              .insert(
                SavedMealsCompanion.insert(
                  id: id,
                  name: sm['name']! as String,
                  createdAt: exportedAt,
                  updatedAt: exportedAt,
                ),
              );
          for (final (order, item) in items.indexed) {
            await _db
                .into(_db.savedMealItems)
                .insert(
                  SavedMealItemsCompanion.insert(
                    id: item['id']! as String,
                    savedMealId: id,
                    foodId: Value(item['food_id'] as String?),
                    name: item['name']! as String,
                    portionUnit: Value(item['portion_unit'] as String?),
                    portionCount: Value(_real(item['portion_count'])),
                    oilLevel: Value(
                      _option(OilLevel.values, item['oil_level']),
                    ),
                    grams: _real(item['grams'])!,
                    kcal: _real(item['kcal'])!,
                    proteinG: _real(item['protein_g'])!,
                    carbsG: _real(item['carbs_g'])!,
                    fatG: _real(item['fat_g'])!,
                    sortOrder: Value(order),
                    createdAt: exportedAt,
                    updatedAt: exportedAt,
                  ),
                );
          }
        });
        return RestoreOutcome.added;
      });

      // Water and steps. A day's steps are worked out from all its readings,
      // so for a day this phone already had some, the backup's stay out.
      final hadSteps = <DateTime, bool>{};
      await each('health_samples', RestoreKind.other, (h) async {
        final id = h['id']! as String;
        final day = _day(h['day'])!;
        final metric = _one(HealthMetric.values, h['metric']);
        // Looked at before anything goes in, whatever becomes of this one.
        final clash =
            metric == HealthMetric.steps &&
            (hadSteps[day] ??= await _stepsOn(day));
        if (await _known(_db.healthSamples, id) case final known?) return known;
        if (clash) return RestoreOutcome.clash;
        await _db
            .into(_db.healthSamples)
            .insert(
              HealthSamplesCompanion.insert(
                id: id,
                metric: metric,
                day: day,
                value: _real(h['value'])!,
                startedAt: Value(_time(h['started_at'])),
                measuredAt: DateTime.parse(h['measured_at']! as String),
                source: _one(SampleSource.values, h['source']),
                createdAt: exportedAt,
                updatedAt: exportedAt,
              ),
            );
        return RestoreOutcome.added;
      });

      await each('workouts', RestoreKind.workout, (w) async {
        final startedAt = DateTime.parse(w['started_at']! as String);
        final sets = _sets(w['sets']);
        if (sets == null) return RestoreOutcome.damaged;
        // Exports before workouts carried an id: one made from when it
        // started, the same every time, so restoring twice adds it once.
        final id =
            w['id'] as String? ??
            const Uuid().v5(Namespace.url.value, 'aurafit:workout:$startedAt');
        if (await _known(_db.workoutSessions, id) case final known?) {
          return known;
        }
        await _db
            .into(_db.workoutSessions)
            .insert(
              WorkoutSessionsCompanion.insert(
                id: id,
                day: _day(w['day'])!,
                workoutKey: w['workout']! as String,
                title: w['title']! as String,
                sets: Value(jsonEncode(w['sets'] ?? const [])),
                // The sets themselves say it best, when they're there.
                setsDone: sets.isEmpty
                    ? w['sets_done']! as int
                    : sets.where((s) => s.done).length,
                setsPlanned: sets.isEmpty
                    ? w['sets_planned']! as int
                    : sets.length,
                durationMin: Value(w['duration_min'] as int?),
                startedAt: startedAt,
                finishedAt: Value(_time(w['finished_at'])),
                createdAt: exportedAt,
                updatedAt: exportedAt,
              ),
            );
        return RestoreOutcome.added;
      });
    });

    return RestoreReport(counts);
  }

  /// Runs [put], turning what's wrong with the row itself into its outcome.
  /// Anything else, like a phone with no space left, goes on up and undoes
  /// the restore.
  static Future<RestoreOutcome> _outcomeOf(
    Future<RestoreOutcome> Function() put,
  ) async {
    try {
      return await put();
    } on _MadeByNewerApp {
      return RestoreOutcome.newer;
    } on TypeError {
      return RestoreOutcome.damaged;
    } on FormatException {
      return RestoreOutcome.damaged;
    } on InvalidDataException {
      return RestoreOutcome.damaged;
    } on Exception catch (error) {
      if (!_brokeARule(error)) rethrow;
      return RestoreOutcome.damaged;
    }
  }

  /// Whether the database turned a row down for what's in it (a CHECK, a
  /// missing value), rather than failing to write.
  static bool _brokeARule(Object? error) => switch (error) {
    // SQLITE_CONSTRAINT, whichever one it was.
    SqliteException(:final resultCode) => resultCode == 19,
    // The app's database runs beside the screens, and says so this way.
    DriftRemoteException(:final remoteCause) => _brokeARule(remoteCause),
    _ => false,
  };

  Future<RestoreOutcome> _putProfile(
    Map<String, Object?> backup,
    DateTime exportedAt,
  ) async {
    final here = await _db.select(_db.profiles).getSingleOrNull();
    if (here == null) {
      await _db.into(_db.profiles).insert(_profile(backup, exportedAt));
      return RestoreOutcome.added;
    }
    final place = here.trainingPlace == null
        ? _option(TrainingPlace.values, backup['training_place'])
        : null;
    final experience = here.experience == null
        ? _option(Experience.values, backup['experience'])
        : null;
    final days = here.trainingDays == null
        ? backup['training_days'] as int?
        : null;
    final routine = here.routine == null ? backup['routine'] as String? : null;
    final fills = [place, experience, days, routine].any((it) => it != null);
    if (fills) {
      await _db
          .update(_db.profiles)
          .write(
            ProfilesCompanion(
              trainingPlace: Value.absentIfNull(place),
              experience: Value.absentIfNull(experience),
              trainingDays: Value.absentIfNull(days),
              routine: Value.absentIfNull(routine),
              updatedAt: Value(clock.now()),
              dirty: const Value(true),
            ),
          );
    }
    return RestoreOutcome.alreadyHere;
  }

  /// The sets of a workout in the file, or null when any of them is broken:
  /// without it, the workout would say something that didn't happen.
  static List<LoggedSet>? _sets(Object? value) {
    if (value == null) return const [];
    if (value is! List<Object?> || value.length > LoggedSet.most) return null;
    final sets = [for (final item in value) ?LoggedSet.tryParse(item)];
    return sets.length == value.length ? sets : null;
  }

  ProfilesCompanion _profile(Map<String, Object?> p, DateTime exportedAt) =>
      ProfilesCompanion.insert(
        birthDate: _day(p['birth_date'])!,
        sex: Value(_option(Sex.values, p['sex'])),
        heightCm: _real(p['height_cm'])!,
        activityLevel: _one(ActivityLevel.values, p['activity_level']),
        dietType: Value(_option(DietType.values, p['diet_type'])),
        trainingPlace: Value(
          _option(TrainingPlace.values, p['training_place']),
        ),
        experience: Value(_option(Experience.values, p['experience'])),
        trainingDays: Value(p['training_days'] as int?),
        routine: Value(p['routine'] as String?),
        createdAt: _time(p['created_at']) ?? exportedAt,
        updatedAt: exportedAt,
      );

  /// What this phone already knows of the row with [id], or null when it's
  /// new to it.
  Future<RestoreOutcome?> _known(
    TableInfo<Table, Object?> table,
    String id,
  ) async {
    final idColumn = table.columnsByName['id']! as GeneratedColumn<String>;
    final deleted =
        table.columnsByName['deleted_at']! as GeneratedColumn<DateTime>;
    final found =
        await (_db.selectOnly(table)
              ..addColumns([idColumn, deleted])
              ..where(idColumn.equals(id)))
            .getSingleOrNull();
    if (found == null) return null;
    return found.read(deleted) == null
        ? RestoreOutcome.alreadyHere
        : RestoreOutcome.removedHere;
  }

  Future<bool> _liveOn(TableInfo<Table, Object?> table, DateTime day) async {
    final dayColumn = table.columnsByName['day']! as GeneratedColumn<String>;
    final deleted =
        table.columnsByName['deleted_at']! as GeneratedColumn<DateTime>;
    final found =
        await (_db.selectOnly(table)
              ..addColumns([dayColumn])
              ..where(dayColumn.equals(_dates.toSql(day)) & deleted.isNull())
              ..limit(1))
            .getSingleOrNull();
    return found != null;
  }

  Future<bool> _stepsOn(DateTime day) async {
    final found =
        await (_db.select(_db.healthSamples)
              ..where(
                (s) =>
                    s.day.equalsValue(day) &
                    s.metric.equalsValue(HealthMetric.steps) &
                    s.deletedAt.isNull(),
              )
              ..limit(1))
            .getSingleOrNull();
    return found != null;
  }

  static T? _option<T extends StoredOption>(List<T> values, Object? storage) {
    if (storage == null) return null;
    final text = storage as String;
    for (final value in values) {
      if (value.storage == text) return value;
    }
    throw const _MadeByNewerApp();
  }

  static T _one<T extends StoredOption>(List<T> values, Object? storage) =>
      _option(values, storage)!;

  static double? _real(Object? value) => (value as num?)?.toDouble();

  static final _dayShape = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  static DateTime? _day(Object? value) {
    if (value == null) return null;
    final text = value as String;
    if (!_dayShape.hasMatch(text)) throw FormatException('Not a day', text);
    return _dates.fromSql(text);
  }

  static DateTime? _time(Object? value) =>
      value == null ? null : DateTime.parse(value as String);
}

final dataRestorerProvider = Provider<DataRestorer>(
  (ref) => DataRestorer(ref.watch(appDatabaseProvider)),
);

/// Picks a file with the phone's own file picker and reads it as text.
abstract interface class FilePicking {
  /// The text of the picked file, or null when none was picked.
  Future<String?> pickText();
}

class PhoneFilePicking implements FilePicking {
  const PhoneFilePicking();

  static const _channel = MethodChannel('com.naman9245.aurafit/files');

  @override
  Future<String?> pickText() async {
    final file = await _channel.invokeMethod<Uint8List>('pickFile');
    // Bytes that aren't text make a file that isn't a backup, not an error.
    return file == null ? null : utf8.decode(file, allowMalformed: true);
  }
}

final filePickingProvider = Provider<FilePicking>(
  (ref) => const PhoneFilePicking(),
);
