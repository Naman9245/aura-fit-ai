import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

final DateTime _today = DateTime(testNow.year, testNow.month, testNow.day);
final DateTime _before = DateTime(testNow.year, testNow.month, testNow.day - 3);

/// A plan made three days ago with that day's weigh-in, and today water and
/// steps but no weight.
Future<void> _seed(ProfileRepository repo) => withClock(
  Clock.fixed(_before),
  () => repo.saveProfile(
    ProfileAnswers(
      goal: GoalType.loseFat,
      birthDate: DateTime(1996, 5, 10),
      sex: Sex.female,
      heightCm: 155,
      weightKg: 62,
      activity: ActivityLevel.sedentary,
      diet: DietType.veg,
    ),
  ),
);

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.pumpAndSettle();
  await tester.tap(find.text(text).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('changing another detail is no weigh-in, and no streak', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.editDetails,
        seed: _seed,
        seedDb: (db) async {
          final log = LogRepository(db);
          await log.addWater(day: _today, ml: 500);
          await log.setStepsForDay(day: _today, steps: 6000);
        },
      );
      Future<List<DateTime>> weighed() async => [
        for (final row in (await tester.runAsync(
          () => db.select(db.weightLogs).get(),
        ))!)
          row.day,
      ];
      Future<bool> counts() async => (await tester.runAsync(
        () => LogRepository(db).watchStreakDiary().first,
      ))!.counts(_today);

      await _tap(tester, 'Diet');
      await _tap(tester, 'Vegetarian, with eggs');
      await _tap(tester, 'Activity level');
      await _tap(tester, 'Active');
      await _tap(tester, 'Goal');
      await _tap(tester, 'Stay where I am');
      expect(await weighed(), [_before]);
      expect(await counts(), isFalse);

      // The targets are still worked out from the last weight.
      final goal = await tester.runAsync(ProfileRepository(db).activeGoal);
      expect((goal!.goalType, goal.basisWeightKg), (GoalType.maintain, 62));

      // Their weight, saved here, is one: even the same as last time.
      await _tap(tester, 'Weight');
      await _tap(tester, 'Save weight');
      expect(await weighed(), [_before, _today]);
      expect(await counts(), isTrue);
    });
  });

  testWidgets('"No answer" takes the diet away again', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.editDetails,
        seed: _seed,
      );
      await _tap(tester, 'Diet');
      await _tap(tester, 'No answer');
      final profile = await tester.runAsync(ProfileRepository(db).profile);
      expect(profile!.dietType, isNull);
      expect(find.text('Not set'), findsOne);
    });
  });
}
