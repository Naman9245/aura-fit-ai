import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/widgets.dart';

/// Josh's look as his streak grows, from the growth sheet: on day 1 he's a
/// chubby cub, by day 90 he's all muscle. He never shrinks back.
enum JoshGrowth {
  day1(1, 0),
  day5(5, 0.12),
  day15(15, 0.3),
  day30(30, 0.5),
  day45(45, 0.68),
  day60(60, 0.84),
  day90(90, 1);

  const JoshGrowth(this.fromDay, this.fit);

  /// The streak, in days, this look starts at.
  final int fromDay;

  /// 0 for the cub, 1 for all muscle: his whole build follows this.
  final double fit;

  /// The look for a streak of [days].
  static JoshGrowth forStreak(int days) {
    var growth = day1;
    for (final g in values) {
      if (days >= g.fromDay) growth = g;
    }
    return growth;
  }

  /// Red wristbands from day 15, mint ones from day 45.
  Color? get wristbands => switch (this) {
    day1 || day5 => null,
    day15 || day30 => JoshColors.red,
    day45 || day60 || day90 => JoshColors.band,
  };
}

/// Josh's colours, taken from his character sheets.
abstract final class JoshColors {
  static const fur = Color(0xFFC07B47);
  static const furDark = Color(0xFFA2602F);
  static const line = Color(0xFF8E4F24);
  static const cream = Color(0xFFF3D1A4);
  static const crease = Color(0xFFD7A673);
  static const dark = Color(0xFF2B1B14);
  static const pink = Color(0xFFFFAEBC);
  static const blush = Color(0xFFFF8FA3);
  static const band = Color(0xFF79D0B0);
  static const bandDark = Color(0xFF4C9A86);
  static const shoe = Color(0xFFF6E3C6);
  static const red = Color(0xFFD9434A);
  static const redDark = Color(0xFFA8262D);
  static const board = Color(0xFF9A5A2A);
  static const paper = Color(0xFFF8EEDC);
  static const clip = Color(0xFFB5B0A8);
  static const spark = Color(0xFFFFC94D);
  static const sweat = Color(0xFF4DB3FF);
  static const sleepZ = Color(0xFF8F7DFF);
}

/// How his eyes look.
enum JoshEyes {
  /// Round and shiny, with two highlights. They blink.
  open,

  /// Laughing: ^ ^.
  happy,

  /// Asleep.
  shut,

  /// One open, one ^.
  wink,

  /// Determined: brows down.
  fierce,
}

/// How his mouth looks.
enum JoshMouth {
  /// The little "w" under his nose.
  smile,

  /// Open, with his tongue showing.
  open,

  /// Wide open, laughing.
  laugh,

  /// Teeth gritted: giving it everything.
  grin,

  /// A small "o": puffing mid-set.
  small,

  /// A soft curve: calm, or asleep.
  soft,
}

/// What a hand is doing.
enum JoshHand { paw, fist, point, thumb, open }

/// One arm, as two angles. Angles are in radians from hanging straight down.
@immutable
class JoshArm {
  const JoshArm(this.shoulder, this.elbow, [this.hand = JoshHand.paw]);

  /// Hanging at his side.
  static const rest = JoshArm(0.3, -0.2);

  /// Outward is positive: away from his body, then up past level.
  final double shoulder;

  /// The forearm's turn from the upper arm: positive carries on outward and
  /// up, negative folds it in across him.
  final double elbow;
  final JoshHand hand;

  static JoshArm lerp(JoshArm a, JoshArm b, double t) => JoshArm(
    _mix(a.shoulder, b.shoulder, t),
    _mix(a.elbow, b.elbow, t),
    t < 0.5 ? a.hand : b.hand,
  );
}

/// One leg. Angles are in radians from straight down, toward the right of
/// the screen positive.
@immutable
class JoshLeg {
  const JoshLeg(this.hip, [this.knee = 0]);

  final double hip;

  /// The shin swings this much further left of the thigh (back, when he
  /// faces right). Negative swings it right.
  final double knee;

  /// How far down his foot reaches from the hip; straight down is
  /// [JoshRig.legReach].
  double get reach =>
      JoshRig.thigh * math.cos(hip) + JoshRig.shin * math.cos(hip - knee);

  static JoshLeg lerp(JoshLeg a, JoshLeg b, double t) =>
      JoshLeg(_mix(a.hip, b.hip, t), _mix(a.knee, b.knee, t));
}

/// Everything about Josh at one moment: where he is, his joints, his face
/// and what he's holding. Moves are made of these, eased one into the next.
@immutable
class JoshPose {
  const JoshPose({
    this.x = 0,
    this.y = 0,
    this.lean = 0,
    this.stretch = 1,
    this.turn = 0,
    this.tilt = 0,
    this.left = JoshArm.rest,
    this.right = JoshArm.rest,
    this.leftLeg = const JoshLeg(-0.04),
    this.rightLeg = const JoshLeg(0.04),
    this.eyes = JoshEyes.open,
    this.mouth = JoshMouth.smile,
    this.lookX = 0,
    this.lookY = 0,
    this.blink = 0,
    this.breath = 0,
    this.clipboard = 0,
    this.dumbbell = 0,
    this.sparkles = 0,
    this.sleep = 0,
    this.sweat = 0,
    this.seconds = 0,
  });

