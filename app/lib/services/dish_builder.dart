import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/food_families.dart';
import 'package:aurafit/services/oil.dart';
import 'package:aurafit/services/thali.dart';
import 'package:flutter/foundation.dart';

// Dishes put together from what went in: an omelette from its eggs, whites,
// vegetables and fat; chicken or paneer by weight and the fat it was cooked
// in. The numbers come from the catalogue's raw foods, so a plain omelette
// is just eggs and salt, and nothing is assumed that wasn't chosen.
//
// Each dish's name says exactly what's in it, and can be read back, so the
// builder starts from the last one made.

/// What a dish was cooked in, by the teaspoon. All of it is counted.
enum CookingFat {
  none('No oil', null),
  oil('Oil', 62),
  butter('Butter', 339),
  ghee('Ghee', 61);

  const CookingFat(this.label, this.food);

  final String label;

  /// The catalogue food, by number.
  final int? food;

  String get word => label.toLowerCase();
}

/// Something that went into an omelette: [grams] of catalogue food [food].
enum AddIn {
  onion('Onion', 65, 30),
  tomato('Tomato', 66, 30),
  capsicum('Capsicum', 81, 25),
  greens('Chilli & coriander', null, 5),
  spinach('Spinach', 71, 20),
  mushroom('Mushroom', 83, 30),
  cheese('Cheese slice', 337, 20),
  paneer('Paneer', 41, 30),
  milk('Milk', 44, 30);

  const AddIn(this.label, this.food, this.grams);

  final String label;

  /// Null for what adds next to nothing.
  final int? food;
  final double grams;

  String get word => label.toLowerCase();

  /// What makes an omelette a masala one.
  static const masala = {onion, tomato, greens};
}

/// What's cut and weighed: chicken or paneer.
enum Cut {
  chickenBreast('Chicken breast', 54, cookedYield: 0.73),
  chickenThigh('Chicken thigh', 55, cookedYield: 0.68),
  paneer('Paneer', 41),
  lowFatPaneer('Low-fat paneer', 42);

  const Cut(this.label, this.food, {this.cookedYield});

  final String label;

  /// The raw catalogue food, by number.
  final int food;

  /// Cooked weight for each gram raw: chicken loses water as it cooks.
  /// Null when the weight hardly changes.
  final double? cookedYield;

  bool get isChicken => cookedYield != null;

  static const chicken = [chickenBreast, chickenThigh];
  static const paneers = [paneer, lowFatPaneer];
}

/// A dish built from its parts, ready to log.
@immutable
class BuiltDish {
  const BuiltDish({
    required this.name,
    required this.unit,
    required this.nutrients,
  });

  final String name;

  /// "omelette", or "serving".
  final String unit;
  final CalculatedNutrients nutrients;

  NewMealEntry entry({required Meal meal, required DateTime day}) =>
      NewMealEntry(
        name: name,
        meal: meal,
        day: day,
        portionUnit: unit,
        portionCount: 1,
        grams: nutrients.grams,
        kcal: nutrients.kcal,
        proteinG: nutrients.proteinG,
        carbsG: nutrients.carbsG,
        fatG: nutrients.fatG,
        source: EntrySource.manual,
      );
}

/// A teaspoon count as it reads: "1", "1.5".
String _tsp(double tsp) => tsp == tsp.roundToDouble()
    ? tsp.round().toString()
    : tsp.toStringAsFixed(1);

String _fatText(CookingFat fat, double tsp) =>
    fat == CookingFat.none ? 'no oil' : 'in ${_tsp(tsp)} tsp ${fat.word}';

const _fatPattern = r'(no oil|in (\d+(?:\.\d+)?) tsp (oil|butter|ghee))';

(CookingFat, double)? _readFat(String? whole, String? tsp, String? word) {
  if (whole == 'no oil') return (CookingFat.none, 1);
  final amount = double.tryParse(tsp ?? '');
  final fat = CookingFat.values.where((f) => f.word == word).firstOrNull;
  if (amount == null || fat == null || amount <= 0 || amount > 6) return null;
  return (fat, amount);
}

/// [count] of catalogue food [number] in [unit], or null if it's missing.
CalculatedNutrients? _part(
  Map<String, FoodItem> foods,
  int number,
  String unit,
  double count,
) {
  final food = foods[foodIdFor(number)];
  if (food == null || !food.portions.any((p) => p.unit == unit)) return null;
  return food.calculate(unit: unit, count: count, oilLevel: null);
}

