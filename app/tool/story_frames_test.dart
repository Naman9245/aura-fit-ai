// Plays the opening, the day-60 goodbye and the start-up in the real app,
// and puts frames of them side by side, for a look without a phone:
//
//   flutter test tool/story_frames_test.dart --plain-name treadmill
//
// The sheets land in build/story. FRAMES_SIZE=360x640 tries another phone.
// Small things go unseen in a sheet, so FRAMES_BIG=1 also saves every frame
// on its own, about as big as on a phone. That's slow: FRAMES_ONLY=7,8 takes
// only those stops of a "holds" film, counted from 0.
import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'film.dart';

void main() {
  // One tap to a scene: how each goes, and how it waits for the next.
  onFilm('treadmill', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    await film.at([0.1, 0.35, 0.9, 3]);
    await film.tap([0.5, 3]); // You have to work for it.
    await film.tap([0.4, 0.9, 3]); // Every. Single. Day.
    await film.tap([0.3, 0.7, 1.3, 3.5]); // My bro is right.
    await film.tap([0.4, 0.9, 3.2]); // Hi, I'm Jeet.
    await film.tap([0.4, 3]); // You sleep better.
    await film.tap([0.4, 0.8, 1.3, 3]); // You move easier.
    await film.save();
  });

  // How each of them waits, on more than one phone.
  for (final (size, text) in const [
    (Size(412, 915), 1.0),
    (Size(412, 915), 2.0),
    (Size(360, 640), 1.0),
    (Size(320, 568), 1.3),
  ]) {
    onFilm('holds ${size.width.round()} at $text', (tester, film) async {
      onPhone(size, text);
      var stop = 0;
      Future<void> hold() async {
        await film.toHold();
        if (onlyStops.isEmpty || onlyStops.contains(stop)) await film.shoot();
        stop++;
        await film.tap();
      }

      await openApp(
        tester,
        at: Routes.intro,
        extra: const StoryThen(Routes.today),
        plan: true,
      );
      for (var i = 0; i < 10; i++) {
        await hold();
      }
      await film.to(film.now + 3);
      if (onlyStops.isEmpty) await film.shoot();
      await tapOn(tester, find.text('Let’s go'));
      await hold();
      await hold();
      await film.to(film.now + 1.5);
      if (onlyStops.isEmpty) await film.shoot();
      await film.save();
    });

    onFilm('day 60 holds ${size.width.round()} at $text', (tester, film) async {
      onPhone(size, text);
      await openApp(tester, at: Routes.today, plan: true, days: 60);
      for (var i = 0; i < 2; i++) {
        await film.toHold();
        await film.shoot();
        await film.tap();
      }
      await film.at([film.now + 5]);
      await film.save();
    });
  }

  onFilm('press', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    for (var i = 0; i < 7; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.tap([3]); // It's easy, just...
    await film.tap(); // Whoa, whoa, whoa!
    await film.each(26);
    await film.save();
  });

  onFilm('smack', (tester, film) async {
    await openApp(tester, at: Routes.intro);
    for (var i = 0; i < 7; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.tap([0.3, 3, 3.4]); // It's easy, just...
    // Whoa, whoa, whoa!
    await film.tap([0, 0.08, 0.16, 0.24, 0.35, 0.5, 0.7, 1.1, 5, 5.3]);
    await film.tap([0.3, 0.45, 0.6, 0.75, 1, 1.6, 6]); // SMACK!
    await film.tap([0.4, 1, 1.6, 2, 2.6, 3.6]); // Hi, I'm Josh.
    await film.save();
  });

  onFilm('questions', (tester, film) async {
    await openApp(tester, at: Routes.onboarding);
    await film.at([0.3, 1.2, 2.4]);
    await tapOn(tester, find.text('Let’s go'));
    await film.at([2.55, 2.7, 2.9, 3.2, 4.4]);
    await tapOn(tester, find.text('Lose fat'));
    await film.at([4.6, 5.0, 5.3, 5.6, 6.2]);
    for (final key in ['1', '0', '5', '1', '9', '9', '6']) {
      await tapOn(tester, find.bySemanticsLabel(key).hitTestable());
    }
    await film.at([6.5]);
    await tapOn(tester, find.text('Continue'));
    await film.at([7.4]);
    await tapOn(tester, find.text('Female'));
    await film.at([7.7, 8.6, 9.0]);
    for (final key in ['1', '5', '5', '5', '0']) {
      await tapOn(tester, find.bySemanticsLabel(key).hitTestable());
    }
    await film.at([9.6]);
    await tapOn(tester, find.text('Continue'));
    await film.at([10.6]);
    await tapOn(tester, find.text('Mostly sitting'));
    await film.at([10.9, 12.0]);
    await film.save();
  });

  onFilm('plan and push', (tester, film) async {
    await openApp(tester, at: Routes.onboarding);
    await _answer(tester, film);
    final t = film.now;
    await tapOn(tester, find.text('Vegetarian'));
    await film.at([
      for (final d in [0.4, 0.9, 1.05, 1.2, 1.4, 1.7, 2.4]) t + d,
    ]);
    await tapOn(tester, find.text('Start my journey'));
    final p = film.now;
    await film.at([
      for (final d in [0.15, 0.5, 0.9, 1.3, 1.9, 5]) p + d,
    ]);
    await film.tap([0.4, 0.75, 0.85, 1, 1.4, 2, 2.8, 5]);
    await film.tap([0.4, 0.8, 1.4]);
    await film.save();
  });

  onFilm('streak and shutter', (tester, film) async {
    await openApp(tester, at: Routes.intro, extra: true, plan: true);
    await film.to(1);
    await tapOn(tester, find.text('Skip'));
    await film.to(3.4);
    await tapOn(tester, find.text('Let’s go'));
    await film.to(7);
    await film.tap();
    await film.to(11);
    await film.tap();
    await film.to(13);
    await tapOn(tester, find.bySemanticsLabel('60 days'));
    await film.at([13.2, 13.8]);
    await tapOn(tester, find.text('Let’s go!'));
    final t = film.now;
    await film.at([
      for (final d in [
        1.05, 1.2, 1.4, 1.55, 1.75, 1.9, 2.0, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, //
        2.65, 2.7, 2.75, 2.8, 2.85, 2.9, 3.0, 3.1, 3.4, 4.2,
      ])
        t + d,
    ]);
    await film.save();
  });

  onFilm('progress', (tester, film) async {
    await openApp(tester, at: Routes.today, plan: true, days: 9);
    await film.to(1.5);
    await tapOn(tester, find.bySemanticsLabel('Progress'));
    await film.each(28);
    await film.at([
      for (final d in [0.6, 0.8, 1.0, 1.4, 1.8, 2.4, 3.2]) 1.5 + d,
    ]);
    await film.save();
  });

  // The day's last one logged from the road: he comes back to a new day.
  onFilm('today counts', (tester, film) async {
    await openApp(
      tester,
      at: Routes.progress,
      plan: true,
      days: 10,
      today: false,
    );
    await film.at([1, 2.5]);
    await tapOn(tester, find.bySemanticsLabel('Weight, not logged'));
    await film.at([2.62, 2.75, 2.85, 2.95, 3.05, 3.15, 3.3, 3.6, 4.2]);
    await tapOn(tester, find.text('Save weight'));
    final t = film.now;
    await film.at([
      for (var d = 0.05; d < 1.5; d += 0.09) t + d,
      t + 1.8, t + 2.2, t + 2.8, //
    ]);
    await film.save();
  });

  onFilm('day 60', (tester, film) async {
    await openApp(tester, at: Routes.today, plan: true, days: 60);
    await film.at([1.3, 1.7, 2.2, 2.7, 3.2, 6]);
    await film.tap([0.4, 1, 4]);
    await film.tap([0.4, 0.7, 0.85, 1, 1.4, 1.9, 2.4, 3, 3.8]);
    await tapOn(tester, find.text('Let’s go, Jeet!'));
    final t = film.now;
    await film.at([
      for (final d in [0.2, 0.5, 0.8, 1.3, 1.8, 2.3, 2.6, 3.4]) t + d,
    ]);
    await film.save();
  });

  for (final cut in OpeningCut.values) {
    for (final who in Who.values) {
      onFilm('start ${cut.name} ${who.name}', (tester, film) async {
        await openApp(
          tester,
          at: Routes.today,
          opening: Opening(cut, who),
          plan: true,
        );
        await film.at([
          for (
            var t = 0.05;
            t < (cut == OpeningCut.full ? 3.6 : 2.2);
            t += cut == OpeningCut.full ? 0.17 : 0.105
          )
            t,
        ]);
        await film.save();
      });
    }
  }
}

/// Every question but the last.
Future<void> _answer(WidgetTester tester, Film film) async {
  Future<void> on([double seconds = 1.5]) =>
      film.to(film.now + math.max(seconds, 0.1));
  await on(2.4);
  await tapOn(tester, find.text('Let’s go'));
  await on(2);
  await tapOn(tester, find.text('Lose fat'));
  await on(1.8);
  for (final key in ['1', '0', '5', '1', '9', '9', '6']) {
    await tapOn(tester, find.bySemanticsLabel(key).hitTestable());
  }
  await on(0.1);
  await tapOn(tester, find.text('Continue'));
  await on();
  await tapOn(tester, find.text('Female'));
  await on(1.8);
  for (final key in ['1', '5', '5', '5', '0']) {
    await tapOn(tester, find.bySemanticsLabel(key).hitTestable());
  }
  await on(0.1);
  await tapOn(tester, find.text('Continue'));
  await on();
  await tapOn(tester, find.text('Mostly sitting'));
  await on(1.8);
}
