import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// Which version of the opening plays as the app starts.
enum OpeningCut {
  /// The day's first open: a dot splits into goo and sketches the AURA logo,
  /// fills it in and turns it; its dots gather into Josh, who jumps and
  /// cheers under the name; then it opens into the app.
  full,

  /// Every other open: the dot grows into the logo, the name rises in and
  /// the logo turns, its dots gather into Josh, he waves, and the app opens.
  quick;

  /// How long it plays, in seconds.
  double get seconds => switch (this) {
    full => 5.8,
    quick => 2.55,
  };
}

/// The middle of Josh's 200 by 230 grid (see JoshRig). The dot starts here,
/// at the middle of the screen, and the logo is centred on it.
const openingCentre = Offset(100, 115);

/// The AURA logo, on Josh's grid: nine dots round a ring and three inside.
/// Each inner dot is joined by goo to the three outer dots nearest it.
abstract final class OpeningLogo {
  /// How far the outer dots' centres are from the middle, and the inner ones'.
  static const ring = 70.5;
  static const inner = 25.5;

  /// Every dot's radius.
  static const dot = 19.5;

  /// The outer dot [k] (0 to 8), clockwise from the top.
  static Offset outer(int k) =>
      openingCentre + Offset.fromDirection(_degrees(-90 + 40.0 * k), ring);

  /// The inner dot [j] (0 to 2), clockwise from the top, turned on by
  /// [shift] outer dots (40 degrees each) as the middle turns like a gear.
  static Offset innerAt(int j, [double shift = 0]) =>
      openingCentre +
      Offset.fromDirection(innerAngle(j) + _degrees(40 * shift), inner);

  /// Where the inner dot [j] points: up, then down right, then down left.
  static double innerAngle(int j) => _degrees(-90 + 120.0 * j);

  /// How strongly the inner dot [j] holds the outer dot [k] once the middle
  /// has turned on by [shift]: each inner dot holds the three outer dots in
  /// front of it, letting go of one and taking the next as it turns.
  static double hold(int j, int k, double shift) {
    final o = ((k - (3 * j - 1)) % 9).toDouble();
    double round(double x) => (x % 9 + 9) % 9;
    if (round(o - shift) <= 2) return 1;
    final away = math.min(round(shift - o), round(o - shift - 2));
    return (1 - away).clamp(0.0, 1.0);
  }
}

double _degrees(double d) => d * math.pi / 180;

/// What each of the logo's twelve dots becomes when they gather into Josh,
/// in the order of the dots: the outer ones clockwise from the top, then the
/// inner ones. Each is a circle on his grid, where JoshRig draws him
/// standing at rest.
enum JoshPart {
  head(Offset(100, 62), 42),
  rightEar(Offset(138, 27), 17),
  rightCheek(Offset(126, 72), 30),
  rightHand(Offset(143, 155), 9.5),
  rightFoot(Offset(118, 213), 11),
  leftFoot(Offset(87, 213), 11),
  leftHand(Offset(57, 155), 9.5),
  leftCheek(Offset(74, 72), 30),
  leftEar(Offset(62, 27), 17),
  body(Offset(100, 148), 46),
  lower(Offset(100, 176), 32),
  tail(Offset(52, 182), 9);

  const JoshPart(this.at, this.radius);

  final Offset at;
  final double radius;

  /// Whether it starts as one of the logo's inner dots.
  bool get isInner => index >= 9;

  /// The logo dot it starts as: outer dot k, or inner dot j.
  int get dot => isInner ? index - 9 : index;
}

const _joshLinks = [
  (JoshPart.head, JoshPart.leftEar),
  (JoshPart.head, JoshPart.rightEar),
  (JoshPart.head, JoshPart.leftCheek),
  (JoshPart.head, JoshPart.rightCheek),
  (JoshPart.head, JoshPart.body),
  (JoshPart.body, JoshPart.lower),
  (JoshPart.body, JoshPart.leftHand),
  (JoshPart.body, JoshPart.rightHand),
  (JoshPart.lower, JoshPart.leftFoot),
  (JoshPart.lower, JoshPart.rightFoot),
  (JoshPart.lower, JoshPart.tail),
];

/// The pairs of dots goo can join, as dot numbers (see [JoshPart]): first
/// each inner dot with each outer one, for the logo, then Josh's.
final openingLinks = <(int, int)>[
  for (var j = 0; j < 3; j++)
    for (var k = 0; k < 9; k++) (9 + j, k),
  for (final (a, b) in _joshLinks) (a.index, b.index),
];

/// How many of [openingLinks] are the logo's.
const openingLogoLinks = 27;

/// Josh's arms run from these shoulders to his hands, as JoshRig draws a
/// cub, and this thick.
const openingShoulders = {
  JoshPart.leftHand: Offset(64, 119),
  JoshPart.rightHand: Offset(136, 119),
};
const openingArmWidth = 17.0;

