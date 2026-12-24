import 'dart:math' as math;

import 'package:aurafit/data/food_repository.dart';
import 'package:flutter/foundation.dart';

/// Finds the food in the list that a dish said in words is, for the meals
/// the AI reads.
///
/// What a dish is called last is what it is: "moong dal" is a dal, and a
/// moong dal chilla only comes when someone says chilla. Of the foods whose
/// words fit, the one with the fewest words nobody said wins, and one that
/// comes in the unit said: a dal by the bowl, a chilla by the piece.
///
/// The AI's own calories only choose between foods that fit, so a wild guess
/// can't turn a dal into something else. When nothing fits there's no match
/// and the AI's estimate stands. That beats exact numbers for the wrong dish.
class FoodMatcher {
  FoodMatcher._(this._foods);

  /// The matcher for [foods], made once for each list.
  factory FoodMatcher.of(List<FoodItem> foods) =>
      _made[foods] ??= FoodMatcher._(foods);

  static final _made = Expando<FoodMatcher>();

  final List<FoodItem> _foods;
  late final _asSpelled = _Index(_foods, (word) => word);

  /// The same with Hinglish spellings folded ("daal", "laccha"). It's only
  /// asked about words that the list doesn't have, since folding also makes a
  /// few different words alike.
  late final _folded = _Index(_foods, foldSpelling);

  /// The food called [said], or null when none in the list is that dish.
  /// [kcalPer100g] is what the AI thinks it has, if it said.
  FoodItem? find(String said, {String unit = 'g', double? kcalPer100g}) {
    final by = _singular(unit.toLowerCase());
    final guess = kcalPer100g != null && kcalPer100g > 0 ? kcalPer100g : null;
    final (:food, :settled) = _asSpelled.find(said, by, guess);
    if (settled || _asSpelled.knows(said)) return food;
    return _folded.find(said, by, guess).food;
  }
}

/// The portion of [food] that [unit] means, or null when it doesn't come in
/// that: a dal has no pieces. [gramsEach] is what one weighs, if known.
FoodPortion? portionCalled(FoodItem food, String unit, {double? gramsEach}) {
  final said = _singular(unit.toLowerCase());
  if (said.isEmpty || saysWeight(said)) return null;
  final isPiece = said == 'piece' || said == 'pc';
  final portions = [
    for (final p in food.portions)
      if (p.unit != 'g')
        if (!isPiece || !_notAPiece.any(p.unit.toLowerCase().contains)) p,
  ];

  // "plate (2 slices)" is a plate, and no slice.
  String nameOf(FoodPortion p) => p.unit.toLowerCase().split('(').first.trim();

  for (final name in [said, ...?_sameUnit[isPiece ? 'piece' : said]]) {
    final called = portions.where((p) {
      final own = nameOf(p);
      return own.contains(name) || name.contains(own);
    });
    if (called.isEmpty) continue;
    // The one called just that, so a katori and no small katori. When the food
    // comes in sizes, a unit said plainly, like "paratha", is the medium one.
    return called.where((p) => nameOf(p) == name).firstOrNull ??
        called.where((p) => nameOf(p).startsWith('medium ')).firstOrNull ??
        called.first;
  }

  // "1 piece" of something counted by its own name, like a gulab jamun. An
  // omelette comes by the egg too, and paneer by the cube and the slice: it's
  // the one that weighs about the same.
  if (!isPiece || portions.isEmpty) return null;
  if (gramsEach == null) return portions.first;
  return portions.reduce(
    (a, b) => (b.grams - gramsEach).abs() < (a.grams - gramsEach).abs() ? b : a,
  );
}

/// "eggs" as "egg" and "curries" as "curry", but "fries" as they are: one
/// fry is another thing.
String _singular(String word) {
  if (word.endsWith('ies')) {
    return word.length > 5 ? '${word.substring(0, word.length - 3)}y' : word;
  }
  return word.length > 3 && word.endsWith('s') && !word.endsWith('ss')
      ? word.substring(0, word.length - 1)
      : word;
}

/// Whether [unit] is a weight or a volume, which every food can come in.
bool saysWeight(String unit) => switch (unit.toLowerCase()) {
  'g' || 'gram' || 'grams' || 'ml' => true,
  _ => false,
};

