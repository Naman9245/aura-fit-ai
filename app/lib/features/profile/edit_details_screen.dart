import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/account/ledged_page.dart';
import 'package:aurafit/features/onboarding/onboarding_controller.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/height.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/choice_card.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:aurafit/widgets/wheels.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Edit any profile detail or goal on one screen (PRD A4). Tapping a row
/// edits only that detail and recalculates targets at once, keeping old
/// goals with the formula version they were worked out with.
class EditDetailsScreen extends ConsumerStatefulWidget {
  const EditDetailsScreen({super.key});

  @override
  ConsumerState<EditDetailsScreen> createState() => _EditDetailsScreenState();
}

class _EditDetailsScreenState extends ConsumerState<EditDetailsScreen> {
  ProfileRow? _profile;
  GoalRow? _goal;
  double? _weightKg;
  var _loading = true;
  var _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final repo = ref.read(profileRepositoryProvider);
    final profile = await repo.profile();
    final goal = await repo.activeGoal();
    final weight = await repo.latestWeight();
    if (!mounted) return;
    setState(() {
      _profile = profile;
      _goal = goal;
      _weightKg = weight?.weightKg ?? goal?.basisWeightKg;
      _loading = false;
    });
  }

  Future<void> _save({
    GoalType? goal,
    DateTime? birthDate,
    bool updateSex = false,
    Sex? sex,
    double? heightCm,
    double? weightKg,
    ActivityLevel? activity,
    bool updateDiet = false,
    DietType? diet,
  }) async {
    final p = _profile;
    final g = _goal;
    final w = _weightKg;
    if (!mounted || p == null || g == null || w == null || _saving) return;
    setState(() => _saving = true);
    try {
      await ref
          .read(profileRepositoryProvider)
          .saveProfile(
            ProfileAnswers(
              goal: goal ?? g.goalType,
              birthDate: birthDate ?? p.birthDate,
              sex: updateSex ? sex : p.sex,
              heightCm: heightCm ?? p.heightCm,
              weightKg: weightKg ?? w,
              activity: activity ?? p.activityLevel,
              diet: updateDiet ? diet : p.dietType,
              trainingPlace: p.trainingPlace,
              experience: p.experience,
            ),
            // Any other detail says nothing about what they weigh today.
            weighed: weightKg != null,
            dietPicked: updateDiet,
          );
      // They can leave the page while it saves.
      if (mounted) await _reload();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final goal = _goal;
    final weightKg = _weightKg;
    final streakGoal = ref.watch(streakGoalProvider);
    final today =
        ref.watch(dayTargetsProvider(ref.watch(todayProvider))) ??
        (goal == null ? null : DayTargets(goal));

    return Scaffold(
      appBar: AppBar(title: const FitTitle('My details')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : profile == null || goal == null || today == null || weightKg == null
          ? const Center(child: Text('No profile saved yet.'))
          : ListView(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                28 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                AuraCard(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              today.flexes
                                  ? 'Your target today'
                                  : 'Your daily target',
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                          ),
                          if (_saving)
                            const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          CountUp(
                            value: today.caloriesKcal.toDouble(),
                            fromZero: false,
                            format: (v) => formatWhole(v.round()),
                            style: AuraType.tall(
                              54,
                              color: AuraColors.volt,
                              height: 0.9,
                            ),
                          ),
                          Expanded(
                            child: Text(
                              ' kcal · ${today.proteinG} g protein',
                              style: AuraType.body(16, color: AuraColors.soft),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ...[
                    _DetailRow(
                      label: 'Streak goal',
                      value: '$streakGoal days',
                      onTap: () => _editStreakGoal(context, streakGoal),
                    ),
                    _DetailRow(
                      label: 'Goal',
                      value: goal.goalType.label,
                      onTap: () => _pickOption<GoalType>(
                        context,
                        title: 'Main goal',
                        says: 'What’s the goal?',
                        options: GoalType.values,
                        selected: goal.goalType,
                        describe: (o) => o.description,
                        onPick: (picked) => _save(goal: picked),
                      ),
                    ),
                    _DetailRow(
                      label: 'Weight',
                      value: '${formatDecimal(weightKg, places: 1)} kg',
                      onTap: () => _editWeight(context, weightKg),
                    ),
                    _DetailRow(
                      label: 'Height',
                      value: _heightSummary(profile.heightCm),
                      onTap: () => _editHeight(context, profile.heightCm),
                    ),
                    _DetailRow(
                      label: 'Birth date',
                      value: _birthSummary(profile.birthDate),
                      onTap: () => _editBirthDate(context, profile.birthDate),
                    ),
                    _DetailRow(
                      label: 'Sex',
                      value: profile.sex?.label ?? 'Not given',
                      onTap: () => _editSex(context, profile.sex),
                    ),
                    _DetailRow(
                      label: 'Activity level',
                      value: profile.activityLevel.label,
                      onTap: () => _pickOption<ActivityLevel>(
                        context,
                        title: 'Activity level',
                        says: 'Be honest!',
                        options: ActivityLevel.values,
                        selected: profile.activityLevel,
                        describe: (o) => o.description,
                        onPick: (picked) => _save(activity: picked),
                      ),
                    ),
                    _DetailRow(
                      label: 'Diet',
                      value: profile.dietType?.label ?? 'Not set',
                      onTap: () => _editDiet(context, profile.dietType),
                    ),
                  ].expand((row) => [row, const Divider()]).toList()
                  ..removeLast(),
                const SizedBox(height: 16),
                AuraKey(
                  'Export my data',
                  icon: AuraIcons.download,
                  tone: KeyTone.ice,
                  onPressed: () => exportMyData(context, ref),
                ),
              ],
            ),
    );
  }

  static String _heightSummary(double cm) {
    final f = feetInchesFromCm(cm);
    return '${f.feet} ft ${f.inches} in (${formatDecimal(cm, places: 1)} cm)';
  }

  static String _birthSummary(DateTime date) {
    final now = clock.now();
    final age = ageOn(date, DateTime(now.year, now.month, now.day));
    return '${formatDate(date)} ($age)';
  }

  Future<void> _pickOption<T extends StoredOption>(
    BuildContext context, {
    required String title,
    required String says,
    required List<T> options,
    required T selected,
    String Function(T)? describe,
    required Future<void> Function(T) onPick,
  }) async {
    final chosen = await _pick<T>(
      context,
      title: title,
      says: says,
      options: [for (final o in options) (o, o.label, describe?.call(o))],
      isSelected: (option) => option == selected,
    );
    if (chosen != null) await onPick(chosen.value);
  }

  /// A sheet of answers, with Josh asking. Null when it's closed instead.
  Future<({T value})?> _pick<T>(
    BuildContext context, {
    required String title,
    required String says,
    required List<(T, String, String?)> options,
    required bool Function(T option) isSelected,
  }) => showAuraSheet<({T value})>(
    context,
    says: says,
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(title),
        const SizedBox(height: 6),
        for (final (value, label, line) in options) ...[
          const SizedBox(height: 8),
          ChoiceCard(
            title: label,
            subtitle: line,
            selected: isSelected(value),
            onTap: () {
              HapticFeedback.selectionClick().ignore();
              Navigator.of(context).pop((value: value));
            },
          ),
        ],
      ],
    ),
  );

  Future<void> _editStreakGoal(BuildContext context, int current) async {
    final chosen = await _pick<int>(
      context,
      title: 'How long a streak?',
      says: 'Dream big!',
      options: [
        for (final days in StreakGoal.choices)
          (
            days,
            '$days days',
            days == jeetFromDay ? 'All the way to Jeet' : null,
          ),
      ],
      isSelected: (days) => days == current,
    );
    if (chosen == null) return;
    await ref.read(streakGoalProvider.notifier).set(chosen.value);
  }

  Future<void> _editSex(BuildContext context, Sex? current) async {
    final chosen = await _pick<Sex?>(
      context,
      title: 'Sex',
      says: 'Just for the maths!',
      options: [
        for (final sex in Sex.values) (sex, sex.label, null),
        (
          null,
          'I’d rather not say',
          'We’ll use the middle of the two, and the higher safe minimum.',
        ),
      ],
      isSelected: (sex) => sex == current,
    );
    if (chosen != null) await _save(updateSex: true, sex: chosen.value);
  }

  Future<void> _editDiet(BuildContext context, DietType? current) async {
    final chosen = await _pick<DietType?>(
      context,
      title: 'Diet',
      says: 'Now, the food!',
      options: [
        for (final diet in DietType.values) (diet, diet.label, null),
        if (current != null) (null, 'No answer', null),
      ],
      isSelected: (diet) => diet == current,
    );
    if (chosen != null) await _save(updateDiet: true, diet: chosen.value);
  }

  Future<void> _editWeight(BuildContext context, double currentKg) async {
    final saved = await showAuraSheet<double>(
      context,
      says: 'I’m not looking!',
      shy: true,
      builder: (context) => _WeightSheet(initialKg: currentKg),
    );
    if (saved != null) await _save(weightKg: saved);
  }

  Future<void> _editHeight(BuildContext context, double currentCm) async {
    final saved = await showAuraSheet<double>(
      context,
      says: 'Stand up tall!',
      builder: (context) => _HeightSheet(initialCm: currentCm),
    );
    if (saved != null) await _save(heightCm: saved);
  }

  Future<void> _editBirthDate(BuildContext context, DateTime current) async {
    final saved = await showAuraSheet<DateTime>(
      context,
      says: 'When’s the big day?',
      builder: (context) => _BirthDateSheet(initial: current),
    );
    if (saved != null) await _save(birthDate: saved);
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Row(
          children: [
            Text(
              label,
              style: AuraType.body(16, height: 1.3, color: AuraColors.soft),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(width: 10),
            const AuraIcon(AuraIcons.right, size: 20),
          ],
        ),
      ),
    ),
  );
}

