import 'package:aurafit/widgets/josh.dart';
import 'package:aurafit/widgets/josh_rig.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _frame(Widget child, {bool still = true}) => MediaQuery(
  data: MediaQueryData(disableAnimations: still),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

/// The pose Josh is drawn in right now.
JoshPose _pose(WidgetTester tester) {
  final paint = tester.widget<CustomPaint>(
    find.descendant(of: find.byType(Josh), matching: find.byType(CustomPaint)),
  );
  return (paint.painter! as JoshRigPainter).pose;
}

void main() {
  test('Josh grows at 5, 15, 30, 45, 60 and 90 days of streak', () {
    expect(JoshGrowth.forStreak(0), JoshGrowth.day1);
    expect(JoshGrowth.forStreak(5), JoshGrowth.day5);
    expect(JoshGrowth.forStreak(15), JoshGrowth.day15);
    expect(JoshGrowth.forStreak(30), JoshGrowth.day30);
    expect(JoshGrowth.forStreak(45), JoshGrowth.day45);
    expect(JoshGrowth.forStreak(60), JoshGrowth.day60);
    expect(JoshGrowth.forStreak(90), JoshGrowth.day90);
  });

  testWidgets('every look and mood draws, and says what it shows', (
    tester,
  ) async {
    for (final stage in JoshGrowth.values) {
      for (final mood in JoshMood.values) {
        await tester.pumpWidget(
          _frame(Josh(mood: mood, stage: stage, width: 120)),
        );
        expect(tester.takeException(), isNull);
        expect(find.bySemanticsLabel(joshLabel(mood, stage)), findsOneWidget);
      }
    }
    expect(
      joshLabel(JoshMood.fired, JoshGrowth.day90),
      'Josh the bear, in beast mode, fists up, ready to go',
    );
    expect(
      joshLabel(JoshMood.happy, JoshGrowth.day1, move: JoshMove.coach),
      'Josh the bear, a cub, coaching with his clipboard',
    );
  });

  testWidgets('a screen can pick his move', (tester) async {
    await tester.pumpWidget(
      _frame(const Josh(mood: JoshMood.happy, move: JoshMove.coach)),
    );
    expect(_pose(tester).clipboard, 1);
  });

  testWidgets('he stands still when the phone asks for less motion', (
    tester,
  ) async {
    await tester.pumpWidget(_frame(const Josh(mood: JoshMood.proud)));
    expect(tester.hasRunningAnimations, isFalse);
    // Still, he holds his move's resting pose: not mid-jump.
    expect(_pose(tester).y, 0);
    expect(_pose(tester).right.hand, JoshHand.fist);

    await tester.pumpWidget(
      _frame(const Josh(mood: JoshMood.happy), still: false),
    );
    expect(tester.hasRunningAnimations, isTrue);
    // Leave him still again so the test ends with nothing ticking.
    await tester.pumpWidget(_frame(const Josh(mood: JoshMood.happy)));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('on a tab he moves for a while, rests, and wakes when tapped', (
    tester,
  ) async {
    Widget josh(JoshMood mood) => _frame(
      Josh(mood: mood, playFor: const Duration(seconds: 2)),
      still: false,
    );
    await tester.pumpWidget(josh(JoshMood.happy));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.tap(find.byType(Josh));
    await tester.pump();
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);

    // A new mood, like reaching the protein target, wakes him too, and he
    // finishes his cheer on his feet with his fist up.
    await tester.pumpWidget(josh(JoshMood.proud));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
    expect(_pose(tester).y, closeTo(0, 1e-6));
    expect(_pose(tester).right.hand, JoshHand.fist);
  });

  testWidgets('his height follows his width', (tester) async {
    await tester.pumpWidget(
      _frame(const Josh(mood: JoshMood.calm, width: 100)),
    );
    final size = tester.getSize(find.byType(CustomPaint).last);
    expect(size.width, 100);
    expect(size.height, closeTo(115, 0.001));
  });
}