  /// Off his spot, in grid units; negative [y] is up, off the ground.
  final double x;
  final double y;

  /// Leaning, in radians about his feet; positive leans right.
  final double lean;

  /// Squash (below 1) and stretch (above 1), about his feet.
  final double stretch;

  /// Turned toward the right of the screen (up to 1) or the left (to -1).
  final double turn;

  /// His head tipped, in radians; positive tips it right.
  final double tilt;

  /// The arm on the left of the screen, and the one on the right.
  final JoshArm left;
  final JoshArm right;
  final JoshLeg leftLeg;
  final JoshLeg rightLeg;

  final JoshEyes eyes;
  final JoshMouth mouth;

  /// Where his eyes look, -1 to 1.
  final double lookX;
  final double lookY;

  /// 0 open to 1 shut, for blinking.
  final double blink;

  /// 0 to 1: breathing in.
  final double breath;

  /// 0 to 1: how much of each prop shows. The clipboard is in his left arm,
  /// the dumbbell in his right hand.
  final double clipboard;
  final double dumbbell;
  final double sparkles;
  final double sleep;
  final double sweat;

  /// Time, for things that flutter and twinkle on their own.
  final double seconds;

  JoshPose copyWith({
    double? x,
    double? y,
    double? lean,
    double? stretch,
    double? turn,
    double? tilt,
    JoshArm? left,
    JoshArm? right,
    JoshLeg? leftLeg,
    JoshLeg? rightLeg,
    JoshEyes? eyes,
    JoshMouth? mouth,
    double? lookX,
    double? lookY,
    double? blink,
    double? breath,
    double? clipboard,
    double? dumbbell,
    double? sparkles,
    double? sleep,
    double? sweat,
    double? seconds,
  }) => JoshPose(
    x: x ?? this.x,
    y: y ?? this.y,
    lean: lean ?? this.lean,
    stretch: stretch ?? this.stretch,
    turn: turn ?? this.turn,
    tilt: tilt ?? this.tilt,
    left: left ?? this.left,
    right: right ?? this.right,
    leftLeg: leftLeg ?? this.leftLeg,
    rightLeg: rightLeg ?? this.rightLeg,
    eyes: eyes ?? this.eyes,
    mouth: mouth ?? this.mouth,
    lookX: lookX ?? this.lookX,
    lookY: lookY ?? this.lookY,
    blink: blink ?? this.blink,
    breath: breath ?? this.breath,
    clipboard: clipboard ?? this.clipboard,
    dumbbell: dumbbell ?? this.dumbbell,
    sparkles: sparkles ?? this.sparkles,
    sleep: sleep ?? this.sleep,
    sweat: sweat ?? this.sweat,
    seconds: seconds ?? this.seconds,
  );

  /// From [a] to [b]. His face changes halfway.
  static JoshPose lerp(JoshPose a, JoshPose b, double t) => JoshPose(
    x: _mix(a.x, b.x, t),
    y: _mix(a.y, b.y, t),
    lean: _mix(a.lean, b.lean, t),
    stretch: _mix(a.stretch, b.stretch, t),
    turn: _mix(a.turn, b.turn, t),
    tilt: _mix(a.tilt, b.tilt, t),
    left: JoshArm.lerp(a.left, b.left, t),
    right: JoshArm.lerp(a.right, b.right, t),
    leftLeg: JoshLeg.lerp(a.leftLeg, b.leftLeg, t),
    rightLeg: JoshLeg.lerp(a.rightLeg, b.rightLeg, t),
    eyes: t < 0.5 ? a.eyes : b.eyes,
    mouth: t < 0.5 ? a.mouth : b.mouth,
    lookX: _mix(a.lookX, b.lookX, t),
    lookY: _mix(a.lookY, b.lookY, t),
    blink: _mix(a.blink, b.blink, t),
    breath: _mix(a.breath, b.breath, t),
    clipboard: _mix(a.clipboard, b.clipboard, t),
    dumbbell: _mix(a.dumbbell, b.dumbbell, t),
    sparkles: _mix(a.sparkles, b.sparkles, t),
    sleep: _mix(a.sleep, b.sleep, t),
    sweat: _mix(a.sweat, b.sweat, t),
    seconds: b.seconds,
  );
}

double _mix(double a, double b, double t) => lerpDouble(a, b, t)!;

/// Draws Josh in a [pose] on a 200 by 230 grid, standing on y = 220.
class JoshRigPainter extends CustomPainter {
  JoshRigPainter({required this.pose, this.growth = JoshGrowth.day1});

