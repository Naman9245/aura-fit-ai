import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/app_harness.dart';

Future<void> _tap(WidgetTester tester, Finder target) async {
  if (target.evaluate().isEmpty) {
    // Further down a list, not built yet.
    await tester.scrollUntilVisible(
      target,
      300,
      scrollable: find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last,
    );
  }
  await tester.ensureVisible(target.first);
  await tester.pumpAndSettle();
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

/// The page itself, not the row of days on it.
Finder _page() => find
    .byWidgetPredicate(
      (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
    )
    .last;

void main() {
  testWidgets('a gym plan: Sunday rest, Monday upper body, logged set by set', (
    tester,
  ) async {
    // testNow is a Sunday.
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.train,
        seed: (repo) => repo.saveProfile(
          ProfileAnswers(
            goal: GoalType.gainMuscle,
            birthDate: DateTime(1999, 1, 1),
            sex: Sex.male,
            heightCm: 175,
            weightKg: 70,
            activity: ActivityLevel.lightlyActive,
          ),
        ),
      );

      expect(find.text('Where do you train?'), findsOneWidget);
      await _tap(tester, find.text('At a gym'));
      await _tap(tester, find.text('A year or more'));
      await _tap(tester, find.text('4 days'));
      await _tap(tester, find.text('Build my plan'));

      // The big words are read out as one.
      expect(find.bySemanticsLabel(RegExp('REST DAY')), findsOneWidget);
      await tester.drag(_page(), const Offset(0, 900));
      await tester.pumpAndSettle();
      expect(find.text('Gym · 4 days a week'), findsOneWidget);

      await _tap(tester, find.bySemanticsLabel(RegExp('^monday')));
      expect(find.bySemanticsLabel(RegExp('UPPER BODY A')), findsOneWidget);
      expect(find.text('Machine Chest Press'), findsNothing);
      expect(find.text('Barbell Bench Press'), findsOneWidget);

      await _tap(tester, find.text('Do it today'));
      expect(find.textContaining('0 / '), findsOneWidget);

      await tester.tap(find.byTooltip('More kilos, set 1').first);
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Mark set 1 done').first);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('Skip rest'));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 / '), findsOneWidget);

      await _tap(tester, find.text('Finish early'));
      expect(find.bySemanticsLabel('Workout done'), findsOneWidget);
      await _tap(tester, find.text('Done'));

      final sessions = await tester.runAsync(
        () => db.select(db.workoutSessions).get(),
      );
      expect(sessions, hasLength(1));
      expect(sessions!.single.workoutKey, 'upper_a');
      expect(sessions.single.setsDone, 1);
      expect(sessions.single.sets, contains('"kg":2.5'));

      // Today, Sunday, now shows as done in the week, at the top.
      await tester.scrollUntilVisible(
        find.bySemanticsLabel('sunday, done, today'),
        -300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      expect(find.bySemanticsLabel('sunday, done, today'), findsOneWidget);
    });
  });

  testWidgets('your own routine: remove, swap, add, then Josh\'s plan again', (
    tester,
  ) async {
    // testNow is a Sunday.
    await withClock(Clock.fixed(testNow), () async {
      final db = await pumpAura(
        tester,
        startAt: Routes.train,
        seed: (repo) async {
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
        },
      );

      await _tap(tester, find.bySemanticsLabel(RegExp('^saturday')));
      expect(find.bySemanticsLabel(RegExp('LEG DAY')), findsOneWidget);
      await _tap(tester, find.text('Edit workout'));
      expect(find.text('Edit Leg Day'), findsOneWidget);
      expect(
        find.textContaining('For Wednesdays and Saturdays'),
        findsOneWidget,
      );

      await _tap(tester, find.byTooltip('Remove Leg Extension'));
      await _tap(tester, find.bySemanticsLabel('Swap Walking Lunge'));
      expect(find.text('Swap Walking Lunge'), findsOneWidget);
      await _tap(tester, find.text('Bulgarian Split Squat'));
      await _tap(tester, find.text('Add exercise'));
      await tester.enterText(
        find.widgetWithText(TextField, 'Search exercises'),
        'hip thrust',
      );
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Barbell Hip Thrust'));
      await _tap(tester, find.byTooltip('More sets of Barbell Hip Thrust'));
      await _tap(tester, find.text('Save changes'));

      await tester.drag(_page(), const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('LEG DAY')), findsOneWidget);
      expect(find.text('Leg Extension'), findsNothing);
      expect(find.text('Walking Lunge'), findsNothing);
      expect(find.text('Bulgarian Split Squat'), findsOneWidget);
      expect(find.text('Barbell Hip Thrust'), findsOneWidget);
      expect(find.textContaining('Edited by you'), findsOneWidget);
      final profile = await tester.runAsync(
        () => db.select(db.profiles).getSingle(),
      );
      expect(profile!.routine, contains('"hip_thrust"'));
      expect(profile.dirty, isTrue);

      // Wednesday's leg day changed too. The week is up at the top.
      await tester.scrollUntilVisible(
        find.bySemanticsLabel(RegExp('^wednesday')),
        -300,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .last,
      );
      await _tap(tester, find.bySemanticsLabel(RegExp('^wednesday')));
      expect(find.text('Barbell Hip Thrust'), findsOneWidget);

      await _tap(tester, find.text('Edit workout'));
      await _tap(tester, find.text('Josh’s plan'));
      await _tap(tester, find.text('Use Josh’s'));
      expect(find.text('Leg Extension'), findsOneWidget);
      expect(find.text('Barbell Hip Thrust'), findsNothing);
    });
  });
}