/// One of the dots, at one moment.
class OpeningBlob {
  const OpeningBlob(this.at, this.radius, {this.fill = 1, this.outline = 0});

  /// Its centre on Josh's grid.
  final Offset at;
  final double radius;

  /// How solid it is: 1 is solid, lower is see-through, as in a sketch.
  final double fill;

  /// How strongly its sketched outline shows, 0 to 1.
  final double outline;
}

/// Everything the opening shows at one moment.
class OpeningFrame {
  const OpeningFrame({
    required this.blobs,
    required this.links,
    this.arms = 0,
    this.guides = 0,
    this.guidesFade = 1,
    this.colour = 0,
    this.joshSeconds = 0,
    this.name = 0,
    this.shrink = 0,
    this.reveal = 0,
  });

  /// One per dot, in the order of [JoshPart].
  final List<OpeningBlob> blobs;

  /// How strongly each pair in [openingLinks] is joined, 0 to 1.
  final List<double> links;

  /// How much of Josh's arms is drawn, 0 to 1.
  final double arms;

  /// How much of the sketch's guide lines is drawn, 0 to 1, and how
  /// strongly they show.
  final double guides;
  final double guidesFade;

  /// 0: a cream shape. 1: Josh in colour. Between: colour spreads out from
  /// his nose.
  final double colour;

  /// How far into his move Josh is, once he's coloured.
  final double joshSeconds;

  /// The name, 0 (hidden) to 1.
  final double name;

  /// 0 to 1 as Josh shrinks back into the dot.
  final double shrink;

  /// 0 to 1 as the dot opens out into the app.
  final double reveal;

  /// Whether the app shows fully: the opening is over.
  bool get done => reveal >= 1;
}

/// The opening [seconds] into [cut], where [dot] is the starting dot's
/// radius on Josh's grid.
OpeningFrame openingFrame(
  OpeningCut cut,
  double seconds, {
  required double dot,
}) => switch (cut) {
  OpeningCut.full => _full(seconds, dot),
  OpeningCut.quick => _quick(seconds, dot),
};

/// Where dot [part] sits in the logo, with the middle turned on by [shift].
Offset _inLogo(JoshPart part, double shift) => part.isInner
    ? OpeningLogo.innerAt(part.dot, shift)
    : OpeningLogo.outer(part.dot);

/// Where dot [part] sits in the three-armed blob the first dot splits into,
/// and how big it is there: the inner dots make the middle, and each arm is
/// the three outer dots one inner dot holds.
(Offset, double) _inSplit(JoshPart part) {
  if (part.isInner) return (openingCentre, 13);
  final arm = (part.dot + 1) % 9 ~/ 3;
  return (
    openingCentre + Offset.fromDirection(OpeningLogo.innerAngle(arm), 30),
    10,
  );
}

/// The logo's links: each inner dot holding its outer dots, by [strength].
Iterable<double> _logoLinks(double shift, double strength) => [
  for (var j = 0; j < 3; j++)
    for (var k = 0; k < 9; k++) OpeningLogo.hold(j, k, shift) * strength,
];

/// Each dot moved [gather] of the way into its place in Josh.
OpeningBlob _gathered(JoshPart part, OpeningBlob blob, double gather) =>
    gather <= 0
    ? blob
    : OpeningBlob(
        Offset.lerp(blob.at, part.at, gather)!,
        _lerp(blob.radius, part.radius, gather),
        fill: blob.fill,
        outline: blob.outline,
      );

