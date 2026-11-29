import 'dart:math' as math;

import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/oil.dart';
import 'package:aurafit/services/thali.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:flutter/foundation.dart';

// "What should I eat next?": three everyday Indian meals that fit what's
// left of the day's calories and protein, for the next meal not logged yet.
// Worked out on the phone from the catalogue, so it's instant and offline.

/// What a dish is made from, for the diets it fits.
enum _Made { plain, dairy, egg, meat }

bool _fits(_Made made, DietType? diet) => switch (diet) {
  DietType.veg => made == _Made.plain || made == _Made.dairy,
  DietType.egg => made != _Made.meat,
  DietType.vegan => made == _Made.plain,
  DietType.nonVeg || null => true,
};

/// One dish in a meal: catalogue food [food] (the number its id ends in),
/// in [unit], any of [counts] of it.
@immutable
class _Dish {
  const _Dish(
    this.food,
    this.unit,
    this.counts,
    this.made,
    this.short, {
    this.counted = false,
  });

  final int food;
  final String unit;

  /// The amounts it can come in; with more than one, the one that fits the
  /// budget best is picked.
  final List<double> counts;
  final _Made made;

  /// How the meal's line names it: "dal tadka".
  final String short;

  /// Its number is said in the line: "2 rotis".
  final bool counted;
}

@immutable
class _Meal {
  const _Meal(this.title, this.family, this.meals, this.dishes);

  final String title;

  /// Meals alike, like two ways of dal and rice: only one of them is shown.
  final String family;
  final Set<Meal> meals;
  final List<_Dish> dishes;
}

const _main = {Meal.lunch, Meal.dinner};

// Always offered with something else.
const _roti = _Dish(
  121,
  'medium roti',
  [1, 2, 3, 4],
  _Made.plain,
  'roti',
  counted: true,
);
const _rice = _Dish(147, 'katori', [1, 1.5, 2], _Made.plain, 'rice');
const _salad = _Dish(291, 'katori', [1], _Made.plain, 'salad');
const _chai = _Dish(311, 'cup', [1], _Made.dairy, 'chai');
const _dahi = _Dish(47, 'small katori', [1], _Made.dairy, 'dahi');
const _greenChutney = _Dish(281, 'tbsp', [2], _Made.plain, 'green chutney');
const _coconutChutney = _Dish(280, 'tbsp', [1], _Made.plain, 'coconut chutney');
const _toast = _Dish(
  380,
  'slice',
  [1, 2, 3],
  _Made.plain,
  'toast slice',
  counted: true,
);

