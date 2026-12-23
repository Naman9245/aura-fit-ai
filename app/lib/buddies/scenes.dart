import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';

/// Moments a scene tells its screen about, so words and shakes land with
/// what happens.
enum Cue {
  wantToGetFit('Want to get fit?'),
  haveToWork('You have to work for it.'),
  everyDay('Every. Single. Day.'),
  myBroIsRight('My bro is right.'),
  hiImJeet('Hi, I’m Jeet.'),
  sleepBetter('Get fit and you sleep better.'),
  moveEasier('You move easier. You feel great.'),
  itsEasy('It’s easy, just...'),
  whoa('Whoa, whoa, whoa!'),

  /// The words go.
  hush,

  /// His hand lands on the button.
  beep,

  // The push.
  start,
  hit,
  thud,

  // Day 60.
  sixty,
  onABreak,
  slap,
  myTurn,
  done;

  const Cue([this.words = '']);

  /// What's said, for the cues that are speech.
  final String words;

  /// Who says it.
  bool get jeet => index >= myBroIsRight.index && index <= itsEasy.index;
}

typedef OnCue = void Function(Cue cue);

/// Holds a scene until the screen is tapped. [meanwhile] plays over and over
/// till then, so nobody stands frozen.
Scene untilTapped(Play play, [Scene Function()? meanwhile]) sync* {
  final going = meanwhile == null
      ? null
      : play.go(_overAndOver(meanwhile), idle: true);
  yield Wait.tap;
  play.end(going);
}

Scene _overAndOver(Scene Function() scene) sync* {
  for (;;) {
    yield* scene();
  }
}

/// The treadmill's numbers: its picture and belt are drawn by the opening.
class Mill {
  static const deck = 0.164;

  double speed = 6;
  double shake = 0;
  double roll = 0;
  double jx = 0;
  double jy = 0;

  void step(double h, double t) {
    roll = (roll + h * speed * 0.30) % 0.3;
    jx = math.sin(t * 90) * 1.6 * shake;
    jy = math.cos(t * 77) * 1.3 * shake;
  }
}

void _onMill(Buddy josh) {
  josh.floor = Mill.deck;
  josh.sp.y.set(Mill.deck);
  josh.sp.x.set(-0.0985);
  josh.sp.z.set(-0.126);
  josh.sp.yaw.set(38);
  josh
    ..steps(
      Gait(
        cadence: 2.05,
        stride: 0.25,
        lift: 0.17,
        bob: 0.080,
        duty: 0.42,
        press: 0.060,
        sway: 2.4,
        twist: 7,
        k: 1,
      ),
    )
    ..pitch(8)
    ..face(-26, 0.005)
    ..look(0, 0)
    ..snap();
}