CalculatedNutrients _sum(Iterable<CalculatedNutrients> parts) =>
    CalculatedNutrients(
      grams: parts.fold(0, (sum, p) => sum + p.grams),
      kcal: parts.fold(0, (sum, p) => sum + p.kcal),
      proteinG: parts.fold(0, (sum, p) => sum + p.proteinG),
      carbsG: parts.fold(0, (sum, p) => sum + p.carbsG),
      fatG: parts.fold(0, (sum, p) => sum + p.fatG),
    );

/// The fat a dish was cooked in, or nothing.
CalculatedNutrients? _fat(
  Map<String, FoodItem> foods,
  CookingFat fat,
  double tsp,
) => switch (fat.food) {
  null => const CalculatedNutrients(
    grams: 0,
    kcal: 0,
    proteinG: 0,
    carbsG: 0,
    fatG: 0,
  ),
  final number => _part(foods, number, 'tsp', tsp),
};

/// An omelette: whole eggs and whites, what went in, and what it's cooked
/// in. Nothing in it is plain: just egg and salt.
@immutable
class OmeletteBuild {
  const OmeletteBuild({
    this.eggs = 2,
    this.whites = 0,
    this.addIns = const {},
    this.fat = CookingFat.oil,
    this.tsp = 1,
  });

  static const maxEggs = 12;
  static const maxWhites = 12;

  final int eggs;
  final int whites;
  final Set<AddIn> addIns;
  final CookingFat fat;
  final double tsp;

  /// There's at least an egg or a white in it.
  bool get valid => eggs + whites > 0;

  OmeletteBuild copyWith({
    int? eggs,
    int? whites,
    Set<AddIn>? addIns,
    CookingFat? fat,
    double? tsp,
  }) => OmeletteBuild(
    eggs: eggs ?? this.eggs,
    whites: whites ?? this.whites,
    addIns: addIns ?? this.addIns,
    fat: fat ?? this.fat,
    tsp: tsp ?? this.tsp,
  );

  /// "Omelette: 2 eggs + 1 white, masala, mushroom, in 1 tsp butter".
  String get name {
    final what = [
      if (eggs > 0) '$eggs ${eggs == 1 ? 'egg' : 'eggs'}',
      if (whites > 0) '$whites ${whites == 1 ? 'white' : 'whites'}',
    ].join(' + ');
    final masala = addIns.containsAll(AddIn.masala);
    final inside = addIns.isEmpty
        ? 'plain'
        : [
            if (masala) 'masala',
            for (final addIn in AddIn.values)
              if (addIns.contains(addIn) &&
                  !(masala && AddIn.masala.contains(addIn)))
                addIn.word,
          ].join(', ');
    return 'Omelette: $what, $inside, ${_fatText(fat, tsp)}';
  }

  /// Names start with this.
  static const prefix = 'Omelette: ';

  static final _pattern = RegExp(
    r'^Omelette: (?:(\d+) eggs?)?(?: \+ )?(?:(\d+) whites?)?, (.+), '
    '$_fatPattern\$',
  );

  /// The omelette [name] describes, or null if it isn't one of these.
  static OmeletteBuild? parse(String name) {
    final match = _pattern.firstMatch(name);
    if (match == null) return null;
    final eggs = int.tryParse(match[1] ?? '0') ?? 0;
    final whites = int.tryParse(match[2] ?? '0') ?? 0;
    if (eggs > maxEggs || whites > maxWhites || eggs + whites == 0) {
      return null;
    }
    final addIns = <AddIn>{};
    if (match[3] != 'plain') {
      for (final word in match[3]!.split(', ')) {
        if (word == 'masala') {
          addIns.addAll(AddIn.masala);
          continue;
        }
        final addIn = AddIn.values.where((a) => a.word == word).firstOrNull;
        if (addIn == null) return null;
        addIns.add(addIn);
      }
    }
    final fat = _readFat(match[4], match[5], match[6]);
    if (fat == null) return null;
    return OmeletteBuild(
      eggs: eggs,
      whites: whites,
      addIns: addIns,
      fat: fat.$1,
      tsp: fat.$2,
    );
  }

