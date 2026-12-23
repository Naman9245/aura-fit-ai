import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// What has to be logged for a day to count for the streak: all three.
/// Food isn't one of them, and neither is reaching a goal.
enum StreakNeed {
  water,
  steps,
  weight;

  /// "Water", for a chip.
  String get label => '${name[0].toUpperCase()}${name.substring(1)}';
}

/// "water", "water and steps", "water, steps and weight", or with [link] "or":
/// "No water, steps or weight".
String needsInWords(List<StreakNeed> needs, {String link = 'and'}) =>
    switch (needs) {
      [] => '',
      [final only] => only.name,
      [...final first, final last] =>
        '${first.map((n) => n.name).join(', ')} $link ${last.name}',
    };

/// One day in a [StreakDiary]: what it has, and whether any of it was put in
/// by hand. Steps the phone counts by itself come in every day it's carried.
typedef StreakDay = ({DateTime day, Set<StreakNeed> has, bool byHand});

/// What each day has of what the streak needs, and the streaks that makes.
/// A streak is days in a row: a day that doesn't count ends it.
@immutable
class StreakDiary {
  const StreakDiary._(this._days, this._byHand);

  factory StreakDiary(Iterable<StreakDay> days) {
    final has = <int, Set<StreakNeed>>{};
    final byHand = <int>{};
    for (final entry in days) {
      final number = _number(entry.day);
      has[number] = entry.has;
      if (entry.byHand) byHand.add(number);
    }
    return StreakDiary._(has, byHand);
  }

  static const empty = StreakDiary._({}, {});

  // Days are kept by number, one more each day, so the one before is quick
  // to find over the end of a month or a change of the clocks.
  final Map<int, Set<StreakNeed>> _days;
  final Set<int> _byHand;

  static int _number(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  static DateTime _date(int number) {
    final day = DateTime.fromMillisecondsSinceEpoch(
      number * Duration.millisecondsPerDay,
      isUtc: true,
    );
    return DateTime(day.year, day.month, day.day);
  }

  Set<StreakNeed> on(DateTime day) => _days[_number(day)] ?? const {};

  /// Whether any of it was put in by hand on [day].
  bool byHand(DateTime day) => _byHand.contains(_number(day));

  /// The first day anything was put in by hand.
  DateTime? get start =>
      _byHand.isEmpty ? null : _date(_byHand.reduce(math.min));

  /// What [day] is still short of.
  List<StreakNeed> missing(DateTime day) {
    final has = on(day);
    return [
      for (final need in StreakNeed.values)
        if (!has.contains(need)) need,
    ];
  }

  bool counts(DateTime day) => _counts(_number(day));

  bool _counts(int number) =>
      (_days[number]?.length ?? 0) == StreakNeed.values.length;

  /// The streak on [today]. Today only adds to it: until it counts, the
  /// streak is what yesterday left, and there's still time.
  int upTo(DateTime today) {
    final now = _number(today);
    return _runTo(_counts(now) ? now : now - 1);
  }

  /// The longest there's been, up to [today].
  int best(DateTime today) {
    final now = _number(today);
    var best = 0;
    for (final day in _days.keys) {
      if (day > now || !_counts(day)) continue;
      // Every run is measured once, from its last day.
      if (day < now && _counts(day + 1)) continue;
      best = math.max(best, _runTo(day));
    }
    return best;
  }

  int _runTo(int last) {
    var run = 0;
    while (_counts(last - run)) {
      run++;
    }
    return run;
  }
}
