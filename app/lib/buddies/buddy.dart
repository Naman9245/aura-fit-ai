import 'dart:math' as math;
import 'dart:typed_data';

import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/shape.dart';

/// A mouth: half its width, its top edge and its bottom edge.
enum Mouth {
  smile(0.040, -0.021, -0.021),
  flat(0.026, 0, 0),
  grin(0.052, -0.004, -0.040),
  laugh(0.060, 0.006, -0.066),
  oh(0.024, 0.024, -0.030),
  big(0.042, 0.034, -0.056),
  sad(0.034, 0.016, 0.016),
  grit(0.034, 0.010, -0.010),
  tiny(0.015, -0.007, -0.007),
  smirk(0.034, -0.016, -0.016),
  splat(0.052, 0.008, -0.016);

  const Mouth(this.half, this.top, this.bottom);

  final double half;
  final double top;
  final double bottom;
}

enum Eyes { open, happy, squeeze, cool }

/// What he's holding.
enum Gear { none, dumbbell, suitcase }

/// Where his arms rest, named for what they look like.
enum Arms { down, up, high, hips, out, back, head, chest, fists }

/// A place to reach for that can move, like someone's side.
typedef Aim = V3 Function(Buddy buddy);

/// A hand or a foot: where it is, and where it wants to be.
class Limb {
  Limb(this.s, {required this.w, required this.z});

  /// -1 on his right, 1 on his left (the left of the screen first).
  final double s;
  V3 p = V3.zero;
  V3 v = V3.zero;

  /// What it reaches for: [aim] when it moves, else [at]. In his body's
  /// own space unless [world].
  V3 at = V3.zero;
  Aim? aim;
  bool world = false;

  /// Kept on the floor under him, for feet.
  bool planted = false;

  /// Held to its place exactly, with no spring.
  bool stick = false;
  double w;
  double z;

  // Hands: which way the elbow, the fingers and the thumb point.
  V3 elbow = V3.zero;
  V3? point;
  bool pointWorld = false;
  V3 thumb = V3.zero;

  /// How far past its length an arm may stretch.
  double long = 1;

  /// The middle of his palm, worked out as he's drawn.
  V3 end = V3.zero;

  // Feet: how the toes tip, and how far they turn out.
  final Spring pitch = Spring(0, 30, 0.6);
  double out = 0;
  bool down = false;
}

/// How he runs or walks.
class Gait {
  Gait({
    this.cadence = 3,
    this.stride = 0.2,
    this.lift = 0.14,
    this.bob = 0.05,
    this.duty = 0.44,
    this.press = 0.06,
    this.sway = 2.5,
    this.twist = 5,
    this.jiggle = 0.9,
    this.wide,
    this.arms = true,
    this.forward = 0,
    this.k = 0,
    this.fade = 14,
    this.onStep,
  });

  /// Steps each second, for one foot.
  double cadence;
  double stride;
  double lift;
  double bob;
  double duty;
  double press;
  double sway;
  double twist;
  double jiggle;
  double? wide;

  /// Whether his arms swing with it.
  bool arms;
  double forward;

  /// How much of it shows: it grows from 0 to 1 as he sets off.
  double k;
  double fade;
  void Function(int foot)? onStep;
  double phase = 0;
}

/// Every part of him that's on a spring.
class Springs {
  Springs(bool josh) : belly = Spring(josh ? 0.045 : 0.004, 20, 0.2);

  final x = Spring(0, 16, 0.8);
  final y = Spring(0, 30, 0.8);
  final z = Spring(0, 16, 1);
  final yaw = Spring(0, 19, 0.72);
  final pitch = Spring(0, 20, 0.5);
  final tilt = Spring(0, 19, 0.42);

  /// Squash and stretch: his height, his width and his depth.
  final squash = Spring(1, 27, 0.30);
  final width = Spring(1, 24, 0.4);
  final thick = Spring(1, 24, 0.5);

  /// How his top trails behind when he speeds up or stops.
  final bendX = Spring(0, 17, 0.28);
  final bendZ = Spring(0, 17, 0.3);
  final Spring belly;