/// Household units that stand in for each other. "medium" finds the usual
/// size of a bread or snack counted by its own name.
const _sameUnit = <String, List<String>>{
  'bowl': ['katori'],
  'katori': ['bowl'],
  'piece': ['medium'],
  'roti': ['chapati', 'medium', 'piece'],
  'chapati': ['roti', 'medium', 'piece'],
  'phulka': ['roti', 'chapati', 'medium', 'piece'],
  'paratha': ['medium', 'piece'],
  'egg': ['piece'],
  'white': ['egg white'],
  'cup': ['glass', 'katori'],
  'glass': ['cup'],
  'packet': ['pack', 'tetrapak'],
};

/// Portions that hold many pieces, or none: 10 pistachios aren't 10 handfuls.
const _notAPiece = [
  ...['katori', 'bowl', 'plate', 'cup', 'glass', 'mug', 'tbsp', 'tsp'],
  ...['pack', 'tetrapak', 'handful', 'bunch', 'serving'],
];

// --- What the words mean -------------------------------------------------

/// Words for the same thing, in English and Hindi or spelled another way.
/// The first is the one used.
const _sameWords = [
  'rice chawal bhaat bhat',
  'masoori masuri',
  'curd dahi yogurt yoghurt',
  'milk doodh',
  'egg anda ande',
  'omelette omelet omlet omlette',
  'potato aloo alu',
  'bhindi bhendi okra ladyfinger',
  'baingan eggplant brinjal',
  'palak spinach',
  'methi fenugreek',
  'matar pea mutter',
  'gobi gobhi cauliflower',
  'parwal parval',
  'kaddu pumpkin',
  'dal daal lentil',
  'sambar sambhar',
  'moong mung',
  'toor tuvar arhar',
  'chole chhole chickpea',
  'onion pyaz pyaaz kanda',
  'jeera zeera cumin',
  'coriander dhaniya',
  'mint pudina',
  'tea chai',
  'chilli chilly',
  'carrot gajar',
  'suji sooji rava semolina',
  'semiya vermicelli',
  'seviyan sewai sevai sevaiyan',
  'daliya dalia',
  'ragi nachni',
  'banana kela',
  'prawn shrimp jhinga',
  'fish machli machhi macchi',
  'pomfret paplet',
  'keema kheema',
  'chicken murgh murg murga',
  'mutton gosht lamb goat',
  'bhurji bhurjee',
  'roti rotti chapati',
  'paratha parantha',
  'lachha laccha',
  'chilla cheela',
  'puri poori',
  'phulka fulka',
  'rumali roomali',
  'makki makke',
  'idli idly',
  'vada wada',
  'uttapam uthappam',
  'khichdi kichdi khichri kichadi',
  'pakora pakoda',
  'khakhra khakra',
  'sabzi sabji',
  'boondi bundi',
  'ladoo laddu',
  'peda pedha',
  'veg vegetable veggie',
  'mix mixed',
  'fry fried',
  'curry gravy',
  'roasted roast',
  'tandoori tandori',
  'shake milkshake',
  'skimmed skim',
  'chocolate choc',
];

/// Little words that join others.
const _joining = {
  ...{'with', 'and', 'of', 'the', 'in', 'home', 'style'},
  ...{'aur', 'ke', 'ka', 'ki', 'saath', 'wala', 'wali', 'wale'},
  ...{'di', 'da', 'chi', 'nu', 'ni'},
};

/// Say how much, or that it's the usual one: "homemade dal", "hot milk".
const _filler = {
  ...{'plain', 'sada', 'simple', 'whole', 'fresh', 'homemade', 'hot', 'cold'},
  ...{'yellow', 'split'},
  ...{'pure', 'desi', 'indian', 'punjabi', 'gujarati', 'natural', 'classic'},
  ...{'original', 'regular', 'normal', 'standard', 'ripe', 'veg'},
  ...{'small', 'medium', 'large', 'piece', 'slice', 'sliced', 'chopped'},
  ...{'diced', 'cube', 'chunk', 'granule', 'scoop', 'bowl', 'cup', 'glass'},
  ...{'plate', 'packet', 'serving', 'concentrate', 'powder', 'boneless'},
  ...{'kernel'},
  ...{'skinless', 'lean', 'basmati', 'sona', 'masoori'},
};

/// Say how it's cooked or cut.
const _cooking = {
  ...{'cooked', 'boiled', 'steamed', 'roasted', 'grilled', 'soaked'},
  ...{'salted', 'tawa', 'porridge', 'breast', _dry},
};

/// Those of them that don't make a curry or a sabzi.
const _noCurry = {'boiled', 'steamed', 'soaked', 'roasted', 'grilled'};

/// Say it's made into a dish. "Paneer curry" is never the plain paneer.
const _madeInto = {
  ...{'masala', 'curry', 'sabzi', 'fry', 'tadka'},
  ...{'bhaji', 'poriyal', 'thoran', 'stir'},
};

