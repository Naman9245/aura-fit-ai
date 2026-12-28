import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/models/options.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'app_harness.dart';
import 'fake_account_service.dart';
import 'fake_sync_remote.dart';
import 'streak_days.dart';

// Thursday is a workout day for this plan.
final workoutDay = DateTime(2026, 11, 26, 13);

Future<void> openScreen(
  WidgetTester tester,
  String route,
  Size size, {
  double scale = 1,
  bool jeet = false,
  bool signedIn = false,
  bool still = false,
  bool halfEaten = false,
  Future<void> Function(LogRepository log)? logged,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final accounts = FakeAccountService();
  if (signedIn) {
    accounts.signInAs(const Account(id: 'one', email: 'one@example.com'));
  }
  await pumpAura(
    tester,
    startAt: route,
    size: size,
    still: still,
    accounts: accounts,
    remote: FakeSyncRemote(),
    prefs: {'handover_seen': jeet},
    seed: (repo) async {
      await repo.saveProfile(
        ProfileAnswers(
          goal: GoalType.loseFat,
          birthDate: DateTime(1996, 5, 10),
          sex: Sex.female,
          heightCm: 160,
          weightKg: 64,
          activity: ActivityLevel.lightlyActive,
          diet: DietType.veg,
        ),
      );
      await repo.saveTraining(
        place: TrainingPlace.gym,
        days: 4,
        experience: Experience.intermediate,
      );
    },
    seedDb: (db) async {
      if (jeet) await logStreak(db, last: workoutDay, days: 72);
      await logged?.call(LogRepository(db));
      if (!halfEaten) return;
      // Put him near the middle of the track with 2,600 steps left.
      // This gives the speech bubble the least room on either side.
      final log = LogRepository(db);
      await log.logEntry(
        NewMealEntry(
          name: 'Lunch',
          day: workoutDay,
          meal: Meal.lunch,
          portionUnit: 'plate',
          portionCount: 1,
          oilLevel: OilLevel.home,
          grams: 450,
          kcal: 722,
          proteinG: 28,
          carbsG: 100,
          fatG: 23,
          source: EntrySource.search,
        ),
      );
      await log.setStepsForDay(day: workoutDay, steps: 6400);
    },
  );
}

const tabs = [Routes.today, Routes.food, Routes.train, Routes.progress];

Finder tabLabel(AppTab tab) => find.descendant(
  of: find.byType(AuraTabBar),
  matching: find.text(tab.label),
);

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      250,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
  }
  await tester.ensureVisible(finder.first);
  await tester.pumpAndSettle();
  await tester.tap(finder.first);
  await tester.pumpAndSettle();
}
