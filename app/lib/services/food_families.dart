import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/thali.dart';
import 'package:flutter/foundation.dart';

// Eggs, chicken and paneer each come in many ways. Rather than a long list
// of them in search, each is one card: tap it, then pick how it was made,
// or build your own from what went in. Foods are named by the number at
// the end of their catalogue id, which never changes.

/// Some of a family's foods, under a heading: "Curries".
@immutable
class FamilyGroup {
  const FamilyGroup(this.title, this.foods);

  final String title;
  final List<int> foods;
}

/// A dish the app puts together from what went in, rather than one picked
/// from the list.
enum DishBuilder {
  omelette(
    'Build your omelette',
    'Eggs and whites, what went in, and what it\'s cooked in',
  ),
  chicken(
    'Build your chicken',
    'Breast or thigh, by weight raw or cooked, and the oil',
  ),
  paneer('Build your paneer', 'Regular or low-fat, by weight, and the oil');

  const DishBuilder(this.title, this.line);

  final String title;
  final String line;
}

enum FoodFamily {
  eggs(
    'Eggs',
    DishBuilder.omelette,
    ['egg', 'eggs', 'anda', 'ande', 'omelette', 'omelet', 'omlet', 'amlet'],
    [
      FamilyGroup('Just eggs', [235, 236, 240, 239, 237, 238]),
      FamilyGroup('Curry', [241]),
      FamilyGroup('With bread, rice & more', [307, 433, 140, 168, 164, 310]),
      FamilyGroup('Raw', [51, 52, 53]),
    ],
  ),
  chicken(
    'Chicken',
    DishBuilder.chicken,
    ['chicken', 'chiken', 'murg', 'murgh', 'murga', 'murgi'],
    [
      FamilyGroup('Plain & grilled', [242, 243, 244, 245, 495, 256, 494]),
      FamilyGroup('Curries', [246, 247, 248, 249, 430, 250]),
      FamilyGroup('Fried & Indo-Chinese', [429, 444, 492, 493, 491]),
      FamilyGroup('Rice, rolls & more', [
        165,
        168,
        441,
        434,
        436,
        437,
        448,
        290,
        251,
      ]),
      FamilyGroup('Raw', [54, 55]),
    ],
  ),
  paneer(
    'Paneer',
    DishBuilder.paneer,
    ['paneer', 'panir', 'paner'],
    [
      FamilyGroup('Plain', [41, 42, 332, 333, 347, 201]),
      FamilyGroup('Dishes', [195, 196, 197, 198, 199, 200, 507, 202, 460]),
      FamilyGroup('With bread, rice & more', [134, 278, 306, 435, 152, 289]),
    ],
  );

  const FoodFamily(this.label, this.builder, this.words, this.groups);

  final String label;
  final DishBuilder builder;

  /// What people type for it, in English and Hinglish.
  final List<String> words;
  final List<FamilyGroup> groups;

  /// Whether it fits [diet]: shown before anything is typed. Search shows
  /// every family, since it was asked for.
  bool fits(DietType? diet) => switch (this) {
    eggs => diet != DietType.veg && diet != DietType.vegan,
    chicken => diet == DietType.nonVeg || diet == null,
    paneer => diet != DietType.vegan,
  };

  /// Every food in it, by catalogue id, in the order it shows them.
  List<String> get foodIds => [
    for (final group in groups)
      for (final number in group.foods) foodIdFor(number),
  ];

  /// How many ways it comes in the list.
  int get ways => foodIds.length;
}

/// Little joining words, which never call up a family: "rice and".
const _joining = {'and', 'aur', 'with', 'of', 'the', 'in', 'ka', 'ki', 'ke'};

/// The family [query] asks for, if any, and whether it asks for only that
/// ("anda", "chicken") or something more ("egg curry"). A word counts when
/// it's one of the family's words; the word still being typed counts once
/// three letters of one are in.
({FoodFamily family, bool only})? familyFor(String query) {
  final words = [
    for (final word in query.trim().toLowerCase().split(RegExp(r'\s+')))
      if (word.isNotEmpty && !_joining.contains(word)) foldSpelling(word),
  ];
  if (words.isEmpty) return null;
  for (final family in FoodFamily.values) {
    final folded = [for (final w in family.words) foldSpelling(w)];
    bool calls(String word, {required bool typing}) =>
        folded.contains(word) ||
        (typing && word.length >= 3 && folded.any((f) => f.startsWith(word)));
    final hits = [
      for (final (i, word) in words.indexed)
        calls(word, typing: i == words.length - 1),
    ];
    if (hits.contains(true)) {
      return (family: family, only: !hits.contains(false));
    }
  }
  return null;
}
