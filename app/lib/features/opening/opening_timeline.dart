import 'dart:math' as math;

import 'package:flutter/animation.dart';

/// Which version of the opening plays as the app starts.
enum OpeningCut {
  /// The day's first open: a dot splits into goo, sketches Josh, builds
  /// him, colours him in, shows the name, then opens into the app.
  full,

  /// Every other open: the dot grows into Josh, he's coloured in, and the
  /// app opens.
  quick;

  /// How long it plays, in seconds.
  double get seconds => switch (this) {
    full => 3.6,
    quick => 1.4,
  };
}

/// The middle of Josh's 200 by 230 grid (see JoshPainter). The dot starts
/// here, at the middle of the screen.
const openingCentre = Offset(100, 115);

/// The circles Josh is built from, on his grid, where JoshPainter draws
/// him standing at rest.
enum JoshPart {
  head(Offset(100, 96), 50, fillOrder: 1),
  leftEar(Offset(58, 58), 17, fillOrder: 0),
  rightEar(Offset(142, 58), 17, fillOrder: 0),
  muzzle(Offset(100, 114), 21, fillOrder: 1),
  body(Offset(100, 168), 45, fillOrder: 2),
  leftHand(Offset(40, 178), 7, fillOrder: 3),
  rightHand(Offset(166, 114), 7, fillOrder: 3),
  leftFoot(Offset(81, 207), 11, fillOrder: 3),
  rightFoot(Offset(119, 207), 11, fillOrder: 3);

  const JoshPart(this.at, this.radius, {required this.fillOrder});

  final Offset at;
  final double radius;

  /// When it fills in, top to bottom.
  final int fillOrder;

  /// Where it sits in the three-armed blob the dot first splits into, and
  /// how big it is there.
  (Offset, double) get split => switch (this) {
    JoshPart.body => (openingCentre, 13),
    JoshPart.head || JoshPart.muzzle => (openingCentre, 10),
    JoshPart.leftEar || JoshPart.rightEar => (_arm(-90), 10),
    JoshPart.leftHand || JoshPart.leftFoot => (_arm(150), 10),
    JoshPart.rightHand || JoshPart.rightFoot => (_arm(30), 10),
  };

  static Offset _arm(double degrees) =>
      openingCentre + Offset.fromDirection(degrees * math.pi / 180, 34);
}

/// The pairs of parts goo can join. The first five make Josh's shape; the
/// rest hold the split blob together.
const openingLinks = <(JoshPart, JoshPart)>[
  (JoshPart.head, JoshPart.leftEar),
  (JoshPart.head, JoshPart.rightEar),
  (JoshPart.head, JoshPart.body),
  (JoshPart.body, JoshPart.leftFoot),
  (JoshPart.body, JoshPart.rightFoot),
  (JoshPart.body, JoshPart.leftEar),
  (JoshPart.body, JoshPart.rightEar),
  (JoshPart.body, JoshPart.leftHand),
  (JoshPart.body, JoshPart.rightHand),
];

const _shapeLinks = 5;

/// Josh's arms run from these shoulders to his hands.
const openingShoulders = {
  JoshPart.leftHand: Offset(58, 150),
  JoshPart.rightHand: Offset(142, 146),
};

/// How thick his arms are when drawn in full, as JoshPainter draws a cub.
const openingArmWidth = 14.0;

/// One of the circles, at one moment.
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

  /// One per [JoshPart], in order.
  final List<OpeningBlob> blobs;

  /// How strongly each pair in [openingLinks] is joined, 0 to 1.
  final List<double> links;

  /// How much of his arms is drawn, 0 to 1.
  final double arms;

  /// How much of the sketch's guide lines is drawn, 0 to 1, and how
  /// strongly they show.
  final double guides;
  final double guidesFade;

  /// 0: a cream shape. 1: Josh in colour. Between: colour spreads out from
  /// his nose.
  final double colour;

  /// How far into his own movements Josh is: he waves once he's coloured.
  final double joshSeconds;

  /// The name under him, 0 (hidden) to 1.
  final double name;

  /// 0 to 1 as he shrinks back into the dot.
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

