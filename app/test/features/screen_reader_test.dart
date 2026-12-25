import 'dart:ui' show Tristate;

import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/features/shell/app_shell.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

/// The buttons a screen reader finds on the page and can't press. They look
/// and work like any other for a finger, so only this shows them.
List<String> _dead(WidgetTester tester) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.getSemanticsData() case final data
        when data.flagsCollection.isButton &&
            data.flagsCollection.isEnabled != Tristate.isFalse &&
            !data.hasAction(SemanticsAction.tap))
      data.label,
];

/// Double-taps what a screen reader calls [label], as it does.
Future<void> _press(WidgetTester tester, Pattern label) async {
  tester.semantics.tap(find.semantics.byLabel(label).first);
  await tester.pumpAndSettle();
}

Future<void> _plan(ProfileRepository repo) async {
  await repo.saveProfile(
    ProfileAnswers(
      goal: GoalType.gainMuscle,
      birthDate: DateTime(1999, 1, 1),
      sex: Sex.male,
      heightCm: 175,
      weightKg: 70,
      activity: ActivityLevel.lightlyActive,
    ),
  );
  await repo.saveTraining(
    place: TrainingPlace.gym,
    days: 6,
    experience: Experience.intermediate,
  );
}

void main() {
  testWidgets('each tab opens from a screen reader, and only once', (
    tester,
  ) async {
    final opened = <AppTab>[];
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            bottomNavigationBar: AuraTabBar(
              current: opened.lastOrNull ?? AppTab.today,
              onSelect: (tab) => setState(() => opened.add(tab)),
            ),
          ),
        ),
      ),
    );
    for (final tab in [AppTab.food, AppTab.train, AppTab.progress]) {
      opened.clear();
      await _press(tester, tab.label);
      expect(opened, [tab]);
      expect(
        tester.getSemantics(find.bySemanticsLabel(tab.label)),
        isSemantics(label: tab.label, isButton: true, isSelected: true),
      );
    }
    // Each is read out once, and the bar itself isn't a thing to scroll.
    final read = [
      for (final node in tester.semantics.simulatedAccessibilityTraversal())
        node.label,
    ];
    expect(read, [for (final tab in AppTab.values) tab.label]);
  });

  testWidgets('every button on the four tabs can be pressed', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      await pumpAura(tester, startAt: Routes.today, seed: _plan);
      for (final tab in AppTab.values) {
        await _press(tester, tab.label);
        expect(_dead(tester), isEmpty, reason: 'on ${tab.label}');
      }
    });
  });

  testWidgets('a workout can be done from a screen reader', (tester) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(tester, startAt: Routes.train, seed: _plan);
      await _press(tester, RegExp('^monday'));
      await _press(tester, 'Do it today');
      expect(_dead(tester), isEmpty);
      await _press(tester, 'Mark set 1 done');
      expect(find.bySemanticsLabel('Set 1 done'), findsOne);
      await _press(tester, 'Skip rest');
      await _press(tester, 'Finish early');
      expect(find.bySemanticsLabel('Workout done'), findsOne);
      final sessions = await tester.runAsync(
        () => db.select(db.workoutSessions).get(),
      );
      expect(sessions!.single.setsDone, 1);
    });
  });

  testWidgets('the questions can be answered from a screen reader', (
    tester,
  ) async {
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.onboarding,
        still: true,
      );
      await _press(tester, 'Let’s go');
      await _press(tester, RegExp('^Lose fat'));
      expect(_dead(tester), isEmpty, reason: 'on the birth date');
      for (final key in '01051996'.split('')) {
        await _press(tester, key);
      }
      await _press(tester, 'Continue');
      await _press(tester, RegExp('^Female'));
      expect(_dead(tester), isEmpty, reason: 'on the height and weight');
      await _press(tester, RegExp('^Weight, '));
      for (final key in '50'.split('')) {
        await _press(tester, key);
      }
      await _press(tester, RegExp('^Height, '));
      for (final key in '155'.split('')) {
        await _press(tester, key);
      }
      await _press(tester, 'Continue');
      await _press(tester, RegExp('^Mostly sitting'));
      await _press(tester, RegExp('^Vegetarian'));
      await _press(tester, 'Start my journey');
      expect(_dead(tester), isEmpty, reason: 'on the streak');
      await _press(tester, '60 days');
      await _press(tester, 'Let’s go!');
      expect(find.text('TODAY'), findsOne);
      final goal = await tester.runAsync(ProfileRepository(db).activeGoal);
      expect(goal!.caloriesKcal, 1200);
    });
  });
}
