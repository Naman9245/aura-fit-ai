import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter/material.dart';

export 'josh_clips.dart' show JoshBuild, JoshHero, JoshMove;

/// How Josh feels. He is never sad or angry at the person using the app.
enum JoshMood {
  /// Hello, logging food: he waves.
  happy,

  /// A workout day: punching the air, ready to go.
  fired,

  /// Mid-set: lifting.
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
    fired => JoshMove.punch,
    sweaty => JoshMove.lift,
    proud => JoshMove.jump,
    sleepy => JoshMove.sleep,
    calm => JoshMove.idle,
  };
}

/// Josh's look as the streak grows: seven looks, from a cub on day 1 to
/// beast mode at 90 days. He never shrinks back.
enum JoshGrowth {
  day1(1, JoshBuild.cub, JoshMove.wave),
  day5(5, JoshBuild.cub, JoshMove.lift),
  day15(15, JoshBuild.toned, JoshMove.flexOne),
  day30(30, JoshBuild.toned, JoshMove.hips),
  day45(45, JoshBuild.strong, JoshMove.punch),
  day60(60, JoshBuild.strong, JoshMove.flexHip),
  day90(90, JoshBuild.beast, JoshMove.motivated);

  const JoshGrowth(this.fromDay, this.build, this.signature);

  /// The streak, in days, this look starts at.
  final int fromDay;

  /// His body in this look.
  final JoshBuild build;

  /// The move that shows off this look, as on the growth sheet.
  final JoshMove signature;

  /// The look for a streak of [days].
  static JoshGrowth forStreak(int days) {
    var growth = day1;
    for (final g in values) {
      if (days >= g.fromDay) growth = g;
    }
    return growth;
  }
}

/// How long Josh moves when a tab opens, before he rests: see
/// [Josh.playFor].
const joshPlayFor = Duration(seconds: 8);

/// Josh, the AURA mascot: a panda cub in an orange sweatband, wristbands
/// and sneakers, in 3D.
///
/// He moves unless the phone asks for less motion, and then he stands still
/// in his move's resting pose.
class Josh extends StatelessWidget {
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
  /// he moves for as long as he's on screen.
  final Duration? playFor;

  /// When this changes, he moves again: something was just logged.
  final Object? wakeKey;

  /// What he's doing.
  JoshMove get shown => move ?? mood.move;

  /// The clip that plays.
  JoshClip get clip => joshClip(stage.build, shown);

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    image: true,
    label: joshLabel(mood, stage, move: move),
    child: ExcludeSemantics(
      child: JoshClipView(
        clip: clip,
        size: Size(width, width * 1.15),
        playFor: playFor,
        wakeKey: wakeKey,
        extras: switch ((shown, stage.build)) {
          (JoshMove.sleep, _) => JoshExtras.sleep,
          (_, JoshBuild.beast) => JoshExtras.sparkles,
          _ => JoshExtras.none,
        },
      ),
    ),
  );
}

/// What a screen reader says for Josh.
String joshLabel(JoshMood mood, JoshGrowth stage, {JoshMove? move}) {
  final looks = switch (stage) {
    JoshGrowth.day1 => 'a cub',
    JoshGrowth.day5 => 'lifting his first dumbbell',
    JoshGrowth.day15 => 'getting strong',
    JoshGrowth.day30 => 'fit',
    JoshGrowth.day45 => 'strong, abs and all',
    JoshGrowth.day60 => 'very strong',
    JoshGrowth.day90 => 'in beast mode',
  };
  final doing = switch (move ?? mood.move) {
    JoshMove.idle => 'standing calm',
    JoshMove.wave => 'waving hello',
    JoshMove.coach => 'coaching with his clipboard',
    JoshMove.punch => 'punching the air',
    JoshMove.lift => 'lifting a dumbbell',
    JoshMove.jump => 'jumping and cheering',
    JoshMove.sleep => 'asleep on a rest day',
    JoshMove.walk => 'out for a walk',
    JoshMove.flexOne || JoshMove.flexHip => 'flexing',
    JoshMove.hips => 'hands on hips',
    JoshMove.motivated => 'flexing both arms',
  };
  return 'Josh the panda, $looks, $doing';
}

/// What a screen reader says for Josh in the intro.
String joshHeroLabel(JoshHero move) {
  final doing = switch (move) {
    JoshHero.idle => 'standing ready',
    JoshHero.jump => 'jumping for joy',
    JoshHero.dance => 'dancing and waving hello',
    JoshHero.punch => 'throwing punches and a kick',
    JoshHero.happy => 'bouncing and laughing',
    JoshHero.motivated => 'pumping his fist and flexing',
  };
  return 'Josh the panda, $doing';
}
