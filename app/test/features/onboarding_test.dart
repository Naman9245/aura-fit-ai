import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:aurafit/widgets/choice_card.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

Future<void> _tap(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

/// Josh's hello, then his first question.
Future<AppDatabase> _start(WidgetTester tester) async {
  final db = await pumpAura(tester, startAt: Routes.onboarding, still: true);
  await _tap(tester, 'Let’s go');
  expect(find.text('What’s your main goal?'), findsOneWidget);
  return db;
}

Future<void> _continue(WidgetTester tester) => _tap(tester, 'Continue');

bool _continueEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.widgetWithText(FilledButton, 'Continue'))
        .onPressed !=
    null;

/// Taps [keys] on the page's own number keys: "x" deletes.
Future<void> _keys(WidgetTester tester, String keys) async {
  for (final key in keys.split('')) {
    final label = switch (key) {
      'x' => 'Delete',
      '.' => 'Point',
      _ => key,
    };
    await tester.tap(find.bySemanticsLabel(label).last);
    await tester.pumpAndSettle();
  }
}

/// Taps a box to change it.
Future<void> _box(WidgetTester tester, String name) async {
  await tester.tap(find.bySemanticsLabel(RegExp('^$name, ')));
  await tester.pumpAndSettle();
}

String _in(WidgetTester tester, String name) =>
    tester.getSemantics(find.bySemanticsLabel(RegExp('^$name, '))).label;

/// Through the first three questions.
Future<AppDatabase> _toBody(WidgetTester tester, {String sex = 'Male'}) async {
  final db = await _start(tester);
  await _tap(tester, 'Lose fat');
  await _keys(tester, '01011995');
  await _continue(tester);
  await _tap(tester, sex);
  expect(find.text('Your height and weight'), findsOneWidget);
  return db;
}

