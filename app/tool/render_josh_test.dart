import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/widgets/josh.dart';
import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

// Draws Josh in every one of his looks and moods, at rest, on one sheet, to
// check which clip plays where after changing them:
//
//   flutter test tool/render_josh_test.dart
//
// The sheet lands in build/josh/sheet.png. A row per look, a column per
// mood, then each look's own pose.

void main() {
  testWidgets('render Josh', (tester) async {
    // The font his sleeping Z's use; tests draw with a stand-in otherwise.
    final barlow = FontLoader('BarlowCondensed')
      ..addFont(
        Future.value(
          ByteData.sublistView(
            File('assets/fonts/BarlowCondensed-ExtraBold.ttf')
                .readAsBytesSync(),
          ),
        ),
      );
    await barlow.load();
    JoshFrames.debugReset();
    await tester.runAsync(() => JoshFrames.warm(allJoshClips));

    const backgrounds = [
      AuraColors.sky,
      AuraColors.lilacLight,
      AuraColors.mint,
      AuraColors.yellow,
      AuraColors.ink,
      AuraColors.surface,
      AuraColors.accent,
    ];
    const cell = 160.0;
    final columns = JoshMood.values.length + 1;
    tester.view
      ..physicalSize = Size(
        cell * columns,
        cell * 1.15 * JoshGrowth.values.length,
      )
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: RepaintBoundary(
            key: key,
            child: Column(
              children: [
                for (final stage in JoshGrowth.values)
                  Row(
                    children: [
                      for (final (i, mood) in JoshMood.values.indexed)
                        ColoredBox(
                          color: backgrounds[i],
                          child: Josh(mood: mood, stage: stage, width: cell),
                        ),
                      ColoredBox(
                        color: backgrounds.last,
                        child: Josh(
                          mood: JoshMood.proud,
                          stage: stage,
                          move: stage.signature,
                          width: cell,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      return data!.buffer.asUint8List();
    });
    File('build/josh/sheet.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!);
  });
}