/// Josh runs, Jeet drops by, and leans on the wrong thing. Everything either
/// of them says waits for a tap before the next.
Scene millScene(
  Play play,
  Buddy josh,
  Buddy jeet,
  Mill mill,
  Fx fx,
  OnCue cue,
) sync* {
  mill
    ..speed = 6
    ..shake = 0;
  jeet.visible = false;
  josh.visible = true;
  _onMill(josh);
  play.camX.set(-0.02);
  play.camY.set(0.12);
  play.zoom.set(0.9);
  play.zoom.to(1.30, 11, 0.55);
  yield 0.35;
  josh
    ..mouth(Mouth.grin)
    ..say(0.75, Mouth.laugh);
  cue(Cue.wantToGetFit);
  yield 0.9;
  yield* untilTapped(play, () sync* {
    // Well? Do you?
    yield 1.0;
    for (var i = 0; i < 2; i++) {
      josh.brows(1, 0, 0.150);
      yield 0.16;
      josh.brows(1, 0, 0.100);
      yield 0.14;
    }
    josh.brows(0);
    yield 0.8;
  });
  cue(Cue.hush);
  yield 0.08;
  josh
    ..face(-8)
    ..look(0.4, 0)
    ..brows(1, 0.16, 0.100)
    ..say(0.95, Mouth.grit);
  cue(Cue.haveToWork);
  josh.gait?.bob = 0.10;
  yield 0.45;
  fx.sweat(-0.35, 1.42, -1, 3);
  yield 0.45;
  yield* untilTapped(play, () sync* {
    fx.sweat(-0.35, 1.42, -1);
    yield 0.62;
  });
  cue(Cue.hush);
  yield 0.08;
  josh
    ..face(-26)
    ..look(0, 0);
  cue(Cue.everyDay);
  for (var i = 0; i < 3; i++) {
    josh
      ..squash(-3.4)
      ..mouth(Mouth.laugh)
      ..brows(1, 0.28, 0.088);
    josh.sp.tilt.v += i.isOdd ? 60 : -60;
    yield 0.12;
    josh.mouth(Mouth.grit);
    yield 0.20;
  }
  josh
    ..brows(0)
    ..mouth(Mouth.grin);
  yield 0.10;
  yield* untilTapped(play);

  // Jeet comes bouncing in.
  cue(Cue.hush);
  play.zoom.to(1, 5.5, 0.9);
  play.camX.to(0.40, 5.5, 0.9);
  play.camY.to(0, 5.5, 0.9);
  jeet.visible = true;
  jeet.sp.x.set(3.05);
  jeet.sp.z.set(0.05);
  jeet.sp.yaw.set(-46);
  jeet
    ..look(-0.6, 0)
    ..mouth(Mouth.laugh)
    ..snap();
  jeet.sp.yaw.t = -46;
  yield 0.12;
  josh
    ..face(18)
    ..look(0.9, 0);
  for (var i = 0; i < 3; i++) {
    yield* hop(
      jeet,
      dx: -0.475,
      h: i == 2 ? 0.16 : 0.24,
      pre: 0.045,
      k: 0.82,
      fx: fx,
      end: i == 2 ? Arms.out : Arms.up,
    );
  }
  josh.mouth(Mouth.laugh);
  jeet
    ..turn(-14)
    ..arms(Arms.hips, w: 20, z: 0.4)
    ..look(-0.6, -0.1);
  yield 0.16;

  // He backs his bro up: thumb out, two nods.
  Scene nod() sync* {
    for (var i = 0; i < 2; i++) {
      jeet.sp.pitch.v += 260;
      jeet.squash(-1.6);
      yield 0.19;
    }
  }

  cue(Cue.myBroIsRight);
  jeet
    ..say(0.75, Mouth.laugh)
    ..arm(
      0,
      const V3(-0.50, 1.02, 0.16),
      w: 28,
      z: 0.4,
      elbow: const V3(-0.6, -0.9, 0),
      point: const V3(-1, 0.15, 0),
      thumb: V3.up,
    )
    ..tilt(-6);
  yield 0.12;
  yield* nod();
  yield 0.10;
  yield* untilTapped(play, () sync* {
    yield 1.2;
    yield* nod();
  });

  // Hello.
  cue(Cue.hush);
  yield 0.06;
  jeet
    ..turn(4)
    ..look(0, 0)
    ..face(0);
  cue(Cue.hiImJeet);
  jeet
    ..say(0.6, Mouth.laugh)
    ..tilt(5);
  yield* hop(jeet, h: 0.13, pre: 0.05, k: 0.86, arms: null, fx: fx);
  yield* wave(jeet);
  yield* untilTapped(play, () sync* {
    jeet
      ..arms(Arms.down, only: 1, w: 18, z: 0.4)
      ..arms(Arms.hips, only: 0, w: 20, z: 0.42)
      ..tilt(-4);
    yield 1.2;
    jeet
      ..tilt(5)
      ..squash(-1);
    yield* wave(jeet, 1, 2);
  });

  // Asleep on his feet.
  cue(Cue.hush);
  yield 0.05;
  cue(Cue.sleepBetter);
  jeet
    ..say(0.45, Mouth.smile)
    ..face(0, -0.01)
    ..tilt(17, 15, 0.5)
    ..arm(
      0,
      const V3(0.165, 1.115, 0.245),
      w: 26,
      z: 0.5,
      elbow: const V3(-0.6, -1, 0.2),
      point: const V3(0.35, 1, 0),
      thumb: const V3(-1, 0.2, 0.4),
    )
    ..arm(
      1,
      const V3(0.215, 1.12, 0.20),
      w: 26,
      z: 0.5,
      elbow: const V3(1, -0.8, 0),
      point: const V3(0.1, 1, 0),
      thumb: const V3(-1, 0.2, 0.4),
    );
  yield 0.36;
  jeet.close();
  yield 0.45;
  yield* untilTapped(play, () sync* {
    jeet.squash(-0.8);
    fx.snore(jeet.x + 0.34, jeet.shape.top - 0.02);
    yield 0.5;
    fx.snore(jeet.x + 0.38, jeet.shape.top + 0.04, 1.4);
    yield 1.0;
  });

  // Up again: side, side, star.
  fx.clear();
  jeet.shut = false;
  jeet.blink(0.03);
  jeet.sp.big.v += 6;
  cue(Cue.hush);
  yield 0.04;
  cue(Cue.moveEasier);
  jeet
    ..tilt(0)
    ..say(1.0, Mouth.laugh);
  for (final d in [-1.0, 1.0]) {
    jeet
      ..arm(
        0,
        d < 0 ? const V3(-0.46, 1.24, 0.1) : const V3(-0.40, 0.80, 0.2),
        w: 28,
        z: 0.42,
        elbow: const V3(-1, -0.3, 0),
      )
      ..arm(
        1,
        d > 0 ? const V3(0.46, 1.24, 0.1) : const V3(0.40, 0.80, 0.2),
        w: 28,
        z: 0.42,
        elbow: const V3(1, -0.3, 0),
      );
    yield* hop(
      jeet,
      dx: d * 0.11,
      h: 0.09,
      pre: 0.05,
      k: 0.86,
      arms: null,
      lean: 13,
      end: null,
      fx: fx,
    );
    yield 0.05;
  }
  jeet
    ..crouch(0.70)
    ..arms(Arms.back, w: 30);
  yield 0.11;
  // Not so high that his face goes behind what he's saying.
  jeet
    ..jump(0.22)
    ..arms(Arms.high, w: 30, z: 0.4);
  for (final f in jeet.feet) {
    f.at = V3(f.s * 0.30, 0.03, 0.02);
    f.pitch.t = -20;
  }
  jeet.eyes(Eyes.happy);
  yield () => !jeet.air;
  jeet.stand();
  fx.land(jeet.x, 0, 0.9);
  jeet
    ..eyes(Eyes.open)
    ..arms(Arms.down, w: 20, z: 0.4);
  yield 0.20;
  yield* untilTapped(play, () sync* {
    // He can't stand still, he feels that good.
    for (final d in const [-1.0, 1.0]) {
      jeet
        ..arms(Arms.fists, w: 24, z: 0.45)
        ..tilt(d * 8)
        ..squash(-1.5);
      yield 0.34;
    }
  });

  // Leans on the console, cool as anything.
  cue(Cue.hush);
  yield 0.05;
  jeet
    ..tilt(0)
    ..turn(-20)
    ..look(-0.5, -0.1);
  jeet.sp.x.to(1.68, 14, 0.8);
  cue(Cue.itsEasy);
  jeet
    ..say(0.7, Mouth.smirk)
    ..arms(Arms.hips, only: 1, w: 22, z: 0.45);
  // His hand hangs over the buttons, well clear of his face.
  void overButtons(double up) => jeet.arm(
    0,
    V3(1.19, 1.30 + up, 0.36),
    world: true,
    w: 22,
    z: 0.6,
    elbow: const V3(-0.4, 1, 0),
    point: const V3(-0.8, -0.1, 0.45),
    pointWorld: true,
  );
  jeet.tilt(-6);
  overButtons(0);
  yield 0.75;
  yield* untilTapped(play, () sync* {
    // What could go wrong?
    for (final up in const [-0.06, 0.0]) {
      overButtons(up);
      jeet.squash(-0.5);
      yield 0.42;
    }
  });
  overButtons(0.10);
  yield 0.09;
  jeet.tilt(-15, 20, 0.45);
  jeet.feet[1].at = const V3(-0.05, 0, 0.20);
  jeet.feet[1].pitch.t = -28;
  jeet.arm(
    0,
    const V3(1.125, 1.140, 0.52),
    world: true,
    w: 46,
    z: 0.75,
    elbow: const V3(-0.2, 1, 0),
    point: const V3(-0.75, -0.45, 0.5),
    pointWorld: true,
    thumb: const V3(0, 0.3, 1),
  );
  yield 0.13;
  jeet.hands[0].stick = true;
  mill.shake = 0.8;
  jeet.squash(-1);
  cue(Cue.beep);
  yield 0.09;
  mill.shake = 0;
  yield 0.20;

  // ...oh.
  cue(Cue.hush);
  final before = mill.speed;
  play.go(() sync* {
    for (var i = 1; i <= 32; i++) {
      mill.speed = before + 14 * i / 32;
      yield 0.022;
    }
  }());
  josh
    ..brows(0)
    ..mouth(Mouth.oh)
    ..look(0.5, -0.6);
  josh.sp.big.to(1.3, 30, 0.4);
  josh.face(10);
  josh.gait
    ?..cadence = 3.4
    ..stride = 0.29;
  mill.shake = 0.35;
  jeet.look(-0.9, -0.1);
  jeet.sp.big.to(1.2, 30, 0.4);
  jeet.mouth(Mouth.flat);
  yield 0.24;
  josh.gait
    ?..arms = false
    ..cadence = 5.4
    ..stride = 0.34
    ..lift = 0.24
    ..bob = 0.05;
  flail(josh);
  josh
    ..pitch(-13, 12, 0.4)
    ..mouth(Mouth.big)
    ..look(0, 0.3)
    ..face(-20)
    ..brows(1, -0.5, 0.150)
    ..shiver = 1;
  mill.shake = 1;
  cue(Cue.whoa);
  jeet.hands[0].stick = false;
  jeet
    ..mouth(Mouth.oh)
    ..arms(Arms.head, w: 26, z: 0.45)
    ..stand()
    ..tilt(0);
  play.go(
    hop(
      jeet,
      dx: 0.20,
      h: 0.16,
      pre: 0.03,
      k: 0.8,
      arms: null,
      end: null,
      lean: 12,
      fx: fx,
    ),
  );
  jeet.brows(1, -0.5, 0.125);
  for (var i = 0; i < 4; i++) {
    fx.sweat(-0.25, 1.6, -1);
    yield 0.20;
  }
  final (x, z) = (josh.sp.x.t, josh.sp.z.t);
  play.freshTap();
  yield* untilTapped(play, () sync* {
    // Flat out for as long as you leave him: the belt drags him back, and
    // he fights his way up it again.
    for (final back in const [1.0, 0.0]) {
      josh.sp.x.to(x - 0.11 * back, 7, 0.9);
      josh.sp.z.to(z - 0.15 * back, 7, 0.9);
      josh.look(back > 0 ? 0.7 : 0, 0.3);
      for (final d in const [-1.0, 1.0]) {
        jeet
          ..tilt(d * 7)
          ..squash(-1.2);
        fx.sweat(-0.25 - 0.1 * back, 1.6, -1);
        yield 0.24;
      }
    }
  });
}