class _DecimalInputFormatter extends TextInputFormatter {
  static final _pattern = RegExp(r'^\d{0,3}(\.\d?)?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text.replaceAll(',', '.');
    if (!_pattern.hasMatch(text)) return oldValue;
    return newValue.copyWith(text: text);
  }
}

class _WeightSheet extends StatefulWidget {
  const _WeightSheet({required this.initialKg});

  final double initialKg;

  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  late double _kg = widget.initialKg;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHead('Weight'),
      const SizedBox(height: 14),
      SpinWheel(
        steps: [
          for (
            var tenths = (minWeightKg * 10).round();
            tenths <= (maxWeightKg * 10).round();
            tenths++
          )
            tenths / 10,
        ],
        value: _kg,
        unit: 'kg',
        places: 1,
        above: minWeightKg - 0.01,
        max: maxWeightKg,
        onChanged: (kg) => setState(() => _kg = kg),
      ),
      const SizedBox(height: 16),
      AuraKey('Save weight', onPressed: () => Navigator.of(context).pop(_kg)),
    ],
  );
}

class _HeightSheet extends StatefulWidget {
  const _HeightSheet({required this.initialCm});

  final double initialCm;

  @override
  State<_HeightSheet> createState() => _HeightSheetState();
}

class _HeightSheetState extends State<_HeightSheet> {
  var _unit = HeightUnit.feetInches;
  late final TextEditingController _cm;
  late final TextEditingController _feet;
  late final TextEditingController _inches;
  late double? _valueCm = widget.initialCm;

