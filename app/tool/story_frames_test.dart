// Plays the opening, the day-60 goodbye and the start-up in the real app,
// and puts frames of them side by side, for a look without a phone:
//
//   flutter test tool/story_frames_test.dart --plain-name treadmill
//
// The sheets land in build/story. FRAMES_SIZE=360x640 tries another phone.
// Small things go unseen in a sheet, so FRAMES_BIG=1 also saves every frame
// on its own, about as big as on a phone. That's slow: FRAMES_ONLY=7,8 takes
// only those stops of a "holds" film, counted from 0.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/app.dart';
import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:aurafit/features/story/story_stage.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/models/options.dart';
import 'package:clock/clock.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/helpers/fake_account_service.dart';
import '../test/helpers/fake_sync_remote.dart';
import '../test/helpers/streak_days.dart';

Size _screen = () {
  final wanted = (Platform.environment['FRAMES_SIZE'] ?? '412x915').split('x');
  return Size(double.parse(wanted[0]), double.parse(wanted[1]));
}();
double _text = double.tryParse(Platform.environment['FRAMES_TEXT'] ?? '') ?? 1;
final bool _big = Platform.environment['FRAMES_BIG'] == '1';
final double _sharp =
    double.tryParse(Platform.environment['FRAMES_SHARP'] ?? '') ??
    (_big ? 2 : 1);
final Set<int> _only = {
  for (final n in (Platform.environment['FRAMES_ONLY'] ?? '').split(','))
    ?int.tryParse(n),
};
final _root = GlobalKey();

/// Frames of one scene, side by side.
class _Film {
  _Film(this.tester, this.name);

  final WidgetTester tester;
  final String name;
  final List<(double, ui.Image)> _frames = [];
  double _now = 0;

  /// A sixtieth of a second on. Nothing goes to the screen, only to what's
  /// saved here: the screen would draw it all over again.
  Future<void> _step() =>
      tester.pump(const Duration(microseconds: 16667), EnginePhase.paint);

  /// On to [until] seconds, drawing nobody on the way: that's the slow part.
  Future<void> to(double until) async {
    final art = BuddyArt.ready;
    BuddyArt.ready = null;
    // ignore: invalid_use_of_visible_for_testing_member, this is a test
    BuddyArt.unavailable = true;
    while (_now < until - 1e-6) {
      await _step();
      _now += 1 / 60;
    }
    BuddyArt.ready = art;
    // ignore: invalid_use_of_visible_for_testing_member, this is a test
    BuddyArt.unavailable = false;
  }

  Future<void> shoot() async {
    // Standing still, he's only drawn every few frames.
    for (var i = 0; i < 4; i++) {
      await _step();
      _now += 1 / 60;
    }
    final box =
        _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => box.toImage(pixelRatio: _sharp));
    _frames.add((_now, image!));
  }

  /// The next [count] frames, one by one: for what's too quick to see.
  Future<void> each(int count) async {
    for (var i = 0; i < count; i++) {
      await _step();
      _now += 1 / 60;
      final box =
          _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await tester.runAsync(
        () => box.toImage(pixelRatio: _sharp),
      );
      _frames.add((_now, image!));
    }
  }

  Future<void> at(List<double> times) async {
    for (final t in times) {
      await to(t);
      await shoot();
    }
  }

  /// On to where the scene waits for a tap, with the sign that says so.
  Future<void> toHold() async {
    while (find.byType(TapHint).evaluate().isEmpty) {
      expect(_now, lessThan(60), reason: 'it never waits');
      await to(_now + 0.1);
    }
    await to(_now + 0.6);
  }

  /// A tap anywhere takes the story on: frames [after] so many seconds.
  Future<void> tap([List<double> after = const []]) async {
    await tester.tapAt(_screen.center(const Offset(0, 90)));
    await tester.pump();
    final t = _now;
    await at([for (final d in after) t + d]);
  }

  Future<void> save({int across = 7, double width = 270}) async {
    if (_big) {
      await tester.runAsync(() async {
        for (final (i, (_, image)) in _frames.indexed) {
          final data = await image.toByteData(format: ui.ImageByteFormat.png);
          File('build/story/$name/$i.png')
            ..createSync(recursive: true)
            ..writeAsBytesSync(data!.buffer.asUint8List());
        }
      });
    }
    final height = width * _screen.height / _screen.width;
    final rows = (_frames.length / across).ceil();
    final size = Size(across * (width + 8) + 8, rows * (height + 8) + 8);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..drawRect(Offset.zero & size, Paint()..color = const Color(0xFF9AA0B8));
    for (final (i, (_, image)) in _frames.indexed) {
      final x = 8 + (i % across) * (width + 8);
      final y = 8 + (i ~/ across) * (height + 8);
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        Rect.fromLTWH(x, y, width, height),
        Paint()..filterQuality = FilterQuality.medium,
      );
    }
    await tester.runAsync(() async {
      final sheet = await recorder.endRecording().toImage(
        size.width.round(),
        size.height.round(),
      );
      final data = await sheet.toByteData(format: ui.ImageByteFormat.png);
      File('build/story/$name.png')
        ..createSync(recursive: true)
        ..writeAsBytesSync(data!.buffer.asUint8List());
    });
    // ignore: avoid_print, it's what a tool is for
    print('$name: ${_frames.length} frames to ${_now.toStringAsFixed(1)} s');
  }
}