  // His face: where it points, his eyes, lids, brows and mouth.
  final faceYaw = Spring(0, 24, 0.62);
  final faceUp = Spring(0, 24, 0.6);
  final lookX = Spring(0, 34, 0.9);
  final lookY = Spring(0, 34, 0.9);
  final big = Spring(1, 26, 0.5);
  final blink = Spring(0, 60, 1);
  final low = Spring(0, 30, 0.9);
  final mouthHalf = Spring(0.04, 34, 0.6);
  final mouthTop = Spring(-0.02, 34, 0.6);
  final mouthBottom = Spring(-0.02, 34, 0.6);
  final mouthX = Spring(0, 26, 0.7);
  final mouthY = Spring(0, 26, 0.7);
  final brow = Spring(0, 40, 1);
  final browTilt = Spring(0, 30, 0.7);
  final browLift = Spring(0.10, 28, 0.5);

  /// All of them but [y], which falls when he jumps.
  late final List<Spring> rest = [
    x, z, yaw, pitch, tilt, squash, width, thick, bendX, bendZ, belly, //
    faceYaw, faceUp, lookX, lookY, big, blink, low, mouthHalf, mouthTop,
    mouthBottom, mouthX, mouthY, brow, browTilt, browLift,
  ];
}

/// Josh or Jeet, alive. Everything he does is a target for a spring, so he
/// squashes, stretches, overshoots and settles, and his hands reach real
/// points. [BuddyPainter] draws him from the numbers [pack] gives.
class Buddy {
  Buddy(this.who, {math.Random? random})
    : shape = BuddyShape.of(who),
      josh = who == Who.josh,
      sp = Springs(who == Who.josh),
      _random = random ?? math.Random() {
    band = who == Who.jeet;
    hands = [Limb(-1, w: 23, z: 0.5), Limb(1, w: 23, z: 0.5)];
    feet = [
      for (final s in [-1.0, 1.0])
        Limb(s, w: 34, z: 0.75)
          ..out = s * 6
          ..at = V3(s * shape.footX, 0, 0.02)
          ..planted = true,
    ];
    arms(Arms.down);
    mouth(Mouth.smile);
    snap();
  }

  final Who who;
  final BuddyShape shape;
  final bool josh;
  final Springs sp;
  final math.Random _random;
  late final List<Limb> hands;
  late final List<Limb> feet;

  // Jumping.
  double fall = 0;
  bool air = false;
  double gravity = 21;

  /// How hard a landing squashes him.
  double soft = 2.1;

  /// Kept from falling or springing up and down: a scene moves him.
  bool holdY = false;

  /// The height he stands at, and the height he turns about.
  double floor = 0;
  double pivot = 0.15;

  /// How tall he holds himself; under 1 is a crouch.
  double hold = 1;
  double breath = 1;

  /// Speed along the floor, in metres a second.
  double drive = 0;
  double shiver = 0;
  Gait? gait;

  Eyes eye = Eyes.open;
  bool band = false;
  Gear gear = Gear.none;
  int gearHand = 0;
  double gearTurn = 0;

  /// How far in front of his middle he's flattened, against the glass.
  double flat = 99;
  bool visible = true;

  /// Under 1 he's see-through, like someone who isn't here yet.
  double alpha = 1;

  /// He's a statue: he isn't moved, or drawn again.
  bool frozen = false;
  bool noShadow = false;
  bool gripping = false;

  /// Blinks by himself.
  bool auto = true;
  bool shut = false;
  double clock = 0;

  /// How much he watches your finger: 1 with his eyes and head, 2 with a
  /// lean too.
  int follow = 0;

  double _shutFor = 0;
  double _nextBlink = 1.2;
  double _talking = 0;
  double _syllable = 0;
  Mouth _restMouth = Mouth.smile;

  // What a gait or a shiver adds on top.
  double _addX = 0;
  double _addY = 0;
  double _addSquash = 0;
  double _addTilt = 0;
  double _addYaw = 0;

  // His body's axes, size and place, from [solve].
  V3 _ax = const V3(1, 0, 0);
  V3 _ay = V3.up;
  V3 _az = const V3(0, 0, 1);
  V3 _size = const V3(1, 1, 1);
  double _pivotNow = 0;
  V3 _place = V3.zero;
  double? _halfWidest;

  double get x => sp.x.x;
  double get y => sp.y.x;
  V3 get size => _size;
  double get addY => _addY;

  /// Everything where it's heading, at once.
  void snap() {
    sp.y.set(sp.y.t);
    for (final s in sp.rest) {
      s.set(s.t);
    }
    solve();
    for (final limb in [...hands, ...feet]) {
      limb
        ..p = _want(limb)
        ..v = V3.zero;
    }
    solve();
  }

