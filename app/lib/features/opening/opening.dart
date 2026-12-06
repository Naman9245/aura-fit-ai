import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/opening/goo.dart';
import 'package:aurafit/features/opening/opening_timeline.dart';
import 'package:aurafit/widgets/josh_clips.dart';
import 'package:aurafit/widgets/josh_player.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The starting dot's radius on screen, in logical pixels. The phone's own
/// launch screen shows the same dot (res/drawable/launch_dot.xml), so the
/// hand-over to the app doesn't show.
const openingDotRadius = 11.0;

/// Asks a playing opening to get out of the way: the home-screen widget
/// opened the app to do something.
final openingSkipProvider = NotifierProvider<OpeningSkip, int>(OpeningSkip.new);

class OpeningSkip extends Notifier<int> {
  @override
  int build() => 0;

  void now() => state++;
}

/// The full opening on the day's first open, the quick one after it.
OpeningCut openingCutFor(DateTime now, {required String? lastFullDay}) =>
    lastFullDay == _dayKey(now) ? OpeningCut.quick : OpeningCut.full;

String _dayKey(DateTime day) =>
    '${day.year}-${_two(day.month)}-${_two(day.day)}';

String _two(int n) => n.toString().padLeft(2, '0');

// Named afresh with the logo, so the first open after that update plays
// the full opening even if the old one already played that day.
const _lastFullKey = 'opening.full_logo_day';

/// Which opening to play as the app starts, remembering a full one. It
/// never holds the app up: if the phone's settings can't be read quickly,
/// the quick one plays.
Future<OpeningCut> openingCutForToday() async {
  try {
    final settings = SharedPreferencesAsync();
    final now = clock.now();
    final last = await settings
        .getString(_lastFullKey)
        .timeout(const Duration(milliseconds: 400));
    final cut = openingCutFor(now, lastFullDay: last);
    if (cut == OpeningCut.full) {
      settings.setString(_lastFullKey, _dayKey(now)).ignore();
    }
    return cut;
  } on Object catch (error) {
    debugPrint('AURA: the quick opening plays (${error.runtimeType})');
    return OpeningCut.quick;
  }
}

/// Plays the opening over the app as it starts, then gets out of the way.
///
/// The app builds underneath while it plays, so it adds no wait. A tap
/// skips it, and with the phone set to remove animations it doesn't play.
class OpeningOverlay extends ConsumerStatefulWidget {
  const OpeningOverlay({super.key, required this.cut, required this.child});

  final OpeningCut cut;

  /// The app.
  final Widget child;

  @override
  ConsumerState<OpeningOverlay> createState() => _OpeningOverlayState();
}

