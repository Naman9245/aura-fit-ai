import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/widgets/josh_clips.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Loads Josh's clips, and keeps each clip's resting frame once decoded.
abstract final class JoshFrames {
  static final _bytes = <String, Future<Uint8List>>{};
  static final _rest = <String, ui.Image>{};
  static final _restLoading = <String, Future<ui.Image?>>{};

  // A clip's file is small (a few hundred KB at most), but a long session
  // touches only a few, so only the most recent few stay loaded.
  static const _keepBytes = 12;

  static Future<Uint8List> _load(String asset) {
    final cached = _bytes.remove(asset);
    final bytes =
        cached ??
        rootBundle.load(asset).then((data) => data.buffer.asUint8List());
    _bytes[asset] = bytes;
    while (_bytes.length > _keepBytes) {
      _bytes.remove(_bytes.keys.first);
    }
    return bytes;
  }

  /// A fresh decoder for [clip], at its first frame.
  static Future<ui.Codec> codec(JoshClip clip) async {
    final bytes = await _load(clip.asset);
    final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
    return ui.instantiateImageCodecFromBuffer(buffer);
  }

  /// [clip]'s resting frame, if it's been decoded.
  static ui.Image? cachedRest(JoshClip clip) => _rest[clip.asset];

  /// [clip]'s resting frame, decoded once and kept; null if it can't be.
  static Future<ui.Image?> rest(JoshClip clip) =>
      _restLoading.putIfAbsent(clip.asset, () async {
        try {
          final codec = await JoshFrames.codec(clip);
          ui.Image? kept;
          for (var i = 0; i <= clip.rest; i++) {
            final frame = await codec.getNextFrame();
            if (i == clip.rest) {
              kept = frame.image;
            } else {
              frame.image.dispose();
            }
          }
          codec.dispose();
          return _rest[clip.asset] = kept!;
        } on Object catch (error, stack) {
          _restLoading.remove(clip.asset)?.ignore();
          reportAuraError(error, stack, where: 'josh_frames.rest');
          return null;
        }
      });

  /// Decodes [clips]' resting frames ahead of time, so Josh shows at once.
  static Future<void> warm(Iterable<JoshClip> clips) =>
      Future.wait(clips.map(rest));

  /// Forgets everything loaded: for tests and tools. In a widget test,
  /// loading started inside the test's fake time never finishes, so one that
  /// decodes for real starts from here.
  static void debugReset() {
    _bytes.clear();
    _rest.clear();
    _restLoading.clear();
  }
}

/// Decodes a clip's frames in order, as it plays.
///
/// Only the frame on show is kept, so even a long clip costs one frame of
/// memory. [want] asks for a frame; [image] changes once it's ready.
class JoshStepper {
  JoshStepper(this._codec, this.frames);

  final ui.Codec _codec;
  final int frames;

  /// The frame on show.
  final image = ValueNotifier<ui.Image?>(null);

  int _at = -1;
  int? _wanted;
  bool _busy = false;
  bool _disposed = false;

  /// Moves on to frame [index], decoding any in between.
  void want(int index) {
    _wanted = index;
    if (!_busy) unawaited(_run());
  }

  Future<void> _run() async {
    _busy = true;
    try {
      while (!_disposed && _wanted != null && _wanted != _at) {
        final frame = await _codec.getNextFrame();
        if (_disposed) {
          frame.image.dispose();
          break;
        }
        // The decoder loops back to the first frame after the last.
        _at = (_at + 1) % frames;
        if (_at == _wanted) {
          final old = image.value;
          image.value = frame.image;
          old?.dispose();
        } else {
          frame.image.dispose();
        }
      }
    } on Object catch (error, stack) {
      if (!_disposed) {
        reportAuraError(error, stack, where: 'josh_stepper');
      }
    } finally {
      _busy = false;
    }
  }

  void dispose() {
    _disposed = true;
    _codec.dispose();
    image.value?.dispose();
    image.dispose();
  }
}

/// What's drawn round Josh, on top of his clip.
enum JoshExtras {
  none,

