import 'dart:math' as math;

import 'package:aurafit/data/db/app_database.dart';
import 'package:flutter/foundation.dart';

/// The most weekend flex takes off a day, from Monday to Friday.
const maxWeekdayCutKcal = 100;

/// What weekend flex can take off each day from Monday to Friday, for Sunday
/// to get back. It never takes a day under the safe minimum, [floorKcal],
/// and never more than the carbs hold, since protein and fat stay as they
/// are. 0 when there's no room.
int weekdayRoomKcal({
  required int caloriesKcal,
  required int carbsG,
  required int floorKcal,
}) => math.max(
  0,
  math.min(maxWeekdayCutKcal, math.min(caloriesKcal - floorKcal, carbsG * 4)),
);

/// One day's targets: its goal's, after what weekend flex moves. Every
/// number on a screen that belongs to a day comes from here.
@immutable
class DayTargets {
  const DayTargets(this.goal, {this.flexKcal = 0});

  /// The goal the day has.
  final GoalRow goal;

  /// What weekend flex adds to the day's calories, below 0 when it takes
  /// them off.
  final int flexKcal;

  int get caloriesKcal => goal.caloriesKcal + flexKcal;
  int get proteinG => goal.proteinG;

  /// Only carbs move, at 4 kcal a gram.
  int get carbsG => goal.carbsG + (flexKcal / 4).round();
  int get fatG => goal.fatG;
  int get waterMl => goal.waterMl;
  int get steps => goal.steps;
  double get basisWeightKg => goal.basisWeightKg;

  /// Whether the day's calories are its own, and not the same every day.
  bool get flexes => flexKcal != 0 || (goal.weekdayCutKcal ?? 0) > 0;

  @override
  bool operator ==(Object other) =>
      other is DayTargets && other.goal == goal && other.flexKcal == flexKcal;

  @override
  int get hashCode => Object.hash(goal, flexKcal);
}

/// The targets of any day, past or to come, from every goal there's been.
///
/// A day has the goal it ended with. So a change counts from the day it's
/// made, and past days keep the targets they had.
///
/// With weekend flex on, a goal takes [GoalRow.weekdayCutKcal] off each day
/// from Monday to Friday, and Sunday gets what that week's days really gave
/// up. So a week it's turned on in the middle of adds up as well.
@immutable
class TargetHistory {
  TargetHistory(Iterable<GoalRow> goals, {required this.today})
    : _goals = _inOrder(goals);

  final List<GoalRow> _goals;

  /// The diary day it is. From here on it's the active goal's turn, even
  /// when the phone that saved it had its clock ahead.
  final DateTime today;

  /// The targets of [day], or null without any goal. A day from before the
  /// first goal gets that one's plain numbers.
  DayTargets? on(DateTime day) {
    if (_goals.isEmpty) return null;
    final goal = _goalOn(day);
    if (goal == null) return DayTargets(_goals.first);
    final cut = goal.weekdayCutKcal;
    if (cut == null) return DayTargets(goal);
    return DayTargets(
      goal,
      flexKcal: switch (day.weekday) {
        DateTime.saturday => 0,
        DateTime.sunday => _givenUpBefore(day),
        _ => -cut,
      },
    );
  }

  /// Monday to Sunday of the week that holds [day]. Empty without a goal.
  List<DayTargets> weekOf(DateTime day) => [
    for (var i = 1; i <= DateTime.daysPerWeek; i++)
      ?on(_plus(day, i - day.weekday)),
  ];

  /// What Monday to Friday gave up for this [sunday]. A day from before the
  /// first goal had no plan to give anything up from.
  int _givenUpBefore(DateTime sunday) {
    var kcal = 0;
    for (var back = 2; back <= 6; back++) {
      kcal += _goalOn(_plus(sunday, -back))?.weekdayCutKcal ?? 0;
    }
    return kcal;
  }

  /// The goal [day] ended with, or null before the first one.
  GoalRow? _goalOn(DateTime day) {
    if (!day.isBefore(today)) return _goals.lastOrNull;
    final next = _plus(day, 1);
    for (final goal in _goals.reversed) {
      if (goal.startedAt.isBefore(next)) return goal;
    }
    return null;
  }

  static DateTime _plus(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);
}

/// Whether [a] and [b] are the same targets, worked out the same way.
/// Weekend flex aside: turning it on or off changes nothing here.
bool sameNumbers(GoalRow a, GoalRow b) =>
    a.goalType == b.goalType &&
    a.basisWeightKg == b.basisWeightKg &&
    a.caloriesKcal == b.caloriesKcal &&
    a.proteinG == b.proteinG &&
    a.carbsG == b.carbsG &&
    a.fatG == b.fatG &&
    a.waterMl == b.waterMl &&
    a.steps == b.steps &&
    a.formulaVersion == b.formulaVersion;

/// When [goal]'s numbers were worked out. Turning weekend flex on or off
/// starts a new goal with the same ones, so that's when the first of those
/// in a row, among [all], started.
DateTime workedOutAt(GoalRow goal, Iterable<GoalRow> all) {
  var first = goal;
  final before = _inOrder(all).reversed.skipWhile((g) => g.id != goal.id);
  for (final other in before.skip(1)) {
    if (!sameNumbers(other, first)) break;
    first = other;
  }
  return first.startedAt;
}

/// [goals] by when they started, with the active one, which has no end, last.
List<GoalRow> _inOrder(Iterable<GoalRow> goals) => [...goals]
  ..sort((a, b) {
    if ((a.endedAt == null) != (b.endedAt == null)) {
      return a.endedAt == null ? 1 : -1;
    }
    final byStart = a.startedAt.compareTo(b.startedAt);
    return byStart == 0 ? a.id.compareTo(b.id) : byStart;
  });
