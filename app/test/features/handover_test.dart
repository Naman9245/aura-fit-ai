import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/features/story/handover_screen.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/app_harness.dart';
import '../helpers/streak_days.dart';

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

/// A streak of [days], today's too, or up to [ago] days ago.
Future<void> Function(AppDatabase) _logged(int days, {int ago = 0}) =>
    (db) => logStreak(
      db,
      last: DateTime(testNow.year, testNow.month, testNow.day - ago),
      days: days,
    );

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
      // Each of them waits for a tap.
      await _play(tester, 5);
      expect(find.text('60'), findsOneWidget);
      await tester.tapAt(const Offset(200, 500));
      await _play(tester, 5);
      expect(find.text('BREAK'), findsOneWidget);
      await tester.tap(find.byType(TapHint));
      await _play(tester, 5);
      expect(find.text('MY TURN!'), findsOneWidget);
      expect(find.byType(TapHint), findsNothing);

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

  for (final (size, text, still) in const [
    (Size(411, 914), 1.0, false),
    (Size(411, 914), 2.0, false),
    (Size(360, 640), 1.0, false),
    (Size(320, 568), 1.3, false),
    (Size(360, 640), 1.3, true),
  ]) {
    testWidgets('what they did together stays under his feet: '
        '${size.width.round()} by ${size.height.round()}, text at $text'
        '${still ? ', with animations removed' : ''}', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(
          tester,
          startAt: Routes.handover,
          seed: _seed,
          seedDb: _logged(60),
          settle: false,
          still: still,
          size: size,
        );
        await _play(tester, 2.5);
        final feet = size.height * 0.74;
        final days = tester.getRect(find.text('60 days!'));
        final did = tester.getRect(find.textContaining('We really did it.'));
        expect(days.top, greaterThan(feet + 8));
        expect(did.top, greaterThanOrEqualTo(days.bottom));
        final next = still
            ? find.text('Let’s go, Jeet!')
            : find.byType(TapHint);
        expect(did.bottom, lessThan(tester.getRect(next).top));
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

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

  for (final (days, ago, letters, whose) in [
    (59, 0, AuraType.wideFamily, 'Josh’s'),
    (61, 0, AuraType.smallFamily, 'Jeet’s'),
    // The streak is long gone, and Jeet is still here.
    (61, 5, AuraType.smallFamily, 'Jeet’s'),
  ]) {
    testWidgets('$ago days after day $days every title is in $whose letters, '
        'on the pages over the tabs too', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(
          tester,
          startAt: Routes.today,
          seed: _seed,
          seedDb: _logged(days, ago: ago),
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
