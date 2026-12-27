import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:flutter/material.dart';

/// The plan's calories for [today], as big as they fit, on ice, with why
/// they're safe under them and room on the right for whoever [buddy] is.
class PlanStage extends StatelessWidget {
  const PlanStage({
    super.key,
    required this.today,
    required this.targets,
    this.buddy,
    this.height = 300,
  });

  final DayTargets today;
  final Targets? targets;
  final Widget? buddy;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = targets;
    final (why, detail) = switch (t) {
      final t? when t.floorApplied => (
        'Raised to the safe minimum',
        'The formula gave ${formatWhole(t.unflooredKcal.round())} kcal. '
            'Eating that little isn’t safe without a doctor.',
      ),
      final t? => (
        // Weekend flex can take a day all the way down to it.
        today.caloriesKcal > t.floorKcal
            ? 'Above the safe minimum'
            : 'At the safe minimum',
        'We never go under ${formatWhole(t.floorKcal)} without a doctor.',
      ),
      null => ('Your saved target', 'Update AURA to see every step behind it.'),
    };
    final words = formatWhole(today.caloriesKcal);
    return AuraCard(
      radius: 36,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) {
          // On a short card the number gives way to the words under it: what
          // it was raised to matters more than how big it is.
          final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
          final short = height < 285 * scale;
          final brief = height < 225 * scale;
          final size = AuraType.fit(
            words,
            AuraType.tall,
            width: scale > 1 && box.maxWidth < 342
                ? box.maxWidth - 116
                : box.maxWidth * 0.66,
            max: height * (short ? 0.40 : 0.53),
          );
          return SizedBox(
            height: height,
            child: Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 18,
                  child: MergeSemantics(
                    child: Text(
                      words,
                      textScaler: TextScaler.noScaling,
                      semanticsLabel:
                          '$words kilocalories '
                          '${today.flexes ? 'today' : 'a day'}',
                      style: AuraType.tall(size, color: AuraColors.volt),
                    ),
                  ),
                ),
                Positioned(
                  right: 14,
                  top: 20,
                  child: ExcludeSemantics(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.1,
                      child: Text(
                        today.flexes ? 'kcal\ntoday' : 'kcal\na day',
                        style: AuraType.wide(15, height: 1.25),
                      ),
                    ),
                  ),
                ),
                if (buddy != null)
                  Positioned(
                    right: 4,
                    bottom: 16,
                    width: box.maxWidth * (scale > 1.5 ? 0.44 : 0.52),
                    height: height * 0.52,
                    child: buddy!,
                  ),
                Positioned(
                  left: 20,
                  bottom: 16,
                  width: box.maxWidth * (scale > 1.5 ? 0.48 : 0.44),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!short) ...[
                        const AuraIcon(AuraIcons.shield, size: 22),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        why,
                        style: AuraType.body(
                          16,
                          weight: FontWeight.w600,
                          height: 1.25,
                          color: AuraColors.ink,
                        ),
                      ),
                      if (!brief) ...[
                        const SizedBox(height: 3),
                        Text(
                          detail,
                          style: AuraType.body(
                            short ? 13 : 14,
                            height: 1.32,
                            color: AuraColors.soft,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Protein, carbs and fat for [today], then water and steps, in small tiles.
class PlanTiles extends StatelessWidget {
  const PlanTiles({super.key, required this.today});

  final DayTargets today;

  @override
  Widget build(BuildContext context) {
    Widget row(List<Widget> tiles) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, tile) in tiles.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(child: tile),
          ],
        ],
      ),
    );
    return Column(
      children: [
        row([
          _Mini('Protein', '${today.proteinG}', 'g', main: true),
          _Mini('Carbs', '${today.carbsG}', 'g'),
          _Mini('Fat', '${today.fatG}', 'g'),
        ]),
        const SizedBox(height: 8),
        row([
          _Mini('Water', formatDecimal(today.waterMl / 1000), 'litres'),
          _Mini('Steps', formatWhole(today.steps), 'a day'),
        ]),
      ],
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini(this.name, this.value, this.unit, {this.main = false});

  final String name;
  final String value;
  final String unit;
  final bool main;

  @override
  Widget build(BuildContext context) {
    final soft = main ? AuraColors.onVolt : AuraColors.soft;
    return MergeSemantics(
      child: AuraCard(
        radius: 24,
        color: main ? AuraColors.volt : AuraColors.ice,
        padding: const EdgeInsets.fromLTRB(13, 11, 10, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                name,
                style: AuraType.body(
                  14,
                  height: 1.25,
                  color: main ? AuraColors.white : soft,
                ),
              ),
            ),
            const SizedBox(height: 7),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    value,
                    style: AuraType.tall(
                      27,
                      height: 1,
                      color: main ? AuraColors.white : AuraColors.ink,
                    ),
                  ),
                  Text(
                    ' $unit',
                    style: AuraType.body(14, height: 1, color: soft),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The page's name over the goal it's for.
class PlanTitle extends StatelessWidget {
  const PlanTitle({super.key, required this.goal});

  final GoalRow goal;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'To ${goal.goalType.label.toLowerCase()}',
        style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
      ),
      Semantics(
        header: true,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'YOUR PLAN',
            maxLines: 1,
            style: headingStyle(context, 31, color: AuraColors.volt),
          ),
        ),
      ),
    ],
  );
}
