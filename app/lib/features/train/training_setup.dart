import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/choice_card.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Where to train, how many days a week (Sunday is always rest), and for how
/// long you've been training.
class TrainingSetupForm extends StatefulWidget {
  const TrainingSetupForm({
    super.key,
    required this.initialPlace,
    required this.initialDays,
    required this.initialExperience,
    required this.onSave,
    this.saveLabel = 'Build my plan',
  });

  final TrainingPlace? initialPlace;
  final int? initialDays;
  final Experience? initialExperience;
  final Future<void> Function(TrainingPlace place, int days, Experience? exp)
  onSave;
  final String saveLabel;

  @override
  State<TrainingSetupForm> createState() => _TrainingSetupFormState();
}

class _TrainingSetupFormState extends State<TrainingSetupForm> {
  late TrainingPlace? _place = widget.initialPlace;
  late Experience? _experience = widget.initialExperience;
  late int? _days = widget.initialDays;
  bool _saving = false;

  int get _shownDays => _days ?? suggestedDays(_experience);

  void _pick(VoidCallback change) {
    HapticFeedback.selectionClick().ignore();
    setState(change);
  }

  @override
  Widget build(BuildContext context) {
    Widget label(String words) => Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 14),
      child: Text(words, style: Theme.of(context).textTheme.titleSmall),
    );
    Widget chips<T>(
      List<(T, String)> options,
      T? selected,
      ValueChanged<T> onPick,
    ) => Wrap(
      spacing: 8,
      children: [
        for (final (value, words) in options)
          AuraChip(
            words,
            selected: value == selected,
            onTap: () => _pick(() => onPick(value)),
          ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        label('Where'),
        for (final (i, (place, words)) in const [
          (TrainingPlace.gym, 'At a gym'),
          (TrainingPlace.dumbbells, 'Home, with dumbbells'),
          (TrainingPlace.home, 'Home, no equipment'),
        ].indexed) ...[
          if (i > 0) const SizedBox(height: 8),
          ChoiceCard(
            title: words,
            selected: _place == place,
            onTap: () => _pick(() => _place = place),
          ),
        ],
        label('How long you’ve trained'),
        chips<Experience>(
          const [
            (Experience.beginner, 'New to it'),
            (Experience.intermediate, 'A year or more'),
            (Experience.advanced, 'Several years'),
          ],
          _experience,
          (experience) => _experience = experience,
        ),
        label('Days a week, with Sunday to rest'),
        chips<int>(
          const [(3, '3 days'), (4, '4 days'), (5, '5 days'), (6, '6 days')],
          _shownDays,
          (days) => _days = days,
        ),
        const SizedBox(height: 16),
        AuraKey(
          widget.saveLabel,
          onPressed: _place == null || _saving ? null : _save,
        ),
        if (_place == null) ...[
          const SizedBox(height: 8),
          Text(
            'Pick where you train first.',
            textAlign: TextAlign.center,
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
        ],
      ],
    );
  }

  Future<void> _save() async {
    final place = _place;
    if (place == null) return;
    setState(() => _saving = true);
    await widget.onSave(place, _shownDays, _experience);
    if (mounted) setState(() => _saving = false);
  }
}

/// Changes where, how long and how often, for when the gym starts or stops.
Future<void> showTrainingSetupSheet(BuildContext context, WidgetRef ref) {
  final profile = ref.read(profileProvider).value;
  return showAuraSheet<void>(
    context,
    says: 'Where will you train?',
    builder: (sheetContext) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Your training'),
        const SizedBox(height: 4),
        Text(
          'Your week is rebuilt from this. Workouts you’ve done stay.'
          '${profile?.routine == null ? '' : ' Workouts you edited are '
                    'replaced with the new plan.'}',
          style: AuraType.body(16, color: AuraColors.soft),
        ),
        TrainingSetupForm(
          initialPlace: profile?.trainingPlace,
          initialDays: profile?.trainingDays,
          initialExperience: profile?.experience,
          saveLabel: 'Save',
          onSave: (place, days, experience) async {
            final navigator = Navigator.of(sheetContext);
            await ref
                .read(profileRepositoryProvider)
                .saveTraining(place: place, days: days, experience: experience);
            navigator.pop();
          },
        ),
      ],
    ),
  );
}