const _meals = <_Meal>[
  // Breakfast.
  _Meal(
    'Poha & chai',
    'poha',
    {Meal.breakfast},
    [
      _Dish(257, 'katori', [1, 1.5, 2], _Made.plain, 'poha'),
      _chai,
    ],
  ),
  _Meal(
    'Besan chilla & dahi',
    'chilla',
    {Meal.breakfast},
    [
      _Dish(
        276,
        'chilla',
        [1, 2, 3],
        _Made.plain,
        'besan chilla',
        counted: true,
      ),
      _Dish(47, 'katori', [1], _Made.dairy, 'dahi'),
    ],
  ),
  _Meal(
    'Moong dal chilla',
    'chilla',
    {Meal.breakfast},
    [
      _Dish(
        277,
        'chilla',
        [1, 2, 3],
        _Made.plain,
        'moong chilla',
        counted: true,
      ),
      _greenChutney,
    ],
  ),
  _Meal(
    'Paneer moong chilla',
    'paneer-chilla',
    {Meal.breakfast},
    [
      _Dish(278, 'chilla', [1, 2], _Made.dairy, 'paneer chilla', counted: true),
      _greenChutney,
    ],
  ),
  _Meal(
    'Idli sambar',
    'idli',
    {Meal.breakfast},
    [
      _Dish(264, 'idli', [2, 3, 4], _Made.plain, 'idli', counted: true),
      _Dish(180, 'katori', [1], _Made.plain, 'sambar'),
      _coconutChutney,
    ],
  ),
  _Meal(
    'Pesarattu & chutney',
    'pesarattu',
    {Meal.breakfast},
    [
      _Dish(271, 'dosa', [1, 2, 3], _Made.plain, 'pesarattu', counted: true),
      _coconutChutney,
    ],
  ),
  _Meal(
    'Oats with milk & banana',
    'oats',
    {Meal.breakfast},
    [
      _Dish(260, 'bowl', [1], _Made.dairy, 'oats with milk'),
      _Dish(89, 'medium', [1], _Made.plain, 'banana'),
    ],
  ),
  _Meal(
    'Masala omelette & toast',
    'eggs',
    {Meal.breakfast},
    [
      _Dish(237, 'omelette (2 eggs)', [1], _Made.egg, 'masala omelette'),
      _toast,
    ],
  ),
  _Meal(
    'Boiled eggs, toast & chai',
    'eggs',
    {Meal.breakfast},
    [
      _Dish(235, 'egg', [2, 3], _Made.egg, 'boiled egg', counted: true),
      _Dish(380, 'slice', [2], _Made.plain, 'toast slice', counted: true),
      _chai,
    ],
  ),
  _Meal(
    'Paneer paratha & dahi',
    'paratha',
    {Meal.breakfast},
    [
      _Dish(
        134,
        'medium paratha',
        [1, 2],
        _Made.dairy,
        'paneer paratha',
        counted: true,
      ),
      _dahi,
    ],
  ),
  _Meal(
    'Aloo paratha & dahi',
    'paratha',
    {Meal.breakfast},
    [
      _Dish(
        133,
        'medium paratha',
        [1, 2],
        _Made.plain,
        'aloo paratha',
        counted: true,
      ),
      _dahi,
    ],
  ),
  _Meal(
    'Hung curd, banana & almonds',
    'curd-bowl',
    {Meal.breakfast},
    [
      _Dish(49, 'katori', [1], _Made.dairy, 'hung curd'),
      _Dish(89, 'medium', [1], _Made.plain, 'banana'),
      _Dish(104, 'almond', [6], _Made.plain, 'almond', counted: true),
    ],
  ),
  _Meal(
    'Upma & chai',
    'upma',
    {Meal.breakfast},
    [
      _Dish(258, 'katori', [1, 1.5], _Made.plain, 'upma'),
      _chai,
    ],
  ),
  _Meal(
    'Tofu bhurji & toast',
    'tofu',
    {Meal.breakfast},
    [
      _Dish(203, 'katori', [1], _Made.plain, 'tofu bhurji'),
      _toast,
    ],
  ),
  _Meal(
    'Sprouts chaat',
    'sprouts',
    {Meal.breakfast, Meal.snack},
    [
      _Dish(286, 'bowl', [1], _Made.plain, 'sprouts chaat'),
    ],
  ),

  // Lunch and dinner.
  _Meal('Roti, dal & sabzi', 'dal', _main, [
    _roti,
    _Dish(169, 'katori', [1], _Made.plain, 'dal tadka'),
    _Dish(223, 'katori', [1], _Made.plain, 'mix veg'),
    _salad,
  ]),
  _Meal('Dal chawal & bhindi', 'dal', _main, [
    _rice,
    _Dish(169, 'katori', [1], _Made.plain, 'dal tadka'),
    _Dish(214, 'katori', [1], _Made.plain, 'bhindi'),
  ]),
  _Meal('Roti & paneer bhurji', 'paneer', _main, [
    _roti,
    _Dish(195, 'katori', [1], _Made.dairy, 'paneer bhurji'),
    _salad,
  ]),
  _Meal('Roti & palak paneer', 'paneer', _main, [
    _roti,
    _Dish(197, 'katori', [1], _Made.dairy, 'palak paneer'),
    _salad,
  ]),
  _Meal('Rajma chawal', 'rajma', _main, [
    _rice,
    _Dish(184, 'katori', [1], _Made.plain, 'rajma'),
    _salad,
  ]),
  _Meal('Roti & soya chunks', 'soya', _main, [
    _roti,
    _Dish(204, 'katori', [1], _Made.plain, 'soya chunks'),
    _salad,
  ]),
  _Meal('Chole & roti', 'chole', _main, [
    _roti,
    _Dish(189, 'katori', [1], _Made.plain, 'chole'),
    _salad,
  ]),
  _Meal('Roti, tofu & moong dal', 'tofu', _main, [
    _Dish(121, 'medium roti', [1, 2, 3], _Made.plain, 'roti', counted: true),
    _Dish(203, 'katori', [1], _Made.plain, 'tofu bhurji'),
    _Dish(172, 'katori', [1], _Made.plain, 'moong dal'),
  ]),
  _Meal('Sambar rice & poriyal', 'sambar', _main, [
    _rice,
    _Dish(180, 'katori', [1], _Made.plain, 'sambar'),
    _Dish(224, 'katori', [1], _Made.plain, 'beans poriyal'),
  ]),
  _Meal('Khichdi & dahi', 'khichdi', _main, [
    _Dish(154, 'katori', [1, 1.5, 2], _Made.plain, 'moong dal khichdi'),
    _dahi,
  ]),
  _Meal('Khichdi & salad', 'khichdi', _main, [
    _Dish(154, 'katori', [1, 1.5, 2], _Made.plain, 'moong dal khichdi'),
    _salad,
  ]),
  _Meal('Egg curry & rice', 'egg', _main, [
    _rice,
    _Dish(241, 'egg + gravy', [2], _Made.egg, 'egg curry'),
    _salad,
  ]),
  _Meal('Roti & egg bhurji', 'egg', _main, [
    _roti,
    _Dish(239, 'katori', [1], _Made.egg, 'egg bhurji'),
    _salad,
  ]),
  _Meal('Chicken curry & rice', 'chicken', _main, [
    _rice,
    _Dish(246, 'katori', [1], _Made.meat, 'chicken curry'),
    _salad,
  ]),
  _Meal('Roti & chicken curry', 'chicken', _main, [
    _roti,
    _Dish(246, 'katori', [1], _Made.meat, 'chicken curry'),
    _salad,
  ]),
  _Meal('Tandoori chicken & roti', 'grilled-chicken', _main, [
    _Dish(243, 'breast', [1], _Made.meat, 'tandoori chicken'),
    _Dish(121, 'medium roti', [1, 2, 3], _Made.plain, 'roti', counted: true),
    _Dish(291, 'plate', [1], _Made.plain, 'salad'),
  ]),
  _Meal('Fish curry & rice', 'fish', _main, [
    _rice,
    _Dish(252, 'katori', [1], _Made.meat, 'fish curry'),
    _salad,
  ]),
  _Meal('Chicken salad bowl', 'salad-bowl', _main, [
    _Dish(290, 'bowl', [1], _Made.meat, 'chicken salad bowl'),
  ]),
  _Meal('Paneer salad bowl', 'salad-bowl', _main, [
    _Dish(289, 'bowl', [1], _Made.dairy, 'paneer salad bowl'),
  ]),

  // Snacks.
  _Meal(
    'Roasted chana & green tea',
    'chana',
    {Meal.snack},
    [
      _Dish(109, 'handful', [1, 2], _Made.plain, 'roasted chana'),
      _Dish(314, 'cup', [1], _Made.plain, 'green tea'),
    ],
  ),
  _Meal(
    'Dahi & an apple',
    'curd-fruit',
    {Meal.snack},
    [
      _Dish(47, 'katori', [1], _Made.dairy, 'dahi'),
      _Dish(90, 'medium', [1], _Made.plain, 'apple'),
    ],
  ),
  _Meal(
    'Boiled eggs',
    'eggs',
    {Meal.snack},
    [
      _Dish(235, 'egg', [2, 3], _Made.egg, 'boiled egg', counted: true),
    ],
  ),
  _Meal(
    'Chaas & makhana',
    'makhana',
    {Meal.snack},
    [
      _Dish(50, 'glass', [1], _Made.dairy, 'chaas'),
      _Dish(294, 'katori', [1], _Made.dairy, 'roasted makhana'),
    ],
  ),
  _Meal(
    'Paneer tikka',
    'paneer-tikka',
    {Meal.snack},
    [
      _Dish(
        201,
        'piece',
        [3, 4, 5, 6],
        _Made.dairy,
        'paneer tikka piece',
        counted: true,
      ),
    ],
  ),
  _Meal(
    'Chicken tikka',
    'chicken-tikka',
    {Meal.snack},
    [
      _Dish(
        245,
        'piece',
        [3, 4, 5, 6],
        _Made.meat,
        'chicken tikka piece',
        counted: true,
      ),
    ],
  ),
  _Meal(
    'Kala chana chaat',
    'chana-chaat',
    {Meal.snack},
    [
      _Dish(287, 'katori', [1], _Made.plain, 'kala chana chaat'),
    ],
  ),
  _Meal(
    'Sattu drink',
    'sattu',
    {Meal.snack},
    [
      _Dish(319, 'glass', [1], _Made.plain, 'sattu drink'),
    ],
  ),
  _Meal(
    'Dhokla & chutney',
    'dhokla',
    {Meal.snack},
    [
      _Dish(284, 'piece', [2, 3, 4], _Made.plain, 'dhokla', counted: true),
      _Dish(281, 'tbsp', [1], _Made.plain, 'green chutney'),
    ],
  ),
];

