import 'dart:async';
import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

// The app arrives like a shutter: Josh or Jeet jumps up, grabs its bottom
// edge and hauls it down over whatever was on the screen. The opening ends
// with it, and so does every start of the app.

/// A tap in the hand, for the moments something hits.
void thump({bool heavy = false}) =>
    (heavy ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact())
        .ignore();

/// A full-screen stage whose last act is pulling the app down.
abstract class ShutterStage extends Stage {
  ShutterStage({super.random});

  /// The app's bottom edge, in pixels from the top of the screen.
  final Spring bar = Spring(_away, 16, 0.6);

  /// Far enough up that not even the app's shadow shows.
  static const _away = -80.0;

  /// He's pulling, and then the app is down.
  bool pulling = false;
  bool landed = false;

  /// He has hold of the bar, so it moves with him.
  bool _held = false;

  @override
  bool get mustRun => true;

  @override
  bool get quiet => super.quiet && !pulling;

  double get w => size.width;
  double get h => size.height;

  /// These scenes were drawn 390 by 660: how much bigger this screen is.
  double get u => math.min(w / 390, h / 660);

  @override
  Rect get area => Offset.zero & size;

  double _shakeFor = 0;
  double _shakeBy = 0;

  /// Knocks the whole screen.
  void shake([double by = 1]) {
    _shakeFor = 0.34;
    _shakeBy = by;
  }

  /// How far off its place the screen is, from a knock.
  Offset get shaken {
    if (_shakeFor <= 0) return Offset.zero;
    const path = [
      Offset.zero, Offset(-10, 6), Offset(9, -7), Offset(-5, 4), //
      Offset(3, -2), Offset.zero,
    ];
    final t = (1 - _shakeFor / 0.34) * (path.length - 1);
    final i = t.floor().clamp(0, path.length - 2);
    return Offset.lerp(path[i], path[i + 1], t - i)! * _shakeBy;
  }

  @override
  void everyStep(double h) {
    super.everyStep(h);
    if (pulling && !_held) bar.step(h);
    if (_shakeFor > 0) _shakeFor -= h;
  }

  /// Called as he leaves the floor, on his way up to the bar.
  void leftTheFloor() {}

  /// Jumps up, grabs the app's bottom edge and hauls it down, hand over
  /// hand: a peek, a [heaves] or two, and one long pull. He hangs from it
  /// all the way, so his hands never leave the bar.
  Scene haul(Buddy c, {int heaves = 2}) sync* {
    // From his feet to the bar: hanging, pulled up to it, and stretched.
    final (hang, tuck, stretch) = c.josh
        ? (1.46, 1.20, 1.55)
        : (1.86, 1.52, 1.92);
    final apart = c.josh ? 0.27 : 0.20;
    double barAt() {
      final v = lens;
      return (v.oy - bar.x) / v.ppm;
    }

    bar.set(_away);
    _held = false;
    pulling = true;
    c
      ..steps(null)
      ..follow = 0
      ..look(0, 1)
      ..face(0, 0.035)
      ..mouth(Mouth.oh);
    // It peeks in just low enough for a good jump to reach it.
    final hurry = heaves == 0;
    final at = lens;
    final peek = math.max(40.0, at.oy - (hang + 0.8) * at.ppm);
    bar.to(peek, 17, 0.45);
    yield hurry ? 0.13 : 0.22;
    c
      ..mouth(Mouth.grin)
      ..brows(1, 0.25, 0.092)
      ..crouch(0.62, 30)
      ..arms(Arms.back, w: 26);
    yield hurry ? 0.12 : 0.17;

    leftTheFloor();
    c
      ..arms(Arms.high, w: 26, z: 0.5)
      ..jump(math.max(0.3, barAt() - hang + 0.20));
    yield () => c.fall < 1.2 || c.sp.y.x + hang > barAt();

    // Got it: from here he hangs from the bar, wherever it goes, on arms
    // that stretch and pull him up like springs.
    final arms = Spring(barAt() - c.sp.y.x, 17, 0.36)..t = hang;
    c
      ..air = false
      ..fall = 0
      ..floor = -9;
    _held = true;
    play.go(() sync* {
      for (;;) {
        // The bar first: his hands go where it is now, not where it was.
        bar.step(1 / 240);
        arms.step(1 / 240);
        c.sp.y.set(barAt() - arms.x);
        yield 1 / 240;
      }
    }(), idle: true);
    for (final (i, hand) in c.hands.indexed) {
      c.arm(
        i,
        V3.zero,
        aim: (_) => V3(c.sp.x.x + hand.s * apart, barAt() - 0.035, 0.10),
        world: true,
        w: 60,
        z: 0.8,
        elbow: V3(hand.s, -0.2, 0.1),
        point: V3.up,
        pointWorld: true,
        thumb: V3(-hand.s, 0.1, 0.3),
      );
    }
    yield 0.05;
    for (final hand in c.hands) {
      hand
        ..stick = true
        ..long = 1.25;
    }
    for (final foot in c.feet) {
      foot
        ..planted = false
        ..at = V3(foot.s * c.shape.footX * 1.08, -0.02, 0.04)
        ..w = 16
        ..z = 0.3
        ..pitch.t = -46;
    }
    bar.v += 420;
    shake(0.3);
    thump();
    c
      ..eyes(Eyes.squeeze)
      ..mouth(Mouth.grit);
    c.sp.tilt.v += 90;
    yield hurry ? 0.08 : 0.26;

    void knees(double out, double y, double z) {
      for (final (i, foot) in c.feet.indexed) {
        foot.at = V3(
          foot.s * c.shape.footX * out,
          y + (y > 0 ? 0.05 * i : 0),
          z,
        );
      }
    }

    for (var i = 1; i <= heaves; i++) {
      final side = i.isOdd ? 1.0 : -1.0;
      arms.t = tuck;
      c.hold = 0.93;
      knees(1.33, 0.16, 0.14);
      yield 0.13;
      arms.t = stretch;
      c.hold = 1.05;
      knees(1, -0.06, -0.02);
      c.sp.tilt.v += 150 * side;
      bar.to(lerp(peek, h, i * 0.55 / heaves), 15, 0.62);
      fx.sweat(-0.2 * side, barAt() - 0.5, -side);
      shake(0.35);
      thump();
      yield 0.27;
    }
    arms.t = tuck;
    c.hold = 0.9;
    knees(1.33, 0.16, 0.14);
    yield 0.12;
    arms.t = stretch;
    knees(1, -0.06, -0.02);
    c
      ..hold = 1.08
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy);
    bar.to(h + 6, 14.5, 1);
    yield () => bar.x > h - 3;
    c.visible = false;
    pulling = false;
    landed = true;
    shake();
    thump(heavy: true);
  }
}