/// How he looks stuck to the glass: flat, wide, soles out.
void splat(Buddy josh) {
  josh
    ..steps(null)
    ..shiver = 0
    ..air = false
    ..auto = false
    ..breath = 0
    ..noShadow = true
    ..pivot = 0.68;
  for (final s in [
    josh.sp.pitch, josh.sp.yaw, josh.sp.faceYaw, josh.sp.faceUp, //
    josh.sp.bendX, josh.sp.bendZ,
  ]) {
    s.set(0);
  }
  josh
    ..arm(
      0,
      const V3(-0.74, 1.06, 0.10),
      w: 34,
      z: 0.35,
      elbow: const V3(-0.4, -1, 0),
      thumb: const V3(1, 0.3, 0),
    )
    ..arm(
      1,
      const V3(0.76, 1.12, 0.10),
      w: 34,
      z: 0.35,
      elbow: const V3(0.4, -1, 0),
      thumb: const V3(-1, 0.3, 0),
    );
  for (final f in josh.feet) {
    f
      ..planted = false
      ..aim = null
      ..at = V3(f.s * 0.47, 0.06, 0.16)
      ..out = f.s * 34
      ..stick = false
      ..pitch.set(82);
  }
  josh
    ..eyes(Eyes.squeeze)
    ..brows(0)
    ..mouth(Mouth.splat);
  josh.sp.brow.set(0);
}