  final JoshPose pose;
  final JoshGrowth growth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 200, size.height / 230);
    canvas
      ..save()
      ..translate(
        (size.width - 200 * scale) / 2,
        (size.height - 230 * scale) / 2,
      )
      ..scale(scale);
    JoshRig(pose, growth).paint(canvas);
    canvas.restore();
  }

  @override
  bool shouldRepaint(JoshRigPainter old) =>
      old.pose != pose || old.growth != growth;
}

/// Josh as a puppet: a head, a body, and arms and legs with joints. Paints
/// on the 200 by 230 grid.
class JoshRig {
  JoshRig(this.pose, this.growth, {this.fit});

  final JoshPose pose;
  final JoshGrowth growth;

  /// His build, if not [growth]'s: between two looks, as he grows.
  final double? fit;

  static const ground = 220.0;
  static const thigh = 11.0;
  static const shin = 10.0;
  static const legReach = thigh + shin;

  /// Where his head turns and tips about.
  static const neck = Offset(100, 108);
  static const head = Offset(100, 64);

  double get _fit => fit ?? growth.fit;
  // Turned, his body narrows: shoulders and hips come in.
  double get _narrow => 1 - 0.35 * pose.turn.abs();
  double get _shoulderX => (36 + 9 * _fit) * _narrow;
  double get _shoulderY => 119 - 2 * _fit - 1.2 * pose.breath;
  double get _upper => 18 + 2 * _fit;
  double get _fore => 16 + _fit;
  double get _armWidth => 17 + 10 * _fit;
  double get _foreWidth => 15.5 + 6 * _fit;
  double get _paw => 9.5 + 3 * _fit;
  double get _hipX => (15 + 3 * _fit) * (1 - 0.45 * pose.turn.abs());
  double get _legWidth => 17 + 3 * _fit;

  /// How far his feet are off the ground: the longer leg stands on it.
  double get _drop =>
      legReach - math.max(pose.leftLeg.reach, pose.rightLeg.reach);

  void paint(Canvas canvas) {
    final p = pose;
    final lift = math.max(0.0, -p.y);
    final shade = 1 - (lift / 70).clamp(0.0, 0.6);
    _oval(
      canvas,
      Offset(100 + p.x, ground + 1.5),
      46 * shade * (1 + 0.12 * _fit),
      5.5 * shade,
      const Color(0x40000000),
    );

    final sy = p.stretch;
    final sx = 1 + (1 - sy) * 0.7;
    canvas
      ..save()
      ..translate(p.x, p.y + _drop)
      ..translate(100, ground)
      ..rotate(p.lean)
      ..scale(sx, sy)
      ..translate(-100, -ground);

    _tail(canvas);
    // Turned, his far arm goes behind him.
    final farArm = p.turn > 0.2 ? -1.0 : (p.turn < -0.2 ? 1.0 : 0.0);
    if (farArm != 0) _arm(canvas, farArm < 0 ? p.left : p.right, farArm);
    _leg(canvas, p.leftLeg, -1);
    _leg(canvas, p.rightLeg, 1);
    _torso(canvas);
    if (p.clipboard > 0) _clipboard(canvas);
    canvas
      ..save()
      ..translate(neck.dx, neck.dy - 1.5 * p.breath)
      ..rotate(p.tilt)
      ..translate(-neck.dx, -neck.dy);
    _head(canvas);
    canvas.restore();
    if (farArm >= 0) _arm(canvas, p.left, -1);
    if (farArm <= 0) _arm(canvas, p.right, 1);
    if (p.sweat > 0) _sweatDrop(canvas);
    if (p.sleep > 0) {
      _z(canvas, const Offset(150, 30), 24, 0);
      _z(canvas, const Offset(168, 12), 17, -1.3);
    }
    canvas.restore();

    if (p.sparkles > 0) {
      canvas
        ..save()
        ..translate(p.x, p.y + _drop);
      _sparkles(canvas);
      canvas.restore();
    }
  }

  // The body.

  static const _torsoLevels = [
    // y, half-width as a cub, half-width at his fittest.
    [108.0, 24.0, 30.0],
    [120.0, 38.0, 55.0],
    [140.0, 47.0, 54.0],
    [162.0, 50.0, 39.0],
    [182.0, 45.0, 33.0],
    [195.0, 32.0, 25.0],
  ];

  /// The right half of his belly patch, top to bottom, between its top
  /// and bottom middles: as a cub, then at his fittest.
  static const _bellyCub = [
    Offset(113, 122),
    Offset(124, 129),
    Offset(129, 142),
    Offset(129, 156),
    Offset(125, 170),
    Offset(116, 182),
  ];
  static const _bellyFit = [
    Offset(114, 123),
    Offset(129, 126),
    Offset(134, 138),
    Offset(130, 153),
    Offset(122, 169),
    Offset(113, 184),
  ];

  double _halfWidthAt(double y) {
    final levels = _torsoLevels;
    if (y <= levels.first[0]) {
      return _mix(levels.first[1], levels.first[2], _fit);
    }
    for (var i = 1; i < levels.length; i++) {
      if (y <= levels[i][0]) {
        final t = (y - levels[i - 1][0]) / (levels[i][0] - levels[i - 1][0]);
        return _mix(
          _mix(levels[i - 1][1], levels[i - 1][2], _fit),
          _mix(levels[i][1], levels[i][2], _fit),
          t,
        );
      }
    }
    return _mix(levels.last[1], levels.last[2], _fit);
  }

