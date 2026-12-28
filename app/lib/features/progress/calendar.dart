import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/services/streak.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

/// What one day on the calendar shows.
enum _DayKind {
  /// Water, steps and weight are all in.
  counts,

  /// Something's logged, but not all three.
  some,

  /// Today, until it counts.
  today,
  missed,
  idle,
}

/// A month of days. The ones that count are blue, and days in a row are
/// joined into one bar: that bar is a streak.
class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.today,
    required this.start,
    required this.diary,
    required this.logged,
    required this.onPick,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final DateTime today;
  final DateTime start;
  final StreakDiary diary;

  /// The days with a meal or a workout.
  final Set<DateTime> logged;

  /// Opens a day that has been, to see its goals.
  final ValueChanged<DateTime> onPick;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  static const _rowHeight = 48.0;
  static const _dot = 38.0;

  bool _counts(DateTime day) => !day.isAfter(today) && diary.counts(day);

  _DayKind _kind(DateTime day) {
    if (day.isAfter(today)) return _DayKind.idle;
    if (diary.counts(day)) return _DayKind.counts;
    if (day == today) return _DayKind.today;
    if (logged.contains(day) || diary.byHand(day)) return _DayKind.some;
    return day.isBefore(start) ? _DayKind.idle : _DayKind.missed;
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
          _StreakBars(
            // A new month's days pop in afresh, and its bars with them.
            key: ValueKey(month),
            lead: lead,
            counts: [
              for (var n = 0; n <= daysInMonth + 1; n++)
                _counts(DateTime(month.year, month.month, n)),
            ],
            today: month.year == today.year && month.month == today.month
                ? today.day
                : null,
            child: Column(
              children: [
                for (var row = 0; row < rows; row++)
                  Row(
                    children: [
                      for (var col = 0; col < 7; col++)
                        Expanded(
                          child: SizedBox(
                            height: _rowHeight,
                            child: switch (row * 7 + col - lead + 1) {
                              final n when n >= 1 && n <= daysInMonth => _day(
                                DateTime(month.year, month.month, n),
                              ),
                              _ => const SizedBox.shrink(),
                            },
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          const _Legend(),
        ],
      ),
    );
  }

  Widget _day(DateTime day) => Entrance(
    index: day.day,
    step: _StreakBars.step,
    maxIndex: 31,
    rise: 0,
    grow: true,
    child: _DayCell(
      day: day,
      kind: _kind(day),
      isToday: day == today,
      missing: diary.missing(day),
      onTap: day.isAfter(today) ? null : () => onPick(day),
    ),
  );
}

/// The bars behind the days, joining the ones in a row. They run through the
/// month as its days pop in, and grow on to today when it comes to count.
class _StreakBars extends StatelessWidget {
  const _StreakBars({
    super.key,
    required this.lead,
    required this.counts,
    required this.today,
    required this.child,
  });

  /// The empty places before the 1st.
  final int lead;

  /// Whether each day counts, by its number: from 0, the last day of the
  /// month before, to the first of the one after.
  final List<bool> counts;

  /// Today's number, in this month.
  final int? today;
  final Widget child;

  /// How long after each day the next one pops in.
  static const step = Duration(milliseconds: 14);

  @override
  Widget build(BuildContext context) {
    CustomPaint paint(double reached, double joined, Widget? child) =>
        CustomPaint(
          painter: _BarsPainter(
            lead: lead,
            counts: counts,
            today: today,
            reached: reached,
            joined: joined,
          ),
          child: child,
        );
    if (motionOff(context)) return paint(double.infinity, 1, child);
    final now = today;
    final last = counts.length.toDouble();
    return TweenAnimationBuilder<double>(
      // It sets off a moment after the days do, or it would be ahead of
      // them.
      tween: Tween(begin: -10, end: last),
      duration: step * (last + 10),
      builder: (context, reached, child) => TweenAnimationBuilder<double>(
        tween: Tween(end: now != null && counts[now] ? 1 : 0),
        duration: const Duration(milliseconds: 420),
        curve: AuraCurves.out,
        builder: (context, joined, child) => paint(reached, joined, child),
        child: child,
      ),
      child: child,
    );
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.lead,
    required this.counts,
    required this.today,
    required this.reached,
    required this.joined,
  });

  final int lead;
  final List<bool> counts;
  final int? today;

  /// The day the bars have got to.
  final double reached;

  /// How much of the way from yesterday to today is joined.
  final double joined;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = AuraColors.volt;
    final cell = size.width / 7;
    const r = MonthCalendar._dot / 2;
    final last = counts.length - 2;
    for (var from = 1; from <= last; from++) {
      if (!counts[from]) continue;
      final row = (from + lead - 1) ~/ 7;
      // To the end of the streak, or of the week.
      var to = from;
      while (to < last && counts[to + 1] && (to + lead) ~/ 7 == row) {
        to++;
      }
      double middle(num day) =>
          ((from + lead - 1) % 7 + day - from + 0.5) * cell;
      final y = (row + 0.5) * MonthCalendar._rowHeight;
      // One that goes on in another week or month runs on to the edge.
      final open = counts[from - 1];
      final goesOn = to != today && counts[to + 1];
      final end = to == today && to > from ? to - 1 + joined : to.toDouble();
      final got = reached.clamp(from.toDouble(), end);
      if (reached >= from && (to > from || open || goesOn)) {
        final done = got >= to;
        canvas.drawRRect(
          RRect.fromLTRBAndCorners(
            open ? middle(from) - cell / 2 : middle(from) - r,
            y - r,
            done && goesOn ? middle(to) + cell / 2 : middle(got) + r,
            y + r,
            topLeft: Radius.circular(open ? 6 : r),
            bottomLeft: Radius.circular(open ? 6 : r),
            topRight: Radius.circular(done && goesOn ? 6 : r),
            bottomRight: Radius.circular(done && goesOn ? 6 : r),
          ),
          paint,
        );
      }
      from = to;
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.reached != reached ||
      old.joined != joined ||
      old.today != today ||
      old.lead != lead ||
      !_same(old.counts, counts);

  static bool _same(List<bool> a, List<bool> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.kind,
    required this.isToday,
    required this.missing,
    required this.onTap,
  });

  final DateTime day;
  final _DayKind kind;
  final bool isToday;
  final List<StreakNeed> missing;

  /// Null for days still to come.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final date = formatDayMonth(day);
    final label = switch (kind) {
      _DayKind.counts when isToday => '$date, today: counts for your streak',
      _DayKind.counts => '$date: counts for your streak',
      _DayKind.today => '$date, today: ${needsInWords(missing)} still to log',
      _DayKind.some => '$date: ${needsInWords(missing)} missing',
      _DayKind.missed => '$date: no log',
      _DayKind.idle => date,
    };
    final cell = Center(
      child: AnimatedContainer(
        duration: motionOff(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
        width: MonthCalendar._dot,
        height: MonthCalendar._dot,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: switch (kind) {
            _DayKind.counts => AuraColors.volt,
            _DayKind.today => AuraColors.white,
            _DayKind.some => AuraColors.mist,
            _ => null,
          },
          border: switch (kind) {
            _DayKind.today => Border.all(color: AuraColors.volt, width: 3),
            _DayKind.counts when isToday => Border.all(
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
            weight: onTap == null ? FontWeight.w400 : FontWeight.w600,
            height: 1.2,
            color: switch (kind) {
              _DayKind.counts => AuraColors.white,
              _DayKind.today || _DayKind.some => AuraColors.ink,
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
      onTap: onTap,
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
                'All three logged',
              ),
              item(
                const BoxDecoration(
                  color: AuraColors.mist,
                  shape: BoxShape.circle,
                ),
                'Some logged',
              ),
              item(
                BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AuraColors.volt, width: 3),
                ),
                'Today',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
