import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// What's needed to draw a buddy: the drawing code (shaders/buddy.frag) and
/// its small picture of light on clay. Loaded once, as the app starts.
class BuddyArt {
  BuddyArt._(this._program, this._light);

  static const _shader = 'shaders/buddy.frag';
  static const _picture = 'assets/buddies/light.png';

  final ui.FragmentProgram _program;
  final ui.Image _light;

  /// Ready once [load] has finished; until then nobody is drawn.
  static BuddyArt? ready;
  static Future<BuddyArt?>? _loading;

  /// Loads it, once. Null if this phone can't run it: then the app works
  /// without its characters rather than not at all.
  static Future<BuddyArt?> load() =>
      _loading ??= unavailable ? Future.value() : _load();

  /// For tests: as on a phone that can't draw them. Nobody moves then, so a
  /// screen settles.
  @visibleForTesting
  static bool unavailable = false;

  static Future<BuddyArt?> _load() async {
    try {
      final (program, bytes) = await (
        ui.FragmentProgram.fromAsset(_shader),
        rootBundle.load(_picture),
      ).wait;
      final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      final art = BuddyArt._(program, frame.image);
      await art._warmUp();
      return ready = art;
    } on Object catch (error) {
      debugPrint('AURA: the characters can\'t be drawn here ($error)');
      return null;
    }
  }

  // Draws a few pixels where nobody sees them, so the phone's graphics chip
  // builds the program now, behind the launch screen, and not in the middle
  // of his first jump.
  Future<void> _warmUp() async {
    final shader = brush();
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
        .drawRect(const Rect.fromLTWH(0, 0, 4, 4), Paint()..shader = shader);
    final picture = recorder.endRecording();
    final image = await picture.toImage(4, 4);
    image.dispose();
    picture.dispose();
    shader.dispose();
  }

  /// Starts over, for tests: a load begun in one never finishes in another.
  static void forget() {
    ready = null;
    _loading = null;
  }

  ui.FragmentShader brush() =>
      _program.fragmentShader()
        ..setImageSampler(0, _light, filterQuality: FilterQuality.medium);
}

/// How sharp the characters are drawn: as sharp as fits in one frame. Slow
/// frames bring it down a little at a time, and smooth ones bring it back,
/// so he never makes the app stutter.
class Sharpness {
  Sharpness._();

  static final Sharpness now = Sharpness._();

  /// Real pixels a frame can afford, for all of them together.
  double _budget = 4.2e5;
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
    _budget = 4.2e5;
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
  /// to draw.
  void draw(
    Canvas canvas,
    Buddy b,
    Lens v, {
    required Rect area,
    required double pixels,
    double sharp = 1,
  }) {
    final art = BuddyArt.ready;
    if (art == null || !b.visible || v.alpha <= 0) return;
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
    final shader = (_shader ??= art.brush())
      ..setFloat(0, v.ox - box.left)
      ..setFloat(1, v.oy - box.top)
      ..setFloat(2, 1 / v.ppm)
      ..setFloat(3, 1 / (v.ppm * scale))
      ..setFloat(4, 0.087)
      ..setFloat(5, clip == null ? 1e6 : clip - box.top)
      ..setFloat(6, v.shadow)
      ..setFloat(7, (v.alpha * b.alpha).clamp(0.0, 1.0));
    final numbers = b.packed;
    for (var i = 0; i < 160; i++) {
      shader.setFloat(8 + i, numbers[i]);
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