  Path _outline(
    List<List<double>> levels,
    double top,
    double bottom,
    double shift,
  ) {
    final f = _fit;
    final right = [
      for (final l in levels) Offset(100 + shift + _mix(l[1], l[2], f), l[0]),
    ];
    final left = [
      for (final l in levels.reversed)
        Offset(100 + shift - _mix(l[1], l[2], f), l[0]),
    ];
    return _smooth([
      Offset(100 + shift, top),
      ...right,
      Offset(100 + shift, bottom),
      ...left,
    ]);
  }

  void _torso(Canvas canvas) {
    final f = _fit;
    final breathe = 1 + 0.025 * pose.breath;
    canvas
      ..save()
      ..translate(100, 200)
      ..scale(1, breathe)
      ..translate(-100, -200);
    canvas
      ..translate(100, 0)
      ..scale(1 - 0.12 * pose.turn.abs(), 1)
      ..translate(-100, 0);
    _fill(canvas, _outline(_torsoLevels, 102, 201 - f, 0), JoshColors.fur);

    final shift = 9 * pose.turn;
    final half = [
      for (var i = 0; i < _bellyCub.length; i++)
        Offset.lerp(_bellyCub[i], _bellyFit[i], f)! - const Offset(100, 0),
    ];
    final squeeze = 1 - 0.2 * pose.turn.abs();
    _fill(
      canvas,
      _smooth([
        Offset(100 + shift, _mix(120, 131, f)),
        for (final o in half) Offset(100 + shift + o.dx * squeeze, o.dy),
        Offset(100 + shift, _mix(190, 195, f)),
        for (final o in half.reversed)
          Offset(100 + shift - o.dx * squeeze, o.dy),
      ]),
      JoshColors.cream,
    );

    // Pecs and abs come in as he gets fit.
    final muscle = ((f - 0.3) / 0.7).clamp(0.0, 1.0);
    if (muscle > 0) {
      final crease = JoshColors.crease.withValues(alpha: muscle);
      final c = 100 + shift;
      for (final s in [-1.0, 1.0]) {
        _stroke(
          canvas,
          Path()
            ..moveTo(c, 139)
            ..quadraticBezierTo(c + s * 11, 149, c + s * 24, 140),
          crease,
          2.4,
        );
      }
      _line(canvas, Offset(c, 150), Offset(c, 184), crease, 2.2);
      _line(canvas, Offset(c - 9, 162), Offset(c + 9, 162), crease, 2.2);
      _line(canvas, Offset(c - 8, 174), Offset(c + 8, 174), crease, 2.2);
    }
    canvas.restore();
  }

  void _tail(Canvas canvas) {
    final x = 100 - _halfWidthAt(182) - 1 - 8 * pose.turn;
    _circle(canvas, Offset(x, 182), 9, JoshColors.furDark);
  }

  void _leg(Canvas canvas, JoshLeg leg, double side) {
    final hip = Offset(100 + side * _hipX + 2 * pose.turn, 188);
    final knee = hip + _dir(leg.hip) * thigh;
    final shinAngle = leg.hip - leg.knee;
    final ankle = knee + _dir(shinAngle) * shin;
    final w = _legWidth / 2;
    final shape = Path.combine(
      PathOperation.union,
      _capsule(hip, w, knee, w * 0.95),
      _capsule(knee, w * 0.95, ankle, w * 0.88),
    );
    _contoured(canvas, shape, JoshColors.fur);

    // His sneaker, cream with a mint stripe, tipped with his shin.
    final toe = 2 + 5 * pose.turn;
    canvas
      ..save()
      ..translate(ankle.dx, ankle.dy)
      ..rotate(-shinAngle * 0.5);
    final shoe = RRect.fromLTRBR(
      -14 + toe,
      -3,
      15 + toe,
      11,
      const Radius.circular(7),
    );
    canvas.drawRRect(
      shoe.inflate(1.2),
      Paint()..color = JoshColors.line.withValues(alpha: 0.55),
    );
    canvas.drawRRect(shoe, Paint()..color = JoshColors.shoe);
    _line(
      canvas,
      Offset(-11 + toe, 6),
      Offset(12 + toe, 6),
      JoshColors.bandDark,
      2.4,
    );
    canvas.restore();
  }

  // The head.

