import 'package:aurafit/widgets/josh.dart';
import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _frame(Widget child, {bool still = true}) => MediaQuery(
  data: MediaQueryData(disableAnimations: still),
  child: Directionality(
    textDirection: TextDirection.ltr,
    child: Center(child: child),
  ),
);

/// The clip Josh is playing.
JoshClip _clip(WidgetTester tester) =>
    tester.widget<JoshClipView>(find.byType(JoshClipView)).clip;

void main() {
  test('Josh grows at 5, 15, 30, 45, 60 and 90 days of streak', () {
    expect(JoshGrowth.forStreak(0), JoshGrowth.day1);
    expect(JoshGrowth.forStreak(4), JoshGrowth.day1);
    expect(JoshGrowth.forStreak(5), JoshGrowth.day5);
    expect(JoshGrowth.forStreak(15), JoshGrowth.day15);
    expect(JoshGrowth.forStreak(30), JoshGrowth.day30);
    expect(JoshGrowth.forStreak(45), JoshGrowth.day45);
    expect(JoshGrowth.forStreak(60), JoshGrowth.day60);
    expect(JoshGrowth.forStreak(90), JoshGrowth.day90);
    expect(JoshGrowth.forStreak(400), JoshGrowth.day90);
  });

  test('each look shows off in its own pose, and he never shrinks', () {
    for (final look in JoshGrowth.values) {
      expect(hasJoshClip(look.build, look.signature), isTrue, reason: '$look');
    }
    expect({
      for (final look in JoshGrowth.values) look.signature,
    }, hasLength(JoshGrowth.values.length));
    for (var i = 1; i < JoshGrowth.values.length; i++) {
      expect(
        JoshGrowth.values[i].build.index,
        greaterThanOrEqualTo(JoshGrowth.values[i - 1].build.index),
      );
    }
  });

  test('every mood, and coaching and walking, play in every build', () {
    for (final build in JoshBuild.values) {
      for (final move in [
        for (final mood in JoshMood.values) mood.move,
        JoshMove.coach,
        JoshMove.walk,
      ]) {
        expect(hasJoshClip(build, move), isTrue, reason: '$build $move');
      }
    }
    // A pose a build doesn't have falls back to standing.
    expect(
      joshClip(JoshBuild.cub, JoshMove.motivated),
      joshClip(JoshBuild.cub, JoshMove.idle),
    );
  });

  testWidgets('every look and mood plays its clip and says what it shows', (
    tester,
  ) async {
    for (final stage in JoshGrowth.values) {
      for (final mood in JoshMood.values) {
        await tester.pumpWidget(
          _frame(Josh(mood: mood, stage: stage, width: 120)),
        );
        expect(tester.takeException(), isNull);
        expect(_clip(tester), joshClip(stage.build, mood.move));
        expect(find.bySemanticsLabel(joshLabel(mood, stage)), findsOneWidget);
      }
    }
    expect(
      joshLabel(JoshMood.fired, JoshGrowth.day90),
      'Josh the panda, in beast mode, punching the air',
    );
    expect(
      joshLabel(JoshMood.happy, JoshGrowth.day1, move: JoshMove.coach),
      'Josh the panda, a cub, coaching with his clipboard',
    );
  });

  testWidgets('a screen can pick his move', (tester) async {
    await tester.pumpWidget(
      _frame(
        const Josh(
          mood: JoshMood.happy,
          stage: JoshGrowth.day45,
          move: JoshMove.coach,
        ),
      ),
    );
    expect(_clip(tester), joshClip(JoshBuild.strong, JoshMove.coach));
  });

  testWidgets('he stands still when the phone asks for less motion', (
    tester,
  ) async {
    await tester.pumpWidget(_frame(const Josh(mood: JoshMood.proud)));
    expect(tester.hasRunningAnimations, isFalse);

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

    // A new mood, like reaching the protein target, wakes him too.
    await tester.pumpWidget(josh(JoshMood.proud));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  test('he always stops on his resting frame, never mid-jump', () {
    for (final clip in allJoshClips) {
      for (final from in [0.0, 0.37, 5.2, 13.9]) {
        final to = JoshClipView.playUntil(
          clip,
          from: from,
          playFor: const Duration(seconds: 8),
        );
        expect(to, greaterThanOrEqualTo(from + 8));
        expect(to, lessThan(from + 8 + clip.seconds + 1e-9));
        expect(clip.frameAt(to), clip.rest, reason: '$clip from $from');
      }
    }
  });

  testWidgets('his height follows his width', (tester) async {
    await tester.pumpWidget(
      _frame(const Josh(mood: JoshMood.calm, width: 100)),
    );
    final size = tester.getSize(find.byType(JoshClipView));
    expect(size.width, 100);
    expect(size.height, closeTo(115, 0.001));
  });

  testWidgets('shows his resting frame once it is decoded', (tester) async {
    JoshFrames.debugReset();
    final clip = joshClip(JoshBuild.toned, JoshMove.idle);
    await tester.runAsync(() => JoshFrames.warm([clip]));
    final rest = JoshFrames.cachedRest(clip)!;
    expect(rest.width, clip.width);
    expect(rest.height, clip.height);

    await tester.pumpWidget(
      _frame(const Josh(mood: JoshMood.calm, stage: JoshGrowth.day15)),
    );
    expect(tester.widget<RawImage>(find.byType(RawImage)).image, isNotNull);
  });
}