/// The app coming down over the screen.
@immutable
class Shutter {
  const Shutter({required this.stage, required this.play, this.behind});

  /// Who pulls it.
  final ShutterStage stage;

  /// Starts [stage]'s scene, once it's on the screen; the scene ends with
  /// [ShutterStage.haul]. Null when it's already playing.
  final VoidCallback? play;

  /// What's on the screen until the app covers it: white if null.
  final Widget? behind;
}

final shutterProvider = NotifierProvider<ShutterControl, Shutter?>(
  ShutterControl.new,
);

class ShutterControl extends Notifier<Shutter?> {
  @override
  Shutter? build() => null;

  void pull(Shutter shutter) => state = shutter;

  /// The app is where it belongs, or someone's in a hurry.
  void done() => state = null;
}

/// Asks a playing opening to get out of the way: the home-screen widget
/// opened the app to do something.
final openingSkipProvider = NotifierProvider<OpeningSkip, int>(OpeningSkip.new);

class OpeningSkip extends Notifier<int> {
  @override
  int build() => 0;

  void now() => state++;
}

/// Wraps the whole app and brings it down whenever there's a [Shutter].
///
/// The app builds above the screen's top edge meanwhile, so it's complete
/// by the time it shows, and the opening adds no wait. A tap skips it, and
/// with the phone set to remove animations it doesn't play.
class ShutterHost extends ConsumerStatefulWidget {
  const ShutterHost({super.key, required this.child, this.first});

  /// The app.
  final Widget child;

  /// How the app arrives as it starts. Null: it's just there.
  final Shutter? first;

  @override
  ConsumerState<ShutterHost> createState() => _ShutterHostState();
}

