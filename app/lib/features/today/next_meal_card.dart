import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/services/next_meal.dart';
import 'package:aurafit/widgets/bright_card.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/portion_wheel_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Three meals that fit what's left of today, for the next meal. Tapping
/// one shows what's in it, to log in one go.
class NextMealCard extends StatelessWidget {
  const NextMealCard({super.key, required this.plan, required this.day});

  final NextMealPlan plan;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final meal = plan.meal.label.toLowerCase();
    return BrightCard(
      color: AuraColors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'NEXT MEAL · ${plan.meal.label.toUpperCase()}',
            style: AuraType.kicker(color: AuraColors.mint),
          ),
          const SizedBox(height: 6),
          Text(
            plan.proteinBudgetG >= 5
                ? 'About ${formatWhole(plan.kcalBudget)} kcal and '
                      '${plan.proteinBudgetG} g protein fit $meal'
                : 'About ${formatWhole(plan.kcalBudget)} kcal fit $meal',
            style: text.titleMedium,
          ),
          for (final suggestion in plan.suggestions) ...[
            const SizedBox(height: 10),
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
    final undo = await showModalBottomSheet<UndoAction>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: AuraColors.surface,
      builder: (context) =>
          _SuggestionSheet(suggestion: suggestion, plan: plan, day: day),
    );
    if (undo != null) showUndoOn(messenger, undo);
  }
}

class _SuggestionTile extends StatelessWidget {
  const _SuggestionTile({required this.suggestion, required this.onTap});

  final MealSuggestion suggestion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final kcal = formatWhole(suggestion.kcal.round());
    final protein = suggestion.proteinG.round();
    return Pressable(
      child: Material(
        color: AuraColors.surfaceStrong,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            button: true,
            label:
                '${suggestion.title}: ${suggestion.line}. $kcal kcal, '
                '$protein grams protein',
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          suggestion.title,
                          style: text.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          suggestion.line,
                          style: text.bodySmall?.copyWith(
                            color: AuraColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$kcal kcal',
                        style: text.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$protein g protein',
                        style: text.bodySmall?.copyWith(
                          color: AuraColors.mint,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AuraColors.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What's in a suggested meal, and logging all of it.
class _SuggestionSheet extends ConsumerStatefulWidget {
  const _SuggestionSheet({
    required this.suggestion,
    required this.plan,
    required this.day,
  });

  final MealSuggestion suggestion;
  final NextMealPlan plan;
  final DateTime day;

  @override
  ConsumerState<_SuggestionSheet> createState() => _SuggestionSheetState();
}

class _SuggestionSheetState extends ConsumerState<_SuggestionSheet> {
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
    if (mounted) Navigator.of(context).pop(undo);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final suggestion = widget.suggestion;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(suggestion.title.toUpperCase(), style: AuraType.display(28)),
            const SizedBox(height: 4),
            Text(
              '${formatWhole(suggestion.kcal.round())} kcal · '
              '${suggestion.proteinG.round()} g protein, for '
              '${widget.plan.meal.label.toLowerCase()}',
              style: text.bodyMedium?.copyWith(color: AuraColors.mint),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final dish in suggestion.dishes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(dish.food.name),
                      subtitle: Text(
                        '${portionLabel(dish.count, dish.unit)} · '
                        '${formatWhole(dish.nutrients.kcal.round())} kcal · '
                        '${formatDecimal(dish.nutrients.proteinG, places: 1)} '
                        'g protein',
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Each dish can be changed on the Food tab after.',
              style: text.bodySmall?.copyWith(color: AuraColors.muted),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _saving ? null : _log,
              icon: const Icon(Icons.add_rounded),
              label: Text('Log to ${widget.plan.meal.label.toLowerCase()}'),
            ),
          ],
        ),
      ),
    );
  }
}