/// Every food and portion the suggestions use, for checking against the
/// catalogue.
@visibleForTesting
Iterable<(String foodId, String unit)> suggestionPortions() sync* {
  for (final meal in _meals) {
    for (final dish in meal.dishes) {
      yield (foodIdFor(dish.food), dish.unit);
    }
  }
}

/// One dish of a suggested meal, worked out for its portion.
@immutable
class SuggestedDish {
  const SuggestedDish({
    required this.food,
    required this.unit,
    required this.count,
    required this.oil,
    required this.nutrients,
    required this.short,
    required this.counted,
  });

  final FoodItem food;
  final String unit;
  final double count;

  /// Null for foods with no cooking oil to choose.
  final OilLevel? oil;
  final CalculatedNutrients nutrients;
  final String short;
  final bool counted;

  /// "2 rotis", or "dal tadka".
  String get line {
    if (!counted) return short;
    final n = count == count.roundToDouble()
        ? count.round().toString()
        : count.toString();
    return '$n ${pluralUnit(short, count)}';
  }

  /// The entry this dish makes, for [meal] on [day].
  NewMealEntry entry({required Meal meal, required DateTime day}) =>
      NewMealEntry(
        foodId: food.id,
        name: food.name,
        meal: meal,
        day: day,
        portionUnit: unit,
        portionCount: count,
        oilLevel: oil,
        grams: nutrients.grams,
        kcal: nutrients.kcal,
        proteinG: nutrients.proteinG,
        carbsG: nutrients.carbsG,
        fatG: nutrients.fatG,
        source: EntrySource.search,
      );
}

