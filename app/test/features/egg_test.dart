import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/thali.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

Future<void> _seed(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1998, 1, 1),
    sex: Sex.male,
    heightCm: 175,
    weightKg: 75,
    activity: ActivityLevel.lightlyActive,
    diet: DietType.egg,
  ),
);

Finder _search() => find.widgetWithText(TextField, 'Search foods');

Future<void> _openLogger(WidgetTester tester) async {
  await tester.tap(find.text('Log food'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(_search(), words);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// The picture of [way] to tap, on the Egg page.
Finder _way(String way) => find.descendant(
  of: find.byType(BottomSheet),
  matching: find.bySemanticsLabel(way),
);

final Finder _add = find.widgetWithText(AuraKey, 'Add to breakfast');

Future<List<MealEntryRow>> _meals(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(
      () =>
          (db.select(db.mealEntries)..where((m) => m.deletedAt.isNull())).get(),
    ))!;

void main() {
  testWidgets('an egg is one card, not a list of eggs', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);

      for (final words in ['egg', 'anda', '2 eggs']) {
        await _type(tester, words);
        expect(find.text('Egg'), findsOneWidget, reason: words);
        // No row for any of the ways an egg is made, nor for a raw one.
        for (final name in [
          'Boiled Egg',
          'Boiled Egg White',
          'Masala Omelette',
          'Egg White Omelette',
          'Egg Bhurji',
          'Fried Egg',
          'Egg Curry',
          'Whole Egg (Raw)',
        ]) {
          expect(find.text(name), findsNothing, reason: '$words: $name');
        }
        // Dishes made with egg come under it, and nothing else does.
        expect(find.text('Dishes with egg'), findsOneWidget);
        expect(find.text('Bread Omelette'), findsOneWidget);
        expect(find.text('Egg Roll (Kolkata Style)'), findsOneWidget);
        expect(find.textContaining('Eggplant'), findsNothing);
      }

      // Named by how it's made: the card says so, and nothing comes along
      // that only shares a letter or two.
      await _type(tester, 'egg curry');
      expect(find.text('Egg curry'), findsOneWidget);
      expect(find.byTooltip(RegExp('^Add ')), findsNothing);
      await _type(tester, 'omelette');
      expect(find.text('Omelette'), findsOneWidget);
      expect(find.byTooltip('Add Bread Omelette'), findsOneWidget);
      expect(find.byTooltip(RegExp('^Add ')), findsOneWidget);

      // A dish of its own comes first, then the card.
      await _type(tester, 'egg biryani');
      final dish = tester.getTopLeft(find.text('Egg Biryani (Anda Biryani)'));
      final card = tester.getTopLeft(find.text('Egg'));
      expect(dish.dy, lessThan(card.dy));
    });
  });

  testWidgets('an omelette: how many, plain or masala, and the oil; the next '
      'one starts from it', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _type(tester, 'egg');
      await tester.tap(find.text('Egg'));
      await tester.pumpAndSettle();

      // It opens on two boiled eggs, with nothing else to choose.
      expect(find.text('2 boiled eggs'), findsOneWidget);
      expect(find.text('Cooked in'), findsNothing);
      expect(find.text('Oil'), findsNothing);

      await _tap(tester, _way('Omelette'));
      expect(find.text('Plain omelette with 2 eggs'), findsOneWidget);
      await _tap(tester, find.byTooltip('More eggs'));
      await _tap(tester, find.text('Masala'));
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Butter'));
      expect(find.text('Masala omelette with 3 eggs'), findsOneWidget);
      expect(find.text('Teaspoons of butter'), findsOneWidget);

      // The rest is a tap away.
      expect(find.text('Cheese slice'), findsNothing);
      await _tap(tester, find.text('Add egg whites, cheese and more'));
      await _tap(tester, find.byTooltip('More egg whites'));
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Cheese slice'));
      expect(
        find.text('Masala omelette with 3 eggs and 1 white'),
        findsOneWidget,
      );
      await tester.tap(_add);
      await tester.pumpAndSettle();

      // Back on the search, with it added.
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('1 added to breakfast'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final omelette = (await _meals(tester, db)).single;
      expect(
        omelette.name,
        'Omelette: 3 eggs + 1 white, masala, cheese slice, in 1 tsp butter',
      );
      expect(omelette.foodId, isNull);

      tester
          .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
          .hideCurrentSnackBar();
      await tester.pumpAndSettle();
      await _openLogger(tester);
      await _type(tester, 'egg');
      await tester.tap(find.text('Egg'));
      await tester.pumpAndSettle();
      expect(
        find.text('Masala omelette with 3 eggs and 1 white'),
        findsOneWidget,
      );
      // Its whites and cheese are on show, since it had some.
      expect(find.text('Egg whites'), findsOneWidget);
    });
  });

  testWidgets('a curry asks how many eggs were in it, and its oil', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _type(tester, 'egg curry');
      await tester.tap(find.text('Egg curry'));
      await tester.pumpAndSettle();
      expect(find.text('Eggs in the curry'), findsOneWidget);
      expect(find.text('Add egg whites'), findsNothing);
      await _tap(tester, find.byTooltip('More eggs'));
      expect(find.text('Egg curry with 3 eggs in it'), findsOneWidget);
      await _tap(tester, find.text('Extra'));
      await tester.tap(_add);
      await tester.pumpAndSettle();

      final curry = (await _meals(tester, db)).single;
      expect(curry.foodId, foodIdFor(241));
      expect(curry.name, 'Egg Curry');
      expect(curry.portionUnit, 'egg + gravy');
      expect(curry.portionCount, 3);
      expect(curry.oilLevel, OilLevel.extra);
      // 3 eggs with their gravy, 300 g, and 6 g more oil for each 100 g.
      expect(curry.kcal, closeTo(146 * 3 + 6 * 9 * 3, 1));
    });
  });

  testWidgets('boiled eggs and whites together, from what was typed', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _type(tester, '3 boiled eggs');
      await tester.tap(find.text('Boiled egg'));
      await tester.pumpAndSettle();
      expect(find.text('3 boiled eggs'), findsWidgets);
      await _tap(tester, find.text('Add egg whites'));
      await _tap(tester, find.byTooltip('More egg whites'));
      await _tap(tester, find.byTooltip('More egg whites'));
      // With whites in, the eggs can go down to none, and never both.
      for (var i = 0; i < 3; i++) {
        await _tap(tester, find.byTooltip('Fewer eggs'));
      }
      expect(find.text('2 boiled egg whites'), findsOneWidget);
      await _tap(tester, find.byTooltip('Fewer egg whites'));
      await _tap(tester, find.byTooltip('Fewer egg whites'));
      expect(find.text('1 boiled egg'), findsOneWidget);
      await _tap(tester, find.byTooltip('More egg whites'));
      await tester.tap(_add);
      await tester.pumpAndSettle();
      expect(find.text('2 added to breakfast'), findsOneWidget);

      final meals = await _meals(tester, db);
      expect(
        {for (final m in meals) m.foodId: m.portionCount},
        {foodIdFor(235): 1.0, foodIdFor(236): 1.0},
      );
    });
  });

  testWidgets('an egg had often is one tap to add again, and opens the page', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _seed,
        seedDb: (db) async {
          for (final ago in [1, 2]) {
            await LogRepository(db).logEntry(
              NewMealEntry(
                foodId: foodIdFor(239),
                name: 'Egg Bhurji',
                meal: Meal.breakfast,
                day: DateTime(testNow.year, testNow.month, testNow.day - ago),
                portionUnit: 'egg',
                portionCount: 3,
                oilLevel: OilLevel.low,
                grams: 210,
                kcal: 317,
                proteinG: 22.7,
                carbsG: 8.8,
                fatG: 21.4,
                source: EntrySource.search,
                eatenAt: testNow.subtract(Duration(days: ago)),
              ),
            );
          }
        },
      );
      await _openLogger(tester);
      expect(find.text('Often at breakfast'), findsOneWidget);
      expect(find.byTooltip('Add Egg Bhurji'), findsOneWidget);
      await tester.tap(find.text('Egg Bhurji'));
      await tester.pumpAndSettle();
      expect(find.text('Bhurji made of 3 eggs'), findsOneWidget);
    });
  });

  testWidgets('a quick second tap on Add closes only the Egg page', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _type(tester, 'boiled egg');
      await _tap(tester, find.text('Boiled egg'));
      final at = tester.getCenter(_add);
      await tester.tapAt(at);
      await tester.tapAt(at);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(BottomSheet), findsNothing);
      // The logger is still there for the rest of the meal, with one egg
      // entry, not two.
      expect(_search(), findsOneWidget);
      expect(await _meals(tester, db), hasLength(1));
    });
  });

  testWidgets('eggs are on the plate for those who eat them', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _tap(tester, find.widgetWithText(ChoiceChip, 'Protein'));
      expect(find.text('Egg'), findsOneWidget);
      expect(find.text('Paneer'), findsOneWidget);
      expect(find.text('Chicken'), findsNothing);
      // The ways it's made are on its page, not rows of their own.
      expect(find.byTooltip('Add Boiled Egg'), findsNothing);
      expect(find.byTooltip('Add Egg Curry'), findsNothing);
      await tester.tap(find.text('Egg'));
      await tester.pumpAndSettle();
      expect(find.text('How was it made?'), findsOneWidget);
    });
  });
}
