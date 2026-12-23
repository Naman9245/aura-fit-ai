import 'dart:math' as math;

import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

// The opening's words and bangs. Each arrives the way Josh moves: fast, a
// little past where it's going, and back.

/// A value that goes through [stops], (when, what) from 0 to 1.
double through(double t, List<(double, double)> stops) {
  for (var i = 1; i < stops.length; i++) {
    final (at, value) = stops[i];
    if (t > at) continue;
    final (before, from) = stops[i - 1];
    return from + (value - from) * ((t - before) / (at - before));
  }
  return stops.last.$2;
}

/// Runs once from 0 to 1 as it appears, after [wait]. With [go] false it
/// waits at the start, already laid out, until it's true.
class Once extends StatefulWidget {
  const Once({
    super.key,
    required this.length,
    required this.builder,
    this.wait = Duration.zero,
    this.go = true,
    this.child,
  });

  final Duration length;
  final Duration wait;
  final bool go;
  final Widget Function(BuildContext context, double t, Widget? child) builder;
  final Widget? child;

  @override
  State<Once> createState() => _OnceState();
}

class _OnceState extends State<Once> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(
    vsync: this,
    duration: widget.wait + widget.length,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _start();
  }

  @override
  void didUpdateWidget(Once old) {
    super.didUpdateWidget(old);
    _start();
  }

  void _start() {
    if (_started || !widget.go) return;
    _started = true;
    motionOff(context) ? _t.value = 1 : _t.forward();
  }

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _t,
    builder: (context, child) {
      final all = _t.duration!.inMicroseconds;
      final now = _t.value * all - widget.wait.inMicroseconds;
      return widget.builder(
        context,
        (now / widget.length.inMicroseconds).clamp(0.0, 1.0),
        child,
      );
    },
    child: widget.child,
  );
}

/// Words that pop up one after another.
class PopWords extends StatelessWidget {
  const PopWords(
    this.text, {
    super.key,
    required this.style,
    this.gap = const Duration(milliseconds: 80),
    this.align = WrapAlignment.start,
    this.width,
  });

  final String text;
  final TextStyle style;
  final Duration gap;
  final WrapAlignment align;

  /// The widest a line may be.
  final double? width;