OpeningFrame _full(double t, double dot) {
  final breathe = 1 + 0.12 * math.sin(math.pi * _p(t, 0, 0.2));
  final split = _eased(Curves.easeInOutCubic, t, 0.2, 0.65);
  final turn = _eased(Curves.easeInOutBack, t, 0.65, 1) * math.pi / 3;
  final wobble = 1 + 0.06 * math.sin(math.pi * _p(t, 0.65, 1));
  final spread = _eased(Curves.easeInOutCubic, t, 1, 1.45);
  final ghost = _eased(Curves.easeOut, t, 1, 1.35);
  final sketched = _eased(Curves.easeOut, t, 1.05, 1.4);

  final blobs = [
    for (final part in JoshPart.values)
      () {
        final (splitAt, splitRadius) = part.split;
        final inBlob = _rotate(
          Offset.lerp(openingCentre, splitAt, split)!,
          turn,
        );
        final filling = _eased(
          Curves.easeOutCubic,
          t,
          1.6 + 0.08 * part.fillOrder,
          1.82 + 0.08 * part.fillOrder,
        );
        final radius =
            _lerp(
              _lerp(dot * breathe, splitRadius, split) * wobble,
              part.radius,
              spread,
            ) *
            (1 + 0.08 * math.sin(math.pi * filling));
        return OpeningBlob(
          Offset.lerp(inBlob, part.at, spread)!,
          radius,
          fill: _lerp(_lerp(1, 0.12, ghost), 1, filling),
          outline: 0.75 * sketched * (1 - filling),
        );
      }(),
  ];

  final apart = _eased(Curves.easeIn, t, 1, 1.25);
  final joined = _eased(Curves.easeInOutCubic, t, 1.75, 2.05);
  return _ending(
    t,
    OpeningFrame(
      blobs: blobs,
      links: [
        for (var i = 0; i < openingLinks.length; i++)
          i < _shapeLinks ? joined : 1 - apart,
      ],
      arms: _eased(Curves.easeOutCubic, t, 1.8, 2.05),
      guides: _eased(Curves.easeInOutCubic, t, 1.1, 1.6),
      guidesFade: 1 - _eased(Curves.easeIn, t, 1.7, 2),
      colour: _eased(Curves.easeInOutCubic, t, 2.05, 2.45),
      joshSeconds: math.max(0, t - 2.45),
      name: _eased(Curves.easeOutCubic, t, 2.2, 2.6),
    ),
    shrinkFrom: 2.95,
    revealFrom: 3.25,
    end: OpeningCut.full.seconds,
  );
}

OpeningFrame _quick(double t, double dot) {
  final breathe = 1 + 0.12 * math.sin(math.pi * _p(t, 0, 0.1));
  final grow = _eased(Curves.easeInOutCubic, t, 0.1, 0.45);
  final swell = Curves.easeOutBack.transform(_p(t, 0.1, 0.45));
  final release = _eased(Curves.easeIn, t, 0.3, 0.45);
  return _ending(
    t,
    OpeningFrame(
      blobs: [
        for (final part in JoshPart.values)
          OpeningBlob(
            Offset.lerp(openingCentre, part.at, grow)!,
            _lerp(dot * breathe, part.radius, swell),
          ),
      ],
      links: [
        for (var i = 0; i < openingLinks.length; i++)
          i < _shapeLinks ? 1 : 1 - release,
      ],
      arms: _eased(Curves.easeOutCubic, t, 0.3, 0.45),
      colour: _eased(Curves.easeInOutCubic, t, 0.45, 0.7),
      joshSeconds: math.max(0, t - 0.7),
    ),
    shrinkFrom: 0.85,
    revealFrom: 1.1,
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
