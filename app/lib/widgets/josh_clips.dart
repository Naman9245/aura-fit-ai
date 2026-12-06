import 'package:flutter/foundation.dart';

part 'josh_clips.g.dart';

/// One of 3D Josh's rendered clips: an animated WebP in `assets/josh3d/`.
///
/// Josh is modelled, animated and rendered in Blender by
/// `tool/josh3d/build_josh.py`; `tool/pack_josh3d.py` packs the frames into
/// these clips and writes `josh_clips.g.dart`.
@immutable
class JoshClip {
  const JoshClip(
    this.asset, {
    required this.fps,
    required this.frames,
    required this.rest,
    required this.width,
    required this.height,
  });

  final String asset;
  final int fps;
  final int frames;

  /// The frame to hold still on: on his feet, eyes open.
  final int rest;

  /// Every frame's size in pixels. A set of clips shares one box, so Josh
  /// stands in the same place whichever plays.
  final int width;
  final int height;

  /// One loop, in seconds.
  double get seconds => frames / fps;

  /// Partway through [rest]: where his clock stops to hold it.
  double get restSeconds => (rest + 0.5) / fps;

  /// The frame [seconds] into the clip, looping.
  int frameAt(double seconds) {
    final frame = (seconds * fps).floor() % frames;
    return frame < 0 ? frame + frames : frame;
  }

  @override
  String toString() => 'JoshClip($asset)';
}

/// Josh's body as the streak grows: four builds.
enum JoshBuild { cub, toned, strong, beast }

/// What Josh does on the app's screens. Each is a looping clip in every
/// build, except the last four: each of those shows off one look, in that
/// look's build.
enum JoshMove {
  idle,
  wave,
  coach,
  punch,
  lift,
  jump,
  sleep,
  walk,
  flexOne,
  hips,
  flexHip,
  motivated,
}

/// The intro's big clips.
enum JoshHero { idle, jump, dance, punch, happy, motivated }

/// The clip for [move] in [build], or standing at ease if that build has no
/// such clip.
JoshClip joshClip(JoshBuild build, JoshMove move) =>
    _appClips['${build.name}/${move.name}'] ??
    _appClips['${build.name}/${JoshMove.idle.name}']!;

/// Whether [build] has its own clip of [move].
bool hasJoshClip(JoshBuild build, JoshMove move) =>
    _appClips.containsKey('${build.name}/${move.name}');

/// The intro's clip of [move].
JoshClip heroClip(JoshHero move) => _heroClips[move.name]!;

/// Every clip: for tests and tools.
List<JoshClip> get allJoshClips => [..._heroClips.values, ..._appClips.values];