class _ShutterHostState extends ConsumerState<ShutterHost>
    with SingleTickerProviderStateMixin {
  Shutter? _shutter;
  bool _down = false;

  /// The bounce as it lands, and the slats fading.
  late final AnimationController _land = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
  );

  @override
  void initState() {
    super.initState();
    ref
      ..listenManual(shutterProvider, (_, next) => _take(next))
      ..listenManual(openingSkipProvider, (_, _) => _skip());
    final first = widget.first;
    if (first != null) _start(first);
  }

  void _take(Shutter? next) {
    if (next == null || !mounted) return;
    setState(() => _start(next));
  }

  void _start(Shutter shutter) {
    if (_shutter != null) _clean();
    _shutter = shutter;
    _down = false;
    _land.value = 0;
    // Whoever's on the app's own screens waits until it's down.
    StageHand.leave();
    shutter.stage.addListener(_watch);
    final play = shutter.play;
    if (play != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _shutter == shutter) play();
      });
    }
  }

  void _watch() {
    if (_down || !(_shutter?.stage.landed ?? false)) return;
    setState(() => _down = true);
    unawaited(_land.forward(from: 0).then((_) => _finish()));
  }

  void _skip() {
    final shutter = _shutter;
    if (shutter == null || _down) return;
    shutter.stage.play.stop();
    setState(() => _down = true);
    unawaited(_land.forward(from: 0.62).then((_) => _finish()));
  }

  void _finish() {
    if (!mounted || _shutter == null) return;
    setState(_clean);
    ref.read(shutterProvider.notifier).done();
  }

  void _clean() {
    final shutter = _shutter;
    if (shutter == null) return;
    _shutter = null;
    shutter.stage.removeListener(_watch);
    StageHand.comeBack();
    // Its view is still on the screen until the next frame.
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => shutter.stage.dispose(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_shutter != null && _shutter == widget.first && motionOff(context)) {
      _clean();
    }
  }

  @override
  void dispose() {
    if (_shutter case final shutter?) {
      shutter.stage
        ..removeListener(_watch)
        ..dispose();
      StageHand.comeBack();
    }
    _land.dispose();
    super.dispose();
  }

  // As it lands it bounces twice.
  double _bounce(double t) {
    const stops = [0.0, -20.0, 0.0, -6.0, 0.0];
    final at = (t / 0.77).clamp(0.0, 1.0) * (stops.length - 1);
    final i = at.floor().clamp(0, stops.length - 2);
    final part = at - i;
    final eased = i.isEven
        ? Curves.easeOut.transform(part)
        : Curves.easeIn.transform(part);
    return stops[i] + (stops[i + 1] - stops[i]) * eased;
  }

  @override
  Widget build(BuildContext context) {
    final shutter = _shutter;
    final height = MediaQuery.sizeOf(context).height;
    final playing = shutter != null && !motionOff(context);
    // The app keeps its place in the tree, so it's never built again.
    return Stack(
      fit: StackFit.expand,
      children: [
        if (playing)
          Positioned.fill(
            key: const ValueKey('behind'),
            child: ExcludeSemantics(
              child: Material(
                color: AuraColors.white,
                child: _down ? null : shutter.behind,
              ),
            ),
          ),
        AnimatedBuilder(
          key: const ValueKey('app'),
          animation: playing
              ? Listenable.merge([shutter.stage, _land])
              : kAlwaysCompleteAnimation,
          builder: (context, child) => Transform.translate(
            offset: !playing
                ? Offset.zero
                : _down
                ? Offset(0, _bounce(_land.value))
                : Offset(0, shutter.stage.bar.x - height),
            child: child,
          ),
          child: IgnorePointer(
            ignoring: playing,
            child: ExcludeSemantics(
              excluding: playing,
              child: Stack(
                fit: StackFit.expand,
                clipBehavior: Clip.none,
                children: [
                  if (playing) const _Shade(),
                  KeyedSubtree(
                    key: const ValueKey('page'),
                    child: RepaintBoundary(child: widget.child),
                  ),
                  if (playing)
                    FadeTransition(
                      opacity: ReverseAnimation(_land),
                      child: const _Slats(),
                    ),
                ],
              ),
            ),
          ),
        ),
        if (playing && !_down) ...[
          Positioned.fill(
            key: const ValueKey('stage'),
            child: IgnorePointer(child: StageView(stage: shutter.stage)),
          ),
          Positioned.fill(
            key: const ValueKey('skip'),
            child: Semantics(
              container: true,
              label: 'AURA FIT AI is opening',
              onTapHint: 'skip',
              onTap: _skip,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _skip,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The blue light under the app as it comes down.
class _Shade extends StatelessWidget {
  const _Shade();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
    decoration: BoxDecoration(
      color: AuraColors.white,
      boxShadow: [
        BoxShadow(
          color: Color(0x380628FD),
          offset: Offset(0, 16),
          blurRadius: 44,
        ),
      ],
    ),
  );
}

/// The shutter's slats over the app, and the bar he pulls it by.
class _Slats extends StatelessWidget {
  const _Slats();

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _SlatsPainter());
}

class _SlatsPainter extends CustomPainter {
  const _SlatsPainter();

  static const _slat = 36.0;

  @override
  void paint(Canvas canvas, Size size) {
    final shade = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0x000628FD), Color(0x0A0628FD), //
          Color(0x2B0628FD), Color(0x2B0628FD),
          Color(0xE6FFFFFF), Color(0xE6FFFFFF),
        ],
        stops: [0, 33 / _slat, 33 / _slat, 34 / _slat, 34 / _slat, 1],
        tileMode: TileMode.repeated,
      ).createShader(const Rect.fromLTWH(0, 0, 1, _slat));
    canvas
      ..drawRect(Offset.zero & size, shade)
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(size.width / 2, size.height),
            width: 140,
            height: 16,
          ),
          const Radius.circular(8),
        ),
        Paint()..color = AuraColors.volt,
      );
  }

  @override
  bool shouldRepaint(_SlatsPainter old) => false;
}
