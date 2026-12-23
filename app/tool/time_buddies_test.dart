// Writes the numbers the drawing code gets in a few poses, at the sizes they
// have on a phone 1240 pixels wide, for tool/time_buddies.py:
//
//   flutter test tool/time_buddies_test.dart
import 'dart:io';
import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('writes the poses', () {
    final lines = <String>[];
    void moment(String name, Who who, double ppm, void Function(Buddy) pose) {
      final buddy = Buddy(who, random: math.Random(1));
      pose(buddy);
      buddy.snap();
      for (var i = 0; i < 240; i++) {
        buddy.step(1 / 240);
      }
      buddy.pack();
      final lens = Lens(ox: 620, oy: 2000, ppm: ppm);
      final box = BuddyBrush.bounds(
        buddy,
        lens,
      ).intersect(const Rect.fromLTWH(0, 0, 1240, 2772));
      lines.add(
        [
          name,
          '${who.name}${buddy.geared ? '_gear' : ''}',
          box.width.round(),
          box.height.round(),
          lens.ox - box.left,
          lens.oy - box.top,
          1 / ppm,
          1 / ppm,
          1e6,
          1,
          1,
          ...buddy.packed,
        ].join(' '),
      );
    }

    moment('today', Who.josh, 289, (b) {});
    moment('start', Who.josh, 596, (b) => b.arms(Arms.up));
    moment('hello', Who.josh, 1141, (b) {});
    moment(
      'glass',
      Who.josh,
      954,
      (b) => b
        ..arms(Arms.out)
        ..flat = 0.2,
    );
    moment('jeet', Who.jeet, 388, (b) => b.arms(Arms.hips));
    moment(
      'lifting',
      Who.josh,
      420,
      (b) => b
        ..band = true
        ..gear = Gear.dumbbell
        ..gearHand = 1
        ..arm(1, const V3(0.56, 0.98, 0.40), point: V3.up),
    );
    File('build/time_buddies/moments.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('${lines.join('\n')}\n');
  });
}