  void _head(Canvas canvas) {
    final p = pose;
    final turn = p.turn;
    _bandTails(canvas);
    for (final s in [-1.0, 1.0]) {
      final ear = Offset(100 + s * 38 * (1 - 0.15 * turn.abs()) + 7 * turn, 27);
      _circle(canvas, ear, 17, JoshColors.fur);
      _circle(canvas, ear + Offset(-s * 3, 3), 9.5, JoshColors.pink);
    }
    final skull = _blob(head, 51, 44, 42);
    _fill(canvas, skull, JoshColors.fur);

    // The sweatband wraps round his forehead.
    final bx = 100 + 16 * turn;
    canvas
      ..save()
      ..clipPath(skull);
    _fill(
      canvas,
      Path()
        ..moveTo(40, 54)
        ..quadraticBezierTo(bx, 36, 160, 54)
        ..lineTo(160, 66)
        ..quadraticBezierTo(bx, 48, 40, 66)
        ..close(),
      JoshColors.band,
    );
    canvas.restore();

    _face(canvas);
  }

  void _bandTails(Canvas canvas) {
    final w = 2.2 * math.sin(pose.seconds * 7);
    final v = 2.2 * math.sin(pose.seconds * 7 + 1.3);
    _fill(
      canvas,
      Path()
        ..moveTo(55, 52)
        ..quadraticBezierTo(42, 44 + w, 29, 39 + w)
        ..quadraticBezierTo(33, 48 + w, 35, 55 + w)
        ..quadraticBezierTo(45, 56, 55, 60)
        ..close(),
      JoshColors.bandDark,
    );
    _fill(
      canvas,
      Path()
        ..moveTo(55, 57)
        ..quadraticBezierTo(44, 62 + v, 33, 71 + v)
        ..quadraticBezierTo(41, 73 + v, 47, 74 + v)
        ..quadraticBezierTo(51, 67, 57, 63)
        ..close(),
      JoshColors.bandDark,
    );
  }

  void _face(Canvas canvas) {
    final p = pose;
    final fx = 100 + 16 * p.turn;
    final mx = 100 + 19 * p.turn;
    final look = Offset(2.4 * p.lookX, 2 * p.lookY);

    // Blush under his eyes.
    for (final s in [-1.0, 1.0]) {
      _oval(
        canvas,
        Offset(fx + s * 31, 86),
        7.5,
        4.5,
        JoshColors.blush.withValues(alpha: 0.75),
      );
    }

    for (final s in [-1.0, 1.0]) {
      final c = Offset(fx + s * 20, 73) + look;
      final eyes = p.eyes;
      if (eyes == JoshEyes.happy || (eyes == JoshEyes.wink && s > 0)) {
        _stroke(
          canvas,
          Path()
            ..moveTo(c.dx - 7, c.dy + 2.5)
            ..quadraticBezierTo(c.dx, c.dy - 7, c.dx + 7, c.dy + 2.5),
          JoshColors.dark,
          3.2,
        );
      } else if (eyes == JoshEyes.shut) {
        _stroke(
          canvas,
          Path()
            ..moveTo(c.dx - 7, c.dy)
            ..quadraticBezierTo(c.dx, c.dy + 5.5, c.dx + 7, c.dy),
          JoshColors.dark,
          3.2,
        );
      } else {
        _roundEye(canvas, c, eyes == JoshEyes.wink ? 0 : p.blink);
        if (eyes == JoshEyes.fierce) _brow(canvas, c, s);
      }
    }

    // His muzzle, nose and mouth.
    _oval(canvas, Offset(mx, 88), 18.5, 14, JoshColors.cream);
    _oval(canvas, Offset(mx, 81), 5.8, 4.2, JoshColors.dark);
    _oval(canvas, Offset(mx - 1.8, 79.6), 1.8, 1.1, const Color(0x99FFFFFF));
    _mouth(canvas, mx);
  }

  void _roundEye(Canvas canvas, Offset c, double blink) {
    final open = 1 - blink;
    if (open < 0.18) {
      _stroke(
        canvas,
        Path()
          ..moveTo(c.dx - 6.5, c.dy + 1)
          ..quadraticBezierTo(c.dx, c.dy + 3.5, c.dx + 6.5, c.dy + 1),
        JoshColors.dark,
        3,
      );
      return;
    }
    canvas
      ..save()
      ..translate(c.dx, c.dy + 1)
      ..scale(1, open)
      ..translate(-c.dx, -c.dy - 1);
    _oval(canvas, c, 7.2, 8.4, JoshColors.dark);
    _circle(canvas, c + const Offset(2.3, -3), 2.9, const Color(0xFFFFFFFF));
    _circle(canvas, c + const Offset(-2.4, 3.2), 1.3, const Color(0xFFFFFFFF));
    canvas.restore();
  }

  void _brow(Canvas canvas, Offset c, double s) {
    // A lid of fur over the top of the eye, lower on the inside, and a brow.
    final outer = c.dx + s * 9;
    final inner = c.dx - s * 9;
    _fill(
      canvas,
      _poly([
        Offset(outer, c.dy - 13),
        Offset(inner, c.dy - 13),
        Offset(inner, c.dy - 2.5),
        Offset(outer, c.dy - 6.5),
      ]),
      JoshColors.fur,
    );
    _line(
      canvas,
      Offset(c.dx + s * 8, c.dy - 9.5),
      Offset(c.dx - s * 7, c.dy - 4.5),
      JoshColors.dark,
      3.2,
    );
  }

