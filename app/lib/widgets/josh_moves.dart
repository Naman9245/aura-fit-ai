import 'dart:math' as math;

import 'josh_rig.dart';

/// What Josh is doing. Every move loops (after [arrive]'s walk in); [at]
/// gives his pose at any moment, breathing and blinking as he goes.
enum JoshMove {
  /// Standing, looking about.
  idle,

  /// Waving hello.
  wave,

  /// Walking in from the left, then waving hello.
  arrive,

  /// Walking, turned to the right. Move him along to walk him somewhere.
  walk,

  /// Crouch, jump up cheering with sparkles, land, punch the air.
  cheer,

  /// The coach with his clipboard: waves, points up, laughs, points at the
  /// clipboard, thumbs up.
  coach,

  /// Pressing a dumbbell up: day 5.
  lift,

  /// Mid-set: curling a dumbbell, sweating, teeth gritted.
  effort,

  /// One arm flexed, teeth gritted: day 15.
  flexOne,

  /// Hands on hips: day 30.
  hips,

  /// Fists up, bouncing, ready to go: day 45.
  guard,

  /// One arm flexed, the other on his hip: day 60.
  flexHip,

  /// Both arms flexed, laughing, sparkling: day 90.
  flexBoth,

  /// Asleep on his feet.
  sleep;

  /// How long one loop takes, in seconds. [arrive] loops its wave.
  double get period => switch (this) {
    idle => 6,
    wave || arrive => 1.3,
    walk => 0.9,
    cheer => 2.6,
    coach => 8.4,
    lift => 2,
    effort => 1.6,
    flexOne || flexHip || flexBoth => 1.8,
    hips => 3.2,
    guard => 1.6,
    sleep => 4,
  };

  /// A moment in the move that makes a good pose to hold still in: his
  /// fist in the air after the cheer, back at rest after coaching. For
  /// [arrive], once he's walked in.
  double get rest => switch (this) {
    arrive => _arrival,
    cheer => 1.8,
    coach => 8,
    lift => 1.1,
    _ => 0,
  };

  /// His pose [seconds] into this move.
  JoshPose at(double seconds) => _alive(
    switch (this) {
      walk => _walk(seconds),
      arrive => _arrive(seconds),
      _ => _play(_keys[this]!, period, seconds),
    },
    seconds,
    breathe: this == sleep ? 4 : 2.8,
  );
}

/// How long [JoshMove.arrive] takes to walk in and start waving.
const _arrival = 2.3;

JoshPose _arrive(double seconds) {
  const walking = 2.0;
  if (seconds >= _arrival) {
    return _play(_keys[JoshMove.wave]!, 1.3, seconds - _arrival);
  }
  final along = math.min(1.0, seconds / walking);
  // Slowing down as he gets there.
  final x = -140 * (1 - along) * (1 - along);
  final walk = _walk(seconds).copyWith(x: x);
  if (seconds < walking) return walk;
  final k = _smooth((seconds - walking) / (_arrival - walking));
  return JoshPose.lerp(
    walk.copyWith(x: 0),
    _play(_keys[JoshMove.wave]!, 1.3, 0),
    k,
  );
}

/// The move that shows off each look, as on the growth sheet.
extension JoshSignature on JoshGrowth {
  JoshMove get signature => switch (this) {
    JoshGrowth.day1 => JoshMove.wave,
    JoshGrowth.day5 => JoshMove.lift,
    JoshGrowth.day15 => JoshMove.flexOne,
    JoshGrowth.day30 => JoshMove.hips,
    JoshGrowth.day45 => JoshMove.guard,
    JoshGrowth.day60 => JoshMove.flexHip,
    JoshGrowth.day90 => JoshMove.flexBoth,
  };
}

/// Breathing and blinking, on top of any move.
JoshPose _alive(JoshPose pose, double seconds, {required double breathe}) {
  final breath = 0.5 - 0.5 * math.cos(2 * math.pi * seconds / breathe);
  final phase = (seconds % 3.7) / 3.7;
  final blink = phase > 0.955
      ? math.sin((phase - 0.955) / 0.045 * math.pi)
      : 0.0;
  return pose.copyWith(breath: breath, blink: blink, seconds: seconds);
}

