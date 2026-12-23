import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';

// What Josh and Jeet do. Every move is built the same way: get ready, go
// fast, overshoot, settle.

/// One jump: crouch, up, land.
Scene hop(
  Buddy c, {
  double dx = 0,
  double h = 0.22,
  double pre = 0.08,
  double k = 0.78,
  double lean = 9,
  Arms? arms = Arms.up,
  Arms? end = Arms.down,
  Fx? fx,
}) sync* {
  final d = signOf(dx);
  c.crouch(k);
  if (arms != null) c.arms(Arms.back, w: 30);
  if (d != 0) c.tilt(-d * lean * 0.5, 34, 0.8);
  yield pre;
  c.jump(h, dx);
  if (d != 0) c.tilt(d * lean);
  if (arms != null) c.arms(arms, w: 26, z: 0.45);
  yield () => !c.air;
  fx?.land(c.x, c.floor, c.josh ? 1 : 0.8);
  if (d != 0) c.tilt(0);
  if (end != null) c.arms(end, w: 19, z: 0.38);
}

/// Runs to [to] and skids to a stop.
Scene dash(
  Buddy c,
  double to, {
  double speed = 4.2,
  double yaw = 54,
  double cadence = 5,
  double lean = 17,
  double back = 15,
  double stop = 0.20,
  Arms? end = Arms.down,
  Fx? fx,
}) sync* {
  final d = signOf(to - c.x);
  c
    ..turn(d * yaw, 40, 0.9)
    ..look(d * 0.6, 0)
    ..steps(
      Gait(
        cadence: cadence,
        stride: 0.23,
        lift: 0.20,
        bob: 0.05,
        press: 0.05,
        sway: 0,
      ),
    )
    ..tilt(d * lean, 26, 0.7)
    ..drive = d * speed;
  yield () => (to - c.x) * d < stop;
  c.drive = 0;
  c.sp.x.v = d * speed;
  c.sp.x.to(to, 15, 0.82);
  c.steps(null);
  final front = c.feet[d > 0 ? 0 : 1];
  front.at = V3(front.s * c.shape.footX, 0, 0.20);
  front.pitch.t = 24;
  c
    ..tilt(-d * back, 24, 0.5)
    ..arms(Arms.out, w: 24, z: 0.4);
  fx?.puff(c.x + d * 0.2, c.floor, 6, d);
  yield 0.17;
  c
    ..stand()
    ..tilt(0);
  if (end != null) c.arms(end, w: 18, z: 0.4);
}

/// Waves [hand], [times] times.
Scene wave(Buddy c, [int hand = 1, int times = 3]) sync* {
  final s = c.hands[hand].s;
  final j = c.josh;
  final at = V3(s * (j ? 0.66 : 0.46), j ? 1.16 : 1.30, 0.14);
  final elbow = V3(s, -0.3, 0.1);
  final thumb = V3(-s, 0.2, 0.5);
  c.arm(hand, at, w: 26, z: 0.42, elbow: elbow, thumb: thumb);
  yield 0.16;
  for (var k = 0; k < times; k++) {
    c.arm(
      hand,
      at + V3(s * 0.13, 0.02, 0),
      w: 30,
      z: 0.5,
      elbow: elbow,
      thumb: thumb,
    );
    yield 0.11;
    c.arm(
      hand,
      at + V3(-s * 0.10, 0.03, 0),
      w: 30,
      z: 0.5,
      elbow: elbow,
      thumb: thumb,
    );
    yield 0.11;
  }
}

/// Arms going everywhere.
void flail(Buddy c, [double k = 1]) {
  for (var i = 0; i < 2; i++) {
    final s = c.hands[i].s;
    c.arm(
      i,
      V3.zero,
      aim: (b) {
        final t = b.clock * 21 + i * 2.4;
        final j = b.josh;
        return V3(
          s * ((j ? 0.60 : 0.40) + 0.10 * math.cos(t) * k),
          (j ? 1.10 : 1.26) + 0.20 * math.sin(t) * k,
          0.10 + 0.14 * math.cos(t * 0.9 + 1),
        );
      },
      w: 40,
      z: 0.5,
      elbow: V3(s, -0.2, 0.1),
      thumb: V3(-s, 0.2, 0.5),
    );
  }
}

