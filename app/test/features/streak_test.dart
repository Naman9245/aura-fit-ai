import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/features/progress/road.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/progress/weight_trend.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

WeightLogRow _weighIn(DateTime day, double kg) => WeightLogRow(
  dirty: false,
  id: '$day',
  day: day,
  weightKg: kg,
  createdAt: day,
  updatedAt: day,
);

void main() {
  final today = DateTime(2026, 11, 22);

  test('the streak counts days logged, never days to come', () {
    expect(streakDays({}, today), 0);
    expect(
      streakDays({
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 20),
        today,
        // A meal logged ahead, for tomorrow, doesn't count yet.
        DateTime(2026, 11, 23),
      }, today),
      3,
    );
  });

  group('who\'s here', () {
    ProviderContainer container(int days) {
      final container = ProviderContainer(
        overrides: [streakProvider.overrideWithValue(days)],
      );
      addTearDown(container.dispose);
      return container;
    }

    test(
      'Josh until day 60; then he says goodbye once, and Jeet stays',
      () async {
        SharedPreferences.setMockInitialValues({});
        expect(container(0).read(whoProvider), Who.josh);
        expect(container(59).read(whoProvider), Who.josh);
        expect(container(59).read(handoverDueProvider), isFalse);

        final sixty = container(60)..listen(whoProvider, (_, _) {});
        await pumpEventQueue();
        expect(sixty.read(handoverDueProvider), isTrue);
        expect(sixty.read(whoProvider), Who.josh, reason: 'not gone yet');

        await sixty.read(handoverProvider.notifier).finish();
        expect(sixty.read(handoverDueProvider), isFalse);
        expect(sixty.read(whoProvider), Who.jeet);

        // The next time the app opens, he's still here.
        final later = container(61)..listen(whoProvider, (_, _) {});
        await pumpEventQueue();
        expect(later.read(whoProvider), Who.jeet);
        expect(later.read(handoverDueProvider), isFalse);
      },
    );

    test('the streak you go for is kept', () async {
      SharedPreferences.setMockInitialValues({});
      final first = container(3);
      expect(first.read(streakGoalProvider), StreakGoal.usual);
      await first.read(streakGoalProvider.notifier).set(60);

      final next = container(3)..listen(streakGoalProvider, (_, _) {});
      await pumpEventQueue();
      expect(next.read(streakGoalProvider), 60);
      expect(StreakGoal.choices, contains(StreakGoal.usual));
    });
  });

  test('the road goes through every mark, there and back', () {
    for (final who in Who.values) {
      final road = RoadShape(360, who);
      final marks = who == Who.josh ? joshRoad : jeetRoad;
      expect(road.nodes.keys, containsAll(marks));
      var before = -1.0;
      for (final day in [for (var d = marks.first; d <= marks.last; d++) d]) {
        final along = road.alongFor(day);
        expect(along, greaterThan(before), reason: '${who.name}, day $day');
        expect(road.dayAt(along), day);
        before = along;
      }
    }
  });

  test('the weight trend averages each week, in plain words', () {
    final rows = [
      _weighIn(DateTime(2026, 11, 1), 66),
      _weighIn(DateTime(2026, 11, 5), 65),
      _weighIn(DateTime(2026, 11, 8), 64),
      _weighIn(DateTime(2026, 11, 20), 64.6),
    ];
    // 8 Nov's week runs from 2 Nov, so it holds 5 and 8 Nov.
    expect(sevenDayAverages(rows), [66, 65.5, 64.5, 64.6]);
    expect(weightChangeLine(rows), '1.4 kg down since 1 November');
    expect(
      weightChangeLine([rows.first, _weighIn(DateTime(2026, 11, 9), 66.3)]),
      '0.3 kg up since 1 November',
    );
    expect(
      weightChangeLine([rows.first, _weighIn(DateTime(2026, 11, 9), 66.02)]),
      'The same as on 1 November',
    );
    expect(weightChangeLine([rows.first]), startsWith('Your first weigh-in'));
  });
}