// Easing for the stretch from one key to the next.
double _smooth(double x) => 0.5 - 0.5 * math.cos(math.pi * x);
double _out(double x) => 1 - (1 - x) * (1 - x);
double _in(double x) => x * x;
double _linear(double x) => x;

class _Key {
  const _Key(this.at, this.pose, [this.ease = _smooth]);

  /// Seconds into the loop. The first key is at 0.
  final double at;
  final JoshPose pose;

  /// How he moves from this key to the next.
  final double Function(double) ease;
}

JoshPose _play(List<_Key> keys, double period, double seconds) {
  final t = seconds % period;
  var i = keys.length - 1;
  while (i > 0 && keys[i].at > t) {
    i--;
  }
  final from = keys[i];
  final last = i == keys.length - 1;
  final to = last ? keys.first : keys[i + 1];
  final end = last ? period : to.at;
  final span = end - from.at;
  final local = span <= 0 ? 1.0 : ((t - from.at) / span).clamp(0.0, 1.0);
  return JoshPose.lerp(from.pose, to.pose, from.ease(local));
}

JoshPose _walk(double seconds) {
  final a = 2 * math.pi * seconds / JoshMove.walk.period;
  final swing = math.sin(a);
  final through = math.cos(a);
  // The leg swinging back bends at the knee, and lifts as it comes through.
  JoshLeg leg(double w, double coming) =>
      JoshLeg(0.45 * w, 0.6 * math.max(0, -w) + 0.3 * math.max(0, coming));
  // Arms swing against the legs; the near one less, as it swings past him.
  return JoshPose(
    turn: 0.55,
    lean: 0.05,
    tilt: 0.03 * math.cos(2 * a),
    left: JoshArm(0.2 + 0.5 * swing, -0.35),
    right: JoshArm(0.25 + 0.3 * swing, -0.25 - 0.25 * math.max(0, -swing)),
    leftLeg: leg(swing, through),
    rightLeg: leg(-swing, -through),
    lookX: 0.5,
  );
}

// Poses the moves share.

const _wide = (JoshLeg(-0.12), JoshLeg(0.12));
const _crouch = (JoshLeg(-0.8, -1.15), JoshLeg(0.8, 1.15));
// Feet kicked out to the sides at the top of a jump.
const _tuck = (JoshLeg(-0.35, 0.85), JoshLeg(0.35, -0.85));
const _straight = (JoshLeg(-0.1, 0.12), JoshLeg(0.1, -0.12));
const _onHip = JoshArm(1.05, -1.75);
const _holdBoard = JoshArm(0.12, -1.75);

