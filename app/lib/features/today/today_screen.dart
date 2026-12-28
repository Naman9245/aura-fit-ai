import 'dart:math' as math;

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
import 'package:aurafit/features/nutrition/log_meal_screen.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/progress/weight_trend.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/today/health_sheets.dart';
import 'package:aurafit/features/today/next_meal_card.dart';
import 'package:aurafit/features/train/open_workout.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/coach_rules.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/goals.dart';
import 'package:aurafit/services/next_meal.dart';
import 'package:aurafit/services/step_counter.dart';
import 'package:aurafit/services/streak.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/diary_state.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The daily dashboard (PRD D1, D2, D4, C5, N5): the calories left in big
/// numbers with Josh walking along them, then the day's goals, water, steps,
/// protein and the weigh-in, for today or yesterday. Meals are listed and
/// edited on the Food tab.
class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yesterday = ref.watch(viewingYesterdayProvider);
    final day = ref.watch(viewedDayProvider);
    return switch (ref.watch(explainedGoalProvider)) {
      // Even when it can't be read again: the plan that was read still holds.
      AsyncValue(value: _?) => _TodayBody(
        goal: ref.watch(dayTargetsProvider(day))!,
        maintenanceKcal: ref.watch(maintenanceProvider(day)),
        day: day,
        isToday: !yesterday,
      ),
      AsyncData() => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('You don’t have targets yet.'),
              const SizedBox(height: 16),
              AuraKey(
                'Set up my targets',
                onPressed: () => context.go(Routes.onboarding),
              ),
            ],
          ),
        ),
      ),
      AsyncValue(:final hasError) => SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: DiaryMissing(
              failed: hasError,
              onRetry: () => ref.invalidate(explainedGoalProvider),
            ),
          ),
        ),
      ),
    };
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({
    required this.goal,
    required this.maintenanceKcal,
    required this.day,
    required this.isToday,
  });

  /// The [day]'s own, whichever goal it had.
  final DayTargets goal;
  final double? maintenanceKcal;
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(daySummaryProvider(day));
    final summary = read.value;
    // All of it at once: a day without its workout, or advice for someone
    // whose diet isn't known yet, would be wrong until the rest came.
    final settled =
        ref.watch(weekWorkoutsProvider(day)).isSettled &&
        ref.watch(profileProvider).isSettled;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TabTop(
            small: formatDay(day),
            title: isToday ? 'TODAY' : 'YESTERDAY',
            alternate: (
              formatDay(
                DateTime(day.year, day.month, day.day + (isToday ? -1 : 1)),
              ),
              isToday ? 'YESTERDAY' : 'TODAY',
            ),
            actions: const [_StreakChip(), AccountButton()],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: _DayControls(isToday: isToday),
          ),
          // In its place on both days: the numbers under it count from one
          // day to the other, which they can't if the page moves up.
          OpenWorkoutCard(
            show: isToday,
            padding: const EdgeInsets.fromLTRB(11, 16, 11, 0),
          ),
          if (summary == null || !settled)
            Padding(
              padding: const EdgeInsets.fromLTRB(11, 16, 11, 0),
              child: DiaryMissing(
                failed: summary == null && read.hasError,
                onRetry: () => _readAgain(ref),
              ),
            )
          else ...[
            if (read.hasError)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: DiaryStale(
                  readAt: summary.readAt,
                  onRetry: () => _readAgain(ref),
                ),
              ),
            _DayNumbers(
              goal: goal,
              maintenanceKcal: maintenanceKcal,
              summary: summary,
              fresh: !read.hasError,
              day: day,
              isToday: isToday,
            ),
          ],
        ],
      ),
    );
  }

  void _readAgain(WidgetRef ref) => ref
    ..invalidate(daySummaryProvider(day))
    ..invalidate(sevenDayAverageProvider(day))
    ..invalidate(weekWorkoutsProvider(day))
    ..invalidate(weighInsProvider)
    ..invalidate(streakDiaryProvider);
}