  @override
  void initState() {
    super.initState();
    final f = feetInchesFromCm(widget.initialCm);
    _cm = TextEditingController(
      text: formatDecimal(widget.initialCm, places: 1),
    );
    _feet = TextEditingController(text: f.feet.toString());
    _inches = TextEditingController(text: f.inches.toString());
  }

  @override
  void dispose() {
    _cm.dispose();
    _feet.dispose();
    _inches.dispose();
    super.dispose();
  }

  void _recompute() {
    double? cm;
    if (_unit == HeightUnit.cm) {
      final v = double.tryParse(_cm.text);
      if (v != null && v >= minHeightCm && v <= maxHeightCm) cm = v;
    } else {
      final ft = int.tryParse(_feet.text);
      final inch = _inches.text.isEmpty ? 0.0 : double.tryParse(_inches.text);
      if (ft != null && inch != null && inch < 12) {
        final v = cmFromFeetInches(ft, inch);
        if (v >= minHeightCm && v <= maxHeightCm) cm = v;
      }
    }
    setState(() => _valueCm = cm);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Height'),
        const SizedBox(height: 14),
        AuraSeg<HeightUnit>(
          expand: true,
          options: const {
            HeightUnit.feetInches: 'Feet and inches',
            HeightUnit.cm: 'Centimetres',
          },
          selected: _unit,
          onSelect: (next) {
            final current = _valueCm;
            if (current != null) {
              _cm.text = formatDecimal(current, places: 1);
              final f = feetInchesFromCm(current);
              _feet.text = f.feet.toString();
              _inches.text = f.inches.toString();
            }
            setState(() => _unit = next);
          },
        ),
        const SizedBox(height: 16),
        if (_unit == HeightUnit.cm)
          TextField(
            controller: _cm,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [_DecimalInputFormatter()],
            decoration: const InputDecoration(
              labelText: 'Height',
              suffixText: 'cm',
            ),
            onChanged: (_) => _recompute(),
          )
        else
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _feet,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(1),
                  ],
                  decoration: const InputDecoration(
                    labelText: 'Feet',
                    suffixText: 'ft',
                  ),
                  onChanged: (_) => _recompute(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _inches,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [_DecimalInputFormatter()],
                  decoration: const InputDecoration(
                    labelText: 'Inches',
                    suffixText: 'in',
                  ),
                  onChanged: (_) => _recompute(),
                ),
              ),
            ],
          ),
        const SizedBox(height: 16),
        AuraKey(
          'Save height',
          onPressed: _valueCm == null
              ? null
              : () => Navigator.of(context).pop(_valueCm),
        ),
      ],
    );
  }
}

