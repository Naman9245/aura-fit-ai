import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:flutter/widgets.dart';

/// A stage with one buddy on it, who comes and goes, changes his face, and
/// eats what you log.
abstract class BuddyStage extends Stage {
  BuddyStage(Who who, {super.random}) {
    // Nobody's here until he comes in.
    buddy = Buddy(who, random: random)..visible = false;
    play.who = [buddy];
  }

  late final Buddy buddy;

  /// Whether he's here, or on his way.
  bool isUp = false;

  /// Fades him out as he leaves: 1 is here, 0 is gone.
  final Spring fade = Spring(1, 26, 1);

  @override
  void everyStep(double h) {
    super.everyStep(h);
    fade.step(h);
  }

  /// How far along the view he stands, from 0 to 1.
  double at = 0.5;

  /// That, in pixels from the left.
  double xOf(double at);
  double get x => xOf(at);

  void up();
  void down();

  Job? _face;

  /// A face for a moment, then a smile again.
  void mood(Mouth mouth, [double seconds = 0.9]) {
    buddy.mouth(mouth);
    play.end(_face);
    _face = play.go(_smileAfter(seconds));
    wake();
  }

  Scene _smileAfter(double seconds) sync* {
    yield seconds;
    buddy.mouth(Mouth.smile);
  }

  void blink() {
    buddy.blink();
    wake();
  }

  /// Where his mouth is in the view: what you log flies there.
  Offset get mouthAt {
    final p = buddy.mouthPoint;
    final v = lens;
    return Offset(v.ox + p.x * v.ppm, v.oy - p.y * v.ppm);
  }

  double between(double a, double b) => a + random.nextDouble() * (b - a);

  Scene chew(double hit) sync* {
    final c = buddy
      ..mouth(Mouth.tiny)
      ..squash(-hit);
    yield 0.10;
    c.eyes(Eyes.happy);
    for (var i = 0; i < 3; i++) {
      c.sp.mouthHalf.v += i.isOdd ? 1.2 : -1;
      c.sp.mouthY.v -= 0.5;
      c.squash(i.isOdd ? -1.3 : 1.3);
      yield 0.09;
    }
    c.mouth(Mouth.laugh);
  }

  Scene calmDown() sync* {
    buddy
      ..eyes(Eyes.open)
      ..blink(0.04)
      ..mouth(Mouth.smile);
  }
}

/// All of him, standing on a bar: he walks along it as you log, waves, and
/// looks where you touch.
class StandStage extends BuddyStage {
  StandStage(super.who, {double? tall, super.random}) {
    buddy.follow = 1;
    ppm = (tall ?? (buddy.josh ? 132 : 146)) / buddy.shape.top;
  }

  late final double ppm;

  @override
  double xOf(double at) =>
      limit(at * size.width, 46, size.width < 92 ? 46 : size.width - 46);

  @override
  Lens get lens => Lens(
    ox: 0,
    oy: size.height + 3,
    ppm: ppm,
    shadow: 0.75,
    alpha: limit(fade.x, 0, 1),
  );

  @override
  Rect get area => Rect.fromLTRB(-22, -90, size.width + 22, size.height + 36);

  @override
  void resized(Size size) {
    super.resized(size);
    buddy.sp.x.set(x / ppm);
  }

  Job? _walk;

  /// Goes to [at] along the bar: on foot if he's here, or at once.
  void to(double at, {bool now = false}) {
    this.at = at;
    if (size.isEmpty) return;
    final place = x / ppm;
    if (now || !isUp) {
      buddy.sp.x.set(place);
    } else if ((place - buddy.sp.x.t).abs() > 0.05) {
      play.end(_walk);
      _walk = play.go(_walkTo(place));
    }
    wake();
  }

