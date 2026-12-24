part of 'food_repository.dart';

/// Finds foods by what's typed. It all happens in memory, in a few
/// milliseconds for 900 foods, so results follow every key.
///
/// Every word has to be in the food, whole or as far as it's typed; little
/// joining words don't count. The food called just what was typed comes
/// first, then the ones with it in their name, then those with its words
/// anywhere. Among equals, cooked ones come before raw ones, and then they're
/// in the catalogue's order, which has the everyday ones first.
///
/// Only when no food has every word are other readings tried, in turn: without
/// the amounts ("2 bowls of dal"), as one word ("vadapav"), with slips put
/// right ("chiken"), and by the most telling word alone ("arbi with paratha"
/// is one food and another).
class FoodSearch {
  FoodSearch(this.foods) {
    for (final (i, food) in foods.indexed) {
      for (final name in [food.name, ...food.aliases]) {
        for (final word in _Phrase._split(name.toLowerCase())) {
          final having = _having[word] ??= [];
          if (having.isEmpty || having.last != i) having.add(i);
        }
      }
    }
  }

  final List<FoodItem> foods;

  /// For each word in a name, the foods that have it, as places in [foods].
  final _having = <String, List<int>>{};

  late final List<_Names?> _names = List.filled(foods.length, null);

  _Names _namesOf(int food) => _names[food] ??= _Names(foods[food]);

  /// The foods [query] could mean, the likeliest first.
  List<FoodItem> find(String query) {
    final typed = _Phrase(query);
    if (typed.words.isEmpty) return foods;
    final found = _search(typed)
      ..sort((a, b) {
        final byPlace = a.$1.compareTo(b.$1);
        if (byPlace != 0) return byPlace;
        return _namesOf(a.$2).number.compareTo(_namesOf(b.$2).number);
      });
    return [for (final (_, food) in found) foods[food]];
  }

  List<_Found> _search(_Phrase typed) {
    // One letter is in everything: it goes by how names begin.
    if (typed.words case [final letter] when letter.length == 1) {
      return _those((names) => names.name.beginsAt(letter));
    }

    final fitting = _withSabziOf(typed, _fitting(typed));
    if (typed.justBegun) {
      // Nothing drops out for the one key between "aloo gobhi" and the "ki"
      // after it: what fits without the word just begun stays, further down.
      final found = {for (final (_, food) in fitting) food};
      for (final (place, food) in _fitting(typed.withoutLast)) {
        if (found.add(food)) fitting.add((100 + place, food));
      }
    }
    if (fitting.isNotEmpty) return fitting;

    final counted = typed.where((word) => !_isAmount(word));
    if (counted.words.length < typed.words.length) {
      return counted.words.isEmpty ? [] : _search(counted);
    }

    final together = _those((names) => names.placeTogether(typed));
    if (together.isNotEmpty) return together;

    final slipped = _those(
      (names) => switch (names.slipsOf(typed)) {
        null => null,
        (final slips, final meant) =>
          1000 * slips + (names.place(meant) ?? 900),
      },
    );
    return slipped.isNotEmpty ? slipped : _byTellingWord(typed);
  }

  List<_Found> _those(int? Function(_Names names) placeOf) => [
    for (var food = 0; food < foods.length; food++)
      if (placeOf(_namesOf(food)) case final place?) (place, food),
  ];

  /// The foods with every word of [typed].
  List<_Found> _fitting(_Phrase typed) => [
    for (final food in _couldFit(typed))
      if (_namesOf(food).place(typed) case final place?) (place, food),
  ];