  /// Puts him at [x], and at [y], at once, hands and feet and all: with only
  /// his body moved, his legs would stretch back to where he was.
  void place(double x, [double? y]) {
    final by = V3(x - sp.x.x, y == null ? 0 : y - sp.y.x, 0);
    sp.x.set(x);
    if (y != null) sp.y.set(y);
    for (final limb in [...hands, ...feet]) {
      // A hand on something that stays put stays with it.
      if (limb.world && limb.aim == null) continue;
      limb.p = limb.p + by;
    }
  }

  void solve() {
    final ya = (sp.yaw.x + _addYaw) * rad;
    final pi = sp.pitch.x * rad;
    final ti = -(sp.tilt.x + _addTilt) * rad;
    final cy = math.cos(ya);
    final sy = math.sin(ya);
    final cp = math.cos(pi);
    final spi = math.sin(pi);
    final ct = math.cos(ti);
    final st = math.sin(ti);
    V3 roll(double x, double y, double z) =>
        V3(ct * x - st * y, st * x + ct * y, z);
    _ax = roll(cy, 0, -sy);
    _ay = roll(sy * spi, cp, cy * spi);
    _az = roll(sy * cp, -spi, cy * cp);
    final q = math.max(0.35, sp.squash.x + _addSquash);
    final w = 1 / math.sqrt(q);
    _size = V3(
      w * sp.width.x,
      q,
      w * sp.thick.x / math.sqrt(math.max(0.05, sp.width.x)),
    );
    _pivotNow = pivot * q;
    _place = V3(sp.x.x + _addX, sp.y.x + _addY + _pivotNow, sp.z.x);
  }

  /// Where a point of his body at rest is now.
  V3 body(double x, double y, double z) {
    final k = y > 0 ? y * y : 0.0;
    final bx = (x + sp.bendX.x * k) * _size.x;
    final bz = (z + sp.bendZ.x * k) * _size.z;
    final by = y * _size.y - _pivotNow;
    return _place + _ax * bx + _ay * by + _az * bz;
  }

  V3 _dir(V3 v) => _ax * v.x + _ay * v.y + _az * v.z;

  /// Half his width at height [y].
  double half(double y) {
    final t = limit((shape.top - y) / (shape.top - shape.under), 0, 1);
    final k = 2 * t - 1;
    var f = 0.0;
    for (var i = 7; i >= 0; i--) {
      f = f * k + shape.outline[i];
    }
    return math.sqrt(math.max(t * (1 - t) * f, 0));
  }

  /// A point on his skin: [degrees] round from his front to his left, and
  /// [out] proud of it.
  V3 skin(double degrees, double y, [double out = 0]) {
    final r = half(y);
    final c = math.cos(degrees * rad);
    final s = math.sin(degrees * rad);
    final e = (y - 0.47) / 0.27;
    final belly = josh ? sp.belly.x * math.exp(-e * e) : 0.0;
    return body(
      s * (r + out),
      y,
      c * (r * shape.depth + out) + belly * math.max(c, 0),
    );
  }

  /// The middle of his mouth.
  V3 get mouthPoint => body(0, shape.mouthY, half(shape.mouthY));

  V3 _want(Limb h) {
    final a = h.aim?.call(this) ?? h.at;
    if (h.world) return a;
    if (h.planted) {
      final c = math.cos(sp.yaw.x * rad);
      final q = math.sin(sp.yaw.x * rad);
      final base = sp.y.x < floor - 0.02 ? sp.y.x : math.max(floor, sp.y.x);
      return V3(
        sp.x.x + c * a.x + q * a.z,
        base + a.y,
        sp.z.x - q * a.x + c * a.z,
      );
    }
    return body(a.x, a.y, a.z);
  }

  V3 wantOf(Limb limb) => _want(limb);