const _rawWords = {'raw', 'uncooked', 'kaccha', 'kacha'};

/// Of a dish it's without gravy, like dry chilli paneer. Of anything else
/// it's uncooked.
const _dry = 'dry';

/// What goes into a dish and is often named last: chicken keema matar isn't a
/// kind of peas.
const _addIns = {'matar', 'malai', 'ghee'};

/// Meat, fish and egg, which many people don't eat. A food with any of it is
/// only found when that's said, or by just its own name: a mayo sandwich isn't
/// a chicken one.
const _meat = {
  ...{'chicken', 'mutton', _mince, 'mangsho', 'kaleji', 'liver'},
  ...{'bheja', 'paya', 'pork', 'duck', 'egg', 'omelette', 'fish', 'machher'},
  ...{'meen', 'rohu', 'surmai', 'pomfret', 'hilsa', 'ilish', 'bangda'},
  ...{'mackerel', 'bombil', 'prawn', 'crab', 'squid'},
};

/// The one of them that also comes without meat: "veg keema".
const _mince = 'keema';

/// What a short name usually means, by a name as it's written in the list:
/// "milk" could be a dozen milks there. With two, it's the one that comes in
/// the unit said: a packet of maggi is the dry pack, a bowl is cooked. Or it's
/// the one with calories that fit: 100 g of basmati may be weighed dry.
@visibleForTesting
const usualFoods = <String, List<String>>{
  // Dals and beans
  'plain dal': ['sadi dal'],
  'boiled dal': ['sadi dal'],
  'black dal': ['maa ki dal'],
  'moong': ['moong dal tadka', 'dhuli moong'],
  'green moong': ['sabut moong dal', 'sabut moong'],
  'sabut moong': ['sabut moong dal', 'sabut moong'],
  'masoor': ['masoor dal tadka', 'lal masoor'],
  'sprouts': ['sprouted moong'],
  'rajma dal': ['rajma curry'],
  'toor': ['toor dal', 'toor dal raw'],
  'urad': ['white urad dal', 'dhuli urad'],
  'split peas': ['matar dal'],
  'black chickpeas': ['kala chana', 'desi chana'],
  'matki': ['matki chi usal', 'matki'],
  'nutrela': ['nutrela sabzi', 'fortune soya chunks'],
  'tofu': ['soya paneer'],
  'firm tofu': ['soya paneer'],
  'scrambled tofu': ['scrambled soya paneer'],
  // Breads, breakfast and sabzis
  'wheat roti': ['roti'],
  'rumali': ['rumali roti'],
  'brown bread toast': ['brown bread slice'],
  'semiya': ['namkeen seviyan', 'semiya raw'],
  'seviyan': ['sewai kheer', 'semiya raw'],
  'sabudana': ['sabudana khichdi', 'sabudana'],
  'chilla': ['besan chilla'],
  'bottle gourd': ['lauki'],
  'bottle gourd sabzi': ['lauki'],
  'bottle gourd curry': ['lauki'],
  'pointed gourd': ['apple gourd sabzi'],
  'colocasia leaves': ['alu chi bhaji'],
  'green beans': ['beans thoran', 'haricot beans'],
  'vegetables': ['sauteed vegetables'],
  'poriyal': ['beans thoran'],
  'thoran': ['patta gobi poriyal'],
  'paneer masala': ['paneer makhani'],
  'paneer curry': ['paneer makhani'],
  'tandoori paneer': ['tandoori paneer tikka'],
  'achari paneer': ['tandoori paneer tikka'],
  'grilled paneer': ['tandoori paneer tikka'],
  'mustard greens': ['sarson ka saag'],
  'rohu': ['fish curry', 'rohu machli'],
  'rohu curry': ['fish curry'],
  'katla': ['fish curry', 'katla'],
  'surmai': ['fish curry', 'seer fish'],
  'surmai curry': ['fish curry'],
  'rogan josh': ['mutton masala'],
  'wings': ['tandoori wings'],
  'paneer sandwich': ['high protein veg sandwich'],
  'porridge': ['milk oatmeal'],
  'saffola': ['masala oats packet'],
  'maggi': ['prepared maggi', 'maggi dry cake'],
  'maggi noodles': ['prepared maggi', 'maggi dry cake'],
  // Eggs
  'egg': ['hard boiled egg'],
  'whole egg': ['hard boiled egg'],
  'raw egg': ['kacha anda'],
  'yolk': ['yellow of egg'],
  'half boiled egg': ['hard boiled egg'],
  'soft boiled egg': ['hard boiled egg'],
  'poached egg': ['hard boiled egg'],
  'sunny side up': ['fried egg'],
  'half fry egg': ['fried egg'],
  'bullseye': ['bullseye egg'],
  // Drinks
  'boiled milk': ['cow milk'],
  'milk without sugar': ['cow milk'],
  'toned milk': ['mother dairy toned milk'],
  'black tea': ['green tea'],
  'black coffee without sugar': ['kali coffee'],
  'butter milk': ['chaas'],
  'masala buttermilk': ['chaas'],
  'lemon water': ['fresh lime water'],
  'fresh lime': ['fresh lime water'],
  'tender coconut': ['nariyal pani'],
  'horlicks': ['horlicks milk', 'health drink mix'],
  'bournvita': ['bournvita milk', 'health drink mix'],
  'sugarcane': ['sugarcane juice'],
  'sattu': ['sattu', 'protein sattu drink'],
  'raw mango': ['aam', 'aam panna'],
  // Raw things and what goes with a meal
  'onion': ['vengayam'],
  'sona masoori': ['boiled rice', 'sona masuri'],
  'basmati': ['boiled rice', 'basmati raw'],
  'boiled potato': ['batata'],
  'atta': ['wheat flour'],
  'kachumber': ['indian green salad'],
  'coconut': ['khobra'],
  'peanut butter': ['creamy peanut butter'],
  'pomegranate seeds': ['anar'],
  'sweet curd': ['mishti doi'],
  'sesame': ['safed til'],
  'flax': ['alsi'],
  // Snacks and sweets
  'corn chaat': ['masala corn'],
  'sweetcorn': ['corn'],
  'hot and sour': ['hot and sour soup'],
  'grilled cheese': ['cheese sandwich'],
  'kfc': ['kfc chicken'],
  'shawarma roll': ['shawarma'],
  'margherita': ['margherita pizza'],
  'potato chips': ['potato wafers'],
  'chocolate': ['milk chocolate'],
  'vanilla': ['vanilla ice cream'],
};

