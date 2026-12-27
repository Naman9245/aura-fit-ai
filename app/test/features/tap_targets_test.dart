import 'package:aurafit/core/router.dart';
import 'package:aurafit/features/shell/diary.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/accessibility.dart';

/// The week and month give each day its full seventh of the row. The only
/// other narrow controls left are the workout steppers (finding 49).
class _NarrowTargets extends MinimumTapTargetGuideline {
  _NarrowTargets(this.route, this.width)
    : super(size: const Size.square(48), link: 'Android tap targets');

  final String route;
  final double width;

  @override
  bool shouldSkipNode(SemanticsNode node) {
    if (super.shouldSkipNode(node)) return true;
    final data = node.getSemanticsData();
    final cell = switch (route) {
      Routes.train when RegExp(r'^[a-z]+day,').hasMatch(data.label) =>
        (width - 26) / 7,
      Routes.progress when RegExp(r'^\d+ November\b').hasMatch(data.label) =>
        (width - 50) / 7,
      Routes.workout
          when RegExp(r'^(Fewer|More) (reps|time|kilos), set \d+$')
              .hasMatch(data.tooltip) =>
        36.0,
      _ => null,
    };
    return cell != null &&
        node.rect.width >= cell - 0.001 &&
        node.rect.height >= 48;
  }
}

Future<void> _check(WidgetTester tester, String route, Size size) async {
  final result = await androidTapTargetGuideline.evaluate(tester);
  if (result.passed) return;
  final checked = await _NarrowTargets(route, size.width).evaluate(tester);
  expect(checked.passed, isTrue, reason: checked.reason);
}

void main() {
  for (final width in [360.0, 411.0]) {
    testWidgets('set controls and Swap line up with the exercise at $width', (
      tester,
    ) async {
      await withClock(Clock.fixed(workoutDay), () async {
        await openScreen(tester, Routes.train, Size(width, 740));
        await tapVisible(tester, find.text('Edit workout'));
        final title = find.text('Seated Dumbbell Shoulder Press');
        final sets = find.ancestor(
          of: find.text('3 sets').first,
          matching: find.byType(StepKeys),
        );
        final swap = find.ancestor(
          of: find.text('Swap').first,
          matching: find.byWidgetPredicate((w) => w is TextButton),
        );
        expect(
          tester.getTopLeft(sets).dx,
          closeTo(tester.getTopLeft(title).dx, 0.1),
        );
        // 16 outside the card and 10 inside it.
        expect(tester.getTopRight(swap).dx, closeTo(width - 26, 0.1));
        expect(
          tester.getCenter(swap).dy,
          closeTo(tester.getCenter(sets).dy, 0.1),
        );
      });
    });
  }

  for (final size in const [Size(360, 740), Size(320, 640)]) {
    for (final route in [
      ...tabs,
      Routes.logMeal,
      Routes.signIn,
      Routes.targets,
      Routes.editDetails,
      Routes.editWorkout,
      Routes.workout,
    ]) {
      testWidgets('Android tap targets on $route at $size', (tester) async {
        await withClock(Clock.fixed(workoutDay), () async {
          final training =
              route == Routes.editWorkout || route == Routes.workout;
          await openScreen(tester, training ? Routes.train : route, size);
          if (training) {
            await tapVisible(
              tester,
              find.text(
                route == Routes.workout ? 'Start workout' : 'Edit workout',
              ),
            );
            expect(
              route == Routes.workout
                  ? find.bySemanticsLabel('Mark set 1 done')
                  : find.byType(StepKeys),
              findsWidgets,
            );
          }
          await _check(tester, route, size);
          if (route == Routes.progress) {
            // The row can start behind the tab bar on a short phone.
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -240),
            );
            await tester.pumpAndSettle();
            for (final name in ['Water', 'Steps', 'Weight']) {
              final need = find.bySemanticsLabel(
                RegExp('^$name, (not )?logged'),
              );
              final box = tester.getSize(need);
              expect(
                box.height,
                greaterThanOrEqualTo(48),
                reason: '$name $box',
              );
              expect(box.width, greaterThanOrEqualTo(48), reason: '$name $box');
            }
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -400),
            );
            await tester.pumpAndSettle();
            await _check(tester, route, size);
          }
          if (route == Routes.today) {
            await tester.tap(find.byTooltip(RegExp('^Account')).first);
            await tester.pumpAndSettle();
            expect(find.text('My details'), findsOneWidget);
            await _check(tester, route, size);
          }
          if (route == Routes.logMeal) {
            await tester.enterText(find.byType(TextField).first, 'egg');
            await tester.pumpAndSettle();
            await tapVisible(tester, find.text('Egg'));
            expect(find.byTooltip('More eggs'), findsOneWidget);
            await _check(tester, route, size);
          }
        });
      });
    }

    testWidgets('outside edges select just one day or the streak at $size', (
      tester,
    ) async {
      await withClock(Clock.fixed(workoutDay), () async {
        await openScreen(tester, Routes.today, size);
        final day = find.byType(DaySwitch);
        final pill = tester.getRect(day);
        await tester.tapAt(pill.topLeft + const Offset(1, 1));
        await tester.pumpAndSettle();
        expect(tester.widget<DaySwitch>(day).isToday, isFalse);
        expect(find.byType(BottomSheet), findsNothing);
        final streak = find.bySemanticsLabel(RegExp('-day streak,'));
        final box = tester.getRect(streak);
        expect(box.height, greaterThanOrEqualTo(48));
        await tester.tapAt(box.topCenter + const Offset(0, 1));
        await tester.pumpAndSettle();
        expect(find.text('PROGRESS'), findsOneWidget);
        expect(find.byType(BottomSheet), findsNothing);
      });
    });
  }

  testWidgets('the last point of plus adds exactly one', (tester) async {
    var less = 0;
    var more = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: StepKeys(
              value: '2',
              less: 'Less',
              more: 'More',
              onLess: () => less++,
              onMore: () => more++,
            ),
          ),
        ),
      ),
    );
    final box = tester.getRect(find.byType(StepKeys));
    await tester.tapAt(box.bottomRight - const Offset(47, 1));
    await tester.pumpAndSettle();
    expect((less, more), (0, 1));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  });
}
