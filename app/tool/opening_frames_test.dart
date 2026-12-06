// Draws the opening frame by frame, to look at it without a phone:
//
//   flutter test tool/opening_frames_test.dart
//
// Frames go in build/opening/<cut>/, 30 a second, on a phone-sized screen.
// The app shows through at the end: the Today screenshot from
// tool/screenshots_test.dart if there is one, else the plain background.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/opening/opening_timeline.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = 'build/opening';
const _perSecond = 30;
final _frame = GlobalKey();

void main() {
  for (final cut in OpeningCut.values) {
    testWidgets('draw the ${cut.name} opening', (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 2400)
        ..devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await _loadFonts();
      final today = File('build/screenshots/20_today.png');
      final app = today.existsSync()
          ? await tester.runAsync(() async {
              final codec = await ui.instantiateImageCodec(
                today.readAsBytesSync(),
              );
              return (await codec.getNextFrame()).image;
            })
          : null;

      // Every frame of Josh's clip, decoded up front.
      final clip = openingJoshClip(cut);
      final josh = await tester.runAsync(() async {
        final codec = await JoshFrames.codec(clip);
        return [
          for (var i = 0; i < clip.frames; i++)
            (await codec.getNextFrame()).image,
        ];
      });
      final shown = ValueNotifier<ui.Image?>(null);

      final frames = (cut.seconds * _perSecond).round();
      for (var i = 0; i <= frames; i++) {
        final moment = openingFrame(cut, i / _perSecond, dot: 1);
        shown.value = moment.colour > 0
            ? josh![clip.frameAt(moment.joshSeconds)]
            : null;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: _frame,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (app != null)
                    RawImage(image: app, fit: BoxFit.fill)
                  else
                    const ColoredBox(color: AuraColors.black),
                  CustomPaint(
                    painter: OpeningPainter(
                      cut: cut,
                      time: AlwaysStoppedAnimation(i / frames),
                      josh: shown,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await _save(
          tester,
          '$_out/${cut.name}/${i.toString().padLeft(3, '0')}',
        );
      }
    });
  }
}

Future<void> _save(WidgetTester tester, String name) async {
  final boundary =
      _frame.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    File('$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  });
}

/// The fonts the opening's name uses; tests draw with a stand-in otherwise.
Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final file in files) {
      loader.addFont(
        Future.value(ByteData.sublistView(File(file).readAsBytesSync())),
      );
    }
    await loader.load();
  }

  await family('DMSans', ['assets/fonts/DMSans-Bold.ttf']);
  await family('BarlowCondensed', [
    'assets/fonts/BarlowCondensed-ExtraBold.ttf',
  ]);
}