  /// Moves everything on by [h] seconds.
  void step(double h) {
    if (frozen) return;
    clock += h;
    // Jumping: thrown up, pulled down, squashed as hard as he fell.
    if (air) {
      fall -= gravity * h;
      sp.y.x += fall * h;
      sp.y.v = 0;
      sp.squash.t = 1 + limit(fall.abs() * 0.035, 0, 0.16);
      if (fall < 0 && sp.y.x <= floor) {
        sp.y.set(floor);
        air = false;
        final hit = math.min(-fall, 7);
        sp.squash.t = 1;
        sp.squash.v -= hit * soft;
        sp.belly.v += hit * 0.06;
        for (final f in feet) {
          f.pitch.to(0);
        }
        fall = 0;
      }
    } else if (!holdY) {
      sp.y.step(h);
    }
    final before = sp.x.v;
    for (final s in sp.rest) {
      s.step(h);
    }
    // Loose flesh: his top trails when he speeds up or stops.
    final ax = (sp.x.v - before) / h;
    sp.bendX.v -= limit(ax, -90, 90) * (josh ? 0.0032 : 0.0026) * h * 30;
    if (air) sp.belly.v += limit(gravity, -40, 40) * 0.0004;
    if (auto) {
      _nextBlink -= h;
      if (_nextBlink < 0) {
        blink();
        _nextBlink = 1.4 + _random.nextDouble() * 2.6;
        if (_random.nextDouble() < 0.2) _nextBlink = 0.22;
      }
    }
    if (!air) {
      sp.squash.t = hold * (1 + math.sin(clock * 2.9) * 0.010 * breath);
    }
    if (_shutFor > 0) {
      _shutFor -= h;
      sp.blink.t = 1;
      if (_shutFor <= 0) sp.blink.t = shut ? 1 : 0;
    }
    if (_talking > 0) _speak(h);
    if (drive != 0) {
      sp.x.x += drive * h;
      sp.x.t = sp.x.x;
      sp.x.v = 0;
    }
    _layers(h);
    solve();
    for (final q in hands) {
      _follow(q, h);
    }
    for (final q in feet) {
      _follow(q, h);
      if (q.stick) continue;
      q.pitch.step(h);
      if (!air && q.p.y < floor) {
        q.p = V3(q.p.x, floor, q.p.z);
        if (q.v.y < 0) q.v = V3(q.v.x, 0, q.v.z);
      }
    }
  }

  void _follow(Limb q, double h) {
    final a = _want(q);
    if (q.stick) {
      q
        ..p = a
        ..v = V3.zero;
      return;
    }
    final k = q.w * q.w;
    final c = 2 * q.z * q.w;
    final v = q.v + ((a - q.p) * k - q.v * c) * h;
    q
      ..v = v
      ..p = q.p + v * h;
  }

  static const _syllables = [
    Mouth.grin, Mouth.oh, Mouth.laugh, Mouth.tiny, Mouth.laugh, Mouth.grin, //
    Mouth.big,
  ];

  void _speak(double h) {
    _talking -= h;
    _syllable -= h;
    if (_syllable <= 0) {
      final m = _syllables[_random.nextInt(_syllables.length)];
      sp.mouthHalf.t = m.half;
      sp.mouthTop.t = m.top * 0.8;
      sp.mouthBottom.t = m.bottom * 0.8;
      _syllable = 0.065 + _random.nextDouble() * 0.055;
    }
    if (_talking <= 0) mouth(_restMouth);
  }

