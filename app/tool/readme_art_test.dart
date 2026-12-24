// Draws the README's banner, and Josh and Jeet with some of what they do, with
// the app's own drawing code and moves, to build/readme:
//
//   flutter test tool/readme_art_test.dart
//
// tool/readme_pictures.py puts them in docs/pictures.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _out = 'build/readme';

/// Real pixels to one of the canvas's in the pictures, and in what's drawn
/// before it's made smaller, which smooths the edges.
const _sharp = 2.0;
const _fine = 4.0;

Future<void> _save(String name, Size size, void Function(Canvas) draw) async {
  Future<ui.Image> image(double pixels, void Function(Canvas) draw) {
    final recorder = ui.PictureRecorder();
    draw(Canvas(recorder)..scale(pixels));
    return recorder.endRecording().toImage(
      (size.width * pixels).round(),
      (size.height * pixels).round(),
    );
  }

  final fine = await image(_fine, draw);
  final small = await image(
    _sharp,
    (canvas) => canvas.drawImageRect(
      fine,
      Offset.zero & size * _fine,
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.medium,
    ),
  );
  final data = await small.toByteData(format: ui.ImageByteFormat.png);
  File('$_out/$name.png')
    ..createSync(recursive: true)
    ..writeAsBytesSync(data!.buffer.asUint8List());
  fine.dispose();
  small.dispose();
}

/// An ice card, clear outside its corners, so it looks right on a light page
/// and a dark one.
void _card(Canvas canvas, Rect box, {Color color = AuraColors.ice}) =>
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(32)),
      Paint()..color = color,
    );

/// [text] with its top left at [at], or its middle there with [centred].
/// The height it takes.
double _write(
  Canvas canvas,
  String text,
  TextStyle style,
  Offset at, {
  double width = double.infinity,
  bool centred = false,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textAlign: centred ? TextAlign.center : TextAlign.left,
  )..layout(maxWidth: width);
  painter.paint(canvas, centred ? at - Offset(painter.width / 2, 0) : at);
  final height = painter.height;
  painter.dispose();
  return height;
}

/// Someone standing as [pose] leaves him, once he has settled into it.
Buddy _posed(Who who, void Function(Buddy) pose) {
  final buddy = Buddy(who, random: math.Random(1))..auto = false;
  pose(buddy);
  buddy.snap();
  for (var i = 0; i < 240; i++) {
    buddy.step(1 / 240);
  }
  return buddy;
}

void _put(Canvas canvas, Buddy buddy, Lens lens) {
  buddy.pack();
  BuddyBrush().draw(
    canvas,
    buddy,
    lens,
    area: const Rect.fromLTWH(-2000, -2000, 6000, 6000),
    pixels: _fine,
  );
}

/// One of their moves: what to call it, when to take the picture, and how it
/// starts.
typedef _Move = ({
  String words,
  double at,
  void Function(Play play, Buddy buddy, Fx fx) go,
});

/// Does [what] in so many [seconds].
Scene _in(double seconds, void Function() what) sync* {
  yield seconds;
  what();
}

final _Move _lifts = (
  words: 'Lifts with you',
  at: 1.04,
  go: (play, c, fx) {
    c
      ..band = true
      ..gear = Gear.dumbbell
      ..gearHand = 1;
    play.go(curls(c, fx));
  },
);

final _Move _dances = (
  words: 'Dances when you finish',
  at: 0.93,
  go: (play, c, fx) {
    c.mouth(Mouth.laugh);
    play
      ..go(dance(c, fx))
      ..go(_in(0.6, () => fx.confetti(0, 1.05, 20, 0.5)));
  },
);

/// A card of [who]: his name in his own letters, and four of his moves.
Future<void> _about(
  Who who, {
  required String when,
  required String about,
  required List<_Move> moves,
}) async {
  const size = Size(880, 268);
  const names = 226.0;
  final cell = (size.width - names - 18) / moves.length;
  await _save(who.name, size, (canvas) {
    _card(canvas, Offset.zero & size);
    final josh = who == Who.josh;
    final name = who.label.toUpperCase();
    final letters = josh
        ? AuraType.wide(42, color: AuraColors.volt, height: 1)
        : AuraType.tallWords(78, color: AuraColors.volt, height: 0.9);
    var y = josh ? 70.0 : 46.0;
    y += _write(canvas, name, letters, Offset(32, y)) + (josh ? 12 : 8);
    y +=
        _write(
          canvas,
          when,
          AuraType.body(16, weight: FontWeight.w700, color: AuraColors.ink),
          Offset(32, y),
        ) +
        2;
    _write(
      canvas,
      about,
      AuraType.body(14.5, color: AuraColors.soft, height: 1.35),
      Offset(32, y),
      width: names - 50,
    );
    for (final (i, move) in moves.indexed) {
      final middle = names + cell * (i + 0.5);
      final buddy = Buddy(who, random: math.Random(1));
      final fx = Fx(random: math.Random(4));
      final play = Play()
        ..who = [buddy]
        ..each = fx.step;
      buddy.snap();
      move.go(play, buddy, fx);
      while (play.t < move.at) {
        play.step(1 / 60);
      }
      final lens = Lens(ox: middle, oy: 198, ppm: josh ? 108 : 101);
      _put(canvas, buddy, lens);
      fx.draw(canvas, lens);
      _write(
        canvas,
        move.words,
        AuraType.body(13.5, weight: FontWeight.w600, color: AuraColors.ink),
        Offset(middle, 222),
        centred: true,
      );
    }
  });
}

