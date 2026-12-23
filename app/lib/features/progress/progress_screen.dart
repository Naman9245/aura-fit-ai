import 'dart:math' as math;

import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/account_sheet.dart';
import 'package:aurafit/features/progress/road.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/progress/weight_trend.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/features/today/health_sheets.dart';
import 'package:aurafit/features/today/today_screen.dart' show GoalLook;
import 'package:aurafit/services/goals.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/sheet.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How it's going: the road to day 60 with Josh on it, a calendar of the
/// days logged, and the weight trend with its 7-day average (PRD D3).
class ProgressScreen extends ConsumerStatefulWidget {
  const ProgressScreen({super.key});

  @override
  ConsumerState<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends ConsumerState<ProgressScreen> {
  /// The first of the month the calendar shows.
  late DateTime _month = _firstOfMonth(clock.now());

  static DateTime _firstOfMonth(DateTime date) =>
      DateTime(date.year, date.month);

  @override
  Widget build(BuildContext context) {
    final today = diaryDay(clock.now());
    final logged = ref.watch(loggedDaysProvider).value ?? const <DateTime>{};
    final profile = ref.watch(profileProvider).value;

    // The calendar starts the day the plan did, or the first day logged if
    // that's earlier (a restored account), so nothing before reads as
    // missed.
    var start = profile == null ? today : diaryDay(profile.createdAt.toLocal());
    for (final day in logged) {
      if (day.isBefore(start)) start = day;
    }
    final firstMonth = _firstOfMonth(start);
    final thisMonth = _firstOfMonth(today);

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: EdgeInsets.only(
          bottom: MediaQuery.paddingOf(context).bottom + 28,
        ),
        children: [
          TabTop(
            small: formatDay(today),
            title: 'PROGRESS',
            actions: const [AccountButton()],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(11, 18, 11, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: staggered(gap: 14, [
                RoadCard(
                  who: ref.watch(whoProvider),
                  streak: streakDays(logged, today),
                  today: today,
                ),
                _MonthCalendar(
                  month: _month,
                  today: today,
                  start: start,
                  logged: logged,
                  onPick: (day) => showDaySheet(context, day),
                  onPrevious: _month.isAfter(firstMonth)
                      ? () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month - 1),
                        )
                      : null,
                  onNext: _month.isBefore(thisMonth)
                      ? () => setState(
                          () =>
                              _month = DateTime(_month.year, _month.month + 1),
                        )
                      : null,
                ),
                const _WeightCard(),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

/// What one day on the calendar shows.
enum _DayKind { logged, today, missed, idle }

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.month,
    required this.today,
    required this.start,
    required this.logged,
    required this.onPick,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final DateTime today;
  final DateTime start;
  final Set<DateTime> logged;

  /// Opens a day that has been, to see its goals.
  final ValueChanged<DateTime> onPick;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  _DayKind _kind(DateTime day) {
    if (logged.contains(day)) return _DayKind.logged;
    if (day == today) return _DayKind.today;
    if (day.isBefore(today) && !day.isBefore(start)) return _DayKind.missed;
    return _DayKind.idle;
  }

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = month.weekday - 1; // The weeks start on Monday.
    final rows = ((lead + daysInMonth) / 7).ceil();
    final previous = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);
    final thisYear = month.year == today.year;

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: SectionHead(
              thisYear
                  ? monthName(month.month)
                  : '${monthName(month.month)} ${month.year}',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RoundKey(
                    AuraIcons.left,
                    label: monthName(previous.month),
                    tone: KeyTone.white,
                    iconSize: 20,
                    onPressed: onPrevious,
                  ),
                  RoundKey(
                    AuraIcons.right,
                    label: monthName(next.month),
                    tone: KeyTone.white,
                    iconSize: 20,
                    onPressed: onNext,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final letter in ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                  Expanded(
                    child: Text(
                      letter,
                      textAlign: TextAlign.center,
                      style: AuraType.body(
                        14,
                        weight: FontWeight.w600,
                        height: 1.3,
                        color: AuraColors.soft,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          for (var row = 0; row < rows; row++)
            Row(
              // A new month's days pop in afresh.
              key: ValueKey((month, row)),
              children: [
                for (var col = 0; col < 7; col++)
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: switch (row * 7 + col - lead + 1) {
                        final n when n >= 1 && n <= daysInMonth => () {
                          final day = DateTime(month.year, month.month, n);
                          return Entrance(
                            index: n,
                            step: const Duration(milliseconds: 14),
                            maxIndex: 31,
                            rise: 8,
                            grow: true,
                            child: _DayCell(
                              day: day,
                              kind: _kind(day),
                              isToday: day == today,
                              onTap: day.isAfter(today)
                                  ? null
                                  : () => onPick(day),
                            ),
                          );
                        }(),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                  ),
              ],
            ),
          const SizedBox(height: 10),
          const _Legend(),
        ],
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.kind,
    required this.isToday,
    required this.onTap,
  });

  final DateTime day;
  final _DayKind kind;
  final bool isToday;

  /// Null for days still to come.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = formatDayMonth(day);
    final label = switch (kind) {
      _DayKind.logged when isToday => '$date, today: logged',
      _DayKind.logged => '$date: logged',
      _DayKind.today => '$date, today: nothing logged yet',
      _DayKind.missed => '$date: no log',
      _DayKind.idle => date,
    };
    final cell = Center(
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: switch (kind) {
            _DayKind.logged => AuraColors.volt,
            _DayKind.today => AuraColors.white,
            _ => null,
          },
          border: switch (kind) {
            _DayKind.today => Border.all(color: AuraColors.volt, width: 3),
            _DayKind.logged when isToday => Border.all(
              color: AuraColors.white,
              width: 3,
              strokeAlign: BorderSide.strokeAlignCenter,
            ),
            _ => null,
          },
        ),
        child: Text(
          '${day.day}',
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.3),
          style: AuraType.body(
            14,
            weight: FontWeight.w600,
            height: 1.2,
            color: switch (kind) {
              _DayKind.logged => AuraColors.white,
              _DayKind.today => AuraColors.ink,
              _DayKind.missed => AuraColors.soft,
              _DayKind.idle => AuraColors.hint,
            },
          ),
        ),
      ),
    );
    // Its own stop for a screen reader, not one long read of the month.
    return Semantics(
      container: true,
      button: onTap != null,
      label: label,
      excludeSemantics: true,
      child: onTap == null
          ? cell
          : Pressable(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: cell,
              ),
            ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    final style = AuraType.body(14, height: 1.3, color: AuraColors.soft);
    Widget item(BoxDecoration mark, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 13, height: 13, decoration: mark),
        const SizedBox(width: 6),
        Text(label, style: style),
      ],
    );
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Wrap(
            spacing: 16,
            runSpacing: 6,
            children: [
              item(
                const BoxDecoration(
                  color: AuraColors.volt,
                  shape: BoxShape.circle,
                ),
                'Logged',
              ),
              item(
                BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AuraColors.volt, width: 3),
                ),
                'Today',
              ),
              Text('No log, no guilt', style: style),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeightCard extends ConsumerWidget {
  const _WeightCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final weighIns = ref.watch(weighInsProvider).value ?? const [];
    final today = diaryDay(clock.now());
    final todays = ref.watch(daySummaryProvider(today)).value?.weightLog;
    final basis = ref.watch(explainedGoalProvider).value?.goal.basisWeightKg;
    final soft = AuraType.body(14, height: 1.35, color: AuraColors.soft);

    void logWeight() => showWeightSheet(
      context,
      ref,
      day: today,
      existing: todays,
      startKg: weighIns.isEmpty ? (basis ?? 60) : weighIns.last.weightKg,
      onUndo: (action) => showUndo(context, action),
    );

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Weight, last 12 weeks',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 10),
          if (weighIns.isEmpty)
            Text(
              'Weigh in once a week, at the same time of day, and your trend '
              'grows here.',
              style: AuraType.body(16, color: AuraColors.soft),
            )
          else ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                BigNumber(
                  weighIns.last.weightKg.toStringAsFixed(1),
                  unit: 'kg',
                  color: AuraColors.ink,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    weightChangeLine(weighIns),
                    textAlign: TextAlign.end,
                    style: AuraType.body(
                      14.5,
                      weight: FontWeight.w600,
                      height: 1.3,
                      color: AuraColors.volt,
                    ),
                  ),
                ),
              ],
            ),
            if (weighIns.length >= 2) ...[
              const SizedBox(height: 14),
              _WeightChart(weighIns: weighIns, end: today),
              const SizedBox(height: 6),
              Row(
                children: [
                  Text(formatDayMonth(weighIns.first.day), style: soft),
                  const Spacer(),
                  Text(formatDayMonth(today), style: soft),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'The line is your 7-day average. The dots are your weigh-ins.',
                style: soft,
              ),
            ],
          ],
          const SizedBox(height: 14),
          AuraKey('Log weight', onPressed: logWeight),
        ],
      ),
    );
  }
}

