import 'dart:ui' as ui;

import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every clip is packed as the catalogue says', () async {
    expect(allJoshClips, hasLength(JoshHero.values.length + 36));
    for (final clip in allJoshClips) {
      final codec = await JoshFrames.codec(clip);
      expect(codec.frameCount, clip.frames, reason: '$clip');
      final first = await codec.getNextFrame();
      expect(first.image.width, clip.width, reason: '$clip');
      expect(first.image.height, clip.height, reason: '$clip');
      first.image.dispose();
      codec.dispose();
      expect(clip.rest, inInclusiveRange(0, clip.frames - 1));
    }
  });

  test('a clip loops: its frame comes round again', () {
    final clip = joshClip(JoshBuild.cub, JoshMove.walk);
    expect(clip.frameAt(0), 0);
    expect(clip.frameAt(clip.seconds), 0);
    expect(clip.frameAt(clip.seconds + 1 / clip.fps + 0.001), 1);
    expect(clip.frameAt(clip.restSeconds), clip.rest);
  });

  test('the stepper shows the frame asked for, decoding in order', () async {
    final clip = joshClip(JoshBuild.beast, JoshMove.jump);
    final stepper = JoshStepper(await JoshFrames.codec(clip), clip.frames);
    final shown = <ui.Image>[];
    stepper.image.addListener(() => shown.add(stepper.image.value!));
    stepper.want(3);
    while (shown.isEmpty) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(shown, hasLength(1));
    // Asking for an earlier frame goes on round the loop to it.
    stepper.want(1);
    while (shown.length < 2) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(shown, hasLength(2));
    stepper.dispose();
  });
}
