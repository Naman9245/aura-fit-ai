import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/dish_builder.dart';
import 'package:aurafit/services/oil.dart';
import 'package:aurafit/services/thali.dart';
import 'package:flutter/foundation.dart';

// One "Egg" in the logger. Rather than a row for two eggs and another for
// three whites, there's a single page: how it was made, how many, and the
// oil. Boiled eggs, curry, bhurji and fried eggs are logged as their food
// in the catalogue; an omelette is worked out from what went in.

/// How an egg was made.
enum EggWay {
  boiled('Boiled', 'Boiled egg', 235, 'egg'),
  omelette('Omelette', 'Omelette', null, 'egg'),
  curry('Curry', 'Egg curry', 241, 'egg + gravy'),
  bhurji('Bhurji', 'Egg bhurji', 239, 'egg'),
  fried('Fried', 'Fried egg', 240, 'egg');

  const EggWay(this.label, this.title, this.food, this.unit);

  /// On its tile.
  final String label;

  /// On its card in search.
  final String title;

  /// Its food in the catalogue, by number. Null for an omelette.
  final int? food;

  /// What one egg of it is counted in.
  final String unit;

  /// Whether egg whites can go with it: a curry is asked for by its eggs.
  bool get takesWhites => this == boiled || this == omelette;
}

/// More of the catalogue's eggs, by number.
const boiledWhite = 236;
const masalaOmelette = 237;
const whiteOmelette = 238;

/// The foods the Egg page stands for: they get no row of their own.
final Set<String> eggPageFoods = {
  for (final number in const [235, 236, 237, 238, 239, 240, 241])
    foodIdFor(number),
};

/// Dishes with egg in them that aren't one of its ways, by number.
const eggDishes = [307, 433, 140, 676, 164, 168, 631, 310, 764, 630];

/// What was had: [eggs] made one [way].
@immutable
class EggChoice {
  const EggChoice({
    this.way = EggWay.boiled,
    this.eggs = 2,
    this.whites = 0,
    this.addIns = const {},
    this.fat = CookingFat.oil,
    this.tsp = 1,
    this.oil = OilLevel.home,
  });

  /// [omelette], as it was made last time. One with some of what makes a
  /// masala omelette counts as one.
  factory EggChoice.from(OmeletteBuild omelette) => EggChoice(
    way: EggWay.omelette,
    eggs: omelette.eggs,
    whites: omelette.whites,
    addIns: omelette.addIns.any(AddIn.masala.contains)
        ? {...AddIn.masala, ...omelette.addIns}
        : omelette.addIns,
    fat: omelette.fat,
    tsp: omelette.tsp,
  );

  /// Where the page starts: the last egg in the diary's [newest] entries,
  /// changed to what was asked for.
  factory EggChoice.start(EggAsk ask, [List<PastEntry> newest = const []]) {
    var choice =
        last(newest, way: ask.way) ?? EggChoice(way: ask.way ?? EggWay.boiled);
    if (ask.whites) {
      if (choice.countedWhites == 0 || ask.count != null) {
        choice = choice.copyWith(eggs: 0, whites: ask.count ?? 3);
      }
    } else if (ask.count case final count?) {
      choice = choice.copyWith(eggs: count);
    }
    if (ask.addIns case final addIns?) {
      choice = choice.copyWith(addIns: addIns);
    }
    return choice.valid ? choice : choice.copyWith(eggs: 1);
  }

  /// The newest of the diary's [entries] that is an egg, made [way] if one
  /// is asked for, or null when there isn't any.
  static EggChoice? last(List<PastEntry> entries, {EggWay? way}) {
    for (final entry in entries) {
      final choice = _read(entry, entries);
      if (choice != null && (way == null || choice.way == way)) return choice;
    }
    return null;
  }