extension<T> on AsyncValue<T> {
  /// Whether it's done reading, for better or worse.
  bool get isSettled => hasValue || hasError;
}

/// The day's numbers and what follows from them, once they've been read.
class _DayNumbers extends ConsumerWidget {
  const _DayNumbers({
    required this.goal,
    required this.maintenanceKcal,
    required this.summary,
    required this.fresh,
    required this.day,
    required this.isToday,
  });

  final DayTargets goal;
  final double? maintenanceKcal;
  final DaySummary summary;

  /// Whether they're the newest. If not, there may be more logged than they
  /// say, so nobody is given advice on them.
  final bool fresh;
  final DateTime day;
  final bool isToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = clock.now();
    final person = ref.watch(profileProvider);
    final profile = person.value;
    final advises = fresh && person.hasValue;
    final workouts = ref.watch(weekWorkoutsProvider(day)).value;
    final feedback = evaluateDayFeedback(
      eatenKcal: summary.totalKcal,
      targetKcal: goal.caloriesKcal,
      maintenanceKcal: maintenanceKcal,
      sex: profile?.sex,
      isToday: isToday,
      currentHour: now.hour,
      mealCount: summary.entries.length,
    );
    final goals = dailyGoals(
      summary: summary,
      goal: goal,
      sex: profile?.sex,
      // With no word on the workouts, "not done" would be a guess.
      planDay: workouts == null
          ? null
          : ref.watch(trainingPlanProvider)?.dayOf(day.weekday),
      trained: workouts?.any((session) => session.day == day) ?? false,
    );
    final nextMealPlan = isToday && advises
        ? _planNextMeal(
            ref,
            day: day,
            hour: now.hour,
            summary: summary,
            goal: goal,
            diet: profile?.dietType,
          )
        : null;
    final undo = undoBar(context);
    final log = ref.read(logRepositoryProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(11, 16, 11, 0),
          child: CaloriesStage(
            summary: summary,
            goal: goal,
            // A day that needs a second look says so calmly (PRD D4).
            note: advises && feedback.isAmber ? feedback.message : null,
            says: !advises
                ? 'Let me look again!'
                : buddyLine(
                    who: ref.watch(whoProvider),
                    goals: goals,
                    feedback: feedback,
                    isToday: isToday,
                    hour: now.hour,
                    meals: summary.entries.length,
                    left:
                        ref.watch(streakDiaryProvider).value?.missing(day) ??
                        const [],
                  ),
            onLog: () => openMealLogger(
              context,
              LogMealArgs(day: day, meal: defaultMealForHour(now.hour)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: staggered(gap: 22, [
              GoalsRow(goals: goals, isToday: isToday),
              Column(
                children: [
                  _Pair(
                    height: 196,
                    left: WaterTile(
                      ml: summary.waterMl,
                      goalMl: goal.waterMl,
                      onAdd: (from) async {
                        StageHand.feed(context, from: from, drop: true);
                        undo(await log.addWater(day: day));
                      },
                      onOpen: () => showWaterSheet(
                        context,
                        ref,
                        day: day,
                        samples: summary.waterSamples,
                        goalMl: goal.waterMl,
                        onUndo: undo,
                      ),
                    ),
                    right: _StepsTile(
                      steps: summary.steps,
                      goal: goal.steps,
                      by: summary.stepsBy,
                      counting:
                          ref.watch(stepStatusProvider).value?.counting ??
                          false,
                      onTap: () => showStepsSheet(
                        context,
                        ref,
                        day: day,
                        summary: summary,
                        goal: goal.steps,
                        onUndo: undo,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _Pair(
                    height: 168,
                    left: _ProteinTile(
                      eatenG: summary.totalProteinG,
                      targetG: goal.proteinG,
                    ),
                    right: _WeightTile(
                      today: summary.weightLog,
                      trend: ref.watch(weighInsProvider),
                      startKg: goal.basisWeightKg,
                      onTap: () => showWeightSheet(
                        context,
                        ref,
                        day: day,
                        existing: summary.weightLog,
                        startKg: goal.basisWeightKg,
                        onUndo: undo,
                      ),
                    ),
                  ),
                ],
              ),
              if (nextMealPlan != null)
                NextMealCard(plan: nextMealPlan, day: day),
              _SevenDayRow(average: ref.watch(sevenDayAverageProvider(day))),
            ]),
          ),
        ),
      ],
    );
  }
}

/// Keep the compact icon on small phones at normal text size. With larger
/// letters, give the whole word a line of its own when it needs one.
class _DayControls extends StatelessWidget {
  const _DayControls({required this.isToday});

  final bool isToday;

  @override
  Widget build(BuildContext context) {
    void open() => context.push(Routes.targets);
    final day = DaySwitch(isToday: isToday);
    final targets = AuraChip('Targets', icon: AuraIcons.sliders, onTap: open);
    final scaler = MediaQuery.textScalerOf(context);
    if (scaler.scale(14.5) > 14.5) {
      return Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [day, targets],
      );
    }

    final painter = TextPainter(
      text: TextSpan(
        text: 'Targets',
        style: AuraType.body(14.5, weight: FontWeight.w600),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // The icon, and the space either side.
    final needs = painter.width + 62;
    painter.dispose();
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        day,
        const SizedBox(width: 8),
        Flexible(
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth < needs
                ? RoundKey(AuraIcons.sliders, label: 'Targets', onPressed: open)
                : targets,
          ),
        ),
      ],
    );
  }
}

