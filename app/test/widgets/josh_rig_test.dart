import 'dart:ui' as ui;

import 'package:aurafit/widgets/josh_moves.dart';
import 'package:aurafit/widgets/josh_rig.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('his looks', () {
    test('follow the streak, from day 1 to day 90 and on', () {
      expect(JoshGrowth.forStreak(0), JoshGrowth.day1);
      expect(JoshGrowth.forStreak(4), JoshGrowth.day1);
      expect(JoshGrowth.forStreak(5), JoshGrowth.day5);
      expect(JoshGrowth.forStreak(14), JoshGrowth.day5);
      expect(JoshGrowth.forStreak(15), JoshGrowth.day15);
      expect(JoshGrowth.forStreak(44), JoshGrowth.day30);
      expect(JoshGrowth.forStreak(89), JoshGrowth.day60);
      expect(JoshGrowth.forStreak(90), JoshGrowth.day90);
      expect(JoshGrowth.forStreak(400), JoshGrowth.day90);
    });

    test('get fitter at every step, and wristbands come on', () {
      for (var i = 1; i < JoshGrowth.values.length; i++) {
        expect(
          JoshGrowth.values[i].fit,
          greaterThan(JoshGrowth.values[i - 1].fit),
        );
      }
      expect(JoshGrowth.day5.wristbands, isNull);
      expect(JoshGrowth.day15.wristbands, JoshColors.red);
      expect(JoshGrowth.day45.wristbands, JoshColors.band);
    });

    test('each has its own move, as on the growth sheet', () {
      expect({
        for (final g in JoshGrowth.values) g.signature,
      }, hasLength(JoshGrowth.values.length));
    });
  });

  group('his moves', () {
    test('loop: the end of each is where it starts', () {
      for (final move in JoshMove.values) {
        // Walking in happens once; his wave after it loops.
        if (move == JoshMove.arrive) continue;
        final start = move.at(0);
        final end = move.at(move.period);
        expect(end.right.shoulder, closeTo(start.right.shoulder, 1e-6));
        expect(end.left.elbow, closeTo(start.left.elbow, 1e-6));
        expect(end.y, closeTo(start.y, 1e-6));
        expect(end.leftLeg.hip, closeTo(start.leftLeg.hip, 1e-6));
      }
    });

    test('he walks in from the left, then waves', () {
      expect(JoshMove.arrive.at(0).x, lessThan(-100));
      expect(JoshMove.arrive.at(0).turn, greaterThan(0));
      final waving = JoshMove.arrive.at(JoshMove.arrive.rest);
      expect(waving.x, 0);
      expect(waving.turn, 0);
      expect(waving.right.shoulder, greaterThan(2));
    });

    test('he rests in a pose worth holding', () {
      // The cheer ends with his fist in the air, his feet on the ground.
      final cheer = JoshMove.cheer.at(JoshMove.cheer.rest);
      expect(cheer.y, 0);
      expect(cheer.right.hand, JoshHand.fist);
      expect(JoshMove.coach.at(JoshMove.coach.rest).clipboard, 1);
      expect(JoshMove.lift.at(JoshMove.lift.rest).dumbbell, 1);
    });

    test('he blinks and breathes as he goes', () {
      final blinks = [
        for (var t = 0.0; t < 4; t += 1 / 30) JoshMove.idle.at(t).blink,
      ];
      expect(blinks.where((b) => b > 0.5), isNotEmpty);
      expect(blinks.where((b) => b == 0).length, greaterThan(100));
      expect(
        JoshMove.idle.at(1.4).breath,
        greaterThan(JoshMove.idle.at(0).breath),
      );
    });

    test('the cheer jumps him up, with sparkles at the top', () {
      final top = JoshMove.cheer.at(0.78);
      expect(top.y, lessThan(-30));
      expect(top.sparkles, 1);
      expect(top.eyes, JoshEyes.happy);
      expect(JoshMove.cheer.at(0).y, 0);
    });

    test('the coach holds his clipboard the whole way through', () {
      for (var t = 0.0; t < JoshMove.coach.period; t += 0.2) {
        expect(JoshMove.coach.at(t).clipboard, 1);
      }
      final hands = {
        for (var t = 0.0; t < JoshMove.coach.period; t += 0.1)
          JoshMove.coach.at(t).right.hand,
      };
      expect(
        hands,
        containsAll([
          JoshHand.paw,
          JoshHand.point,
          JoshHand.open,
          JoshHand.thumb,
        ]),
      );
    });

    test('his face changes halfway between two poses', () {
      const a = JoshPose();
      const b = JoshPose(eyes: JoshEyes.happy, mouth: JoshMouth.laugh, y: -10);
      expect(JoshPose.lerp(a, b, 0.4).eyes, JoshEyes.open);
      expect(JoshPose.lerp(a, b, 0.6).mouth, JoshMouth.laugh);
      expect(JoshPose.lerp(a, b, 0.5).y, -5);
    });
  });

  test('a straight leg reaches the ground; a bent one comes up', () {
    expect(const JoshLeg(0).reach, JoshRig.legReach);
    expect(const JoshLeg(-0.8, -1.15).reach, lessThan(JoshRig.legReach));
  });

  test('draws every look in every move without trouble', () {
    for (final growth in JoshGrowth.values) {
      for (final move in JoshMove.values) {
        for (final t in [0.0, 0.4, 0.8, 1.3]) {
          final recorder = ui.PictureRecorder();
          JoshRig(move.at(t), growth).paint(Canvas(recorder));
          recorder.endRecording().dispose();
        }
      }
    }
  });

  testWidgets('draws in a box of any size', (tester) async {
    await tester.pumpWidget(
      Center(
        child: CustomPaint(
          size: const Size(120, 138),
          painter: JoshRigPainter(pose: JoshMove.wave.at(0.3)),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