// ---- holding an edge: the edge is height 0, and he stands behind it ----

/// How far below the edge his feet are, when he looks over it.
double cutOf(Buddy c) => c.josh ? 0.640 : 0.870;

/// How far from his middle his hands hold the edge.
double reachOf(Buddy c) => c.josh ? 0.455 : 0.345;

void grab(Buddy c) {
  c.gripping = true;
  for (var i = 0; i < 2; i++) {
    final s = c.hands[i].s;
    c.arm(
      i,
      V3.zero,
      aim: (b) => V3(
        b.sp.x.x + s * reachOf(b) * (b.size.x * 0.5 + 0.5),
        0.030,
        0.50 + b.sp.z.x,
      ),
      world: true,
      w: 38,
      z: 0.55,
      elbow: V3(s, 0.2, 0.2),
      point: V3(s * 0.10, -0.80, 0.55),
      pointWorld: true,
      thumb: V3(-s, 0.1, 0.2),
    );
  }
}

void letGo(Buddy c, [Arms k = Arms.up]) {
  c
    ..gripping = false
    ..arms(k, w: 26, z: 0.45);
}

// ---- lifting, dancing and winning ----

/// Dumbbell curls: the arm does the work, the rest of him feels it.
Scene curls(Buddy c, Fx fx) sync* {
  final j = c.josh;
  final low = j ? const V3(0.60, 0.50, 0.20) : const V3(0.40, 0.58, 0.18);
  final high = j ? const V3(0.56, 0.98, 0.40) : const V3(0.37, 1.08, 0.32);
  const elbow = V3(0.7, -1, -0.3);
  const thumb = V3(-0.2, 0.4, 1);
  c
    ..turn(20)
    ..look(0.6, -0.3)
    ..face(6, -0.01)
    ..arms(Arms.hips, only: 0, w: 20, z: 0.45)
    ..arm(
      1,
      low,
      elbow: elbow,
      thumb: thumb,
      point: const V3(0.1, 0.1, 1),
      w: 16,
      z: 0.6,
    );
  yield 0.3;
  for (var n = 1; ; n++) {
    c
      ..mouth(Mouth.flat)
      ..brows(1, 0.10, 0.108)
      ..hold = 0.96
      ..arm(
        1,
        low,
        elbow: elbow,
        thumb: thumb,
        point: const V3(0.1, -0.5, 0.8),
        w: 13,
        z: 0.75,
      )
      ..look(0.6, -0.6);
    yield 0.46;
    c.hold = 0.90;
    yield 0.08;
    c
      ..hold = 1.05
      ..squash(2.2)
      ..brows(1, 0.34, 0.088)
      ..mouth(Mouth.grit)
      ..look(0.6, 0.2);
    c.sp.tilt.v -= 45;
    c.arm(
      1,
      high,
      elbow: elbow,
      thumb: thumb,
      point: const V3(-0.1, 1, 0.1),
      w: 25,
      z: 0.5,
    );
    yield 0.26;
    if (n.isEven) fx.sweat(c.x - 0.22, c.floor + c.shape.top + 0.02, -1);
    yield 0.14;
    if (n % 4 == 0) {
      c
        ..hold = 1
        ..turn(0)
        ..look(0, 0)
        ..face(0)
        ..brows(0)
        ..mouth(Mouth.laugh);
      yield 0.16;
      yield* hop(c, h: 0.12, pre: 0.05, k: 0.84, arms: null, end: null, fx: fx);
      c.eyes(Eyes.happy);
      yield 0.42;
      c
        ..eyes(Eyes.open)
        ..blink(0.04)
        ..turn(20)
        ..face(6, -0.01);
    }
  }
}

