import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Every step from the person's details to their targets, with their own
/// numbers in it (PRD A3, A7).
class HowWeCalculatedScreen extends ConsumerWidget {
  const HowWeCalculatedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final explained = ref.watch(explainedGoalProvider);
    final day = ref.watch(todayProvider);
    final today = ref.watch(dayTargetsProvider(day));
    return Scaffold(
      appBar: AppBar(
        title: const FitTitle('How we calculated this'),
        actions: const [SizedBox(width: 20)],
      ),
      body: switch (explained) {
        AsyncData(value: final plan?) when today != null =>
          switch (plan.targets) {
            final t? => _Working(
              goal: plan.goal,
              t: t,
              day: day,
              today: today,
              workedOut: plan.workedOut,
            ),
            null => _NewerFormula(today: today),
          },
        AsyncData() => const Center(child: Text('No targets yet.')),
        AsyncError() => const Center(
          child: Text('Your targets couldn’t be loaded.'),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

/// Shown when another phone on a newer build saved a goal with a formula
/// version this phone doesn't have yet.
class _NewerFormula extends StatelessWidget {
  const _NewerFormula({required this.today});

  final DayTargets today;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Section(
          title: 'Update AURA to see the full working',
          lines: [
            'These targets were worked out with a newer version of AURA '
                '(formula ${today.goal.formulaVersion}). Your numbers still '
                'work as saved; update the app to see every step behind them.',
          ],
          result:
              '${formatWhole(today.caloriesKcal)} kcal '
              '${today.flexes ? 'today' : 'a day'}',
          highlight: true,
        ),
      ],
    );
  }
}

class _Working extends StatelessWidget {
  const _Working({
    required this.goal,
    required this.t,
    required this.day,
    required this.today,
    required this.workedOut,
  });

  final GoalRow goal;
  final Targets t;
  final DateTime day;

  /// The targets of [day], today, after weekend flex.
  final DayTargets today;

  /// When the numbers were worked out: before weekend flex was turned on.
  final DateTime workedOut;

