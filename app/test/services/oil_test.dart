import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/oil.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // By name, so the tests say which dish they mean.
  late Map<String, FoodItem> foods;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    );
    foods = {for (final food in await repo.allFoods()) food.name: food};
    await db.close();
  });

  test('the app asks about oil for what’s cooked in it', () {
    const asked = [
      'Phulka / Plain Roti',
      'Plain Paratha (Tawa)',
      'Aloo Gobhi (Dry)',
      'Sukhi Aloo ki Sabzi (Dry Potato)',
      'Kundru ki Sabzi (Ivy Gourd / Tindora)',
      'Egg Curry',
      'Machher Jhol (Light Fish Curry)',
      'Samosa (Aloo)',
      'Keema Pav (Plate)',
    ];
    for (final name in asked) {
      expect(foods[name]?.hasOilChoice, isTrue, reason: name);
    }
  });

  test('and not for tea, sweets, fruit, eggs in water or bought food', () {
    const never = [
      'Masala Chai (Home Milk Tea, 1 tsp Sugar)',
      'Rasgulla',
      'Boiled Egg',
      'Mango Lassi',
      'Paneer (Fresh Cow Milk)',
      'Avocado',
      'Veg Puff (Patties)',
      'Classic Sweetened Peanut Butter (Sundrop / MyFitness)',
    ];
    for (final name in never) {
      final food = foods[name];
      expect(food, isNotNull, reason: name);
      expect(food!.hasOilChoice, isFalse, reason: name);
      // An entry from before may still carry a choice: it changes nothing.
      final plain = food.calculate(unit: 'g', count: 100, oilLevel: null);
      for (final level in OilLevel.values) {
        final chosen = food.calculate(unit: 'g', count: 100, oilLevel: level);
        expect(chosen.kcal, plain.kcal, reason: '$name, ${level.name}');
        expect(chosen.fatG, plain.fatG, reason: '$name, ${level.name}');
      }
    }
  });

  test('peanut butter is no butter', () {
    bool asks(String note) => asksForOil(assumption: note, source: 'recipe');
    expect(asks('Bread with 1 tbsp peanut butter and a banana'), isFalse);
    expect(asks('Two slices toasted with 1 tsp butter'), isTrue);
    expect(asks('Boiled rajma in a gravy with 1 tsp oil'), isTrue);
    expect(asks('30 g wheat atta, no ghee'), isTrue);
    expect(asksForOil(assumption: 'Fried in oil', source: 'label'), isFalse);
  });

  test('a curry’s oil is counted once, a dry roti’s only when chosen', () {
    double kcal(String name, OilLevel level) =>
        foods[name]!.calculate(unit: 'g', count: 100, oilLevel: level).kcal;

    // "Boiled eggs in home masala gravy with oil" has its oil already.
    final curry = foods['Egg Curry']!;
    expect(curry.defaultOil, OilLevel.home);
    expect(kcal('Egg Curry', OilLevel.home), curry.kcalPer100g);
    expect(kcal('Egg Curry', OilLevel.low), lessThan(curry.kcalPer100g));
    expect(kcal('Egg Curry', OilLevel.extra), greaterThan(curry.kcalPer100g));

    final roti = foods['Phulka / Plain Roti']!;
    expect(roti.defaultOil, OilLevel.low);
    expect(kcal('Phulka / Plain Roti', OilLevel.low), roti.kcalPer100g);
    expect(
      kcal('Phulka / Plain Roti', OilLevel.home),
      greaterThan(roti.kcalPer100g),
    );
  });
}