/// Meals for the next meal not logged yet today, or null once dinner's
/// in, or there's too little left for one.
NextMealPlan? _planNextMeal(
  WidgetRef ref, {
  required DateTime day,
  required int hour,
  required DaySummary summary,
  required DayTargets goal,
  required DietType? diet,
}) {
  final logged = {for (final entry in summary.entries) entry.meal};
  final meal = nextMeal(current: defaultMealForHour(hour), logged: logged);
  if (meal == null) return null;
  final foods = ref.watch(foodsByIdProvider).value;
  if (foods == null) return null;
  return suggestMeals(
    meal: meal,
    day: day,
    foods: foods,
    diet: diet,
    logged: logged,
    eatenKcal: summary.totalKcal,
    targetKcal: goal.caloriesKcal,
    eatenProteinG: summary.totalProteinG,
    targetProteinG: goal.proteinG,
    today: {for (final entry in summary.entries) ?entry.foodId},
    usual: {...?ref.watch(usualFoodsProvider(meal)).value},
    lastPortions: ref.watch(lastPortionsProvider).value ?? const {},
  );
}

/// The streak, on a chip that opens the road to day 60. Its flame lights
/// once today counts, and whoever's here jumps for it.
class _StreakChip extends ConsumerWidget {
  const _StreakChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = ref.watch(streakDiaryProvider).hasValue;
    final days = ref.watch(streakProvider);
    final lit = ref.watch(todayCountsProvider) ?? false;
    ref.listen(todayCountsProvider, (before, now) {
      // Only here, and only as it happens: Progress has its own.
      if (before != false || now != true) return;
      if (!TickerMode.valuesOf(context).enabled) return;
      HapticFeedback.mediumImpact().ignore();
      StageHand.cheer();
    });
    void open() => context.go(Routes.progress);
    return Pressable(
      child: Semantics(
        // Its own stop for a screen reader, not the end of the title.
        container: true,
        button: true,
        label: known
            ? '$days-day streak, '
                  '${lit ? 'today counts' : 'today doesn’t count yet'}'
            : 'Your streak, not known just now',
        onTap: open,
        excludeSemantics: true,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Ink(
                decoration: const ShapeDecoration(
                  color: AuraColors.ice,
                  shape: StadiumBorder(),
                ),
                padding: const EdgeInsets.fromLTRB(10, 11, 14, 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: motionOff(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 420),
                      reverseDuration: Duration.zero,
                      switchInCurve: AuraCurves.spring,
                      transitionBuilder: (child, t) =>
                          ScaleTransition(scale: t, child: child),
                      child: AuraIcon(
                        lit ? AuraIcons.flameLit : AuraIcons.flame,
                        key: ValueKey(lit),
                        size: 22,
                        color: lit ? AuraColors.volt : AuraColors.hint,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      known ? '$days' : '–',
                      style: AuraType.tall(
                        22,
                        color: lit ? AuraColors.volt : AuraColors.soft,
                        height: 1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The calories left, as big as they fit, with Josh on the bar under them.
/// He walks along it as you eat.
class CaloriesStage extends ConsumerWidget {
  const CaloriesStage({
    super.key,
    required this.summary,
    required this.goal,
    required this.note,
    required this.says,
    required this.onLog,
  });

  final DaySummary summary;
  final DayTargets goal;
  final String? note;
  final String says;
  final VoidCallback onLog;

  static const _inset = 22.0;
  static const _standHeight = 148.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eaten = summary.totalKcal.round();
    final target = goal.caloriesKcal;
    final left = target - eaten;
    final over = left < 0;
    final progress = target > 0 ? summary.totalKcal / target : 0.0;

    return AuraCard(
      radius: 36,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) {
          final w = (box.maxWidth + 22) / 412;
          final numbers = 172 * w;
          return Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(_inset, 0, _inset, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: numbers + _standHeight),
                    Track(value: progress, over: over),
                    const SizedBox(height: 7),
                    _Ends(eaten: eaten, target: target),
                    if (note != null) ...[
                      const SizedBox(height: 10),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          note!,
                          style: AuraType.body(
                            14.5,
                            height: 1.35,
                            color: AuraColors.ink,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Macro('Protein', summary.totalProteinG, goal.proteinG),
                        const SizedBox(width: 12),
                        _Macro('Carbs', summary.totalCarbsG, goal.carbsG),
                        const SizedBox(width: 12),
                        _Macro('Fat', summary.totalFatG, goal.fatG),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AuraKey('Log food', icon: AuraIcons.plus, onPressed: onLog),
                  ],
                ),
              ),
              Positioned(
                left: _inset,
                top: 21,
                child: Semantics(
                  label:
                      '${formatWhole(eaten)} of ${formatWhole(target)} '
                      'kilocalories eaten, ${formatWhole(left.abs())} '
                      '${over ? 'over' : 'left'}',
                  excludeSemantics: true,
                  child: FitCountUp(
                    value: left.abs().toDouble(),
                    format: (v) => formatWhole(v.round()),
                    // Up to "kcal left".
                    width: box.maxWidth - _inset * 2 - 74,
                    max: 208 * w,
                    color: AuraColors.volt,
                  ),
                ),
              ),
              Positioned(
                right: 12,
                top: 23,
                width: 70,
                child: ExcludeSemantics(
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.1,
                    child: Text(
                      over ? 'kcal\nover' : 'kcal\nleft',
                      style: AuraType.wide(15.5, height: 1.25),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _inset,
                right: _inset,
                top: numbers,
                height: _standHeight,
                child: BuddyHost(
                  who: ref.watch(whoProvider),
                  stage: StandStage.new,
                  at: progress.clamp(0.02, 1.0),
                  says: says,
                  bubbleColor: AuraColors.white,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Ends extends StatelessWidget {
  const _Ends({required this.eaten, required this.target});

  final int eaten;
  final int target;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: CountUp(
          value: eaten.toDouble(),
          fromZero: false,
          format: (v) => '${formatWhole(v.round())} eaten',
          style: AuraType.body(
            14,
            weight: FontWeight.w600,
            height: 1.32,
            color: AuraColors.ink,
          ),
        ),
      ),
      Text(
        '${formatWhole(target)} goal',
        style: AuraType.body(14, height: 1.32, color: AuraColors.soft),
      ),
    ],
  );
}

class _Macro extends StatelessWidget {
  const _Macro(this.name, this.eatenG, this.targetG);

  final String name;
  final double eatenG;
  final int targetG;

  @override
  Widget build(BuildContext context) {
    final soft = AuraType.body(14, height: 1.3, color: AuraColors.soft);
    return Expanded(
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(name, style: soft),
            ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  CountUp(
                    value: eatenG,
                    fromZero: false,
                    format: (v) => formatWhole(v.round()),
                    style: AuraType.tall(21, color: AuraColors.ink, height: 1),
                  ),
                  Text(' / $targetG g', style: soft),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Track(value: targetG > 0 ? eatenG / targetG : 0, height: 6),
          ],
        ),
      ),
    );
  }
}

/// The day's goals in a row of rings, ticked off as they're met.
class GoalsRow extends StatelessWidget {
  const GoalsRow({super.key, required this.goals, required this.isToday});

  final List<DailyGoal> goals;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final done = goals.where((g) => g.done).length;
    return Column(
      children: [
        SectionHead(
          isToday ? 'Today’s goals' : 'That day’s goals',
          trailing: Text('$done of ${goals.length}'),
        ),
        const SizedBox(height: 15),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final goal in goals)
              Expanded(
                child: Semantics(
                  label:
                      '${goal.title}, ${goal.detail}, '
                      '${goal.done ? 'done' : 'not done yet'}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      GoalRing(
                        icon: goal.kind.icon,
                        value: goal.progress,
                        done: goal.done,
                      ),
                      const SizedBox(height: 5),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          goal.shortName,
                          maxLines: 1,
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

extension GoalLook on GoalKind {
  AuraIcons get icon => switch (this) {
    GoalKind.calories => AuraIcons.flame,
    GoalKind.protein => AuraIcons.egg,
    GoalKind.water => AuraIcons.drop,
    GoalKind.steps => AuraIcons.shoe,
    GoalKind.training => AuraIcons.dumbbell,
  };
}

extension on DailyGoal {
  String get shortName => switch (kind) {
    GoalKind.calories => 'Calories',
    GoalKind.training when title != 'Workout' => 'Rest',
    _ => title,
  };
}

bool _stackTiles(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(16) > 16 * 1.3;

// Tiles in a pair are as tall as each other. Stacked, a small gap is enough.
Widget _tileGap(BuildContext context, {int flex = 1}) =>
    _stackTiles(context) ? const SizedBox(height: 12) : Spacer(flex: flex);

/// Two tiles side by side, or one above the other with larger text.
class _Pair extends StatelessWidget {
  const _Pair({required this.height, required this.left, required this.right});

  final double height;
  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    if (_stackTiles(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [left, const SizedBox(height: 12), right],
      );
    }
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: height * math.max(1, 1 + (scale - 1) * 0.75),
      ),
      // Taller when the words in one of them need another line.
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: left),
            const SizedBox(width: 12),
            Expanded(child: right),
          ],
        ),
      ),
    );
  }
}

class _TileHead extends StatelessWidget {
  const _TileHead(this.title, {this.icon, this.iconLast = false, this.color});

  final String title;
  final AuraIcons? icon;
  final bool iconLast;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final mark = icon == null
        ? null
        : AuraIcon(icon!, size: 20, color: color ?? AuraColors.volt);
    return Row(
      children: [
        if (mark != null && !iconLast) ...[mark, const SizedBox(width: 6)],
        Expanded(
          child: Text(
            title,
            style: AuraType.body(
              14.5,
              weight: FontWeight.w600,
              height: 1.38,
              color: color ?? AuraColors.ink,
            ),
          ),
        ),
        if (mark != null && iconLast) mark,
      ],
    );
  }
}

/// Water, as a tile that fills. Tap it for other sizes.
class WaterTile extends StatelessWidget {
  const WaterTile({
    super.key,
    required this.ml,
    required this.goalMl,
    required this.onAdd,
    required this.onOpen,
  });

  final int ml;
  final int goalMl;

  /// Adds a glass; given where the button is, for the drop that flies.
  final ValueChanged<Rect?> onAdd;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final share = goalMl > 0 ? (ml / goalMl).clamp(0.0, 1.0) : 0.0;
    // Even a little water is easy to see, and a full tile means all of it.
    final level = share >= 1
        ? 1.0
        : share <= 0
        ? 0.0
        : 0.75 * math.pow(share, 0.17).toDouble();
    Widget words(Color big, Color small, Color head) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TileHead('Water', icon: AuraIcons.drop, color: head),
          _tileGap(context),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                CountUp(
                  value: ml.toDouble(),
                  fromZero: false,
                  format: (v) => formatDecimal(v.round() / 1000),
                  style: AuraType.tall(54, color: big),
                ),
                Text(' L', style: AuraType.body(16, height: 1, color: small)),
              ],
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'of ${formatLitres(goalMl)}',
            style: AuraType.body(14, height: 1.3, color: small),
          ),
          const SizedBox(height: 62),
        ],
      ),
    );

    return AuraCard(
      padding: EdgeInsets.zero,
      onTap: onOpen,
      label: 'Water, ${formatLitres(ml)} of ${formatLitres(goalMl)}',
      child: Stack(
        fit: _stackTiles(context) ? StackFit.passthrough : StackFit.expand,
        children: [
          words(AuraColors.volt, AuraColors.soft, AuraColors.ink),
          ExcludeSemantics(
            child: FilledWater(
              level: level,
              child: words(
                AuraColors.white,
                AuraColors.onVolt,
                AuraColors.white,
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Builder(
              builder: (context) => AuraKey(
                '250 ml',
                icon: AuraIcons.plus,
                tone: KeyTone.white,
                small: true,
                fill: true,
                onPressed: () {
                  HapticFeedback.lightImpact().ignore();
                  onAdd(StageHand.rectOf(context));
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Shows [child] in water up to [level]. The surface ripples when the level
/// changes, then calms down.
class FilledWater extends StatefulWidget {
  const FilledWater({super.key, required this.level, required this.child});

  final double level;
  final Widget child;

  @override
  State<FilledWater> createState() => _FilledWaterState();
}

class _FilledWaterState extends State<FilledWater>
    with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
    value: 1,
  );
  late double _from = widget.level;

  @override
  void didUpdateWidget(FilledWater old) {
    super.didUpdateWidget(old);
    if (old.level == widget.level) return;
    _from = _level(old.level);
    motionOff(context) ? _t.value = 1 : _t.forward(from: 0);
  }

  double _level(double to) {
    // Rises in the first third, a little past and back.
    final t = (_t.value * 2.9).clamp(0.0, 1.0);
    return _from + (to - _from) * AuraCurves.spring.transform(t);
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, child) => ClipPath(
      clipper: _WaterClip(
        level: _level(widget.level),
        wave: _t.value * 2.4,
        height: 2 + 5 * math.pow(1 - _t.value, 1.4).toDouble(),
      ),
      child: child,
    ),
    child: ColoredBox(color: AuraColors.volt, child: widget.child),
  );
}

class _WaterClip extends CustomClipper<Path> {
  const _WaterClip({
    required this.level,
    required this.wave,
    required this.height,
  });

  final double level;
  final double wave;
  final double height;

  @override
  Path getClip(Size size) {
    if (level <= 0) return Path();
    if (level >= 1) return Path()..addRect(Offset.zero & size);
    final top = size.height * (1 - level);
    final path = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width + 6; x += 6) {
      final y = math.sin((x / 90 + wave) * math.pi) * height;
      path.lineTo(x, top + y);
    }
    return path
      ..lineTo(size.width + 6, size.height)
      ..close();
  }

  @override
  bool shouldReclip(_WaterClip old) =>
      old.level != level || old.wave != wave || old.height != height;
}

class _StepsTile extends StatelessWidget {
  const _StepsTile({
    required this.steps,
    required this.goal,
    required this.by,
    required this.counting,
    required this.onTap,
  });

  final int steps;
  final int goal;
  final StepsBy by;

  /// Whether the phone counts them.
  final bool counting;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AuraCard(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _TileHead('Steps', icon: AuraIcons.shoe),
        _tileGap(context, flex: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: CountUp(
            value: steps.toDouble(),
            fromZero: false,
            format: (v) => formatWhole(v.round()),
            style: AuraType.tall(54, color: AuraColors.ink),
            maxLines: 1,
            softWrap: false,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'of ${formatWhole(goal)}',
          style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
        ),
        const SizedBox(height: 8),
        Track(value: goal > 0 ? steps / goal : 0, height: 10),
        _tileGap(context, flex: 2),
        Text(
          !counting
              ? 'Tap to add yours'
              : switch (by) {
                  StepsBy.hand => 'Set by you',
                  StepsBy.removed => 'Removed by you',
                  _ => 'From your phone',
                },
          style: AuraType.body(12.5, height: 1.3, color: AuraColors.soft),
        ),
      ],
    ),
  );
}

/// The protein still to eat, on blue. A tap in the hand and a cheer from
/// Josh the moment it's all in.
class _ProteinTile extends StatefulWidget {
  const _ProteinTile({required this.eatenG, required this.targetG});

  final double eatenG;
  final int targetG;

  bool get reached => targetG > 0 && eatenG.round() >= targetG;

  @override
  State<_ProteinTile> createState() => _ProteinTileState();
}

class _ProteinTileState extends State<_ProteinTile> {
  @override
  void didUpdateWidget(_ProteinTile old) {
    super.didUpdateWidget(old);
    if (!old.reached && widget.reached && old.targetG == widget.targetG) {
      HapticFeedback.mediumImpact().ignore();
      StageHand.cheer();
    }
  }

  @override
  Widget build(BuildContext context) {
    final eaten = widget.eatenG.round();
    final target = widget.targetG;
    return AuraCard(
      color: AuraColors.volt,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 15),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TileHead(
              widget.reached ? 'Protein, all in' : 'Protein to go',
              icon: widget.reached ? AuraIcons.check : null,
              iconLast: true,
              color: AuraColors.white,
            ),
            _tileGap(context),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  CountUp(
                    value: widget.reached
                        ? eaten.toDouble()
                        : (target - eaten).toDouble(),
                    fromZero: false,
                    format: (v) => formatWhole(v.round()),
                    style: AuraType.tall(54, color: AuraColors.white),
                  ),
                  Text(
                    ' g',
                    style: AuraType.body(
                      16,
                      height: 1,
                      color: AuraColors.onVolt,
                    ),
                  ),
                ],
              ),
            ),
            _tileGap(context),
            Track(
              value: target > 0 ? widget.eatenG / target : 0,
              height: 10,
              onVolt: true,
            ),
            const SizedBox(height: 8),
            Text(
              '${formatWhole(eaten)} of $target g eaten',
              style: AuraType.body(14, height: 1.3, color: AuraColors.onVolt),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeightTile extends StatelessWidget {
  const _WeightTile({
    required this.today,
    required this.trend,
    required this.startKg,
    required this.onTap,
  });

  final WeightLogRow? today;

  /// The last weeks' weigh-ins, oldest first.
  final AsyncValue<List<WeightLogRow>> trend;
  final double startKg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final trend = this.trend.value ?? const <WeightLogRow>[];
    // The plan's weight stands in for one that was never logged, not for one
    // that couldn't be read.
    final unknown = today == null && !this.trend.hasValue;
    final last = today ?? trend.lastOrNull;
    final line = switch ((today, last)) {
      _ when unknown =>
        this.trend.hasError ? 'Couldn’t be read. Tap to weigh in' : '',
      (null, null) => 'Tap to weigh in',
      (null, final last?) => 'On ${formatDayMonth(last.day)}. Tap to weigh in',
      _ when trend.length > 1 => weightChangeLine(trend),
      _ => 'Your first weigh-in',
    };
    return AuraCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _TileHead('Weight', icon: AuraIcons.scale, iconLast: true),
          _tileGap(context),
          BigNumber(
            unknown ? '–' : (last?.weightKg ?? startKg).toStringAsFixed(1),
            unit: 'kg',
            color: AuraColors.ink,
          ),
          _tileGap(context),
          Text(
            line,
            style: AuraType.body(14, height: 1.3, color: AuraColors.soft),
          ),
        ],
      ),
    );
  }
}

