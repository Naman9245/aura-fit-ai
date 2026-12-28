import 'dart:async';
import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/workout_repository.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/train/train_screen.dart';
import 'package:aurafit/services/goals.dart' show titleCase;
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Which workout to do: a new one, or one left unfinished.
@immutable
class WorkoutArgs {
  const WorkoutArgs({required this.workout, this.draft});

  WorkoutArgs.carryOn(WorkoutDraft this.draft) : workout = draft.workout;

  final PlannedWorkout workout;
  final WorkoutDraft? draft;
}

/// Doing a workout (PRD T2), one exercise at a time: every set with its
/// reps or seconds and weight, started from last time's numbers, a rest timer
/// after each set, and Josh lifting along. Finishing saves it to today.
///
/// From the first set done, it's kept on the phone with every change
/// ([WorkoutDraft]), so it can be carried on if Android ends the app.
class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key, required this.args});

  final WorkoutArgs args;

  /// How many are open: a double tap never opens a second over the first.
  static int _open = 0;

  /// A workout is open now.
  static bool get isOpen => _open > 0;

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen> {
  PlannedWorkout get _workout => widget.args.workout;
  WorkoutDraft? get _draft => widget.args.draft;

  late final WorkoutRepository _repo = ref.read(workoutRepositoryProvider);
  late final String _id = _draft?.sessionId ?? WorkoutRepository.newId();

  // Set as it opens. With the time given here they'd only be worked out once
  // they're needed, and every workout would last no time at all.
  late final DateTime _started;
  late final Duration _away;

  /// What's being kept on the phone, one change after another, so the last
  /// one is the one that stays.
  Future<void> _keeping = Future.value();

  /// The sets of each exercise, in order.
  late final List<List<LoggedSet>> _sets = [
    if (_draft case final draft?)
      for (final sets in draft.sets) [...sets]
    else
      for (final planned in _workout.exercises)
        List.generate(
          planned.sets,
          (_) => LoggedSet(
            exercise: planned.exercise.id,
            reps: planned.exercise.seconds == null
                ? planned.exercise.reps.$1
                : null,
            seconds: planned.exercise.seconds,
            kg: planned.exercise.weighted ? 0 : null,
          ),
        ),
  ];

  /// Last time's sets of each exercise, once loaded.
  List<List<LoggedSet>> _last = const [];

  /// Exercises where every set reached the top of the range last time, so
  /// the weight goes up a step, unless they'd rather keep it.
  late final Set<int> _goUp = {...?_draft?.goUp};

  /// The exercise on show.
  late int _at = _draft?.at ?? 0;

  /// The set being changed, on the exercise on show.
  int? _editing;

  /// When this rest is over, and how long it is in all.
  DateTime? _restUntil;
  Duration _restFor = Duration.zero;
  Timer? _tick;
  Timer? _moveOn;

  /// Being saved. Nothing changes meanwhile.
  bool _saving = false;
  bool _saveFailed = false;
  final _finishButton = GlobalKey();

  /// Saved or dropped: leaving no longer asks.
  bool _finished = false;

  /// Saved: he's dancing.
  bool _celebrating = false;
  int _minutes = 0;

  int get _done =>
      _sets.fold(0, (sum, sets) => sum + sets.where((s) => s.done).length);
  int get _total => _sets.fold(0, (sum, sets) => sum + sets.length);

  bool _isDone(int exercise) => _sets[exercise].every((set) => set.done);

  /// The next exercise with a set left, after the one on show.
  int? get _next {
    final n = _sets.length;
    for (var i = 1; i < n; i++) {
      final at = (_at + i) % n;
      if (!_isDone(at)) return at;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    WorkoutScreen._open++;
    final now = clock.now();
    _started = _draft?.startedAt ?? now;
    _away = _draft?.awayBy(now) ?? Duration.zero;
    _startFromLastTime();
    // Past an exercise that's all done.
    if (_isDone(_at)) _at = _next ?? _at;
    if (_draft case WorkoutDraft(restUntil: final until?, :final restFor)
        when until.isAfter(now)) {
      _restTo(until, restFor);
    }
  }

  @override
  void dispose() {
    WorkoutScreen._open--;
    _tick?.cancel();
    _moveOn?.cancel();
    super.dispose();
  }

  /// Fills each exercise from the last time it was done. When every set
  /// planned then was done to the top of the range, the weight goes up a
  /// step (double progression). A workout carried on has its numbers already.
  Future<void> _startFromLastTime() async {
    final last = [
      for (final planned in _workout.exercises)
        await _repo.lastTime(planned.exercise.id),
    ];
    if (!mounted) return;
    setState(() {
      _last = [for (final time in last) time.sets];
      if (_draft != null) return;
      for (final (index, time) in last.indexed) {
        final up = time.readyForMore(_workout.exercises[index].exercise);
        if (up) _goUp.add(index);
        _fill(index, up: up);
      }
    });
  }

  /// Sets what's left of an exercise to last time's numbers, or [up] a step
  /// from them.
  void _fill(int index, {required bool up}) {
    final previous = _last[index];
    if (previous.isEmpty) return;
    final exercise = _workout.exercises[index].exercise;
    for (final (n, set) in _sets[index].indexed) {
      if (set.done) continue;
      final before = previous[n.clamp(0, previous.length - 1)];
      _sets[index][n] = set.copyWith(
        reps: up ? exercise.reps.$1 : before.reps,
        seconds: before.seconds,
        kg: before.kg == null ? null : before.kg! + (up ? exercise.kgStep : 0),
      );
    }
  }

  /// Going up a step is only an idea: back to last time's weight.
  void _keepWeight(int index) {
    if (_saving || _finished) return;
    setState(() {
      _saveFailed = false;
      _goUp.remove(index);
      _fill(index, up: false);
    });
    _keep();
  }

  void _change(int exercise, int set, LoggedSet next) {
    if (_saving || _finished) return;
    setState(() {
      _saveFailed = false;
      _sets[exercise][set] = next;
    });
    _keep();
  }

  /// Keeps the workout as it is now on the phone. With no set done there's
  /// nothing to lose, and leaving doesn't ask either.
  void _keep() {
    final id = _id;
    if (_done == 0) return _write((repo) => repo.dropDraft(id));
    final now = clock.now();
    final draft = WorkoutDraft(
      sessionId: id,
      workout: _workout,
      sets: [
        for (final sets in _sets) [...sets],
      ],
      startedAt: _started,
      updatedAt: now,
      goUp: {..._goUp},
      at: _at,
      away: _away,
      restUntil: _restUntil,
      restFor: _restFor,
    );
    _write((repo) => repo.saveDraft(draft));
  }

  /// One write after another. The workout goes on without one that fails:
  /// the next change tries again with everything in it.
  void _write(Future<void> Function(WorkoutRepository repo) save) {
    final repo = _repo;
    _keeping = _keeping.then((_) async {
      try {
        await save(repo);
      } on Object catch (error, stack) {
        reportAuraError(error, stack, where: 'workout.keep');
      }
    });
  }

  void _show(int exercise) {
    _moveOn?.cancel();
    setState(() {
      _at = exercise;
      _editing = null;
    });
  }

  void _toggleDone(int set) {
    if (_saving || _finished) return;
    _mark(set);
    _keep();
  }

  void _mark(int set) {
    final exercise = _at;
    final current = _sets[exercise][set];
    _moveOn?.cancel();
    setState(() {
      _saveFailed = false;
      _sets[exercise][set] = current.copyWith(done: !current.done);
      _editing = null;
    });
    if (current.done) return;
    HapticFeedback.mediumImpact().ignore();
    StageHand.cheer();
    // Rest before the next set, unless that was the last of the workout.
    if (_done < _total) {
      _rest(Duration(seconds: _workout.exercises[exercise].restSeconds));
    } else {
      _skipRest();
    }
    // An exercise done moves on by itself, after a look at the last tick.
    final next = _next;
    if (_isDone(exercise) && next != null) {
      _moveOn = Timer(const Duration(milliseconds: 750), () {
        if (mounted) _show(next);
      });
    }
  }

  void _rest(Duration length) {
    _tick?.cancel();
    if (length <= Duration.zero) return;
    setState(() => _restTo(clock.now().add(length), length));
  }

  void _restTo(DateTime until, Duration length) {
    _restFor = length;
    _restUntil = until;
    _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      final left = _restLeft;
      // Still all of it: the phone's clock was set back, so it counts from now.
      if (left == length) _restUntil = clock.now().add(length);
      if (left > Duration.zero) return setState(() {});
      HapticFeedback.heavyImpact().ignore();
      _skipRest();
    });
  }

  Duration get _restLeft {
    final until = _restUntil;
    if (until == null) return Duration.zero;
    final left = until.difference(clock.now());
    if (left.isNegative) return Duration.zero;
    return left > _restFor ? _restFor : left;
  }

  void _skipRest() {
    _tick?.cancel();
    if (mounted) setState(() => _restUntil = null);
  }

  /// What he says while you train.
  String _line(Who who) {
    final left = _total - _done;
    if (_done == 0) return 'Warm up first, then let’s go!';
    if (left == 0) return 'That’s all of them!';
    if (left == 1) return 'Last one!';
    if (left <= 3) return 'Last few. You’ve got this!';
    return who == Who.jeet && _done.isOdd
        ? 'Slow on the way down.'
        : 'Nice! $left sets to go.';
  }

  /// Saves it. Only once that's worked is the workout over: until then its
  /// sets stay on show, and it can be tried again.
  Future<void> _finish() async {
    if (_saving || _finished) return;
    _moveOn?.cancel();
    setState(() => _saving = true);
    final now = clock.now();
    try {
      await _keeping;
      await _repo.saveSession(
        id: _id,
        day: now,
        workoutKey: _workout.key,
        title: _workout.title,
        sets: [for (final exercise in _sets) ...exercise],
        startedAt: _started,
        finishedAt: now,
        away: _away,
      );
    } on Object catch (error, stack) {
      reportAuraError(error, stack, where: 'workout.finish');
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveFailed = true;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final button = _finishButton.currentContext;
        if (button != null) {
          unawaited(
            Scrollable.ensureVisible(
              button,
              alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
            ),
          );
        }
      });
      return;
    }
    if (!mounted) return;
    _tick?.cancel();
    HapticFeedback.mediumImpact().ignore();
    setState(() {
      _saving = false;
      _finished = true;
      _minutes = WorkoutRepository.minutesOf(_started, now, away: _away);
      _celebrating = true;
    });
  }

  /// Closes the workout once the leave guard is down.
  void _close() {
    setState(() => _finished = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) closeIfOpen(context);
    });
  }

  /// Leaving with sets done: keep going, save them, or drop them.
  Future<void> _leave() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Leave the workout?'),
        content: Text('You’ve done $_done of $_total sets.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop('drop'),
            child: const Text('Don’t save'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop('save'),
            child: const Text('Save and leave'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Keep going'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (choice == 'save') {
      await _finish();
    } else if (choice == 'drop') {
      final id = _id;
      _write((repo) => repo.dropDraft(id));
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final who = ref.watch(whoProvider);
    return PopScope(
      canPop: _done == 0 || _finished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_finished && !_saving) _leave();
      },
      child: Scaffold(
        appBar: _celebrating
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const AuraIcon(AuraIcons.close),
                ),
                title: FitTitle(titleCase(_workout.title)),
                actions: const [SizedBox(width: 20)],
              ),
        body: _celebrating
            ? _WorkoutDone(
                who: who,
                done: _done,
                total: _total,
                minutes: _minutes,
                kg: _lifted,
                onDone: _close,
              )
            : _training(context, who),
      ),
    );
  }

  /// Kilos moved in the sets that are done.
  double get _lifted => _sets
      .expand((sets) => sets)
      .where((set) => set.done)
      .fold(0, (sum, set) => sum + (set.kg ?? 0) * (set.reps ?? 0));

  Widget _training(BuildContext context, Who who) {
    final screen = MediaQuery.sizeOf(context);
    final gym = (screen.height * 0.25).clamp(130.0, 230.0);
    final resting = _restUntil != null;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Row(
            children: [
              Expanded(
                child: Track(
                  value: math.max(0.03, _total == 0 ? 0 : _done / _total),
                  height: 10,
                ),
              ),
              const SizedBox(width: 12),
              Semantics(
                label: '$_done of $_total sets done',
                excludeSemantics: true,
                child: Text(
                  '$_done / $_total',
                  style: AuraType.tall(17, color: AuraColors.volt, height: 1.1),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: gym,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                right: 0,
                top: 4,
                bottom: -22,
                width: screen.width * 0.58,
                child: BuddyHost(who: who, stage: SoloStage.new),
              ),
              Positioned(
                right: screen.width * 0.55,
                top: gym * 0.16,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 150),
                  child: Semantics(
                    liveRegion: true,
                    child: SaysBubble(_line(who), tailOnRight: true),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: AuraColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
              boxShadow: AuraShadows.sheet,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(36),
              ),
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  22,
                  20,
                  16 + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  AnimatedSwitcher(
                    duration: motionOff(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 320),
                    switchInCurve: AuraCurves.out,
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (child, before) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...before, ?child],
                    ),
                    transitionBuilder: (child, t) => FadeTransition(
                      opacity: t,
                      child: SlideTransition(
                        position: Tween(
                          begin: const Offset(0.14, 0),
                          end: Offset.zero,
                        ).animate(t),
                        child: child,
                      ),
                    ),
                    child: KeyedSubtree(
                      key: ValueKey(_at),
                      child: _Exercise(
                        index: _at,
                        of: _sets.length,
                        planned: _workout.exercises[_at],
                        sets: _sets[_at],
                        last: _at < _last.length ? _last[_at] : const [],
                        goUp: _goUp.contains(_at),
                        onKeepWeight: () => _keepWeight(_at),
                        editing: _editing,
                        onEdit: (set) => setState(() => _editing = set),
                        onChange: (set, next) => _change(_at, set, next),
                        onToggle: _toggleDone,
                        onPrevious: _at > 0 ? () => _show(_at - 1) : null,
                        onNext: _at < _sets.length - 1
                            ? () => _show(_at + 1)
                            : null,
                      ),
                    ),
                  ),
                  if (resting) ...[
                    const SizedBox(height: 9),
                    _RestBar(left: _restLeft, of: _restFor, onSkip: _skipRest),
                  ],
                  if (_next case final next?) ...[
                    const SizedBox(height: 9),
                    _UpNext(
                      planned: _workout.exercises[next],
                      onTap: () => _show(next),
                    ),
                  ],
                  const SizedBox(height: 6),
                  KeyedSubtree(
                    key: _finishButton,
                    child: _done == _total
                        ? AuraKey(
                            'Finish workout',
                            onPressed: _saving ? null : _finish,
                          )
                        : AuraKey(
                            'Finish early',
                            tone: KeyTone.link,
                            onPressed: _done == 0 || _saving ? null : _finish,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
        // Reserve the message's actual height so the retry stays tappable.
        if (_saveFailed)
          SafeArea(
            top: false,
            minimum: const EdgeInsets.fromLTRB(14, 0, 14, 10),
            child: Semantics(
              liveRegion: true,
              child: Material(
                color: AuraColors.ink,
                borderRadius: BorderRadius.circular(24),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Your workout couldn’t be saved. Your sets are still here, so '
                    'please try again.',
                    style: Theme.of(context).snackBarTheme.contentTextStyle,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The exercise on show: what to do, and its sets.
class _Exercise extends StatelessWidget {
  const _Exercise({
    required this.index,
    required this.of,
    required this.planned,
    required this.sets,
    required this.last,
    required this.goUp,
    required this.onKeepWeight,
    required this.editing,
    required this.onEdit,
    required this.onChange,
    required this.onToggle,
    required this.onPrevious,
    required this.onNext,
  });

  final int index;
  final int of;
  final PlannedExercise planned;
  final List<LoggedSet> sets;
  final List<LoggedSet> last;
  final bool goUp;
  final VoidCallback onKeepWeight;
  final int? editing;
  final ValueChanged<int> onEdit;
  final void Function(int set, LoggedSet next) onChange;
  final ValueChanged<int> onToggle;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  String get _advice {
    final exercise = planned.exercise;
    if (last.isNotEmpty) {
      return goUp
          ? 'Every set hit the top of the range last time. Ready to go up '
                'to ${formatDecimal(sets.first.kg ?? 0, places: 1)} kg?'
          : 'Last time: ${_summary(last)}';
    }
    if (exercise.weighted) {
      return 'Pick a weight you can lift ${exercise.reps.$2} times with good '
          'form.';
    }
    return exercise.seconds == null
        ? 'Your own weight. Slow on the way down.'
        : 'Keep breathing, and keep good form.';
  }

  static String _summary(List<LoggedSet> sets) {
    final first = sets.first;
    final amount = first.seconds != null
        ? formatSeconds(first.seconds!)
        : '${first.reps ?? 0}';
    final weight = first.kg != null && first.kg! > 0
        ? ' at ${formatDecimal(first.kg!, places: 1)} kg'
        : '';
    return '${sets.length} × $amount$weight';
  }

  @override
  Widget build(BuildContext context) {
    final exercise = planned.exercise;
    // The one to do now: the first that isn't done, unless another is being
    // changed.
    final open = sets.indexWhere((set) => !set.done);
    final now = editing ?? open;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Exercise ${index + 1} of $of · ${planned.target} · '
                'rest ${planned.restSeconds} s',
                style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
              ),
            ),
            IconButton(
              tooltip: 'Previous exercise',
              onPressed: onPrevious,
              icon: AuraIcon(
                AuraIcons.left,
                size: 20,
                color: onPrevious == null ? AuraColors.mist : AuraColors.volt,
              ),
            ),
            IconButton(
              tooltip: 'Next exercise',
              onPressed: onNext,
              icon: AuraIcon(
                AuraIcons.right,
                size: 20,
                color: onNext == null ? AuraColors.mist : AuraColors.volt,
              ),
            ),
          ],
        ),
        SectionHead(
          exercise.name,
          size: 21,
          trailing: RoundKey(
            AuraIcons.play,
            label: 'How to do ${exercise.name}',
            iconSize: 22,
            onPressed: () => showExerciseSheet(context, exercise),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _advice,
          style: AuraType.body(
            16,
            height: 1.35,
            color: goUp ? AuraColors.volt : AuraColors.soft,
          ),
        ),
        // Until they're all done, there's still a weight to choose.
        if (goUp && open >= 0)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AuraKey(
                last.every((set) => set.kg == last.first.kg)
                    ? 'Keep ${formatDecimal(last.first.kg ?? 0, places: 1)} kg'
                    : 'Keep last time’s weights',
                tone: KeyTone.ice,
                small: true,
                onPressed: onKeepWeight,
              ),
            ),
          ),
        const SizedBox(height: 6),
        for (final (n, set) in sets.indexed)
          _SetRow(
            number: n + 1,
            exercise: exercise,
            set: set,
            now: n == now,
            onEdit: () => onEdit(n),
            onChange: (next) => onChange(n, next),
            onToggle: () => onToggle(n),
          ),
      ],
    );
  }
}

