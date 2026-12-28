import 'package:aurafit/app.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection, QueryExecutor;
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/accessibility.dart' show tapVisible;
import '../helpers/app_harness.dart';

/// Storage that fails when it's told to.
class _Failing extends drift.QueryInterceptor {
  /// Saving a finished workout fails.
  bool full = false;

  /// The next save of one goes through, and then says it didn't.
  bool lost = false;
  bool _saved = false;

  @override
  Future<int> runInsert(QueryExecutor db, String sql, List<Object?> args) {
    if (sql.contains('INTO "workout_sessions"')) {
      if (full) throw StateError('no room');
      _saved = true;
    }
    return db.runInsert(sql, args);
  }

  @override
  Future<void> commitTransaction(drift.TransactionExecutor inner) async {
    await inner.send();
    if (lost && _saved) {
      lost = false;
      throw StateError('no answer');
    }
  }
}

final _plan = TrainingPlan(
  place: TrainingPlace.gym,
  days: 6,
  experience: Experience.intermediate,
);

/// Sunday is always rest, so every workout here starts from Monday's page.
final _monday = (_plan.dayOf(DateTime.monday) as TrainingDay).workout;
final _tuesday = (_plan.dayOf(DateTime.tuesday) as TrainingDay).workout;

void main() {
  late _Failing storage;
  late AppDatabase db;
  late DateTime now;

  /// Opens the app on the storage it had, as after Android ended it.
  Future<void> open(WidgetTester tester, String at) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: AuraApp(startAt: at),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// [last] is an earlier workout of Monday's, by the sets done of each
  /// exercise.
  Future<void> start(
    WidgetTester tester,
    Future<void> Function() body, {
    Future<void> Function(WorkoutRepository repo)? before,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view
      ..physicalSize = const Size(1080, 2400)
      ..devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    storage = _Failing();
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory().interceptWith(storage),
        closeStreamsSynchronously: true,
      ),
    );
    closeAfter(db);
    now = testNow;
    await withClock(Clock(() => now), () async {
      await tester.runAsync(() async {
        final repo = ProfileRepository(db);
        await repo.saveProfile(
          ProfileAnswers(
            goal: GoalType.gainMuscle,
            birthDate: DateTime(1999, 1, 1),
            sex: Sex.male,
            heightCm: 175,
            weightKg: 70,
            activity: ActivityLevel.lightlyActive,
          ),
        );
        await repo.saveTraining(
          place: _plan.place,
          days: _plan.days,
          experience: _plan.experience,
        );
        await before?.call(WorkoutRepository(db));
      });
      await open(tester, Routes.train);
      await body();
    });
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target.first);
    await tester.pumpAndSettle();
    await tester.tap(target.first);
    await tester.pumpAndSettle();
  }

  Future<void> begin(WidgetTester tester, {String day = 'monday'}) async {
    await tap(tester, find.bySemanticsLabel(RegExp('^$day')));
    await tap(tester, find.text('Do it today'));
  }

  /// Ticks set [n] of the exercise on show, with the clock on a minute.
  Future<void> tick(WidgetTester tester, int n) async {
    now = now.add(const Duration(minutes: 1));
    await tester.tap(find.bySemanticsLabel('Mark set $n done').first);
    await tester.pump(const Duration(milliseconds: 100));
  }

  Future<List<WorkoutSessionRow>> saved(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.workoutSessions).get()))!;
  Future<List<WorkoutDraftRow>> drafts(WidgetTester tester) async =>
      (await tester.runAsync(() => db.select(db.workoutDrafts).get()))!;

  final total = _monday.totalSets;

  testWidgets('ended by Android in the middle, it’s carried on from there', (
    tester,
  ) async {
    await start(tester, () async {
      await begin(tester);
      expect(await drafts(tester), isEmpty, reason: 'nothing done yet');
      await tester.tap(find.byTooltip('More kilos, set 1').first);
      await tester.pump();
      await tick(tester, 1);
      await tick(tester, 2);
      expect(find.text('Rest'), findsOne);

      // The process ends, and they open the app again half a minute later.
      now = now.add(const Duration(seconds: 30));
      await open(tester, Routes.today);
      expect(find.text('Your workout is still open'), findsOne);
      expect(find.text('2 of $total sets done'), findsOne);
      expect(await saved(tester), isEmpty);

      await tester.tap(find.text('Carry on'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('2 / $total'), findsOne);
      expect(find.bySemanticsLabel('Set 1 done'), findsOne);
      expect(find.bySemanticsLabel('Set 2 done'), findsOne);
      expect(find.text('Rest'), findsOne, reason: 'still in the same rest');
      await tester.tap(find.text('Skip rest'));
      await tester.pumpAndSettle();

      now = now.add(const Duration(minutes: 7, seconds: 30));
      await tap(tester, find.text('Finish early'));
      expect(find.bySemanticsLabel('Workout done'), findsOne);
      await tap(tester, find.text('Done'));
      expect(find.text('Your workout is still open'), findsNothing);

      final session = (await saved(tester)).single;
      expect((session.setsDone, session.setsPlanned), (2, total));
      expect(session.durationMin, 10, reason: '1 + 1 + ½ + 7½ minutes');
      expect(setsOf(session).first.kg, 2.5);
      expect(await drafts(tester), isEmpty);
    });
  });

  testWidgets('left open, it can be saved as it is or dropped, with Undo', (
    tester,
  ) async {
    await start(tester, () async {
      await begin(tester);
      await tick(tester, 1);
      now = now.add(const Duration(hours: 5));
      await open(tester, Routes.train);
      await tap(tester, find.text('Don’t save'));
      expect(find.text('Your workout is still open'), findsNothing);
      await tap(tester, find.text('Undo'));
      expect(find.text('1 of $total sets done'), findsOne);

      await tap(tester, find.text('Save as it is'));
      expect(find.text('Your workout is still open'), findsNothing);
      final session = (await saved(tester)).single;
      expect(session.durationMin, 1, reason: 'it ended with the last set');
      expect(session.finishedAt, testNow.add(const Duration(minutes: 1)));
    });
  });

  testWidgets('another workout asks about the open one first', (tester) async {
    await start(tester, () async {
      await begin(tester);
      await tick(tester, 1);
      await open(tester, Routes.train);
      await begin(tester, day: 'tuesday');
      expect(find.text('You have a workout open'), findsOne);
      await tap(tester, find.text('Carry on with it'));
      expect(find.text('1 / $total'), findsOne);

      await open(tester, Routes.train);
      await begin(tester, day: 'tuesday');
      await tap(tester, find.text('Save it'));
      expect(find.text('0 / ${_tuesday.totalSets}'), findsOne);
      expect((await saved(tester)).single.workoutKey, _monday.key);
      expect(await drafts(tester), isEmpty);
    });
  });

  testWidgets('dropped or unticked, nothing of it stays', (tester) async {
    await start(tester, () async {
      await begin(tester);
      await tick(tester, 1);
      expect(await drafts(tester), hasLength(1));
      await tester.tap(find.bySemanticsLabel('Set 1 done'));
      await tester.pumpAndSettle();
      expect(await drafts(tester), isEmpty);

      await tick(tester, 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tap(tester, find.text('Don’t save'));
      expect(find.text('Do it today'), findsOne);
      expect(find.text('Your workout is still open'), findsNothing);
      expect(await drafts(tester), isEmpty);
      expect(await saved(tester), isEmpty);
    });
  });

  testWidgets('a quick second tap on Done closes only the workout', (
    tester,
  ) async {
    await start(tester, () async {
      await begin(tester);
      await tick(tester, 1);
      await tap(tester, find.text('Finish early'));
      // Both before the next frame.
      await tester.tap(find.text('Done'));
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AuraTabBar), findsOne);
    });
  });

  testWidgets('Back while the workout editor closes leaves the tabs', (
    tester,
  ) async {
    await start(tester, () async {
      await tap(tester, find.bySemanticsLabel(RegExp('^monday')));
      await tap(tester, find.text('Edit workout'));
      await tap(tester, find.byTooltip(RegExp('^Remove ')));
      await tester.ensureVisible(find.text('Save changes'));
      await tester.pumpAndSettle();
      final save = tester.getCenter(find.text('Save changes'));
      await tester.tapAt(save);
      await tester.tapAt(save);
      await tester.pump(const Duration(milliseconds: 20));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(AuraTabBar), findsOne);
    });
  });

  group('when saving fails', () {
    final reports = <String>[];
    setUp(() {
      reports.clear();
      debugSetErrorSink((report) => reports.add(report.where));
      addTearDown(() => debugSetErrorSink(null));
    });

    testWidgets('a failed save leaves Finish early clear at 360 by 740', (
      tester,
    ) async {
      await start(tester, () async {
        tester.view
          ..devicePixelRatio = 1
          ..physicalSize = const Size(360, 740);
        await tester.pumpAndSettle();
        await begin(tester);
        await tick(tester, 1);
        final finish = find.text('Finish early');
        storage.full = true;
        await tapVisible(tester, finish);
        final error = find.textContaining('couldn’t be saved');
        expect(error, findsOne);
        expect(finish.hitTestable(), findsOne);
        expect(
          tester.getRect(finish).bottom,
          lessThan(tester.getRect(error).top),
        );
        storage.full = false;
        await tester.tap(finish);
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('Workout done'), findsOne);
        expect(await saved(tester), hasLength(1));
      });
    });

    testWidgets('changing a set clears the failed save message', (
      tester,
    ) async {
      await start(tester, () async {
        await begin(tester);
        await tick(tester, 1);
        storage.full = true;
        await tap(tester, find.text('Finish early'));
        final error = find.textContaining('couldn’t be saved');
        expect(error, findsOne);
        await tap(tester, find.byTooltip('More kilos, set 2'));
        expect(error, findsNothing);
        storage.full = false;
        await tapVisible(tester, find.text('Finish early'));
        expect(find.bySemanticsLabel('Workout done'), findsOne);
      });
    });

    testWidgets('the sets stay, and it can be tried again', (tester) async {
      await start(tester, () async {
        await begin(tester);
        await tick(tester, 1);
        storage.full = true;
        await tap(tester, find.text('Finish early'));
        expect(find.textContaining('couldn’t be saved'), findsOne);
        expect(find.bySemanticsLabel('Workout done'), findsNothing);
        expect(reports, ['workout.finish']);

        // Still a workout: it goes on, and leaving still asks.
        await tick(tester, 2);
        expect(find.textContaining('couldn’t be saved'), findsNothing);
        expect(find.text('2 / $total'), findsOne);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Leave the workout?'), findsOne);
        await tap(tester, find.text('Keep going'));
        expect((await drafts(tester)), hasLength(1));

        storage.full = false;
        await tap(tester, find.text('Finish early'));
        expect(find.bySemanticsLabel('Workout done'), findsOne);
        expect((await saved(tester)).single.setsDone, 2);
      });
    });

    testWidgets('after it was saved all the same, there’s still one', (
      tester,
    ) async {
      await start(tester, () async {
        await begin(tester);
        await tick(tester, 1);
        storage.lost = true;
        await tap(tester, find.text('Finish early'));
        expect(find.textContaining('couldn’t be saved'), findsOne);
        expect(await saved(tester), hasLength(1));

        await tap(tester, find.text('Finish early'));
        expect(find.bySemanticsLabel('Workout done'), findsOne);
        expect(await saved(tester), hasLength(1));
        expect(await drafts(tester), isEmpty);
      });
    });
  });

  group('more weight', () {
    final first = _monday.exercises.first;
    final top = first.exercise.reps.$2;
    final step = first.exercise.kgStep;

    Future<void> lastWeek(WorkoutRepository repo, {required int done}) =>
        withClock(
          Clock.fixed(testNow.subtract(const Duration(days: 9))),
          () => repo.saveSession(
            day: clock.now(),
            workoutKey: _monday.key,
            title: _monday.title,
            startedAt: clock.now(),
            sets: [
              for (var i = 0; i < first.sets; i++)
                LoggedSet(
                  exercise: first.exercise.id,
                  reps: top,
                  kg: 40,
                  done: i < done,
                ),
            ],
          ),
        );

    testWidgets('is offered after a whole exercise, and can be turned down', (
      tester,
    ) async {
      await start(
        tester,
        before: (repo) => lastWeek(repo, done: first.sets),
        () async {
          await begin(tester);
          final up = 40 + step;
          final said = up == up.roundToDouble() ? '${up.round()}' : '$up';
          expect(find.textContaining('go up to $said kg?'), findsOne);
          expect(find.text(said), findsNWidgets(first.sets));
          await tick(tester, 1);
          await tester.tap(find.text('Skip rest'));
          await tester.pumpAndSettle();

          await tap(tester, find.text('Keep 40 kg'));
          expect(find.textContaining('Last time: '), findsOne);
          expect(find.text('Keep 40 kg'), findsNothing);
          // What's done was done with more. The rest goes back.
          expect(find.text(said), findsOne);
          expect(find.text('40'), findsNWidgets(first.sets - 1));

          // And it's still turned down once it's carried on.
          await open(tester, Routes.train);
          await tap(tester, find.text('Carry on'));
          expect(find.textContaining('Last time: '), findsOne);
          expect(find.text('40'), findsNWidgets(first.sets - 1));
          expect((await saved(tester)), hasLength(1), reason: 'last week’s');
        },
      );
    });

    testWidgets('isn’t offered after one set of it', (tester) async {
      await start(tester, before: (repo) => lastWeek(repo, done: 1), () async {
        await begin(tester);
        expect(find.textContaining('go up'), findsNothing);
        expect(find.textContaining('Last time: 1 × $top at 40 kg'), findsOne);
        expect(find.text('40'), findsNWidgets(first.sets));
      });
    });
  });
}