  /// Its numbers from the catalogue's [foods], or null if one's missing.
  BuiltDish? build(Map<String, FoodItem> foods) {
    if (!valid) return null;
    final parts = <CalculatedNutrients?>[
      if (eggs > 0) _part(foods, 51, 'egg', eggs.toDouble()),
      if (whites > 0) _part(foods, 52, 'egg white', whites.toDouble()),
      for (final addIn in AddIn.values)
        if (addIns.contains(addIn))
          switch (addIn.food) {
            null => CalculatedNutrients(
              grams: addIn.grams,
              kcal: 0,
              proteinG: 0,
              carbsG: 0,
              fatG: 0,
            ),
            final number => _part(foods, number, 'g', addIn.grams),
          },
      _fat(foods, fat, tsp),
    ];
    if (parts.contains(null)) return null;
    return BuiltDish(
      name: name,
      unit: 'omelette',
      nutrients: _sum(parts.nonNulls),
    );
  }
}

/// Chicken or paneer by weight, and the fat it was cooked in. Chicken can
/// be weighed raw or cooked; it loses about a quarter of its weight in the
/// pan.
@immutable
class CutBuild {
  const CutBuild({
    required this.cut,
    required this.grams,
    this.raw = false,
    this.fat = CookingFat.oil,
    this.tsp = 1,
  });

  final Cut cut;
  final double grams;

  /// Weighed before cooking. Only for chicken.
  final bool raw;
  final CookingFat fat;
  final double tsp;

  static const minGrams = 25.0;
  static const maxGrams = 600.0;
  static const step = 25.0;

  CutBuild copyWith({
    Cut? cut,
    double? grams,
    bool? raw,
    CookingFat? fat,
    double? tsp,
  }) => CutBuild(
    cut: cut ?? this.cut,
    grams: grams ?? this.grams,
    raw: raw ?? this.raw,
    fat: fat ?? this.fat,
    tsp: tsp ?? this.tsp,
  );

  /// The raw weight it was cut from.
  double get rawGrams => switch (cut.cookedYield) {
    final cooked? when !raw => grams / cooked,
    _ => grams,
  };

  /// What's on the plate.
  double get plateGrams => switch (cut.cookedYield) {
    final cooked? when raw => grams * cooked,
    _ => grams,
  };

  /// "Chicken breast: 150 g cooked, in 1 tsp oil", "Paneer: 100 g, no oil".
  String get name {
    final weighed = cut.isChicken ? (raw ? ' raw' : ' cooked') : '';
    return '${cut.label}: ${grams.round()} g$weighed, ${_fatText(fat, tsp)}';
  }

  /// Names start with one of these.
  static List<String> prefixesFor(List<Cut> cuts) => [
    for (final cut in cuts) '${cut.label}: ',
  ];

  static final _pattern = RegExp(
    r'^(Chicken breast|Chicken thigh|Paneer|Low-fat paneer): (\d+) g'
    '(?: (raw|cooked))?, $_fatPattern\$',
  );

  /// The dish [name] describes, or null if it isn't one of these.
  static CutBuild? parse(String name) {
    final match = _pattern.firstMatch(name);
    if (match == null) return null;
    final cut = Cut.values.where((c) => c.label == match[1]).firstOrNull;
    final grams = double.tryParse(match[2]!);
    final fat = _readFat(match[4], match[5], match[6]);
    if (cut == null || grams == null || fat == null) return null;
    if (grams < minGrams || grams > maxGrams) return null;
    if (cut.isChicken != (match[3] != null)) return null;
    return CutBuild(
      cut: cut,
      grams: grams,
      raw: match[3] == 'raw',
      fat: fat.$1,
      tsp: fat.$2,
    );
  }

  /// Its numbers from the catalogue's [foods], or null if one's missing.
  BuiltDish? build(Map<String, FoodItem> foods) {
    final meat = _part(foods, cut.food, 'g', rawGrams);
    final cookedIn = _fat(foods, fat, tsp);
    if (meat == null || cookedIn == null) return null;
    final total = _sum([meat, cookedIn]);
    return BuiltDish(
      name: name,
      unit: 'serving',
      nutrients: CalculatedNutrients(
        // On the plate: the cooked weight, and the fat.
        grams: plateGrams + cookedIn.grams,
        kcal: total.kcal,
        proteinG: total.proteinG,
        carbsG: total.carbsG,
        fatG: total.fatG,
      ),
    );
  }
}

/// The names a builder's dishes start with.
extension DishBuilderNames on DishBuilder {
  List<String> get prefixes => switch (this) {
    DishBuilder.chicken => CutBuild.prefixesFor(Cut.chicken),
    DishBuilder.paneer => CutBuild.prefixesFor(Cut.paneers),
  };

  /// Whether [name] is a dish this builder made.
  bool made(String name) => prefixes.any(name.startsWith);
}