  Scene _walkTo(double place) sync* {
    final c = buddy;
    final d = signOf(place - c.x);
    final speed = limit((place - c.x).abs() * 1.7, 1.1, 3.2);
    c
      ..turn(d * 44)
      ..look(d * 0.7, 0)
      ..follow = 0
      ..steps(
        Gait(
          cadence: 2.2 + speed * 0.75,
          stride: 0.17,
          lift: 0.13,
          bob: 0.045,
          duty: 0.5,
          press: 0.05,
          sway: 5,
        ),
      )
      ..drive = d * speed;
    yield () => (place - c.x) * d < 0.07;
    c
      ..drive = 0
      ..steps(null);
    c.sp.x.to(place, 15, 0.7);
    c
      ..turn(0)
      ..look(0, 0)
      ..arms(Arms.down, w: 20, z: 0.4);
    yield 0.05;
    yield* hop(c, h: 0.07, pre: 0.04, k: 0.90, arms: null, end: null);
    c.follow = 1;
  }

  @override
  void up() {
    if (isUp) return;
    isUp = true;
    play
      ..stop()
      ..go(_enter());
    wake();
  }

  Scene _enter() sync* {
    final c = buddy
      ..visible = true
      ..steps(null)
      ..drive = 0
      ..gripping = false;
    fade.set(1);
    c.sp.x.set(x / ppm);
    c.sp.y.set(1.05);
    c
      ..snap()
      ..air = true
      ..fall = -2.2
      ..arms(Arms.high, w: 24, z: 0.4)
      ..mouth(Mouth.laugh);
    yield () => !c.air;
    fx.land(c.x, 0, 0.9);
    c.arms(Arms.up, w: 22, z: 0.4);
    yield 0.14;
    c
      ..mouth(Mouth.smile)
      ..arms(Arms.down, w: 18, z: 0.4);
    yield 0.1;
    yield* wave(c, 0, 2);
    c
      ..arms(Arms.down, w: 18, z: 0.4)
      ..follow = 1;
    play.go(_live(), idle: true);
  }

  // Left alone, he waves, hops or rocks on his feet now and then.
  Scene _live() sync* {
    final c = buddy;
    for (;;) {
      yield between(3.2, 6.5);
      if (!isUp || c.gait != null || c.air) continue;
      final k = random.nextDouble();
      wake(1.4, true);
      if (k < 0.45) {
        c.mouth(Mouth.grin);
        yield* wave(c, 0);
        c
          ..arms(Arms.down, w: 18, z: 0.4)
          ..mouth(Mouth.smile);
      } else if (k < 0.75) {
        yield* hop(c, h: 0.10, pre: 0.06, k: 0.86);
      } else {
        for (final d in const [7.0, -7.0, 5.0, 0.0]) {
          c
            ..tilt(d)
            ..squash(-0.7);
          yield 0.22;
        }
      }
    }
  }

  @override
  void down() {
    if (!isUp) return;
    isUp = false;
    fade.t = 0;
    buddy.squash(-2);
    wake();
  }

  void gulp() {
    play.go(_eat());
    wake();
  }

  Scene _eat() sync* {
    yield* chew(4.5);
    yield* hop(buddy, h: 0.12, pre: 0.05, k: 0.84);
    yield 0.3;
    yield* calmDown();
  }

  /// A happy jump, for a poke or good news.
  void cheer() {
    if (!isUp || buddy.gait != null || buddy.air) return;
    play.go(_cheer());
    wake();
  }

  Scene _cheer() sync* {
    buddy
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy);
    yield* hop(buddy, h: 0.26, pre: 0.07, k: 0.74, arms: Arms.high, fx: fx);
    yield 0.12;
    yield* calmDown();
  }
}

/// Josh or Jeet looking over an edge, holding it: the view's bottom is the
/// edge, and only his hands come over it.
class LedgeStage extends BuddyStage {
  LedgeStage(
    super.who, {
    this.ppm = 182,
    this.shy = false,
    super.random,
    Who? guest,
  }) {
    _hide(buddy);
    if (guest != null) {
      final friend = Buddy(guest, random: random);
      _hide(friend);
      friend.follow = 0;
      friend.sp.z.set(-0.45);
      play.who = [buddy, friend];
      this.guest = friend;
    }
  }

