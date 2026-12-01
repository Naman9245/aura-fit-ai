// Draws Josh without a phone: a sheet of his seven looks, a sheet of his
// moves and faces, and the frames of a short reel.
//
//   flutter test tool/josh_preview_test.dart
//
// Everything goes in build/josh/: growth.png, moves.png and reel/NNN.png
// (30 a second).

import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/widgets/josh_moves.dart';
import 'package:aurafit/widgets/josh_rig.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = 'build/josh';
const _perSecond = 30;

void main() {
  testWidgets('draw Josh', (tester) async {
    await _loadFonts();
    await tester.runAsync(() async {
      await _growthSheet();
      await _movesSheet();
      if (Platform.environment['JOSH_SHEETS_ONLY'] == null) await _reel();
    });
  }, timeout: const Timeout(Duration(minutes: 10)));
}

Future<void> _growthSheet() async {
  const cell = Size(210, 290);
  await _save('$_out/growth.png', Size(cell.width * 7, cell.height), 2, (
    canvas,
  ) {
    for (final g in JoshGrowth.values) {
      final left = g.index * cell.width;
      _josh(
        canvas,
        Rect.fromLTWH(left + 5, 10, 200, 230),
        g.signature.at(0.45),
        g,
      );
      _text(
        canvas,
        g == JoshGrowth.day90 ? 'DAY 90+' : 'DAY ${g.fromDay}',
        Offset(left + cell.width / 2, 262),
        size: 30,
      );
    }
  });
}

Future<void> _movesSheet() async {
  const cell = Size(200, 240);
  const label = 150.0;
  final rows = <(String, List<(JoshPose, JoshGrowth)>)>[
    (
      'COACH',
      [
        for (final t in [0.3, 2.1, 3.5, 4.9, 6.3, 7.6])
          (JoshMove.coach.at(t), JoshGrowth.day1),
      ],
    ),
    (
      'CHEER',
      [
        for (final t in [0.0, 0.35, 0.5, 0.78, 1.16, 1.7])
          (JoshMove.cheer.at(t), JoshGrowth.day1),
      ],
    ),
    (
      'WALK',
      [
        for (final t in [0.0, 0.15, 0.3, 0.45, 0.6, 0.75])
          (JoshMove.walk.at(t), JoshGrowth.day1),
      ],
    ),
    (
      'FACES',
      [
        (const JoshPose(), JoshGrowth.day1),
        (
          const JoshPose(eyes: JoshEyes.happy, mouth: JoshMouth.laugh),
          JoshGrowth.day1,
        ),
        (
          const JoshPose(eyes: JoshEyes.wink, mouth: JoshMouth.open),
          JoshGrowth.day1,
        ),
        (
          const JoshPose(eyes: JoshEyes.fierce, mouth: JoshMouth.grin),
          JoshGrowth.day15,
        ),
        (
          const JoshPose(mouth: JoshMouth.small, sweat: 1, seconds: 0.4),
          JoshGrowth.day5,
        ),
        (JoshMove.sleep.at(0.6), JoshGrowth.day1),
      ],
    ),
  ];
  await _save(
    '$_out/moves.png',
    Size(label + cell.width * 6, cell.height * rows.length),
    1.5,
    (canvas) {
      for (final (r, (name, poses)) in rows.indexed) {
        final top = r * cell.height;
        _text(canvas, name, Offset(label / 2, top + cell.height / 2), size: 30);
        for (final (i, (pose, growth)) in poses.indexed) {
          _josh(
            canvas,
            Rect.fromLTWH(label + i * cell.width, top + 5, 200, 230),
            pose,
            growth,
          );
        }
      }
    },
  );
}

/// One part of the reel: a caption, how long, and Josh at each moment.
typedef _Part = (String, double, List<_Josh> Function(double));

/// Josh's pose, his look, where he goes, and his build if he's growing.
typedef _Josh = (JoshPose, JoshGrowth, Rect, double?);