/// A whole meal to log in one go.
@immutable
class MealSuggestion {
  const MealSuggestion({required this.title, required this.dishes});

  final String title;
  final List<SuggestedDish> dishes;

  double get kcal => dishes.fold(0, (sum, d) => sum + d.nutrients.kcal);
  double get proteinG => dishes.fold(0, (sum, d) => sum + d.nutrients.proteinG);

  /// "2 rotis · dal tadka · mix veg · salad".
  String get line => dishes.map((d) => d.line).join(' · ');
}

/// The next meal and what would fit it.
@immutable
class NextMealPlan {
  const NextMealPlan({
    required this.meal,
    required this.kcalBudget,
    required this.proteinBudgetG,
    required this.suggestions,
  });

  final Meal meal;

  /// About how much of what's left this meal can take.
  final int kcalBudget;
  final int proteinBudgetG;
  final List<MealSuggestion> suggestions;
}

/// Each meal's usual share of the day, in percent.
const _share = {
  Meal.breakfast: 25,
  Meal.lunch: 35,
  Meal.snack: 10,
  Meal.dinner: 30,
};

/// The first meal from [current] on that nothing is logged for yet, or null
/// once dinner has been logged.
Meal? nextMeal({required Meal current, required Set<Meal> logged}) {
  for (final meal in Meal.inDayOrder.skip(Meal.inDayOrder.indexOf(current))) {
    if (!logged.contains(meal)) return meal;
  }
  return null;
}