  /// [text] in lines no wider than [width].
  static List<List<String>> lines(String text, TextStyle style, double? width) {
    double measure(String words) {
      final painter = TextPainter(
        text: TextSpan(text: words, style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    final lines = <List<String>>[[]];
    for (final word in text.split(' ')) {
      final line = lines.last;
      if (width != null &&
          line.isNotEmpty &&
          measure([...line, word].join(' ')) > width) {
        lines.add([word]);
      } else {
        line.add(word);
      }
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    var n = 0;
    Widget word(String word, {required bool last}) {
      final wait = gap * n++;
      return Once(
        length: const Duration(milliseconds: 330),
        wait: wait,
        builder: (context, t, child) {
          final e = Curves.easeOut.transform(t);
          return Opacity(
            opacity: through(e, const [(0, 0), (0.5, 1), (1, 1)]),
            child: Transform(
              alignment: Alignment.center,
              transform:
                  Matrix4.translationValues(
                    0,
                    through(e, const [(0, 20), (0.5, -6), (0.76, 1), (1, 0)]),
                    0,
                  )..scaleByDouble(
                    through(e, const [
                      (0, 0.4), (0.5, 1.14), (0.76, 0.97), (1, 1), //
                    ]),
                    through(e, const [
                      (0, 0.4), (0.5, 1.14), (0.76, 0.97), (1, 1), //
                    ]),
                    1,
                    1,
                  ),
              child: child,
            ),
          );
        },
        child: Text(last ? word : '$word ', style: style),
      );
    }

    return Semantics(
      label: text,
      excludeSemantics: true,
      child: MediaQuery.withNoTextScaling(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: align == WrapAlignment.center
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            for (final line in lines(text, style, width))
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, w) in line.indexed)
                    word(w, last: i == line.length - 1),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// A big line that stretches up out of nothing.
class BigWords extends StatelessWidget {
  const BigWords(
    this.text, {
    super.key,
    required this.style,
    this.wait = Duration.zero,
    this.length = const Duration(milliseconds: 430),
  });

  final String text;
  final TextStyle style;
  final Duration wait;
  final Duration length;

  @override
  Widget build(BuildContext context) => Once(
    length: length,
    wait: wait,
    builder: (context, t, child) {
      final e = Curves.easeOut.transform(t);
      return Opacity(
        opacity: through(e, const [(0, 0), (0.5, 1), (1, 1)]),
        child: Transform(
          alignment: Alignment.center,
          transform:
              Matrix4.translationValues(
                0,
                through(e, const [(0, 46), (0.5, -6), (0.76, 0), (1, 0)]),
                0,
              )..scaleByDouble(
                through(e, const [
                  (0, 0.6), (0.5, 1.02), (0.76, 0.99), (1, 1), //
                ]),
                through(e, const [
                  (0, 0.15), (0.5, 1.10), (0.76, 0.96), (1, 1), //
                ]),
                1,
                1,
              ),
          child: child,
        ),
      );
    },
    child: Text(
      text,
      maxLines: 1,
      softWrap: false,
      textScaler: TextScaler.noScaling,
      style: style,
    ),
  );
}

/// Something that springs up from under where it goes, like a button.
class PopUp extends StatelessWidget {
  const PopUp({
    super.key,
    required this.child,
    this.wait = Duration.zero,
    this.from = 90,
    this.go = true,
  });

  final Widget child;
  final Duration wait;
  final double from;

  /// Held back, but laid out, until it's true.
  final bool go;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 420),
    wait: wait,
    go: go,
    builder: (context, t, child) {
      final e = Curves.easeOut.transform(t);
      return Opacity(
        opacity: (t * 6).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, through(e, [(0, from), (0.6, -10), (1, 0)])),
          child: Transform.scale(
            scale: through(e, const [(0, 0.8), (0.6, 1.03), (1, 1)]),
            child: child,
          ),
        ),
      );
    },
    child: child,
  );
}

/// Says that a tap takes [stage]'s scene on: a ring that opens like one, and
/// the words. It comes a moment after the scene has stopped, so whoever's
/// quick never sees it.
class TapHint extends StatelessWidget {
  const TapHint({super.key, required this.stage, required this.onTap});

  final Stage stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    label: 'Tap to continue',
    onTap: onTap,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: PopUp(
        wait: const Duration(milliseconds: 420),
        from: 24,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // On its own, so nothing round it is drawn again with it.
            RepaintBoundary(
              child: CustomPaint(
                size: const Size.square(26),
                painter: _RingPainter(stage),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                'Tap to continue',
                style: AuraType.body(
                  16,
                  weight: FontWeight.w600,
                  height: 1.25,
                  color: AuraColors.volt,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.stage) : super(repaint: stage);

  /// It goes by the scene's clock, so it rests when the scene does.
  final Stage stage;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    // A press, then the ring it leaves.
    final t = stage.play.waited / 1.5 % 1;
    final press = through(t, const [(0, 1), (0.12, 0.7), (0.3, 1), (1, 1)]);
    canvas.drawCircle(centre, 5 * press, Paint()..color = AuraColors.volt);
    final open = ((t - 0.12) / 0.6).clamp(0.0, 1.0);
    if (open <= 0 || open >= 1) return;
    canvas.drawCircle(
      centre,
      5 + 8 * Curves.easeOut.transform(open),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = AuraColors.volt.withValues(alpha: 1 - open),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.stage != stage;
}

/// What someone says in the opening: [text], in a cloud over [at].
@immutable
class CloudWords {
  const CloudWords(
    this.text, {
    required this.at,
    this.shaking = false,
    this.gap = const Duration(milliseconds: 85),
    this.seed = 1,
  });

  final String text;
  final Offset at;

  /// Said in a panic: the whole cloud shakes.
  final bool shaking;
  final Duration gap;
  final int seed;
}

/// Draws [words] in their cloud. When they're null, the last ones shrink
/// away.
class StoryCloud extends StatefulWidget {
  const StoryCloud({
    super.key,
    required this.words,
    required this.size,
    required this.unit,
    this.highest = 58,
  });

  final CloudWords? words;

  /// The screen's size, and how much bigger it is than the drawing.
  final Size size;
  final double unit;

  /// How near the top of the screen it may go.
  final double highest;

  @override
  State<StoryCloud> createState() => _StoryCloudState();
}

class _StoryCloudState extends State<StoryCloud> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 330),
  );
  late final AnimationController _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
  );
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 70),
  );
  CloudWords? _shown;