Future<void> _reel() async {
  const size = Size(640, 460);
  const solo = Rect.fromLTWH(320 - 150, 95, 300, 345);
  final row = [
    for (var i = 0; i < 7; i++) Rect.fromLTWH(12 + i * 88, 170, 88, 101),
  ];
  _Josh one(JoshPose pose, [JoshGrowth growth = JoshGrowth.day1]) =>
      (pose, growth, solo, null);
  final parts = <_Part>[
    (
      'Walking in',
      2.7,
      (t) => [
        one(JoshMove.walk.at(t).copyWith(x: -230 + 230 * math.min(1, t / 2.5))),
      ],
    ),
    ('Saying hello', 2.6, (t) => [one(JoshMove.wave.at(t))]),
    ('Coaching', 8.4, (t) => [one(JoshMove.coach.at(t))]),
    ('Cheering', 2.6, (t) => [one(JoshMove.cheer.at(t))]),
    ('Rest day', 2.6, (t) => [one(JoshMove.sleep.at(t))]),
    // He grows into each look in turn, then they all line up.
    for (final g in JoshGrowth.values)
      (
        g == JoshGrowth.day90 ? 'Day 90+' : 'Day ${g.fromDay}',
        1.6,
        (t) {
          final from = g.index == 0
              ? g.fit
              : JoshGrowth.values[g.index - 1].fit;
          final k = 0.5 - 0.5 * math.cos(math.pi * math.min(1, t / 0.5));
          return [(g.signature.at(t), g, solo, from + (g.fit - from) * k)];
        },
      ),
    (
      'Day 1 to day 90+',
      2.4,
      (t) => [
        for (final g in JoshGrowth.values)
          (g.signature.at(t), g, row[g.index], null),
      ],
    ),
  ];

  var frame = 0;
  List<_Josh>? before;
  for (final (caption, seconds, draw) in parts) {
    final count = (seconds * _perSecond).round();
    final from = before;
    for (var i = 0; i < count; i++) {
      final t = i / _perSecond;
      var now = draw(t);
      // Ease out of the last part's pose, so he flows from one to the next.
      if (from != null && from.length == now.length && t < 0.3) {
        final k = 0.5 - 0.5 * math.cos(math.pi * t / 0.3);
        now = [
          for (final (j, (pose, growth, box, fit)) in now.indexed)
            (JoshPose.lerp(from[j].$1, pose, k), growth, box, fit),
        ];
      }
      await _save(
        '$_out/reel/${frame.toString().padLeft(3, '0')}.png',
        size,
        1,
        (canvas) {
          _text(canvas, caption.toUpperCase(), const Offset(320, 32), size: 28);
          for (final (pose, growth, box, fit) in now) {
            _josh(canvas, box, pose, growth, fit: fit);
          }
          if (now.length > 1) {
            for (final g in JoshGrowth.values) {
              _text(
                canvas,
                g == JoshGrowth.day90 ? '90+' : '${g.fromDay}',
                Offset(row[g.index].center.dx, 300),
                size: 20,
              );
            }
          }
        },
      );
      frame++;
    }
    before = draw((count - 1) / _perSecond);
  }
}

void _josh(
  Canvas canvas,
  Rect box,
  JoshPose pose,
  JoshGrowth growth, {
  double? fit,
}) {
  final scale = math.min(box.width / 200, box.height / 230);
  canvas
    ..save()
    ..translate(box.left, box.top)
    ..scale(scale);
  JoshRig(pose, growth, fit: fit).paint(canvas);
  canvas.restore();
}

void _text(Canvas canvas, String text, Offset centre, {double size = 20}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'BarlowCondensed',
        fontWeight: FontWeight.w800,
        fontSize: size,
        letterSpacing: 1.5,
        color: AuraColors.paper,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  painter.paint(canvas, centre - Offset(painter.width / 2, painter.height / 2));
  painter.dispose();
}

Future<void> _save(
  String path,
  Size size,
  double ratio,
  void Function(Canvas) draw,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(ratio);
  canvas.drawRect(Offset.zero & size, Paint()..color = AuraColors.black);
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (size.width * ratio).round(),
    (size.height * ratio).round(),
  );
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

/// The fonts the labels use; tests draw with a stand-in otherwise.
Future<void> _loadFonts() async {
  final loader = FontLoader('BarlowCondensed')
    ..addFont(
      Future.value(
        ByteData.sublistView(
          File('assets/fonts/BarlowCondensed-ExtraBold.ttf').readAsBytesSync(),
        ),
      ),
    );
  await loader.load();
}