  /// The foods with every word of [typed] somewhere, even in the middle of
  /// another: a quick look at the words in all names, so that only a few
  /// foods need a closer one.
  List<int> _couldFit(_Phrase typed) {
    // How many of the words, in turn, each food has.
    final had = Uint8List(foods.length);
    for (final (i, word) in typed.words.indexed) {
      final folded = word.length < _tellingLetters ? null : typed.folded[i];
      _having.forEach((name, having) {
        if (!name.contains(word) &&
            (folded == null || !_Phrase._fold(name).contains(folded))) {
          return;
        }
        for (final food in having) {
          if (had[food] == i) had[food] = i + 1;
        }
      });
    }
    return [
      for (var food = 0; food < foods.length; food++)
        if (had[food] == typed.words.length) food,
    ];
  }

  /// [fitting] with the foods that are what a sabzi was asked to be of:
  /// "gobhi matar ki sabzi" is gobhi matar, whether or not a name of it says
  /// sabzi. Not for "roti sabzi", which is a meal: what's best for "roti"
  /// isn't eaten by the bowl.
  List<_Found> _withSabziOf(_Phrase typed, List<_Found> fitting) {
    if (!typed.words.contains(_sabzi)) return fitting;
    final vegetable = typed.where((word) => word != _sabzi);
    if (vegetable.words.isEmpty) return fitting;
    final cooked = [
      for (final found in _fitting(vegetable))
        if (!_namesOf(found.$2).raw) found,
    ];
    if (cooked.isEmpty) return fitting;
    final best = cooked.map((found) => found.$1).reduce(math.min);
    final byTheBowl = [
      for (final found in cooked)
        if (foods[found.$2].portions.any((p) => p.unit == 'katori')) found,
    ];
    if (!byTheBowl.any((found) => found.$1 == best)) return fitting;
    final places = {for (final (place, food) in fitting) food: place};
    for (final (place, food) in byTheBowl) {
      places[food] = math.min(places[food] ?? place + 3, place + 3);
    }
    return [
      for (final MapEntry(key: food, value: place) in places.entries)
        (place, food),
    ];
  }

  /// The foods with the word of [typed] that the fewest foods have, the ones
  /// with more of its other words first. A way of cooking tells nothing on
  /// its own: "quail fry" isn't dal fry. Only the last word can still be on
  /// its way to a longer one: "mom special dal" is no plate of momos.
  List<_Found> _byTellingWord(_Phrase typed) {
    if (typed.words.length < 2) return [];
    final having = [
      for (final word in typed.words)
        if (!_tellsNothing.contains(word))
          {
            for (final (place, food) in _fitting(typed.where((w) => w == word)))
              if (word == typed.words.last || _namesOf(food).hasWhole(word))
                food: place,
          },
    ]..removeWhere((foods) => foods.isEmpty);
    if (having.isEmpty) return [];
    final telling = having.reduce((a, b) => a.length <= b.length ? a : b);
    return [
      for (final MapEntry(key: food, value: place) in telling.entries)
        (place - 100 * having.where((f) => f.containsKey(food)).length, food),
    ];
  }
}

/// A food, as its place in the list, and how well it fits, lower for better.
typedef _Found = (int place, int food);

/// Folding leaves a short word so little that it starts all sorts of others:
/// "chaas" isn't on its way to "cashew", nor "bir" a way to spell "ber".
const _tellingLetters = 4;

const _sabzi = 'sabzi';
const _sabzis = ['sabzi', 'sabji', 'subzi', 'subji', 'shaak'];

bool _isAmount(String word) =>
    int.tryParse(word) != null || _amounts.contains(word);

final _amounts = {
  for (final word in const [
    'bowl', 'katori', 'plate', 'glass', 'cup', 'piece', 'slice', 'spoon', //
    'tbsp', 'tsp', 'gram', 'gm', 'ml', 'small', 'medium', 'large', 'big', //
    'half', 'full', 'one', 'two', 'three', 'four', 'ek', 'do', 'some', //
  ])
    _Phrase._usual(word),
};

