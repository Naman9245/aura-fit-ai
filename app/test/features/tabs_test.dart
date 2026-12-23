import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/streak_days.dart';

final _answers = ProfileAnswers(
  goal: GoalType.loseFat,
  birthDate: DateTime(1998, 5, 10),
  sex: Sex.female,
  heightCm: 162,
  weightKg: 65,
  activity: ActivityLevel.lightlyActive,
  diet: DietType.veg,
);

NewMealEntry _poha(DateTime day) => NewMealEntry(
  name: 'Poha',
  meal: Meal.breakfast,
  day: day,
  portionUnit: 'plate',
  portionCount: 1,
  oilLevel: OilLevel.home,
  grams: 150,
  kcal: 270,
  proteinG: 6,
  carbsG: 42,
  fatG: 7,
  source: EntrySource.search,
);

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(AuraTabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    200,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .last,
  );
  await tester.pumpAndSettle();
}

DateTime _daysAgo(int days) =>
    DateTime(testNow.year, testNow.month, testNow.day - days);

void main() {
  testWidgets('an Undo bar for what was saved as the app closed stays away', (
    tester,
  ) async {
    late ValueChanged<UndoAction> undo;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              undo = undoBar(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final water = UndoAction(message: 'Added 250 ml', undo: () async {});
    undo(water);
    await tester.pump();
    expect(find.text('Added 250 ml'), findsOne);

    await tester.pumpWidget(const SizedBox());
    undo(water);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the four tabs open, and Yesterday carries from Today to Food', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: (repo) => repo.saveProfile(_answers),
      );
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('Sunday, 22 November'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('0-day streak')), findsOneWidget);
      expect(find.text('Today’s goals'), findsOneWidget);
      expect(find.text('0 of 4'), findsOneWidget);

      // Drag the pill from Today to Progress, and let go.
      Offset tab(String label) => tester.getCenter(
        find.descendant(
          of: find.byType(AuraTabBar),
          matching: find.text(label),
        ),
      );
      await tester.dragFrom(tab('Today'), tab('Progress') - tab('Today'));
      await tester.pumpAndSettle();
      expect(find.text('PROGRESS'), findsOneWidget);
      await _openTab(tester, 'Today');

      await _openTab(tester, 'Train');
      expect(find.text('TRAIN'), findsOneWidget);
      expect(find.text('Where do you train?'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Steps today'),
        200,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Steps today'));
      await tester.pumpAndSettle();
      expect(find.text('Steps walked'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await _openTab(tester, 'Progress');
      expect(find.text('PROGRESS'), findsOneWidget);

      await _openTab(tester, 'Today');
      await tester.tap(find.text('Yesterday'));
      await tester.pumpAndSettle();
      expect(find.text('YESTERDAY'), findsWidgets);

      await _openTab(tester, 'Food');
      expect(find.text('FOOD'), findsOneWidget);
      await _scrollTo(tester, find.text('Eaten yesterday'));
      expect(find.text('Eaten yesterday'), findsOneWidget);
    });
  });

  testWidgets('Progress shows the streak, what each day has and the weight '
      'trend', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.progress,
        seed: (repo) => repo.saveProfile(_answers),
        seedDb: (db) async {
          final log = LogRepository(db);
          // A meal four and two days ago, all three the day before that and
          // yesterday, and today's weight.
          for (final days in [4, 2]) {
            await log.logEntry(_poha(_daysAgo(days)));
          }
          for (final days in [3, 1]) {
            await logStreak(db, last: _daysAgo(days), days: 1);
          }
          await log.saveWeightForDay(day: _daysAgo(14), weightKg: 66);
          await log.saveWeightForDay(day: _daysAgo(0), weightKg: 65.2);
        },
      );

      // Yesterday's, and today can still add to it.
      expect(find.bySemanticsLabel(RegExp('^1-day streak')), findsOneWidget);

      for (final label in [
        '18 November: water, steps and weight missing',
        '19 November: counts for your streak',
        '21 November: counts for your streak',
        '22 November, today: water and steps still to log',
        '9 November: no log',
        // Before the first day with anything on it, nothing reads as missed.
        '7 November',
        '23 November',
      ]) {
        expect(find.bySemanticsLabel(label), findsOneWidget, reason: label);
      }

      // There's no month before the plan began, or after this one.
      for (final way in ['October', 'December']) {
        final button = tester.widget<IconButton>(
          find.ancestor(
            of: find.byTooltip(way),
            matching: find.byType(IconButton),
          ),
        );
        expect(button.onPressed, isNull);
      }

      // Tapping a day: Josh says how it went, and what was missing.
      for (final (day, date, says) in [
        (
          '18 November: water, steps and weight missing',
          'Wednesday, 18 November',
          'No water, steps or weight that day, so it doesn’t count.',
        ),
        (
          '19 November: counts for your streak',
          'Thursday, 19 November',
          'All three logged, so this day counts.',
        ),
        (
          '22 November, today: water and steps still to log',
          'Today',
          'Log your water and steps and today counts.',
        ),
        (
          '9 November: no log',
          'Monday, 9 November',
          'Nothing logged this day. Every day is a fresh start.',
        ),
      ]) {
        await tester.ensureVisible(find.bySemanticsLabel(day));
        await tester.pumpAndSettle();
        await tester.tap(find.bySemanticsLabel(day));
        await tester.pumpAndSettle();
        expect(find.text(date), findsWidgets);
        expect(find.text(says), findsOneWidget);
        Navigator.of(tester.element(find.text(says))).pop();
        await tester.pumpAndSettle();
      }

      await _scrollTo(tester, find.text('0.8 kg down since 8 November'));
      expect(
        find.bySemanticsLabel(
          'Weight trend: lowest 64 kg, highest 66 kg, latest 65.2 kg.',
        ),
        findsOneWidget,
      );
    });
  });
}
