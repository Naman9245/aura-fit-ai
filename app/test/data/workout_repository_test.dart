import 'package:aurafit/data/account_data.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late WorkoutRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = WorkoutRepository(db);
  });

  tearDown(() => db.close());

  test('a workout saves with its sets, and starts the next one', () async {
    final monday = DateTime(2026, 11, 23, 18);
    await withClock(
      Clock.fixed(monday.add(const Duration(minutes: 40))),
      () async {
        await repo.saveSession(
          day: monday,
          workoutKey: 'lower_a',
          title: 'LOWER BODY A',
          startedAt: monday,
          sets: const [
            LoggedSet(exercise: 'goblet_squat', reps: 12, kg: 12, done: true),
            LoggedSet(exercise: 'goblet_squat', reps: 11, kg: 12, done: true),
            LoggedSet(exercise: 'plank', seconds: 30),
          ],
        );
      },
    );

    final week = await repo
        .watchBetween(DateTime(2026, 11, 23), DateTime(2026, 11, 29))
        .first;
    expect(week, hasLength(1));
    final row = week.single;
    expect((row.setsDone, row.setsPlanned, row.durationMin), (2, 3, 40));
    expect(row.dirty, isTrue, reason: 'it goes to the account');
    expect(setsOf(row).first.kg, 12);

    final last = await repo.lastTime('goblet_squat');
    expect(last.sets.map((s) => s.reps), [12, 11]);
    expect(last.all, isTrue);
    expect((await repo.lastTime('plank')).sets, isEmpty, reason: 'not done');
    expect(await repo.watchWorkoutDays().first, {DateTime(2026, 11, 23)});

    final undo = await repo.deleteSession(row);
    expect(
      await repo
          .watchBetween(DateTime(2026, 11, 23), DateTime(2026, 11, 29))
          .first,
      isEmpty,
    );
    await undo.undo();
    expect(await repo.watchWorkoutDays().first, hasLength(1));
  });

  final monday = DateTime(2026, 11, 23, 18);
  final bench = exerciseLibrary['bench_press']!;
  LoggedSet press(int reps, {double? kg = 40, bool done = true}) =>
      LoggedSet(exercise: 'bench_press', reps: reps, kg: kg, done: done);

  Future<String> save(List<LoggedSet> sets, {DateTime? at, String? id}) =>
      withClock(
        Clock.fixed((at ?? monday).add(const Duration(minutes: 40))),
        () => repo.saveSession(
          id: id,
          day: at ?? monday,
          workoutKey: 'upper_a',
          title: 'UPPER BODY A',
          sets: sets,
          startedAt: at ?? monday,
        ),
      );

  /// Writes [sets] over the saved ones, as a bad backup or another phone
  /// could have.
  Future<void> breakSets(String sets) => db
      .update(db.workoutSessions)
      .write(WorkoutSessionsCompanion(sets: Value(sets)));

  group('more weight', () {
    final top = bench.reps.$2;

    Future<bool> ready(List<LoggedSet> sets) async {
      await save(sets);
      return (await repo.lastTime('bench_press')).readyForMore(bench);
    }

    test('every planned set to the top of the range', () async {
      expect(await ready([press(top), press(top), press(top + 1)]), isTrue);
    });

    test('one set of three says nothing about the other two', () async {
      expect(
        await ready([
          press(top),
          press(top, done: false),
          press(top, done: false),
        ]),
        isFalse,
      );
      final last = await repo.lastTime('bench_press');
      expect(last.sets, hasLength(1), reason: 'it still starts the next one');
    });

    test('a set short of the top keeps the weight', () async {
      expect(await ready([press(top), press(top), press(top - 1)]), isFalse);
    });

    test('with no weight put in, there’s nothing to go up from', () async {
      expect(await ready([press(top, kg: 0), press(top, kg: null)]), isFalse);
    });

    test('sets of another exercise left out don’t matter', () async {
      expect(
        await ready([
          press(top),
          press(top),
          const LoggedSet(exercise: 'plank', seconds: 30),
        ]),
        isTrue,
      );
    });
  });

  group('sets that can’t be read', () {
    test('are left out, and the others still start the next one', () async {
      await save([press(12)]);
      await breakSets(
        '[{"reps":10,"kg":40,"done":true},'
        '{"exercise":"bench_press","reps":"ten","kg":40,"done":true},'
        '{"exercise":"bench_press","done":true},'
        '{"exercise":"bench_press","reps":-3,"done":true},'
        '{"exercise":"bench_press","reps":8,"done":"yes"},'
        '7,null,'
        '{"exercise":"bench_press","reps":12,"kg":40,"done":true}]',
      );
      final last = await repo.lastTime('bench_press');
      expect([for (final s in last.sets) (s.reps, s.kg)], [(12, 40)]);
      expect(last.readyForMore(bench), isFalse, reason: 'some are missing');
      expect(setsOf(await db.select(db.workoutSessions).getSingle()), [
        isA<LoggedSet>(),
      ]);
    });

    test('a workout that’s all broken gives way to the one before', () async {
      await save([press(9)], at: DateTime(2026, 11, 16, 18));
      for (final broken in ['{"a":1}', 'not json', '"text"', '[[]]']) {
        final id = await save([press(12)]);
        await (db.update(db.workoutSessions)..where((w) => w.id.equals(id)))
            .write(WorkoutSessionsCompanion(sets: Value(broken)));
        final last = await repo.lastTime('bench_press');
        expect(last.sets.single.reps, 9, reason: broken);
      }
    });
  });

  group('the workout under way', () {
    WorkoutDraft draft({
      String id = 'one',
      int done = 1,
      Duration into = const Duration(minutes: 12),
      Duration away = Duration.zero,
    }) => WorkoutDraft(
      sessionId: id,
      workout: PlannedWorkout(
        key: 'upper_a',
        title: 'UPPER BODY A',
        edited: true,
        exercises: [
          PlannedExercise(exercise: bench, sets: 2, restSeconds: 90),
          PlannedExercise(
            exercise: exerciseLibrary['plank']!,
            sets: 1,
            restSeconds: 60,
          ),
        ],
      ),
      sets: [
        [press(10, kg: 42.5, done: done > 0), press(10, done: done > 1)],
        const [LoggedSet(exercise: 'plank', seconds: 45)],
      ],
      startedAt: monday,
      updatedAt: monday.add(into),
      goUp: const {0},
      at: 1,
      away: away,
      restUntil: monday.add(into + const Duration(seconds: 90)),
      restFor: const Duration(seconds: 90),
    );

    test('comes back as it was', () async {
      expect(await repo.watchDraft().first, isNull);
      await repo.saveDraft(draft());
      await repo.saveDraft(draft(done: 2));
      final back = (await repo.watchDraft().first)!;
      expect((back.done, back.total), (2, 3));
      expect(back.workout.key, 'upper_a');
      expect(back.workout.edited, isTrue);
      expect(
        [for (final e in back.workout.exercises) (e.exercise.id, e.sets)],
        [('bench_press', 2), ('plank', 1)],
      );
      expect(back.workout.exercises.first.restSeconds, 90);
      expect(back.sets.first.first.kg, 42.5);
      expect(back.sets.last.single.seconds, 45);
      expect(back.goUp, {0});
      expect(back.at, 1);
      expect(back.startedAt, monday);
      expect(back.restUntil, monday.add(const Duration(seconds: 13 * 60 + 30)));
      expect(back.restFor, const Duration(seconds: 90));
    });

    test('saving it twice makes one workout, and the draft goes', () async {
      await repo.saveDraft(draft());
      await save([press(10), press(9, done: false)], id: 'one');
      expect(await repo.watchDraft().first, isNull);
      // The first try went through, but the app never heard.
      await save([press(10), press(9)], id: 'one');
      final row = await db.select(db.workoutSessions).getSingle();
      expect((row.id, row.setsDone, row.setsPlanned), ('one', 2, 2));
      expect(row.dirty, isTrue);
    });

    test('a workout that can’t be saved leaves the draft', () async {
      await repo.saveDraft(draft());
      await expectLater(
        repo.saveSession(
          id: 'one',
          day: monday,
          workoutKey: 'upper_a',
          title: '',
          sets: [press(10)],
          startedAt: monday,
        ),
        throwsA(anything),
      );
      expect(await db.select(db.workoutSessions).get(), isEmpty);
      expect((await repo.watchDraft().first)!.done, 1);
    });

    test('saved as it is, it ended with the last set', () async {
      await repo.saveDraft(
        draft(
          into: const Duration(hours: 8),
          away: const Duration(hours: 7, minutes: 20),
        ),
      );
      await withClock(
        Clock.fixed(DateTime(2026, 11, 25, 9)),
        () async => repo.saveDraftAsDone((await repo.watchDraft().first)!),
      );
      final row = await db.select(db.workoutSessions).getSingle();
      expect(row.day, DateTime(2026, 11, 24), reason: 'past midnight');
      expect(row.finishedAt, DateTime(2026, 11, 24, 2));
      expect(row.durationMin, 40);
      expect(await repo.watchDraft().first, isNull);
    });

    test('hours with the app closed aren’t training', () {
      final open = draft(away: const Duration(minutes: 5));
      DateTime after(Duration gap) => open.updatedAt.add(gap);
      expect(
        open.awayBy(after(const Duration(minutes: 50))),
        const Duration(minutes: 5),
      );
      expect(
        open.awayBy(after(const Duration(hours: 3))),
        const Duration(hours: 3, minutes: 5),
      );
    });

    test('Undo brings a dropped one back, unless there’s a new one', () async {
      await repo.saveDraft(draft());
      await repo.dropDraft('another');
      expect(await repo.watchDraft().first, isNotNull);
      await repo.dropDraft('one');
      expect(await repo.watchDraft().first, isNull);
      await repo.bringBackDraft(draft());
      expect((await repo.watchDraft().first)!.sessionId, 'one');
      await repo.dropDraft('one');
      await repo.saveDraft(draft(id: 'two'));
      await repo.bringBackDraft(draft());
      expect((await repo.watchDraft().first)!.sessionId, 'two');
    });

    test('it leaves the phone with the account’s data', () async {
      await repo.saveDraft(draft());
      await AccountData(db).removeAll();
      expect(await db.select(db.workoutDrafts).get(), isEmpty);
    });

    test('one that’s broken is no workout, and makes way', () async {
      await repo.saveDraft(draft());
      for (final state in ['{}', 'no', '{"exercises":[]}']) {
        await db
            .update(db.workoutDrafts)
            .write(WorkoutDraftsCompanion(state: Value(state)));
        expect(await repo.watchDraft().first, isNull, reason: state);
      }
      await repo.saveDraft(draft(id: 'two'));
      expect((await repo.watchDraft().first)!.sessionId, 'two');
    });
  });
}