  // Steps and shakes. In a gait each foot plants, slides back under him,
  // kicks up and swings through, and his body dips on every step.
  void _layers(double h) {
    _addX = _addY = _addSquash = _addTilt = _addYaw = 0;
    if (shiver != 0) {
      _addX += math.sin(clock * 71) * 0.006 * shiver;
      _addTilt += math.sin(clock * 53) * 0.8 * shiver;
    }
    final g = gait;
    if (g == null) return;
    g.phase = (g.phase + g.cadence * h) % 1;
    g.k = math.min(1, g.k + h * g.fade);
    final d = g.duty;
    final k = g.k;
    const turn = math.pi * 2;
    for (var i = 0; i < 2; i++) {
      final f = feet[i];
      final p = (g.phase + i * 0.5) % 1;
      final double z;
      final double y;
      final double r;
      if (p < d) {
        final u = p / d;
        z = g.stride * (1 - 2 * u);
        y = 0;
        r = lerp(14, -26, u * u);
        if (!f.down) {
          f.down = true;
          g.onStep?.call(i);
        }
      } else {
        f.down = false;
        final u = (p - d) / (1 - d);
        final e = u * u * (3 - 2 * u);
        z = g.stride * (2 * e - 1);
        y = g.lift * math.sin(math.pi * u) * (1.35 - 0.7 * u);
        r = lerp(-62, 16, math.min(1, u * 1.15));
      }
      f
        ..planted = true
        ..world = false
        ..aim = null
        ..at = V3(
          f.s * (g.wide ?? shape.footX * 0.72),
          y * k,
          z * k + g.forward,
        )
        ..stick = k >= 1
        ..pitch.set(r * k);
    }
    final c = math.cos(2 * turn * (g.phase - d / 2));
    final s = math.sin(turn * (g.phase - d / 2 + 0.25));
    _addY += g.bob * (0.5 - 0.5 * c) * k;
    _addSquash -= g.press * c * k;
    _addTilt += g.sway * s * k;
    _addYaw += g.twist * math.sin(turn * g.phase) * k;
    sp.belly.v += c * g.jiggle * h * 14 * 0.06;
    if (!g.arms) return;
    final front = josh
        ? const V3(0.43, 0.90, 0.40)
        : const V3(0.27, 1.04, 0.32);
    final behind = josh
        ? const V3(0.55, 0.50, -0.20)
        : const V3(0.34, 0.68, -0.24);
    for (var i = 0; i < 2; i++) {
      final q = hands[i];
      final w = 0.5 - 0.5 * math.cos(turn * (g.phase + i * 0.5 - d * 0.1));
      final m = behind.to(front, w);
      q
        ..world = false
        ..aim = null
        ..at = V3(q.s * m.x, m.y - math.sin(math.pi * w) * 0.12, m.z)
        ..w = 40
        ..z = 0.8
        ..stick = false
        ..elbow = V3(q.s * 0.7, -0.7, -0.7)
        ..thumb = V3(-q.s, 0.6, 0)
        ..point = V3(-q.s * 0.15, lerp(-0.35, 0.85, w), 0.75)
        ..pointWorld = false;
    }
  }

  // ---- acting ----

  void mouth(Mouth m, [double? quick]) {
    sp.mouthHalf.to(m.half, quick);
    sp.mouthTop.to(m.top, quick);
    sp.mouthBottom.to(m.bottom, quick);
    sp.mouthX.t = m == Mouth.smirk ? 0.016 : 0;
    if (_talking <= 0) _restMouth = m;
  }

  void eyes(Eyes k) => eye = k;

  /// Where his eyes go, from -1 to 1 each way.
  void look(double x, double y) {
    sp.lookX.t = x;
    sp.lookY.t = y;
  }

  /// Turns his face, in degrees, without his body.
  void face(double yaw, [double up = 0, double w = 24, double? z]) {
    if ((yaw - sp.faceYaw.t).abs() > 16) blink();
    sp.faceYaw.to(yaw, w, z ?? 0.62);
    sp.faceUp.to(up, w, z ?? 0.6);
  }

  void blink([double seconds = 0.075]) => _shutFor = seconds;

  /// As he looks between blinks, for a picture that doesn't move.
  void pose() {
    _shutFor = 0;
    sp.blink.set(shut ? 1 : 0);
    if (_talking > 0) {
      _talking = 0;
      mouth(_restMouth);
      for (final s in [sp.mouthHalf, sp.mouthTop, sp.mouthBottom]) {
        s.set(s.t);
      }
    }
  }

  /// Shuts his eyes until [open].
  void close() {
    shut = true;
    blink(0.1);
  }

  void open() {
    shut = false;
    blink(0.04);
  }

  void brows(double show, [double tilt = 0, double lift = 0.105]) {
    sp.brow.t = show;
    sp.browTilt.t = tilt;
    sp.browLift.t = lift;
  }

  /// Moves his mouth as if talking, then leaves it as [rest].
  void say(double seconds, [Mouth? rest]) {
    _talking = seconds;
    if (rest != null) _restMouth = rest;
  }

  void turn(double degrees, [double? w, double? z]) {
    if ((degrees - sp.yaw.t).abs() > 14) blink();
    sp.yaw.to(degrees, w ?? sp.yaw.w0, z ?? sp.yaw.z0);
  }

  void tilt(double degrees, [double? w, double? z]) =>
      sp.tilt.to(degrees, w ?? sp.tilt.w0, z ?? sp.tilt.z0);

  void pitch(double degrees, [double? w, double? z]) =>
      sp.pitch.to(degrees, w ?? sp.pitch.w0, z ?? sp.pitch.z0);

  /// A knock up or down: he wobbles and settles.
  void squash(double v) => sp.squash.v += v;