  final double ppm;

  /// He keeps his eyes shut, for what's none of his business.
  final bool shy;
  Buddy? guest;

  void _hide(Buddy c) {
    c
      ..floor = -cutOf(c)
      ..noShadow = true
      ..follow = 2
      ..soft = 1.7;
    c.sp.y.set(c.floor - 0.85);
    c.snap();
  }

  @override
  double xOf(double at) {
    final w = size.width;
    final half = (reachOf(buddy) + 0.12) * ppm + 8;
    if (w < half * 2) return w / 2;
    return limit(24 + at * (w - 48), half, w - half);
  }

  @override
  Lens get lens =>
      Lens(ox: 0, oy: size.height, ppm: ppm, clip: size.height, shadow: 0);

  @override
  Rect get area => Rect.fromLTRB(0, -150, size.width, size.height + 34);

  @override
  void resized(Size size) {
    super.resized(size);
    buddy.sp.x.set(x / ppm);
    guest?.sp.x.set(xOf(1.02) / ppm + 0.02);
  }

  void to(double at, {bool now = false}) {
    this.at = at;
    if (size.isEmpty) return;
    final place = x / ppm;
    if (now || !isUp) {
      if (now && isUp) {
        buddy.sp.x.to(place, 40, 1);
      } else {
        buddy.sp.x.set(place);
      }
    } else if ((place - buddy.sp.x.t).abs() > 0.06) {
      play.go(_hopTo(place));
    }
    wake();
  }

  Scene _hopTo(double place) sync* {
    final c = buddy;
    final dx = place - c.x;
    c.crouch(0.86);
    yield 0.07;
    letGo(c);
    c
      ..jump(0.10 + (dx.abs() * 0.1).clamp(0.0, 0.12), dx)
      ..tilt(signOf(dx) * 10);
    yield () => !c.air;
    grab(c);
    c.tilt(0);
  }

  @override
  void up() {
    if (isUp) return;
    isUp = true;
    play.stop();
    for (final c in play.who) {
      play.go(_rise(c, c == guest ? 0.16 : 0));
    }
    wake();
  }

  Scene _rise(Buddy c, double wait) sync* {
    c.sp.y.set(c.floor - 0.85);
    c
      ..visible = true
      ..air = false
      ..arms(Arms.high, w: 30, z: 0.5)
      ..snap();
    c.sp.y.t = c.floor - 0.85;
    yield wait + 0.03;
    c.sp.y.to(c.floor, 23, 0.46);
    c.sp.squash
      ..set(1.16)
      ..asBefore();
    c.hold = 1;
    yield 0.13;
    grab(c);
    yield 0.12;
    c
      ..squash(-1.6)
      ..blink();
    if (c == guest) {
      c
        ..look(-1, 0)
        ..face(-26);
    }
    if (!shy) return;
    yield 0.35;
    c.close();
  }

  @override
  void down() {
    if (!isUp) return;
    isUp = false;
    for (final c in play.who) {
      letGo(c, Arms.down);
      c
        ..hold = 1
        ..air = false
        ..fall = 0
        ..squash(-1);
      c.sp.y.to(c.floor - 0.9, 21, 1);
    }
    wake();
  }

  void gulp() {
    play.go(_eat());
    wake();
  }

  Scene _eat() sync* {
    yield* chew(5.5);
    yield* _boing(0.10);
    yield 0.35;
    yield* calmDown();
  }

  Scene _boing(double height) sync* {
    final c = buddy..crouch(0.80);
    yield 0.07;
    letGo(c);
    c.jump(height);
    yield () => !c.air;
    grab(c);
  }

  void cheer() {
    if (!isUp || buddy.air) return;
    play.go(_cheer());
    wake();
  }

  Scene _cheer() sync* {
    buddy
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy);
    yield* _boing(0.20);
    yield 0.10;
    yield* _boing(0.08);
    yield 0.25;
    yield* calmDown();
  }
}