  /// Z's rising from his head as he sleeps.
  sleep,

  /// Sparkles round him: beast mode.
  sparkles,
}

/// Plays one of Josh's clips in a box of [size], standing on its bottom
/// edge.
///
/// With [playFor] set (on screens people stay on), it plays for about that
/// long, finishes the move and holds the clip's resting frame until it's
/// tapped, or [wakeKey] or the clip changes. Without it, it plays for as long
/// as it shows. When the phone asks for less motion it just holds the
/// resting frame.
class JoshClipView extends StatefulWidget {
  const JoshClipView({
    super.key,
    required this.clip,
    required this.size,
    this.playFor,
    this.wakeKey,
    this.extras = JoshExtras.none,
  });

  final JoshClip clip;
  final Size size;
  final Duration? playFor;
  final Object? wakeKey;
  final JoshExtras extras;

  /// Where the clock stops when it plays for [playFor] from [from]: on
  /// [clip]'s resting frame, after the move it's partway through.
  static double playUntil(
    JoshClip clip, {
    required double from,
    required Duration playFor,
  }) {
    final until = from + playFor.inMilliseconds / 1000;
    return until + (clip.restSeconds - until) % clip.seconds;
  }

  @override
  State<JoshClipView> createState() => _JoshClipViewState();
}