final Map<JoshMove, List<_Key>> _keys = {
  JoshMove.idle: const [
    _Key(0, JoshPose()),
    _Key(1.6, JoshPose(lookX: 0.7, tilt: 0.05)),
    _Key(2.6, JoshPose(lookX: 0.7, tilt: 0.05)),
    _Key(3.6, JoshPose(lookX: -0.5, lookY: -0.3, tilt: -0.04)),
    _Key(4.6, JoshPose(lookX: -0.5, lookY: -0.3, tilt: -0.04)),
    _Key(5.4, JoshPose()),
  ],
  JoshMove.wave: const [
    _Key(0, JoshPose(right: JoshArm(2.35, 0.15), tilt: 0.06, lean: -0.02)),
    _Key(0.65, JoshPose(right: JoshArm(2.35, 0.8), tilt: 0.06, lean: -0.02)),
  ],
  JoshMove.cheer: [
    const _Key(0, JoshPose()),
    _Key(
      0.35,
      JoshPose(
        leftLeg: _crouch.$1,
        rightLeg: _crouch.$2,
        stretch: 0.9,
        left: const JoshArm(0.5, -0.3, JoshHand.fist),
        right: const JoshArm(0.5, -0.3, JoshHand.fist),
        mouth: JoshMouth.open,
      ),
      _linear,
    ),
    _Key(
      0.5,
      JoshPose(
        y: -24,
        stretch: 1.1,
        leftLeg: _straight.$1,
        rightLeg: _straight.$2,
        left: const JoshArm(2.6, 0.3, JoshHand.fist),
        right: const JoshArm(2.6, 0.3, JoshHand.fist),
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        sparkles: 0.5,
      ),
      _out,
    ),
    _Key(
      0.78,
      JoshPose(
        y: -40,
        leftLeg: _tuck.$1,
        rightLeg: _tuck.$2,
        left: const JoshArm(2.85, 0.2, JoshHand.fist),
        right: const JoshArm(2.85, 0.2, JoshHand.fist),
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        sparkles: 1,
      ),
      _in,
    ),
    _Key(
      1.04,
      JoshPose(
        y: -12,
        stretch: 1.05,
        leftLeg: _straight.$1,
        rightLeg: _straight.$2,
        left: const JoshArm(2.4, 0.5, JoshHand.fist),
        right: const JoshArm(2.4, 0.5, JoshHand.fist),
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        sparkles: 1,
      ),
      _linear,
    ),
    _Key(
      1.16,
      JoshPose(
        stretch: 0.86,
        leftLeg: _crouch.$1,
        rightLeg: _crouch.$2,
        left: const JoshArm(1.4, 0.9, JoshHand.fist),
        right: const JoshArm(1.4, 0.9, JoshHand.fist),
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        sparkles: 0.8,
      ),
    ),
    const _Key(
      1.45,
      JoshPose(
        stretch: 1.02,
        left: JoshArm(0.45, -0.5, JoshHand.fist),
        right: JoshArm(1.25, 1.7, JoshHand.fist),
        mouth: JoshMouth.open,
        sparkles: 0.6,
      ),
    ),
    const _Key(
      2.1,
      JoshPose(
        left: JoshArm(0.45, -0.5, JoshHand.fist),
        right: JoshArm(1.25, 1.7, JoshHand.fist),
        mouth: JoshMouth.open,
        sparkles: 0.2,
      ),
    ),
  ],
  JoshMove.coach: () {
    const board = JoshPose(left: _holdBoard, clipboard: 1);
    final waveA = board.copyWith(right: const JoshArm(2.3, 0.2));
    final waveB = board.copyWith(right: const JoshArm(2.3, 0.8));
    final up = board.copyWith(
      right: const JoshArm(1.0, 1.85, JoshHand.point),
      lookX: 0.3,
      lookY: -0.6,
      tilt: -0.05,
    );
    final present = board.copyWith(
      right: const JoshArm(1.1, 0.6, JoshHand.open),
      eyes: JoshEyes.happy,
      mouth: JoshMouth.laugh,
      tilt: 0.08,
    );
    final atBoard = board.copyWith(
      right: const JoshArm(0.45, -2.0, JoshHand.point),
      mouth: JoshMouth.open,
      lookX: -0.8,
      lookY: 0.4,
      tilt: -0.06,
    );
    final thumb = board.copyWith(
      right: const JoshArm(0.45, -1.95, JoshHand.thumb),
      eyes: JoshEyes.wink,
      mouth: JoshMouth.open,
      tilt: 0.05,
    );
    return [
      _Key(0, waveA),
      _Key(0.3, waveB),
      _Key(0.6, waveA),
      _Key(0.9, waveB),
      _Key(1.2, waveA),
      _Key(1.5, up),
      _Key(2.6, up),
      _Key(2.9, present),
      _Key(4.0, present),
      _Key(4.3, atBoard),
      _Key(5.4, atBoard),
      _Key(5.7, thumb),
      _Key(6.8, thumb),
      const _Key(7.1, board),
      const _Key(8.1, board),
    ];
  }(),
  JoshMove.lift: const [
    _Key(
      0,
      JoshPose(
        left: JoshArm(0.3, -0.2, JoshHand.fist),
        right: JoshArm(0.35, 2.3, JoshHand.fist),
        dumbbell: 1,
        mouth: JoshMouth.open,
      ),
    ),
    _Key(
      0.9,
      JoshPose(
        left: JoshArm(0.3, -0.2, JoshHand.fist),
        right: JoshArm(2.4, 0.4, JoshHand.fist),
        dumbbell: 1,
        stretch: 1.03,
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
      ),
    ),
    _Key(
      1.3,
      JoshPose(
        left: JoshArm(0.3, -0.2, JoshHand.fist),
        right: JoshArm(2.4, 0.4, JoshHand.fist),
        dumbbell: 1,
        stretch: 1.03,
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
      ),
    ),
  ],
  JoshMove.effort: const [
    _Key(
      0,
      JoshPose(
        left: JoshArm(0.3, -0.3, JoshHand.fist),
        right: JoshArm(0.25, -0.1, JoshHand.fist),
        dumbbell: 1,
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.small,
        sweat: 1,
      ),
    ),
    _Key(
      0.8,
      JoshPose(
        left: JoshArm(0.3, -0.3, JoshHand.fist),
        right: JoshArm(0.3, 2.45, JoshHand.fist),
        dumbbell: 1,
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.grin,
        sweat: 1,
        stretch: 1.02,
      ),
    ),
  ],
  JoshMove.flexOne: const [
    _Key(
      0,
      JoshPose(
        left: JoshArm(0.35, -0.4, JoshHand.fist),
        right: JoshArm(1.45, 1.55, JoshHand.fist),
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.grin,
      ),
    ),
    _Key(
      0.9,
      JoshPose(
        left: JoshArm(0.35, -0.4, JoshHand.fist),
        right: JoshArm(1.5, 1.85, JoshHand.fist),
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.grin,
        stretch: 1.02,
        lean: 0.02,
      ),
    ),
  ],
  JoshMove.hips: [
    _Key(
      0,
      JoshPose(
        left: _onHip,
        right: _onHip,
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
      ),
    ),
    _Key(
      1.6,
      JoshPose(
        left: _onHip,
        right: _onHip,
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
        lean: 0.025,
        tilt: 0.06,
        lookX: 0.3,
      ),
    ),
  ],
  JoshMove.guard: [
    _Key(
      0,
      JoshPose(
        left: const JoshArm(0.5, -2.2, JoshHand.fist),
        right: const JoshArm(0.5, -2.2, JoshHand.fist),
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.open,
      ),
    ),
    _Key(
      0.8,
      JoshPose(
        y: -3,
        left: const JoshArm(0.6, -2.3, JoshHand.fist),
        right: const JoshArm(0.6, -2.3, JoshHand.fist),
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
        eyes: JoshEyes.fierce,
        mouth: JoshMouth.open,
      ),
    ),
  ],
  JoshMove.flexHip: const [
    _Key(
      0,
      JoshPose(
        left: _onHip,
        right: JoshArm(1.45, 1.6, JoshHand.fist),
        mouth: JoshMouth.open,
        tilt: 0.04,
      ),
    ),
    _Key(
      0.9,
      JoshPose(
        left: _onHip,
        right: JoshArm(1.5, 1.85, JoshHand.fist),
        mouth: JoshMouth.open,
        stretch: 1.02,
        tilt: 0.04,
      ),
    ),
  ],
  JoshMove.flexBoth: [
    _Key(
      0,
      JoshPose(
        left: const JoshArm(1.5, 1.55, JoshHand.fist),
        right: const JoshArm(1.5, 1.55, JoshHand.fist),
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        sparkles: 1,
      ),
    ),
    _Key(
      0.9,
      JoshPose(
        left: const JoshArm(1.55, 1.85, JoshHand.fist),
        right: const JoshArm(1.55, 1.85, JoshHand.fist),
        leftLeg: _wide.$1,
        rightLeg: _wide.$2,
        eyes: JoshEyes.happy,
        mouth: JoshMouth.laugh,
        stretch: 1.03,
        sparkles: 1,
      ),
    ),
  ],
  JoshMove.sleep: const [
    _Key(
      0,
      JoshPose(
        eyes: JoshEyes.shut,
        mouth: JoshMouth.soft,
        tilt: 0.14,
        sleep: 1,
      ),
    ),
    _Key(
      2,
      JoshPose(eyes: JoshEyes.shut, mouth: JoshMouth.soft, tilt: 0.1, sleep: 1),
    ),
  ],
};
