import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

const _days = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// The switch for weekend flex, and the week it makes: a little less from
/// Monday to Friday, and all of that on Sunday.
class WeekendFlexCard extends StatelessWidget {
  const WeekendFlexCard({
    super.key,
    required this.history,
    required this.today,
    required this.on,
    required this.cutKcal,
    required this.onChanged,
  });

  final TargetHistory history;
  final DateTime today;
  final bool on;

  /// What comes off each day from Monday to Friday, or would if it were on.
  /// 0 when there's no room above the safe minimum.
  final int cutKcal;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final room = cutKcal > 0;
    final soft = AuraType.body(14, height: 1.35, color: AuraColors.soft);
    final thisWeek = history.weekOf(today);
    // Turned on at the weekend, it starts on Monday: next week shows more.
    final started = thisWeek.any((day) => day.flexKcal != 0);
    final week = started
        ? thisWeek
        : history.weekOf(DateTime(today.year, today.month, today.day + 7));
    // Off already, it still can't be turned on; on, it can be turned off.
    final flip = room || on
        ? () {
            HapticFeedback.selectionClick().ignore();
            onChanged(!on);
          }
        : null;

    return AuraCard(
      padding: const EdgeInsets.fromLTRB(18, 14, 14, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MergeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: flip,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Weekend flex',
                          style: AuraType.body(
                            16,
                            weight: FontWeight.w600,
                            height: 1.3,
                            color: AuraColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          room
                              ? '$cutKcal kcal less a day from Monday to '
                                    'Friday, ${cutKcal * 5} more on Sunday. '
                                    'The week adds up to the same.'
                              : 'You’re already at the safe minimum, so '
                                    'there’s nothing to take off for Sunday.',
                          style: soft,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Switch(
                    value: on,
                    onChanged: flip == null ? null : (_) => flip(),
                    trackColor: flip == null
                        ? const WidgetStatePropertyAll(AuraColors.mist)
                        : null,
                  ),
                ],
              ),
            ),
          ),
          _Opens(
            child: !on || !(room || started)
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14, right: 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FlexWeek(
                          week: [for (final day in week) day.caloriesKcal],
                          today: started ? today.weekday - 1 : null,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          [
                            if (!started)
                              'It starts on Monday.'
                            else
                              ?_thisSunday(week),
                            'Protein and fat stay the same, only carbs '
                                'change.',
                          ].join(' '),
                          style: soft,
                        ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  /// What this Sunday gets, in a [week] when it isn't the usual: "This
  /// Sunday gets 200, for Thursday and Friday. Then it’s 500."
  String? _thisSunday(List<DayTargets> week) {
    final gets = week.last.flexKcal;
    final usual = cutKcal * 5;
    if (gets == usual) return null;
    final days = [
      for (final (i, day) in week.take(5).indexed)
        if (day.flexKcal < 0) i,
    ];
    final inARow = days.last - days.first == days.length - 1;
    final names = [for (final i in days) _days[i]];
    final gave = switch (names.length) {
      1 => names.single,
      > 2 when inARow => '${names.first} to ${names.last}',
      _ => '${names.take(names.length - 1).join(', ')} and ${names.last}',
    };
    return [
      'This Sunday gets $gets, for $gave.',
      if (usual > 0) 'Then it’s $usual.',
    ].join(' ');
  }
}

/// Grows open to fit [child]; with less motion it's just there.
class _Opens extends StatelessWidget {
  const _Opens({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => motionOff(context)
      ? child
      : AnimatedSize(
          duration: const Duration(milliseconds: 380),
          curve: AuraCurves.out,
          alignment: Alignment.topCenter,
          child: child,
        );
}

/// Seven bars from Monday to Sunday, today's in blue. Days in a row with the
/// same target share one number.
class FlexWeek extends StatelessWidget {
  const FlexWeek({super.key, required this.week, required this.today});

  /// The calories of each day, Monday first.
  final List<int> week;

  /// Which of them is today, from 0, or null when it's another week.
  final int? today;

  static const _tallest = 92.0;

  @override
  Widget build(BuildContext context) {
    final most = week.reduce((a, b) => a > b ? a : b);
    final runs = <(int, int)>[];
    for (var i = 0; i < week.length; i++) {
      if (runs.isNotEmpty && week[runs.last.$1] == week[i]) {
        runs.last = (runs.last.$1, i);
      } else {
        runs.add((i, i));
      }
    }
    Widget number(int i) => _Pops(
      index: i,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          formatWhole(week[i]),
          style: AuraType.tall(
            19,
            height: 1,
            color: i == today ? AuraColors.volt : AuraColors.ink,
          ),
        ),
      ),
    );
    final said = [
      for (final (from, to) in runs)
        '${from == to ? _days[from] : '${_days[from]} to ${_days[to]}'} '
            '${formatWhole(week[from])}',
    ];
    return Semantics(
      // Read on its own, not in one breath with the words under it.
      container: true,
      label:
          '${today == null ? 'Next week' : 'This week'}: '
          '${said.join(', ')} kilocalories',
      excludeSemantics: true,
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (from, to) in runs)
                Expanded(
                  flex: to - from + 1,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Over the middle of its days, or over today's bar.
                      if (today case final today?
                          when from <= today && today <= to)
                        Row(
                          children: [
                            for (var i = from; i <= to; i++)
                              Expanded(
                                child: i == today
                                    ? number(i)
                                    : const SizedBox.shrink(),
                              ),
                          ],
                        )
                      else
                        number(from),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = from; i <= to; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                ),
                                child: _Bar(
                                  index: i,
                                  height: _tallest * week[i] / most,
                                  color: i == today
                                      ? AuraColors.volt
                                      : AuraColors.mist,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, day) in _days.indexed)
                Expanded(
                  child: Text(
                    day[0],
                    textAlign: TextAlign.center,
                    style: AuraType.body(
                      14,
                      weight: FontWeight.w600,
                      height: 1.3,
                      color: i == today ? AuraColors.volt : AuraColors.soft,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// How long the week takes to come up, bar by bar.
const _rise = Duration(milliseconds: 900);

/// How much later each bar starts than the one before, of [_rise].
const _after = 0.08;

/// One day's bar, springing up a moment after the one before.
class _Bar extends StatelessWidget {
  const _Bar({required this.index, required this.height, required this.color});

  final int index;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget at(double height) => Container(
      height: height < 0 ? 0 : height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: const BorderRadius.all(Radius.circular(11)),
      ),
    );
    if (motionOff(context)) return at(height);
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: _rise,
        builder: (context, t, _) => OverflowBox(
          // The spring goes a little past its end.
          maxHeight: height * 1.4,
          alignment: Alignment.bottomCenter,
          child: at(
            height *
                AuraCurves.spring.transform(
                  ((t - _after * index) / 0.5).clamp(0.0, 1.0),
                ),
          ),
        ),
      ),
    );
  }
}

/// Comes in with the bar it's on.
class _Pops extends StatelessWidget {
  const _Pops({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) => motionOff(context)
      ? child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: _rise,
          builder: (context, t, child) {
            final v = ((t - _after * index - 0.12) / 0.25).clamp(0.0, 1.0);
            return Opacity(
              opacity: v,
              child: Transform.translate(
                offset: Offset(0, 14 * (1 - v)),
                child: child,
              ),
            );
          },
          child: child,
        );
}