class _WeightChart extends StatelessWidget {
  const _WeightChart({required this.weighIns, required this.end});

  final List<WeightLogRow> weighIns;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final kg = [for (final row in weighIns) row.weightKg];
    final low = kg.reduce(math.min);
    final high = kg.reduce(math.max);
    final summary =
        'Weight trend: lowest ${formatDecimal(low, places: 1)} kg, '
        'highest ${formatDecimal(high, places: 1)} kg, latest '
        '${formatDecimal(kg.last, places: 1)} kg.';
    return Semantics(
      container: true,
      label: summary,
      child: SizedBox(
        height: 140,
        width: double.infinity,
        child: FillUp(
          value: 1,
          builder: (context, drawn, _) => CustomPaint(
            painter: _WeightChartPainter(
              days: [for (final row in weighIns) row.day],
              kg: kg,
              average: sevenDayAverages(weighIns),
              end: end,
              drawn: drawn,
            ),
          ),
        ),
      ),
    );
  }
}

class _WeightChartPainter extends CustomPainter {
  _WeightChartPainter({
    required this.days,
    required this.kg,
    required this.average,
    required this.end,
    this.drawn = 1,
  });

  final List<DateTime> days;
  final List<double> kg;
  final List<double> average;
  final DateTime end;

  /// How much of the line is drawn yet, from 0 to 1.
  final double drawn;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 9.0;
    final first = days.first;
    final span = math.max(1, end.difference(first).inDays);
    var low = [...kg, ...average].reduce(math.min);
    var high = [...kg, ...average].reduce(math.max);
    // Half a kilo either side at least, so small changes don't look huge.
    final mid = (low + high) / 2;
    low = math.min(low, mid - 0.5);
    high = math.max(high, mid + 0.5);

