import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/streak_days.dart';

final _today = diaryDay(testNow);
final _yesterday = DateTime(_today.year, _today.month, _today.day - 1);

/// Takes a moment to read a day, as a busy phone does, and notes when it's
/// asked for one and when it has it.
class _SlowLog extends LogRepository {
  _SlowLog(super._db, this.notes);

  final List<String> notes;

  @override
  Stream<DaySummary> watchDay(DateTime day) {
    notes.add('${day.day} asked for');
    return super.watchDay(day).asyncMap(_late).map((summary) {
      notes.add('${day.day} in');
      return summary;
    });
  }

  @override
  Stream<SevenDayAverage> watchSevenDayAverage(DateTime endDay) =>
      super.watchSevenDayAverage(endDay).asyncMap(_late);
}

/// As slow with the workouts.
class _SlowWorkouts extends WorkoutRepository {
  _SlowWorkouts(super._db);

  @override
  Stream<List<WorkoutSessionRow>> watchBetween(DateTime from, DateTime to) =>
      super.watchBetween(from, to).asyncMap(_late);
}

Future<T> _late<T>(T value) =>
    Future.delayed(const Duration(milliseconds: 40), () => value);

/// Starts the app and opens [tab], with 798 kcal left today and [left]
/// yesterday, a leg day. Without [left] there's nothing on yesterday at all.
/// Returns the target, and what was read when.
Future<(int, List<String>)> _open(
  WidgetTester tester,
  AppTab tab, {
  int? left,
  bool still = false,
}) async {
  late int target;
  final notes = <String>[];
  await pumpAura(
    tester,
    startAt: Routes.today,
    still: still,
    settle: false,
    seed: (repo) async {
      await repo.saveProfile(
        ProfileAnswers(
          goal: GoalType.loseFat,
          birthDate: DateTime(1998, 5, 10),
          sex: Sex.female,
          heightCm: 162,
          weightKg: 65,
          activity: ActivityLevel.lightlyActive,
        ),
      );
      await repo.saveTraining(
        place: TrainingPlace.gym,
        days: 6,
        experience: Experience.beginner,
      );
      target = (await repo.activeGoal())!.caloriesKcal;
    },
    seedDb: (db) async {
      final log = LogRepository(db);
      for (final (day, left) in [
        (_today, 798),
        if (left != null) (_yesterday, left),
      ]) {
        // In every meal: for an empty one, Food reads the day before anyway,
        // to offer it again.
        for (final meal in Meal.values) {
          final kcal = (target - left) / Meal.values.length;
          await log.logEntry(
            NewMealEntry(
              name: 'Poha',
              meal: meal,
              day: day,
              grams: kcal * 0.6,
              kcal: kcal,
              proteinG: kcal * 0.05,
              carbsG: kcal * 0.12,
              fatG: kcal * 0.03,
              source: EntrySource.search,
            ),
          );
        }
      }
      await logStreak(db, last: _today, days: left == null ? 1 : 2);
      if (left != null) {
        await WorkoutRepository(db).saveSession(
          day: _yesterday,
          workoutKey: 'legs',
          title: 'LEG DAY',
          sets: const [LoggedSet(exercise: 'squat', reps: 8, done: true)],
          startedAt: _yesterday,
        );
      }
    },
    overrides: [
      logRepositoryProvider.overrideWith(
        (ref) => _SlowLog(ref.watch(appDatabaseProvider), notes),
      ),
      workoutRepositoryProvider.overrideWith(
        (ref) => _SlowWorkouts(ref.watch(appDatabaseProvider)),
      ),
    ],
  );
  // Frame by frame while it reads, as on a phone. With animations removed
  // there's nothing else to wait for.
  for (var i = 0; i < 15; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
  if (tab != AppTab.today) {
    await tester.tap(
      find.descendant(
        of: find.byType(AuraTabBar),
        matching: find.text(tab.label),
      ),
    );
  }
  await tester.pumpAndSettle();
  return (target, notes);
}

/// Where everything on the tab that counts or fills is going, and the words
/// on it, without their numbers.
({List<double> ends, Set<String> words}) _look(WidgetTester tester) {
  final ends = <double>[];
  final words = <String>{};
  for (final widget in tester.widgetList(
    find.byWidgetPredicate((w) => w is CountUp || w is FillUp || w is Text),
  )) {
    switch (widget) {
      case CountUp(:final value) || FillUp(:final value):
        ends.add(value);
      case Text(:final data?):
        words.add(data.replaceAll(RegExp('[0-9,.]'), ''));
    }
  }
  return (ends: ends, words: words);
}

/// Taps Yesterday and watches [tab] a frame at a time. The day changes at
/// once, the calories never move away from where they end up, and all there
/// is to see is today's or yesterday's. Returns the calories on the way.
Future<List<int>> _tapYesterday(WidgetTester tester, AppTab tab) async {
  // What's left on Today, what's eaten on Food.
  final number = find.descendant(
    of: tab == AppTab.today
        ? find.byWidgetPredicate(
            (w) =>
                w is Semantics &&
                (w.properties.label ?? '').contains('kilocalories eaten'),
          )
        : find.byType(CountUp),
    matching: find.byType(Text),
  );
  final text = number.evaluate().single;
  int calories() => int.parse((text.widget as Text).data!.replaceAll(',', ''));

  final way = [calories()];
  final looks = [_look(tester)];
  await tester.tap(
    find.descendant(
      of: find.byType(DaySwitch),
      matching: find.text('Yesterday'),
    ),
  );
  // The numbers count for 750 ms, and the bars fill for 900.
  while (way.length < 62) {
    await tester.pump(const Duration(milliseconds: 16));
    way.add(calories());
    looks.add(_look(tester));
    if (way.length > 2) continue;
    expect(find.text('Saturday, 21 November'), findsOneWidget);
    expect(
      find.text(tab == AppTab.today ? 'YESTERDAY' : 'Eaten yesterday'),
      findsOneWidget,
    );
    expect(tester.widget<DaySwitch>(find.byType(DaySwitch)).isToday, isFalse);
  }

  for (var i = 1; i < way.length; i++) {
    expect(
      (way[i] - way.last).abs(),
      lessThanOrEqualTo((way[i - 1] - way.last).abs()),
      reason: 'the way to ${way.last} was $way',
    );
  }
  final (before, after) = (looks.first, looks.last);
  for (final (frame, look) in looks.indexed) {
    for (final (i, end) in look.ends.indexed) {
      expect(end, anyOf(before.ends[i], after.ends[i]), reason: 'frame $frame');
    }
    expect(
      look.words.difference(before.words).difference(after.words),
      isEmpty,
      reason: 'frame $frame',
    );
  }
  return way;
}

void main() {
  for (final tab in [AppTab.today, AppTab.food]) {
    testWidgets('${tab.label} goes straight to yesterday, the first time too', (
      tester,
    ) async {
      await withClock(Clock.fixed(testNow), () async {
        final (target, _) = await _open(tester, tab, left: 248);
        final (from, to) = tab == AppTab.today
            ? (798, 248)
            : (target - 798, target - 248);
        final way = await _tapYesterday(tester, tab);
        expect((way.first, way.last), (from, to));
      });
    });
  }

  testWidgets('a yesterday with nothing on it is still counted to', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final (target, _) = await _open(tester, AppTab.today);
      final way = await _tapYesterday(tester, AppTab.today);
      expect((way.first, way.last), (798, target));
      expect(way.toSet().length, greaterThan(10));
    });
  });

  testWidgets('with animations removed, yesterday is just there', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester, AppTab.today, left: 248, still: true);
      final way = await _tapYesterday(tester, AppTab.today);
      expect(way[1], 248);
      expect(way.toSet(), {798, 248});
    });
  });

  // Today's numbers never wait for yesterday's as the app starts.
  testWidgets('yesterday is only read once today is in', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final (_, notes) = await _open(tester, AppTab.today, left: 248);
      expect(notes, ['22 asked for', '22 in', '21 asked for', '21 in']);
    });
  });
}
