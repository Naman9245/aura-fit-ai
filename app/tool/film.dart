// What the tools that film the app share: the real app on a phone-sized
// screen, moved on frame by frame, and pictures of it. Used by
// tool/story_frames_test.dart and tool/clips.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:aurafit/app.dart';
import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/db/app_database.dart';
import 'package:aurafit/data/log_repository.dart';
import 'package:aurafit/data/profile_repository.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/data/sync/sync_controller.dart';
import 'package:aurafit/features/opening/opening.dart';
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

/// The stops of a "holds" film to take, or none for all of them.
final Set<int> onlyStops = {
  for (final n in (Platform.environment['FRAMES_ONLY'] ?? '').split(','))
    ?int.tryParse(n),
};

final _root = GlobalKey();

/// Frames of one scene, side by side.
class Film {
  Film(this.tester, this.name);

  final WidgetTester tester;
  final String name;
  final List<(double, ui.Image)> _frames = [];

  /// How long it has been playing, in seconds.
  double get now => _now;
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

  /// Rolls on for [seconds], and keeps every third frame, 20 a second, in
  /// build/clips/[name] for tool/readme_pictures.py to make a clip of.
  Future<void> roll(double seconds) async {
    final end = _now + seconds;
    while (_now < end - 1e-6) {
      for (var i = 0; i < 3; i++) {
        await _step();
        _now += 1 / 60;
      }
      final box =
          _root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      await tester.runAsync(() async {
        final image = await box.toImage(pixelRatio: _sharp);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        await _reel('$_rolled.png').writeAsBytes(data!.buffer.asUint8List());
      });
      _rolled++;
    }
  }

  int _rolled = 0;
  final List<List<double>> _taps = [];

  File _reel(String file) =>
      File('build/clips/$name/$file')..parent.createSync(recursive: true);

  /// A tap on [what], or anywhere, that the clip shows as a ring.
  Future<void> press([Finder? what]) async {
    // The steps leave out the labels that [what] may go by.
    await tester.pump();
    final at = what == null
        ? _screen.center(const Offset(0, 330))
        : tester.getCenter(what);
    _taps.add([_rolled.toDouble(), at.dx, at.dy]);
    await tester.tapAt(at);
    await tester.pump();
  }

  /// The reel's done: how many frames there are, and where the taps were.
  void wrap() => _reel('clip.json').writeAsStringSync(
    jsonEncode({'frames': _rolled, 'width': _screen.width, 'taps': _taps}),
  );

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

/// Opens the app at [at], with a [plan], [days] of a streak, or whatever
/// [seed] puts in it.
Future<void> openApp(
  WidgetTester tester, {
  required String at,
  Object? extra,
  Opening? opening,
  bool plan = false,
  int days = 0,
  bool today = true,
  Future<void> Function(AppDatabase db)? seed,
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
  if (seed != null) await tester.runAsync(() => seed(db));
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
  // What was loaded for real tells the app so in real time. A page reads the
  // diary before it shows its Josh, and he has to come while he can be drawn
  // ([Film.to] hides him), or he'd stand still in it.
  for (var i = 0; i < 5; i++) {
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
  }
}

/// A test that plays [body] at [hour] o'clock, and draws shadows as a phone
/// does.
void onFilm(
  String name,
  Future<void> Function(WidgetTester, Film) body, {
  int hour = 9,
}) => testWidgets(name, (tester) async {
  debugDisableShadows = false;
  // ignore: invalid_use_of_visible_for_testing_member, this is a test
  SharedPreferences.setMockInitialValues({});
  try {
    await withClock(Clock.fixed(DateTime(2026, 11, 22, hour)), () async {
      final film = Film(tester, name.replaceAll(' ', '_'));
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
void onPhone(Size size, double text) {
  final (oldSize, oldText) = (_screen, _text);
  _screen = size;
  _text = text;
  addTearDown(() {
    _screen = oldSize;
    _text = oldText;
  });
}

Future<void> tapOn(WidgetTester tester, Finder what) async {
  // The film's steps leave out the labels that [what] may go by.
  await tester.pump();
  expect(what, findsOneWidget);
  await tester.tap(what);
  // What it opens has to open while he can be drawn ([Film.to] hides him),
  // or he'd stand still in it.
  await tester.pump();
}