  void _mouth(Canvas canvas, double mx) {
    switch (pose.mouth) {
      case JoshMouth.smile:
        _line(canvas, Offset(mx, 84), Offset(mx, 87.5), JoshColors.dark, 2.2);
        _stroke(
          canvas,
          Path()
            ..moveTo(mx - 7.5, 86.5)
            ..quadraticBezierTo(mx - 3.75, 92, mx, 87.5)
            ..quadraticBezierTo(mx + 3.75, 92, mx + 7.5, 86.5),
          JoshColors.dark,
          2.2,
        );
      case JoshMouth.open || JoshMouth.laugh:
        final big = pose.mouth == JoshMouth.laugh;
        final w = big ? 9.5 : 7.5;
        final d = big ? 101.0 : 98.0;
        final mouth = Path()
          ..moveTo(mx - w, 86.5)
          ..quadraticBezierTo(mx, 88.5, mx + w, 86.5)
          ..cubicTo(mx + w, d - 4, mx + 3, d, mx, d)
          ..cubicTo(mx - 3, d, mx - w, d - 4, mx - w, 86.5)
          ..close();
        _fill(canvas, mouth, JoshColors.dark);
        canvas
          ..save()
          ..clipPath(mouth);
        _oval(canvas, Offset(mx, d - 1), w * 0.62, 4, JoshColors.blush);
        canvas.restore();
      case JoshMouth.grin:
        final teeth = Path()
          ..moveTo(mx - 11, 87)
          ..quadraticBezierTo(mx, 85, mx + 11, 87)
          ..quadraticBezierTo(mx + 10, 96, mx, 96.5)
          ..quadraticBezierTo(mx - 10, 96, mx - 11, 87)
          ..close();
        _fill(canvas, teeth, const Color(0xFFFFFDF8));
        canvas
          ..save()
          ..clipPath(teeth);
        _line(
          canvas,
          Offset(mx - 12, 91.6),
          Offset(mx + 12, 91.6),
          JoshColors.dark,
          1.3,
        );
        for (final dx in [-5.5, 0.0, 5.5]) {
          _line(
            canvas,
            Offset(mx + dx, 86),
            Offset(mx + dx, 97),
            JoshColors.dark,
            1.1,
          );
        }
        canvas.restore();
        _stroke(canvas, teeth, JoshColors.dark, 2);
      case JoshMouth.small:
        _oval(canvas, Offset(mx, 91.5), 3.4, 4.2, JoshColors.dark);
      case JoshMouth.soft:
        _stroke(
          canvas,
          Path()
            ..moveTo(mx - 5, 89)
            ..quadraticBezierTo(mx, 92.5, mx + 5, 89),
          JoshColors.dark,
          2.2,
        );
    }
  }

  // Arms and hands.

