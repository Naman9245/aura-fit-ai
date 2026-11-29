import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/thali.dart';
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
    diet: DietType.veg,
  ),
);

Finder _search() =>
    find.widgetWithText(TextField, 'Search Indian foods & staples');

Future<void> _openLogger(WidgetTester tester) async {
  await tester.tap(find.text('Log food'));
  await tester.pumpAndSettle();
}

Future<void> _type(WidgetTester tester, String words) async {
  await tester.enterText(_search(), words);
  await tester.pumpAndSettle();
}

/// Closes the sheet showing [text].
Future<void> _closeSheet(WidgetTester tester, String text) async {
  Navigator.of(tester.element(find.text(text))).pop();
  await tester.pumpAndSettle();
}

Future<List<MealEntryRow>> _meals(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(
      () =>
          (db.select(db.mealEntries)..where((m) => m.deletedAt.isNull())).get(),
    ))!;

void main() {
  testWidgets(
    'eggs are one card; inside, every way, + to add, and an omelette built '
    'from what went in, remembered next time',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
        await _openLogger(tester);

        // Just "egg": the card, not a list of eggs.
        await _type(tester, 'egg');
        expect(find.text('Eggs'), findsOneWidget);
        expect(find.textContaining('or build your omelette'), findsOneWidget);
        expect(find.text('Boiled Whole Egg'), findsNothing);
        expect(find.text('Egg Curry (AndaTari)'), findsNothing);
        expect(find.textContaining('Eggplant'), findsNothing);
        expect(
          find.byTooltip('Add Amul High Protein Buttermilk'),
          findsNothing,
        );

        // "boiled egg": the card, then the boiled ones, and not the bread
        // omelette people took for a boiled egg.
        await _type(tester, 'boiled egg');
        expect(find.text('Eggs'), findsOneWidget);
        expect(find.text('Boiled Whole Egg'), findsOneWidget);
        expect(find.text('Boiled Egg White'), findsOneWidget);
        expect(find.textContaining('Bread Omelette'), findsNothing);
        expect(find.textContaining('Bread Toast'), findsNothing);

        // Every way, under headings.
        await _type(tester, 'anda');
        await tester.tap(find.text('Eggs'));
        await tester.pumpAndSettle();
        expect(find.text('EGGS'), findsOneWidget);
        expect(find.text('JUST EGGS'), findsOneWidget);
        await tester.tap(find.byTooltip('Add Boiled Whole Egg'));
        await tester.pumpAndSettle();
        expect(find.text('Added'), findsOneWidget);

        // Build an omelette: 3 eggs, onion, in a teaspoon of oil.
        await tester.tap(find.text('Build your omelette'));
        await tester.pumpAndSettle();
        expect(find.text('BUILD YOUR OMELETTE'), findsOneWidget);
        expect(
          find.text('Saved as "Omelette: 2 eggs, plain, in 1 tsp oil"'),
          findsOneWidget,
        );
        await tester.tap(find.byTooltip('More whole eggs'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilterChip, 'Onion'));
        await tester.pumpAndSettle();
        expect(
          find.text('Saved as "Omelette: 3 eggs, onion, in 1 tsp oil"'),
          findsOneWidget,
        );
        await tester.tap(find.text('Add to breakfast'));
        await tester.pumpAndSettle();
        // Back on the eggs, with the omelette added too.
        expect(find.text('EGGS'), findsOneWidget);
        expect(find.text('Added'), findsNWidgets(2));
        await _closeSheet(tester, 'EGGS');

        expect(find.text('2 added to breakfast'), findsOneWidget);
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        final meals = await _meals(tester, db);
        expect(meals, hasLength(2));
        final egg = meals.singleWhere((m) => m.foodId == foodIdFor(235));
        expect(egg.portionUnit, 'egg');
        final omelette = meals.singleWhere((m) => m.foodId == null);
        expect(omelette.name, 'Omelette: 3 eggs, onion, in 1 tsp oil');
        expect(omelette.portionUnit, 'omelette');
        // 3 raw eggs (143 kcal per 100 g), 30 g onion, 1 tsp oil.
        expect(omelette.kcal, closeTo(143 * 1.5 + 12 + 884 * 0.045, 0.5));

        // Next time, the builder starts from that omelette.
        tester
            .state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger))
            .hideCurrentSnackBar();
        await tester.pumpAndSettle();
        await _openLogger(tester);
        await _type(tester, 'omelette');
        await tester.tap(find.text('Eggs'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Build your omelette'));
        await tester.pumpAndSettle();
        expect(
          find.text('Saved as "Omelette: 3 eggs, onion, in 1 tsp oil"'),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets('chicken built by raw weight counts the raw chicken', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.today, seed: _seed);
      await _openLogger(tester);
      await _type(tester, 'chicken');
      expect(find.text('Chicken'), findsOneWidget);
      await tester.tap(find.text('Chicken'));
      await tester.pumpAndSettle();
      expect(find.text('PLAIN & GRILLED'), findsOneWidget);
      await tester.tap(find.text('Build your chicken'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Raw weight'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('More chicken'));
      await tester.tap(find.byTooltip('More chicken'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'No oil'));
      await tester.pumpAndSettle();
      expect(
        find.text('Saved as "Chicken breast: 200 g raw, no oil"'),
        findsOneWidget,
      );
      expect(find.textContaining('about 146 g cooked'), findsOneWidget);
      await tester.tap(find.text('Add to breakfast'));
      await tester.pumpAndSettle();
      await _closeSheet(tester, 'CHICKEN');
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      final chicken = (await _meals(tester, db)).single;
      expect(chicken.name, 'Chicken breast: 200 g raw, no oil');
      // Raw breast: 120 kcal and 22.5 g protein per 100 g.
      expect(chicken.kcal, closeTo(240, 0.5));
      expect(chicken.proteinG, closeTo(45, 0.1));
      expect(chicken.grams, closeTo(146, 0.5));
    });
  });

  testWidgets(
    'the thali\'s protein row opens with the families the diet eats',
    (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(tester, startAt: Routes.today, seed: _seed);
        await _openLogger(tester);
        await tester.ensureVisible(find.widgetWithText(ChoiceChip, 'Protein'));
        await tester.tap(find.widgetWithText(ChoiceChip, 'Protein'));
        await tester.pumpAndSettle();
        // Vegetarian: paneer, not eggs or chicken.
        expect(find.text('Paneer'), findsOneWidget);
        expect(find.text('Eggs'), findsNothing);
        expect(find.text('Chicken'), findsNothing);
        expect(find.text('Soya Chunks Sabzi / Curry'), findsOneWidget);
        // Paneer bhurji is inside the paneer card now.
        expect(find.text('Paneer Bhurji'), findsNothing);

        await tester.tap(find.text('Paneer'));
        await tester.pumpAndSettle();
        expect(find.text('PANEER'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('Paneer Bhurji'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(find.text('Paneer Bhurji'), findsOneWidget);
      });
    },
  );
}
