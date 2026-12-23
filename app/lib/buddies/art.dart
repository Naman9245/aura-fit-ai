import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What's needed to draw a buddy: the drawing code (shaders/buddy.glsl), in a
/// version for each of them and another for what they carry, and its small
/// picture of light on clay. The first version loads as the app starts.
class BuddyArt {
  BuddyArt._(this._light);

  static const _picture = 'assets/buddies/light.png';

  final ui.Image _light;
  final Map<String, ui.FragmentProgram> _programs = {};
  final Map<String, Future<void>> _coming = {};

  /// Ready once [load] has finished; until then nobody is drawn.
  static BuddyArt? ready;
  static Future<BuddyArt?>? _loading;

  /// Loads what draws [first], once. Null if this phone can't run it: then
  /// the app works without its characters rather than not at all.
  static Future<BuddyArt?> load({Who first = Who.josh}) =>
      unavailable ? Future.value() : _loading ??= _load(first);

  /// Everything, for a scene with both of them, and for later: [geared] with
  /// what they carry too. What's still missing when it's needed turns up a
  /// moment later by itself. [gently], it takes its time over it, so as not
  /// to hold up what's on the screen.
  static Future<void> loadAll({bool geared = true, bool gently = false}) async {
    final art = await load();
    if (art == null) return;
    for (final gear in [false, if (geared) true]) {
      for (final who in Who.values) {
        await art._get(_named(who, geared: gear), gently: gently);
      }
    }
  }

  /// Whether he's still on his way: worth a short wait before his entrance.
  static bool get pending => !unavailable && ready == null && !_failed;
  static bool _failed = false;

  /// Whether there's nothing left to load.
  static bool get complete =>
      unavailable || ready?._programs.length == Who.values.length * 2;

  /// For tests: as on a phone that can't draw them. Nobody moves then, so a
  /// screen settles.
  @visibleForTesting
  static bool unavailable = false;

  static String _named(Who who, {required bool geared}) =>
      geared ? '${who.name}_gear' : who.name;

  static Future<BuddyArt?> _load(Who first) async {
    try {
      final bytes = await rootBundle.load(_picture);
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      final art = BuddyArt._(frame.image);
      final name = _named(first, geared: false);
      await art._get(name);
      if (!art._programs.containsKey(name)) {
        _failed = true;
        return null;
      }
      await art._time(first);
      return ready = art;
    } on Object catch (error) {
      debugPrint('AURA: the characters can\'t be drawn here ($error)');
      _failed = true;
      return null;
    }
  }

  Future<void> _get(String name, {bool gently = false}) =>
      _coming[name] ??= () async {
        try {
          final program = await ui.FragmentProgram.fromAsset(
            'shaders/$name.frag',
          );
          // The phone builds it on the side meanwhile. Drawing with it before
          // that's done would hold up the screen.
          if (gently) await Future<void>.delayed(const Duration(seconds: 2));
          await _warmUp(program);
          _programs[name] = program;
        } on Object catch (error) {
          debugPrint('AURA: $name can\'t be drawn here ($error)');
        }
      }();

  // Draws a few pixels where nobody sees them, so the phone's graphics chip
  // builds the program now, behind the launch screen, and not in the middle
  // of his first jump.
  Future<void> _warmUp(ui.FragmentProgram program) async {
    final shader = _brush(program);
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
        .drawRect(const Rect.fromLTWH(0, 0, 4, 4), Paint()..shader = shader);
    final picture = recorder.endRecording();
    final image = await picture.toImage(4, 4);
    image.dispose();
    picture.dispose();
    shader.dispose();
  }

