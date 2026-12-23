import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/story/story_pages.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';
import '../helpers/fake_account_service.dart';
import '../helpers/fake_sync_remote.dart';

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

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

/// Plays on until [what] is on the screen, as a phone would at 60 frames a
/// second, and says how many seconds it took.
Future<double> _playTo(
  WidgetTester tester,
  Finder what, {
  double atMost = 25,
}) async {
  var seconds = 0.0;
  while (what.evaluate().isEmpty) {
    if (seconds > atMost) fail('Never got to $what');
    await tester.pump(const Duration(microseconds: 16667));
    seconds += 1 / 60;
  }
  return seconds;
}

Future<void> _play(WidgetTester tester, double seconds) async {
  for (var t = 0.0; t < seconds; t += 1 / 60) {
    await tester.pump(const Duration(microseconds: 16667));
  }
}

/// Words popping up one by one are read as one line.
Finder _line(String words) => find.byWidgetPredicate(
  (w) => w is PopWords && w.text == words,
  description: 'the line "$words"',
);

/// Plays on until the story waits for a tap, sees that it does, and taps.
Future<void> _tapOn(WidgetTester tester) async {
  await _playTo(tester, find.byType(TapHint), atMost: 6);
  final words = tester.widgetList<PopWords>(find.byType(PopWords)).toList();
  await _play(tester, 1.5);
  expect(find.byType(TapHint), findsOneWidget, reason: 'it went on by itself');
  expect(tester.widgetList<PopWords>(find.byType(PopWords)), words);
  await tester.tapAt(const Offset(200, 500));
  await tester.pump();
  expect(find.byType(TapHint), findsNothing);
}

/// The app starts moving, so it's opened without waiting for it to settle.
Future<void> _open(
  WidgetTester tester, {
  Object? extra,
  bool plan = false,
  Size? size,
}) async {
  await pumpAura(
    tester,
    startAt: Routes.intro,
    startExtra: extra,
    seed: plan ? _seed : null,
    settle: false,
    size: size,
  );
}