Scene dance(Buddy c, Fx fx) sync* {
  final j = c.josh;
  final up = V3(j ? 0.60 : 0.42, j ? 1.18 : 1.34, 0.12);
  final low = V3(j ? 0.56 : 0.38, j ? 0.66 : 0.78, 0.26);
  for (var n = 0; ; n++) {
    final d = n.isOdd ? 1.0 : -1.0;
    for (var i = 0; i < 2; i++) {
      final s = c.hands[i].s;
      final raised = s == d;
      final at = raised ? up : low;
      c.arm(
        i,
        V3(s * at.x, at.y, at.z),
        w: 26,
        z: 0.42,
        elbow: V3(s, raised ? -0.3 : -0.9, 0),
        thumb: V3(-s, 0.3, 0.4),
      );
    }
    c.tilt(d * 9, 22, 0.4);
    c.sp.x.to(d * 0.07, 20, 0.6);
    c.sp.yaw.t = d * 10;
    c.crouch(0.90);
    yield 0.07;
    c
      ..jump(0.055)
      ..eyes(n % 8 < 5 ? Eyes.happy : Eyes.open);
    yield () => !c.air;
    yield 0.07;
  }
}

/// A big jump, confetti, then a dance.
Scene win(Buddy c, Fx fx) sync* {
  c
    ..arms(Arms.back)
    ..crouch(0.62, 30)
    ..mouth(Mouth.grin);
  yield 0.16;
  c
    ..jump(0.62)
    ..arms(Arms.high, w: 28, z: 0.4)
    ..mouth(Mouth.laugh)
    ..eyes(Eyes.happy);
  fx.confetti(0, 1.1, 46, 1.05);
  for (final f in c.feet) {
    f.at = V3(f.s * 0.30, 0.04, 0.02);
    f.pitch.t = -20;
  }
  yield () => !c.air;
  c.stand();
  fx.land(0, 0, 1.2);
  yield 0.22;
  yield* dance(c, fx);
}

/// Asleep on his feet: slow, deep breaths and a sway.
Scene doze(Buddy c, Fx fx) sync* {
  c
    ..close()
    ..mouth(Mouth.tiny)
    ..breath = 2.6
    ..arms(Arms.down, w: 12, z: 0.8)
    ..face(0, -0.02, 8, 1);
  for (var n = 0; ; n++) {
    c.tilt(n.isEven ? 5 : -5, 3.2, 1);
    yield 0.9;
    final top = c.floor + c.shape.top;
    fx.snore(c.x + 0.30, top - 0.06);
    yield 0.5;
    fx.snore(c.x + 0.34, top, 1.4);
    yield 0.7;
    if (n % 4 == 3) {
      // Nods, wakes for a moment, and drops off again.
      c
        ..tilt(11, 5, 0.7)
        ..face(0, -0.05, 8, 1);
      yield 0.55;
      c
        ..squash(-1.4)
        ..open()
        ..mouth(Mouth.oh)
        ..tilt(0, 14, 0.5)
        ..face(0);
      yield 0.7;
      c
        ..mouth(Mouth.tiny)
        ..close();
    }
  }
}

/// Out for a walk, on the spot.
Scene stroll(Buddy c) sync* {
  c
    ..turn(26)
    ..look(0.5, 0.1)
    ..face(4)
    ..mouth(Mouth.smile)
    ..steps(
      Gait(
        cadence: 1.5,
        stride: 0.15,
        lift: 0.11,
        bob: 0.045,
        duty: 0.54,
        press: 0.05,
        sway: 5,
        twist: 4,
      ),
    );
  for (var n = 0; ; n++) {
    yield 2.4;
    if (n.isEven) {
      c
        ..look(0, 0)
        ..face(-22)
        ..mouth(Mouth.grin);
      yield 1.1;
      c
        ..look(0.5, 0.1)
        ..face(4)
        ..mouth(Mouth.smile);
    }
  }
}