/// Names that could be anything, or that only sound like something in the
/// list. One that gets a food of its own there is found by its name first.
const _notListed = {
  'water',
  'pani',
  'beer',
  'fruit',
  'nuts',
  'seeds',
  'sweets',
  'pancake',
  'nachos',
  'protein shake',
  'latte',
  'almond milk',
  'rice curry',
  'chutney sandwich',
  ...{'kebab', 'kabab', 'tikka', 'korma', 'bhurji'},
};

// --- Points: the food with the fewest is the match -----------------------

/// A word in its name that nobody said: "tadka" in dal tadka, or any in the
/// long name on a packet.
const _extra = 0.5;

/// The same for a word that makes it another kind: "jeera" in jeera rice.
const _extraKind = 2.0;

/// It's called something else last: milk chocolate isn't chocolate milk, and
/// oat milk by the glass isn't oats with milk.
const _otherOrder = 1.1;

/// Called by one half of an "A / B" name.
const _halfName = 1.0;

/// A word of it is only in another of its names.
const _otherName = 0.5;

/// A describing word that was said and isn't in its name.
const _missing = 1.0;

/// It doesn't come in the unit said.
const _otherUnit = 1.5;

/// It's raw and nobody said so. That's less odd for a vegetable, which may be
/// just boiled. And people do weigh things dry, so by weight it's half as odd.
const _rawUnsaid = 1.5;
const _rawVegetable = 0.5;

/// Further than this from the raw one's calories, the AI has a cooked one in
/// mind: a piece of chicken, or a bowl of oats.
const _notAsRaw = 0.5;

/// "Raw" was said, and it's a cooked dish, or not marked raw.
const _cookedInstead = 3.0;
const _notMarkedRaw = 1.5;

/// More than this, and it's another dish.
const _tooFar = 2.5;

/// The most that the AI's calories can add. They're a guess, so this near is
/// the same, except by weight, where they tell dry from cooked.
const _guessCounts = 2.0;
const _closeEnough = 0.4;

/// How far two foods' calories per 100 g are apart, in doublings: 1 is twice
/// as many. The 15 keeps black coffee and green tea from being miles apart.
double _apart(double a, double b) =>
    (math.log((a + 15) / (b + 15)) / math.ln2).abs();

/// One name of a food in words. Its [dish] is the word that says what it is,
/// and [start] the points it starts from.
typedef _Way = ({List<String> words, String? dish, double start});

/// A food with its names taken apart into words.
class _Entry {
  _Entry({
    required this.food,
    required this.ways,
    required this.brackets,
    required this.cooking,
    required this.isCurry,
    required this.raw,
  });