void main() {
  testWidgets('the 889 kcal case ends at 1,200 kcal, and says why', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await _start(tester);
      // An answer brings the next question by itself.
      await _tap(tester, 'Lose fat');

      expect(find.text('When were you born?'), findsOneWidget);
      expect(_continueEnabled(tester), isFalse);
      // The keys move on to the month and the year by themselves.
      await _keys(tester, '1051996');
      expect(find.text('10 May 1996: you’re 30.'), findsOneWidget);
      await _continue(tester);

      await _tap(tester, 'Female');
      await _keys(tester, '15550');
      expect(find.text('5 ft 1 in, 110 lb'), findsOneWidget);
      await _continue(tester);

      await _tap(tester, 'Mostly sitting');

      // The last question. It goes straight to the plan.
      await _tap(tester, 'Vegetarian');
      expect(find.text('YOUR PLAN'), findsOneWidget);
      expect(find.text('To lose fat'), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('1,200 kilocalories a day')),
        findsOneWidget,
      );
      expect(find.text('Raised to the safe minimum'), findsOneWidget);
      expect(
        find.textContaining('The formula gave 1,111 kcal'),
        findsOneWidget,
      );
      expect(find.text('90'), findsOneWidget, reason: '1.8 g × 50 kg');
      expect(find.text('1.75'), findsOneWidget, reason: '35 ml × 50 kg');
      expect(find.text('8,000'), findsOneWidget);
      // When to see a doctor is on the plan itself.
      expect(find.textContaining('isn’t a medical device'), findsOneWidget);

      // Jeet asks for a streak, and the app opens.
      await _tap(tester, 'Start my journey');
      expect(find.text('How long a streak?'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('60 days'));
      await tester.pumpAndSettle();
      await _tap(tester, 'Let’s go!');
      expect(find.text('TODAY'), findsOneWidget);

      await _tap(tester, 'Targets');
      await _tap(tester, 'How we calculated this');
      expect(
        find.textContaining('1,111 kcal is below 1,200 kcal'),
        findsOneWidget,
      );
      expect(
        find.text('10 × 50 kg + 6.25 × 155 cm − 5 × 30 years − 161'),
        findsOneWidget,
      );
      // Google Play's health policy: the screen says it isn't medical advice.
      await tester.scrollUntilVisible(
        find.textContaining('not medical advice'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('not medical advice'), findsOneWidget);

      final goal = await tester.runAsync(ProfileRepository(db).activeGoal);
      expect(goal!.caloriesKcal, 1200);
      final profile = await tester.runAsync(ProfileRepository(db).profile);
      expect(profile!.dietType, DietType.veg);
      expect(profile.trainingPlace, isNull);
    });
  });

  group('birth date', () {
    testWidgets('refuses anyone under 18', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await _start(tester);
        await _tap(tester, 'Lose fat');

        await _keys(tester, '23112008');
        expect(find.text('AURA is for adults, 18 and over.'), findsOneWidget);
        expect(_continueEnabled(tester), isFalse);

        // Their 18th birthday was yesterday.
        await _box(tester, 'Day');
        await _keys(tester, '21');
        expect(find.text('21 November 2008: you’re 18.'), findsOneWidget);
        expect(_continueEnabled(tester), isTrue);
      });
    });

    testWidgets('refuses a date that doesn\'t exist', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await _start(tester);
        await _tap(tester, 'Lose fat');

        await _keys(tester, '3121999');
        expect(find.text('That date doesn’t exist.'), findsOneWidget);
        expect(_continueEnabled(tester), isFalse);
      });
    });
  });

  testWidgets('height and weight must be in range', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _toBody(tester, sex: 'I’d rather not say');

      await _keys(tester, '30070.5');
      expect(find.text('Height is between 120 and 230 cm.'), findsOneWidget);
      expect(_continueEnabled(tester), isFalse);

      // A box that's tapped can be typed over, point and all.
      await _box(tester, 'Height');
      await _keys(tester, '172.5');
      expect(_in(tester, 'Height'), 'Height, 172.5');
      expect(_continueEnabled(tester), isTrue);

      // Only one decimal place goes in.
      await _box(tester, 'Weight');
      await _keys(tester, '70.55');
      expect(_in(tester, 'Weight'), 'Weight, 70.5');
      await _keys(tester, 'xxxx');
      expect(_in(tester, 'Weight'), 'Weight, empty');
      expect(_continueEnabled(tester), isFalse);
      await _keys(tester, '71');

      // Switching to feet and inches carries the height across.
      await _tap(tester, 'Use feet');
      expect(find.text('172.5 cm, 157 lb'), findsOneWidget);
      expect(_continueEnabled(tester), isTrue);
    });
  });

  testWidgets('a point typed after moving on goes with the height', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      await _toBody(tester);
      // 172 fills the box, so the keys have already moved to the weight.
      await _keys(tester, '172.5');
      expect(_in(tester, 'Height'), 'Height, 172.5');
      expect(_in(tester, 'Weight'), 'Weight, empty');
    });
  });

  testWidgets('height can be given in feet and inches', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await _toBody(tester);
      await _tap(tester, 'Use feet');

      await _keys(tester, '51370');
      expect(find.text('Inches go up to 11.'), findsOneWidget);
      expect(_continueEnabled(tester), isFalse);

      await _box(tester, 'Inches');
      await _keys(tester, '7');
      expect(find.text('170.2 cm, 154 lb'), findsOneWidget);
      await _continue(tester);
      await _tap(tester, 'Mostly sitting');
      await _tap(tester, 'Skip this one');
      expect(find.text('YOUR PLAN'), findsOneWidget);

      final profile = await tester.runAsync(
        () => db.select(db.profiles).getSingle(),
      );
      expect(profile!.heightCm, 170.2);
      expect(profile.dietType, isNull);
    });
  });

  testWidgets('going back keeps the answers', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await _start(tester);
      await _tap(tester, 'Gain muscle');
      await _keys(tester, '1431998');
      await _continue(tester);
      expect(find.text('What’s your sex?'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('14 March 1998: you’re 28.'), findsOneWidget);

      // The phone's back button steps back too.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('What’s your main goal?'), findsOneWidget);
      expect(
        tester
            .widget<ChoiceCard>(find.widgetWithText(ChoiceCard, 'Gain muscle'))
            .selected,
        isTrue,
        reason: 'Gain muscle is kept',
      );

      // And from the first question, back to his hello.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Let’s go'), findsOneWidget);
    });
  });

  group('with targets saved', () {
    Future<void> seed(ProfileRepository repo) => repo.saveProfile(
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

    testWidgets('the app opens on them', (tester) async {
      await withClock(Clock.fixed(testNow), () async {
        await pumpAura(tester, startAt: Routes.targets, seed: seed);

        expect(find.text('YOUR PLAN'), findsOneWidget);
        expect(find.text('To lose fat'), findsOneWidget);
        expect(
          find.bySemanticsLabel(RegExp('1,200 kilocalories a day')),
          findsOneWidget,
        );
      });
    });

    testWidgets(
      'changing a detail on one screen recalculates targets and keeps the old goal',
      (tester) async {
        await withClock(Clock.fixed(testNow), () async {
          final db = await pumpAura(
            tester,
            startAt: Routes.targets,
            seed: seed,
          );

          await _tap(tester, 'Change my details');
          expect(find.text('My details'), findsOneWidget);
          await _tap(tester, '50 kg');
          // Tapping the number on the wheel types an exact one.
          await tester.tap(find.text('50.0'));
          await tester.pumpAndSettle();
          await tester.enterText(find.byType(TextField), '60');
          await tester.pumpAndSettle();
          await _tap(tester, 'Set');
          await _tap(tester, 'Save weight');

          await tester.pageBack();
          await tester.pumpAndSettle();
          // Still down at the button. The new numbers are at the top.
          await tester.drag(find.text('Weekend flex'), const Offset(0, 800));
          await tester.pumpAndSettle();
          expect(find.text('YOUR PLAN'), findsOneWidget);
          expect(find.text('108'), findsOneWidget, reason: '1.8 g × 60 kg');
          final goals = await tester.runAsync(() => db.select(db.goals).get());
          expect(goals, hasLength(2));
          expect(goals!.where((g) => g.endedAt == null), hasLength(1));
        });
      },
    );
  });
}
