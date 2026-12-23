// Draws Josh and Jeet with the app's own drawing code, in poses and through
// their scenes, for a look at them without a phone:
//   flutter test tool/render_buddies_test.dart
// The pictures land in build/buddies.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/scenes.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _out = Directory('build/buddies');

Future<void> _save(String name, Size size, void Function(Canvas) draw) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFFFFFF));
  draw(canvas);
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width.round(), size.height.round());
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  File('${_out.path}/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  image.dispose();
  picture.dispose();
}

void _put(Canvas canvas, Buddy b, Lens v, Rect area) {
  b.pack();
  BuddyBrush().draw(canvas, b, v, area: area, pixels: 1);
}

void main() {
  setUpAll(() => _out.createSync(recursive: true));

  testWidgets('poses', (tester) async {
    await tester.runAsync(() async {
      await BuddyArt.loadAll();
      expect(BuddyArt.ready, isNotNull);
      final poses = <void Function(Buddy)>[
        (b) {},
        (b) => b
          ..arms(Arms.high)
          ..mouth(Mouth.laugh)
          ..eyes(Eyes.happy),
        (b) => b
          ..arms(Arms.hips)
          ..mouth(Mouth.smirk)
          ..eyes(Eyes.cool)
          ..turn(20),
        (b) => b
          ..arms(Arms.fists)
          ..mouth(Mouth.grit)
          ..brows(1, 0.3, 0.09)
          ..turn(-30),
        (b) => b
          ..gear = Gear.dumbbell
          ..gearHand = 1
          ..arm(1, const V3(0.56, 0.98, 0.40), point: V3.up)
          ..turn(20),
        (b) => b
          ..gear = Gear.suitcase
          ..arm(0, const V3(-0.50, 0.60, 0.16), point: const V3(0, -1, 0.1))
          ..eyes(Eyes.cool),
        (b) => b
          ..arms(Arms.out)
          ..mouth(Mouth.big)
          ..look(0, 1),
        (b) => b
          ..arms(Arms.head)
          ..eyes(Eyes.squeeze)
          ..mouth(Mouth.sad),
      ];
      const cell = 300.0;
      await _save('poses', Size(cell * poses.length, cell * 2), (canvas) {
        for (final (row, who) in Who.values.indexed) {
          for (final (i, pose) in poses.indexed) {
            final b = Buddy(who, random: math.Random(1));
            pose(b);
            b.snap();
            for (var n = 0; n < 240; n++) {
              b.step(1 / 240);
            }
            final area = Rect.fromLTWH(i * cell, row * cell, cell, cell);
            _put(
              canvas,
              b,
              Lens(
                ox: area.center.dx,
                oy: area.bottom - 40,
                ppm: who == Who.josh ? 165 : 145,
              ),
              area,
            );
          }
        }
      });
    });
  });

  for (final (name, from, every, frames) in const [
    ('mill', 0.4, 0.55, 24),
    ('push', 0.1, 0.17, 24),
    ('sixty', 0.2, 0.26, 24),
  ]) {
    testWidgets('scene $name', (tester) async {
      await tester.runAsync(() async {
        await BuddyArt.loadAll();
        final play = Play();
        final fx = Fx(random: math.Random(3));
        final mill = Mill();
        final josh = Buddy(Who.josh, random: math.Random(1));
        final jeet = Buddy(Who.jeet, random: math.Random(2));
        play
          ..who = [josh, jeet]
          ..each = (h) {
            fx.step(h);
            mill.step(h, play.t);
          };
        final cues = <String>[];
        void cue(Cue c) => cues.add('${play.t.toStringAsFixed(2)} ${c.name}');
        play.go(switch (name) {
          'mill' => millScene(play, josh, jeet, mill, fx, cue),
          'push' => pushScene(play, josh, jeet, fx, cue),
          _ => sixtyScene(play, josh, jeet, fx, cue),
        });
        const w = 230.0;
        const h = 240.0;
        const columns = 8;
        void run(double until) {
          while (play.t < until && (play.busy || play.waiting || until < 1)) {
            // A tap takes a scene on.
            if (play.waiting) play.tapped();
            play.step(1 / 60);
          }
        }

        await _save(
          'scene_$name',
          Size(w * columns, h * (frames / columns).ceil()),
          (canvas) {
            for (var i = 0; i < frames; i++) {
              run(from + every * i);
              final area = Rect.fromLTWH(
                i % columns * w,
                (i ~/ columns) * h,
                w,
                h,
              );
              final v = play.lens(
                Lens(ox: area.left + w / 2, oy: area.bottom - 36, ppm: 96),
              );
              canvas
                ..save()
                ..clipRect(area.deflate(1));
              final cast = [josh, jeet]
                ..sort((a, b) => a.sp.z.x.compareTo(b.sp.z.x));
              for (final b in cast) {
                if (b.visible) _put(canvas, b, v, area);
              }
              fx.draw(canvas, v);
              canvas.restore();
            }
          },
        );
        // ignore: avoid_print
        print('$name ended at ${play.t.toStringAsFixed(2)} s: $cues');
      });
    });
  }
}
