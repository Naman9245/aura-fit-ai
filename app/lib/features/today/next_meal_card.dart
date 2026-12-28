import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/services/next_meal.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/food_icon.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Meals that fit what's left of today, for the next meal. Tapping one shows
/// what's in it, to log in one go.
class NextMealCard extends StatelessWidget {
  const NextMealCard({super.key, required this.plan, required this.day});

  final NextMealPlan plan;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final meal = plan.meal.label.toLowerCase();
    return AuraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Next meal',
            style: AuraType.body(
              14,
              weight: FontWeight.w500,
              height: 1.3,
              color: AuraColors.soft,
            ),
          ),
          Semantics(
            header: true,
            child: Text(plan.meal.label, style: headingStyle(context, 22)),
          ),
          const SizedBox(height: 2),
          Text(
            plan.proteinBudgetG >= 5
                ? 'About ${formatWhole(plan.kcalBudget)} kcal and '
                      '${plan.proteinBudgetG} g protein fit $meal.'
                : 'About ${formatWhole(plan.kcalBudget)} kcal fit $meal.',
            style: text.bodyLarge?.copyWith(color: AuraColors.soft),
          ),
          const SizedBox(height: 4),
          for (final suggestion in plan.suggestions) ...[
            const SizedBox(height: 8),
            _SuggestionTile(
              suggestion: suggestion,
              onTap: () => _openSuggestion(context, suggestion),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _openSuggestion(
    BuildContext context,
    MealSuggestion suggestion,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final undo = await showAuraSheet<UndoAction>(
      context,
      says: 'How about this?',
      builder: (context) =>
          _SuggestionSheet(suggestion: suggestion, plan: plan, day: day),
      fixed: (context) =>
          _LogSuggestion(suggestion: suggestion, plan: plan, day: day),
    );
    if (undo == null) return;
    StageHand.feedWhenBack();
    showUndoOn(messenger, undo);
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({required this.suggestion, required this.onTap});

  final MealSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kcal = formatWhole(suggestion.kcal.round());
    final protein = suggestion.proteinG.round();
    return AuraCard(
      color: AuraColors.white,
      radius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      onTap: onTap,
      label:
          '${suggestion.title}: ${suggestion.line}. $kcal kcal, '
          '$protein grams protein',
      child: ExcludeSemantics(
        child: AuraRow(
          leading: IconSquare(foodIcon(suggestion.title)),
          title: suggestion.title,
          maxTitleLines: null,
          subtitle: '${suggestion.line} · $protein g protein',
          trailing: [
            KcalMark(kcal),
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AuraColors.ice,
                shape: BoxShape.circle,
              ),
              child: const AuraIcon(AuraIcons.plus, size: 22),
            ),
          ],
        ),
      ),
    );
  }
}

/// What's in a suggested meal.
class _SuggestionSheet extends StatelessWidget {
  const _SuggestionSheet({
    required this.suggestion,
    required this.plan,
    required this.day,
  });

  final MealSuggestion suggestion;
  final NextMealPlan plan;
  final DateTime day;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHead(suggestion.title),
      const SizedBox(height: 3),
      Text(
        '${formatWhole(suggestion.kcal.round())} kcal · '
        '${suggestion.proteinG.round()} g protein, for '
        '${plan.meal.label.toLowerCase()}',
        style: AuraType.body(
          16,
          weight: FontWeight.w600,
          color: AuraColors.volt,
        ),
      ),
      const SizedBox(height: 4),
      for (final dish in suggestion.dishes)
        AuraRow(
          leading: IconSquare(foodIcon(dish.food.name, unit: dish.unit)),
          title: dish.food.name,
          subtitle:
              '${portionLabel(dish.count, dish.unit)} · '
              '${formatWhole(dish.nutrients.kcal.round())} kcal · '
              '${formatDecimal(dish.nutrients.proteinG, places: 1)} '
              'g protein',
        ),
      const SizedBox(height: 6),
      Text(
        'Each dish can be changed on the Food tab after.',
        style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
      ),
    ],
  );
}

/// Logs the whole suggestion.
class _LogSuggestion extends ConsumerStatefulWidget {
  const _LogSuggestion({
    required this.suggestion,
    required this.plan,
    required this.day,
  });

  final MealSuggestion suggestion;
  final NextMealPlan plan;
  final DateTime day;

  @override
  ConsumerState<_LogSuggestion> createState() => _LogSuggestionState();
}

class _LogSuggestionState extends ConsumerState<_LogSuggestion> {
  bool _saving = false;

  Future<void> _log() async {
    if (_saving) return;
    setState(() => _saving = true);
    final meal = widget.plan.meal;
    final suggestion = widget.suggestion;
    final undo = await ref.read(logRepositoryProvider).logEntries(
      [
        for (final dish in suggestion.dishes)
          dish.entry(meal: meal, day: widget.day),
      ],
      summaryLabel:
          'Logged ${suggestion.title.toLowerCase()} to '
          '${meal.label.toLowerCase()}',
    );
    if (mounted) closeIfOpen(context, undo);
  }

  @override
  Widget build(BuildContext context) => AuraKey(
    'Log to ${widget.plan.meal.label.toLowerCase()}',
    icon: AuraIcons.plus,
    onPressed: _saving ? null : _log,
  );
}
