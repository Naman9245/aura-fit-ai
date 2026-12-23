import 'dart:async';

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/home_widget.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/features/today/next_meal_card.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

/// The home-screen widget, kept in the test: what it was sent, and taps
/// waiting to be taken.
class _FakeWidget implements HomeScreenWidget {
  final shown = <WidgetNumbers?>[];
  final taps = <WidgetAction>[];
  final _waiting = StreamController<void>.broadcast();

  void tap(WidgetAction action) {
    taps.add(action);
    _waiting.add(null);
  }

  @override
  Stream<void> get actionWaiting => _waiting.stream;

  @override
  Future<void> show(WidgetNumbers? numbers) async => shown.add(numbers);

  @override
  Future<WidgetAction?> takeAction() async =>
      taps.isEmpty ? null : taps.removeAt(0);
}

Future<void> _seed(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1998, 1, 1),
    sex: Sex.female,
    heightCm: 160,
    weightKg: 60,
    activity: ActivityLevel.lightlyActive,
    diet: DietType.veg,
  ),
);

Future<int> _proteinTarget(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.goals).getSingle()))!.proteinG;

Future<List<MealEntryRow>> _meals(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.mealEntries).get()))!;

Finder _scrollable() => find.byWidgetPredicate(
  (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
);

/// The next-meal card, for [meal].
Finder _nextMeal(String meal) =>
    find.descendant(of: find.byType(NextMealCard), matching: find.text(meal));

/// The first meal on the next-meal card.
Finder _firstSuggestion() => find
    .descendant(of: find.byType(NextMealCard), matching: find.byType(KcalMark))
    .first;

void main() {
  testWidgets(
    'a suggested meal logs in one go, the card moves on, and Undo takes it back',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);

        // 9 in the morning, nothing logged: breakfast ideas.
        await tester.scrollUntilVisible(
          _nextMeal('Breakfast'),
          300,
          scrollable: _scrollable().first,
        );
        expect(find.textContaining('kcal and'), findsOneWidget);
        await tester.ensureVisible(_firstSuggestion());
        await tester.pumpAndSettle();
        await tester.tap(_firstSuggestion());
        await tester.pumpAndSettle();

        expect(find.text('Log to breakfast'), findsOneWidget);
        await tester.tap(find.text('Log to breakfast'));
        await tester.pumpAndSettle();

        final logged = await _meals(tester, db);
        expect(logged, isNotEmpty);
        expect(logged.every((m) => m.meal == Meal.breakfast), isTrue);
        expect(logged.every((m) => m.foodId != null), isTrue);
        expect(find.textContaining('to breakfast'), findsOneWidget);
        // Breakfast is in: lunch is next.
        await tester.scrollUntilVisible(
          _nextMeal('Lunch'),
          300,
          scrollable: _scrollable().first,
        );
        expect(_nextMeal('Lunch'), findsOneWidget);

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        final after = await _meals(tester, db);
        expect(after.every((m) => m.deletedAt != null), isTrue);
      });
    },
  );

  testWidgets('crossing the protein target lights the card up', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      late int target;
      final db = await pumpAura(
        tester,
        startAt: Routes.today,
        seed: (repo) async {
          await _seed(repo);
          target = (await repo.watchExplainedGoal().first)!.goal.proteinG;
        },
        // Just short of the target.
        seedDb: (db) => LogRepository(db).logEntry(
          NewMealEntry(
            name: 'Protein shake',
            meal: Meal.snack,
            day: diaryDay(testNow),
            grams: 300,
            kcal: 300,
            proteinG: target - 2.0,
            carbsG: 10,
            fatG: 5,
            source: EntrySource.manual,
          ),
        ),
      );
      expect(await _proteinTarget(tester, db), target);
      await tester.scrollUntilVisible(
        find.text('Protein to go'),
        300,
        scrollable: _scrollable().first,
      );
      expect(find.text('${target - 2} of $target g eaten'), findsOneWidget);
      expect(find.text('Protein, all in'), findsNothing);

      await tester.scrollUntilVisible(
        _nextMeal('Breakfast'),
        300,
        scrollable: _scrollable().first,
      );
      await tester.ensureVisible(_firstSuggestion());
      await tester.pumpAndSettle();
      await tester.tap(_firstSuggestion());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Log to breakfast'));
      // The pulse plays, then settles.
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Protein, all in'),
        -300,
        scrollable: _scrollable().first,
      );
      expect(find.text('Protein, all in'), findsOneWidget);
    });
  });

  testWidgets(
    'the home-screen widget gets the day’s numbers, and its taps work',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        // The app opened from +250 ml on the widget.
        final widget = _FakeWidget()..taps.add(WidgetAction.water);
        final db = await pumpAura(
          tester,
          startAt: Routes.today,
          seed: _seed,
          overrides: [homeScreenWidgetProvider.overrideWithValue(widget)],
        );

        final water = await tester.runAsync(
          () => db.select(db.healthSamples).get(),
        );
        expect(water!.single.value, 250);
        expect(find.text('Undo'), findsOneWidget);
        expect(widget.taps, isEmpty);

        final goal = await tester.runAsync(
          () => db.select(db.goals).getSingle(),
        );
        final last = widget.shown.last!;
        expect(last.dayKey, '2026-11-22');
        expect(last.kcalTarget, goal!.caloriesKcal);
        expect(last.proteinTarget, goal.proteinG);
        expect(last.kcalEaten, 0);
        expect(last.toMap()['who'], 'josh', reason: 'until day 60');

        // Log food, while the app is open: the logger, once.
        widget.tap(WidgetAction.logFood);
        await tester.pumpAndSettle();
        expect(find.text('Log breakfast'), findsOneWidget);
        widget.tap(WidgetAction.logFood);
        await tester.pumpAndSettle();
        expect(find.text('Log breakfast'), findsOneWidget);

        // Something logged there reaches the widget.
        await tester.enterText(
          find.widgetWithText(TextField, 'Search foods'),
          'phulka',
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Add Phulka / Plain Roti').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(widget.shown.last!.kcalEaten, greaterThan(0));
      });
    },
  );
}