class _JoshClipViewState extends State<JoshClipView>
    with SingleTickerProviderStateMixin {
  // Seconds into the clip. Playing for ever, it wraps round after this long,
  // which nobody stays on one screen for.
  static const _forever = 840.0;

  late final AnimationController _clock = AnimationController.unbounded(
    vsync: this,
  )..addListener(_onTick);
  JoshStepper? _stepper;
  ui.Image? _rest;
  bool _still = false;
  bool _started = false;

  /// A decoder has been asked for and hasn't come yet.
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _loadRest();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (_still) {
      _started = false;
      _clock
        ..stop()
        ..value = widget.clip.restSeconds;
      _dropStepper();
    } else if (!_started) {
      _started = true;
      _clock.value = 0;
      _play();
    }
  }

  @override
  void didUpdateWidget(JoshClipView old) {
    super.didUpdateWidget(old);
    if (old.clip != widget.clip) {
      _dropStepper();
      _loadRest();
      if (_still) {
        _clock.value = widget.clip.restSeconds;
      } else {
        _clock.value = 0;
        _play();
      }
    } else if (!_still && old.wakeKey != widget.wakeKey) {
      _play();
    }
  }

  void _loadRest() {
    final clip = widget.clip;
    _rest = JoshFrames.cachedRest(clip);
    if (_rest != null) return;
    JoshFrames.rest(clip).then((image) {
      if (mounted && widget.clip == clip) setState(() => _rest = image);
    });
  }

  /// Plays on from where he is, then ends on the clip's resting frame, so
  /// he never freezes mid-jump.
  void _play() {
    final playFor = widget.playFor;
    if (playFor == null) {
      _clock.repeat(
        min: 0,
        max: _forever,
        period: Duration(seconds: _forever.round()),
      );
      return;
    }
    final from = _clock.value;
    final to = JoshClipView.playUntil(
      widget.clip,
      from: from,
      playFor: playFor,
    );
    _clock.animateTo(
      to,
      duration: Duration(milliseconds: ((to - from) * 1000).round()),
    );
  }

  void _onTick() {
    if (_still) return;
    final stepper = _stepper;
    if (stepper != null) {
      stepper.want(widget.clip.frameAt(_clock.value));
    } else if (!_starting) {
      _startStepper();
    }
  }

  void _startStepper() {
    _starting = true;
    final clip = widget.clip;
    JoshFrames.codec(clip).then(
      (codec) {
        if (widget.clip == clip) _starting = false;
        if (!mounted || widget.clip != clip || _still || _stepper != null) {
          codec.dispose();
          return;
        }
        setState(() {
          _stepper = JoshStepper(codec, clip.frames)
            ..want(clip.frameAt(_clock.value));
        });
      },
      // It stays asked for, so a broken clip isn't tried again every frame:
      // he holds his resting frame instead.
      onError: (Object error, StackTrace stack) {
        reportAuraError(error, stack, where: 'josh_clip_view');
      },
    );
  }

  void _dropStepper() {
    _stepper?.dispose();
    _stepper = null;
    _starting = false;
  }

  @override
  void dispose() {
    _clock.dispose();
    _stepper?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final clip = widget.clip;
    Widget frame(ui.Image? playing) => RawImage(
      image: playing ?? _rest,
      width: widget.size.width,
      height: widget.size.height,
      fit: BoxFit.contain,
      alignment: Alignment.bottomCenter,
      filterQuality: FilterQuality.medium,
    );
    final stepper = _stepper;
    Widget drawn = stepper == null
        ? frame(null)
        : ValueListenableBuilder<ui.Image?>(
            valueListenable: stepper.image,
            builder: (context, image, _) => frame(image),
          );
    if (widget.extras != JoshExtras.none) {
      drawn = CustomPaint(
        foregroundPainter: _ExtrasPainter(
          extras: widget.extras,
          clock: _clock,
          frame: Size(clip.width.toDouble(), clip.height.toDouble()),
        ),
        child: drawn,
      );
    }
    drawn = RepaintBoundary(
      child: SizedBox.fromSize(size: widget.size, child: drawn),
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

/// Z's as he sleeps, or sparkles round him, drawn over his clip.
class _ExtrasPainter extends CustomPainter {
  _ExtrasPainter({
    required this.extras,
    required this.clock,
    required this.frame,
  }) : super(repaint: clock);

  final JoshExtras extras;
  final Animation<double> clock;

  /// The clip's frame size, to find where Josh is in the box.
  final Size frame;

  static const _sleepZ = Color(0xFF8F7DFF);
  static const _spark = Color(0xFFFFC94D);

  @override
  void paint(Canvas canvas, Size size) {
    final fitted = applyBoxFit(BoxFit.contain, frame, size).destination;
    final box = Alignment.bottomCenter.inscribe(fitted, Offset.zero & size);
    Offset at(double x, double y) =>
        box.topLeft + Offset(box.width * x, box.height * y);
    final seconds = clock.value;
    switch (extras) {
      case JoshExtras.none:
        return;
      case JoshExtras.sleep:
        for (final (delay, x, y, grow) in const [
          (0.0, 0.7, 0.2, 0.13),
          (1.3, 0.82, 0.08, 0.09),
        ]) {
          final t = (seconds - delay) / 2.6;
          final p = t - t.floorToDouble();
          final opacity = p < 0.3 ? p / 0.3 : 1 - (p - 0.3) / 0.7;
          final painter = TextPainter(
            text: TextSpan(
              text: 'z',
              style: TextStyle(
                fontFamily: 'BarlowCondensed',
                fontWeight: FontWeight.w800,
                fontSize: box.height * grow,
                color: _sleepZ.withValues(alpha: opacity.clamp(0.0, 1.0)),
              ),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          painter.paint(
            canvas,
            at(x, y) + Offset(box.width * 0.08 * p, -box.height * 0.08 * p),
          );
          painter.dispose();
        }
      case JoshExtras.sparkles:
        final paint = Paint()..color = _spark;
        for (final (i, (x, y, s)) in const [
          (0.1, 0.18, 0.05),
          (0.9, 0.12, 0.06),
          (0.95, 0.45, 0.04),
          (0.04, 0.5, 0.035),
          (0.88, 0.75, 0.045),
          (0.12, 0.8, 0.04),
        ].indexed) {
          final twinkle = 0.6 + 0.4 * math.sin(seconds * 6 + i * 1.7);
          final r = box.width * s * twinkle;
          final c = at(x, y);
          canvas.drawPath(
            Path()
              ..moveTo(c.dx, c.dy - r)
              ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
              ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
              ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
              ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
              ..close(),
            paint,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_ExtrasPainter old) =>
      old.extras != extras || old.frame != frame;
}
