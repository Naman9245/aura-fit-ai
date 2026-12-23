import 'package:aurafit/buddies/maths.dart';

/// Who's in the app: Josh until day 60, then Jeet.
enum Who {
  josh('Josh'),
  jeet('Jeet');

  const Who(this.label);

  final String label;
}

/// How a buddy is built, in metres. Measured from their Blender models, so
/// the live ones have the same bodies.
class BuddyShape {
  const BuddyShape({
    required this.outline,
    required this.top,
    required this.under,
    required this.depth,
    required this.shoulder,
    required this.hipX,
    required this.hipY,
    required this.armLength,
    required this.armRadius,
    required this.handLength,
    required this.legRadius,
    required this.ankle,
    required this.foot,
    required this.toe,
    required this.footX,
    required this.shoulderBlend,
    required this.hipBlend,
    required this.eyeX,
    required this.eyeY,
    required this.mouthY,
    required this.bandY,
    required this.bandHalf,
  });

  static const josh = BuddyShape(
    outline: [
      0.80695, 0.78366, 0.60285, -0.89307, //
      -0.13061, 0.89903, 0.60304, 0.21702,
    ],
    top: 1.36,
    under: 0.12,
    depth: 0.93,
    shoulder: V3(0.315, 0.815, 0.02),
    hipX: 0.20,
    hipY: 0.25,
    armLength: 0.37,
    armRadius: V3(0.122, 0.098, 0.100),
    handLength: 0.055,
    legRadius: (0.140, 0.128),
    ankle: 0.085,
    foot: V3(0.138, 0.108, 0.160),
    toe: 0.040,
    footX: 0.205,
    shoulderBlend: 0.085,
    hipBlend: 0.09,
    eyeX: 0.150,
    eyeY: 1.065,
    mouthY: 1.000,
    bandY: 1.190,
    bandHalf: 0.052,
  );

  static const jeet = BuddyShape(
    outline: [
      0.27211, 0.13051, 0.36286, 0.02852, //
      0.52919, 0.26952, -0.2845, -0.26529,
    ],
    top: 1.60,
    under: 0.13,
    depth: 0.95,
    shoulder: V3(0.185, 0.900, 0.02),
    hipX: 0.115,
    hipY: 0.25,
    armLength: 0.385,
    armRadius: V3(0.080, 0.066, 0.070),
    handLength: 0.042,
    legRadius: (0.080, 0.074),
    ankle: 0.070,
    foot: V3(0.088, 0.080, 0.118),
    toe: 0.032,
    footX: 0.120,
    shoulderBlend: 0.070,
    hipBlend: 0.06,
    eyeX: 0.105,
    eyeY: 1.300,
    mouthY: 1.235,
    bandY: 1.462,
    bandHalf: 0.052,
  );

  static BuddyShape of(Who who) => who == Who.josh ? josh : jeet;

  /// The body's outline, as a curve spun round him.
  final List<double> outline;

  /// The top of his head, and the bottom of his body.
  final double top;
  final double under;

  /// How deep he is for his width.
  final double depth;
  final V3 shoulder;
  final double hipX;
  final double hipY;
  final double armLength;

  /// At the shoulder, the wrist and the hand.
  final V3 armRadius;
  final double handLength;
  final (double, double) legRadius;
  final double ankle;
  final V3 foot;
  final double toe;
  final double footX;
  final double shoulderBlend;
  final double hipBlend;
  final double eyeX;
  final double eyeY;
  final double mouthY;

  /// The sweatband, across his forehead.
  final double bandY;
  final double bandHalf;
}