  static EggChoice? _read(PastEntry entry, List<PastEntry> all) {
    final id = entry.foodId;
    if (id == null) {
      final omelette = OmeletteBuild.parse(entry.name);
      return omelette == null ? null : EggChoice.from(omelette);
    }
    int count(PastEntry entry) =>
        (entry.count ?? 1).round().clamp(1, OmeletteBuild.maxEggs);
    final eggId = foodIdFor(EggWay.boiled.food!);
    final whiteId = foodIdFor(boiledWhite);
    if (id == eggId || id == whiteId) {
      // Eggs and whites boiled together were added at the same moment.
      int had(String food) => switch (all
          .where(
            (e) =>
                e.foodId == food &&
                e.eatenAt.difference(entry.eatenAt).abs() <=
                    const Duration(seconds: 30),
          )
          .firstOrNull) {
        null => 0,
        final found => count(found),
      };
      return EggChoice(eggs: had(eggId), whites: had(whiteId));
    }
    for (final way in EggWay.values) {
      final food = way.food;
      if (food == null || id != foodIdFor(food) || entry.unit != way.unit) {
        continue;
      }
      return EggChoice(
        way: way,
        eggs: count(entry),
        oil: entry.oil ?? OilLevel.home,
      );
    }
    return null;
  }

  static const maxEggs = OmeletteBuild.maxEggs;
  static const maxWhites = OmeletteBuild.maxWhites;

  final EggWay way;
  final int eggs;
  final int whites;

  /// What went into an omelette, and what it was cooked in.
  final Set<AddIn> addIns;
  final CookingFat fat;
  final double tsp;

  /// How much oil a curry, bhurji or fried egg had.
  final OilLevel oil;

  EggChoice copyWith({
    EggWay? way,
    int? eggs,
    int? whites,
    Set<AddIn>? addIns,
    CookingFat? fat,
    double? tsp,
    OilLevel? oil,
  }) => EggChoice(
    way: way ?? this.way,
    eggs: eggs ?? this.eggs,
    whites: whites ?? this.whites,
    addIns: addIns ?? this.addIns,
    fat: fat ?? this.fat,
    tsp: tsp ?? this.tsp,
    oil: oil ?? this.oil,
  );

  /// The whites that count: none in a curry, however many were set before.
  int get countedWhites => way.takesWhites ? whites : 0;

  /// There's something in it.
  bool get valid => eggs + countedWhites > 0;

  bool get isMasala => addIns.containsAll(AddIn.masala);

  /// The fewest eggs it can go down to: with whites in, none at all.
  int get fewestEggs => countedWhites > 0 ? 0 : 1;

  OmeletteBuild get omelette => OmeletteBuild(
    eggs: eggs,
    whites: whites,
    addIns: addIns,
    fat: fat,
    tsp: tsp,
  );