  @override
  Widget build(BuildContext context) {
    final inputs = t.inputs;
    final weight = formatDecimal(inputs.weightKg, places: 1);
    final effWeight = formatDecimal(t.effectiveWeightKg, places: 1);
    final height = formatDecimal(inputs.heightCm, places: 1);
    final offset = sexOffsetKcal(inputs.sex);
    final offsetText = offset < 0 ? '− ${-offset}' : '+ $offset';
    final adjustment = t.adjustmentKcal.round();
    final active =
        inputs.activity == ActivityLevel.active ||
        inputs.activity == ActivityLevel.athlete;
    final sexName = switch (inputs.sex) {
      Sex.female => 'women',
      Sex.male => 'men',
      null => 'anyone who doesn’t give their sex',
    };

    // Weekend flex moves the day's calories, and fat stays as it was.
    final ofCalories = today.flexes
        ? '${formatWhole(goal.caloriesKcal)} kcal'
        : 'your calories';

    final goalLine = switch ((t.version, inputs.goal)) {
      (_, GoalType.maintain) =>
        'To ${inputs.goal.label.toLowerCase()}: no change',
      (formulaV2, GoalType.loseFat) =>
        'To lose fat: 20% off a normal day (at most 500 kcal), '
            '− ${adjustment.abs()} kcal',
      (formulaV2, GoalType.recomposition) =>
        'To lose fat and build muscle: 10% off a normal day '
            '(at most 200 kcal), − ${adjustment.abs()} kcal',
      _ =>
        'To ${inputs.goal.label.toLowerCase()}: '
            '${adjustment < 0 ? '−' : '+'} ${adjustment.abs()} kcal',
    };

    return ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        8,
        20,
        32 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _Section(
          title: 'Your details',
          lines: [
            '${inputs.age} years old · ${inputs.sex?.label ?? 'Sex not given'}',
            '$height cm · $weight kg',
            inputs.activity.label,
          ],
        ),
        _Section(
          title: '1. Energy at rest',
          lines: [
            'What your body uses doing nothing at all, by the Mifflin–St Jeor '
                'equation:',
            '10 × $weight kg + 6.25 × $height cm − 5 × ${inputs.age} years '
                '$offsetText',
          ],
          result: '${_kcal(t.bmrKcal)} kcal',
        ),
        _Section(
          title: '2. A normal day',
          lines: [
            'Energy at rest × ${activityMultiplier(inputs.activity)}, for '
                '"${inputs.activity.label.toLowerCase()}"',
          ],
          result: '${_kcal(t.maintenanceKcal)} kcal',
        ),
        _Section(
          title: '3. Your goal',
          lines: [goalLine],
          result: '${_kcal(t.unflooredKcal)} kcal',
        ),
        _Section(
          title: '4. The safe minimum',
          lines: [
            t.floorApplied
                ? '${_kcal(t.unflooredKcal)} kcal is below '
                      '${formatWhole(t.floorKcal)} kcal, the least that’s safe '
                      'for $sexName without a doctor’s care. So your target is '
                      'the minimum.'
                : 'Never below ${formatWhole(t.floorKcal)} kcal for $sexName. '
                      'Yours is above it, so it stays.',
          ],
          result:
              '${formatWhole(goal.caloriesKcal)} kcal'
              '${today.flexes ? '' : ' a day'}',
          highlight: !today.flexes,
        ),
        if (today.flexes)
          _Section(
            title: '5. Weekend flex',
            lines: [
              'A little comes off each day from Monday to Friday, and Sunday '
                  'gets all of it. So the week adds up to the same.',
              switch (day.weekday) {
                DateTime.saturday => 'Saturday stays as it is.',
                // Turned on at the weekend.
                DateTime.sunday when today.flexKcal == 0 =>
                  'It starts on Monday, so today stays as it is.',
                DateTime.sunday =>
                  'Today is Sunday, so it gets ${today.flexKcal} kcal.',
                _ => 'Today gives ${-today.flexKcal} kcal.',
              },
            ],
            result: '${formatWhole(today.caloriesKcal)} kcal today',
            highlight: true,
          ),
        _Section(
          title: 'Protein',
          lines: [
            if (t.adjustedWeightApplied)
              'Above a BMI of 30, only a quarter of the extra weight counts '
                  'towards protein, giving an adjusted weight of $effWeight kg',
            '${proteinPerKg(inputs.goal)} g for each kg '
                '${t.adjustedWeightApplied ? 'of $effWeight kg' : 'you weigh'}, '
                'for your goal',
            if (t.proteinCutApplied)
              'Cut to fit your calories after keeping essential fat',
          ],
          result: '${goal.proteinG} g',
        ),
        _Section(
          title: 'Fat',
          lines: [
            if (t.carbRuleApplied && t.fatFloorApplied)
              'Held at the safe minimum of $minFatPerKg g per kg '
                  '(${formatDecimal(t.minFatG, places: 1)} g), at 9 kcal a gram'
            else if (t.carbRuleApplied)
              'What’s left after protein, at 9 kcal a gram. Usually a '
                  'quarter of your calories, but that would leave no room '
                  'for carbs'
            else if (t.fatFloorApplied)
              'Raised from a quarter of $ofCalories to at least '
                  '$minFatPerKg g per kg (${formatDecimal(t.minFatG, places: 1)} g), '
                  'at 9 kcal a gram'
            else
              'A quarter of $ofCalories, at 9 kcal a gram',
          ],
          result: '${goal.fatG} g',
        ),
        _Section(
          title: 'Carbs',
          lines: [
            today.flexes
                ? 'The rest of today’s calories, at 4 kcal a gram. Weekend '
                      'flex only changes these'
                : 'The rest of your calories, at 4 kcal a gram',
          ],
          result: '${today.carbsG} g',
        ),
        _Section(
          title: 'Water',
          lines: [
            '$waterMlPerKg ml for each kg you weigh'
                '${active ? ', plus ${formatDecimal(activeExtraWaterL)} L because you’re active' : ''}',
          ],
          result: formatLitres(goal.waterMl),
        ),
        _Section(
          title: 'Steps',
          lines: [
            'For "${inputs.activity.label.toLowerCase()}". More active levels '
                'aim higher.',
          ],
          result: formatWhole(goal.steps),
        ),
        const _Section(
          title: 'Oil and butter on dishes',
          lines: [
            'Every cooked dish says what its recipe assumes, like home '
                'lentils with 1 teaspoon of oil in a small bowl.',
            'Choosing "Low / none", "Home style" or "Extra" changes only the '
                'cooking fat, at 9 kcal a gram. Protein and carbs stay the '
                'same.',
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Formula ${goal.formulaVersion}, worked out on your phone on '
          '${formatDate(workedOut)}. For reference, your BMI is '
          '${formatDecimal(t.bmi, places: 1)}; it can’t tell muscle from fat, '
          'so AURA never sets calories from it.\n\n'
          'Sources: Mifflin MD, St Jeor ST et al., Am J Clin Nutr (1990) for '
          'resting energy; ICMR–NIN Dietary Guidelines for Indians for safe '
          'minimums and balanced macronutrients.\n\n'
          'These are general estimates, not medical advice. Talk to a doctor '
          'or a registered dietitian before changing your diet, especially if '
          'you are pregnant or have a medical condition.',
          style: AuraType.body(14, height: 1.4, color: AuraColors.soft),
        ),
      ],
    );
  }

  static String _kcal(double kcal) => formatWhole(kcal.round());
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.lines,
    this.result,
    this.highlight = false,
  });

  final String title;
  final List<String> lines;
  final String? result;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final soft = highlight ? AuraColors.onVolt : AuraColors.soft;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AuraCard(
        color: highlight ? AuraColors.volt : AuraColors.ice,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: AuraType.body(
                    16,
                    weight: FontWeight.w600,
                    height: 1.3,
                    color: highlight ? AuraColors.white : AuraColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    line,
                    style: AuraType.body(15, height: 1.4, color: soft),
                  ),
                ),
              if (result != null) ...[
                const SizedBox(height: 8),
                _Result(result!, on: highlight),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// "1,461 kcal a day": the number tall, and its words small beside it.
class _Result extends StatelessWidget {
  const _Result(this.result, {required this.on});

  final String result;

  /// On a blue card.
  final bool on;

  @override
  Widget build(BuildContext context) {
    final space = result.indexOf(' ');
    final number = space < 0 ? result : result.substring(0, space);
    final words = space < 0 ? '' : result.substring(space);
    return Text.rich(
      TextSpan(
        text: number,
        style: AuraType.tall(
          32,
          height: 1,
          color: on ? AuraColors.white : AuraColors.volt,
        ),
        children: [
          TextSpan(
            text: words,
            style: AuraType.body(
              16,
              height: 1,
              color: on ? AuraColors.onVolt : AuraColors.soft,
            ),
          ),
        ],
      ),
      semanticsLabel: 'comes to $result',
    );
  }
}
