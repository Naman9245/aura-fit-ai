import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/thali.dart';
import 'package:clock/clock.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late FoodRepository foods;
  late LogRepository logs;
  final now = DateTime(2026, 11, 29, 13);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    foods = FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    );
    logs = LogRepository(db);
  });

  tearDown(() => db.close());

  Future<FoodItem> food(int number) async =>
      (await foods.byId(foodIdFor(number)))!;

  Future<void> log(
    int number,
    Meal meal, {
    required int daysAgo,
    String unit = 'katori',
    double count = 1,
    OilLevel? oil,
  }) => logs.logEntry(
    NewMealEntry(
      foodId: foodIdFor(number),
      name: 'food $number',
      meal: meal,
      day: DateTime(now.year, now.month, now.day - daysAgo),
      portionUnit: unit,
      portionCount: count,
      oilLevel: oil,
      grams: 100,
      kcal: 100,
      proteinG: 5,
      carbsG: 10,
      fatG: 3,
      eatenAt: now.subtract(Duration(days: daysAgo)),
      source: EntrySource.search,
    ),
  );

  test('every thali food is in the catalogue, and fits the diet', () async {
    for (final part in ThaliPart.values) {
      final ids = thaliFoodIds(part, null);
      expect(ids, isNotEmpty, reason: part.label);
      for (final id in ids) {
        expect(await foods.byId(id), isNotNull, reason: '$part $id');
      }
      // Something for every diet in every part of the plate.
      for (final diet in DietType.values) {
        expect(thaliFoodIds(part, diet), isNotEmpty, reason: '$part $diet');
      }
    }
    final vegProtein = thaliFoodIds(ThaliPart.protein, DietType.veg);
    expect(vegProtein, isNot(contains(foodIdFor(246)))); // chicken curry
    expect(vegProtein, isNot(contains(foodIdFor(235)))); // boiled egg
    expect(
      thaliFoodIds(ThaliPart.protein, DietType.egg),
      contains(foodIdFor(235)),
    );
    expect(
      thaliFoodIds(ThaliPart.sides, DietType.vegan),
      isNot(contains(foodIdFor(47))), // curd
    );
  });

  test('a food starts as last logged, unless that unit is gone', () async {
    final phulka = await food(121);
    // Never logged: its usual medium roti.
    expect(startPortion(phulka, null), (
      unit: 'medium roti',
      count: 1,
      oil: phulka.defaultOil,
    ));
    // Last time: 3 small rotis, low oil.
    expect(
      startPortion(
        phulka,
        const LastPortion(unit: 'small roti', count: 3, oil: OilLevel.low),
      ),
      (unit: 'small roti', count: 3, oil: OilLevel.low),
    );
    // Logged as "piece" before breads came in sizes: back to medium.
    expect(
      startPortion(phulka, const LastPortion(unit: 'piece', count: 2)).unit,
      'medium roti',
    );
    // Grams stay grams.
    expect(startPortion(phulka, const LastPortion(unit: 'g', count: 150)), (
      unit: 'g',
      count: 150.0,
      oil: phulka.defaultOil,
    ));
  });

  test(
    'the last portion of each food, and the usual foods of a meal',
    () async {
      await withClock(Clock.fixed(now), () async {
        await log(121, Meal.lunch, daysAgo: 3, unit: 'medium roti', count: 2);
        await log(121, Meal.lunch, daysAgo: 1, unit: 'small roti', count: 3);
        await log(169, Meal.lunch, daysAgo: 2);
        await log(169, Meal.lunch, daysAgo: 1);
        await log(169, Meal.lunch, daysAgo: 5);
        await log(47, Meal.lunch, daysAgo: 1);
        await log(235, Meal.breakfast, daysAgo: 1, unit: 'egg', count: 6);
        // Too long ago to be usual.
        await log(147, Meal.lunch, daysAgo: 90);

        final last = await logs.watchLastPortions().first;
        expect(last[foodIdFor(121)]!.unit, 'small roti');
        expect(last[foodIdFor(121)]!.count, 3);
        expect(last[foodIdFor(235)]!.count, 6);

        // Dal three times, roti twice, curd once; rice is too old.
        expect(await logs.watchUsualFoods(Meal.lunch).first, [
          foodIdFor(169),
          foodIdFor(121),
          foodIdFor(47),
        ]);
        expect(await logs.watchUsualFoods(Meal.breakfast).first, [
          foodIdFor(235),
        ]);
        expect(await logs.watchUsualFoods(Meal.dinner).first, isEmpty);
      });
    },
  );
}
