import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/train/train_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/goals.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which workout of the plan to change, by its key, like 'push'.
@immutable
class RoutineEditorArgs {
  const RoutineEditorArgs({required this.workoutKey});

  final String workoutKey;
}

const _dayNames = [
  'Mondays',
  'Tuesdays',
  'Wednesdays',
  'Thursdays',
  'Fridays',
  'Saturdays',
  'Sundays',
];

/// Changing a workout of the plan: add, swap, remove and reorder its
/// exercises, and change their sets. The change applies on every day of the
/// week with that workout, and "Josh's plan" undoes it.
class RoutineEditorScreen extends ConsumerStatefulWidget {
  const RoutineEditorScreen({super.key, required this.args});

  final RoutineEditorArgs args;

  @override
  ConsumerState<RoutineEditorScreen> createState() =>
      _RoutineEditorScreenState();
}

class _RoutineEditorScreenState extends ConsumerState<RoutineEditorScreen> {
  /// The exercises being edited, from the plan on the first build.
  List<RoutineExercise>? _items;

  /// Something changed that isn't saved yet.
  bool _changed = false;

  /// Saved or dropped: leaving no longer asks.
  bool _done = false;

  String get _key => widget.args.workoutKey;

  void _edit(void Function(List<RoutineExercise> items) change) {
    setState(() {
      change(_items!);
      _changed = true;
    });
  }

  Future<void> _add(TrainingPlan plan) async {
    final picked = await showExercisePicker(
      context,
      place: plan.place,
      exclude: {for (final item in _items!) item.id},
    );
    if (picked == null || !mounted) return;
    HapticFeedback.selectionClick().ignore();
    _edit(
      (items) =>
          items.add(RoutineExercise(id: picked.id, sets: plan.setsFor(picked))),
    );
  }

  Future<void> _swap(TrainingPlan plan, int index) async {
    final current = exerciseLibrary[_items![index].id]!;
    final picked = await showExercisePicker(
      context,
      place: plan.place,
      group: current.group,
      exclude: {for (final item in _items!) item.id},
      title: 'Swap ${current.name}',
    );
    if (picked == null || !mounted) return;
    HapticFeedback.selectionClick().ignore();
    _edit(
      (items) => items[index] = RoutineExercise(
        id: picked.id,
        sets: items[index].sets,
      ),
    );
  }

  Future<void> _save(TrainingPlan plan) async {
    await ref
        .read(profileRepositoryProvider)
        .saveRoutine(plan.routineWith(_key, _items));
    _close();
  }

  /// Whose plan it is: Josh's, or Jeet's once he's taken over.
  String get _buddy => ref.read(whoProvider).label;

  Future<void> _backToJosh(TrainingPlan plan) async {
    // Read now: the dialog can outlive this page.
    final buddy = _buddy;
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Back to $buddy’s plan?'),
        content: Text(
          'Your changes to ${titleCase(plan.joshWorkout(_key).title)} go, '
          'and $buddy’s exercises come back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep mine'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Use $buddy’s'),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await ref
        .read(profileRepositoryProvider)
        .saveRoutine(plan.routineWith(_key, null));
    _close();
  }

  /// Leaving with changes: save them, drop them, or keep editing.
  Future<void> _leave(TrainingPlan plan) async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Save your changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('drop'),
            child: const Text('Don’t save'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: _items!.isEmpty
                ? null
                : () => Navigator.of(context).pop('save'),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'save') {
      await _save(plan);
    } else if (choice == 'drop') {
      _close();
    }
  }