/// The week behind the day (PRD D2): one day never decides anything.
class _SevenDayRow extends StatelessWidget {
  const _SevenDayRow({required this.average});

  final AsyncValue<SevenDayAverage> average;

  @override
  Widget build(BuildContext context) {
    final average = this.average.value;
    if (average == null) {
      return AuraRow(
        minHeight: 48,
        leading: const IconSquare(AuraIcons.bars),
        title: 'Your 7-day average',
        subtitle: this.average.hasError
            ? 'Couldn’t be read just now'
            : 'Adding it up…',
      );
    }
    final days = average.daysLogged;
    return AuraRow(
      minHeight: 48,
      leading: const IconSquare(AuraIcons.bars),
      maxTitleLines: null,
      title: days == 0
          ? 'Your 7-day average'
          : '${formatWhole(average.avgKcal.round())} kcal · '
                '${formatWhole(average.avgProteinG.round())} g protein',
      subtitle: days == 0
          ? 'Log a meal to start it'
          : 'Your 7-day average, from $days '
                '${days == 1 ? 'day' : 'days'} logged',
    );
  }
}

/// What Josh or Jeet says on Today: short, kind, and about what's next.
String buddyLine({
  required Who who,
  required List<DailyGoal> goals,
  required CalmFeedback feedback,
  required bool isToday,
  required int hour,
  required int meals,
  List<StreakNeed> left = const [],
}) {
  final done = goals.where((g) => g.done).length;
  if (!isToday) {
    return done * 2 >= goals.length ? 'Good day, that!' : 'Today’s a new day!';
  }
  if (feedback.isAmber) {
    return feedback.message.contains('over target')
        ? 'It’s okay. We go again!'
        : 'Did we miss a meal?';
  }
  // One thing short of a day that counts, and the evening to do it in.
  if (left.length == 1 && hour >= 17) {
    return 'Just your ${left.single.name} to go!';
  }
  if (done == goals.length) return 'All done today!';
  if (meals == 0) {
    return switch (hour) {
      < 4 => 'Up late? Sleep well!',
      < 12 => 'Morning! Breakfast?',
      < 17 => 'Hungry? Let’s log it!',
      _ => 'What’s for dinner?',
    };
  }
  if (hour >= 22) return 'Good work. Sleep well!';
  // The open goal nearest to done is the next one to go for.
  final open = goals.where((g) => !g.done && g.toGo != null).toList()
    ..sort((a, b) => b.progress.compareTo(a.progress));
  if (open.isEmpty) return 'Keep going!';
  final next = open.first;
  return switch (next.kind) {
    GoalKind.training => 'Workout time!',
    GoalKind.calories => 'Next meal, then!',
    _ => '${next.toGo!.replaceFirst(' of ', ' ')} to go!',
  };
}