void unsplat(Buddy josh) {
  josh
    ..flat = 99
    ..noShadow = false
    ..auto = true
    ..breath = 1
    ..pivot = 0.15;
  josh.sp.thick.to(1, 20, 0.4);
  josh.sp.width.to(1, 20, 0.4);
  for (final f in josh.feet) {
    f.out = f.s * 6;
  }
  josh
    ..stand()
    ..eyes(Eyes.open);
}

/// Dizzy: his eyes go up, down, side to side, and he shakes it off.
Scene dizzy(Buddy josh) sync* {
  josh.eyes(Eyes.open);
  josh.sp.big.to(1.18);
  josh.blink(0.05);
  for (final (x, y) in const [
    (0.0, 1.0),
    (0.0, -1.0),
    (0.0, 1.0),
    (0.0, -1.0),
    (-1.0, 0.0),
    (1.0, 0.0),
  ]) {
    josh
      ..look(x, y)
      ..face(x * 10, y * 0.02, 30);
    yield 0.15;
  }
  josh.sp.big.to(1);
  josh.close();
  for (var i = 0; i < 6; i++) {
    josh.face(i.isOdd ? 26 : -26, 0, 42, 0.8);
    josh.sp.tilt.v += i.isOdd ? 90 : -90;
    yield 0.062;
  }
  josh
    ..face(0)
    ..look(0, 0)
    ..open();
}