  final FoodItem food;

  /// Every way it's called: its name, then its aliases, then the rest.
  final List<_Way> ways;

  /// Other words for it, from the brackets in its name: "Rohu" in "Home Fish
  /// Curry (Rohu / Surmai)". And its brand, whichever name has it.
  final Set<String> brackets;

  /// How it's cooked, as far as its names say.
  final Set<String> cooking;

  /// A curry, a sabzi, something fried: its name says it's made into a dish.
  final bool isCurry;

  /// Weighed before it's cooked: raw, dry, or a flour.
  final bool raw;

  /// A vegetable as it's bought. Boiled or in a salad it has about the same,
  /// and cooked in oil a lot more, so here the AI's calories do tell which.
  bool get isVegetable =>
      raw && food.kcalPer100g < 100 && food.proteinGPer100g < 6;

  /// Its place in the catalogue, where the everyday foods are first.
  late final int place =
      int.tryParse(food.id.split('-').last, radix: 16) ?? 1 << 40;

  bool get isDish => food.source == 'recipe';
  bool get isPackaged => food.source == 'label';

  late final Set<String> everyWord = {
    ...brackets,
    for (final way in ways) ...way.words,
  };

  /// The words for meat, fish or egg among them.
  late final Set<String> meat;
}

/// The list by its words, with each word spelled by [_spell].
class _Index {
  _Index(List<FoodItem> foods, this._spell) {
    for (final food in foods) {
      _entries.add(_read(food));
    }
    _brands = _findBrands();
    for (final entry in _entries.where((entry) => entry.isPackaged)) {
      entry.brackets.addAll(entry.everyWord.where(_brands.contains));
    }
    _addBracketNames();
    for (final entry in _entries) {
      entry.meat = entry.everyWord.contains(_soya)
          ? const {}
          : entry.everyWord.intersection(_meatWords);
    }
    // Names before aliases, for those that two foods share.
    for (final entry in _entries) {
      _nowCalled(entry, entry.ways.first);
    }
    for (final entry in _entries) {
      for (final name in [entry.food.name, ...entry.food.aliases]) {
        _written[name.toLowerCase()] = entry;
      }
      entry.ways
          .skip(1)
          .take(entry.food.aliases.length)
          .forEach((way) => _nowCalled(entry, way));
    }
    for (final MapEntry(key: short, value: names) in usualFoods.entries) {
      _usual[_key(short)] = [for (final name in names) ?_written[name]];
    }
  }

  void _nowCalled(_Entry entry, _Way way) =>
      _called.putIfAbsent(way.words.join(' '), () => []).add(entry);

  final String Function(String word) _spell;
  final _entries = <_Entry>[];

  /// By each name and alias as it's written in the list, in small letters.
  final _written = <String, _Entry>{};

  /// By their words, which a few foods share: patties and a patty.
  final _called = <String, List<_Entry>>{};
  final _usual = <String, List<_Entry>>{};

  /// Words that only packets have in their names, mostly brands.
  late final Set<String> _brands;

  late final _unlisted = {for (final name in _notListed) _key(name)};
  late final _fillers = _all(_filler);
  late final _cookingWords = _all(_cooking);
  late final _madeIntoWords = _all(_madeInto);
  late final _raw = _all(_rawWords);
  late final _describing = {
    ..._fillers,
    ..._cookingWords,
    ..._madeIntoWords,
    ..._raw,
  };
  late final _addInWords = _all(_addIns);
  late final _meatWords = _all(_meat);
  late final _noCurries = _all(_noCurry);
  late final _noFat = {
    for (final fat in ['oil', 'ghee', 'butter'])
      'no${_same[fat] ?? _spell(fat)}',
  };
  late final _fry = _words('fry').single;
  late final _curry = _words('curry').single;
  late final _veg = _words('veg').single;
  late final _keema = _words(_mince).single;
  late final _soya = _words('soya').single;
  late final _vocabulary = {
    ..._describing,
    for (final entry in _entries) ...entry.everyWord,
  };

  Set<String> _all(Set<String> words) => {for (final w in words) ..._words(w)};

  String _key(String name) => _words(name).join(' ');

  static final _inBrackets = RegExp(r'\([^)]*\)');
  static final _betweenNames = RegExp('[,/+]');
  static final _notAName = RegExp(r'\d|\b(with|no|in)\b', caseSensitive: false);
  static final _marksRaw = RegExp(r'\b(raw|dry)\b');
  static final _marksCooked = RegExp(r'\b(boiled|roasted)\b');
  static final _isFlour = RegExp(r'\b(flour|atta|semolina)\b');