void main() {
  testWidgets('the opening goes from the treadmill to Josh\'s hello, a tap '
      'at a time', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester);
      expect(find.text('Skip'), findsNothing, reason: 'nothing yet');

      await _playTo(tester, _line('Want to get fit?'));
      expect(find.text('Skip'), findsOneWidget);
      for (final next in [
        _line('You have to work for it.'),
        _line('Every. Single. Day.'),
        _line('My bro is right.'),
        find.text('JEET'),
        _line('Get fit and you sleep better.'),
        _line('You move easier. You feel great.'),
        _line('It’s easy, just...'),
        _line('Whoa, whoa, whoa!'),
        find.text('SMACK!'),
        find.text('JOSH'),
      ]) {
        await _tapOn(tester);
        await _playTo(tester, next, atMost: 3);
      }
      expect(find.text('SMACK!'), findsNothing);
      await _playTo(tester, find.text('Let’s go'));
      expect(find.byType(TapHint), findsNothing);

      // His question comes up in front of him.
      await _play(tester, 0.6);
      await tester.tap(find.text('Let’s go'));
      await _play(tester, 1.5);
      await tester.tap(find.text('Lose fat'));
      await _playTo(tester, find.text('When were you born?'), atMost: 2);
      await tester.pumpWidget(const SizedBox());
    });
  });

  for (final (size, together) in const [
    (Size(411, 914), 3),
    (Size(360, 740), 2),
    (Size(360, 640), 1),
    (Size(320, 568), 1),
  ]) {
    testWidgets('${size.width.round()} by ${size.height.round()}: every good '
        'reason can be read, over what Jeet\'s saying', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await _open(tester, size: size);
        await _playTo(tester, _line('Want to get fit?'));
        while (_line('You move easier. You feel great.').evaluate().isEmpty) {
          await tester.tapAt(const Offset(200, 500));
          await _play(tester, 0.35);
        }
        final seen = <String, double>{};
        for (var t = 0.0; t < 3.2; t += 1 / 60) {
          await tester.pump(const Duration(microseconds: 16667));
          final cloud = tester.getRect(
            find.descendant(
              of: find.byType(StoryCloud),
              matching: find.byType(PopWords),
            ),
          );
          final perks = find.byType(Perk);
          expect(perks.evaluate().length, lessThanOrEqualTo(together));
          for (final perk in tester.widgetList<Perk>(perks)) {
            seen[perk.words] = (seen[perk.words] ?? 0) + 1 / 60;
            final pill = tester.getRect(find.text(perk.words));
            expect(pill.overlaps(cloud), isFalse, reason: perk.words);
          }
        }
        // There's time to read each, on a screen with room for one too.
        expect(seen['More energy'], greaterThan(1.2));
        expect(seen['Strong body'], greaterThan(1.2));
        expect(find.byType(Perk), findsNWidgets(together));

        // A quick tap leaves none behind for the next line.
        await tester.tapAt(const Offset(200, 500));
        await _playTo(tester, _line('It’s easy, just...'), atMost: 2);
        await _play(tester, 2);
        expect(find.byType(Perk), findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  testWidgets('Skip goes straight to his hello', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester);
      await _playTo(tester, find.text('Skip'));
      await tester.tap(find.text('Skip'));
      await _playTo(tester, find.text('Let’s go'), atMost: 4);
      expect(find.text('SMACK!'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  testWidgets('with animations removed, it starts at his hello', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(tester, startAt: Routes.intro, still: true);
      expect(find.text('JOSH'), findsOneWidget);
      expect(_line('Six quick questions, about a minute.'), findsOneWidget);
      await _tap(tester, 'Let’s go');
      expect(find.text('What’s your main goal?'), findsOneWidget);
    });
  });

  testWidgets('Jeet pushes Josh off, asks for a streak, and pulls the app '
      'down over it', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester, extra: true, plan: true);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(Scaffold).first),
      );
      await _playTo(tester, find.text('Skip'));
      await tester.tap(find.text('Skip'));
      await _playTo(tester, find.text('Let’s go'));
      await _play(tester, 0.6);
      await tester.tap(find.text('Let’s go'));
      await _playTo(tester, find.byType(PushWords), atMost: 1);
      await _tapOn(tester);
      await _tapOn(tester);

      // The streak, and what it's kept as.
      await _playTo(tester, find.text('Pick one!'), atMost: 2);
      await tester.tap(find.bySemanticsLabel('21 days'));
      await _play(tester, 0.4);
      await tester.tap(find.text('Let’s go!'));
      await _play(tester, 1);
      expect(container.read(streakGoalProvider), 21);

      // The app is on its way: built, but still above the screen.
      final shutter = container.read(shutterProvider);
      expect(shutter, isNotNull);
      expect(find.text('TODAY'), findsOneWidget);
      expect(tester.getTopLeft(find.text('TODAY')).dy, lessThan(0));
      await _play(tester, 3.5);
      expect(container.read(shutterProvider), isNull);
      expect(tester.getTopLeft(find.text('TODAY')).dy, greaterThan(0));
      expect(find.text('How long a streak?'), findsNothing);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Targets'));
      await tester.pumpAndSettle();
      expect(find.text('YOUR PLAN'), findsOneWidget);
    });
  });

  testWidgets('someone with a plan from before Josh gets the story once, '
      'without the questions', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester, extra: const StoryThen(Routes.today), plan: true);
      await _playTo(tester, _line('Want to get fit?'));
      expect(await StorySeen.already(), isFalse);
      await tester.tap(find.text('Skip'));
      await _playTo(tester, _line('New look, same plan.'), atMost: 4);
      expect(await StorySeen.already(), isTrue);

      await _playTo(tester, find.text('Let’s go'));
      await _play(tester, 0.6);
      await tester.tap(find.text('Let’s go'));
      await _playTo(tester, find.byType(PushWords), atMost: 1);
      await _tapOn(tester);
      await _tapOn(tester);
      await _playTo(tester, find.text('Pick one!'), atMost: 2);
      expect(find.text('What’s your main goal?'), findsNothing);
      await tester.tap(find.text('Let’s go!'));
      await _play(tester, 4.5);
      expect(tester.getTopLeft(find.text('TODAY')).dy, greaterThan(0));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('and then the page they’d have started on', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.intro,
        startExtra: const StoryThen(
          Routes.signIn,
          SignInArgs(reason: SignInReason.savePlan),
        ),
        seed: _seed,
        accounts: FakeAccountService(),
        remote: FakeSyncRemote(),
        still: true,
      );
      expect(_line('New look, same plan.'), findsOneWidget);
      await _tap(tester, 'Skip');
      expect(find.text('Save your plan'), findsOneWidget);
    });
  });

  testWidgets('Watch the intro again replays it and comes back', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(
        tester,
        startAt: Routes.targets,
        seed: _seed,
        accounts: FakeAccountService()
          ..signInAs(const Account(id: 'email-1', email: 'p@example.com')),
        remote: FakeSyncRemote(),
        still: true,
      );
      await tester.tap(find.byTooltip('Account'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Watch the intro again'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Watch the intro again');
      expect(find.text('JOSH'), findsOneWidget);
      expect(_line('Good to see you again.'), findsOneWidget);
      expect(find.text('Sign in'), findsNothing, reason: 'signed in already');

      // No questions this time, only the push and the streak.
      await _tap(tester, 'Let’s go');
      expect(find.text('What’s your main goal?'), findsNothing);
      expect(find.text('How long a streak?'), findsOneWidget);
      await _tap(tester, 'Let’s go!');
      expect(find.byTooltip('Account'), findsOneWidget);
      expect(find.text('YOUR PLAN'), findsOneWidget);
    });
  });
}