/// Jeet pushes Josh off the screen: he shoves till there's a tap, and then
/// he means it.
Scene pushScene(Play play, Buddy josh, Buddy jeet, Fx fx, OnCue cue) sync* {
  // Josh is pleased with the plan; Jeet comes running in.
  play.camX.t = -0.22;
  play.zoom.t = 0.94;
  jeet.visible = true;
  jeet.sp.x.set(-1.95);
  jeet.sp.yaw.set(54);
  jeet.snap();
  josh
    ..face(-34)
    ..look(-0.9, 0)
    ..mouth(Mouth.oh);
  yield* dash(jeet, -1.03, speed: 5.4, fx: fx, end: null);
  josh.tilt(3);
  jeet.blink();

  // Both palms on Josh's side, and shove: his feet run on the spot, and
  // Josh doesn't move.
  void palm(int i, double around, double y) => jeet.arm(
    i,
    V3.zero,
    aim: (_) => josh.skin(around, y, 0.062),
    world: true,
    w: 42,
    z: 0.8,
    elbow: const V3(0, -1, -0.3),
    point: const V3(0, 1, 0.15),
    thumb: i == 1 ? const V3(1, 0, 0.4) : const V3(1, 0, 0.3),
  );
  jeet.turn(48);
  palm(0, -64, 0.60);
  palm(1, -98, 0.80);
  jeet
    ..tilt(27, 22, 0.55)
    ..crouch(0.95, 26)
    ..eyes(Eyes.squeeze)
    ..mouth(Mouth.grit);
  jeet.sp.x.to(-1.09, 16, 0.8);
  yield 0.13;
  for (final h in jeet.hands) {
    h.stick = true;
  }
  josh.sp.x.v += 0.5;
  josh.squash(1.1);
  josh.sp.width.v -= 1.2;
  cue(Cue.start);
  jeet
    ..steps(
      Gait(
        cadence: 5.2,
        stride: 0.20,
        lift: 0.13,
        bob: 0.025,
        press: 0.03,
        sway: 0,
        twist: 3,
        arms: false,
        forward: -0.10,
        onStep: (_) => fx.puff(jeet.x - 0.22, 0, 1, -1.4, 0.8),
      ),
    )
    ..shiver = 0.8;
  josh.shiver = 0.5;
  yield 0.30;
  josh.look(-1, -0.1);
  fx.sweat(-0.80, 1.52, -1);
  yield 0.26;
  fx.sweat(-0.80, 1.52, -1);
  jeet.hold = 0.90;
  yield 0.10;

  // Josh looks at you: is he for real?
  josh
    ..face(0)
    ..look(0, 0)
    ..mouth(Mouth.flat);
  josh.sp.low.t = 0.34;
  josh.brows(1, -0.12, 0.098);
  yield 0.20;
  josh.blink(0.09);
  yield 0.22;
  fx.sweat(-0.80, 1.52, -1);
  yield* untilTapped(play, () sync* {
    yield 0.45;
    fx.sweat(-0.80, 1.52, -1);
    yield 0.45;
    josh.blink(0.09);
    fx.sweat(-0.80, 1.52, -1);
  });

  // Jeet lets go, steps back, winds up...
  jeet
    ..steps(null)
    ..shiver = 0
    ..arms(Arms.out, w: 20, z: 0.4)
    ..hold = 1
    ..eyes(Eyes.open)
    ..mouth(Mouth.oh);
  josh.shiver = 0;
  play.camX.to(-0.60, 13, 0.9);
  play.zoom.to(0.93, 11, 0.9);
  josh.sp.low.t = 0;
  josh
    ..brows(0)
    ..face(-30)
    ..look(-0.9, 0)
    ..tilt(-3);
  yield* hop(
    jeet,
    dx: -0.20,
    h: 0.10,
    pre: 0.02,
    k: 0.92,
    lean: 10,
    arms: null,
    fx: fx,
  );
  jeet
    ..turn(52)
    ..brows(1, 0.30, 0.092)
    ..mouth(Mouth.grit)
    ..look(0.9, 0)
    ..crouch(0.66, 30)
    ..tilt(-20, 24, 0.7)
    ..arms(Arms.back, w: 26, z: 0.6);
  josh.mouth(Mouth.sad);
  yield 0.24;
  josh.sp.big.t = 1.15;
  jeet.shiver = 0.7;
  yield 0.10;
  jeet.shiver = 0;

  // ...and BAM.
  void slam(int i, double around, double y) => jeet.arm(
    i,
    V3.zero,
    aim: (_) => josh.skin(around, y, 0.06),
    world: true,
    w: 60,
    z: 0.9,
    elbow: const V3(0, -1, 0),
    point: const V3(0.3, 1, 0.15),
    thumb: i == 1 ? const V3(1, 0, 0.4) : const V3(1, 0, 0.3),
  );
  jeet.hold = 1.16;
  jeet.sp.squash.to(1.16, 40, 0.6);
  jeet.tilt(46, 40, 0.8);
  jeet.sp.x.to(-1.40, 26, 1);
  slam(0, -66, 0.66);
  slam(1, -98, 0.84);
  jeet.feet[0].pitch.t = -52;
  jeet.feet[1].at = V3(jeet.shape.footX, 0.16, -0.42);
  jeet.feet[1].pitch.t = -74;
  fx.wind(-1.30, 0.75, 1, 3, 0.45);
  jeet.mouth(Mouth.big);
  yield 0.085;
  fx.bang(-0.40, 0.74, 1.15);
  cue(Cue.hit);
  play
    ..kick = 1
    ..rate = 0.06;
  play.camX.to(0.10, 13, 0.8);
  play.zoom.to(1, 10, 0.8);
  josh.sp.width.v -= 9;
  josh.sp.bendX.v += 1.6;
  josh
    ..eyes(Eyes.open)
    ..mouth(Mouth.big);
  josh.sp.big.t = 1.35;
  yield 0.05 * 0.06;
  play.rate = 1;

  // Josh goes flying.
  josh
    ..auto = false
    ..arms(Arms.high, w: 13, z: 0.35)
    ..fall = 2.9
    ..air = true
    ..gravity = 11
    ..drive = 4.9
    ..pivot = 0.55
    ..tilt(150, 5.2, 1);
  josh.sp.width.to(0.90);
  josh
    ..face(-20)
    ..look(-1, 0.3);
  for (final f in josh.feet) {
    f.pitch.t = -50;
  }
  fx
    ..wind(0.35, 0.7, 1, 4, 0.6)
    ..puff(0.15, 0, 6, 1.2);

  // Jeet can't stop: two wobbly hops on one foot.
  for (final h in jeet.hands) {
    h.stick = false;
  }
  jeet
    ..hold = 1
    ..arms(Arms.up, w: 20, z: 0.3)
    ..eyes(Eyes.open)
    ..mouth(Mouth.oh)
    ..brows(0);
  jeet.sp.x.to(-0.52, 13, 0.8);
  jeet.tilt(24, 15, 0.5);
  jeet.feet[0].pitch.t = 0;
  jeet.feet[1].at = V3(jeet.shape.footX, 0.22, -0.32);
  jeet.feet[1].pitch.t = -45;
  yield 0.16;
  jeet
    ..arms(Arms.out, w: 22, z: 0.3)
    ..jump(0.10, 0.20)
    ..tilt(-12, 15, 0.4);
  yield () => !jeet.air;
  fx.puff(jeet.x, 0, 3, 0, 0.8);
  jeet
    ..jump(0.07, 0.16)
    ..tilt(10, 15, 0.4)
    ..arms(Arms.up, w: 22, z: 0.3);
  yield () => !jeet.air;
  josh
    ..visible = false
    ..drive = 0;
  jeet
    ..stand()
    ..tilt(0)
    ..arms(Arms.out, w: 22, z: 0.4);
  cue(Cue.thud);
  yield 0.16;

  // Dusts his hands off, and a grin for you.
  jeet
    ..turn(0, 26, 0.62)
    ..face(0)
    ..look(0, 0)
    ..mouth(Mouth.smirk);
  jeet.sp.x.to(0, 9, 1);
  play.camX.to(0, 8, 0.95);
  void clap(bool up) {
    jeet
      ..arm(
        0,
        V3(-0.055, 0.93 + (up ? 0.07 : -0.05), 0.36),
        w: 44,
        z: 0.7,
        elbow: const V3(-1, -0.5, 0),
        point: const V3(0.35, 1, 0),
        thumb: const V3(0, 0.2, 1),
      )
      ..arm(
        1,
        V3(0.055, 0.93 + (up ? -0.05 : 0.07), 0.36),
        w: 44,
        z: 0.7,
        elbow: const V3(1, -0.5, 0),
        point: const V3(-0.35, 1, 0),
        thumb: const V3(0, 0.2, 1),
      );
  }

  jeet.look(0, -0.7);
  for (var k = 0; k < 4; k++) {
    clap(k.isOdd);
    jeet.squash(-0.5);
    if (k > 0) fx.puff(jeet.x, 0.98, 1, (k.isOdd ? 1 : -1) * 0.6, 0.7);
    yield 0.095;
  }
  jeet
    ..look(0, 0)
    ..mouth(Mouth.grin)
    ..eyes(Eyes.happy)
    ..arms(Arms.hips, w: 24, z: 0.42);
  yield* hop(jeet, h: 0.10, pre: 0.05, k: 0.88, arms: null, end: null, fx: fx);
  yield 0.25;
  jeet
    ..blink(0.05)
    ..eyes(Eyes.open);
  yield* untilTapped(play, () sync* {
    // That's that.
    for (final d in const [5.0, -5.0]) {
      jeet
        ..tilt(d)
        ..squash(-1);
      yield 0.85;
    }
  });
  jeet.tilt(0);
}