  @override
  void initState() {
    super.initState();
    _show(widget.words);
  }

  @override
  void didUpdateWidget(StoryCloud old) {
    super.didUpdateWidget(old);
    if (old.words == widget.words) return;
    if (widget.words == null) {
      _shake.stop();
      _out.forward(from: 0);
    } else {
      _show(widget.words);
    }
  }

  void _show(CloudWords? words) {
    _shown = words;
    if (words == null) return;
    _out.value = 0;
    _shake.stop();
    _in.forward(from: 0).whenComplete(() {
      if (mounted && words.shaking && widget.words == words) {
        _shake.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _in.dispose();
    _out.dispose();
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final words = _shown;
    if (words == null) return const SizedBox.shrink();
    final u = widget.unit;
    final style = AuraType.wide(21 * u, color: AuraColors.volt, height: 1.2);
    final lines = PopWords.lines(words.text, style, 226 * u);
    var widest = 0.0;
    for (final line in lines) {
      final painter = TextPainter(
        text: TextSpan(text: line.join(' '), style: style),
        textDirection: TextDirection.ltr,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final w = widest + 62 * u;
    final h = lines.length * 21 * u * 1.2 + 54 * u;
    final x = (words.at.dx - w / 2).clamp(12.0, widget.size.width - w - 12);
    final y = math.max(widget.highest, words.at.dy - h - 26 * u);
    final tail = (words.at.dx - x).clamp(30.0, w - 30);
    return Positioned(
      left: x,
      top: y,
      width: w,
      height: h,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: Listenable.merge([_in, _out, _shake]),
          builder: (context, child) {
            final e = Curves.easeOut.transform(_in.value);
            final gone = Curves.easeIn.transform(_out.value);
            final shaking = _shake.isAnimating;
            final s = _shake.value * 2 - 1;
            return Opacity(
              opacity:
                  through(e, const [(0, 0), (0.5, 1), (1, 1)]) * (1 - gone),
              child: Transform.scale(
                alignment: Alignment(tail / w * 2 - 1, 1 + 48 * u / h),
                scale:
                    through(e, const [
                      (0, 0.2), (0.5, 1.12), (0.76, 0.96), (1, 1), //
                    ]) *
                    (1 - 0.5 * gone),
                // The same widgets whether it shakes or not, or its words
                // would start again.
                child: Transform.translate(
                  offset: shaking ? Offset(3 * s, -1.5 * s) : Offset.zero,
                  child: Transform.rotate(
                    angle: shaking ? 1.6 * s * math.pi / 180 : 0,
                    child: child,
                  ),
                ),
              ),
            );
          },
          child: CustomPaint(
            painter: _CloudPainter(tail: tail, unit: u, seed: words.seed),
            child: Center(
              child: PopWords(
                words.text,
                key: ValueKey(words),
                style: style,
                width: 226 * u,
                gap: words.gap,
                align: WrapAlignment.center,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CloudPainter extends CustomPainter {
  const _CloudPainter({
    required this.tail,
    required this.unit,
    required this.seed,
  });

  final double tail;
  final double unit;
  final int seed;

  /// A ring of puffs around a rounded box.
  static Path puffs(double w, double h, int seed) {
    final n = math.max(9, ((w + h) / 40).round());
    final points = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a =
          -math.pi / 2 +
          (i + (((i * 7 + seed) % 5) - 2) * 0.09) / n * math.pi * 2;
      final c = math.cos(a);
      final s = math.sin(a);
      final k = math
          .pow(math.pow(c.abs(), 2.7) + math.pow(s.abs(), 2.7), -1 / 2.7)
          .toDouble();
      points.add(
        Offset(w / 2 + (w / 2 - 13) * c * k, h / 2 + (h / 2 - 12) * s * k),
      );
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i <= n; i++) {
      final a = points[i - 1];
      final b = points[i % n];
      final r = (b - a).distance * (0.535 + (i * 5 + seed) % 3 * 0.02);
      path.arcToPoint(b, radius: Radius.circular(r));
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cloud = puffs(size.width, size.height, seed)
      ..addOval(
        Rect.fromCircle(
          center: Offset(
            tail + (size.width / 2 - tail) * 0.22,
            size.height + 6 * unit,
          ),
          radius: 8 * unit,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: Offset(tail, size.height + 21 * unit),
          radius: 4.6 * unit,
        ),
      );
    canvas
      ..drawPath(
        cloud.shift(const Offset(0, 10)),
        Paint()
          ..color = const Color(0x1A0628FD)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
      )
      ..drawPath(cloud, Paint()..color = AuraColors.white);
  }

  @override
  bool shouldRepaint(_CloudPainter old) =>
      old.tail != tail || old.unit != unit || old.seed != seed;
}

/// Pale rays bursting out from the middle as he flies at you.
class Rays extends StatelessWidget {
  const Rays({super.key, required this.unit});

  final double unit;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 750),
    builder: (context, t, _) =>
        CustomPaint(size: Size.infinite, painter: _RaysPainter(t, unit)),
  );
}

class _RaysPainter extends CustomPainter {
  const _RaysPainter(this.t, this.unit);

  final double t;
  final double unit;

  @override
  void paint(Canvas canvas, Size size) {
    final far = size.longestSide * 1.5;
    final scale = 0.5 + 0.65 * t;
    canvas
      ..save()
      ..translate(size.width / 2, size.height * 0.47)
      ..rotate((-22 + 28 * t + 6) * math.pi / 180);
    final ray = Paint()..color = AuraColors.mist;
    const step = math.pi / 7;
    for (var i = 0; i < 14; i++) {
      final a = i * step;
      final near = 150 * unit * scale;
      canvas.drawPath(
        Path()
          ..moveTo(math.cos(a) * near, math.sin(a) * near)
          ..lineTo(math.cos(a) * far, math.sin(a) * far)
          ..lineTo(math.cos(a + step / 2) * far, math.sin(a + step / 2) * far)
          ..lineTo(math.cos(a + step / 2) * near, math.sin(a + step / 2) * near)
          ..close(),
        ray,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t || old.unit != unit;
}

/// The glass, cracked where he hit it, with a few stars. It mends once he's
/// [off] it.
class Crack extends StatelessWidget {
  const Crack({super.key, required this.off});

  final bool off;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 170),
    builder: (context, t, _) => TweenAnimationBuilder<double>(
      tween: Tween(end: off ? 0 : 1),
      duration: motionOff(context)
          ? Duration.zero
          : const Duration(milliseconds: 520),
      builder: (context, seen, _) =>
          CustomPaint(size: Size.infinite, painter: _CrackPainter(t, seen)),
    ),
  );
}

class _CrackPainter extends CustomPainter {
  const _CrackPainter(this.t, this.seen);

  /// How far it has spread.
  final double t;
  final double seen;

  static Path? _lines;
  static Path? _stars;

  static void _make() {
    var seed = 7;
    double next() => (seed = (seed * 16807) % 2147483647) / 2147483647;
    final rays = <List<Offset>>[];
    for (var i = 0; i < 12; i++) {
      var a = (i + next() * 0.7) / 12 * 2 * math.pi;
      var r = 58 + next() * 24;
      final points = [Offset.fromDirection(a, r)];
      for (var j = 0; j < 4; j++) {
        r += 32 + next() * 40;
        a += (next() - 0.5) * 0.22;
        points.add(Offset.fromDirection(a, r));
      }
      rays.add(points);
    }
    final lines = Path();
    for (final ray in rays) {
      lines.addPolygon(ray, false);
    }
    for (final k in [2, 3]) {
      for (var i = 0; i < 12; i++) {
        if (next() < 0.62) {
          lines.addPolygon([rays[i][k], rays[(i + 1) % 12][k]], false);
        }
      }
    }
    final stars = Path();
    for (final (x, y, r) in const [
      (-150.0, -176.0, 17.0),
      (146.0, -196.0, 21.0),
      (184.0, -72.0, 12.0),
      (-190.0, -58.0, 13.0),
      (96.0, -232.0, 10.0),
      (-78.0, -238.0, 12.0),
    ]) {
      stars.addPolygon([
        for (var i = 0; i < 10; i++)
          Offset(x, y) +
              Offset.fromDirection(
                -math.pi / 2 + i * math.pi / 5,
                i.isOdd ? r * 0.46 : r,
              ),
      ], true);
    }
    _lines = lines;
    _stars = stars;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (_lines == null) _make();
    if (t <= 0 || seen <= 0) return;
    final scale =
        size.width *
        1.5 /
        600 *
        through(t, const [(0, 0.35), (0.45, 1.06), (1, 1)]);
    canvas
      ..save()
      ..translate(size.width / 2, size.height * 0.46)
      ..scale(scale)
      ..drawPath(
        _lines!,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..strokeJoin = StrokeJoin.round
          ..color = AuraColors.onVolt.withValues(alpha: seen),
      )
      ..drawPath(
        _stars!,
        Paint()..color = AuraColors.volt.withValues(alpha: seen),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_CrackPainter old) => old.t != t || old.seen != seen;
}

/// SMACK!
class Smack extends StatelessWidget {
  const Smack({super.key, required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 400),
    builder: (context, t, child) {
      final e = Curves.easeOut.transform(t);
      return Transform.rotate(
        angle:
            through(e, const [(0, -15), (0.4, -4), (0.7, -5.6), (1, -5)]) *
            math.pi /
            180,
        child: Transform.scale(
          scale: through(e, const [
            (0, 0.1), (0.4, 1.17), (0.7, 0.96), (1, 1), //
          ]),
          child: child,
        ),
      );
    },
    child: Text(
      'SMACK!',
      textScaler: TextScaler.noScaling,
      style: AuraType.wide(
        AuraType.fit('SMACK!', AuraType.wide, width: width, max: 96),
        color: AuraColors.volt,
      ),
    ),
  );
}

/// One good thing about getting fit, sliding in from the side.
class Perk extends StatelessWidget {
  const Perk({super.key, required this.icon, required this.words});

  final AuraIcons icon;
  final String words;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 420),
    builder: (context, t, child) {
      final e = AuraCurves.spring.transform(t);
      return Opacity(
        opacity: (t * 3).clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(-60 * (1 - e), 0),
          child: Transform.scale(scale: 0.6 + 0.4 * e, child: child),
        ),
      );
    },
    child: DecoratedBox(
      decoration: const ShapeDecoration(
        color: AuraColors.white,
        shape: StadiumBorder(),
        shadows: AuraShadows.lift,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 13, 17, 13),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AuraIcon(icon, size: 20),
            const SizedBox(width: 8),
            Text(
              words,
              textScaler: TextScaler.noScaling,
              style: AuraType.wide(15, color: AuraColors.ink, height: 1.2),
            ),
          ],
        ),
      ),
    ),
  );
}