  late final _same = <String, String>{
    for (final line in _sameWords)
      for (final word in line.split(' '))
        _spell(word): _spell(line.split(' ').first),
  };

  /// Whether every word of [dish] is somewhere in the list.
  bool knows(String dish) => _words(dish).every(_vocabulary.contains);

  /// [text] as words in the order they come, each once: where it's last.
  /// "Without sugar" is a word of its own, the same as "no added sugar".
  List<String> _words(String text) {
    final words = <String>[];
    var isWithout = false;
    for (final piece in _pieces(text)) {
      if (piece == 'without' || piece == 'no') {
        isWithout = true;
        continue;
      }
      if (piece == 'free' && words.isNotEmpty) {
        words.add('no${words.removeLast()}');
        continue;
      }
      if (piece.length < 2 || _joining.contains(piece)) continue;
      if (isWithout && piece == 'added') continue;
      final spelled = _spell(_singular(piece));
      final word = '${isWithout ? 'no' : ''}${_same[spelled] ?? spelled}';
      isWithout = false;
      if (_noFat.contains(word)) continue;
      words
        ..remove(word)
        ..add(word);
    }
    return words;
  }

  /// The runs of letters and digits in [text], in small letters. By hand, as
  /// a regular expression is slow on a phone and this reads the whole list.
  static List<String> _pieces(String text) {
    final small = text.toLowerCase();
    final pieces = <String>[];
    var start = -1;
    for (var i = 0; i <= small.length; i++) {
      final c = i < small.length ? small.codeUnitAt(i) : 0;
      final isInWord = c >= 0x61 && c <= 0x7a || c >= 0x30 && c <= 0x39;
      if (isInWord) {
        if (start < 0) start = i;
      } else if (start >= 0) {
        pieces.add(small.substring(start, i));
        start = -1;
      }
    }
    return pieces;
  }

  static String _bare(String name) => name.replaceAll(_inBrackets, ' ');

  _Way _way(List<String> words, [double start = 0]) {
    final names = words.where((word) => !_describing.contains(word));
    final dishes = names.where((word) => !_addInWords.contains(word));
    return (
      words: words,
      dish: dishes.lastOrNull ?? names.lastOrNull,
      start: start,
    );
  }

  _Entry _read(FoodItem food) {
    final bare = _bare(food.name);
    final aside = _inBrackets
        .allMatches(food.name)
        .map((m) => m[0]!.toLowerCase())
        .join(' ');
    final asideWords = _words(aside).toSet();
    final ways = [
      _way(_words(bare)),
      for (final alias in food.aliases) _way(_words(alias)),
      ..._halves(bare, food.source),
    ];
    return _Entry(
      food: food,
      ways: ways,
      brackets: asideWords.difference(_describing),
      cooking: {
        ...asideWords,
        for (final way in ways) ...way.words,
      }.intersection(_cookingWords),
      isCurry: ways.first.words.any(_madeIntoWords.contains),
      raw:
          food.source != 'recipe' &&
          (_marksRaw.hasMatch(aside) && !_marksCooked.hasMatch(aside) ||
              _isFlour.hasMatch(food.name.toLowerCase()) ||
              food.aliases.any((alias) => alias.endsWith(' raw'))),
    );
  }

  /// "Kanda / Batata Poha" is also "kanda poha" and "batata poha", and
  /// "Cabbage Thoran / Poriyal" a cabbage poriyal. A shorter half on its own
  /// counts less, and a dish isn't called by one word before the "/" at all:
  /// "Butter / Garlic Naan" isn't butter. But "Green Peas / Matar" are two
  /// names for one plain food.
  Iterable<_Way> _halves(String bare, String source) sync* {
    final halves = [
      for (final half in bare.split('/'))
        if (_words(half) case final words when words.isNotEmpty) words,
    ];
    if (halves.length < 2) return;
    final (first, last) = (halves.first, halves.last);
    final isDish = source == 'recipe';
    final less = isDish || source == 'label' ? _halfName : 0.0;
    for (final half in halves) {
      if (half.length < last.length) {
        yield _way([...half, ...last.skip(half.length)]);
        if (!isDish || half.length > 1) yield _way(half, less);
      } else if (half.length < first.length) {
        yield _way([...first.take(first.length - half.length), ...half]);
        yield _way(half, less);
      } else {
        yield _way(half);
      }
    }
  }