/// Three meals for [meal] that fit its share of what's left of the day,
/// for [diet], from the catalogue's [foods]. The protein left counts most;
/// they never go over the calories left. Null when there's too little left
/// for a meal, or nothing fits.
///
/// Foods already eaten [today] come lower, so the day has variety; foods
/// the person [usual]ly has at this meal come higher. Close calls change
/// from [day] to day, so the same three don't come up every time.
NextMealPlan? suggestMeals({
  required Meal meal,
  required DateTime day,
  required Map<String, FoodItem> foods,
  required DietType? diet,
  required Set<Meal> logged,
  required double eatenKcal,
  required int targetKcal,
  required double eatenProteinG,
  required int targetProteinG,
  Set<String> today = const {},
  Set<String> usual = const {},
  Map<String, LastPortion> lastPortions = const {},
}) {
  final later = Meal.inDayOrder
      .skip(Meal.inDayOrder.indexOf(meal))
      .where((m) => m == meal || !logged.contains(m));
  final share = _share[meal]! / later.fold(0, (sum, m) => sum + _share[m]!);
  final kcalLeft = targetKcal - eatenKcal;
  final budget = math.min(kcalLeft * share, 1000.0);
  if (budget < 150) return null;
  final protein = math.max(0.0, targetProteinG - eatenProteinG) * share;

  final seed = day.difference(DateTime(2026)).inDays;
  final scored = <(double, String, MealSuggestion)>[];
  for (final (index, template) in _meals.indexed) {
    if (!template.meals.contains(meal)) continue;
    if (!template.dishes.every((d) => _fits(d.made, diet))) continue;
    final best = _bestFit(template, foods, lastPortions, budget, protein);
    if (best == null) continue;
    var score = best.$1;
    for (final dish in best.$2.dishes) {
      if (today.contains(dish.food.id)) score += 0.15;
    }
    if (best.$2.dishes.any((d) => usual.contains(d.food.id))) score -= 0.12;
    // Ties broken a little differently each day.
    score += ((seed * 31 + index * 17) % 13) / 130;
    scored.add((score, template.family, best.$2));
  }
  scored.sort((a, b) => a.$1.compareTo(b.$1));
  final families = <String>{};
  final picked = <MealSuggestion>[];
  for (final (_, family, suggestion) in scored) {
    if (!families.add(family)) continue;
    picked.add(suggestion);
    if (picked.length == 3) break;
  }
  if (picked.isEmpty) return null;
  return NextMealPlan(
    meal: meal,
    kcalBudget: budget.round(),
    proteinBudgetG: protein.round(),
    suggestions: picked,
  );
}

/// [template] in the amounts that fit [budget] and [protein] best, and how
/// well (lower is better), or null if its foods aren't in the catalogue or
/// it can't fit.
(double, MealSuggestion)? _bestFit(
  _Meal template,
  Map<String, FoodItem> foods,
  Map<String, LastPortion> lastPortions,
  double budget,
  double protein,
) {
  final resolved = <(FoodItem, _Dish)>[];
  for (final dish in template.dishes) {
    final food = foods[foodIdFor(dish.food)];
    if (food == null || !food.portions.any((p) => p.unit == dish.unit)) {
      return null;
    }
    resolved.add((food, dish));
  }
  (double, MealSuggestion)? best;
  // Every mix of amounts: a few dozen at most.
  void tryFrom(int i, List<SuggestedDish> sofar) {
    if (i == resolved.length) {
      final suggestion = MealSuggestion(
        title: template.title,
        dishes: List.unmodifiable(sofar),
      );
      final kcal = suggestion.kcal;
      if (kcal > budget * 1.1 + 25) return;
      final score =
          (kcal - budget * 0.9).abs() / budget +
          1.2 *
              math.max(0, protein - suggestion.proteinG) /
              math.max(protein, 10);
      if (best == null || score < best!.$1) best = (score, suggestion);
      return;
    }
    final (food, dish) = resolved[i];
    final oil = food.source == 'recipe'
        ? (lastPortions[food.id]?.oil ?? food.defaultOil)
        : null;
    for (final count in dish.counts) {
      tryFrom(i + 1, [
        ...sofar,
        SuggestedDish(
          food: food,
          unit: dish.unit,
          count: count,
          oil: oil,
          nutrients: food.calculate(
            unit: dish.unit,
            count: count,
            oilLevel: oil,
          ),
          short: dish.short,
          counted: dish.counted,
        ),
      ]);
    }
  }

  tryFrom(0, const []);
  return best;
}
