import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/dish_builder.dart';
import 'package:aurafit/services/food_families.dart';
import 'package:aurafit/services/thali.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Map<String, FoodItem> foods;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    );
    foods = {for (final food in await repo.allFoods()) food.id: food};
    await db.close();
  });

  group('families', () {
    test('every food in a family is in the catalogue, once', () {
      for (final family in FoodFamily.values) {
        final ids = family.foodIds;
        expect(ids.toSet(), hasLength(ids.length), reason: family.label);
        for (final id in ids) {
          expect(foods[id], isNotNull, reason: '${family.label} $id');
        }
      }
    });

    test('every egg, chicken and paneer dish in the catalogue is in its '
        'family', () {
      final words = {
        FoodFamily.eggs: RegExp(r'\b(egg|eggs|anda|omelette)\b'),
        FoodFamily.chicken: RegExp(r'\bchicken\b'),
        FoodFamily.paneer: RegExp(r'\bpaneer\b'),
      };
      // Not eggs: the vegetable, and mayonnaise made without them.
      const notEggs = {77, 406};
      for (final food in foods.values) {
        final name = food.name.toLowerCase();
        final number = int.parse(food.id.split('-').last, radix: 16);
        for (final MapEntry(key: family, value: word) in words.entries) {
          if (!word.hasMatch(name) || notEggs.contains(number)) continue;
          expect(family.foodIds, contains(food.id), reason: food.name);
        }
      }
    });

    test('a family fits the diets that eat it', () {
      expect(FoodFamily.eggs.fits(DietType.egg), isTrue);
      expect(FoodFamily.eggs.fits(DietType.veg), isFalse);
      expect(FoodFamily.chicken.fits(DietType.egg), isFalse);
      expect(FoodFamily.chicken.fits(DietType.nonVeg), isTrue);
      expect(FoodFamily.paneer.fits(DietType.veg), isTrue);
      expect(FoodFamily.paneer.fits(DietType.vegan), isFalse);
    });

    test('searches call up their family', () {
      void expectFamily(String query, FoodFamily? family, {bool? only}) {
        final found = familyFor(query);
        expect(found?.family, family, reason: query);
        if (only != null) expect(found?.only, only, reason: query);
      }

      expectFamily('egg', FoodFamily.eggs, only: true);
      expectFamily('Anda', FoodFamily.eggs, only: true);
      expectFamily('ande', FoodFamily.eggs, only: true);
      expectFamily('omelette', FoodFamily.eggs, only: true);
      expectFamily('boiled egg', FoodFamily.eggs, only: false);
      expectFamily('egg curry', FoodFamily.eggs, only: false);
      expectFamily('chicken', FoodFamily.chicken, only: true);
      expectFamily('murgh makhani', FoodFamily.chicken, only: false);
      expectFamily('chicken 65', FoodFamily.chicken, only: false);
      expectFamily('paneer', FoodFamily.paneer, only: true);
      expectFamily('panir tikka', FoodFamily.paneer, only: false);
      // Still being typed.
      expectFamily('chic', FoodFamily.chicken, only: true);
      expectFamily('pane', FoodFamily.paneer, only: true);
      // Not these.
      expectFamily('ch', null);
      expectFamily('pani puri', null);
      expectFamily('rice and', null);
      expectFamily('eggplant', null);
      expectFamily('dal', null);
      expectFamily('', null);
    });
  });

  group('omelette', () {
    test('a plain omelette is just its eggs and the fat', () {
      final dish = const OmeletteBuild(
        eggs: 2,
        fat: CookingFat.none,
      ).build(foods)!;
      final egg = foods[foodIdFor(51)]!.calculate(
        unit: 'egg',
        count: 2,
        oilLevel: null,
      );
      expect(dish.nutrients.kcal, closeTo(egg.kcal, 0.01));
      expect(dish.nutrients.proteinG, closeTo(egg.proteinG, 0.01));
      expect(dish.name, 'Omelette: 2 eggs, plain, no oil');
      expect(dish.unit, 'omelette');
    });

    test('what went in and the fat add up', () {
      const plain = OmeletteBuild(eggs: 2, whites: 1, fat: CookingFat.none);
      final full = plain.copyWith(
        addIns: {AddIn.onion, AddIn.cheese},
        fat: CookingFat.butter,
        tsp: 1,
      );
      final a = plain.build(foods)!.nutrients;
      final b = full.build(foods)!.nutrients;
      final onion = foods[foodIdFor(65)]!.calculate(
        unit: 'g',
        count: 30,
        oilLevel: null,
      );
      final cheese = foods[foodIdFor(337)]!.calculate(
        unit: 'g',
        count: 20,
        oilLevel: null,
      );
      final butter = foods[foodIdFor(339)]!.calculate(
        unit: 'tsp',
        count: 1,
        oilLevel: null,
      );
      expect(
        b.kcal,
        closeTo(a.kcal + onion.kcal + cheese.kcal + butter.kcal, 0.01),
      );
      expect(b.grams, closeTo(50 * 2 + 33 + 30 + 20 + 5, 0.01));
      expect(
        full.name,
        'Omelette: 2 eggs + 1 white, onion, cheese slice, in 1 tsp butter',
      );
    });

    test('an omelette reads back from its name', () {
      final builds = [
        const OmeletteBuild(),
        const OmeletteBuild(eggs: 1, fat: CookingFat.none),
        const OmeletteBuild(eggs: 0, whites: 3, fat: CookingFat.ghee, tsp: 0.5),
        OmeletteBuild(
          eggs: 6,
          whites: 8,
          addIns: AddIn.values.toSet(),
          tsp: 2.5,
        ),
        for (final addIn in AddIn.values)
          OmeletteBuild(eggs: 3, addIns: {addIn}, fat: CookingFat.butter),
      ];
      for (final build in builds) {
        final back = OmeletteBuild.parse(build.name);
        expect(back, isNotNull, reason: build.name);
        expect(back!.name, build.name);
        expect(back.addIns, build.addIns);
      }
      expect(OmeletteBuild.parse('Masala Omelette (2 Eggs)'), isNull);
      expect(OmeletteBuild.parse('Omelette: 9 eggs, plain, no oil'), isNull);
      expect(OmeletteBuild.parse('Omelette: 2 eggs, bacon, no oil'), isNull);
    });

    test('no eggs and no whites is no omelette', () {
      expect(const OmeletteBuild(eggs: 0).build(foods), isNull);
    });
  });

  group('chicken and paneer', () {
    test('raw or cooked, the same chicken has the same numbers', () {
      const cooked = CutBuild(
        cut: Cut.chickenBreast,
        grams: 146,
        fat: CookingFat.none,
      );
      final raw = cooked.copyWith(grams: 200, raw: true);
      final a = cooked.build(foods)!.nutrients;
      final b = raw.build(foods)!.nutrients;
      expect(a.kcal, closeTo(b.kcal, 1));
      expect(a.proteinG, closeTo(b.proteinG, 0.2));
      // Cooked breast is about 165 kcal and 31 g protein per 100 g.
      expect(a.kcal / 146 * 100, closeTo(165, 3));
      expect(a.proteinG / 146 * 100, closeTo(31, 1));
      expect(b.grams, closeTo(146, 0.5));
      expect(raw.name, 'Chicken breast: 200 g raw, no oil');
      expect(cooked.name, 'Chicken breast: 146 g cooked, no oil');
    });

    test('paneer by weight, and its fat', () {
      const paneer = CutBuild(
        cut: Cut.paneer,
        grams: 100,
        fat: CookingFat.ghee,
      );
      final dish = paneer.build(foods)!;
      final ghee = foods[foodIdFor(61)]!.calculate(
        unit: 'tsp',
        count: 1,
        oilLevel: null,
      );
      expect(dish.nutrients.kcal, closeTo(265 + ghee.kcal, 0.01));
      expect(dish.nutrients.proteinG, closeTo(18.3, 0.01));
      expect(dish.name, 'Paneer: 100 g, in 1 tsp ghee');
      expect(dish.unit, 'serving');
    });

    test('a cut reads back from its name', () {
      final builds = [
        for (final cut in Cut.values)
          for (final fat in CookingFat.values)
            CutBuild(cut: cut, grams: 175, raw: cut.isChicken, fat: fat),
        const CutBuild(cut: Cut.chickenThigh, grams: 25, tsp: 1.5),
        const CutBuild(cut: Cut.lowFatPaneer, grams: 600),
      ];
      for (final build in builds) {
        final back = CutBuild.parse(build.name);
        expect(back, isNotNull, reason: build.name);
        expect(back!.name, build.name);
      }
      expect(CutBuild.parse('Paneer: 100 g raw, no oil'), isNull);
      expect(CutBuild.parse('Chicken breast: 100 g, no oil'), isNull);
      expect(CutBuild.parse('Paneer Tikka'), isNull);
    });
  });

  test('the last built dish is found by its name', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final logs = LogRepository(db);
    Future<void> log(String name, int hour) => logs.logEntry(
      NewMealEntry(
        name: name,
        meal: Meal.breakfast,
        day: DateTime(2026, 11, 29),
        grams: 100,
        kcal: 100,
        proteinG: 10,
        carbsG: 1,
        fatG: 5,
        source: EntrySource.manual,
        eatenAt: DateTime(2026, 11, 29, hour),
      ),
    );
    await log('Omelette: 2 eggs, plain, no oil', 8);
    await log('Omelette: 3 eggs, onion, in 1 tsp oil', 9);
    await log('Paneer: 100 g, no oil', 10);
    expect(
      await logs.lastBuiltName([OmeletteBuild.prefix]),
      'Omelette: 3 eggs, onion, in 1 tsp oil',
    );
    expect(
      await logs.lastBuiltName(CutBuild.prefixesFor(Cut.paneers)),
      'Paneer: 100 g, no oil',
    );
    expect(await logs.lastBuiltName(CutBuild.prefixesFor(Cut.chicken)), isNull);
  });
}