  Set<String> _findBrands() {
    // What several packets are is no brand: "biscuit", "chocolate".
    final kinds = <String?>{};
    final seen = <String?>{};
    for (final entry in _entries.where((entry) => entry.isPackaged)) {
      final dishes = {for (final way in entry.ways) way.dish};
      kinds.addAll(dishes.where(seen.contains));
      seen.addAll(dishes);
    }
    return {
      for (final entry in _entries)
        if (entry.isPackaged) ...entry.everyWord,
    }.difference({
      ..._describing,
      ...kinds,
      for (final entry in _entries)
        if (!entry.isPackaged) ...entry.everyWord,
    });
  }

  /// What's in brackets is another name when no other food is called that:
  /// "Adai (Mixed Lentil Dosa)", but not "Paneer (Fresh Cow Milk)". Behind a
  /// sabzi or a curry it's what's in it, so never a name.
  void _addBracketNames() {
    final having = <String, List<_Entry>>{};
    for (final entry in _entries) {
      for (final word in {for (final way in entry.ways) ...way.words}) {
        having.putIfAbsent(word, () => []).add(entry);
      }
    }
    final names = <(_Entry, _Way)>[];
    for (final entry in _entries) {
      if (entry.isCurry) continue;
      for (final aside in _inBrackets.allMatches(entry.food.name)) {
        for (final part in aside[0]!.split(_betweenNames)) {
          final words = _words(part);
          if (_notAName.hasMatch(part) || words.every(_describing.contains)) {
            continue;
          }
          final telling = words.where((word) => !_fillers.contains(word));
          final taken = (having[telling.first] ?? const <_Entry>[]).any(
            (other) =>
                other != entry &&
                other.ways.any((way) => telling.every(way.words.contains)),
          );
          if (!taken) names.add((entry, _way(words)));
        }
      }
    }
    for (final (entry, way) in names) {
      entry.ways.add(way);
    }
  }

  /// The food, and whether that's settled even when there's none.
  ({FoodItem? food, bool settled}) find(
    String dish,
    String unit,
    double? guess,
  ) {
    final said = _words(dish);
    if (said.isEmpty) return (food: null, settled: true);
    final saidDish = _way(said).dish;
    final saidRaw = said.any(_raw.contains);

    // Nobody says that a cooked dal isn't raw. A packet is weighed dry, though.
    bool rawUnsaid(_Entry entry) =>
        entry.raw &&
        !saidRaw &&
        !said.contains(_dry) &&
        !(unit == 'packet' && _comesIn(entry, unit));

    double off(_Entry entry) =>
        guess == null ? 0 : _apart(entry.food.kcalPer100g, guess);

    // Its calories are nowhere near the AI's, and there's a reason to doubt
    // the match: it goes by grams, and they may be of something else (dry
    // rajma, not the curry; a glass of shake, not of powder), or it's cooked
    // some way that wasn't said. And a veg one is never meat.
    bool doubtful(_Entry entry) =>
        off(entry) > 1 &&
            (saysWeight(unit) ||
                !_comesIn(entry, unit) ||
                said.any(
                  (word) =>
                      _cookingWords.contains(word) &&
                      !entry.cooking.contains(word),
                )) ||
        said.contains(_veg) && _hidesMeat(entry, said);

    // Foods can share a name: a veg patty is a cutlet, or a puff when it's
    // said by the puff. By weight it's the one with the calories that fit.
    _Entry? oneOf(Iterable<_Entry> called) {
      final fitting = called.where((entry) => !doubtful(entry));
      if (fitting.isEmpty) return null;
      if (saysWeight(unit)) {
        return fitting.reduce((a, b) => off(b) < off(a) ? b : a);
      }
      return fitting.where((entry) => _comesIn(entry, unit)).firstOrNull ??
          fitting.first;
    }

    // By its own name. "Raw rajma" is the raw one of those called rajma.
    final name = said.join(' ');
    final uncooked = said.where((w) => !_raw.contains(w) && w != _dry);
    final own = [
      ?_written[dish.trim().toLowerCase()],
      ...?_called[name],
      if (uncooked.length < said.length)
        ...?_called[uncooked.join(' ')]?.where((entry) => entry.raw),
    ];
    final mayBePlain = own.any((e) => e.isVegetable && rawUnsaid(e));
    final entry = mayBePlain
        ? null
        : oneOf(own.where((entry) => !rawUnsaid(entry)));
    if (entry != null) return (food: entry.food, settled: true);

    // By a short name, as said or without the words that say nothing. They do
    // say something in a name: the yellow of an egg isn't an egg.
    for (final key in {
      name,
      if (own.isEmpty) said.where((word) => !_fillers.contains(word)).join(' '),
    }) {
      if (_unlisted.contains(key)) return (food: null, settled: true);
      final usual = _usual[key] ?? const <_Entry>[];
      final entry = oneOf(usual);
      if (entry != null) return (food: entry.food, settled: true);
    }

    // By its words.
    _Entry? best;
    var fewest = double.infinity;
    for (final entry in _entries) {
      var points = _points(entry, said, saidDish);
      if (points == null) continue;
      if (_hidesMeat(entry, said) && !own.contains(entry)) continue;
      if (!_comesIn(entry, unit)) points += _otherUnit;
      if (rawUnsaid(entry)) {
        if (off(entry) > (entry.isVegetable ? 1 : _notAsRaw)) continue;
        final unsaid = entry.isVegetable ? _rawVegetable : _rawUnsaid;
        points += saysWeight(unit) ? unsaid / 2 : unsaid;
      } else if (saidRaw && !entry.raw && !entry.everyWord.any(_raw.contains)) {
        points += entry.isDish ? _cookedInstead : _notMarkedRaw;
      }
      if (points > _tooFar || doubtful(entry)) continue;
      if (guess != null) {
        final leeway = saysWeight(unit) ? 0 : _closeEnough;
        points += (off(entry) - leeway).clamp(0, _guessCounts);
      }
      // The everyday one when it's a tie: it's earlier in the catalogue.
      if (points < fewest || points == fewest && entry.place < best!.place) {
        fewest = points;
        best = entry;
      }
    }
    return (food: best?.food, settled: best != null);
  }

