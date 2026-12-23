import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/streak_days.dart';

Future<void> _plan(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1996, 5, 10),
    sex: Sex.female,
    heightCm: 160,
    weightKg: 63.9,
    activity: ActivityLevel.lightlyActive,
  ),
);

void main() {
  final night = DateTime(2026, 11, 22, 23, 58);
  final today = DateTime(2026, 11, 22);
  final tomorrow = DateTime(2026, 11, 23);

  testWidgets('the app open at midnight goes on to the new day', (
    tester,
  ) async {
    var now = night;
    await withClock(Clock(() => now), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _plan,
        seedDb: (db) => logStreak(db, last: today, days: 4),
      );
      expect(find.text('Sunday, 22 November'), findsOneWidget);
      expect(
        find.bySemanticsLabel('4-day streak, today counts'),
        findsOneWidget,
      );
      await tester.tap(find.text('Yesterday'));
      await tester.pumpAndSettle();
      expect(find.text('Saturday, 21 November'), findsOneWidget);

      now = now.add(const Duration(minutes: 3));
      await tester.pump(const Duration(minutes: 3));
      await tester.pumpAndSettle();
      // It opens on the new day, with the streak still to be kept.
      expect(find.text('Monday, 23 November'), findsOneWidget);
      expect(
        find.bySemanticsLabel('4-day streak, today doesn’t count yet'),
        findsOneWidget,
      );
      final glass = find.text('250 ml');
      await tester.ensureVisible(glass);
      await tester.pumpAndSettle();
      await tester.tap(glass);
      await tester.pumpAndSettle();
      final (before, after) = (await tester.runAsync(() async {
        final log = LogRepository(db);
        return (await log.getDay(today), await log.getDay(tomorrow));
      }))!;
      expect(before.waterMl, 500);
      expect(after.waterMl, 250);

      // Nothing more that day: the one after, the streak is over.
      now = DateTime(2026, 11, 24, 8);
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.paused)
        ..handleAppLifecycleStateChanged(AppLifecycleState.hidden)
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      await tester.drag(find.text('250 ml'), const Offset(0, 1500));
      await tester.pumpAndSettle();
      expect(find.text('Tuesday, 24 November'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^0-day streak')), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AuraTabBar),
          matching: find.text('Progress'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Your best is 4 days. Start again today!'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel('23 November: steps and weight missing'),
        findsOneWidget,
      );
    });
  });
}