  void _close() {
    if (!mounted) return;
    setState(() => _done = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) closeIfOpen(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(trainingPlanProvider);
    if (plan == null) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final items = _items ??= [
      for (final planned in plan.workout(_key).exercises)
        RoutineExercise(id: planned.exercise.id, sets: planned.sets),
    ];
    final title = plan.joshWorkout(_key).title;
    final days = plan.weekdaysOf(_key).map((d) => _dayNames[d - 1]).toList();

    return PopScope(
      canPop: !_changed || _done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_done) _leave(plan);
      },
      child: Scaffold(
        appBar: AppBar(
          title: FitTitle('Edit ${titleCase(title)}'),
          actions: [
            if (plan.isEdited(_key))
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: TextButton(
                  onPressed: () => _backToJosh(plan),
                  child: Text('$_buddy’s plan'),
                ),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    days.isEmpty
                        ? 'Add, swap, remove or drag to reorder.'
                        : 'For ${_joinDays(days)}. Add, swap, remove, or drag '
                              'to reorder.',
                    style: AuraType.body(16, color: AuraColors.soft),
                  ),
                ),
              ),
              Expanded(
                child: items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Text(
                            'No exercises. Add at least one to save.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: items.length,
                        // Lifted, it floats over the others.
                        proxyDecorator: (child, _, animation) => Material(
                          type: MaterialType.transparency,
                          child: AnimatedBuilder(
                            animation: animation,
                            builder: (context, child) => Transform.scale(
                              scale: 1 + 0.03 * animation.value,
                              child: DecoratedBox(
                                decoration: const BoxDecoration(
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(28),
                                  ),
                                  boxShadow: AuraShadows.lift,
                                ),
                                child: child,
                              ),
                            ),
                            child: child,
                          ),
                        ),
                        onReorderItem: (from, to) => _edit(
                          (items) => items.insert(to, items.removeAt(from)),
                        ),
                        itemBuilder: (context, index) => _ItemCard(
                          key: ValueKey(items[index].id),
                          index: index,
                          item: items[index],
                          onSets: (sets) => _edit(
                            (items) => items[index] = RoutineExercise(
                              id: items[index].id,
                              sets: sets,
                            ),
                          ),
                          onSwap: () => _swap(plan, index),
                          onRemove: () =>
                              _edit((items) => items.removeAt(index)),
                        ),
                      ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AuraKey(
                      'Add exercise',
                      icon: AuraIcons.plus,
                      tone: KeyTone.ice,
                      onPressed: () => _add(plan),
                    ),
                    const SizedBox(height: 8),
                    AuraKey(
                      'Save changes',
                      onPressed: _changed && items.isNotEmpty
                          ? () => _save(plan)
                          : null,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Mondays", "Mondays and Thursdays".
String _joinDays(List<String> days) => days.length == 1
    ? days.single
    : '${days.take(days.length - 1).join(', ')} and ${days.last}';

/// One exercise being edited: its sets, swap and remove.
class _ItemCard extends StatelessWidget {
  const _ItemCard({
    super.key,
    required this.index,
    required this.item,
    required this.onSets,
    required this.onSwap,
    required this.onRemove,
  });

  final int index;
  final RoutineExercise item;
  final ValueChanged<int> onSets;
  final VoidCallback onSwap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final exercise = exerciseLibrary[item.id]!;
    final target = PlannedExercise(
      exercise: exercise,
      sets: item.sets,
      restSeconds: 0,
    ).target;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AuraCard(
        padding: const EdgeInsets.fromLTRB(4, 8, 6, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(13),
                    child: AuraIcon(
                      AuraIcons.grip,
                      size: 22,
                      color: AuraColors.hint,
                    ),
                  ),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: const BorderRadius.all(Radius.circular(16)),
                    onTap: () => showExerciseSheet(context, exercise),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(exercise.name, style: text.titleMedium),
                          Text(
                            '$target · ${exercise.muscles}',
                            style: text.bodyMedium?.copyWith(
                              color: AuraColors.soft,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove ${exercise.name}',
                  onPressed: onRemove,
                  icon: const AuraIcon(
                    AuraIcons.close,
                    size: 20,
                    color: AuraColors.ink,
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(left: 48, right: 4),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StepKeys(
                    value: item.sets == 1 ? '1 set' : '${item.sets} sets',
                    less: 'Fewer sets of ${exercise.name}',
                    more: 'More sets of ${exercise.name}',
                    onLess: item.sets > 1 ? () => onSets(item.sets - 1) : null,
                    onMore: item.sets < 6 ? () => onSets(item.sets + 1) : null,
                  ),
                  TextButton.icon(
                    onPressed: onSwap,
                    icon: const AuraIcon(AuraIcons.swap, size: 20),
                    label: Text(
                      'Swap',
                      semanticsLabel: 'Swap ${exercise.name}',
                    ),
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

/// Picks an exercise from the library: searched, by muscle, and by default
/// only ones that need no more than [place] has.
Future<Exercise?> showExercisePicker(
  BuildContext context, {
  required TrainingPlace place,
  Muscle? group,
  Set<String> exclude = const {},
  String title = 'Add an exercise',
}) => showModalBottomSheet<Exercise>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => _ExercisePicker(
    place: place,
    group: group,
    exclude: exclude,
    title: title,
  ),
);

class _ExercisePicker extends StatefulWidget {
  const _ExercisePicker({
    required this.place,
    required this.group,
    required this.exclude,
    required this.title,
  });

  final TrainingPlace place;
  final Muscle? group;
  final Set<String> exclude;
  final String title;

  @override
  State<_ExercisePicker> createState() => _ExercisePickerState();
}

class _ExercisePickerState extends State<_ExercisePicker> {
  late Muscle? _group = widget.group;
  bool _onlyMine = true;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final query = _query.trim().toLowerCase();
    final matches = [
      for (final exercise in exerciseLibrary.values)
        if (!widget.exclude.contains(exercise.id) &&
            (_group == null || exercise.group == _group) &&
            (!_onlyMine || exercise.kit.fits(widget.place)) &&
            (query.isEmpty ||
                exercise.name.toLowerCase().contains(query) ||
                exercise.muscles.toLowerCase().contains(query)))
          exercise,
    ];
    final mine = switch (widget.place) {
      TrainingPlace.gym => 'Gym',
      TrainingPlace.dumbbells => 'Dumbbells or none',
      TrainingPlace.home => 'No equipment',
    };

    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.85,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: SectionHead(widget.title),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Padding(
                  padding: EdgeInsets.only(left: 18, right: 10),
                  child: AuraIcon(AuraIcons.search, size: 22),
                ),
                prefixIconConstraints: BoxConstraints(),
              ),
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          const SizedBox(height: 10),
          ChipRow(
            children: [
              for (final group in <Muscle?>[null, ...Muscle.values])
                AuraChip(
                  group?.label ?? 'All',
                  selected: _group == group,
                  onTap: () => setState(() => _group = group),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Only what I have: ${mine.toLowerCase()}',
                    style: text.titleMedium,
                  ),
                ),
                Switch(
                  value: _onlyMine,
                  onChanged: (on) => setState(() => _onlyMine = on),
                ),
              ],
            ),
          ),
          Expanded(
            child: matches.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Nothing matches. Try another word, another muscle, or '
                      'show every exercise.',
                      style: text.bodyLarge,
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(20, 0, 12, 16),
                    itemCount: matches.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) {
                      final exercise = matches[index];
                      return AuraRow(
                        title: exercise.name,
                        subtitle: '${exercise.muscles} · ${exercise.kit.label}',
                        onTap: () => Navigator.of(context).pop(exercise),
                        trailing: [
                          IconButton(
                            tooltip: 'How to do ${exercise.name}',
                            onPressed: () =>
                                showExerciseSheet(context, exercise),
                            icon: const AuraIcon(AuraIcons.info),
                          ),
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
