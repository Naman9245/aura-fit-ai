import 'dart:io';

import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<FoodItem> all;
  late FoodSearch search;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    all = await FoodRepository(
      db,
      loadSeedJson: () => File('assets/foods.json').readAsString(),
    ).allFoods();
    search = FoodSearch(all);
    await db.close();
  });

  List<String> found(String typed) => [
    for (final food in search.find(typed)) food.name,
  ];

  void expectFirst(Map<String, String> firsts) {
    for (final MapEntry(key: typed, value: name) in firsts.entries) {
      expect(found(typed).firstOrNull, name, reason: typed);
    }
  }

  test('every food comes up by its own name', () {
    for (final food in all) {
      expect(found(food.name).first, food.name);
    }
  });

  test('a plain word brings up the everyday dish', () {
    expectFirst({
      'dal': 'Toor Dal Tadka (Home Style)',
      'moong dal': 'Yellow Moong Dal (Home Style)',
      'rice': 'Steamed White Rice (Cooked)',
      'roti': 'Phulka / Plain Roti',
      'paratha': 'Plain Paratha (Tawa)',
      'sabzi': 'Mix Veg Sabzi (Home Style)',
      'chai': 'Masala Chai (Home Milk Tea, 1 tsp Sugar)',
      'tea': 'Masala Chai (Home Milk Tea, 1 tsp Sugar)',
      'milk': 'Whole Cow Milk',
      'curd': 'Plain Curd / Dahi (Home Set)',
      'dosa': 'Plain Roast Dosa',
      'kheer': 'Rice Kheer / Payasam',
      'banana': 'Banana (Kela, Ripe)',
      'chicken curry': 'Home-Style Chicken Curry',
      'fish': 'Home Fish Curry (Rohu / Surmai)',
    });
  });

  test('a vegetable brings up the dish before the raw one', () {
    for (final (typed, dish, raw) in [
      ('bhindi', 'Bhindi Masala / Bhindi Fry (Home)', 'Okra / Ladyfinger'),
      ('lauki', 'Lauki ki Sabzi (Bottle Gourd)', 'Bottle Gourd'),
      ('karela', 'Karela Pyaz (Bitter Gourd Stir-Fry)', 'Bitter Gourd'),
      ('palak', 'Palak ki Sabzi (Plain Spinach)', 'Spinach'),
    ]) {
      final names = found(typed);
      expect(names.first, dish);
      expect(names, contains(startsWith('$raw (')), reason: typed);
    }
    // Eaten raw as often as not, these stay on top.
    expectFirst({
      'onion': 'Onion (Pyaz, Raw)',
      'tomato': 'Tomato (Tamatar, Raw)',
    });
  });

  test('every way to ask for a sabzi', () {
    expectFirst({
      'aloo gobhi ki sabzi': 'Aloo Gobhi (Dry)',
      'aloo gobi sabji': 'Aloo Gobhi (Dry)',
      'gobhi matar ki sabzi': 'Gobi Matar / Gobi Masala',
      'aloo mutter gajar ki sabzi': 'Aloo Gajar Matar',
      'kundru ki sabzi': 'Kundru ki Sabzi (Ivy Gourd / Tindora)',
      'gawar ki phali': 'Gawar Phali ki Sabzi (Cluster Beans)',
      'arbi ki sabzi': 'Arbi Masala / Fry',
      'kathal ki sabzi': 'Kathal ki Sabzi',
      'bhindi ki subzi': 'Bhindi Masala / Bhindi Fry (Home)',
      'chaulai ka saag': 'Chaulai ka Saag (Amaranth Leaves)',
      'sarson da saag': 'Sarson ka Saag',
    });
    // A meal of two things isn't a kind of roti.
    expect(found('roti sabzi').first, 'Phulka / Plain Roti');
  });

  test('spelled another way, or with a slip', () {
    expectFirst({
      'chapatti': 'Phulka / Plain Roti',
      'rajma chaval': 'Rajma Chawal (Home Plate)',
      'panir tika': 'Paneer Tikka (Grilled / Tandoori)',
      'biryani chiken': 'Chicken Biryani',
      'rasgula': 'Rasgulla',
      'jalebee': 'Jalebi',
      'masla dosa': 'Masala Dosa',
      'samosas': 'Samosa (Aloo)',
      'almond': 'Almonds (Badam)',
      'khoya': 'Khoya / Mawa',
    });
  });

  test('without the space, or with an amount', () {
    expectFirst({
      'panipuri': 'Pani Puri / Golgappa',
      'vadapav': 'Vada Pav',
      'gulabjamun': 'Gulab Jamun',
      'ice cream': 'Vanilla Ice Cream',
      '2 rotis': 'Phulka / Plain Roti',
      '2 bowls of dal': 'Toor Dal Tadka (Home Style)',
      // A number that is part of the name stays.
      'chicken 65': 'Chicken 65',
    });
  });

  test('two foods at once bring up the one that says more', () {
    expect(found('arbi with paratha').first, startsWith('Arbi'));
    // Only the word being typed can still become a longer one: no momos.
    expect(found('mom special dal').first, contains('Dal'));
  });

  test('nothing rather than a wild guess', () {
    for (final typed in ['xyz', 'beef fry', 'whisky', 'wine', '12']) {
      expect(found(typed), isEmpty, reason: typed);
    }
    expect(found('pani puri'), ['Pani Puri / Golgappa']);
    expect(found('chaas'), everyElement(contains('Buttermilk')));
  });

  test('it stays in sight on every key', () {
    for (final (typed, name) in [
      ('aloo gobhi ki sabzi', 'Aloo Gobhi (Dry)'),
      ('masala chai', 'Masala Chai (Home Milk Tea, 1 tsp Sugar)'),
      ('palak paneer', 'Palak Paneer'),
      ('kundru ki sabzi', 'Kundru ki Sabzi (Ivy Gourd / Tindora)'),
      ('gajar ka halwa', 'Gajar ka Halwa'),
    ]) {
      for (var keys = 3; keys <= typed.length; keys++) {
        final so = typed.substring(0, keys);
        expect(found(so).take(8), contains(name), reason: '"$so"');
      }
    }
  });
}