  // Draws him small and large where nobody sees him, and times it: his first
  // scene then starts no sharper than this phone can draw.
  Future<void> _time(Who who) async {
    final buddy = Buddy(who)..snap();
    Future<double> draw(int side) async {
      final area = Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble());
      final brush = BuddyBrush();
      final recorder = ui.PictureRecorder();
      final watch = Stopwatch()..start();
      brush.draw(
        Canvas(recorder),
        buddy..pack(),
        Lens(ox: side / 2, oy: side * 0.95, ppm: side * 0.58),
        area: area,
        pixels: 1,
        art: this,
      );
      final picture = recorder.endRecording();
      final image = await picture.toImage(side, side);
      // Only reading it back waits until it's really drawn.
      await image.toByteData();
      watch.stop();
      image.dispose();
      picture.dispose();
      brush.dispose();
      return watch.elapsedMicroseconds / 1000;
    }

    const small = 48;
    const large = 400;
    final before = await draw(small);
    final after = await draw(large);
    Sharpness.now.begin(
      pixels: (large * large - small * small).toDouble(),
      ms: after - before,
    );
  }

  /// Starts over, for tests: a load begun in one never finishes in another.
  static void forget() {
    ready = null;
    _loading = null;
    _failed = false;
  }

  /// Which version draws [who] now: with what he carries if he does and it
  /// has loaded, without until then, or null while there's none. It asks for
  /// what's missing.
  String? versionOf(Who who, {required bool geared}) {
    for (final gear in [if (geared) true, false]) {
      final name = _named(who, geared: gear);
      if (_programs.containsKey(name)) return name;
      unawaited(_get(name));
    }
    return null;
  }

  ui.FragmentShader brush(String version) => _brush(_programs[version]!);

  ui.FragmentShader _brush(ui.FragmentProgram program) =>
      program.fragmentShader()
        ..setImageSampler(0, _light, filterQuality: FilterQuality.medium);
}

/// How sharp the characters are drawn: as sharp as fits in one frame. It
/// starts from how long he took to draw as the app started. Slow frames bring
/// it down a little at a time, and smooth ones bring it back, so he never
/// makes the app stutter.
class Sharpness {
  Sharpness._();

  static final Sharpness now = Sharpness._();

  /// Real pixels a frame can afford, for all of them together.
  double _budget = _usual;
  static const _usual = 6e5;

  /// [pixels] of him took [ms] to draw on this phone. He may take about a
  /// third of a frame at 60 a second: the rest is for everything else.
  void begin({required double pixels, required double ms}) =>
      _budget = (5.5 * pixels / math.max(ms, 0.2)).clamp(2e5, 2e6);

  double _cap = 3e6;
  double _late = 0;
  int _smooth = 0;
  double _since = 0;
  double _load = 0;
  double _shown = 1;

  /// The share of full sharpness to draw at, for [pixels] of character.
  double pick(double pixels) {
    _load = pixels;
    final best = math.sqrt(_budget / math.max(pixels, 1)).clamp(0.45, 1.0);
    _shown += (best < _shown ? 0.6 : 0.05) * (best - _shown);
    return _shown > 0.985 ? 1 : _shown;
  }

  /// Told how long each frame took, against how long one should.
  void pace(double ms, double frameMs) {
    if (ms > 90) return;
    _late = _late * 0.86 + (ms > frameMs * 1.6 ? 1 : 0);
    _smooth = ms < frameMs * 1.25 ? _smooth + 1 : 0;
    _since += ms;
    if (_late > 2.6 && _since > 260) {
      _late = 0;
      _since = 0;
      _cap = math.min(_cap, _budget * 0.95);
      final used = _load * _shown * _shown;
      _budget = math.max(
        1.1e5,
        math.min(_budget, used > 0 ? used : _budget) * 0.80,
      );
    } else if (_smooth > 48 && _shown < 1) {
      _smooth = 0;
      if (_since > 5000) _cap *= 1.12;
      _budget = math.min(_cap, _budget * 1.22);
    }
  }

  @visibleForTesting
  double get budget => _budget;

  @visibleForTesting
  void reset() {
    _budget = _usual;
    _cap = 3e6;
    _late = _since = _load = 0;
    _smooth = 0;
    _shown = 1;
  }
}