class _BirthDateSheet extends StatefulWidget {
  const _BirthDateSheet({required this.initial});

  final DateTime initial;

  @override
  State<_BirthDateSheet> createState() => _BirthDateSheetState();
}

class _BirthDateSheetState extends State<_BirthDateSheet> {
  late final _day = TextEditingController(text: widget.initial.day.toString());
  late final _month = TextEditingController(
    text: widget.initial.month.toString(),
  );
  late final _year = TextEditingController(
    text: widget.initial.year.toString(),
  );
  late DateTime? _date = widget.initial;
  String? _problem;

  @override
  void dispose() {
    _day.dispose();
    _month.dispose();
    _year.dispose();
    super.dispose();
  }

  void _changed() {
    final d = int.tryParse(_day.text);
    final m = int.tryParse(_month.text);
    final y = int.tryParse(_year.text);
    if (d == null || m == null || y == null || _year.text.length < 4) {
      setState(() {
        _date = null;
        _problem = null;
      });
      return;
    }
    final date = DateTime(y, m, d);
    final real = date.year == y && date.month == m && date.day == d;
    final problem = real ? birthDateProblem(date) : 'That date doesn’t exist.';
    setState(() {
      _problem = problem;
      _date = problem == null ? date : null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHead('Birth date'),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _day,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: const InputDecoration(labelText: 'Day'),
                onChanged: (_) => _changed(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _month,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(2),
                ],
                decoration: const InputDecoration(labelText: 'Month'),
                onChanged: (_) => _changed(),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _year,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(4),
                ],
                decoration: const InputDecoration(labelText: 'Year'),
                onChanged: (_) => _changed(),
              ),
            ),
          ],
        ),
        if (_problem != null) ...[
          const SizedBox(height: 8),
          FormProblem(_problem!),
        ],
        const SizedBox(height: 16),
        AuraKey(
          'Save birth date',
          onPressed: _date == null
              ? null
              : () => Navigator.of(context).pop(_date),
        ),
      ],
    );
  }
}