  void _arm(Canvas canvas, JoshArm arm, double side) {
    final p = pose;
    final f = _fit;
    final shoulder = Offset(100 + side * _shoulderX + 3 * p.turn, _shoulderY);
    final a1 = side * arm.shoulder;
    final elbow = shoulder + _dir(a1) * _upper;
    final a2 = side * (arm.shoulder + arm.elbow);
    final forward = _dir(a2);
    final wrist = elbow + forward * _fore;
    final paw = _paw;
    final hand = wrist + forward * (paw * 0.35);

    var shape = Path.combine(
      PathOperation.union,
      _capsule(shoulder, _armWidth / 2, elbow, _foreWidth / 2),
      _capsule(elbow, _foreWidth / 2, wrist, _foreWidth / 2 * 0.95),
    );
    // Muscle: a rounder shoulder, and a biceps that bulges on the inside of
    // the bend, more as he grows.
    if (f > 0) {
      final bend = math.sin(arm.elbow.abs().clamp(0.0, math.pi / 2));
      final along = _dir(a1);
      var inside = Offset(-along.dy, along.dx);
      if (inside.dx * forward.dx + inside.dy * forward.dy < 0) {
        inside = -inside;
      }
      shape = Path.combine(
        PathOperation.union,
        shape,
        _circlePath(shoulder, _armWidth / 2 * (1 + 0.22 * f)),
      );
      if (bend > 0.05) {
        shape = Path.combine(
          PathOperation.union,
          shape,
          _circlePath(
            shoulder +
                along * (_upper * 0.55) +
                inside * (_armWidth * 0.2 * bend),
            _armWidth / 2 * (0.85 + 0.5 * f * bend),
          ),
        );
      }
    }

    // His hand.
    switch (arm.hand) {
      case JoshHand.paw || JoshHand.fist:
        shape = Path.combine(
          PathOperation.union,
          shape,
          _circlePath(hand, paw),
        );
      case JoshHand.thumb:
        shape = Path.combine(
          PathOperation.union,
          shape,
          _circlePath(hand, paw),
        );
        final base = hand + Offset(-side * paw * 0.2, -paw * 0.45);
        shape = Path.combine(
          PathOperation.union,
          shape,
          _capsule(base, paw * 0.46, base + Offset(0, -paw * 0.85), paw * 0.4),
        );
      case JoshHand.point:
        shape = Path.combine(
          PathOperation.union,
          shape,
          _circlePath(hand, paw * 0.95),
        );
        final across = Offset(-forward.dy, forward.dx) * side;
        final base = hand + across * (paw * 0.38) + forward * (paw * 0.3);
        shape = Path.combine(
          PathOperation.union,
          shape,
          _capsule(base, paw * 0.36, base + forward * (paw * 1.15), paw * 0.32),
        );
      case JoshHand.open:
        final palm = Path()
          ..addOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: paw * 2.6,
              height: paw * 1.75,
            ),
          );
        final turned = palm.transform(
          (Matrix4.translationValues(
            hand.dx,
            hand.dy,
            0,
          )..rotateZ(-a2 + math.pi / 2)).storage,
        );
        shape = Path.combine(PathOperation.union, shape, turned);
    }

    final dumbbell = side > 0 ? p.dumbbell : 0.0;
    if (dumbbell > 0) _dumbbell(canvas, hand, a2, dumbbell);
    _contoured(canvas, shape, JoshColors.fur);

    final bands = growth.wristbands;
    if (bands != null) {
      final at = wrist - forward * (paw * 0.45);
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(-a2);
      final band = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: _foreWidth + 3, height: 6),
        const Radius.circular(3),
      );
      canvas.drawRRect(band, Paint()..color = bands);
      canvas.restore();
    }

    if (arm.hand case JoshHand.fist || JoshHand.thumb || JoshHand.point) {
      // Curled fingers.
      for (final dx in [-0.42, 0.08]) {
        _stroke(
          canvas,
          Path()..addArc(
            Rect.fromCircle(
              center: hand + Offset(dx * paw, paw * 0.18),
              radius: paw * 0.3,
            ),
            math.pi * 1.05,
            math.pi * 0.9,
          ),
          JoshColors.line,
          1.6,
        );
      }
    }
  }

  void _dumbbell(Canvas canvas, Offset hand, double angle, double show) {
    canvas
      ..save()
      ..translate(hand.dx, hand.dy)
      ..rotate(-angle)
      ..scale(show);
    // Across his hand: the bar runs level with his fist.
    _line(
      canvas,
      const Offset(-19, 0),
      const Offset(19, 0),
      JoshColors.redDark,
      6,
    );
    for (final x in [-17.0, 17.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, 0), width: 11, height: 25),
          const Radius.circular(4),
        ),
        Paint()..color = JoshColors.red,
      );
    }
    canvas.restore();
  }

  void _clipboard(Canvas canvas) {
    final p = pose;
    final arm = p.left;
    final shoulder = Offset(100 - _shoulderX + 3 * p.turn, _shoulderY);
    final elbow = shoulder + _dir(-arm.shoulder) * _upper;
    final wrist = elbow + _dir(-(arm.shoulder + arm.elbow)) * _fore;
    final centre = wrist + const Offset(-4, 9);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(-0.22)
      ..scale(p.clipboard);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: 34, height: 42),
        const Radius.circular(4),
      ),
      Paint()..color = JoshColors.board,
    );
    canvas.drawRect(
      Rect.fromLTRB(-13, -14, 13, 18),
      Paint()..color = JoshColors.paper,
    );
    for (final y in [-6.0, 0.0, 6.0, 12.0]) {
      _line(
        canvas,
        Offset(-9, y),
        Offset(y == 12 ? 2 : 9, y),
        JoshColors.crease,
        1.8,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: const Offset(0, -20), width: 14, height: 7),
        const Radius.circular(2.5),
      ),
      Paint()..color = JoshColors.clip,
    );
    canvas.restore();
  }

  // Extras.

  void _sweatDrop(Canvas canvas) {
    final fall = (pose.seconds / 1.6) % 1;
    canvas
      ..save()
      ..translate(0, 14 * fall);
    _fill(
      canvas,
      Path()
        ..moveTo(152, 44)
        ..cubicTo(157, 52, 159, 57, 152, 60)
        ..cubicTo(145, 57, 147, 52, 152, 44)
        ..close(),
      JoshColors.sweat.withValues(alpha: pose.sweat * (1 - fall)),
    );
    canvas.restore();
  }

  static const _sparkleSpots = [
    // x, y, size, phase.
    [28.0, 46.0, 9.0, 0.0],
    [172.0, 30.0, 11.0, 1.7],
    [184.0, 92.0, 7.0, 3.1],
    [18.0, 112.0, 6.0, 4.4],
    [178.0, 156.0, 8.0, 2.2],
    [24.0, 172.0, 7.0, 5.3],
    [150.0, 6.0, 5.0, 0.9],
    [54.0, 4.0, 5.0, 3.8],
  ];

  void _sparkles(Canvas canvas) {
    for (final s in _sparkleSpots) {
      final twinkle = 0.6 + 0.4 * math.sin(pose.seconds * 6 + s[3]);
      final size = 1.4 * s[2] * twinkle * pose.sparkles;
      if (size < 0.5) continue;
      final c = Offset(s[0], s[1]);
      _fill(
        canvas,
        Path()
          ..moveTo(c.dx, c.dy - size)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + size, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + size)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - size, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - size)
          ..close(),
        JoshColors.spark,
      );
    }
  }

  void _z(Canvas canvas, Offset at, double size, double delay) {
    final t = (pose.seconds - delay) / 2.6;
    final p = t - t.floorToDouble();
    final opacity = (p < 0.3 ? p / 0.3 : 1 - (p - 0.3) / 0.7) * pose.sleep;
    final painter = TextPainter(
      text: TextSpan(
        text: 'z',
        style: TextStyle(
          fontFamily: 'BarlowCondensed',
          fontWeight: FontWeight.w800,
          fontSize: size,
          color: JoshColors.sleepZ.withValues(alpha: opacity.clamp(0.0, 1.0)),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      at + Offset(8 * p, -16 * p) - Offset(0, painter.height * 0.8),
    );
    painter.dispose();
  }

  // Drawing helpers.

  /// Straight down at 0, turning toward the right of the screen.
  static Offset _dir(double angle) => Offset(math.sin(angle), math.cos(angle));

  /// A round head, wider than tall, a little fuller at the cheeks.
  static Path _blob(Offset c, double rx, double top, double bottom) {
    const k = 0.6;
    return Path()
      ..moveTo(c.dx + rx, c.dy)
      ..cubicTo(
        c.dx + rx,
        c.dy + k * bottom,
        c.dx + k * rx,
        c.dy + bottom,
        c.dx,
        c.dy + bottom,
      )
      ..cubicTo(
        c.dx - k * rx,
        c.dy + bottom,
        c.dx - rx,
        c.dy + k * bottom,
        c.dx - rx,
        c.dy,
      )
      ..cubicTo(
        c.dx - rx,
        c.dy - k * top,
        c.dx - k * rx,
        c.dy - top,
        c.dx,
        c.dy - top,
      )
      ..cubicTo(
        c.dx + k * rx,
        c.dy - top,
        c.dx + rx,
        c.dy - k * top,
        c.dx + rx,
        c.dy,
      )
      ..close();
  }

  /// A smooth closed curve through [points] (Catmull-Rom).
  static Path _smooth(List<Offset> points) {
    final n = points.length;
    final path = Path()..moveTo(points[0].dx, points[0].dy);
    for (var i = 0; i < n; i++) {
      final p0 = points[(i - 1 + n) % n];
      final p1 = points[i];
      final p2 = points[(i + 1) % n];
      final p3 = points[(i + 2) % n];
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      path.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    return path..close();
  }

  /// Two circles and the straight sides joining them.
  static Path _capsule(Offset a, double ra, Offset b, double rb) {
    final d = (b - a).distance;
    if (d <= (ra - rb).abs() + 0.01) {
      return _circlePath(ra >= rb ? a : b, math.max(ra, rb));
    }
    final phi = (b - a).direction;
    final alpha = math.acos(((ra - rb) / d).clamp(-1.0, 1.0));
    final a1 = a + Offset.fromDirection(phi + alpha, ra);
    final b1 = b + Offset.fromDirection(phi + alpha, rb);
    final a2 = a + Offset.fromDirection(phi - alpha, ra);
    return Path()
      ..moveTo(a1.dx, a1.dy)
      ..lineTo(b1.dx, b1.dy)
      ..arcTo(
        Rect.fromCircle(center: b, radius: rb),
        phi + alpha,
        -2 * alpha,
        false,
      )
      ..lineTo(a2.dx, a2.dy)
      ..arcTo(
        Rect.fromCircle(center: a, radius: ra),
        phi - alpha,
        -(2 * math.pi - 2 * alpha),
        false,
      )
      ..close();
  }

  static Path _circlePath(Offset c, double r) =>
      Path()..addOval(Rect.fromCircle(center: c, radius: r));

  static Path _poly(List<Offset> points) => Path()..addPolygon(points, true);

  /// Fur with a soft darker edge, as where an arm crosses his body.
  static void _contoured(Canvas canvas, Path path, Color color) {
    canvas
      ..drawPath(
        path,
        Paint()
          ..color = JoshColors.line.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(path, Paint()..color = color);
  }

  static void _fill(Canvas canvas, Path path, Color color) =>
      canvas.drawPath(path, Paint()..color = color);

  static void _stroke(Canvas canvas, Path path, Color color, double width) =>
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

  static void _line(
    Canvas canvas,
    Offset a,
    Offset b,
    Color color,
    double width,
  ) => canvas.drawLine(
    a,
    b,
    Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round,
  );

  static void _oval(
    Canvas canvas,
    Offset c,
    double rx,
    double ry,
    Color color,
  ) => canvas.drawOval(
    Rect.fromCenter(center: c, width: rx * 2, height: ry * 2),
    Paint()..color = color,
  );

  static void _circle(Canvas canvas, Offset c, double r, Color color) =>
      canvas.drawCircle(c, r, Paint()..color = color);
}