  /// "2 boiled eggs and 1 white", "Egg curry with 2 eggs in it".
  String get sentence {
    final whites = countedWhites;
    String of(int n, String one, String many) => '$n ${n == 1 ? one : many}';
    final made = [
      if (eggs > 0) of(eggs, 'egg', 'eggs'),
      if (whites > 0) of(whites, 'white', 'whites'),
    ].join(' and ');
    return switch (way) {
      EggWay.boiled when eggs == 0 => of(
        whites,
        'boiled egg white',
        'boiled egg whites',
      ),
      EggWay.boiled => [
        of(eggs, 'boiled egg', 'boiled eggs'),
        if (whites > 0) of(whites, 'white', 'whites'),
      ].join(' and '),
      EggWay.omelette =>
        '${isMasala
            ? 'Masala omelette'
            : addIns.isEmpty
            ? 'Plain omelette'
            : 'Omelette'} with $made',
      EggWay.curry => 'Egg curry with $made in it',
      EggWay.bhurji => 'Bhurji made of $made',
      EggWay.fried => of(eggs, 'fried egg', 'fried eggs'),
    };
  }

  /// What it adds to the diary: one entry, or two when whites were boiled
  /// along with the eggs. Empty when a food is missing.
  List<NewMealEntry> entries(
    Map<String, FoodItem> foods, {
    required Meal meal,
    required DateTime day,
  }) {
    if (!valid) return const [];
    if (way == EggWay.omelette) {
      final dish = omelette.build(foods);
      return dish == null ? const [] : [dish.entry(meal: meal, day: day)];
    }
    NewMealEntry? entry(int number, String unit, int count) {
      final food = foods[foodIdFor(number)];
      if (food == null || !food.portions.any((p) => p.unit == unit)) {
        return null;
      }
      final level = way == EggWay.boiled ? null : oil;
      final calc = food.calculate(
        unit: unit,
        count: count.toDouble(),
        oilLevel: level,
      );
      return NewMealEntry(
        foodId: food.id,
        name: food.name,
        meal: meal,
        day: day,
        portionUnit: unit,
        portionCount: count.toDouble(),
        oilLevel: level,
        grams: calc.grams,
        kcal: calc.kcal,
        proteinG: calc.proteinG,
        carbsG: calc.carbsG,
        fatG: calc.fatG,
        source: EntrySource.search,
      );
    }

    final all = [
      if (eggs > 0) entry(way.food!, way.unit, eggs),
      if (countedWhites > 0) entry(boiledWhite, 'egg white', countedWhites),
    ];
    return all.contains(null) ? const [] : all.nonNulls.toList();
  }

  /// Its numbers, or null while the foods are loading.
  CalculatedNutrients? nutrients(Map<String, FoodItem> foods) {
    final all = entries(foods, meal: Meal.breakfast, day: DateTime(2026));
    if (all.isEmpty) return null;
    double sum(double Function(NewMealEntry) of) =>
        all.fold(0, (total, e) => total + of(e));
    return CalculatedNutrients(
      grams: sum((e) => e.grams),
      kcal: sum((e) => e.kcal),
      proteinG: sum((e) => e.proteinG),
      carbsG: sum((e) => e.carbsG),
      fatG: sum((e) => e.fatG),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EggChoice &&
      other.way == way &&
      other.eggs == eggs &&
      other.whites == whites &&
      setEquals(other.addIns, addIns) &&
      other.fat == fat &&
      other.tsp == tsp &&
      other.oil == oil;

  @override
  int get hashCode => Object.hash(
    way,
    eggs,
    whites,
    Object.hashAllUnordered(addIns),
    fat,
    tsp,
    oil,
  );
}

/// What a search asks of the Egg page: "2 boiled eggs", "cheese omelette".
@immutable
class EggAsk {
  const EggAsk({
    this.way,
    this.count,
    this.whites = false,
    this.addIns,
    this.only = true,
  });

  /// For [food], one the Egg page stands for: tapped among the usual foods.
  factory EggAsk.food(FoodItem food) => switch (int.tryParse(
    food.id.split('-').last,
    radix: 16,
  )) {
    boiledWhite => const EggAsk(way: EggWay.boiled, whites: true),
    masalaOmelette => const EggAsk(way: EggWay.omelette, addIns: AddIn.masala),
    whiteOmelette => const EggAsk(way: EggWay.omelette, whites: true),
    final number => EggAsk(
      way: EggWay.values.where((way) => way.food == number).firstOrNull,
    ),
  };

  final EggWay? way;

  /// How many, when a number was typed.
  final int? count;

  /// Egg whites were asked for, not whole eggs.
  final bool whites;

  /// What goes into an omelette: nothing for a plain one. Null when it
  /// wasn't said.
  final Set<AddIn>? addIns;

  /// Nothing else was asked for: "egg biryani" and "bread omelette" are
  /// dishes of their own.
  final bool only;
}

/// Words for the egg itself. Never folded: "anda" would become "ada", which
/// is a dish.
const _eggWords = {'egg', 'eggs', 'anda', 'ande', 'andaa', 'aanda', 'andey'};
const _whiteWords = ['white', 'whites', 'safedi'];

/// Words that go with an egg without making it another dish.
const _plainWords = [
  'plain',
  'sada',
  'simple',
  'whole',
  'half',
  'piece',
  'pieces',
];

/// Words that say how an egg was made.
const _wayWords = {
  EggWay.boiled: ['boiled', 'boil', 'ubla', 'uble', 'ubala', 'poached', 'hard'],
  EggWay.omelette: ['omelette', 'omelet', 'omlet', 'omlette', 'amlet'],
  EggWay.curry: ['curry', 'tari', 'gravy', 'kulambu', 'dalna', 'salan'],
  EggWay.bhurji: ['bhurji', 'burji', 'bhurjee', 'scrambled', 'akuri'],
  EggWay.fried: ['fried', 'fry', 'sunny', 'side', 'up', 'bullseye'],
};

/// Words for what goes into an omelette.
const _addInWords = {
  AddIn.onion: ['onion', 'pyaz'],
  AddIn.tomato: ['tomato', 'tamatar'],
  AddIn.capsicum: ['capsicum', 'shimla'],
  AddIn.greens: ['chilli', 'mirchi', 'coriander'],
  AddIn.spinach: ['spinach', 'palak'],
  AddIn.mushroom: ['mushroom'],
  AddIn.cheese: ['cheese'],
  AddIn.paneer: ['paneer'],
  AddIn.milk: ['milk'],
};

const _joining = {'and', 'aur', 'with', 'of', 'the', 'in', 'ka', 'ki', 'ke'};

/// What [query] asks of the Egg page, or null when it isn't about eggs. The
/// word still being typed counts once three letters of it are in.
EggAsk? eggAskFor(String query) {
  final words = [
    for (final word in query.trim().toLowerCase().split(RegExp(r'[\s,+&]+')))
      if (word.isNotEmpty && !_joining.contains(word)) word,
  ];
  if (words.isEmpty) return null;
  var egg = false;
  var whites = false;
  var masala = false;
  var plain = false;
  final numbers = <int>[];
  final ways = <EggWay>{};
  final others = <String>[];
  bool says(String word, List<String> known, {required bool typing}) {
    final folded = foldSpelling(word);
    return known
        .map(foldSpelling)
        .any((w) => w == folded || typing && w.startsWith(folded));
  }

  for (final (i, word) in words.indexed) {
    final typing = i == words.length - 1 && word.length >= 3;
    final way = _wayWords.entries
        .where((e) => says(word, e.value, typing: typing))
        .firstOrNull
        ?.key;
    if (int.tryParse(word) case final number?) {
      numbers.add(number);
    } else if (_eggWords.contains(word)) {
      egg = true;
    } else if (way != null) {
      egg = egg || way == EggWay.omelette;
      ways.add(way);
    } else if (says(word, const ['masala'], typing: typing)) {
      masala = true;
    } else if (says(word, _whiteWords, typing: typing)) {
      whites = true;
    } else if (says(word, _plainWords, typing: typing)) {
      plain = plain || word == 'plain' || word == 'sada';
    } else {
      others.add(word);
    }
  }
  if (!egg) return null;
  var way = EggWay.values.where(ways.contains).firstOrNull;
  // "Egg masala" is the curry; "masala omelette" is an omelette.
  if (masala) way ??= EggWay.curry;
  if (whites) way ??= EggWay.boiled;
  final addIns = <AddIn>{if (masala) ...AddIn.masala};
  if (way == EggWay.omelette) {
    others.removeWhere((word) {
      final addIn = _addInWords.entries
          .where((e) => says(word, e.value, typing: false))
          .firstOrNull
          ?.key;
      if (addIn == null) return false;
      addIns.add(addIn);
      return true;
    });
  }
  final count = numbers.length == 1 ? numbers.single : null;
  return EggAsk(
    way: way,
    count: count != null && count >= 1 && count <= EggChoice.maxEggs
        ? count
        : null,
    whites: whites,
    addIns: way == EggWay.omelette && (plain || addIns.isNotEmpty)
        ? addIns
        : null,
    only: others.isEmpty,
  );
}