/// One set: its reps or time, its weight, and a tick. The one to do now has
/// a blue edge and buttons to change it; tap another to change that.
class _SetRow extends StatelessWidget {
  const _SetRow({
    required this.number,
    required this.exercise,
    required this.set,
    required this.now,
    required this.onEdit,
    required this.onChange,
    required this.onToggle,
  });

  final int number;
  final Exercise exercise;
  final LoggedSet set;
  final bool now;
  final VoidCallback onEdit;
  final ValueChanged<LoggedSet> onChange;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final timed = exercise.seconds != null;
    final fg = now || set.done ? AuraColors.ink : AuraColors.hint;
    final amount = timed
        ? _Amount(
            value: formatSeconds(set.seconds ?? 0),
            unit: '',
            color: fg,
            step: now
                ? (
                    label: 'time, set $number',
                    // Holds go by 5 seconds; walks and rides by the minute.
                    less: () => onChange(
                      set.copyWith(
                        seconds: _secondsStep(set.seconds ?? 0, down: true),
                      ),
                    ),
                    more: () => onChange(
                      set.copyWith(seconds: _secondsStep(set.seconds ?? 0)),
                    ),
                  )
                : null,
          )
        : _Amount(
            value: '${set.reps ?? 0}',
            unit: 'reps',
            color: fg,
            step: now
                ? (
                    label: 'reps, set $number',
                    less: () => onChange(
                      set.copyWith(reps: ((set.reps ?? 0) - 1).clamp(1, 100)),
                    ),
                    more: () => onChange(
                      set.copyWith(reps: ((set.reps ?? 0) + 1).clamp(1, 100)),
                    ),
                  )
                : null,
          );
    final weight = !exercise.weighted
        ? Text('body weight', style: AuraType.body(14, height: 1.2, color: fg))
        : _Amount(
            value: (set.kg ?? 0) == 0 ? '–' : formatDecimal(set.kg!, places: 1),
            unit: 'kg',
            color: fg,
            step: now
                ? (
                    label: 'kilos, set $number',
                    less: () => onChange(
                      set.copyWith(
                        kg: ((set.kg ?? 0) - exercise.kgStep).clamp(0, 500),
                      ),
                    ),
                    more: () => onChange(
                      set.copyWith(
                        kg: ((set.kg ?? 0) + exercise.kgStep).clamp(0, 500),
                      ),
                    ),
                  )
                : null,
          );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: now ? null : onEdit,
        child: AnimatedContainer(
          duration: motionOff(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          constraints: BoxConstraints(minHeight: now ? 72 : 60),
          padding: const EdgeInsets.fromLTRB(11, 5, 9, 5),
          decoration: BoxDecoration(
            color: set.done && !now ? AuraColors.ice : AuraColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(24)),
            border: Border.all(
              color: now ? AuraColors.volt : Colors.transparent,
              width: 2.5,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: now
                      ? AuraColors.volt
                      : set.done
                      ? AuraColors.white
                      : AuraColors.ice,
                ),
                child: Text(
                  '$number',
                  textScaler: TextScaler.noScaling,
                  style: AuraType.tall(
                    15,
                    height: 1,
                    color: now
                        ? AuraColors.white
                        : set.done
                        ? AuraColors.volt
                        : AuraColors.soft,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(child: Center(child: amount)),
              const SizedBox(width: 4),
              Expanded(child: Center(child: weight)),
              const SizedBox(width: 2),
              Semantics(
                button: true,
                checked: set.done,
                label: set.done ? 'Set $number done' : 'Mark set $number done',
                onTap: onToggle,
                excludeSemantics: true,
                child: Pressable(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onToggle,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 48,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: set.done ? AuraColors.volt : AuraColors.ice,
                      ),
                      child: AuraIcon(
                        AuraIcons.check,
                        color: set.done ? AuraColors.white : AuraColors.volt,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

typedef _Step = ({String label, VoidCallback less, VoidCallback more});

/// "12 reps", or with buttons either side to change it.
class _Amount extends StatelessWidget {
  const _Amount({
    required this.value,
    required this.unit,
    required this.color,
    required this.step,
  });

  final String value;
  final String unit;
  final Color color;
  final _Step? step;

  @override
  Widget build(BuildContext context) {
    final step = this.step;
    if (step == null) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(value, style: AuraType.tall(27, color: color, height: 1.1)),
            if (unit.isNotEmpty)
              Text(
                ' $unit',
                style: AuraType.body(14, height: 1.1, color: color),
              ),
          ],
        ),
      );
    }
    Widget key(AuraIcons icon, String label, VoidCallback onTap) => IconButton(
      tooltip: label,
      constraints: const BoxConstraints(minWidth: 36, minHeight: 48),
      padding: EdgeInsets.zero,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: () {
        HapticFeedback.selectionClick().ignore();
        onTap();
      },
      icon: AuraIcon(icon, size: 20),
    );
    return Row(
      children: [
        key(AuraIcons.minus, 'Fewer ${step.label}', step.less),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  maxLines: 1,
                  style: AuraType.tall(29, color: color, height: 1),
                ),
              ),
              if (unit.isNotEmpty)
                Text(
                  unit,
                  maxLines: 1,
                  style: AuraType.body(
                    12.5,
                    height: 1.1,
                    color: AuraColors.soft,
                  ),
                ),
            ],
          ),
        ),
        key(AuraIcons.plus, 'More ${step.label}', step.more),
      ],
    );
  }
}

