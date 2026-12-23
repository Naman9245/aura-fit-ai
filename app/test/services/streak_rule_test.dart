import 'package:aurafit/services/streak.dart';
import 'package:flutter_test/flutter_test.dart';

final _all = StreakNeed.values.toSet();

/// A diary where each of [full] has all three.
StreakDiary _diary(
  Iterable<DateTime> full, [
  Map<DateTime, Set<StreakNeed>> partly = const {},
]) => StreakDiary([
  for (final day in full) (day: day, has: _all, byHand: true),
  for (final MapEntry(key: day, value: has) in partly.entries)
    (day: day, has: has, byHand: true),
]);

Iterable<DateTime> _run(DateTime last, int days) => [
  for (var i = 0; i < days; i++) DateTime(last.year, last.month, last.day - i),
];

void main() {
  DateTime dec(int day) => DateTime(2026, 12, day);

  test('days in a row make a streak; days here and there don’t', () {
    final apart = _diary([dec(1), dec(8), dec(10), dec(15)]);
    expect(apart.upTo(dec(15)), 1);
    expect(apart.upTo(dec(23)), 0);
    expect(apart.best(dec(23)), 1);

    final inARow = _diary([dec(1), dec(2), dec(3)]);
    expect(inARow.upTo(dec(1)), 1);
    expect(inARow.upTo(dec(2)), 2);
    expect(inARow.upTo(dec(3)), 3);
  });

  test('a day needs water, steps and weight, all three', () {
    for (final short in StreakNeed.values) {
      final diary = _diary(_run(dec(22), 4), {
        dec(23): _all.difference({short}),
      });
      expect(diary.counts(dec(23)), isFalse, reason: 'no ${short.name}');
      expect(diary.missing(dec(23)), [short]);
      // Today isn't over, so the streak is still what yesterday left.
      expect(diary.upTo(dec(23)), 4);
      // Tomorrow it's gone.
      expect(diary.upTo(dec(24)), 0);
    }
    expect(_diary([dec(23)]).missing(dec(23)), isEmpty);
    expect(StreakDiary.empty.missing(dec(23)), StreakNeed.values);
    expect(StreakDiary.empty.upTo(dec(23)), 0);
    expect(StreakDiary.empty.best(dec(23)), 0);
  });

  test('a streak goes over the ends of months and years, and leap days', () {
    expect(
      _diary(_run(DateTime(2027, 1, 3), 40)).upTo(DateTime(2027, 1, 3)),
      40,
    );
    expect(_diary(_run(DateTime(2028, 3, 1), 3)).upTo(DateTime(2028, 3, 1)), 3);
    expect(_diary(_run(dec(23), 365)).best(dec(23)), 365);
  });

  test('a missed day starts it again, and the best one is kept', () {
    final diary = _diary([..._run(dec(10), 64), ..._run(dec(23), 3)]);
    expect(diary.upTo(dec(23)), 3);
    expect(diary.best(dec(23)), 64);
    // As it was on the day: what comes after isn't there yet.
    expect(diary.upTo(dec(10)), 64);
    expect(diary.best(DateTime(2026, 11, 20)), 44);
  });

  test('days to come never count', () {
    final diary = _diary(_run(dec(26), 5));
    expect(diary.upTo(dec(23)), 2);
    expect(diary.best(dec(23)), 2);
  });

  test('what’s missing reads naturally', () {
    expect(needsInWords([]), '');
    expect(needsInWords([StreakNeed.weight]), 'weight');
    expect(
      needsInWords([StreakNeed.water, StreakNeed.weight]),
      'water and weight',
    );
    expect(needsInWords(StreakNeed.values), 'water, steps and weight');
    expect(
      needsInWords(StreakNeed.values, link: 'or'),
      'water, steps or weight',
    );
    expect(StreakNeed.water.label, 'Water');
  });
}