final _tellsNothing = {
  for (final word in const [
    'home', 'style', 'made', 'homemade', 'special', 'plain', 'fresh', //
    'hot', 'cold', 'fry', 'fried', 'roast', 'roasted', 'boiled', 'grilled', //
    'steamed', 'dry', 'gravy', 'curry', 'masala', 'soup', 'juice', 'shake', //
    'roll', 'recipe', 'dish', 'food', _sabzi,
  ])
    _Phrase._usual(word),
};

/// A food as search sees it, each part worked out when it's first needed.
class _Names {
  _Names(this._food);

  final FoodItem _food;

  late final _Phrase name = _Phrase(_food.name);
  late final List<_Phrase> others = [
    for (final alias in _food.aliases) _Phrase(alias),
  ];

  /// Sold to be cooked, not eaten as it is: "Okra (Raw)", "Maggi (Dry Pack)".
  /// A dry sabzi is a dish.
  late final bool raw =
      name.words.contains('raw') ||
      _food.source != 'recipe' && name.words.any(_toCook.contains);

  static const _toCook = {'dry', 'flour', 'atta', 'parboiled'};

  /// Its place in the catalogue, where the everyday foods are first.
  late final int number =
      int.tryParse(_food.id.split('-').last, radix: 16) ?? 1 << 40;

  /// How well the food fits [typed], lower for better, or null when a word
  /// of it is missing.
  int? place(_Phrase typed) {
    // Something to cook with is only the first choice when it's asked for.
    final raw = this.raw && !typed.words.contains('raw');
    if (name.says(typed) || others.any((o) => o.says(typed))) {
      return raw ? 5 : 0;
    }

    var place = 50;
    for (var i = 0; i < typed.words.length; i++) {
      final level = _level(typed, i);
      if (level == null) return null;
      place += 10 * level;
    }
    if (name.says(typed, folded: true) ||
        others.any((o) => o.says(typed, folded: true))) {
      return raw ? 19 : 14;
    }
    for (final folded in [false, true]) {
      final here = name.has(typed, folded: folded)
          ? 10
          : name.has(typed, folded: folded, typing: true)
          ? 20
          : others.any((o) => o.has(typed, folded: folded))
          ? 30
          : others.any((o) => o.has(typed, folded: folded, typing: true))
          ? 40
          : null;
      if (here != null) place = math.min(place, here + (folded ? 5 : 0));
    }
    // Words of the name that weren't asked for: the fewer, the closer.
    final beyond = (name.main - typed.words.length).clamp(0, 9);
    return place + beyond + (raw ? 15 : 0);
  }

  /// Whether [word] is in one of its names, however it's spelled there, and
  /// not just the start of a longer one.
  bool hasWhole(String word) {
    final folded = _Phrase._fold(word);
    return name.folded.contains(folded) ||
        others.any((other) => other.folded.contains(folded));
  }

  /// Where the word [i] of [typed] is: 0 whole in the food's own name, up to
  /// 7 for letters in the middle of a word. Null when it isn't there.
  int? _level(_Phrase typed, int i) {
    final word = typed.words[i];
    if (name.words.contains(word)) return 0;
    if (others.any((o) => o.words.contains(word))) return 2;
    // The 2 of "2 rotis" isn't on its way to 20 g of protein.
    if (int.tryParse(word) != null) return null;
    if (name.words.any((w) => w.startsWith(word))) return 1;
    if (others.any((o) => o.words.any((w) => w.startsWith(word)))) return 3;
    if (word.length < _tellingLetters) return null;
    // Spelled another way, or on the way there.
    final folded = typed.folded[i];
    final typing =
        i == typed.words.length - 1 && folded.length >= _tellingLetters;
    bool near(String w) => w == folded || typing && w.startsWith(folded);
    if (name.folded.any(near)) return 4;
    if (others.any((o) => o.folded.any(near))) return 5;
    // "Milk" in "buttermilk". Shorter bits of a word turn up everywhere.
    if (name.words.any((w) => w.contains(word))) return 6;
    if (others.any((o) => o.words.any((w) => w.contains(word)))) return 7;
    return null;
  }