Future<void> _loadFonts() async {
  const files = {
    'AnybodyWide': ['AnybodyWide'],
    'AnybodyTall': ['AnybodyTall'],
    'AnybodySmall': ['AnybodySmall'],
    'AnybodyBlack': ['AnybodyBlack'],
    'AnekLatin': [
      'AnekLatin-Regular',
      'AnekLatin-Medium',
      'AnekLatin-SemiBold',
      'AnekLatin-Bold',
    ],
  };
  for (final MapEntry(key: family, value: names) in files.entries) {
    final loader = FontLoader(family);
    for (final name in names) {
      loader.addFont(rootBundle.load('assets/fonts/$name.ttf'));
    }
    await loader.load();
  }
}

Future<void> _open(
  WidgetTester tester, {
  required String at,
  Object? extra,
  Opening? opening,
  bool plan = false,
  int days = 0,
  bool today = true,
}) async {
  await tester.runAsync(_loadFonts);
  tester.view
    ..physicalSize = _screen * _sharp
    ..devicePixelRatio = _sharp
    ..viewPadding = FakeViewPadding(top: 38 * _sharp, bottom: 20 * _sharp)
    ..padding = FakeViewPadding(top: 38 * _sharp, bottom: 20 * _sharp);
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = _text;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(db.close);
  if (plan) {
    await tester.runAsync(
      () => ProfileRepository(db).saveProfile(
        ProfileAnswers(
          goal: GoalType.loseFat,
          birthDate: DateTime(1996, 5, 10),
          sex: Sex.female,
          heightCm: 160,
          weightKg: 63.9,
          activity: ActivityLevel.lightlyActive,
          diet: DietType.veg,
        ),
      ),
    );
  }
  if (days > 0) {
    // A streak of that many days, with today in it, or with only its weight
    // to go.
    await tester.runAsync(() async {
      final day = DateTime(2026, 11, 22);
      await logStreak(db, last: day, days: days);
      if (today) return;
      final log = LogRepository(db);
      await log.deleteWeightLog((await log.getDay(day)).weightLog!);
    });
  }
  BuddyArt.forget();
  await tester.runAsync(BuddyArt.loadAll);
  await tester.runAsync(StoryStage.loadMill);
  await tester.pumpWidget(
    RepaintBoundary(
      key: _root,
      child: ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          accountServiceProvider.overrideWithValue(FakeAccountService()),
          syncRemoteProvider.overrideWithValue(FakeSyncRemote()),
        ],
        child: AuraApp(startAt: at, startExtra: extra, opening: opening),
      ),
    ),
  );
  // What was loaded for real tells the app so in real time.
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(Duration.zero));
}

void _film(String name, Future<void> Function(WidgetTester, _Film) body) =>
    testWidgets(name, (tester) async {
      debugDisableShadows = false;
      // ignore: invalid_use_of_visible_for_testing_member, this is a test
      SharedPreferences.setMockInitialValues({});
      try {
        await withClock(Clock.fixed(DateTime(2026, 11, 22, 9)), () async {
          final film = _Film(tester, name.replaceAll(' ', '_'));
          await body(tester, film);
          // Nothing's left running.
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 3));
        });
      } finally {
        debugDisableShadows = true;
      }
    });