/// What he does when he's on his own.
enum SoloAct {
  /// Curls, between chats with you.
  lift,

  /// A big jump, confetti and a dance.
  win,

  /// Asleep on his feet.
  doze,

  /// Out for a walk.
  stroll,
}

/// All of him on his own: lifting on Train, resting on a rest day, or
/// dancing when you finish.
class SoloStage extends BuddyStage {
  SoloStage(super.who, {this.act = SoloAct.lift, super.random}) {
    if (act == SoloAct.lift) {
      buddy
        ..band = true
        ..gear = Gear.dumbbell
        ..gearHand = 1;
    }
    at = 0.5;
  }

  final SoloAct act;

  @override
  double xOf(double at) => at * size.width;

  @override
  Lens get lens {
    final h = size.height;
    final j = buddy.josh;
    return act == SoloAct.win
        ? Lens(
            ox: size.width / 2,
            oy: h - 12,
            // Room for his jumps, and for his arms either side.
            ppm: math.min((h - 20) / (j ? 1.95 : 2.2), size.width / 2),
          )
        : Lens(
            ox: size.width / 2 - (act == SoloAct.lift ? h * 0.07 : 0),
            oy: h - 12,
            ppm: (h - 10) / (j ? 1.44 : 1.66),
            shadow: 0.8,
          );
  }

  @override
  Rect get area => Rect.fromLTRB(-34, -46, size.width + 34, size.height + 20);

  // Only asleep is he still enough to draw half as often.
  @override
  bool get quiet => act == SoloAct.doze && super.quiet;

  @override
  void up() {
    if (isUp) return;
    isUp = true;
    play
      ..stop()
      ..go(_enter());
    wake();
  }

  Scene _enter() sync* {
    final c = buddy..visible = true;
    switch (act) {
      case SoloAct.win:
        c.sp.y.set(3.1);
        c
          ..snap()
          ..air = true
          ..fall = -3
          ..arms(Arms.high, w: 22, z: 0.4)
          ..mouth(Mouth.oh);
        yield () => !c.air;
        c.mouth(Mouth.grin);
        fx.land(0, 0, 1.2);
        play.go(win(c, fx), idle: true);
      case SoloAct.lift:
        c.sp.y.set(-1.6);
        c
          ..floor = 0
          ..arms(Arms.up)
          ..snap()
          ..mouth(Mouth.laugh)
          ..jump(1.74);
        yield () => !c.air;
        play.go(curls(c, fx), idle: true);
      case SoloAct.doze:
        play.go(doze(c, fx), idle: true);
      case SoloAct.stroll:
        c.sp.y.set(0.9);
        c
          ..snap()
          ..air = true
          ..arms(Arms.up)
          ..mouth(Mouth.laugh);
        yield () => !c.air;
        fx.land(0, 0);
        yield 0.1;
        play.go(stroll(c), idle: true);
    }
  }

  @override
  void down() {
    isUp = false;
    play.stop();
  }

  void poke() {
    if (!isUp) return;
    play.go(_poked());
    wake();
  }

  Scene _poked() sync* {
    if (act == SoloAct.doze) {
      buddy
        ..open()
        ..mouth(Mouth.oh)
        ..squash(-2);
      yield 0.8;
      buddy
        ..mouth(Mouth.tiny)
        ..close();
      return;
    }
    buddy
      ..eyes(Eyes.happy)
      ..squash(-4);
    yield 0.5;
    buddy
      ..eyes(Eyes.open)
      ..blink(0.04);
  }

  /// A set done: a little jump without putting the weight down.
  void cheer() {
    if (!isUp || buddy.air || act != SoloAct.lift) return poke();
    play.go(_yes());
    wake();
  }

  Scene _yes() sync* {
    final c = buddy
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy);
    yield* hop(c, h: 0.16, pre: 0.05, k: 0.82, arms: null, end: null, fx: fx);
    fx.confetti(0, 1.1, 10, 0.6);
    yield 0.35;
    c
      ..eyes(Eyes.open)
      ..blink(0.04);
  }
}