OpeningFrame _full(double t, double dot) {
  final breathe = 1 + 0.12 * math.sin(math.pi * _p(t, 0, 0.2));
  final split = _eased(Curves.easeInOutCubic, t, 0.2, 0.6);
  final turn = _eased(Curves.easeInOutBack, t, 0.6, 1) * 2 * math.pi / 3;
  final wobble = 1 + 0.06 * math.sin(math.pi * _p(t, 0.6, 1));
  final spread = _eased(Curves.easeInOutCubic, t, 1, 1.45);
  final ghost = _eased(Curves.easeOut, t, 1, 1.35);
  final sketched = _eased(Curves.easeOut, t, 1.05, 1.4);
  final gear = 3 * _eased(Curves.easeInOutCubic, t, 2.05, 2.85);
  final gather = _eased(Curves.easeInOutCubic, t, 3.15, 3.5);

  final blobs = [
    for (final part in JoshPart.values)
      () {
        final (splitAt, splitRadius) = _inSplit(part);
        final inBlob = _rotate(
          Offset.lerp(openingCentre, splitAt, split)!,
          turn,
        );
        final from = part.isInner ? 1.5 : 1.53 + 0.03 * part.dot;
        final filling = _eased(Curves.easeOutCubic, t, from, from + 0.22);
        final radius =
            _lerp(
              _lerp(dot * breathe, splitRadius, split) * wobble,
              OpeningLogo.dot,
              spread,
            ) *
            (1 + 0.08 * math.sin(math.pi * filling));
        return _gathered(
          part,
          OpeningBlob(
            Offset.lerp(inBlob, _inLogo(part, gear), spread)!,
            radius,
            fill: _lerp(_lerp(1, 0.12, ghost), 1, filling),
            outline: 0.75 * sketched * (1 - filling),
          ),
          gather,
        );
      }(),
  ];

  // The arms hold on as it splits, let go as it spreads into the sketch,
  // join again once it's filled, and let go as the dots gather into Josh.
  final apart = _eased(Curves.easeIn, t, 1, 1.25);
  final joined = _eased(Curves.easeInOutCubic, t, 1.7, 2);
  final unlinked = _eased(Curves.easeIn, t, 3.15, 3.35);
  final logo = math.max(1 - apart, joined) * (1 - unlinked);
  final josh = _eased(Curves.easeInOutCubic, t, 3.3, 3.55);
  return _ending(
    t,
    OpeningFrame(
      blobs: blobs,
      links: [
        ..._logoLinks(gear, logo),
        for (var i = openingLogoLinks; i < openingLinks.length; i++) josh,
      ],
      arms: _eased(Curves.easeOutCubic, t, 3.35, 3.55),
      guides: _eased(Curves.easeInOutCubic, t, 1.05, 1.5),
      guidesFade: 1 - _eased(Curves.easeIn, t, 1.7, 2),
      colour: _eased(Curves.easeInOutCubic, t, 3.4, 3.7),
      joshSeconds: math.max(0, t - 3.65),
      name: _eased(Curves.easeOutCubic, t, 2, 2.4),
    ),
    shrinkFrom: 5.15,
    revealFrom: 5.45,
    end: OpeningCut.full.seconds,
  );
}

OpeningFrame _quick(double t, double dot) {
  final breathe = 1 + 0.12 * math.sin(math.pi * _p(t, 0, 0.08));
  final grow = _eased(Curves.easeInOutCubic, t, 0.08, 0.45);
  final swell = Curves.easeOutBack.transform(_p(t, 0.08, 0.45));
  final gear = 3 * _eased(Curves.easeInOutCubic, t, 0.5, 1);
  final gather = _eased(Curves.easeInOutCubic, t, 1.15, 1.4);
  final josh = _eased(Curves.easeInOutCubic, t, 1.25, 1.42);
  return _ending(
    t,
    OpeningFrame(
      blobs: [
        for (final part in JoshPart.values)
          _gathered(
            part,
            OpeningBlob(
              Offset.lerp(openingCentre, _inLogo(part, gear), grow)!,
              _lerp(dot * breathe, OpeningLogo.dot, swell),
            ),
            gather,
          ),
      ],
      links: [
        ..._logoLinks(gear, 1 - _eased(Curves.easeIn, t, 1.15, 1.27)),
        for (var i = openingLogoLinks; i < openingLinks.length; i++) josh,
      ],
      arms: _eased(Curves.easeOutCubic, t, 1.27, 1.42),
      colour: _eased(Curves.easeInOutCubic, t, 1.3, 1.5),
      joshSeconds: math.max(0, t - 1.45),
      name: _eased(Curves.easeOutCubic, t, 0.3, 0.6),
    ),
    shrinkFrom: 2,
    revealFrom: 2.25,
    end: OpeningCut.quick.seconds,
  );
}

/// Josh shrinking back into the dot, from [shrinkFrom], and the dot opening
/// out into the app, from [revealFrom] to [end].
OpeningFrame _ending(
  double t,
  OpeningFrame frame, {
  required double shrinkFrom,
  required double revealFrom,
  required double end,
}) {
  if (t < shrinkFrom) return frame;
  return OpeningFrame(
    blobs: frame.blobs,
    links: frame.links,
    arms: frame.arms,
    colour: frame.colour,
    joshSeconds: frame.joshSeconds,
    name: frame.name * (1 - _p(t, shrinkFrom, shrinkFrom + 0.15)),
    shrink: _p(t, shrinkFrom, revealFrom),
    reveal: _p(t, revealFrom, end),
  );
}

double _p(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);

double _eased(Curve curve, double t, double from, double to) =>
    curve.transform(_p(t, from, to));

double _lerp(double a, double b, double t) => a + (b - a) * t;

Offset _rotate(Offset point, double angle) {
  final d = point - openingCentre;
  final cos = math.cos(angle);
  final sin = math.sin(angle);
  return openingCentre +
      Offset(d.dx * cos - d.dy * sin, d.dx * sin + d.dy * cos);
}