  /// Sends one hand somewhere.
  void arm(
    int i,
    V3 at, {
    Aim? aim,
    bool world = false,
    double w = 23,
    double z = 0.5,
    V3? elbow,
    V3? point,
    bool pointWorld = false,
    V3? thumb,
  }) {
    final h = hands[i];
    h
      ..at = at
      ..aim = aim
      ..world = world
      ..w = w
      ..z = z
      ..stick = false
      ..elbow = elbow ?? V3(h.s * 0.8, -0.5, -0.35)
      ..point = point
      ..pointWorld = pointWorld
      ..thumb = thumb ?? V3(-h.s * 0.5, 0.4, 0.8);
  }

  /// Both arms, or [only] one, into a pose.
  void arms(Arms k, {int? only, double w = 23, double z = 0.5}) {
    for (var i = 0; i < 2; i++) {
      if (only != null && only != i) continue;
      final s = hands[i].s;
      final j = josh;
      final (V3 at, V3? elbow, V3 thumb, V3? point) = switch (k) {
        Arms.down => (
          V3(s * (j ? 0.53 : 0.335), j ? 0.52 : 0.575, 0.12),
          null,
          V3(-s * 0.75, 0, 0.65),
          null,
        ),
        Arms.up => (
          V3(s * (j ? 0.62 : 0.41), j ? 1.12 : 1.27, 0.10),
          V3(s, -0.25, 0.1),
          V3(-s, 0.3, 0.5),
          null,
        ),
        Arms.high => (
          V3(s * (j ? 0.50 : 0.30), j ? 1.30 : 1.47, 0.08),
          V3(s, 0.1, 0.1),
          V3(-s, 0.1, 0.5),
          null,
        ),
        Arms.hips => (
          V3(s * (j ? 0.47 : 0.285), j ? 0.50 : 0.60, 0.12),
          V3(s, 0.25, -0.25),
          V3.up,
          V3(-s * 0.8, -0.5, 0.2),
        ),
        Arms.out => (
          V3(s * (j ? 0.70 : 0.52), j ? 0.78 : 0.90, 0.12),
          V3(s * 0.2, -1, -0.2),
          const V3(0, 1, 0.2),
          null,
        ),
        Arms.back => (
          V3(s * (j ? 0.50 : 0.33), j ? 0.62 : 0.72, -0.36),
          V3(s, 0.1, -0.4),
          const V3(0, 0.3, -1),
          null,
        ),
        Arms.head => (
          V3(s * (j ? 0.33 : 0.235), j ? 1.20 : 1.42, 0.16),
          V3(s, 0.25, 0),
          V3(-s, 0.2, 0.4),
          null,
        ),
        Arms.chest => (
          V3(s * 0.13, j ? 0.74 : 0.90, j ? 0.52 : 0.32),
          V3(s, -0.5, 0.1),
          V3.up,
          V3(-s, 0.1, 0.1),
        ),
        Arms.fists => (
          V3(s * (j ? 0.42 : 0.30), j ? 0.92 : 1.02, j ? 0.42 : 0.30),
          V3(s * 0.8, -0.9, -0.2),
          V3(-s, 0.5, 0),
          V3(-s * 0.2, 1, 0.2),
        ),
      };
      arm(i, at, elbow: elbow, thumb: thumb, point: point, w: w, z: z);
    }
  }

  /// Both feet back under him.
  void stand() {
    for (final f in feet) {
      f
        ..planted = true
        ..world = false
        ..aim = null
        ..at = V3(f.s * shape.footX, 0, 0.02)
        ..stick = false
        ..pitch.t = 0;
    }
  }

  /// Starts running or walking, or stops with null.
  void steps(Gait? g) {
    gait = g;
    if (g != null) return;
    stand();
    for (final f in feet) {
      f
        ..down = false
        ..pitch.t = 0;
    }
  }

  void crouch([double k = 0.76, double w = 42]) {
    hold = k;
    sp.squash.to(k, w, 0.7);
  }

  /// Jumps [height] metres, landing [dx] along. The seconds it takes.
  double jump([double height = 0.3, double dx = 0]) {
    hold = 1;
    sp.squash.asBefore();
    fall = math.sqrt(2 * gravity * height);
    air = true;
    final time = 2 * fall / gravity;
    if (dx != 0) sp.x.to(sp.x.x + dx, 11 / time * 0.55, 1);
    for (final f in feet) {
      f
        ..stick = false
        ..pitch.to(-38);
    }
    sp.squash.v += 3;
    return time;
  }