/// Day 60: Josh strolls off on his break, and Jeet takes over. A tap takes it
/// from one to the next.
Scene sixtyScene(Play play, Buddy josh, Buddy jeet, Fx fx, OnCue cue) sync* {
  josh
    ..gear = Gear.suitcase
    ..gearHand = 0
    ..gearTurn = -0.9
    ..eyes(Eyes.cool)
    ..mouth(Mouth.smirk)
    ..auto = false;
  jeet.visible = false;
  josh.sp.x.set(-1.85);
  josh.sp.yaw.set(48);
  josh.snap();
  void grip() => josh.arm(
    0,
    const V3(-0.50, 0.60, 0.16),
    w: 24,
    z: 0.5,
    elbow: const V3(-0.6, -0.8, -0.4),
    point: const V3(0, -1, 0.1),
    thumb: const V3(1, 0, 0.4),
  );
  grip();
  josh.hands[0].p = josh.wantOf(josh.hands[0]);
  play.kick = 0;
  josh
    ..steps(
      Gait(
        cadence: 2.1,
        stride: 0.20,
        lift: 0.12,
        bob: 0.055,
        duty: 0.52,
        press: 0.05,
        sway: 6,
        twist: 4,
        arms: false,
        k: 1,
      ),
    )
    ..drive = 1.55
    ..arm(
      1,
      V3.zero,
      aim: (b) {
        final p = math.sin((b.gait?.phase ?? 0) * 6.28);
        return V3(0.55, 0.72 + 0.10 * p, 0.10 + 0.26 * p);
      },
      w: 30,
      z: 0.6,
    );
  yield 0.30;
  cue(Cue.sixty);
  fx.confetti(0, 1.2, 40);
  yield () => josh.x > -0.22;
  josh
    ..drive = 0
    ..steps(null);
  josh.sp.x.to(-0.12, 14, 0.7);
  josh.tilt(-7);
  yield 0.10;
  josh
    ..turn(0)
    ..tilt(0);
  yield* hop(josh, h: 0.12, pre: 0.05, k: 0.84, arms: null, end: null, fx: fx);
  grip();
  yield 0.30;
  Scene rock(double back) sync* {
    for (final d in [5.0, back]) {
      josh
        ..tilt(d)
        ..squash(-0.9);
      yield 0.8;
    }
  }

  yield* untilTapped(play, () => rock(-4));
  josh.tilt(0);
  cue(Cue.onABreak);
  josh
    ..mouth(Mouth.grin)
    ..say(0.7, Mouth.smirk);
  yield* wave(josh);
  yield* untilTapped(play, () sync* {
    josh.arms(Arms.down, only: 1, w: 18, z: 0.4);
    // Not over what he's just said.
    yield* rock(1);
    yield* wave(josh, 1, 2);
  });
  josh.tilt(0);

  // Jeet bounds in; they slap hands as they pass.
  jeet.visible = true;
  jeet.sp.x.set(1.95);
  jeet.sp.yaw.set(-46);
  jeet
    ..mouth(Mouth.laugh)
    ..look(-0.6, 0)
    ..snap();
  josh
    ..turn(40)
    ..mouth(Mouth.laugh);
  yield* hop(
    jeet,
    dx: -0.60,
    h: 0.20,
    pre: 0.03,
    k: 0.82,
    fx: fx,
    end: Arms.up,
  );
  jeet.crouch(0.74);
  josh.crouch(0.74);
  yield 0.09;
  jeet
    ..arm(
      0,
      const V3(-0.40, 1.42, 0.22),
      w: 26,
      z: 0.5,
      elbow: const V3(-1, -0.2, 0),
      point: const V3(-0.2, 1, 0),
    )
    ..jump(0.30, -0.34);
  josh
    ..arm(
      1,
      const V3(0.52, 1.26, 0.26),
      w: 26,
      z: 0.5,
      elbow: const V3(1, -0.2, 0),
      point: const V3(0.2, 1, 0),
    )
    ..jump(0.30, 0.20);
  yield 0.19;
  final meet = josh.hands[1].p.to(jeet.hands[0].p, 0.5);
  fx.bang(meet.x, meet.y - 0.02, 0.85);
  cue(Cue.slap);
  play.kick = 0.6;
  yield () => !josh.air && !jeet.air;
  fx
    ..land(josh.x, 0)
    ..land(jeet.x, 0, 0.8);
  jeet.arms(Arms.down, w: 18, z: 0.4);
  grip();
  jeet
    ..turn(20)
    ..look(0.9, 0);
  yield 0.16;

  // And Josh is off.
  josh
    ..arm(
      1,
      V3.zero,
      aim: (b) =>
          V3(0.55, 0.72, 0.10 + 0.26 * math.sin((b.gait?.phase ?? 0) * 6.28)),
      w: 30,
      z: 0.6,
    )
    ..turn(50)
    ..steps(
      Gait(
        cadence: 2.5,
        stride: 0.22,
        lift: 0.14,
        bob: 0.06,
        duty: 0.50,
        press: 0.05,
        sway: 6,
        twist: 4,
        arms: false,
      ),
    )
    ..drive = 2.1
    ..mouth(Mouth.smirk);
  jeet.sp.z.to(-0.75, 14, 1);
  jeet.sp.x.to(-0.42, 9, 0.9);
  yield 0.35;
  jeet.arms(Arms.up, only: 1, w: 22, z: 0.4);
  play.go(wave(jeet, 1, 2));
  yield () => josh.x > 1.95;
  josh
    ..visible = false
    ..drive = 0
    ..steps(null);
  yield 0.10;
  jeet
    ..turn(0)
    ..look(0, 0)
    ..crouch(0.76)
    ..arms(Arms.back, w: 26);
  yield 0.08;
  jeet.sp.z.to(0, 14, 1);
  jeet
    ..jump(0.18, 0.42)
    ..arms(Arms.up, w: 24, z: 0.4);
  yield () => !jeet.air;
  fx.land(jeet.x, 0, 0.9);
  cue(Cue.myTurn);
  jeet
    ..arms(Arms.hips, only: 0, w: 22, z: 0.42)
    ..arm(
      1,
      const V3(0.40, 1.10, 0.34),
      w: 24,
      z: 0.4,
      elbow: const V3(1, -0.5, 0),
      point: const V3(0.1, 0.6, 1),
      thumb: const V3(-1, 0.4, 0),
    )
    ..tilt(-6)
    ..say(0.8, Mouth.grin);
  yield 0.9;
  cue(Cue.done);
}
