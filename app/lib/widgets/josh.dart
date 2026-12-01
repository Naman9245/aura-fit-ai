import 'package:aurafit/widgets/josh_moves.dart';
import 'package:aurafit/widgets/josh_rig.dart';
import 'package:flutter/material.dart';

export 'josh_moves.dart' show JoshMove, JoshSignature;
export 'josh_rig.dart' show JoshGrowth;

/// How Josh feels. He is never sad or angry at the person using the app.
enum JoshMood {
  /// Hello, the intro, logging food: he waves.
  happy,

  /// A workout day: fists up, ready to go.
  fired,

  /// Mid-set: lifting, sweating.
  sweaty,

  /// A lift beaten, a set or a week done: he jumps and cheers.
  proud,

  /// Rest days: asleep on his feet.
  sleepy,

  /// After a missed day: no guilt, just standing by.
  calm;

  /// What he does for this mood, unless a screen picks something else.
  JoshMove get move => switch (this) {
    happy => JoshMove.wave,
    fired => JoshMove.guard,
    sweaty => JoshMove.effort,
    proud => JoshMove.cheer,
    sleepy => JoshMove.sleep,
    calm => JoshMove.idle,
  };
}

/// How long Josh moves when a tab opens, before he rests: see
/// [Josh.playFor].
const joshPlayFor = Duration(seconds: 8);

/// Josh, the AURA mascot: a bear cub with a mint sweatband and sneakers,
/// drawn as a puppet (see JoshRig) that eases from pose to pose.
///
/// He moves unless the phone asks for less motion, and then he stands still
/// in his move's resting pose.
class Josh extends StatefulWidget {
  const Josh({
    super.key,
    required this.mood,
    this.stage = JoshGrowth.day1,
    this.move,
    this.width = 200,
    this.playFor,
    this.wakeKey,
  });

  final JoshMood mood;

  /// His look: he gets fitter as the streak grows.
  final JoshGrowth stage;

  /// What he does, if not his [mood]'s move.
  final JoshMove? move;

  /// His height follows: 1.15 times the width.
  final double width;

  /// On screens people stay on, like Today: he moves for about this long,
  /// finishes what he's doing, then holds still until he's tapped or his
  /// mood, move or stage changes, so he doesn't keep the phone busy. Null:
  /// he moves for as long as he's on screen, as in the intro.
  final Duration? playFor;

  /// When this changes, he moves again: something was just logged.
  final Object? wakeKey;

  JoshMove get shown => move ?? mood.move;

  @override
  State<Josh> createState() => _JoshState();
}

class _JoshState extends State<Josh> with SingleTickerProviderStateMixin {
  // Seconds into his move. Playing for ever, it wraps round after this
  // long, which nobody stays on one screen for.
  static const _forever = 840.0;

  late final AnimationController _clock = AnimationController.unbounded(
    vsync: this,
  );
  bool _still = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _started = false;
      _clock.stop();
      _clock.value = widget.shown.rest;
    } else if (!_started) {
      _started = true;
      _clock.value = 0;
      _play();
    }
  }

  @override
  void didUpdateWidget(Josh old) {
    super.didUpdateWidget(old);
    if (_still) {
      _clock.value = widget.shown.rest;
      return;
    }
    if (old.shown != widget.shown) {
      // A new move starts from its beginning.
      _clock.value = 0;
      _play();
    } else if (old.stage != widget.stage || old.wakeKey != widget.wakeKey) {
      _play();
    }
  }

  /// Plays on from where he is, then ends on his move's resting pose, so he
  /// never freezes mid-jump.
  void _play() {
    final playFor = widget.playFor;
    if (playFor == null) {
      _clock.repeat(
        min: 0,
        max: _forever,
        period: const Duration(seconds: 840),
      );
      return;
    }
    final move = widget.shown;
    final from = _clock.value;
    final until = from + playFor.inMilliseconds / 1000;
    final to = until + (move.rest - until) % move.period;
    _clock.animateTo(
      to,
      duration: Duration(milliseconds: ((to - from) * 1000).round()),
    );
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final drawn = Semantics(
      image: true,
      label: joshLabel(widget.mood, widget.stage, move: widget.move),
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) => CustomPaint(
              size: Size(widget.width, widget.width * 1.15),
              painter: JoshRigPainter(
                pose: widget.shown.at(_clock.value),
                growth: widget.stage,
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.playFor == null) return drawn;
    // A tap wakes him up again; it's only for fun, so screen readers skip it.
    return GestureDetector(
      excludeFromSemantics: true,
      onTap: () {
        if (!_still && !_clock.isAnimating) _play();
      },
      child: drawn,
    );
  }
}

/// What a screen reader says for Josh.
String joshLabel(JoshMood mood, JoshGrowth stage, {JoshMove? move}) {
  final looks = switch (stage) {
    JoshGrowth.day1 => 'a cub',
    JoshGrowth.day5 => 'lifting his first dumbbell',
    JoshGrowth.day15 => 'getting strong',
    JoshGrowth.day30 => 'fit, abs and all',
    JoshGrowth.day45 => 'strong',
    JoshGrowth.day60 => 'very strong',
    JoshGrowth.day90 => 'in beast mode',
  };
  final doing = switch (move ?? mood.move) {
    JoshMove.idle => 'calm',
    JoshMove.wave => 'waving hello',
    JoshMove.arrive => 'walking in and waving hello',
    JoshMove.walk => 'out for a walk',
    JoshMove.cheer => 'jumping and cheering',
    JoshMove.coach => 'coaching with his clipboard',
    JoshMove.lift => 'lifting a dumbbell',
    JoshMove.effort => 'working hard mid-set',
    JoshMove.flexOne || JoshMove.flexHip => 'flexing',
    JoshMove.hips => 'hands on hips',
    JoshMove.guard => 'fists up, ready to go',
    JoshMove.flexBoth => 'flexing both arms',
    JoshMove.sleep => 'asleep on a rest day',
  };
  return 'Josh the bear, $looks, $doing';
}