  /// Whether there's meat, fish or egg in [entry] that [said] doesn't say.
  /// Its note tells when no name of it does: a galouti kebab is mutton.
  bool _hidesMeat(_Entry entry, List<String> said) {
    final isVeg = said.contains(_veg);
    if (entry.meat.isEmpty) {
      return isVeg && _saysMeat.hasMatch(entry.food.assumption);
    }
    return !said.any(
      (word) => entry.meat.contains(word) && !(isVeg && word == _keema),
    );
  }

  static final _saysMeat = RegExp(
    r'\b(mutton|goat|chicken|fish|egg)\b',
    caseSensitive: false,
  );

  static bool _comesIn(_Entry entry, String unit) =>
      unit.isEmpty ||
      unit == 'serving' ||
      saysWeight(unit) ||
      portionCalled(entry.food, unit) != null;

  /// How far [said] is from the closest way [entry] is called, or null when
  /// it's another dish. [saidDish] is the word of it that says what it is.
  double? _points(_Entry entry, List<String> said, String? saidDish) {
    // Boiled or grilled isn't a curry, unless it's called one.
    if (entry.isCurry &&
        said.any(_noCurries.contains) &&
        !said.any(entry.cooking.contains) &&
        !said.any(_madeIntoWords.contains)) {
      return null;
    }
    // A packet is known by its brand: "marie" is a biscuit without saying so.
    final byBrand = entry.isPackaged && said.any(_brands.contains);
    double? fewest;
    ways:
    for (final way in entry.ways) {
      // What it is has to be said: a moong dal chilla is a chilla.
      if (way.dish == null) continue;
      if (!byBrand && !said.contains(way.dish)) continue;
      var points = way.start;
      if (!byBrand && saidDish != way.dish) points += _otherOrder;
      for (final word in said) {
        if (way.words.contains(word) ||
            entry.brackets.contains(word) ||
            entry.cooking.contains(word)) {
          continue;
        }
        if (!_describing.contains(word)) {
          if (!entry.everyWord.contains(word)) continue ways;
          points += _otherName;
          continue;
        }
        if (_raw.contains(word)) continue;
        if (_cookingWords.contains(word) && entry.isVegetable) continue;
        if (_madeIntoWords.contains(word)) {
          if (!entry.isDish) continue ways;
          // Roti sabzi is a roti and a sabzi: those come by the katori.
          if (!way.words.any(_madeIntoWords.contains) &&
              !_comesIn(entry, 'katori')) {
            continue ways;
          }
        }
        if (word == _fry && way.words.contains(_curry)) continue ways;
        points += _missing;
      }
      for (final word in way.words) {
        if (said.contains(word)) continue;
        // A fried and salted moong dal in a packet is no dal.
        final otherKind = entry.isPackaged
            ? _madeIntoWords.contains(word)
            : !_describing.contains(word);
        points += otherKind ? _extraKind : _extra;
      }
      if (fewest == null || points < fewest) fewest = points;
    }
    return fewest;
  }
}