/// The rest of this film is on a phone of [size], with its text [text] times
/// as big.
void _onPhone(Size size, double text) {
  final (oldSize, oldText) = (_screen, _text);
  _screen = size;
  _text = text;
  addTearDown(() {
    _screen = oldSize;
    _text = oldText;
  });
}

Future<void> _tap(WidgetTester tester, Finder what) async {
  expect(what, findsOneWidget);
  await tester.tap(what);
  // What it opens has to open while he can be drawn ([_Film.to] hides him),
  // or he'd stand still in it.
  await tester.pump();
}

void main() {
  // One tap to a scene: how each goes, and how it waits for the next.
  _film('treadmill', (tester, film) async {
    await _open(tester, at: Routes.intro);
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
    _film('holds ${size.width.round()} at $text', (tester, film) async {
      _onPhone(size, text);
      var stop = 0;
      Future<void> hold() async {
        await film.toHold();
        if (_only.isEmpty || _only.contains(stop)) await film.shoot();
        stop++;
        await film.tap();
      }

      await _open(
        tester,
        at: Routes.intro,
        extra: const StoryThen(Routes.today),
        plan: true,
      );
      for (var i = 0; i < 10; i++) {
        await hold();
      }
      await film.to(film._now + 3);
      if (_only.isEmpty) await film.shoot();
      await _tap(tester, find.text('Let’s go'));
      await hold();
      await hold();
      await film.to(film._now + 1.5);
      if (_only.isEmpty) await film.shoot();
      await film.save();
    });

    _film('day 60 holds ${size.width.round()} at $text', (tester, film) async {
      _onPhone(size, text);
      await _open(tester, at: Routes.today, plan: true, days: 60);
      for (var i = 0; i < 2; i++) {
        await film.toHold();
        await film.shoot();
        await film.tap();
      }
      await film.at([film._now + 5]);
      await film.save();
    });
  }

  _film('press', (tester, film) async {
    await _open(tester, at: Routes.intro);
    for (var i = 0; i < 7; i++) {
      await film.toHold();
      await film.tap();
    }
    await film.tap([3]); // It's easy, just...
    await film.tap(); // Whoa, whoa, whoa!
    await film.each(26);
    await film.save();
  });

  _film('smack', (tester, film) async {
    await _open(tester, at: Routes.intro);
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

  _film('questions', (tester, film) async {
    await _open(tester, at: Routes.onboarding);
    await film.at([0.3, 1.2, 2.4]);
    await _tap(tester, find.text('Let’s go'));
    await film.at([2.55, 2.7, 2.9, 3.2, 4.4]);
    await _tap(tester, find.text('Lose fat'));
    await film.at([4.6, 5.0, 5.3, 5.6, 6.2]);
    for (final key in ['1', '0', '5', '1', '9', '9', '6']) {
      await _tap(tester, find.bySemanticsLabel(key).hitTestable());
    }
    await film.at([6.5]);
    await _tap(tester, find.text('Continue'));
    await film.at([7.4]);
    await _tap(tester, find.text('Female'));
    await film.at([7.7, 8.6, 9.0]);
    for (final key in ['1', '5', '5', '5', '0']) {
      await _tap(tester, find.bySemanticsLabel(key).hitTestable());
    }
    await film.at([9.6]);
    await _tap(tester, find.text('Continue'));
    await film.at([10.6]);
    await _tap(tester, find.text('Mostly sitting'));
    await film.at([10.9, 12.0]);
    await film.save();
  });

  _film('plan and push', (tester, film) async {
    await _open(tester, at: Routes.onboarding);
    await _answer(tester, film);
    final t = film._now;
    await _tap(tester, find.text('Vegetarian'));
    await film.at([
      for (final d in [0.4, 0.9, 1.05, 1.2, 1.4, 1.7, 2.4]) t + d,
    ]);
    await _tap(tester, find.text('Start my journey'));
    final p = film._now;
    await film.at([
      for (final d in [0.15, 0.5, 0.9, 1.3, 1.9, 5]) p + d,
    ]);
    await film.tap([0.4, 0.75, 0.85, 1, 1.4, 2, 2.8, 5]);
    await film.tap([0.4, 0.8, 1.4]);
    await film.save();
  });

  _film('streak and shutter', (tester, film) async {
    await _open(tester, at: Routes.intro, extra: true, plan: true);
    await film.to(1);
    await _tap(tester, find.text('Skip'));
    await film.to(3.4);
    await _tap(tester, find.text('Let’s go'));
    await film.to(7);
    await film.tap();
    await film.to(11);
    await film.tap();
    await film.to(13);
    await _tap(tester, find.bySemanticsLabel('60 days'));
    await film.at([13.2, 13.8]);
    await _tap(tester, find.text('Let’s go!'));
    final t = film._now;
    await film.at([
      for (final d in [
        1.05, 1.2, 1.4, 1.55, 1.75, 1.9, 2.0, 2.1, 2.2, 2.3, 2.4, 2.5, 2.6, //
        2.65, 2.7, 2.75, 2.8, 2.85, 2.9, 3.0, 3.1, 3.4, 4.2,
      ])
        t + d,
    ]);
    await film.save();
  });

  _film('progress', (tester, film) async {
    await _open(tester, at: Routes.today, plan: true, days: 9);
    await film.to(1.5);
    await _tap(tester, find.bySemanticsLabel('Progress'));
    await film.each(28);
    await film.at([
      for (final d in [0.6, 0.8, 1.0, 1.4, 1.8, 2.4, 3.2]) 1.5 + d,
    ]);
    await film.save();
  });

  // The day's last one logged from the road: he comes back to a new day.
  _film('today counts', (tester, film) async {
    await _open(
      tester,
      at: Routes.progress,
      plan: true,
      days: 10,
      today: false,
    );
    await film.at([1, 2.5]);
    await _tap(tester, find.bySemanticsLabel('Weight, not logged'));
    await film.at([2.62, 2.75, 2.85, 2.95, 3.05, 3.15, 3.3, 3.6, 4.2]);
    await _tap(tester, find.text('Save weight'));
    final t = film._now;
    await film.at([
      for (var d = 0.05; d < 1.5; d += 0.09) t + d,
      t + 1.8, t + 2.2, t + 2.8, //
    ]);
    await film.save();
  });

  _film('day 60', (tester, film) async {
    await _open(tester, at: Routes.today, plan: true, days: 60);
    await film.at([1.3, 1.7, 2.2, 2.7, 3.2, 6]);
    await film.tap([0.4, 1, 4]);
    await film.tap([0.4, 0.7, 0.85, 1, 1.4, 1.9, 2.4, 3, 3.8]);
    await _tap(tester, find.text('Let’s go, Jeet!'));
    final t = film._now;
    await film.at([
      for (final d in [0.2, 0.5, 0.8, 1.3, 1.8, 2.3, 2.6, 3.4]) t + d,
    ]);
    await film.save();
  });

  for (final cut in OpeningCut.values) {
    for (final who in Who.values) {
      _film('start ${cut.name} ${who.name}', (tester, film) async {
        await _open(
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
Future<void> _answer(WidgetTester tester, _Film film) async {
  Future<void> on([double seconds = 1.5]) =>
      film.to(film._now + math.max(seconds, 0.1));
  await on(2.4);
  await _tap(tester, find.text('Let’s go'));
  await on(2);
  await _tap(tester, find.text('Lose fat'));
  await on(1.8);
  for (final key in ['1', '0', '5', '1', '9', '9', '6']) {
    await _tap(tester, find.bySemanticsLabel(key).hitTestable());
  }
  await on(0.1);
  await _tap(tester, find.text('Continue'));
  await on();
  await _tap(tester, find.text('Female'));
  await on(1.8);
  for (final key in ['1', '5', '5', '5', '0']) {
    await _tap(tester, find.bySemanticsLabel(key).hitTestable());
  }
  await on(0.1);
  await _tap(tester, find.text('Continue'));
  await on();
  await _tap(tester, find.text('Mostly sitting'));
  await on(1.8);
}
