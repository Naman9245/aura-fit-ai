import 'package:aurafit/models/options.dart';

// The parts of an everyday plate, and the common foods for each, shown in
// the logger before anything is typed so a meal is a few taps: bread,
// lentils, vegetables, yogurt. Foods are named by the number at the end of their
// catalogue id, which never changes.

/// A part of the plate.
enum ThaliPart {
  staples('Bread & rice'),
  dal('Lentils & beans'),
  sabzi('Vegetables'),
  sides('Yogurt & salad'),
  protein('Protein');

  const ThaliPart(this.label);

  final String label;
}

/// What's in a food, for the diet it fits.
enum _Kind { plain, dairy, egg, meat }

const Map<ThaliPart, List<(int, _Kind)>> _foods = {
  ThaliPart.staples: [
    (121, _Kind.plain), // Phulka / Plain Roti
    (122, _Kind.dairy), // Chapati with Ghee
    (132, _Kind.plain), // Plain Paratha (Tawa)
    (147, _Kind.plain), // Steamed White Rice
    (149, _Kind.plain), // Jeera Rice
  ],
  ThaliPart.dal: [
    (169, _Kind.plain), // Toor Dal Tadka
    (172, _Kind.plain), // Yellow Moong Dal
    (184, _Kind.plain), // Rajma Masala
    (189, _Kind.plain), // Punjabi Chole
    (180, _Kind.plain), // Sambar
    (177, _Kind.dairy), // Dal Makhani
  ],
  ThaliPart.sabzi: [
    (223, _Kind.plain), // Mix Veg Sabzi
    (214, _Kind.plain), // Bhindi Masala
    (209, _Kind.plain), // Jeera Aloo
    (208, _Kind.plain), // Aloo Matar
    (215, _Kind.plain), // Baingan Bharta
    (197, _Kind.dairy), // Palak Paneer
  ],
  ThaliPart.sides: [
    (47, _Kind.dairy), // Plain Curd / Dahi
    (292, _Kind.dairy), // Cucumber Tomato Raita
    (50, _Kind.dairy), // Plain Buttermilk / Chaas
    (291, _Kind.plain), // Kachumber / Green Salad
  ],
  ThaliPart.protein: [
    (195, _Kind.dairy), // Paneer Bhurji
    (204, _Kind.plain), // Soya Chunks Sabzi
    (203, _Kind.plain), // Tofu Bhurji
    (235, _Kind.egg), // Boiled Whole Egg
    (241, _Kind.egg), // Egg Curry
    (246, _Kind.meat), // Home-Style Chicken Curry
    (243, _Kind.meat), // Grilled / Tandoori Chicken Breast
    (252, _Kind.meat), // Home Fish Curry
  ],
};

/// The catalogue id of the food numbered [number].
String foodIdFor(int number) =>
    '019a9000-0000-7000-8000-${number.toRadixString(16).padLeft(12, '0')}';

bool _fits(_Kind kind, DietType? diet) => switch (diet) {
  DietType.veg => kind == _Kind.plain || kind == _Kind.dairy,
  DietType.egg => kind != _Kind.meat,
  DietType.vegan => kind == _Kind.plain,
  DietType.nonVeg || null => true,
};

/// The foods for [part] that fit [diet], by catalogue id.
List<String> thaliFoodIds(ThaliPart part, DietType? diet) => [
  for (final (number, kind) in _foods[part]!)
    if (_fits(kind, diet)) foodIdFor(number),
];
