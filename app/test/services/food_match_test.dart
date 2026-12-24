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
        ('oats with milk', 'bowl', 98, 'Cooked Porridge Oats (with Milk)'),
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
        ('chicken breast', 'g', 165, 'Boiled / Poached Chicken Breast'),
        ('chicken breast', 'g', 120, 'Chicken Breast Boneless (Raw)'),
        ('rohu', 'piece', 150, 'Home Fish Curry (Rohu / Surmai)'),
        ('matta rice', 'katori', 125, 'Cooked Brown Rice'),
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
        ('horlicks', 'glass', 86, 'Bournvita / Horlicks Milk'),
        ('horlicks', 'tbsp', 384, 'Bournvita / Horlicks Powder'),
      ]);
    });

    test('a name written just so in the list is that food', () {
      expectFoods([
        ('veg patties', 'piece', 326, 'Veg Puff (Patties)'),
        ('veg patty', 'piece', 190, 'Veg Cutlet'),
        ('chicken patties', 'piece', 335, 'Chicken Puff'),
        ('chicken patty', 'piece', 230, 'Chicken Cutlet'),
        ('Vegetable Korma', 'katori', 113, 'Veg Kurma (South Indian)'),
        ('veg korma', 'katori', 162, 'Navratan Korma'),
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
        ('poached egg', 'piece', 143, 'hard boiled egg'),
        ('scrambled tofu', 'katori', 150, 'Tofu Bhurji / Stir-Fry'),
        ('split peas', 'katori', 118, 'Matar ki Dal (Split Peas)'),
        ('bottle gourd', 'katori', 60, 'Lauki ki Sabzi (Bottle Gourd)'),
        ('green beans', 'katori', 80, 'Farasbi / Beans Poriyal'),
        ('green beans', 'g', 31, 'French Beans (Farasbi, Raw)'),
        ('grilled cheese', 'piece', 300, 'Cheese Sandwich'),
        ('maa ki dal', 'katori', 150, 'Dal Makhani (Home Style)'),
        ('rogan josh', 'katori', 170, 'Mutton Curry / Rogan Josh'),
        ('wings', 'piece', 250, 'Chicken Wings (Grilled / Tandoori)'),
        ('kathi roll', 'piece', 205, 'Veg Frankie / Kathi Roll'),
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
        ('murgh curry', 'katori', 162, 'Home-Style Chicken Curry'),
        ('lamb curry', 'katori', 170, 'Mutton Curry / Rogan Josh'),
        ('machli curry', 'katori', 138, 'Home Fish Curry (Rohu / Surmai)'),
        ('jhinga', 'g', 85, 'Prawns / Shrimp (Raw)'),
        ('plain bhaat', 'katori', 130, 'Steamed White Rice (Cooked)'),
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
        ('oat milk', 'glass', 45.0),
        ('almond milk', 'glass', 20.0),
        ('garlic', 'piece', 149.0),
        ('grilled fish', 'g', 140.0),
        // The list only has the raw one, and this one is cooked.
        ('chicken thigh', 'piece', 180.0),
        ('roti sabzi', 'plate', 180.0),
        ('latte', 'cup', 55.0),
        ('rice and curry', 'plate', 140.0),
        ('chutney sandwich', 'piece', 230.0),
        // Paneer, chicken or egg?
        ('kebab', 'piece', 200.0),
        ('tikka', 'piece', 180.0),
        ('bhurji', 'katori', 180.0),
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

    test('meat, fish and egg are only found when they are said', () {
      final saysMeat = RegExp(
        r'\b(chicken|murgh?|murga|mutton|gosht|goat|lamb|mangsho|k(h)?eema|'
        r'mince|pork|duck|liver|kaleji|bheja|paya|eggs?|anda|ande|baida|yolk|'
        r'om(e)?let(te)?|fish|machli|machhi|machher|macher|meen|rohu|katla|'
        r'pomfret|paplet|bombil|ilish|hilsa|prawns?|shrimp|jhinga|crab|squid)\b',
        caseSensitive: false,
      );
      bool isMeaty(FoodItem food) =>
          !food.name.startsWith('Soya') &&
          (saysMeat.hasMatch(food.name) || saysMeat.hasMatch(food.assumption));
      String bare(String name) =>
          name.replaceAll(RegExp(r'\([^)]*\)'), ' ').trim().toLowerCase();
      final names = {
        ...usualFoods.keys,
        for (final food in foods) ...[
          bare(food.name),
          for (final alias in food.aliases) alias.toLowerCase(),
        ],
      };

      final wrong = <String>[];
      for (final food in foods.where(isMeaty)) {
        for (final name in [bare(food.name), ...food.aliases]) {
          final rest = name
              .toLowerCase()
              .replaceAll(saysMeat, ' ')
              .replaceAll(RegExp(r'\s+'), ' ')
              .trim();
          // "Shawarma" is a name the chicken one has in the list. A veg one
          // never is.
          for (final said in [if (!names.contains(rest)) rest, 'veg $rest']) {
            final found = matcher.find(
              said,
              unit: food.portions.first.unit,
              kcalPer100g: food.kcalPer100g,
            );
            if (found != null && isMeaty(found)) {
              wrong.add('"$said" is ${found.name}');
            }
          }
        }
      }
      expect(wrong, isEmpty);

      for (final (said, unit, kcal) in [
        ('mayo sandwich', 'piece', 280.0),
        ('veg nuggets', 'piece', 250.0),
        ('veg shawarma roll', 'piece', 220.0),
        ('veg galouti kebab', 'piece', 220.0),
      ]) {
        final found = matcher.find(said, unit: unit, kcalPer100g: kcal);
        expect(found?.name, isNull, reason: said);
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
          if (found == food) continue;
          lost.add(
            '$raw$name (${food.portions.first.unit}) of ${food.name} '
            'is ${found?.name}',
          );
        }
      }
      expect(lost.join('\n'), isEmpty);
    });

    test('every short name leads to a food, by a name in the list', () {
      final written = {
        for (final food in foods)
          for (final name in [food.name, ...food.aliases]) name.toLowerCase(),
      };
      for (final MapEntry(key: short, value: names) in usualFoods.entries) {
        expect(written, containsAll(names), reason: '"$short"');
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