    Offset at(DateTime day, double value) => Offset(
      pad + (size.width - 2 * pad) * day.difference(first).inDays / span,
      pad + (size.height - 2 * pad) * (high - value) / (high - low),
    );

    final grid = Paint()
      ..color = AuraColors.mist
      ..strokeWidth = 1.5;
    for (var i = 0; i <= 2; i++) {
      final y = pad + (size.height - 2 * pad) * i / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Dots appear as the line reaches them, left to right.
    final reached = pad + (size.width - 2 * pad) * drawn;
    final dot = Paint()..color = const Color(0xFF9DAEFF);
    for (var i = 0; i < days.length; i++) {
      final point = at(days[i], kg[i]);
      if (point.dx <= reached + 0.5) canvas.drawCircle(point, 3.5, dot);
    }

    final line = Path();
    for (var i = 0; i < days.length; i++) {
      final point = at(days[i], average[i]);
      i == 0
          ? line.moveTo(point.dx, point.dy)
          : line.lineTo(point.dx, point.dy);
    }
    final pen = Paint()
      ..color = AuraColors.volt
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    if (drawn < 1) {
      canvas.clipRect(Rect.fromLTRB(0, 0, reached + 2, size.height));
    }
    canvas
      ..drawPath(line, pen)
      ..restore();
    if (drawn >= 1) {
      final last = at(days.last, average.last);
      canvas
        ..drawCircle(last, 8.5, Paint()..color = AuraColors.ice)
        ..drawCircle(last, 6, Paint()..color = AuraColors.volt);
    }
  }

  @override
  bool shouldRepaint(_WeightChartPainter old) =>
      old.kg != kg || old.days != days || old.end != end || old.drawn != drawn;
}

/// A day that has been: how it went, over its goals.
Future<void> showDaySheet(BuildContext context, DateTime day) =>
    showAuraSheet<void>(
      context,
      says: day == diaryDay(clock.now()) ? 'So far, so good!' : 'I remember!',
      builder: (context) => _DaySheet(day: day),
    );

class _DaySheet extends ConsumerWidget {
  const _DaySheet({required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = diaryDay(clock.now());
    final isToday = day == today;
    final summary = ref.watch(daySummaryProvider(day)).value;
    final goal = ref.watch(explainedGoalProvider).value?.goal;
    final trained =
        ref
            .watch(weekWorkoutsProvider(day))
            .value
            ?.any((session) => session.day == day) ??
        false;
    final goals = summary == null || goal == null
        ? const <DailyGoal>[]
        : dailyGoals(
            summary: summary,
            goal: goal,
            sex: ref.watch(profileProvider).value?.sex,
            planDay: ref.watch(trainingPlanProvider)?.dayOf(day.weekday),
            trained: trained,
          );
    final nothing =
        summary != null &&
        summary.entries.isEmpty &&
        summary.waterMl == 0 &&
        summary.steps == 0 &&
        !trained;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHead(isToday ? 'Today' : formatDay(day)),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            nothing
                ? 'Nothing logged this day. No guilt: every day is a fresh '
                      'start.'
                : goalsLine(
                    goals,
                    isToday: isToday,
                    buddy: ref.watch(whoProvider).label,
                  ),
            style: AuraType.body(16, color: AuraColors.soft),
          ),
        ),
        if (!nothing && goals.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final goal in goals) _GoalLine(goal: goal),
        ],
      ],
    );
  }
}

/// One goal: a ring filling up, or a tick once it's done.
class _GoalLine extends StatelessWidget {
  const _GoalLine({required this.goal});

  final DailyGoal goal;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          GoalRing(
            icon: goal.kind.icon,
            value: goal.progress,
            done: goal.done,
            size: 42,
          ),
          const SizedBox(width: 14),
          Expanded(
            flex: 5,
            child: Text(
              goal.title,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 5,
            child: Text(
              goal.detail,
              textAlign: TextAlign.end,
              style: AuraType.body(15, height: 1.3, color: AuraColors.soft),
            ),
          ),
          Semantics(label: goal.done ? 'done' : 'not done yet'),
        ],
      ),
    ),
  );
}
