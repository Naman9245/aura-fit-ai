import 'dart:async';

import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/food_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/wheels.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Natural scrollable tick values for a portion [unit].
///
/// * Grams (`g`): 5 g / 10 g / 25 g steps from 5 g to 1,000 g.
/// * Bowls / katoris / glasses / plates: quarter & half steps (`0.25 .. 10`).
/// * Countable items (`egg`, `piece`, `idli`, `slice`, `biscuit`, `scoop`):
///   half steps up to 5, then whole numbers up to 25 (plus 30).
List<double> wheelStepsForUnit(String unit) {
  final u = unit.toLowerCase();
  if (u == 'g' || u == 'grams' || u == 'ml') {
    return const <double>[
      5,
      10,
      15,
      20,
      25,
      30,
      35,
      40,
      45,
      50,
      60,
      70,
      75,
      80,
      90,
      100,
      110,
      120,
      125,
      130,
      140,
      150,
      160,
      175,
      180,
      200,
      225,
      250,
      275,
      300,
      350,
      400,
      450,
      500,
      600,
      700,
      800,
      900,
      1000,
    ];
  }
  if (u.contains('katori') ||
      u.contains('bowl') ||
      u.contains('cup') ||
      u.contains('glass') ||
      u.contains('mug') ||
      u.contains('plate')) {
    return const <double>[
      0.25,
      0.5,
      0.75,
      1,
      1.25,
      1.5,
      1.75,
      2,
      2.5,
      3,
      3.5,
      4,
      4.5,
      5,
      6,
      7,
      8,
      10,
    ];
  }
  return const <double>[
    0.5,
    1,
    1.5,
    2,
    2.5,
    3,
    3.5,
    4,
    4.5,
    5,
    6,
    7,
    8,
    9,
    10,
    11,
    12,
    14,
    15,
    16,
    18,
    20,
    25,
    30,
  ];
}

/// How much of a food: chips for what it's counted in, then a strip of
/// numbers to swipe, and an exact number to type when none of them is right.
class PortionWheelPicker extends StatelessWidget {
  const PortionWheelPicker({
    super.key,
    required this.portions,
    required this.selectedUnit,
    required this.count,
    required this.onUnitChanged,
    required this.onCountChanged,
    this.maxExactValue = 5000,
    this.inset = 20,
  });

  final List<FoodPortion> portions;
  final String selectedUnit;
  final double count;
  final ValueChanged<FoodPortion> onUnitChanged;
  final ValueChanged<double> onCountChanged;
  final double maxExactValue;

  /// The margin of what it's in: the chips scroll out over it.
  final double inset;

  static String _unitName(String unit) =>
      unit == 'g' ? 'grams' : unitWords(unit);

  @override
  Widget build(BuildContext context) {
    final portion = portions.firstWhere(
      (p) => p.unit == selectedUnit,
      orElse: () => const FoodPortion(unit: 'g', grams: 1),
    );
    final grams = portion.grams * count;
    return LayoutBuilder(
      builder: (context, box) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (portions.length > 1) ...[
            SizedBox(
              height: 52,
              child: OverflowBox(
                maxWidth: box.maxWidth + inset * 2,
                child: ChipRow(
                  inset: inset,
                  children: [
                    for (final p in portions)
                      AuraChip(
                        p.unit == 'g'
                            ? 'grams'
                            : '${unitWords(p.unit)} · '
                                  '${formatDecimal(p.grams, places: 0)} g',
                        selected: p.unit == selectedUnit,
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          onUnitChanged(p);
                        },
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 4),
          ],
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: portionLabel(count, selectedUnit),
                    style: Theme.of(context).textTheme.titleMedium,
                    children: [
                      if (selectedUnit != 'g')
                        TextSpan(
                          text: '  (${formatDecimal(grams, places: 0)} g)',
                          style: AuraType.body(14, color: AuraColors.soft),
                        ),
                    ],
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 44),
                  textStyle: AuraType.body(
                    14.5,
                    weight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                onPressed: () async {
                  final exact = await askExact(
                    context,
                    unit: _unitName(selectedUnit),
                    value: count,
                    max: maxExactValue,
                  );
                  if (exact != null) onCountChanged(exact);
                },
                child: const Text('Exact'),
              ),
            ],
          ),
          const SizedBox(height: 2),
          NumberStrip(
            steps: wheelStepsForUnit(selectedUnit),
            value: count,
            unit: _unitName(selectedUnit),
            onChanged: onCountChanged,
          ),
        ],
      ),
    );
  }
}

