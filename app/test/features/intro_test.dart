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

/// The app starts moving, so it's opened without waiting for it to settle.
Future<void> _open(
  WidgetTester tester, {
  Object? extra,
  bool plan = false,
}) async {
  await pumpAura(
    tester,
    startAt: Routes.intro,
    startExtra: extra,
    seed: plan ? _seed : null,
    settle: false,
  );
}

void main() {
  testWidgets('the opening plays from the treadmill to Josh\'s hello', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await _open(tester);
      expect(find.text('Skip'), findsNothing, reason: 'nothing yet');

      await _playTo(tester, _line('Want to get fit?'));
      expect(find.text('Skip'), findsOneWidget);
      await _playTo(tester, _line('Every. Single. Day.'));
      await _playTo(tester, _line('My bro is right.'));
      await _playTo(tester, find.text('JEET'));
      await _playTo(tester, find.byType(Perk));
      await _playTo(tester, _line('Whoa, whoa, whoa!'));
      await _playTo(tester, find.text('SMACK!'));
      await _playTo(tester, find.text('JOSH'));
      expect(find.text('SMACK!'), findsNothing);
      await _playTo(tester, find.text('Let’s go'));

      // His question comes up in front of him.
      await _play(tester, 0.6);
      await tester.tap(find.text('Let’s go'));
      await _play(tester, 1.5);
      await tester.tap(find.text('Lose fat'));
      await _playTo(tester, find.text('When were you born?'), atMost: 2);
      await tester.pumpWidget(const SizedBox());
    });
  });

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
      await _play(tester, 6);

      // The streak, and what it's kept as.
      expect(find.text('Pick one!'), findsOneWidget);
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
      await _play(tester, 6);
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