/// How long is left to rest, on a blue bar that empties.
class _RestBar extends StatelessWidget {
  const _RestBar({required this.left, required this.of, required this.onSkip});

  final Duration left;
  final Duration of;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final seconds = (left.inMilliseconds / 1000).ceil();
    final share = of.inMilliseconds == 0
        ? 0.0
        : left.inMilliseconds / of.inMilliseconds;
    return ClipRRect(
      borderRadius: const BorderRadius.all(Radius.circular(34)),
      child: ColoredBox(
        color: AuraColors.deep,
        child: Stack(
          children: [
            Positioned.fill(
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: share),
                duration: const Duration(milliseconds: 260),
                builder: (context, share, _) => FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: share.clamp(0.0, 1.0),
                  child: const ColoredBox(color: AuraColors.volt),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          'Rest',
                          style: AuraType.body(16, color: AuraColors.white),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${seconds ~/ 60}:'
                          '${(seconds % 60).toString().padLeft(2, '0')}',
                          style: AuraType.tall(
                            31,
                            color: AuraColors.white,
                            height: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AuraKey(
                    'Skip rest',
                    tone: KeyTone.white,
                    small: true,
                    onPressed: onSkip,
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

class _UpNext extends StatelessWidget {
  const _UpNext({required this.planned, required this.onTap});

  final PlannedExercise planned;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AuraCard(
    radius: 24,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 38),
      child: Row(
        children: [
          Text(
            'Up next',
            style: AuraType.body(14, height: 1.2, color: AuraColors.soft),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              planned.exercise.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: 9),
          ExerciseTarget(planned.target, color: AuraColors.ink),
        ],
      ),
    ),
  );
}

/// Saved: the words, the numbers, and him dancing.
class _WorkoutDone extends StatelessWidget {
  const _WorkoutDone({
    required this.who,
    required this.done,
    required this.total,
    required this.minutes,
    required this.kg,
    required this.onDone,
  });

  final Who who;
  final int done;
  final int total;
  final int minutes;
  final double kg;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final style = who == Who.jeet ? AuraType.tallWords : AuraType.wide;
    final facts = [
      ('$done', done == total ? 'sets' : 'of $total sets'),
      ('$minutes', minutes == 1 ? 'minute' : 'minutes'),
      if (kg > 0) (formatWhole(kg.round()), 'kg lifted'),
    ];
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 0),
            child: LayoutBuilder(
              builder: (context, box) => Semantics(
                header: true,
                liveRegion: true,
                label: 'Workout done',
                excludeSemantics: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final (i, words) in const ['WORKOUT', 'DONE'].indexed)
                      Entrance(
                        index: i,
                        step: const Duration(milliseconds: 120),
                        rise: 46,
                        grow: true,
                        child: Text(
                          words,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: TextScaler.noScaling,
                          style: style(
                            AuraType.fit(
                              words,
                              style,
                              width: box.maxWidth,
                              max: who == Who.jeet ? 128 : 92,
                            ),
                            color: AuraColors.volt,
                          ).copyWith(height: who == Who.jeet ? 0.9 : 1.04),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: BuddyHost(
              who: who,
              stage: (who) => SoloStage(who, act: SoloAct.win),
            ),
          ),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: AuraColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
              boxShadow: AuraShadows.sheet,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                24,
                20,
                24 + MediaQuery.viewPaddingOf(context).bottom,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      for (final (number, words) in facts)
                        Expanded(
                          child: MergeSemantics(
                            child: Column(
                              children: [
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    number,
                                    maxLines: 1,
                                    style: AuraType.tall(
                                      40,
                                      color: AuraColors.volt,
                                      height: 1,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  words,
                                  textAlign: TextAlign.center,
                                  style: AuraType.body(
                                    14,
                                    weight: FontWeight.w500,
                                    height: 1.2,
                                    color: AuraColors.soft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  Text(
                    'Eat your protein and rest well.',
                    textAlign: TextAlign.center,
                    style: AuraType.body(
                      16,
                      weight: FontWeight.w500,
                      color: AuraColors.ink,
                    ),
                  ),
                  const SizedBox(height: 15),
                  AuraKey('Done', onPressed: onDone),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The next time for a timed set: 5 seconds at a time up to two minutes,
/// then a minute at a time, up to an hour.
int _secondsStep(int seconds, {bool down = false}) {
  if (down) {
    return (seconds > 120 ? seconds - 60 : seconds - 5).clamp(5, 3600);
  }
  return (seconds >= 120 ? seconds + 60 : seconds + 5).clamp(5, 3600);
}
