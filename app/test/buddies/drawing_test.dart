import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

// What the drawing code makes of them, looked at pixel by pixel.
void main() {
  setUp(() => BuddyArt.unavailable = false);
  tearDown(() => BuddyArt.unavailable = true);

  const metre = 200.0;
  const wide = 320;
  const high = 380;

  /// How much white there is on [b] in [part] of him, in metres from the
  /// middle of the floor under him, as a share of it.
  Future<double> white(Buddy b, Rect part) async {
    b.pack();
    final recorder = ui.PictureRecorder();
    BuddyBrush().draw(
      Canvas(recorder),
      b,
      const Lens(ox: wide / 2, oy: high - 20.0, ppm: metre),
      area: const Rect.fromLTWH(0, 0, wide + 0.0, high + 0.0),
      pixels: 1,
    );
    final image = await recorder.endRecording().toImage(wide, high);
    final bytes = (await image.toByteData())!;
    image.dispose();
    var found = 0;
    var all = 0;
    for (var y = part.top; y < part.bottom; y += 1 / metre) {
      for (var x = part.left; x < part.right; x += 1 / metre) {
        final at =
            ((high - 20 - y * metre).round() * wide +
                (wide / 2 + x * metre).round()) *
            4;
        all++;
        if (bytes.getUint8(at) > 190 && bytes.getUint8(at + 3) > 250) found++;
      }
    }
    return found / all;
  }

  for (final who in Who.values) {
    testWidgets('an arm in front of ${who.name}\'s eye hides it', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await BuddyArt.loadAll(geared: false);
        final b = Buddy(who, random: math.Random(1));
        final eye = Rect.fromCenter(
          center: Offset(-b.shape.eyeX, b.shape.eyeY),
          width: 0.09,
          height: 0.11,
        );
        b.snap();
        expect(await white(b, eye), greaterThan(0.4), reason: 'it\'s there');

        // Up past his face, with that eye behind it, but for a sliver.
        b
          ..arm(
            0,
            V3(b.josh ? 0 : -0.055, b.shape.eyeY + 0.32, 0.50),
            elbow: const V3(0, 0, 1),
            point: V3.up,
          )
          ..snap();
        expect(
          await white(b, eye),
          lessThan(0.08),
          reason: 'it isn\'t painted on his arm',
        );
      });
    });
  }

  test('his eyebrows stay out from under a headband', () {
    for (final tilt in [-0.5, 0.0, 0.34]) {
      for (final lift in [0.088, 0.105, 0.150]) {
        final jeet = Buddy(Who.jeet, random: math.Random(1))
          ..brows(1, tilt, lift)
          ..snap()
          ..pack();
        final top = jeet.packed[30 * 4 + 2] + 0.036 * tilt.abs() + 0.0082;
        final shape = jeet.shape;
        expect(jeet.packed[28 * 4 + 3], 1);
        expect(shape.eyeY + top, lessThan(shape.bandY - shape.bandHalf));
        // Josh's would be across his eyes, so he has none with it on.
        final josh = Buddy(Who.josh, random: math.Random(1))
          ..brows(1, tilt, lift)
          ..snap()
          ..pack();
        expect(josh.packed[28 * 4 + 3], 1);
        expect(josh.packed[30 * 4 + 2], closeTo(lift, 1e-6));
        josh
          ..band = true
          ..pack();
        expect(josh.packed[28 * 4 + 3], 0);
      }
    }
  });
}