/// A portion's unit in plain English. The catalogue counts in katori, which
/// is a small bowl, and a few more words the app says its own way.
String unitWords(String unit) {
  const own = {
    'katori': 'small bowl',
    'small katori': 'mini bowl',
    'katori cubes': 'small bowl (cubes)',
    'katori chopped': 'small bowl (chopped)',
    'katori diced': 'small bowl (diced)',
    'katori seeds': 'small bowl (seeds)',
    'katori dry': 'small bowl (dry)',
    'small katori dry': 'mini bowl (dry)',
    'bowl dry': 'bowl (dry)',
    'cutting glass': 'small glass',
    'small elaichi': 'small banana',
    'matka': 'clay pot',
    'tetrapak': 'carton',
    'tetra pack': 'carton',
  };
  return own[unit] ?? unit;
}

/// A food's note in the same words: "1 tsp oil per small bowl".
String noteWords(String note) => note
    .replaceAll('small katori', 'mini bowl')
    .replaceAll('/katori', ' per small bowl')
    .replaceAll('katori', 'small bowl');

/// An amount and its unit, read naturally: "1 small bowl", "2 medium
/// parathas", "2 eggs + gravy", "2 omelettes (2 eggs)", "150 g".
String portionLabel(double count, String unit) {
  final number = count >= 1000 && count == count.roundToDouble()
      ? formatWhole(count.round())
      : formatDecimal(count);
  return '$number ${pluralUnit(unit, count)}';
}

/// [catalogueUnit] for [count] of it. Only the thing counted changes, so
/// "egg + gravy" becomes "eggs + gravy", and "medium paratha" becomes
/// "medium parathas".
String pluralUnit(String catalogueUnit, double count) {
  final unit = unitWords(catalogueUnit);
  if (count == 1 || unit == 'g' || unit == 'ml') return unit;
  final split = RegExp(r'^(.*?)(\s*[(+].*)?$').firstMatch(unit)!;
  final head = split[1]!;
  final tail = split[2] ?? '';
  return '${_plural(head)}$tail';
}

String _plural(String unit) {
  // A size on its own, like a medium fruit: "2 medium".
  const sizes = {'medium', 'small', 'large', 'handful'};
  if (sizes.contains(unit)) return unit;
  // Otherwise the last word is the thing counted: "2 medium parathas",
  // "2 small bowls", "2 leg pieces".
  final space = unit.lastIndexOf(' ');
  return '${unit.substring(0, space + 1)}'
      '${_pluralWord(unit.substring(space + 1))}';
}

String _pluralWord(String word) {
  // Said the same for one or many, in the kitchen and on menus.
  const same = {
    'pav',
    'fish',
    'dosa',
    'tbsp',
    'tsp',
    'chopped',
    'diced',
    'grated',
    'dry',
    'juice',
  };
  if (same.contains(word)) return word;
  if (word == 'half') return 'halves';
  if (word.endsWith('ss') ||
      word.endsWith('potato') ||
      word.endsWith('ch') ||
      word.endsWith('sh') ||
      word.endsWith('x')) {
    return '${word}es';
  }
  if (word.endsWith('s')) return word;
  return '${word}s';
}

/// How oily a cooked dish was (PRD N9), three choices side by side.
class OilSelectorBar extends StatelessWidget {
  const OilSelectorBar({
    super.key,
    required this.selected,
    required this.onChanged,
    this.onWhite = true,
  });

  final OilLevel selected;
  final ValueChanged<OilLevel> onChanged;

  /// Whether it sits on white, not on a card.
  final bool onWhite;

  @override
  Widget build(BuildContext context) => AuraSeg<OilLevel>(
    options: const {
      OilLevel.low: 'Low / none',
      OilLevel.home: 'Home style',
      OilLevel.extra: 'Extra',
    },
    selected: selected,
    expand: true,
    color: onWhite ? AuraColors.ice : AuraColors.white,
    onSelect: (level) {
      unawaited(HapticFeedback.selectionClick());
      onChanged(level);
    },
  );
}