class _OpeningOverlayState extends ConsumerState<OpeningOverlay>
    with TickerProviderStateMixin {
  /// The most it moves on in one frame. The app builds underneath as it
  /// starts, so the first frames can be slow; on a slow frame the opening
  /// slows down for a moment instead of skipping part of itself.
  static const _longestStep = 1 / 30;

  /// How far through it is, 0 to 1: set by [_tick], not animated itself.
  late final AnimationController _play = AnimationController(vsync: this);
  late final Ticker _clock = createTicker(_tick);
  Duration _lastTick = Duration.zero;
  double _seconds = 0;
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );
  bool _over = false;

  /// Josh's frame on show, once his clip is decoding.
  final _josh = ValueNotifier<ui.Image?>(null);
  JoshStepper? _stepper;

  @override
  void initState() {
    super.initState();
    ref.listenManual(openingSkipProvider, (_, _) => _skip());
    _clock.start();
    // Decoding starts now; he isn't needed until the logo has played.
    final clip = openingJoshClip(widget.cut);
    JoshFrames.codec(clip).then(
      (codec) {
        if (_over || !mounted) {
          codec.dispose();
          return;
        }
        final stepper = JoshStepper(codec, clip.frames)..want(0);
        stepper.image.addListener(() => _josh.value = stepper.image.value);
        _stepper = stepper;
      },
      onError: (Object error, StackTrace stack) {
        // He's then drawn as the cream shape the dots made.
        reportAuraError(error, stack, where: 'opening_josh');
      },
    );
  }

  void _tick(Duration elapsed) {
    final step = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    _seconds += math.min(step, _longestStep);
    final total = widget.cut.seconds;
    _play.value = (_seconds / total).clamp(0.0, 1.0);
    final frame = openingFrame(widget.cut, _seconds, dot: 1);
    if (frame.colour > 0) {
      _stepper?.want(openingJoshClip(widget.cut).frameAt(frame.joshSeconds));
    }
    if (_seconds >= total) _finish();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _over = true;
      _clock.stop();
    }
  }

  void _skip() {
    if (_over || _fade.isAnimating) return;
    _fade.reverse().then((_) => _finish());
  }

  void _finish() {
    if (_over || !mounted) return;
    _clock.stop();
    setState(() => _over = true);
  }

  @override
  void dispose() {
    _stepper?.dispose();
    _josh.dispose();
    _clock.dispose();
    _play.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Always a Stack, so the app underneath is never rebuilt from scratch.
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(excluding: !_over, child: widget.child),
        if (!_over)
          FadeTransition(
            opacity: _fade,
            child: Semantics(
              container: true,
              label: 'AURA FIT AI is opening',
              onTapHint: 'skip',
              onTap: _skip,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _skip,
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: OpeningPainter(
                      cut: widget.cut,
                      time: _play,
                      josh: _josh,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Draws the opening at [time] (0 to 1) through [cut], full screen.
/// Josh's clip in [cut]: a jump on the full opening, a happy bounce on the
/// quick one.
JoshClip openingJoshClip(OpeningCut cut) =>
    heroClip(cut == OpeningCut.full ? JoshHero.jump : JoshHero.happy);

class OpeningPainter extends CustomPainter {
  OpeningPainter({required this.cut, required this.time, this.josh})
    : super(repaint: Listenable.merge([time, josh]));

  final OpeningCut cut;
  final Animation<double> time;

  /// Josh's frame on show, once his clip is decoding. Until then he's the
  /// cream shape the dots made.
  final ValueListenable<ui.Image?>? josh;

  static const _ink = AuraColors.black;
  static const _cream = AuraColors.paper;
  static const _guide = AuraColors.faint;

  /// Colour spreads out from Josh's nose.
  static const _nose = Offset(100, 96);

  /// Where Josh is drawn: his clip's frame, standing on the grid's floor.
  static const _grid = Rect.fromLTWH(0, 0, 200, 230);

  List<List<Offset>>? _dashes;
  double _dashScale = 0;

  @override
  void paint(Canvas canvas, Size size) {
    // Pixels per unit of Josh's grid: he and the logo fill about half the
    // width.
    final scale = math.min(size.width * 0.56, 240.0) / 200;
    final centre = size.center(Offset.zero);
    final frame = openingFrame(
      cut,
      time.value * cut.seconds,
      dot: openingDotRadius / scale,
    );
    if (frame.reveal > 0) {
      _paintReveal(canvas, size, centre, frame.reveal);
      return;
    }

    canvas
      ..drawRect(Offset.zero & size, Paint()..color = _ink)
      ..save()
      ..translate(centre.dx, centre.dy)
      ..scale(scale)
      ..translate(-openingCentre.dx, -openingCentre.dy);
    if (frame.guides > 0 && frame.guidesFade > 0) {
      _paintGuides(canvas, scale, frame);
    }
    if (frame.shrink > 0) {
      _paintShrinking(canvas, scale, frame);
    } else {
      _paintFigure(canvas, scale, frame);
    }
    canvas.restore();

    if (frame.name > 0) _paintName(canvas, centre, scale, frame.name);
  }

  /// Josh turning cream and shrinking back into the dot.
  void _paintShrinking(Canvas canvas, double scale, OpeningFrame frame) {
    final size = 1 - Curves.easeInBack.transform(frame.shrink);
    if (size > 0.01) {
      canvas
        ..save()
        ..translate(openingCentre.dx, openingCentre.dy)
        ..scale(size)
        ..translate(-openingCentre.dx, -openingCentre.dy)
        ..saveLayer(null, Paint());
      _paintFigure(canvas, scale, frame);
      canvas
        ..drawPaint(
          Paint()
            ..color = _cream.withValues(alpha: _part(frame.shrink, 0, 0.5))
            ..blendMode = BlendMode.srcATop,
        )
        ..restore()
        ..restore();
    }
    final dot = _part(frame.shrink, 0.55, 1);
    if (dot > 0) {
      canvas.drawCircle(
        openingCentre,
        openingDotRadius / scale * dot,
        Paint()..color = _cream,
      );
    }
  }

  /// The cream goo, and Josh in colour where the colour has reached.
  void _paintFigure(Canvas canvas, double scale, OpeningFrame frame) {
    final reached = Rect.fromCircle(center: _nose, radius: 150 * frame.colour);
    if (frame.colour < 1) {
      canvas.save();
      if (frame.colour > 0) {
        canvas.clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(const Rect.fromLTWH(-1000, -1000, 3000, 3000))
            ..addOval(reached),
        );
      }
      _paintGoo(canvas, scale, frame);
      canvas.restore();
    }
    if (frame.colour > 0) {
      canvas.save();
      if (frame.colour < 1) canvas.clipPath(Path()..addOval(reached));
      _paintJosh(canvas);
      canvas.restore();
    }
  }

  void _paintJosh(Canvas canvas) {
    final image = josh?.value;
    if (image == null) return;
    final source = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    final fitted = applyBoxFit(BoxFit.contain, source.size, _grid.size);
    canvas.drawImageRect(
      image,
      source,
      Alignment.bottomCenter.inscribe(fitted.destination, _grid),
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  void _paintGoo(Canvas canvas, double scale, OpeningFrame frame) {
    final blobs = frame.blobs;
    Paint cream(double alpha) =>
        Paint()..color = _cream.withValues(alpha: alpha);

    if (frame.arms > 0) {
      for (final MapEntry(key: hand, value: shoulder)
          in openingShoulders.entries) {
        final blob = blobs[hand.index];
        canvas.drawLine(
          shoulder,
          blob.at,
          cream(blob.fill)
            ..strokeWidth = openingArmWidth * frame.arms
            ..strokeCap = StrokeCap.round,
        );
      }
    }
    for (var i = 0; i < openingLinks.length; i++) {
      if (frame.links[i] <= 0) continue;
      final (a, b) = openingLinks[i];
      final from = blobs[a];
      final to = blobs[b];
      final neck = gooBridge(
        from.at,
        from.radius,
        to.at,
        to.radius,
        stick: frame.links[i],
      );
      if (neck != null) {
        canvas.drawPath(neck, cream(math.min(from.fill, to.fill)));
      }
    }
    for (final blob in blobs) {
      canvas.drawCircle(blob.at, blob.radius, cream(blob.fill));
      if (blob.outline > 0) {
        canvas.drawCircle(
          blob.at,
          blob.radius,
          cream(blob.outline)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.3 / scale,
        );
      }
    }
  }

  /// The sketch's dashed guide lines, drawn on as [OpeningFrame.guides]
  /// grows.
  void _paintGuides(Canvas canvas, double scale, OpeningFrame frame) {
    final points = <double>[];
    for (final dashes in _guideDashes(scale)) {
      final shown = (dashes.length ~/ 2 * frame.guides).ceil() * 2;
      for (final point in dashes.take(shown)) {
        points
          ..add(point.dx)
          ..add(point.dy);
      }
    }
    canvas.drawRawPoints(
      ui.PointMode.lines,
      Float32List.fromList(points),
      Paint()
        ..color = _guide.withValues(alpha: 0.8 * frame.guidesFade)
        ..strokeWidth = 1 / scale,
    );
  }

  /// Each guide as dashes, start and end points in turn, in the order
  /// they're drawn on.
  List<List<Offset>> _guideDashes(double scale) {
    final cached = _dashes;
    if (cached != null && _dashScale == scale) return cached;
    final dash = 4 / scale;
    final step = 8 / scale;
    List<Offset> line(Offset a, Offset b) {
      final length = (b - a).distance;
      final along = (b - a) / length;
      return [
        for (var s = 0.0; s < length; s += step) ...[
          a + along * s,
          a + along * math.min(s + dash, length),
        ],
      ];
    }

    List<Offset> ring(Offset c, double r) => [
      // From the top, clockwise.
      for (var s = 0.0; s < 2 * math.pi * r; s += step) ...[
        c + Offset.fromDirection(-math.pi / 2 + s / r, r),
        c + Offset.fromDirection(-math.pi / 2 + (s + dash) / r, r),
      ],
    ];

    // As in a logo's construction drawing: a cross through the middle, a
    // ring round the outside and one round the middle.
    const c = openingCentre;
    _dashScale = scale;
    return _dashes = [
      line(c + const Offset(0, -122), c + const Offset(0, 122)),
      line(c + const Offset(-122, 0), c + const Offset(122, 0)),
      ring(c, OpeningLogo.ring + OpeningLogo.dot + 3),
      ring(c, OpeningLogo.inner + OpeningLogo.dot + 2),
    ];
  }

  /// "AURA", and "FIT AI" under it, rising in below the logo and Josh.
  void _paintName(Canvas canvas, Offset centre, double scale, double shown) {
    final rise = 16 * (1 - Curves.easeOutCubic.transform(shown));
    final top = centre.dy + 122 * scale + 12 + rise;
    final word = TextPainter(
      text: TextSpan(
        text: 'AURA',
        style: AuraType.display(
          46,
          color: _cream.withValues(alpha: shown),
        ).copyWith(letterSpacing: 4),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final line = TextPainter(
      text: TextSpan(
        text: 'FIT AI',
        style: TextStyle(
          fontFamily: 'DMSans',
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 6,
          color: AuraColors.accent.withValues(alpha: shown),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Letter spacing trails the last letter too, so half of it comes off.
    word.paint(canvas, Offset(centre.dx - (word.width - 4) / 2, top));
    line.paint(
      canvas,
      Offset(centre.dx - (line.width - 6) / 2, top + word.height + 6),
    );
    word.dispose();
    line.dispose();
  }

  /// The dot opening into a ring that grows past the screen's corners,
  /// showing the app inside it.
  void _paintReveal(Canvas canvas, Size size, Offset centre, double reveal) {
    final corner = size.center(Offset.zero).distance;
    final outer =
        openingDotRadius + Curves.easeInCubic.transform(reveal) * corner;
    final rim = openingDotRadius * (1 - reveal);
    final hole = Rect.fromCircle(
      center: centre,
      radius: math.max(0, outer - rim),
    );
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(Offset.zero & size)
        ..addOval(hole),
      Paint()..color = _ink,
    );
    if (rim > 0) {
      canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addOval(Rect.fromCircle(center: centre, radius: outer))
          ..addOval(hole),
        Paint()
          ..color = _cream.withValues(
            alpha: 1 - Curves.easeIn.transform(reveal),
          ),
      );
    }
  }

  @override
  bool shouldRepaint(OpeningPainter old) =>
      old.cut != cut || old.time != time || old.josh != josh;
}

double _part(double t, double from, double to) =>
    ((t - from) / (to - from)).clamp(0.0, 1.0);
