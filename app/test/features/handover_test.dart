import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/story/handover_screen.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';

Future<void> _seed(ProfileRepository repo) => repo.saveProfile(
  ProfileAnswers(
    goal: GoalType.loseFat,
    birthDate: DateTime(1996, 5, 10),
    sex: Sex.female,
    heightCm: 155,
    weightKg: 50,
    activity: ActivityLevel.sedentary,
    diet: DietType.veg,
  ),
);

/// A meal on each of the last [days] days, today's too.
Future<void> Function(AppDatabase) _logged(int days) => (db) async {
  final log = LogRepository(db);
  for (var i = 0; i < days; i++) {
    await log.logEntry(
      NewMealEntry(
        name: 'Toast',
        meal: Meal.breakfast,
        day: DateTime(testNow.year, testNow.month, testNow.day - i),
        grams: 60,
        kcal: 150,
        proteinG: 6,
        carbsG: 28,
        fatG: 2,
        source: EntrySource.search,
      ),
    );
  }
};

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(AppShell)));

Future<void> _play(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

void main() {
  testWidgets('on day 60 Josh says goodbye by himself, and Jeet brings the '
      'app down with him in it', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _seed,
        seedDb: _logged(60),
        settle: false,
      );
      await _play(tester, 0.5);
      final container = _container(tester);
      expect(container.read(whoProvider), Who.josh);

      await _play(tester, 1);
      expect(find.byType(HandoverScreen), findsOneWidget);
      await _play(tester, 0.8);
      expect(find.text('60 days!'), findsOneWidget);
      await _play(tester, 8);
      expect(find.text('MY TURN!'), findsOneWidget);

      await tester.tap(find.text('Let’s go, Jeet!'));
      await _play(tester, 0.3);
      // Under the shutter, it's Jeet's app already.
      expect(container.read(shutterProvider), isNotNull);
      expect(container.read(whoProvider), Who.jeet);
      expect(find.byType(HandoverScreen), findsNothing);
      await _play(tester, 4);
      expect(container.read(shutterProvider), isNull);
      expect(find.text('TODAY'), findsOneWidget);
      expect(
        (await SharedPreferences.getInstance()).getBool('handover_seen'),
        isTrue,
      );
      // It plays once.
      await _play(tester, 3);
      expect(find.byType(HandoverScreen), findsNothing);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('with animations removed it says the same in one page', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _seed,
        seedDb: _logged(60),
        still: true,
      );
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('60 days!'), findsOneWidget);
      expect(find.textContaining('Jeet takes it from here'), findsOneWidget);
      await tester.tap(find.text('Let’s go, Jeet!'));
      await tester.pumpAndSettle();
      expect(find.byType(HandoverScreen), findsNothing);
      expect(_container(tester).read(whoProvider), Who.jeet);
    });
  });

  for (final (days, letters, whose) in [
    (59, AuraType.wideFamily, 'Josh’s'),
    (61, AuraType.smallFamily, 'Jeet’s'),
  ]) {
    testWidgets('on day $days every title is in $whose letters, on the pages '
        'over the tabs too', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(
          tester,
          startAt: Routes.today,
          seed: _seed,
          seedDb: _logged(days),
          prefs: {'handover_seen': days > 60},
        );
        String? of(String title) =>
            tester.widget<Text>(find.text(title)).style?.fontFamily;

        expect(of('TODAY'), letters);
        expect(of('Today’s goals'), letters);
        await tester.tap(find.text('Targets'));
        await tester.pumpAndSettle();
        expect(of('YOUR PLAN'), letters);
        await tester.tap(find.text('Change my details'));
        await tester.pumpAndSettle();
        expect(of('My details'), letters);
      });
    });
  }

  testWidgets('day 59 is still Josh\'s', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.today,
        seed: _seed,
        seedDb: _logged(59),
      );
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.byType(HandoverScreen), findsNothing);
      expect(_container(tester).read(whoProvider), Who.josh);
    });
  });
}
