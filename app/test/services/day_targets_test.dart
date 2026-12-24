import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/targets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Monday 21 December 2026, whose week ends on Sunday 27 December.
final _monday = DateTime(2026, 12, 21);

DateTime _day(int afterMonday, [int hour = 0]) =>
    DateTime(_monday.year, _monday.month, _monday.day + afterMonday, hour);

GoalRow _goal({
  String id = 'a',
  required DateTime from,
  DateTime? to,
  int kcal = 1461,
  int carbs = 159,
  double weight = 63.9,
  int? cut,
}) => GoalRow(
  dirty: false,
  id: id,
  goalType: GoalType.loseFat,
  basisWeightKg: weight,
  caloriesKcal: kcal,
  proteinG: 115,
  carbsG: carbs,
  fatG: 41,
  waterMl: 2240,
  steps: 9000,
  formulaVersion: 'v2',
  weekdayCutKcal: cut,
  startedAt: from,
  endedAt: to,
  createdAt: from,
  updatedAt: to ?? from,
);

List<int> _kcal(List<DayTargets> week) => [
  for (final day in week) day.caloriesKcal,
];

int _sum(Iterable<int> numbers) => numbers.fold(0, (sum, n) => sum + n);

void main() {
  group('the room for it', () {
    test('is 100 kcal, or less near the safe minimum', () {
      int room(int kcal, {int floor = femaleFloorKcal, int carbs = 159}) =>
          weekdayRoomKcal(caloriesKcal: kcal, carbsG: carbs, floorKcal: floor);
      expect(room(1461), 100);
      expect(room(1300), 100);
      expect(room(1299), 99);
      expect(room(1263), 63);
      expect(room(1201), 1);
      expect(room(1200), 0);
      expect(room(1580, floor: maleFloorKcal), 80);
      expect(room(1500, floor: maleFloorKcal), 0);
      expect(room(1461, floor: maleFloorKcal), 0);
      // Protein and fat stay, so it can't be more than the carbs hold.
      expect(room(1461, carbs: 10), 40);
      expect(room(1461, carbs: 0), 0);
    });
  });

  group('each day of the week', () {
    TargetHistory history({int kcal = 1461, int? cut}) => TargetHistory([
      _goal(from: _day(-30, 9), kcal: kcal, cut: cut),
    ], today: _day(3));

    test('takes a little off Monday to Friday, for Sunday', () {
      final week = history(cut: 100).weekOf(_day(3));
      expect(_kcal(week), [1361, 1361, 1361, 1361, 1361, 1461, 1961]);
      expect(_sum(_kcal(week)), 1461 * 7);
      for (var i = 0; i < 7; i++) {
        expect(history(cut: 100).on(_day(i)), week[i], reason: 'day $i');
      }
    });

    test('moves only carbs', () {
      final week = history(cut: 100).weekOf(_day(0));
      expect(
        [for (final d in week) d.carbsG],
        [
          134, 134, 134, 134, 134, 159, 284, //
        ],
      );
      for (final day in week) {
        expect((day.proteinG, day.fatG), (115, 41));
        expect((day.waterMl, day.steps), (2240, 9000));
        expect((day.carbsG - 159) * 4, day.flexKcal);
        expect(day.flexes, isTrue);
      }
    });

    test('near the minimum it takes less, and Sunday gets just that', () {
      final week = history(kcal: 1263, cut: 63).weekOf(_day(0));
      expect(_kcal(week), [1200, 1200, 1200, 1200, 1200, 1263, 1578]);
      expect(_sum(_kcal(week)), 1263 * 7);
      expect(week.first.carbsG, 159 - 16);
    });

    test('at the minimum nothing moves, on or off', () {
      for (final cut in [0, null]) {
        final week = history(kcal: 1200, cut: cut).weekOf(_day(0));
        expect(_kcal(week), List.filled(7, 1200));
        expect(week.any((day) => day.flexes), isFalse);
      }
    });

    test('off, every day is the same', () {
      final week = history().weekOf(_day(0));
      expect(_kcal(week), List.filled(7, 1461));
      expect(week.any((day) => day.flexes), isFalse);
    });

    test('weeks to come, over the end of the year too', () {
      final week = history(cut: 100).weekOf(DateTime(2027, 1, 1));
      expect(_kcal(week), [1361, 1361, 1361, 1361, 1361, 1461, 1961]);
      final newYear = history(cut: 100).on(DateTime(2027, 1, 3));
      expect(newYear!.caloriesKcal, 1961, reason: 'a Sunday');
    });
  });

  group('turned on in the middle of a week', () {
    TargetHistory onFrom(int day) => TargetHistory([
      _goal(from: _day(-30, 9), to: _day(day, 15)),
      _goal(id: 'b', from: _day(day, 15), cut: 100),
    ], today: _day(day));

    test('Sunday gets what the days from then on gave up', () {
      expect(_kcal(onFrom(3).weekOf(_day(3))), [
        1461, 1461, 1461, 1361, 1361, 1461, 1661, //
      ]);
      for (var day = 0; day < 7; day++) {
        final history = onFrom(day);
        final week = _kcal(history.weekOf(_day(day)));
        expect(_sum(week), 1461 * 7, reason: 'from day $day');
        expect(week.take(day), everyElement(1461), reason: 'from day $day');
        expect(week.last, 1461 + 100 * (day > 4 ? 0 : 5 - day));
        // The week after is a whole one.
        expect(_kcal(history.weekOf(_day(day + 7))), [
          1361, 1361, 1361, 1361, 1361, 1461, 1961, //
        ]);
      }
    });

    test('off and on again, nothing given up is lost', () {
      final history = TargetHistory([
        _goal(from: _day(-30), to: _day(2, 10), cut: 100),
        _goal(id: 'b', from: _day(2, 10), to: _day(4, 10)),
        _goal(id: 'c', from: _day(4, 10), cut: 100),
      ], today: _day(4));
      expect(_kcal(history.weekOf(_day(4))), [
        1361, 1361, 1461, 1461, 1361, 1461, 1761, //
      ]);
    });

    test('off by Sunday, Sunday is a day like any other', () {
      final history = TargetHistory([
        _goal(from: _day(-30), to: _day(5, 10), cut: 100),
        _goal(id: 'b', from: _day(5, 10)),
      ], today: _day(5));
      expect(_kcal(history.weekOf(_day(5))), [
        1361, 1361, 1361, 1361, 1361, 1461, 1461, //
      ]);
    });

    test('new targets on the way: each day gives up its own', () {
      final history = TargetHistory([
        _goal(from: _day(-30), to: _day(2, 10), cut: 100),
        _goal(id: 'b', from: _day(2, 10), kcal: 1240, weight: 52, cut: 40),
      ], today: _day(2));
      expect(_kcal(history.weekOf(_day(2))), [
        1361, 1361, 1200, 1200, 1200, 1240, 1240 + 100 * 2 + 40 * 3, //
      ]);
      // And on, but with no room left: Sunday still gets Monday's.
      final none = TargetHistory([
        _goal(from: _day(-30), to: _day(1, 10), cut: 100),
        _goal(id: 'b', from: _day(1, 10), kcal: 1200, weight: 50, cut: 0),
      ], today: _day(1));
      expect(_kcal(none.weekOf(_day(1))), [
        1361, 1200, 1200, 1200, 1200, 1200, 1300, //
      ]);
    });
  });

  group('past days', () {
    test('keep the goal they ended with', () {
      final history = TargetHistory([
        // In any order.
        _goal(id: 'c', from: _day(1, 18), kcal: 1500, cut: 100),
        _goal(id: 'a', from: _day(-14, 9), to: _day(-3, 9), kcal: 1800),
        _goal(id: 'b', from: _day(-3, 9), to: _day(1, 18), kcal: 1700),
      ], today: _day(3));
      expect(history.on(_day(-4))!.caloriesKcal, 1800);
      expect(history.on(_day(-3))!.caloriesKcal, 1700, reason: 'its last');
      expect(history.on(_day(0))!.caloriesKcal, 1700);
      expect(history.on(_day(1))!.caloriesKcal, 1400, reason: 'its last');
      expect(history.on(_day(3))!.caloriesKcal, 1400);
    });

    test('a change at midnight is the new day’s', () {
      final history = TargetHistory([
        _goal(from: _day(-9), to: _day(2)),
        _goal(id: 'b', from: _day(2), cut: 100),
      ], today: _day(2));
      expect(history.on(_day(1))!.caloriesKcal, 1461);
      expect(history.on(_day(2))!.caloriesKcal, 1361);
    });

    test('from before the first goal get its plain numbers', () {
      final history = TargetHistory([
        _goal(from: _day(3, 9), cut: 100),
      ], today: _day(4));
      expect(_kcal(history.weekOf(_day(4))), [
        1461, 1461, 1461, 1361, 1361, 1461, 1661, //
      ]);
      expect(history.on(_day(-20))!.caloriesKcal, 1461);
    });

    test('the active goal has the last word on a day of quick changes', () {
      final at = _day(3, 9);
      final history = TargetHistory([
        // All in one second, the active one with the lowest id.
        _goal(id: 'x', from: at, to: at, kcal: 1700),
        _goal(id: 'a', from: at, kcal: 1461),
        _goal(id: 'y', from: at, to: at, kcal: 1800),
      ], today: _day(3));
      expect(history.on(_day(3))!.caloriesKcal, 1461);
      expect(history.on(_day(8))!.caloriesKcal, 1461);
    });

    test('a goal from a phone whose clock is ahead counts from today', () {
      final history = TargetHistory([
        _goal(from: _day(-9), to: _day(5, 9)),
        _goal(id: 'b', from: _day(5, 9), cut: 100),
      ], today: _day(3));
      expect(history.on(_day(2))!.caloriesKcal, 1461);
      expect(history.on(_day(3))!.caloriesKcal, 1361);
      expect(history.on(_day(6))!.caloriesKcal, 1661);
    });

    test('no goal, no targets', () {
      final history = TargetHistory(const [], today: _day(3));
      expect(history.on(_day(3)), isNull);
      expect(history.weekOf(_day(3)), isEmpty);
    });
  });

  test('its numbers were worked out when the first of them started', () {
    final goals = [
      _goal(id: 'a', from: _day(-40), to: _day(-20), kcal: 1700),
      _goal(id: 'b', from: _day(-20), to: _day(-5)),
      _goal(id: 'c', from: _day(-5), to: _day(-4), cut: 100),
      _goal(id: 'd', from: _day(-4)),
    ];
    final [a, b, c, d] = goals;
    expect(workedOutAt(d, goals.reversed), _day(-20));
    expect(workedOutAt(c, goals), _day(-20));
    expect(workedOutAt(b, goals), _day(-20));
    expect(workedOutAt(a, goals), _day(-40));
    expect(workedOutAt(d, const []), _day(-4));
  });

  // The person's own formula, over many bodies: whichever day it's turned
  // on, the week adds up, and no day goes under their safe minimum.
  test('never under the safe minimum, and every week adds up', () {
    var people = 0;
    var withLess = 0;
    var without = 0;
    for (final sex in [Sex.female, Sex.male, null]) {
      for (final type in GoalType.values) {
        for (final activity in ActivityLevel.values) {
          for (var height = 145.0; height <= 195; height += 10) {
            for (var weight = 40.0; weight <= 130; weight += 7.5) {
              final t = calculateTargets(
                TargetInputs(
                  age: 18 + (height + weight).round() % 50,
                  sex: sex,
                  heightCm: height,
                  weightKg: weight,
                  activity: activity,
                  goal: type,
                ),
              );
              final kcal = t.caloriesKcal.round();
              final carbs = t.carbsG.round();
              final cut = weekdayRoomKcal(
                caloriesKcal: kcal,
                carbsG: carbs,
                floorKcal: t.floorKcal,
              );
              people++;
              if (cut == 0) without++;
              if (cut > 0 && cut < maxWeekdayCutKcal) withLess++;
              for (var start = 0; start < 7; start++) {
                final week = TargetHistory([
                  _goal(
                    from: _day(-30),
                    to: _day(start, 9),
                    kcal: kcal,
                    carbs: carbs,
                  ),
                  _goal(
                    id: 'b',
                    from: _day(start, 9),
                    kcal: kcal,
                    carbs: carbs,
                    cut: cut,
                  ),
                ], today: _day(start)).weekOf(_day(start));
                expect(_sum(_kcal(week)), kcal * 7);
                for (final day in week) {
                  expect(
                    day.caloriesKcal,
                    greaterThanOrEqualTo(t.floorKcal),
                    reason: '$sex $type $activity $height $weight',
                  );
                  expect(day.carbsG, greaterThanOrEqualTo(0));
                }
              }
            }
          }
        }
      }
    }
    // All three kinds were among them.
    expect(people, 4680);
    expect(withLess, greaterThan(50));
    expect(without, greaterThan(50));
  });
}
