// Draws the app icon with the app's own drawing code: Josh, looking at you.
// Run after changing him:
//
//   flutter test tool/render_icon_test.dart
//   dart run flutter_launcher_icons
//
// flutter_launcher_icons (configured in pubspec.yaml) turns the pictures in
// assets/icon into the Android launcher icons. It also draws the two of them
// for the home-screen widget.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Beside the config in pubspec.yaml that uses them.
const _icons = 'assets/icon';
const _widget = 'android/app/src/main/res/drawable-nodpi';

Future<void> _save(
  String path,
  Size size,
  void Function(Canvas canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  draw(Canvas(recorder));
  final image = await recorder.endRecording().toImage(
    size.width.round(),
    size.height.round(),
  );
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
}

/// Josh from his chest up, with the top of his head [top] of the way down a
/// square of [size].
Lens _bust(Buddy josh, double size, double top) {
  const from = 0.60;
  final ppm = size * (1 - top) / (josh.shape.top - from);
  return Lens(ox: size / 2, oy: size + from * ppm, ppm: ppm, shadow: 0);
}

void main() {
  testWidgets('draw the app icon', (tester) async {
    await tester.runAsync(() async {
      await BuddyArt.loadAll();
      expect(BuddyArt.ready, isNotNull);
      const side = 1024.0;
      const square = Size.square(side);
      final josh = Buddy(Who.josh)
        ..arms(Arms.back)
        ..snap()
        ..pack();
      void put(Canvas canvas, Lens lens) => BuddyBrush().draw(
        canvas,
        josh,
        lens,
        area: Offset.zero & square,
        pixels: 1,
      );

      // The full icon, for old launchers and the Play Store.
      await _save('$_icons/icon.png', square, (canvas) {
        canvas.drawRect(
          Offset.zero & square,
          Paint()..color = AuraColors.white,
        );
        put(canvas, _bust(josh, side, 0.15));
      });

      // The adaptive icon's front layer: launchers cut it to a circle or a
      // squircle, so his head sits a little lower.
      final front = _bust(josh, side, 0.20);
      await _save(
        '$_icons/icon_foreground.png',
        square,
        (canvas) => put(canvas, front),
      );

      // Android 13's themed icons tint a one-colour version: his outline,
      // with his eyes cut out.
      await _save('$_icons/icon_monochrome.png', square, (canvas) {
        canvas.saveLayer(
          Offset.zero & square,
          Paint()
            ..colorFilter = const ColorFilter.mode(
              AuraColors.white,
              BlendMode.srcIn,
            ),
        );
        put(canvas, front);
        for (final side in [-1.0, 1.0]) {
          final eye = Offset(
            front.ox + side * josh.shape.eyeX * front.ppm,
            front.oy - josh.shape.eyeY * front.ppm,
          );
          final r = 0.072 * front.ppm;
          canvas
            ..drawOval(
              Rect.fromCenter(center: eye, width: r * 2, height: r * 2.3),
              Paint()..blendMode = BlendMode.clear,
            )
            ..drawOval(
              Rect.fromCenter(
                center: eye + Offset(-side * r * 0.14, 0),
                width: r * 0.95,
                height: r * 1.3,
              ),
              Paint()..color = AuraColors.white,
            );
        }
        canvas.restore();
      });

      // The two of them for the home-screen widget, waving.
      for (final who in Who.values) {
        final buddy = Buddy(who)..noShadow = true;
        final j = buddy.josh;
        buddy
          ..mouth(Mouth.laugh)
          ..arm(
            0,
            V3(j ? -0.62 : -0.42, j ? 1.14 : 1.28, 0.14),
            elbow: const V3(-1, -0.3, 0.1),
            thumb: const V3(1, 0.2, 0.5),
          )
          ..snap()
          ..pack();
        const ppm = 260.0;
        final tall = buddy.shape.top * ppm + 16;
        final left = j ? 0.80 : 0.56;
        final right = j ? 0.70 : 0.46;
        final size = Size((left + right) * ppm, tall);
        await _save(
          '$_widget/buddy_${who.name}.png',
          size,
          (canvas) => BuddyBrush().draw(
            canvas,
            buddy,
            Lens(ox: left * ppm, oy: tall - 8, ppm: ppm, shadow: 0),
            area: Offset.zero & size,
            pixels: 1,
          ),
        );
      }
    });
  });
}