  // ---- numbers for the drawing ----

  /// Whether he needs the version of the drawing code with what they carry:
  /// a dumbbell or a suitcase, or Josh's headband for training.
  bool get geared => gear != Gear.none || (josh && band);

  /// The numbers the drawing code gets: 32 rows of 4, in the order that
  /// shaders/buddy.glsl lists them.
  final Float32List packed = Float32List(128);

  /// The box round him, in metres, from the last [pack].
  V3 low = V3.zero;
  V3 high = V3.zero;

  void _put(int i, double a, double b, double c, double d) {
    final k = i * 4;
    packed[k] = a;
    packed[k + 1] = b;
    packed[k + 2] = c;
    packed[k + 3] = d;
  }

  void _putV(int i, V3 v, double d) => _put(i, v.x, v.y, v.z, d);

  void pack() {
    solve();
    final k = shape;
    void into(int i, V3 axis, double size, double more) =>
        _putV(i, axis * (1 / size), (more - axis.dot(_place)) / size);
    into(0, _ax, _size.x, 0);
    into(1, _ay, _size.y, _pivotNow);
    into(2, _az, _size.z, 0);
    _put(
      3,
      sp.bendX.x,
      sp.bendZ.x,
      josh ? sp.belly.x : 0,
      noShadow || sp.y.x < floor - 0.05 ? -99 : floor,
    );

    var lx = 1e3, ly = 1e3, lz = 1e3;
    var hx = -1e3, hy = -1e3, hz = -1e3;
    void grow(V3 p, double r) {
      lx = math.min(lx, p.x - r);
      ly = math.min(ly, p.y - r);
      lz = math.min(lz, p.z - r);
      hx = math.max(hx, p.x + r);
      hy = math.max(hy, p.y + r);
      hz = math.max(hz, p.z + r);
    }

    final wide = _halfWidest ??= [
      for (var i = 0; i < 40; i++) half(k.under + (k.top - k.under) * i / 39),
    ].reduce(math.max);
    final broad = wide * math.max(_size.x, _size.z);
    for (final y in [0.12, 0.5, 0.9, k.top - 0.25]) {
      grow(body(0, y, 0), broad * (y > 0.8 ? 0.86 : 1) + 0.03);
    }
    grow(body(0, k.top, 0), 0.06);

    // Four of these sit at the ends of the points on his limbs.
    final wideFoot = 1 / math.sqrt(math.max(0.6, math.min(_size.y, 1.0)));
    final narrow = math.min(_size.x, _size.y);
    final carried = gear == Gear.none ? 0 : gear.index * 2 + gearHand;
    final ends = [
      math.min(narrow, _size.z),
      wideFoot,
      flat,
      carried + (band ? 8.0 : 0.0),
    ];

    final bends = [0.0, 0.0];
    for (var i = 0; i < 2; i++) {
      final h = hands[i];
      final s = k.shoulder;
      final toHand = (h.p - body(h.s * s.x, s.y, s.z)).unit;
      final lift = limit(toHand.dot(_ay), -1, 1);
      final fwd = limit(toHand.dot(_az), -1, 1);
      final sh = body(
        h.s * (s.x - math.max(lift, 0) * 0.035),
        s.y + (lift > 0 ? 0.085 : 0.03) * lift,
        s.z + fwd * 0.07,
      );
      var hand = h.p;
      final e = hand - sh;
      var c = math.max(e.length, 1e-5);
      final reach = k.armLength * h.long;
      final longest = reach * 1.75;
      if (c > longest) {
        hand = sh + e * (longest / c);
        c = longest;
      }
      final uu = e.unit;
      final el = _dir(h.elbow);
      var v = el - uu * el.dot(uu);
      if (v.length < 0.05) v = const V3(0, -1, 0) - uu * -uu.y;
      v = v.unit;
      // The circle whose arc is as long as his arm and ends at his hand.
      final r = math.min(c / reach, 0.9985);
      var th = math.sqrt(6 * (1 - r));
      for (var n = 0; n < 4; n++) {
        th -= (math.sin(th) - r * th) / math.min(math.cos(th) - r, -1e-4);
      }
      th = limit(th, 0.07, 2.5);
      final rho = c / (2 * math.sin(th));
      final mid = sh.to(hand, 0.5);
      final centre = mid - v * (rho * math.cos(th));
      final thin = c > reach ? math.sqrt(reach / c) : 1.0;
      var point = uu * math.cos(th) - v * math.sin(th);
      final wanted = h.point;
      if (wanted != null) {
        point = (h.pointWorld ? wanted : _dir(wanted)).unit;
      }
      var thumb = _dir(h.thumb);
      thumb = thumb - point * thumb.dot(point);
      thumb = (thumb.length < 0.05 ? V3.up : thumb).unit;
      final sag = rho * (1 - math.cos(th));
      final end = hand + point * k.handLength;
      final ar = k.armRadius;
      // Seen from the circle: along the arm, towards the elbow, and across.
      final across = uu.cross(v);
      V3 from(V3 d) => V3(d.dot(uu), d.dot(v), d.dot(across));
      final b = 14 + i * 5;
      _putV(b, centre, rho);
      _putV(b + 1, uu, math.sin(th));
      _putV(b + 2, v, math.cos(th));
      _putV(b + 3, from(point), th);
      _putV(b + 4, from(thumb), thin);
      bends[i] = math.max(ar.x, ar.z * 1.32) + sag;
      _putV(4 + i * 3, sh, i == 0 ? ends[0] : ends[3]);
      _putV(5 + i * 3, centre + v * rho, i == 0 ? ends[1] : bends[0]);
      _putV(6 + i * 3, end + point * (ar.z * 0.5), i == 0 ? ends[2] : bends[1]);
      grow(end, ar.z * 2.1);
      grow(mid + v * sag, ar.x);
      h.end = end;
    }

    for (var i = 0; i < 2; i++) {
      final f = feet[i];
      final hip = body(f.s * k.hipX, k.hipY, 0);
      final a = (sp.yaw.x + f.out) * rad;
      final p = f.pitch.x * rad;
      final (sa, ca) = (math.sin(a), math.cos(a));
      final (sp1, cp1) = (math.sin(p), math.cos(p));
      final toe = V3(sa * cp1, sp1, ca * cp1);
      final up = V3(-sp1 * sa, cp1, -sp1 * ca);
      final r = k.foot;
      final c = f.p + up * (r.y * 0.52) + toe * k.toe;
      _putV(10 + i * 2, hip, i == 0 ? narrow : _place.x);
      _putV(11 + i * 2, c, i == 0 ? _place.y - _pivotNow : _place.z);
      _putV(24 + i, f.p, sa);
      if (i == 0) {
        packed.setAll(26 * 4, [ca, sp1, cp1]);
      } else {
        packed[26 * 4 + 3] = ca;
        _put(31, math.cos(gearTurn), math.sin(gearTurn), sp1, cp1);
      }
      grow(c, r.z * 1.2);
    }

    // A headband leaves only so much room for his brows. Jeet's come down to
    // where all of them shows, or go when his eyes are squeezed shut: right on
    // top of those they'd look like one odd sign. Josh's would be over his
    // eyes, so he has none.
    var brow = limit(sp.brow.x, 0, 1);
    var browLift = sp.browLift.x;
    if (band) {
      final room =
          k.bandY - k.bandHalf - k.eyeY - 0.015 - 0.036 * sp.browTilt.x.abs();
      if (room < 0.07 || eye == Eyes.squeeze) brow = 0;
      browLift = math.min(browLift, room);
    }
    _put(27, sp.lookX.x, sp.lookY.x, sp.big.x, limit(sp.blink.x, 0, 1));
    _put(28, eye.index.toDouble(), sp.low.x, sp.browTilt.x, brow);
    _put(
      29,
      sp.mouthX.x,
      k.mouthY + sp.mouthY.x,
      math.max(sp.mouthHalf.x, 0.006),
      sp.mouthTop.x,
    );
    _put(
      30,
      math.min(sp.mouthBottom.x, sp.mouthTop.x),
      sp.faceYaw.x * rad,
      browLift,
      sp.faceUp.x,
    );
    if (gear == Gear.dumbbell) grow(hands[gearHand].end, 0.30);
    if (gear == Gear.suitcase) {
      grow(hands[gearHand].end + const V3(0, -0.36, 0), 0.30);
    }
    low = V3(lx, ly, lz);
    high = V3(hx, hy, hz);
  }
}
