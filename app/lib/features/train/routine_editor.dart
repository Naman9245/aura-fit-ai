import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/train/train_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/goals.dart';
import 'package:aurafit/services/workouts.dart';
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

/// Changing a workout of Josh's plan: add, swap, remove and reorder its
/// exercises, and change their sets. The change applies on every day of the
/// week with that workout, and "Back to Josh's plan" undoes it.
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
      title: 'SWAP ${current.name.toUpperCase()}',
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

  Future<void> _backToJosh(TrainingPlan plan) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Back to Josh\'s plan?'),
        content: Text(
          'Your changes to ${titleCase(plan.joshWorkout(_key).title)} go, '
          'and Josh\'s exercises come back.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep mine'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Use Josh\'s'),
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
        title: const Text('Save your changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('drop'),
            child: const Text('Don\'t save'),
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
      if (mounted) Navigator.of(context).pop();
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
    final text = Theme.of(context).textTheme;
    final title = plan.joshWorkout(_key).title;
    final days = plan.weekdaysOf(_key).map((d) => _dayNames[d - 1]).toList();

    return PopScope(
      canPop: !_changed || _done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_done) _leave(plan);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('EDIT $title'),
          actions: [
            if (plan.isEdited(_key))
              TextButton(
                onPressed: () => _backToJosh(plan),
                child: const Text('Josh\'s plan'),
              ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  days.isEmpty
                      ? 'Add, swap, remove or drag to reorder.'
                      : 'For ${_joinDays(days)}. Add, swap, remove, or drag '
                            'to reorder.',
                  style: text.bodyMedium?.copyWith(color: AuraColors.muted),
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
                            style: text.bodyLarge,
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                        itemCount: items.length,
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
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _add(plan),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add exercise'),
                    ),
                    const SizedBox(height: 8),
                    FilledButton(
                      onPressed: _changed && items.isNotEmpty
                          ? () => _save(plan)
                          : null,
                      child: const Text('Save changes'),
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AuraColors.surface,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
          child: Column(
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Padding(
                      padding: EdgeInsets.all(8),
                      child: Icon(
                        Icons.drag_indicator_rounded,
                        color: AuraColors.faint,
                      ),
                    ),
                  ),
                  Container(
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: tileColour(index),
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: AuraType.display(18, color: AuraColors.ink),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: InkWell(
                      onTap: () => showExerciseSheet(context, exercise),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(exercise.name, style: text.titleSmall),
                          Text(
                            '$target · ${exercise.muscles}',
                            style: text.bodySmall?.copyWith(
                              color: AuraColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Remove ${exercise.name}',
                    onPressed: onRemove,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 52),
                child: Row(
                  children: [
                    Text(
                      'Sets',
                      style: text.bodyMedium?.copyWith(color: AuraColors.muted),
                    ),
                    IconButton(
                      tooltip: 'Fewer sets of ${exercise.name}',
                      onPressed: item.sets > 1
                          ? () => onSets(item.sets - 1)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Text('${item.sets}', style: AuraType.display(22)),
                    IconButton(
                      tooltip: 'More sets of ${exercise.name}',
                      onPressed: item.sets < 6
                          ? () => onSets(item.sets + 1)
                          : null,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: onSwap,
                      icon: const Icon(Icons.swap_horiz_rounded, size: 20),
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
  String title = 'ADD AN EXERCISE',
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(widget.title, style: AuraType.display(28)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Search exercises',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final group in <Muscle?>[null, ...Muscle.values])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(group?.label ?? 'All'),
                      selected: _group == group,
                      onSelected: (_) => setState(() => _group = group),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: FilterChip(
              label: Text('Only what I have: $mine'),
              selected: _onlyMine,
              onSelected: (on) => setState(() => _onlyMine = on),
            ),
          ),
          const SizedBox(height: 4),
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
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final exercise = matches[index];
                      return ListTile(
                        title: Text(exercise.name),
                        subtitle: Text(
                          '${exercise.muscles} · ${exercise.kit.label}',
                        ),
                        onTap: () => Navigator.of(context).pop(exercise),
                        trailing: IconButton(
                          tooltip: 'How to do ${exercise.name}',
                          onPressed: () => showExerciseSheet(context, exercise),
                          icon: const Icon(Icons.info_outline_rounded),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