/// Draws one buddy. Each keeps its own brush, so two can share a frame.
///
/// He's drawn once into a small picture, and that picture goes on the
/// screen: scrolling a page he's on doesn't draw him again.
class BuddyBrush {
  ui.FragmentShader? _shader;
  String? _version;
  ui.Image? _last;
  Rect _lastBox = Rect.zero;
  (double, double, double, double)? _lastView;

  /// Where he is on the canvas for [v], with room for his shadow.
  static Rect bounds(Buddy b, Lens v) {
    final shade = v.shadow > 0 && !b.noShadow ? 0.7 : 0.0;
    final low = math.min(b.low.y - 0.08, shade > 0 ? b.floor - 0.30 : 1e9);
    return Rect.fromLTRB(
      v.ox + (b.low.x - shade) * v.ppm,
      v.oy - (b.high.y + 0.08) * v.ppm,
      v.ox + (b.high.x + shade * 0.5) * v.ppm,
      v.oy - low * v.ppm,
    );
  }

  /// Draws [b] on [canvas], only inside [area]. [pixels] is how many real
  /// pixels there are to one of the canvas's, and [sharp] the share of them
  /// to draw. [art] is what's loaded, unless it's [BuddyArt.ready].
  void draw(
    Canvas canvas,
    Buddy b,
    Lens v, {
    required Rect area,
    required double pixels,
    double sharp = 1,
    BuddyArt? art,
  }) {
    final loaded = art ?? BuddyArt.ready;
    if (loaded == null || !b.visible || v.alpha <= 0) return;
    final view = (v.ox, v.oy, v.ppm, v.alpha * b.alpha);
    if (b.frozen && _last != null && view == _lastView) {
      _show(canvas, _last!, _lastBox);
      return;
    }
    var box = bounds(b, v).intersect(area);
    final clip = v.clip;
    if (clip != null) {
      // Below the edge there are only his hands.
      box = box.intersect(Rect.fromLTRB(-1e6, -1e6, 1e6, clip + 0.18 * v.ppm));
    }
    if (box.isEmpty || !box.isFinite) return;
    final scale = pixels * sharp;
    // On whole pixels, so at full sharpness each one lands on its own.
    box = Rect.fromLTRB(
      (box.left * scale).floorToDouble() / scale,
      (box.top * scale).floorToDouble() / scale,
      (box.right * scale).ceilToDouble() / scale,
      (box.bottom * scale).ceilToDouble() / scale,
    );
    final w = (box.width * scale).round();
    final h = (box.height * scale).round();
    if (w < 2 || h < 2) return;
    final version = loaded.versionOf(b.who, geared: b.geared);
    if (version == null) return;
    if (version != _version) {
      _shader?.dispose();
      _shader = loaded.brush(version);
      _version = version;
    }
    final shader = _shader!
      ..setFloat(0, v.ox - box.left)
      ..setFloat(1, v.oy - box.top)
      ..setFloat(2, 1 / v.ppm)
      ..setFloat(3, 1 / (v.ppm * scale))
      ..setFloat(4, clip == null ? 1e6 : clip - box.top)
      ..setFloat(5, v.shadow)
      ..setFloat(6, (v.alpha * b.alpha).clamp(0.0, 1.0));
    final numbers = b.packed;
    for (var i = 0; i < numbers.length; i++) {
      shader.setFloat(7 + i, numbers[i]);
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..scale(scale)
      ..drawRect(
        Rect.fromLTWH(0, 0, box.width, box.height),
        Paint()..shader = shader,
      );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    _show(canvas, image, box);
    _last?.dispose();
    _last = image;
    _lastBox = box;
    _lastView = view;
  }

  static void _show(Canvas canvas, ui.Image image, Rect box) =>
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        box,
        Paint()..filterQuality = FilterQuality.low,
      );

  void dispose() {
    _shader?.dispose();
    _shader = null;
    _last?.dispose();
    _last = null;
  }
}
