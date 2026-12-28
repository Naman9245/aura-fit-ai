import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/today/health_sheets.dart';
import 'package:aurafit/features/train/open_workout.dart';
import 'package:aurafit/features/train/routine_editor.dart';
import 'package:aurafit/features/train/training_setup.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/services/workouts.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/diary_state.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Training (PRD T1-T3): a week's plan for the gym, dumbbells or home, with
/// Sunday always rest, today's workout to start, and today's steps.
class TrainScreen extends ConsumerStatefulWidget {
  const TrainScreen({super.key});

  @override
  ConsumerState<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends ConsumerState<TrainScreen> {
  /// The weekday on show, 1 = Monday. Today until another is picked.
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final plan = ref.watch(trainingPlanProvider);
    final readProfile = ref.watch(profileProvider);
    final profile = readProfile.value;
    final weekday = _picked ?? today.weekday;
    final shown = DateTime(
      today.year,
      today.month,
      today.day + (weekday - today.weekday),
    );
    final readWeek = ref.watch(weekWorkoutsProvider(today));
    final week = readWeek.value ?? const [];

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TabTop(
            small: plan == null
                ? formatDay(today)
                : '${placeShort(plan.place)} · ${plan.days} days a week',
            title: 'TRAIN',
            actions: [
              if (plan != null)
                RoundKey(
                  AuraIcons.sliders,
                  label: 'Your training',
                  iconSize: 22,
                  onPressed: () => showTrainingSetupSheet(context, ref),
                ),
              const AccountButton(),
            ],
          ),
          const OpenWorkoutCard(padding: EdgeInsets.fromLTRB(11, 16, 11, 0)),
          // Without them it would ask for a plan that's there, or show a
          // workout as not done.
          if (!readProfile.hasValue || !readWeek.hasValue)
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 18, 11, 0),
              child: DiaryMissing(
                failed: readProfile.hasError || readWeek.hasError,
                onRetry: () => ref
                  ..invalidate(profileProvider)
                  ..invalidate(weekWorkoutsProvider(today)),
              ),
            )
          else if (plan == null)
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 18, 11, 0),
              child: _SetUpCard(profile: profile),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 13, 0),
              child: _WeekStrip(
                plan: plan,
                today: today,
                shown: weekday,
                doneDays: {for (final s in week) s.day.weekday},
                onPick: (day) {
                  HapticFeedback.selectionClick().ignore();
                  setState(() => _picked = day);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 16, 11, 0),
              child: _DayStage(
                plan: plan,
                day: shown,
                isToday: shown == today,
                done: [
                  for (final s in week)
                    if (s.day == shown) s,
                ],
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: staggered(gap: 22, [
                if (plan?.dayOf(weekday) case TrainingDay(:final workout))
                  _ExerciseList(
                    workout: workout,
                    onEdit: () => context.push(
                      Routes.editWorkout,
                      extra: RoutineEditorArgs(workoutKey: workout.key),
                    ),
                  ),
                _StepsCard(today: today),
                Text(
                  'Stop if anything hurts beyond normal effort, and see a '
                  'doctor if it doesn’t settle. These plans are general '
                  'guidance, not medical advice.',
                  style: AuraType.body(
                    14.5,
                    height: 1.35,
                    color: AuraColors.soft,
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Gym", "Dumbbells" or "Home".
String placeShort(TrainingPlace place) => switch (place) {
  TrainingPlace.gym => 'Gym',
  TrainingPlace.dumbbells => 'Dumbbells',
  TrainingPlace.home => 'Home',
};

class _SetUpCard extends ConsumerWidget {
  const _SetUpCard({required this.profile});

  final ProfileRow? profile;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AuraCard(
    radius: 36,
    color: AuraColors.white,
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Josh lifts beside the question, on ice.
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AuraColors.ice,
            borderRadius: BorderRadius.all(Radius.circular(36)),
          ),
          child: SizedBox(
            height: 212,
            child: Stack(
              children: [
                Positioned(
                  left: 20,
                  top: 20,
                  width: 190,
                  child: Text(
                    'Where do you train?',
                    style: headingStyle(context, 24, color: AuraColors.volt),
                  ),
                ),
                Positioned(
                  right: 2,
                  bottom: 6,
                  width: 200,
                  height: 180,
                  child: BuddyHost(
                    who: ref.watch(whoProvider),
                    stage: SoloStage.new,
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(9, 16, 9, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Your week is built from it: the gym, dumbbells at home, or '
                'just your body. Change it any time.',
                style: AuraType.body(16, color: AuraColors.soft),
              ),
              TrainingSetupForm(
                initialPlace: profile?.trainingPlace,
                initialDays: profile?.trainingDays,
                initialExperience: profile?.experience,
                onSave: (place, days, experience) => ref
                    .read(profileRepositoryProvider)
                    .saveTraining(
                      place: place,
                      days: days,
                      experience: experience,
                    ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Monday to Sunday: what each day holds, which are done, and the one on
/// show.
class _WeekStrip extends StatelessWidget {
  const _WeekStrip({
    required this.plan,
    required this.today,
    required this.shown,
    required this.doneDays,
    required this.onPick,
  });

  final TrainingPlan plan;
  final DateTime today;
  final int shown;
  final Set<int> doneDays;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    const letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return Row(
      children: [
        for (var weekday = 1; weekday <= 7; weekday++)
          Expanded(
            child: _DayChip(
              letter: letters[weekday - 1],
              name: weekdayName(
                DateTime(
                  today.year,
                  today.month,
                  today.day + weekday - today.weekday,
                ),
              ),
              day: plan.dayOf(weekday),
              done: doneDays.contains(weekday),
              selected: weekday == shown,
              isToday: weekday == today.weekday,
              onTap: () => onPick(weekday),
            ),
          ),
      ],
    );
  }
}

class _DayChip extends StatelessWidget {
  const _DayChip({
    required this.letter,
    required this.name,
    required this.day,
    required this.done,
    required this.selected,
    required this.isToday,
    required this.onTap,
  });

  final String letter;
  final String name;
  final PlanDay day;
  final bool done;
  final bool selected;
  final bool isToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, what) = switch (day) {
      _ when done => (AuraIcons.check, 'done'),
      TrainingDay(:final workout) => (
        AuraIcons.dumbbell,
        workout.title.toLowerCase(),
      ),
      RestDay() => (AuraIcons.moon, 'rest day'),
      ActiveRestDay() => (AuraIcons.shoe, 'active rest'),
    };
    final busy = done || day is TrainingDay;
    final colour = selected
        ? AuraColors.white
        : busy
        ? AuraColors.volt
        : AuraColors.soft;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: '${name.toLowerCase()}, $what${isToday ? ', today' : ''}',
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: AnimatedContainer(
              duration: motionOff(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              constraints: const BoxConstraints(minHeight: 70),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected
                    ? AuraColors.volt
                    : busy
                    ? AuraColors.ice
                    : AuraColors.white,
                borderRadius: const BorderRadius.all(Radius.circular(22)),
                border: isToday && !selected
                    ? Border.all(color: AuraColors.volt, width: 2.5)
                    : null,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    letter,
                    style: AuraType.body(
                      14,
                      weight: FontWeight.w600,
                      height: 1.3,
                      color: colour,
                    ),
                  ),
                  const SizedBox(height: 5),
                  AuraIcon(icon, size: 20, color: colour),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The day on show: its workout to start with Josh already lifting, or
/// rest.
class _DayStage extends ConsumerWidget {
  const _DayStage({
    required this.plan,
    required this.day,
    required this.isToday,
    required this.done,
  });

  final TrainingPlan plan;
  final DateTime day;
  final bool isToday;
  final List<WorkoutSessionRow> done;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final who = ref.watch(whoProvider);
    final when = isToday ? 'Today' : weekdayName(day);
    void start(PlannedWorkout workout) => startWorkout(context, ref, workout);

    return switch (plan.dayOf(day.weekday)) {
      TrainingDay(:final workout, :final number, :final of) when done.isEmpty =>
        _Stage(
          who: who,
          act: SoloAct.lift,
          small: '$when, day $number of $of',
          title: workout.title,
          facts: [
            ('${workout.exercises.length}', 'exercises'),
            ('${workout.minutes}', 'minutes or so'),
          ],
          note: workout.edited ? 'Edited by you' : null,
          button: AuraKey(
            isToday ? 'Start workout' : 'Do it today',
            icon: AuraIcons.play,
            onPressed: () => start(workout),
          ),
        ),
      TrainingDay(:final workout) => _Stage(
        who: who,
        act: SoloAct.lift,
        small: '$when, done',
        title: workout.title,
        facts: [
          (
            '${done.last.setsDone}',
            done.last.setsDone == 1
                ? 'set'
                : done.last.setsDone == done.last.setsPlanned
                ? 'sets'
                : 'of ${done.last.setsPlanned} sets',
          ),
          ('${done.last.durationMin ?? 0}', 'minutes'),
        ],
        button: AuraKey(
          'Do it again',
          icon: AuraIcons.sync,
          tone: KeyTone.white,
          onPressed: () => start(workout),
        ),
      ),
      RestDay() => _Stage(
        who: who,
        act: SoloAct.doze,
        small: when,
        title: 'REST DAY',
        line:
            'Muscles grow while you rest. Sleep well, eat your protein, and '
            'an easy walk is plenty.',
      ),
      ActiveRestDay() => _Stage(
        who: who,
        act: SoloAct.stroll,
        small: '$when, no workout',
        title: 'ACTIVE REST',
        line:
            'A 30-minute walk and a stretch keep you moving. Your steps '
            'count towards today’s goals.',
      ),
    };
  }
}

/// The big card: the workout's name across it, the numbers down the side,
/// and Josh doing it.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.who,
    required this.act,
    required this.small,
    required this.title,
    this.facts = const [],
    this.line,
    this.note,
    this.button,
  });

  final Who who;
  final SoloAct act;
  final String small;
  final String title;
  final List<(String, String)> facts;
  final String? line;
  final String? note;
  final Widget? button;

  /// The title on one or two lines: "UPPER" over "BODY B".
  List<String> get _lines {
    final space = title.indexOf(' ');
    return space < 0
        ? [title]
        : [title.substring(0, space), title.substring(space + 1)];
  }

  @override
  Widget build(BuildContext context) => AuraCard(
    radius: 36,
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
    child: LayoutBuilder(
      builder: (context, box) {
        final tall = who == Who.jeet;
        final style = tall ? AuraType.tallWords : AuraType.wide;
        const height = 190.0;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(small, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 6),
            Semantics(
              header: true,
              label: title,
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final words in _lines)
                    Text(
                      words,
                      maxLines: 1,
                      softWrap: false,
                      textScaler: TextScaler.noScaling,
                      style: style(
                        AuraType.fit(
                          words,
                          style,
                          width: box.maxWidth,
                          max: tall ? 112 : 76,
                        ),
                        color: AuraColors.volt,
                      ).copyWith(height: tall ? 0.88 : 1.02),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: height),
              child: Row(
                children: [
                  Expanded(
                    flex: 10,
                    child: line != null
                        ? Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              line!,
                              style: AuraType.body(
                                15,
                                height: 1.4,
                                color: AuraColors.ink,
                              ),
                            ),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (number, words) in facts) ...[
                                Text(
                                  number,
                                  textScaler: TextScaler.noScaling,
                                  style: AuraType.tall(
                                    52,
                                    color: AuraColors.ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  words,
                                  style: AuraType.body(
                                    14,
                                    weight: FontWeight.w500,
                                    height: 1.2,
                                    color: AuraColors.soft,
                                  ),
                                ),
                                const SizedBox(height: 9),
                              ],
                              if (note != null)
                                Text(
                                  note!,
                                  style: AuraType.body(
                                    13,
                                    weight: FontWeight.w600,
                                    height: 1.2,
                                    color: AuraColors.volt,
                                  ),
                                ),
                            ],
                          ),
                  ),
                  Expanded(
                    flex: 12,
                    child: SizedBox(
                      height: height,
                      child: BuddyHost(
                        // A new act starts afresh.
                        key: ValueKey(act),
                        who: who,
                        stage: (who) => SoloStage(who, act: act),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (button != null) ...[const SizedBox(height: 12), button!],
          ],
        );
      },
    ),
  );
}

/// The day's exercises, each with how to do it.
class _ExerciseList extends StatelessWidget {
  const _ExerciseList({required this.workout, required this.onEdit});

  final PlannedWorkout workout;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionHead(
        'What’s in it',
        trailing: AuraKey(
          'Edit workout',
          icon: AuraIcons.pencil,
          tone: KeyTone.ice,
          small: true,
          onPressed: onEdit,
        ),
      ),
      const SizedBox(height: 4),
      for (final (index, planned) in workout.exercises.indexed) ...[
        if (index > 0) const Divider(),
        AuraRow(
          leading: IconSquare(null, text: '${index + 1}'),
          title: planned.exercise.name,
          maxTitleLines: null,
          subtitle: planned.exercise.muscles,
          trailing: [ExerciseTarget(planned.target)],
          onTap: () => showExerciseSheet(context, planned.exercise),
        ),
      ],
    ],
  );
}

/// "3 × 8-12" in tall numbers, with any words after it small.
class ExerciseTarget extends StatelessWidget {
  const ExerciseTarget(this.target, {super.key, this.color});

  final String target;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final split = RegExp(r'^(\d+ × [\d-]+)\s*(.*)$').firstMatch(target);
    final number = split?[1] ?? target;
    final words = split?[2] ?? '';
    return Semantics(
      label: target,
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(number, style: AuraType.tall(17, color: color, height: 1.1)),
          if (words.isNotEmpty)
            Text(
              words,
              style: AuraType.body(12, height: 1.1, color: AuraColors.soft),
            ),
        ],
      ),
    );
  }
}

/// How to do an exercise, in a few lines.
Future<void> showExerciseSheet(BuildContext context, Exercise exercise) =>
    showAuraSheet<void>(
      context,
      says: 'Here’s how!',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHead(exercise.name),
          const SizedBox(height: 3),
          Text(
            exercise.muscles,
            style: AuraType.body(16, color: AuraColors.soft),
          ),
          const SizedBox(height: 14),
          for (final (index, cue) in exercise.cues.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconSquare(null, text: '${index + 1}', size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        cue,
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

class _StepsCard extends ConsumerWidget {
  const _StepsCard({required this.today});

  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(daySummaryProvider(today));
    final summary = read.value;
    final status = ref.watch(stepStatusProvider).value ?? StepStatus.none;
    final goalSteps = ref.watch(dayTargetsProvider(today))?.steps ?? 0;
    final steps = summary?.steps ?? 0;
    return AuraCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
      onTap: summary == null
          ? null
          : () => showStepsSheet(
              context,
              ref,
              day: today,
              summary: summary,
              goal: goalSteps,
              onUndo: undoBar(context),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AuraIcon(AuraIcons.shoe),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      children: [
                        Text(
                          'Steps today',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        CountUp(
                          value: steps.toDouble(),
                          fromZero: false,
                          format: (v) =>
                              '${summary == null ? '–' : formatWhole(v.round())}'
                              ' / ${formatWhole(goalSteps)}',
                          style: AuraType.tall(
                            17,
                            color: AuraColors.ink,
                            height: 1.1,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Track(
                      value: goalSteps > 0 ? steps / goalSteps : 0,
                      height: 10,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            summary == null
                ? (read.hasError ? 'Your steps couldn’t be read just now.' : '')
                : !status.counting
                ? 'Tap to log today’s steps.'
                : switch (summary.stepsBy) {
                    StepsBy.phone =>
                      'Counted by your phone. Tap to correct it.',
                    StepsBy.hand =>
                      'Set by you, and your phone adds what you walk after.',
                    StepsBy.removed =>
                      'You removed today’s steps. Tap to count them again.',
                    _ => 'Your phone counts them from now. Tap to add more.',
                  },
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
          if (status.available && !status.allowed) ...[
            const SizedBox(height: 12),
            AuraKey(
              'Count my steps',
              icon: AuraIcons.shoe,
              tone: KeyTone.white,
              small: true,
              fill: true,
              onPressed: () async {
                final counter = ref.read(stepCounterProvider);
                if (await counter.requestPermission()) {
                  await counter.start();
                  ref
                    ..invalidate(stepStatusProvider)
                    ..invalidate(phoneStepsProvider);
                }
              },
            ),
          ],
        ],
      ),
    );
  }
}