  /// How well the food fits words typed without the space between them, like
  /// "panipuri", or null when it doesn't.
  int? placeTogether(_Phrase typed) {
    final letters = typed.together;
    if (letters.length < 5) return null;
    if (name.together.startsWith(letters)) return name.main;
    return others.any((o) => o.together.startsWith(letters))
        ? 30 + name.main
        : null;
  }

  /// [typed] with its slips put right by the food's own words, and how many
  /// letters that took: one in a word of 4 letters, two in one of 8. The
  /// first letter has to be right, which is how people mistype, and keeps
  /// this quick. Null when it's too far off.
  (int, _Phrase)? slipsOf(_Phrase typed) {
    var slips = 0;
    final meant = <String>[];
    for (final token in typed.folded) {
      final most = token.length >= 8 ? 2 : (token.length >= 4 ? 1 : 0);
      var least = most + 1;
      String? best;
      for (final word in _foldedWords) {
        if (word.startsWith(token)) {
          least = 0;
          best = token;
          break;
        }
        if (most == 0 || word.length < 4 || word[0] != token[0]) continue;
        // The whole word, or its start while the word is still being typed.
        // A word of 4 letters has to be all there: allowed a slip in the
        // start of a longer one, "wine" is vanilla.
        final start = token.length > 4 && word.length > token.length + most
            ? word.substring(0, token.length)
            : word;
        if ((start.length - token.length).abs() > most) continue;
        final off = editDistance(token, start, most);
        if (off < least && _likelySlip(token, start)) {
          least = off;
          best = start;
        }
      }
      if (best == null) return null;
      slips += least;
      meant.add(best);
    }
    return (slips, _Phrase._folded(meant));
  }

  late final Set<String> _foldedWords = {
    ...name.folded,
    for (final other in others) ...other.folded,
  };

  /// Whether [typed] could be [meant] with one letter wrong: a vowel for a
  /// vowel, or in a longer word a consonant for a consonant. "Wine" isn't a
  /// way to type "veggie", nor "turkey" one to type "turai".
  static bool _likelySlip(String typed, String meant) {
    if (typed.length != meant.length) return true;
    final wrong = [
      for (var i = 0; i < typed.length; i++)
        if (typed[i] != meant[i]) i,
    ];
    if (wrong.length != 1) return true;
    final vowel = _vowels.contains(typed[wrong.single]);
    if (vowel != _vowels.contains(meant[wrong.single])) return false;
    return vowel || typed.length > 4;
  }

  static const _vowels = {'a', 'e', 'i', 'o', 'u'};
}

/// A name in words: as they're spelled and with the spelling folded, without
/// the little joining ones, so "makke di roti" is "Makki ki Roti".
class _Phrase {
  factory _Phrase(String text) {
    final lower = text.toLowerCase();
    // A name's main part ends at a bracket: "Aloo Karela (Dry)".
    final bracket = lower.indexOf('(');
    final all = _split(lower);
    final words = _telling(all);
    // Nothing but joining words, like "ka" on its way to "kadhi".
    if (words.isEmpty) return _Phrase._(all, all.length);
    final main = bracket <= 0
        ? words.length
        : _telling(_split(lower.substring(0, bracket))).length;
    return _Phrase._(words, main == 0 ? words.length : main);
  }

  _Phrase._(this.words, this.main)
    : folded = [for (final word in words) _fold(word)];

  /// Words that are folded already.
  _Phrase._folded(this.words) : folded = words, main = words.length;

  final List<String> words;
  final List<String> folded;

  /// How many of the words are in the main part of it.
  final int main;

  /// All of it in one word.
  late final String together = folded.join();

  /// Only the words that pass [test].
  _Phrase where(bool Function(String word) test) {
    final some = words.where(test).toList();
    return _Phrase._(some, some.length);
  }

