import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/services/food_match.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<FoodItem> foods;
  late FoodMatcher matcher;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    );
    foods = await repo.allFoods();
    matcher = FoodMatcher.of(foods);
    await db.close();
  });

  /// The food in the list by its name or by another name it goes by.
  FoodItem called(String name) => foods.firstWhere(
    (food) => food.name == name || food.aliases.contains(name),
    orElse: () => fail('No food is called "$name"'),
  );

  /// Each line is a dish, the unit it was said in, what the AI thinks 100 g
  /// of it has, and the food it is.
  void expectFoods(List<(String, String, double?, String)> table) {
    for (final (said, unit, kcal, name) in table) {
      expect(
        matcher.find(said, unit: unit, kcalPer100g: kcal)?.name,
        called(name).name,
        reason: '"$said" by the $unit',
      );
    }
  }

  group('a dish said in words', () {
    test('moong dal is a dal, whatever the AI thinks it has', () {
      for (final unit in ['katori', 'bowl', 'cup', 'serving', '']) {
        for (final kcal in [null, 50.0, 105.0, 184.0, 260.0]) {
          expectFoods([
            ('moong dal', unit, kcal, 'Yellow Moong Dal (Home Style)'),
          ]);
        }
      }
    });

    test('what it is called last is what it is', () {
      expectFoods([
        ('moong dal chilla', 'piece', 184, 'Moong Dal Chilla'),
        ('moong dal khichdi', 'bowl', 128, 'Moong Dal Khichdi'),
        ('moong dal halwa', 'katori', 420, 'Moong Dal Halwa'),
        ('aloo paratha', 'piece', 258, 'Aloo Paratha'),
        ('chana masala', 'katori', 148, 'Punjabi Chole / Chana Masala'),
        ('milk', 'glass', 61, 'Whole Cow Milk'),
        ('butter', 'tsp', 722, 'Amul Salted Butter'),
        ('peanut butter', 'tbsp', 604, 'creamy peanut butter'),
        ('oil', 'tsp', 884, 'Cooking Oil (Mustard / Groundnut / Sunflower)'),
        ('bread', 'slice', 268, 'White Sandwich Bread (Modern / Britannia)'),
        ('pav', 'piece', 276, 'Ladi Pav / Burger Bun'),
        ('salad', 'plate', 24, 'Kachumber / Green Salad'),
        ('almond', 'piece', 579, 'Almonds (Badam)'),
      ]);
    });

    test('everyday dishes are the plain, usual ones', () {
      expectFoods([
        ('dal', 'katori', 114, 'Toor Dal Tadka (Home Style)'),
        ('toor dal', 'katori', 114, 'Toor Dal Tadka (Home Style)'),
        ('masoor dal', 'bowl', 112, 'Masoor Dal Tadka'),
        ('chana dal', 'katori', 132, 'Chana Dal Tadka'),
        ('mix dal', 'katori', 122, 'Panchmel / Mix Dal'),
        ('dal rice', 'plate', 122, 'Dal Chawal (Home Plate)'),
        ('rajma', 'bowl', 134, 'Rajma Masala (Home Style)'),
        ('kala chana', 'katori', 138, 'Kala Chana Curry / Ghugni'),
        ('green moong', 'katori', 118, 'Whole Green Moong Dal Curry'),
        ('sabut masoor', 'katori', 120, 'Kali Masoor / Sabut Masoor Dal'),
        ('kadhi', 'katori', 100, 'Punjabi Kadhi Pakora'),
        ('rice', 'plate', 130, 'Steamed White Rice (Cooked)'),
        ('khichdi', 'bowl', 128, 'Moong Dal Khichdi'),
        ('wheat roti', 'piece', 242, 'Phulka / Plain Roti'),
        ('paratha', 'piece', 312, 'Plain Paratha (Tawa)'),
        ('sabzi', 'katori', 106, 'Mix Veg Sabzi (Home Style)'),
        ('bhindi', 'katori', 104, 'Bhindi Masala / Bhindi Fry (Home)'),
        ('gobi', 'katori', 96, 'Gobi Matar / Gobi Masala'),
        ('chicken', 'katori', 162, 'Home-Style Chicken Curry'),
        ('chicken gravy', 'bowl', 162, 'Home-Style Chicken Curry'),
        ('boiled chicken', 'g', 165, 'Boiled / Poached Chicken Breast'),
        ('fish', 'piece', 138, 'Home Fish Curry (Rohu / Surmai)'),
        ('fried fish', 'piece', 198, 'Tawa Fish Fry'),
        ('boiled eggs', 'piece', 155, 'hard boiled egg'),
        ('egg whites', 'piece', 52, 'Boiled Egg White'),
        ('poha', 'plate', 142, 'Kanda / Batata Poha'),
        ('vada', 'piece', 288, 'Medu Vada'),
        ('oats', 'bowl', 98, 'Cooked Porridge Oats (with Milk)'),
        ('curd', 'katori', 61, 'Plain Curd / Dahi (Home Set)'),
        ('lassi', 'glass', 92, 'Sweet Lassi'),
        ('chai', 'cup', 54, 'Masala Chai (Home Milk Tea, 1 tsp Sugar)'),
        ('coffee', 'cup', 62, 'South Indian Filter Coffee (with Sugar)'),
        ('papad', 'piece', 328, 'Dry Roasted Papad (Lijjat Urad Papad)'),
        ('kheer', 'katori', 142, 'Rice Kheer / Payasam'),
      ]);
    });

    test('raw only when that was said, or weighed out', () {
      expectFoods([
        ('rice', 'katori', 130, 'Steamed White Rice (Cooked)'),
        ('raw rice', 'katori', 360, 'Sona Masoori Rice (Raw)'),
        ('rajma', 'katori', 333, 'Rajma Masala (Home Style)'),
        ('rajma', 'g', 134, 'Rajma Masala (Home Style)'),
        ('rajma', 'g', 333, 'Rajma / Red Kidney Beans (Raw)'),
        ('soya chunks', 'katori', 128, 'Soya Chunks Sabzi / Curry'),
        ('soya chunks', 'g', 345, 'Nutrela Soya Chunks (Dry Weight)'),
        ('raw egg', 'piece', 143, 'Whole Egg (Raw)'),
        // Dry is without gravy for a dish.
        ('dry rajma', 'g', 333, 'Rajma / Red Kidney Beans (Raw)'),
        ('chilli paneer dry', 'plate', 208, 'Chilli Paneer (Dry / Semi-Gravy)'),
        ('aloo gobi dry', 'katori', 108, 'Aloo Gobhi (Dry)'),
        ('dry bhindi', 'katori', 104, 'Bhindi Masala / Bhindi Fry (Home)'),
      ]);
    });

    test('the unit tells two foods of one name apart', () {
      expectFoods([
        ('maggi', 'bowl', 148, 'Cooked Masala Maggi (with Veggies)'),
        ('maggi', 'packet', 427, 'Maggi 2-Minute Masala Noodles (Dry Pack)'),
        ('chips', 'packet', 536, "Lay's Classic Potato Chips"),
        ('amul cheese', 'slice', 312, 'Amul Cheese Slice'),
      ]);
    });

    test('a vegetable is plain or cooked in oil, as its calories say', () {
      expectFoods([
        ('spinach', 'cup', 23, 'Spinach (Palak, Raw)'),
        ('spinach', 'katori', 102, 'Palak ki Sabzi (Plain Spinach)'),
        ('potato', 'g', 77, 'Potato (Aloo, Raw)'),
        ('aloo', 'katori', 110, 'Aloo Tamatar ki Sabzi (Tari)'),
        ('green peas', 'katori', 84, 'Green Peas / Matar (Raw)'),
        ('boiled carrots', 'katori', 35, 'Carrot (Gajar, Raw)'),
        ('steamed broccoli', 'bowl', 35, 'Broccoli (Raw)'),
        ('boiled potato', 'piece', 87, 'Potato (Aloo, Raw)'),
      ]);
    });

    test('short names people use', () {
      expectFoods([
        ('nutrela', 'g', 345, 'fortune soya chunks'),
        ('nutrela', 'katori', 130, 'nutrela sabzi'),
        ('sattu', 'tbsp', 380, 'sattu'),
        ('sattu', 'glass', 50, 'protein sattu drink'),
        ('sugarcane', 'glass', 60, 'Sugarcane Juice'),
        ('tandoori paneer', 'piece', 250, 'Paneer Tikka (Grilled / Tandoori)'),
        ('raw mango', 'glass', 50, 'Aam Panna'),
        ('raw jackfruit', 'katori', 100, 'Kathal ki Sabzi'),
        ('mustard greens', 'katori', 90, 'Sarson ka Saag'),
        ('sesame', 'tbsp', 573, 'Sesame Seeds (Til)'),
        ('yolk', 'piece', 322, 'Egg Yolk (Raw)'),
      ]);
    });

    test('without sugar is not with sugar', () {
      expectFoods([
        for (final said in [
          'tea without sugar',
          'sugar free tea',
          'unsweetened tea',
          'chai no sugar',
        ])
          (said, 'cup', 34, 'Masala Chai (Unsweetened / No Sugar)'),
        // No oil is a setting on the dish.
        (
          'bhindi without oil',
          'katori',
          80,
          'Bhindi Masala / Bhindi Fry (Home)',
        ),
      ]);
    });

    test('however it is spelled, in English or Hindi', () {
      expectFoods([
        ('moong daal', 'katori', 105, 'Yellow Moong Dal (Home Style)'),
        ('daal', 'bowl', 114, 'Toor Dal Tadka (Home Style)'),
        ('moong dal cheela', 'piece', 184, 'Moong Dal Chilla'),
        ('chappati', 'piece', 242, 'Phulka / Plain Roti'),
        ('laccha parantha', 'piece', 330, 'Lachha Paratha'),
        ('kichadi', 'bowl', 128, 'Moong Dal Khichdi'),
        ('bhindi ki sabji', 'katori', 104, 'Bhindi Masala / Bhindi Fry (Home)'),
        ('okra', 'katori', 95, 'Bhindi Masala / Bhindi Fry (Home)'),
        ('kidney beans', 'g', 333, 'Rajma / Red Kidney Beans (Raw)'),
        ('sambhar', 'katori', 78, 'Sambar (South Indian)'),
        ('gulab jamuns', 'piece', 318, 'Gulab Jamun'),
      ]);
    });

    test('a packet goes by its brand', () {
      expectFoods([
        ('marie biscuits', 'piece', 438, 'Britannia Marie Gold Biscuit'),
        ('parle g', 'piece', 452, 'Parle-G Glucose Biscuit'),
        (
          'kelloggs cornflakes',
          'bowl',
          376,
          "Kellogg's Corn Flakes (Original)",
        ),
        ('lays', 'packet', 536, "Lay's Classic Potato Chips"),
      ]);
    });

    test('no match beats the wrong dish', () {
      for (final (said, unit, kcal) in [
        ('water', 'glass', 0.0),
        ('beer', 'glass', 43.0),
        ('pancake', 'piece', 227.0),
        ('protein shake', 'glass', 80.0),
        ('coconut milk', 'cup', 190.0),
        ('garlic', 'piece', 149.0),
        ('grilled fish', 'g', 140.0),
        ('roti sabzi', 'plate', 180.0),
        ('latte', 'cup', 55.0),
        ('rice and curry', 'plate', 140.0),
        ('cornflakes with milk', 'bowl', 100.0),
        ('sushi', 'piece', 150.0),
        ('jackfruit halwa', 'bowl', 283.0),
        // No rajma comes by the plate, so the AI's grams would count, and
        // calories this far apart say they're of something else.
        ('rajma', 'plate', 420.0),
      ]) {
        expect(
          matcher.find(said, unit: unit, kcalPer100g: kcal)?.name,
          isNull,
          reason: '"$said" by the $unit',
        );
      }
    });

    test('every food is found by its own names', () {
      final lost = <String>[];
      for (final food in foods) {
        // A raw food's name on its own means the cooked dish.
        final isRaw =
            food.source != 'recipe' &&
            food.name.contains(RegExp('Raw|Dry|Flour'));
        final raw = isRaw ? 'raw ' : '';
        for (final name in [food.name, ...food.aliases]) {
          final found = matcher.find(
            '$raw$name',
            unit: food.portions.first.unit,
            kcalPer100g: food.kcalPer100g,
          );
          // Two foods can share a name.
          if (found == food || matcher.called(name).contains(found)) continue;
          lost.add(
            '$raw$name (${food.portions.first.unit}) of ${food.name} '
            'is ${found?.name}',
          );
        }
      }
      expect(lost.join('\n'), isEmpty);
    });

    test('every short name leads to a food in the list', () {
      for (final MapEntry(key: short, value: names) in usualFoods.entries) {
        for (final name in names) {
          expect(matcher.called(name), isNotEmpty, reason: '"$short": "$name"');
        }
      }
    });
  });

  group('the portion a unit means', () {
    (String, double)? portion(String name, String unit, {double? gramsEach}) {
      final p = portionCalled(called(name), unit, gramsEach: gramsEach);
      return p == null ? null : (p.unit, p.grams);
    }

    test('one it comes in, or the one that stands in for it', () {
      const dal = 'Yellow Moong Dal (Home Style)';
      expect(portion(dal, 'katori'), ('katori', 150));
      expect(portion(dal, 'bowl'), ('bowl', 250));
      expect(portion(dal, 'cup'), ('katori', 150));
      expect(portion(dal, 'cups'), ('katori', 150));
      expect(portion(dal, 'piece'), isNull);
      expect(portion(dal, 'g'), isNull);
      expect(portion('Maggi 2-Minute Masala Noodles (Dry Pack)', 'packet'), (
        'pack',
        70,
      ));
    });

    test('the one called just that, wherever it is in the list', () {
      expect(portion('Gajar ka Halwa', 'katori'), ('katori', 140));
      expect(portion('Butter Toast', 'slice'), ('slice', 26));
      expect(portion('Butter Toast', 'plate'), ('plate (2 slices)', 52));
    });

    test('the medium one of something that comes in sizes', () {
      expect(portion('Phulka / Plain Roti', 'piece'), ('medium roti', 40));
      expect(portion('Phulka / Plain Roti', 'chapati'), ('medium roti', 40));
      expect(portion('Plain Paratha (Tawa)', 'paratha'), (
        'medium paratha',
        60,
      ));
    });

    test('a piece is never a handful or a pack', () {
      expect(portion('Pistachios (Pista)', 'piece'), isNull);
      expect(portion('Button Mushroom (Raw)', 'piece'), isNull);
      expect(portion("Lay's Classic Potato Chips", 'piece'), isNull);
      // A pakora is no pack, though it starts like a tetrapak ends.
      expect(portion('Aloo Pakora', 'piece')?.$1, 'pakora');
      expect(portion('Aloo Pakora', 'packet'), isNull);
    });

    test('a piece is the one that weighs about the same', () {
      const paneer = 'Paneer (Fresh Cow Milk)';
      expect(portion(paneer, 'piece', gramsEach: 18), ('cube', 15));
      expect(portion(paneer, 'piece', gramsEach: 45), ('slice', 50));
      expect(portion('Margherita Pizza', 'piece', gramsEach: 90), (
        'slice',
        70,
      ));
    });
  });
}