void main() {
  testWidgets('the README\'s Josh and Jeet', (tester) async {
    await tester.runAsync(() async {
      await _loadFonts();
      await BuddyArt.loadAll();
      expect(BuddyArt.ready, isNotNull);
      await _banner();
      await _about(
        Who.josh,
        when: 'Until day 60',
        about: 'Round and cheerful. With you from the very first day.',
        moves: [
          (
            words: 'Says hello',
            at: 0.20,
            go: (play, c, fx) {
              c.mouth(Mouth.laugh);
              play.go(wave(c));
            },
          ),
          _lifts,
          _dances,
          (
            words: 'Goes on his break',
            at: 1,
            go: (play, c, fx) => c
              ..gear = Gear.suitcase
              ..gearHand = 0
              ..gearTurn = -0.9
              ..eyes(Eyes.cool)
              ..mouth(Mouth.smirk)
              ..arm(
                0,
                const V3(-0.50, 0.60, 0.16),
                elbow: const V3(-0.6, -0.8, -0.4),
                point: const V3(0, -1, 0.1),
                thumb: const V3(1, 0, 0.4),
              ),
          ),
        ],
      );
      await _about(
        Who.jeet,
        when: 'From day 60 on',
        about: 'Slim and springy. Keep a 60\u2011day streak and he stays.',
        moves: [
          (
            words: 'Takes over',
            at: 1,
            go: (play, c, fx) => c
              ..mouth(Mouth.smirk)
              ..arms(Arms.hips),
          ),
          _lifts,
          _dances,
          (
            words: 'Naps on rest days',
            at: 1.1,
            go: (play, c, fx) {
              c
                ..close()
                ..mouth(Mouth.tiny)
                ..tilt(5);
              fx.snore(0.42, 1.48, 1.5);
              play.go(_in(0.7, () => fx.snore(0.36, 1.40)));
            },
          ),
        ],
      );
    });
  });
}

/// The app's name, what it's for, and the two of them with a high five.
Future<void> _banner() async {
  const size = Size(880, 372);
  await _save('banner', size, (canvas) {
    _card(canvas, Offset.zero & size);
    var y = 74.0;
    y += _write(
      canvas,
      'AURA',
      AuraType.wide(86, color: AuraColors.volt, height: 1),
      Offset(42, y),
    );
    y += _write(
      canvas,
      'FIT AI',
      AuraType.wide(50, color: AuraColors.volt, height: 1.1),
      Offset(44, y),
    );
    _write(
      canvas,
      'Log Indian food in seconds, train\n'
      'anywhere, and keep your streak\n'
      'with Josh and Jeet.',
      AuraType.body(20, weight: FontWeight.w500, color: AuraColors.ink),
      Offset(46, y + 12),
    );

    // Where their hands meet.
    const meet = V3(0.13, 1.17, 0.24);
    final josh = _posed(
      Who.josh,
      (b) => b
        ..sp.x.set(-0.46)
        ..turn(16)
        ..mouth(Mouth.laugh)
        ..eyes(Eyes.happy)
        ..arm(
          0,
          const V3(-0.62, 1.08, 0.12),
          elbow: const V3(-1, -0.3, 0.1),
          thumb: const V3(1, 0.2, 0.5),
        )
        ..arm(
          1,
          meet - const V3(0.05, 0, 0),
          world: true,
          elbow: const V3(0.6, -0.9, 0),
          point: const V3(0.15, 1, 0),
          pointWorld: true,
        ),
    );
    final jeet = _posed(
      Who.jeet,
      (b) => b
        ..sp.x.set(0.56)
        ..turn(-16)
        ..mouth(Mouth.laugh)
        ..look(-0.5, 0)
        ..arms(Arms.hips, only: 1)
        ..arm(
          0,
          meet + const V3(0.05, 0, 0),
          world: true,
          elbow: const V3(-0.6, -0.9, 0),
          point: const V3(-0.15, 1, 0),
          pointWorld: true,
        ),
    );
    const lens = Lens(ox: 662, oy: 324, ppm: 170);
    _put(canvas, josh, lens);
    _put(canvas, jeet, lens);
    final fx = Fx(random: math.Random(2))..bang(meet.x, meet.y + 0.24, 0.72);
    for (var i = 0; i < 2; i++) {
      fx.step(1 / 60);
    }
    fx.draw(canvas, lens);
  });
}

Future<void> _loadFonts() async {
  const files = {
    'AnybodyWide': ['AnybodyWide'],
    'AnybodyTall': ['AnybodyTall'],
    'AnybodySmall': ['AnybodySmall'],
    'AnekLatin': [
      'AnekLatin-Regular',
      'AnekLatin-Medium',
      'AnekLatin-SemiBold',
      'AnekLatin-Bold',
    ],
  };
  for (final MapEntry(key: family, value: names) in files.entries) {
    final loader = FontLoader(family);
    for (final name in names) {
      loader.addFont(rootBundle.load('assets/fonts/$name.ttf'));
    }
    await loader.load();
  }
}
