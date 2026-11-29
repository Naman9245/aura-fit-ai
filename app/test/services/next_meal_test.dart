import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/next_meal.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, FoodItem> foods;
  final day = DateTime(2026, 11, 29);

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    );
    foods = {for (final food in await repo.allFoods()) food.id: food};
    await db.close();
  });

  NextMealPlan? plan(
    Meal meal, {
    DietType? diet = DietType.veg,
    Set<Meal> logged = const {},
    double eatenKcal = 0,
    int targetKcal = 2000,
    double eatenProteinG = 0,
    int targetProteinG = 100,
    Set<String> today = const {},
  }) => suggestMeals(
    meal: meal,
    day: day,
    foods: foods,
    diet: diet,
    logged: logged,
    eatenKcal: eatenKcal,
    targetKcal: targetKcal,
    eatenProteinG: eatenProteinG,
    targetProteinG: targetProteinG,
    today: today,
  );

  test('every suggested food and portion is in the catalogue', () {
    for (final (id, unit) in suggestionPortions()) {
      final food = foods[id];
      expect(food, isNotNull, reason: id);
      expect(food!.portions.map((p) => p.unit), contains(unit), reason: id);
    }
  });

  test('the next meal is the first one not logged yet', () {
    expect(nextMeal(current: Meal.breakfast, logged: {}), Meal.breakfast);
    expect(
      nextMeal(current: Meal.breakfast, logged: {Meal.breakfast}),
      Meal.lunch,
    );
    expect(
      nextMeal(current: Meal.snack, logged: {Meal.breakfast, Meal.snack}),
      Meal.dinner,
    );
    expect(nextMeal(current: Meal.dinner, logged: {Meal.dinner}), isNull);
  });

  test('each meal gets its share of what\'s left', () {
    // Lunch with nothing eaten: 35 of the 75 left for lunch, snack, dinner.
    final lunch = plan(Meal.lunch)!;
    expect(lunch.kcalBudget, closeTo(2000 * 35 / 75, 1));
    expect(lunch.proteinBudgetG, closeTo(100 * 35 / 75, 1));
    // Dinner takes all that's left.
    final dinner = plan(
      Meal.dinner,
      logged: {Meal.breakfast, Meal.lunch, Meal.snack},
      eatenKcal: 1350,
      eatenProteinG: 60,
    )!;
    expect(dinner.kcalBudget, 650);
    expect(dinner.proteinBudgetG, 40);
  });

  test('three different meals, never over what\'s left', () {
    for (final diet in [...DietType.values, null]) {
      for (final meal in Meal.inDayOrder) {
        for (final left in [300.0, 600.0, 900.0]) {
          final p = plan(
            meal,
            diet: diet,
            logged: {...Meal.inDayOrder.where((m) => m != meal)},
            eatenKcal: 2000 - left,
            eatenProteinG: 50,
          );
          final reason = '$diet $meal $left';
          expect(p, isNotNull, reason: reason);
          expect(p!.suggestions, hasLength(3), reason: reason);
          expect(
            p.suggestions.map((s) => s.title).toSet(),
            hasLength(3),
            reason: reason,
          );
          for (final s in p.suggestions) {
            expect(s.kcal, lessThanOrEqualTo(left * 1.1 + 25), reason: reason);
            expect(s.dishes, isNotEmpty, reason: reason);
            expect(s.line, isNotEmpty, reason: reason);
          }
        }
      }
    }
  });

  test('suggestions keep to the diet', () {
    const meat = ['chicken', 'fish', 'mutton', 'prawn', 'keema'];
    const egg = ['egg', 'omelette'];
    const dairy = [
      'paneer',
      'curd',
      'dahi',
      'milk',
      'chai',
      'chaas',
      'buttermilk',
      'ghee',
      'yogurt',
      'raita',
    ];
    for (final meal in Meal.inDayOrder) {
      for (final left in [300.0, 700.0]) {
        Iterable<String> names(DietType diet) => [
          for (final s in plan(
            meal,
            diet: diet,
            eatenKcal: 2000 - left,
            logged: {...Meal.inDayOrder.where((m) => m != meal)},
          )!.suggestions)
            for (final d in s.dishes) d.food.name.toLowerCase(),
        ];
        for (final name in names(DietType.veg)) {
          expect(meat.any(name.contains), isFalse, reason: name);
          expect(egg.any(name.contains), isFalse, reason: name);
        }
        for (final name in names(DietType.egg)) {
          expect(meat.any(name.contains), isFalse, reason: name);
        }
        for (final name in names(DietType.vegan)) {
          expect(meat.any(name.contains), isFalse, reason: name);
          expect(egg.any(name.contains), isFalse, reason: name);
          expect(dairy.any(name.contains), isFalse, reason: name);
        }
      }
    }
  });

  test('a big protein gap brings protein-rich meals first', () {
    final dinner = plan(
      Meal.dinner,
      diet: DietType.nonVeg,
      logged: {Meal.breakfast, Meal.lunch, Meal.snack},
      eatenKcal: 1300,
      eatenProteinG: 40,
    )!;
    expect(dinner.suggestions.first.proteinG, greaterThanOrEqualTo(25));
  });

  test('portions grow to fill a bigger budget', () {
    final small = plan(
      Meal.dinner,
      logged: {Meal.breakfast, Meal.lunch, Meal.snack},
      eatenKcal: 1600,
    )!;
    final big = plan(
      Meal.dinner,
      logged: {Meal.breakfast, Meal.lunch, Meal.snack},
      eatenKcal: 1100,
    )!;
    double average(NextMealPlan p) =>
        p.suggestions.fold<double>(0, (sum, s) => sum + s.kcal) /
        p.suggestions.length;
    expect(average(big), greaterThan(average(small) + 150));
  });

  test('foods already eaten today come lower', () {
    final first = plan(Meal.dinner, logged: {Meal.lunch})!.suggestions.first;
    final again = plan(
      Meal.dinner,
      logged: {Meal.lunch},
      today: {for (final d in first.dishes) d.food.id},
    )!.suggestions.first;
    expect(again.title, isNot(first.title));
  });

  test('too little left, or over: no suggestions', () {
    expect(plan(Meal.dinner, eatenKcal: 1900), isNull);
    expect(plan(Meal.dinner, eatenKcal: 2300), isNull);
  });

  test('a suggestion becomes entries for the meal and day', () {
    final suggestion = plan(Meal.lunch)!.suggestions.first;
    final entries = [
      for (final d in suggestion.dishes) d.entry(meal: Meal.lunch, day: day),
    ];
    expect(entries.every((e) => e.meal == Meal.lunch), isTrue);
    expect(entries.every((e) => e.foodId != null), isTrue);
    expect(
      entries.fold<double>(0, (sum, e) => sum + e.kcal),
      closeTo(suggestion.kcal, 0.01),
    );
  });
}
