import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/dish_builder.dart';
import 'package:aurafit/services/egg.dart';
import 'package:aurafit/services/thali.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

final _day = DateTime(2026, 12, 24);

PastEntry _past(
  int? food,
  double count, {
  String unit = 'egg',
  String name = '',
  OilLevel? oil,
  DateTime? at,
}) => PastEntry(
  foodId: food == null ? null : foodIdFor(food),
  name: name,
  unit: unit,
  count: count,
  oil: oil,
  eatenAt: at ?? _day,
);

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

  double kcal(EggChoice choice) => choice.nutrients(foods)!.kcal;

  group('in the catalogue', () {
    test('every way is there, counted by the egg', () {
      for (final way in EggWay.values) {
        final number = way.food;
        if (number == null) continue;
        final food = foods[foodIdFor(number)]!;
        expect(
          food.portions.map((p) => p.unit),
          contains(way.unit),
          reason: way.label,
        );
      }
      expect(
        foods[foodIdFor(boiledWhite)]!.portions.map((p) => p.unit),
        contains('egg white'),
      );
      for (final id in eggPageFoods) {
        expect(foods[id], isNotNull);
      }
    });

    test('no egg says how many eggs in its name', () {
      for (final id in [
        ...eggPageFoods,
        for (final number in eggDishes) foodIdFor(number),
      ]) {
        expect(foods[id]!.name, isNot(matches(RegExp(r'\d'))));
      }
    });

    test('every dish with egg in its name is on the page or under it', () {
      final known = {
        ...eggPageFoods,
        for (final number in eggDishes) foodIdFor(number),
        // Raw eggs, found when raw ones are asked for.
        for (final number in [51, 52, 53]) foodIdFor(number),
        // Not eggs: the vegetable, and mayonnaise made without them.
        for (final number in [77, 406]) foodIdFor(number),
      };
      final word = RegExp(r'\b(egg|eggs|anda|omelette|eggless)\b');
      for (final food in foods.values) {
        if (word.hasMatch(food.name.toLowerCase())) {
          expect(known, contains(food.id), reason: food.name);
        }
      }
      expect(eggDishes.toSet(), hasLength(eggDishes.length));
    });
  });

  group('numbers', () {
    test('boiled eggs are only eggs', () {
      expect(kcal(const EggChoice(eggs: 1)), closeTo(77.5, 0.5));
      expect(kcal(const EggChoice(eggs: 3)), closeTo(232.5, 0.5));
    });

    test('whites boiled along are their own entry', () {
      final entries = const EggChoice(
        eggs: 2,
        whites: 3,
      ).entries(foods, meal: Meal.breakfast, day: _day);
      expect(entries.map((e) => e.foodId), [foodIdFor(235), foodIdFor(236)]);
      expect(entries.map((e) => e.portionCount), [2, 3]);
      expect(entries.map((e) => e.portionUnit), ['egg', 'egg white']);
      // A boiled egg has no oil to choose.
      expect(entries.map((e) => e.oilLevel), [null, null]);
    });

    test('a curry counts its oil once', () {
      const curry = EggChoice(way: EggWay.curry, eggs: 2);
      expect(kcal(curry), closeTo(292, 1));
      expect(kcal(curry.copyWith(oil: OilLevel.low)), lessThan(kcal(curry)));
      expect(
        kcal(curry.copyWith(oil: OilLevel.extra)),
        greaterThan(kcal(curry)),
      );
      final entry = curry.entries(foods, meal: Meal.dinner, day: _day).single;
      expect(entry.foodId, foodIdFor(241));
      expect(entry.portionUnit, 'egg + gravy');
      expect(entry.portionCount, 2);
      expect(entry.oilLevel, OilLevel.home);
    });

    test('whites set for boiled eggs don’t end up in a curry', () {
      const boiled = EggChoice(eggs: 1, whites: 4);
      final curry = boiled.copyWith(way: EggWay.curry);
      expect(curry.countedWhites, 0);
      expect(curry.entries(foods, meal: Meal.dinner, day: _day), hasLength(1));
      expect(curry.fewestEggs, 1);
      expect(boiled.fewestEggs, 0);
      expect(
        const EggChoice(way: EggWay.curry, eggs: 0, whites: 4).valid,
        isFalse,
      );
    });

    test('an omelette is worked out from what went in', () {
      const plain = EggChoice(
        way: EggWay.omelette,
        eggs: 2,
        fat: CookingFat.none,
      );
      expect(kcal(plain), closeTo(143, 0.5));
      final masala = plain.copyWith(
        addIns: AddIn.masala,
        fat: CookingFat.oil,
        tsp: 1,
      );
      expect(kcal(masala), closeTo(200, 1));
      final entry = masala
          .entries(foods, meal: Meal.breakfast, day: _day)
          .single;
      expect(entry.foodId, isNull);
      expect(entry.name, 'Omelette: 2 eggs, masala, in 1 tsp oil');
      // The catalogue's own masala omelette, which the AI and meal ideas
      // use, says the same.
      final listed = foods[foodIdFor(masalaOmelette)]!.calculate(
        unit: 'egg',
        count: 2,
        oilLevel: OilLevel.home,
      );
      expect(listed.kcal, closeTo(kcal(masala), 4));
      expect(listed.proteinG, closeTo(entry.proteinG, 0.5));
    });

    test('nothing in it, or no foods yet, adds nothing', () {
      const none = EggChoice(eggs: 0);
      expect(none.entries(foods, meal: Meal.snack, day: _day), isEmpty);
      expect(none.nutrients(foods), isNull);
      expect(const EggChoice().nutrients(const {}), isNull);
    });
  });

  test('it says what was had', () {
    String of(EggChoice c) => c.sentence;
    expect(of(const EggChoice(eggs: 1)), '1 boiled egg');
    expect(of(const EggChoice(whites: 1)), '2 boiled eggs and 1 white');
    expect(of(const EggChoice(eggs: 0, whites: 3)), '3 boiled egg whites');
    const omelette = EggChoice(way: EggWay.omelette, whites: 2);
    expect(of(omelette), 'Plain omelette with 2 eggs and 2 whites');
    expect(
      of(omelette.copyWith(whites: 0, addIns: AddIn.masala)),
      'Masala omelette with 2 eggs',
    );
    expect(
      of(omelette.copyWith(eggs: 1, whites: 0, addIns: {AddIn.cheese})),
      'Omelette with 1 egg',
    );
    expect(
      of(const EggChoice(way: EggWay.curry, whites: 5)),
      'Egg curry with 2 eggs in it',
    );
    expect(
      of(const EggChoice(way: EggWay.bhurji, eggs: 1)),
      'Bhurji made of 1 egg',
    );
    expect(of(const EggChoice(way: EggWay.fried)), '2 fried eggs');
  });

  group('what a search asks for', () {
    void expectAsk(
      String query, {
      EggWay? way,
      int? count,
      bool whites = false,
      Set<AddIn>? addIns,
      bool only = true,
    }) {
      final ask = eggAskFor(query);
      expect(ask, isNotNull, reason: query);
      expect(ask!.way, way, reason: '$query: way');
      expect(ask.count, count, reason: '$query: count');
      expect(ask.whites, whites, reason: '$query: whites');
      expect(ask.addIns, addIns, reason: '$query: add-ins');
      expect(ask.only, only, reason: '$query: only');
    }

    test('just an egg', () {
      for (final query in ['egg', 'Eggs', 'anda', 'ande', 'egg ', 'an egg']) {
        if (query == 'an egg') continue;
        expectAsk(query);
      }
      expectAsk('2 eggs', count: 2);
      expectAsk('whole egg');
    });

    test('how it was made', () {
      expectAsk('boiled egg', way: EggWay.boiled);
      expectAsk('half boiled egg', way: EggWay.boiled);
      expectAsk('uble ande', way: EggWay.boiled);
      expectAsk('3 boiled eggs', way: EggWay.boiled, count: 3);
      expectAsk('egg curry', way: EggWay.curry);
      expectAsk('ande ki curry', way: EggWay.curry);
      expectAsk('egg masala', way: EggWay.curry);
      expectAsk('egg bhurji', way: EggWay.bhurji);
      expectAsk('anda bhurji', way: EggWay.bhurji);
      expectAsk('scrambled eggs', way: EggWay.bhurji);
      expectAsk('fried egg', way: EggWay.fried);
      expectAsk('egg half fry', way: EggWay.fried);
      expectAsk('omelette', way: EggWay.omelette);
      expectAsk('omlet', way: EggWay.omelette);
      expectAsk('egg omelette', way: EggWay.omelette);
      expectAsk('3 egg omelette', way: EggWay.omelette, count: 3);
    });

    test('what went into an omelette', () {
      expectAsk('plain omelette', way: EggWay.omelette, addIns: {});
      expectAsk('masala omelette', way: EggWay.omelette, addIns: AddIn.masala);
      expectAsk(
        'cheese omelette',
        way: EggWay.omelette,
        addIns: {AddIn.cheese},
      );
      expectAsk(
        'masala cheese omelette',
        way: EggWay.omelette,
        addIns: {...AddIn.masala, AddIn.cheese},
      );
      expectAsk(
        'mushroom and spinach omelette',
        way: EggWay.omelette,
        addIns: {AddIn.mushroom, AddIn.spinach},
      );
    });

    test('egg whites', () {
      expectAsk('egg white', way: EggWay.boiled, whites: true);
      expectAsk('4 egg whites', way: EggWay.boiled, whites: true, count: 4);
      expectAsk('egg white omelette', way: EggWay.omelette, whites: true);
    });

    test('still being typed', () {
      expectAsk('ome', way: EggWay.omelette);
      expectAsk('egg cur', way: EggWay.curry);
      expectAsk('boiled egg', way: EggWay.boiled);
      // Two letters could still be anything.
      expectAsk('egg cu', only: false);
    });

    test('a dish of its own', () {
      expectAsk('egg biryani', only: false);
      expectAsk('egg roll', only: false);
      expectAsk('egg fried rice', way: EggWay.fried, only: false);
      expectAsk('bread omelette', way: EggWay.omelette, only: false);
      expectAsk('raw egg', only: false);
      expectAsk('egg yolk', only: false);
    });

    test('not an egg', () {
      for (final query in [
        '',
        '2',
        'eggplant',
        'ada',
        'adai',
        'boiled',
        'boiled rice',
        'white rice',
        'masala dosa',
        'fried rice',
        'chicken curry',
        'andhra meal',
        'half',
      ]) {
        expect(eggAskFor(query), isNull, reason: query);
      }
    });

    test('a number too big for a plate is left out', () {
      expectAsk('30 eggs');
      expectAsk('0 eggs');
      expectAsk('2 egg 1 white omelette', way: EggWay.omelette, whites: true);
    });
  });

  group('where it starts', () {
    test('two boiled eggs the first time, or the way asked for', () {
      expect(EggChoice.start(const EggAsk()), const EggChoice());
      expect(
        EggChoice.start(const EggAsk(way: EggWay.curry, count: 3)),
        const EggChoice(way: EggWay.curry, eggs: 3),
      );
      expect(
        EggChoice.start(const EggAsk(way: EggWay.boiled, whites: true)),
        const EggChoice(eggs: 0, whites: 3),
      );
    });

    test('the last one had, however it was made', () {
      final newest = [
        _past(241, 3, unit: 'egg + gravy', oil: OilLevel.extra),
        _past(null, 1, name: 'Omelette: 4 eggs + 2 whites, plain, no oil'),
        _past(235, 1),
      ];
      expect(
        EggChoice.start(const EggAsk(), newest),
        const EggChoice(way: EggWay.curry, eggs: 3, oil: OilLevel.extra),
      );
      expect(
        EggChoice.start(const EggAsk(way: EggWay.omelette), newest),
        const EggChoice(
          way: EggWay.omelette,
          eggs: 4,
          whites: 2,
          fat: CookingFat.none,
        ),
      );
      expect(
        EggChoice.start(const EggAsk(way: EggWay.boiled), newest),
        const EggChoice(eggs: 1),
      );
      // Never had fried: it starts afresh.
      expect(
        EggChoice.start(const EggAsk(way: EggWay.fried), newest),
        const EggChoice(way: EggWay.fried),
      );
      // What was typed wins over what was had.
      expect(
        EggChoice.start(const EggAsk(way: EggWay.boiled, count: 5), newest),
        const EggChoice(eggs: 5),
      );
    });

    test('whites boiled along with eggs come back with them', () {
      final at = DateTime(2026, 12, 23, 8);
      final newest = [
        _past(236, 3, unit: 'egg white', at: at),
        _past(235, 2, at: at),
      ];
      expect(EggChoice.last(newest), const EggChoice(eggs: 2, whites: 3));
      // Whichever of the two is read first.
      expect(
        EggChoice.last(newest.reversed.toList()),
        const EggChoice(eggs: 2, whites: 3),
      );
      // Eggs from another day aren't part of it.
      expect(
        EggChoice.last([newest.first, _past(235, 2, at: _day)]),
        const EggChoice(eggs: 0, whites: 3),
      );
    });

    test('a curry logged by the bowl can’t say how many eggs', () {
      expect(EggChoice.last([_past(241, 1, unit: 'katori')]), isNull);
    });

    test('an omelette with some onion or tomato is a masala one', () {
      final last = EggChoice.last([
        _past(null, 1, name: 'Omelette: 2 eggs, onion, tomato, in 2 tsp ghee'),
      ])!;
      expect(last.isMasala, isTrue);
      expect(last.fat, CookingFat.ghee);
      expect(last.tsp, 2);
      final cheese = EggChoice.last([
        _past(null, 1, name: 'Omelette: 2 eggs, cheese slice, no oil'),
      ])!;
      expect(cheese.isMasala, isFalse);
      expect(cheese.addIns, {AddIn.cheese});
    });
  });

  test('an egg tapped among the usual foods opens on how it was made', () {
    EggAsk of(int number) => EggAsk.food(foods[foodIdFor(number)]!);
    expect(of(235).way, EggWay.boiled);
    expect(of(236).way, EggWay.boiled);
    expect(of(236).whites, isTrue);
    expect(of(237).way, EggWay.omelette);
    expect(of(237).addIns, AddIn.masala);
    expect(of(238).way, EggWay.omelette);
    expect(of(238).whites, isTrue);
    expect(of(239).way, EggWay.bhurji);
    expect(of(240).way, EggWay.fried);
    expect(of(241).way, EggWay.curry);
  });
}