  /// Which of its words is the first to begin with [letter], or null.
  int? beginsAt(String letter) {
    final at = words.indexWhere((word) => word.startsWith(letter));
    return at < 0 ? null : at;
  }

  /// Whether its last word can't tell anything yet: one or two letters, or
  /// the start of "sabzi", after others.
  bool get justBegun {
    if (words.length < 2) return false;
    final last = words.last;
    return last.length <= 2 && int.tryParse(last) == null ||
        last != _sabzi && _sabzis.any((word) => word.startsWith(last));
  }

  _Phrase get withoutLast =>
      _Phrase._(words.sublist(0, words.length - 1), words.length - 1);

  /// Whether it's just what was [typed], with or without its brackets.
  bool says(_Phrase typed, {bool folded = false}) {
    final mine = folded ? this.folded : words;
    final asked = folded ? typed.folded : typed.words;
    if (asked.length != mine.length && asked.length != main) return false;
    return _at(0, mine, asked, typing: false);
  }

  /// Whether [typed] is in its main part, word for word: "Dal Makhani" and
  /// "Toor Dal Tadka" are both dal. With [typing], the last word only has to
  /// start the way it's typed.
  bool has(_Phrase typed, {required bool folded, bool typing = false}) {
    final mine = folded ? this.folded : words;
    final asked = folded ? typed.folded : typed.words;
    if (folded && typing && asked.last.length < _tellingLetters) return false;
    for (var from = 0; from + asked.length <= main; from++) {
      if (_at(from, mine, asked, typing: typing)) return true;
    }
    return false;
  }

  static bool _at(
    int from,
    List<String> mine,
    List<String> asked, {
    required bool typing,
  }) {
    for (final (i, word) in asked.indexed) {
      final here = mine[from + i];
      if (here == word) continue;
      if (!typing || i < asked.length - 1 || !here.startsWith(word)) {
        return false;
      }
    }
    return true;
  }

  // Letter by letter, as every name of every food goes through here.
  static List<String> _split(String lower) {
    final words = <String>[];
    var start = -1;
    for (var i = 0; i <= lower.length; i++) {
      final code = i < lower.length ? lower.codeUnitAt(i) : 0;
      if (code >= 97 && code <= 122 || code >= 48 && code <= 57) {
        if (start < 0) start = i;
      } else if (start >= 0) {
        words.add(_usual(lower.substring(start, i)));
        start = -1;
      }
    }
    return words;
  }

  /// [foldSpelling], once for each word.
  static String _fold(String word) => _folds[word] ??= foldSpelling(word);

  static final _folds = <String, String>{};

  static List<String> _telling(List<String> words) => [
    for (final word in words)
      if (!_joining.contains(_fold(word))) word,
  ];

  /// Joining words, folded: ki, ka, ke, di, da, de, wala, aur, with...
  static final _joining = {
    for (final word in const [
      'ki', 'ka', 'ke', 'di', 'da', 'de', 'ni', 'na', 'nu', 'wala', //
      'wali', 'wale', 'aur', 'and', 'with', 'of', 'the', 'a', 'in', //
    ])
      foldSpelling(word),
  };

  /// [word] the way it's usually put: one of it, so "samosas" and "almonds"
  /// are found by a single one and the other way round. Chaas isn't many of
  /// anything.
  static String _usual(String word) {
    final one = _isMany(word) ? word.substring(0, word.length - 1) : word;
    return _sameAs[one] ?? one;
  }

  static bool _isMany(String word) {
    final last = word.length - 1;
    if (last < 3 || word[last] != 's') return false;
    return switch (word[last - 1]) {
      's' || 'u' => false,
      'a' => word[last - 2] != 'a',
      _ => true,
    };
  }

  /// Spellings too far apart for [foldSpelling].
  static final _sameAs = {
    for (final word in _sabzis) word: _sabzi,
    'mutter': 'matar',
    'muttar': 'matar',
  };
}
