import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/sync/sync_engine.dart';
import 'package:aurafit/data/sync/sync_remote.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/account_plan.dart';
import '../helpers/fake_sync_remote.dart';

// A plan made on this phone meets the one its account already has.

void main() {
  final now = DateTime(2026, 11, 22, 9);
  final lastMonth = now.subtract(const Duration(days: 30));
  late AppDatabase db;
  late FakeSyncRemote remote;

  setUp(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    db = AppDatabase(NativeDatabase.memory());
    remote = FakeSyncRemote();
  });
  tearDown(() => db.close());

  Future<void> at(DateTime time, Future<void> Function() body) =>
      withClock(Clock.fixed(time), body);

  /// A new plan, made without the training questions, which aren't asked.
  Future<void> planHere({DietType? diet}) => ProfileRepository(db).saveProfile(
    ProfileAnswers(
      goal: GoalType.loseFat,
      birthDate: DateTime(1996, 5, 10),
      sex: Sex.female,
      heightCm: 157,
      weightKg: 60,
      activity: ActivityLevel.sedentary,
      diet: diet,
    ),
  );

  Future<void> sync({DateTime? time}) => SyncEngine(
    db,
    remote,
    clock: () => time ?? now,
  ).sync('account-1', agreed: true);

  Future<ProfileRow> here() => db.select(db.profiles).getSingle();
  Map<String, Object?> there() => remote.rows('profiles')['me']!;

  test(
    'the account’s training stays, and so does what was answered here',
    () async {
      putAccountPlan(remote, made: lastMonth);
      await at(now, () => planHere(diet: DietType.veg));
      await sync();

      final profile = await here();
      expect(profile.trainingPlace, TrainingPlace.gym);
      expect(profile.trainingDays, 4);
      expect(profile.experience, Experience.intermediate);
      expect(profile.routine, accountRoutine);
      expect(profile.dietType, DietType.veg);
      expect(profile.heightCm, 157);
      expect(profile.dirty, isFalse);
      // Their changes are for this very plan, so the Train tab uses them.
      final plan = TrainingPlan(
        place: profile.trainingPlace!,
        days: profile.trainingDays!,
        experience: profile.experience,
      );
      expect(Routine.fromJson(profile.routine)!.basis, plan.basis);

      expect(there()['training_place'], 'gym');
      expect(there()['training_days'], 4);
      expect(there()['routine'], accountRoutine);
      expect(there()['diet_type'], 'veg');
      expect(there()['height_cm'], 157.0);
      // The new targets hold, and the old ones stay as history.
      expect(
        (await ProfileRepository(db).activeGoal())!.goalType,
        GoalType.loseFat,
      );
      expect(remote.rows('goals')[accountGoalId]!['ended_at'], isNotNull);
    },
  );

  test('a skipped question keeps the account’s answer', () async {
    putAccountPlan(remote, made: lastMonth);
    await at(now, planHere);
    await sync();
    expect((await here()).dietType, DietType.vegan);
    expect(there()['diet_type'], 'vegan');
  });

  test('the same on a phone whose clock is behind', () async {
    putAccountPlan(remote, made: now);
    await at(lastMonth, () => planHere(diet: DietType.veg));
    await sync(time: lastMonth);
    final profile = await here();
    expect(profile.trainingDays, 4);
    expect(profile.routine, accountRoutine);
    expect(there()['training_days'], 4);
    expect(there()['routine'], accountRoutine);
  });

  test('training chosen here fills an account that had none', () async {
    putAccountPlan(
      remote,
      made: now,
      profile: {
        'training_place': null,
        'training_days': null,
        'experience': null,
        'routine': null,
      },
    );
    await at(lastMonth, () async {
      await planHere();
      await ProfileRepository(db).saveTraining(
        place: TrainingPlace.home,
        days: 5,
        experience: Experience.beginner,
      );
    });
    await sync(time: lastMonth);
    expect((await here()).trainingPlace, TrainingPlace.home);
    expect((await here()).heightCm, 155, reason: 'the account’s is newer');
    expect(there()['training_place'], 'home');
    expect(there()['training_days'], 5);
  });

  test('a different training choice made here holds, without the changes '
      'that went with the old one', () async {
    putAccountPlan(remote, made: lastMonth);
    await at(now, () async {
      await planHere();
      await ProfileRepository(db).saveTraining(
        place: TrainingPlace.home,
        days: 3,
        experience: Experience.beginner,
      );
    });
    await sync();
    final profile = await here();
    expect(profile.trainingPlace, TrainingPlace.home);
    expect(profile.trainingDays, 3);
    expect(profile.routine, isNull);
    expect(there()['training_place'], 'home');
  });

  test('the same choice made here keeps their changes to it', () async {
    putAccountPlan(remote, made: lastMonth);
    await at(now, () async {
      await planHere();
      await ProfileRepository(db).saveTraining(
        place: TrainingPlace.gym,
        days: 4,
        experience: Experience.intermediate,
      );
    });
    await sync();
    expect((await here()).routine, accountRoutine);
    expect(there()['routine'], accountRoutine);
  });

  test('changes of their own on both sides: the newer ones hold', () async {
    putAccountPlan(remote, made: lastMonth);
    const routine = Routine(
      basis: 'gym-4-intermediate',
      workouts: {
        'legs': [RoutineExercise(id: 'back_squat', sets: 2)],
      },
    );
    await at(now, () async {
      await planHere();
      await ProfileRepository(db).saveTraining(
        place: TrainingPlace.gym,
        days: 4,
        experience: Experience.intermediate,
      );
      await ProfileRepository(db).saveRoutine(routine);
    });
    final mine = (await here()).routine;
    expect(mine, isNotNull);
    await sync();
    expect((await here()).routine, mine);
    expect(there()['routine'], mine);
  });

  test('the account’s other phone ends up with the same', () async {
    final other = AppDatabase(NativeDatabase.memory());
    addTearDown(other.close);
    Future<void> syncOther(DateTime time) => SyncEngine(
      other,
      remote,
      clock: () => time,
    ).sync('account-1', agreed: true);
    putAccountPlan(remote, made: lastMonth);
    await syncOther(lastMonth);

    await at(now, () => planHere(diet: DietType.veg));
    await sync();
    await syncOther(now);
    final profile = await other.select(other.profiles).getSingle();
    expect(profile.trainingDays, 4);
    expect(profile.routine, accountRoutine);
    expect(profile.dietType, DietType.veg);
    expect(profile.heightCm, 157);
    expect(
      (await ProfileRepository(other).activeGoal())!.goalType,
      GoalType.loseFat,
    );
  });

  test(
    'the other phone’s waiting change arrives after, and nothing goes',
    () async {
      final other = AppDatabase(NativeDatabase.memory());
      addTearDown(other.close);
      Future<void> syncOther(DateTime time) => SyncEngine(
        other,
        remote,
        clock: () => time,
      ).sync('account-1', agreed: true);
      putAccountPlan(remote, made: lastMonth);
      await syncOther(lastMonth);
      // Made offline, before the new phone's plan, and sent after it.
      await at(
        now.subtract(const Duration(days: 1)),
        () => ProfileRepository(other).saveTraining(
          place: TrainingPlace.gym,
          days: 5,
          experience: Experience.intermediate,
        ),
      );
      await at(now, planHere);
      await sync();
      await syncOther(now);
      await sync(time: now.add(const Duration(hours: 1)));
      for (final phone in [db, other]) {
        final profile = await phone.select(phone.profiles).getSingle();
        expect(profile.trainingPlace, TrainingPlace.gym);
        expect(profile.trainingDays, isNotNull);
      }
      expect(there()['training_place'], 'gym');
    },
  );

  test('answering the questions again keeps the training', () async {
    await at(lastMonth, () async {
      await planHere(diet: DietType.egg);
      await ProfileRepository(db).saveTraining(
        place: TrainingPlace.dumbbells,
        days: 4,
        experience: Experience.advanced,
      );
    });
    await at(now, planHere);
    final profile = await here();
    expect(profile.trainingPlace, TrainingPlace.dumbbells);
    expect(profile.trainingDays, 4);
    expect(profile.experience, Experience.advanced);
    expect(profile.dietType, DietType.egg);
  });

  test('it still holds when the first try lost its connection', () async {
    putAccountPlan(remote, made: lastMonth);
    await at(now, planHere);
    remote.offline = true;
    await expectLater(sync(), throwsA(isA<SyncException>()));
    remote.offline = false;
    await sync();
    expect((await here()).trainingDays, 4);
    expect(there()['routine'], accountRoutine);
  });

  test('once linked, going back to Josh’s plan goes to the account', () async {
    putAccountPlan(remote, made: lastMonth);
    await at(now, planHere);
    await sync();
    await at(
      now.add(const Duration(hours: 1)),
      () => ProfileRepository(db).saveRoutine(null),
    );
    await sync(time: now.add(const Duration(hours: 1)));
    expect((await here()).routine, isNull);
    expect(there()['routine'], isNull);
    expect(there()['training_days'], 4);
  });
}
