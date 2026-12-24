import 'dart:math' as math;

import 'package:aurafit/core/theme/aura_type.dart';
import 'package:flutter/material.dart';

// The motion the whole app shares. All of it stands still when the phone
// asks for less motion, and none of it repeats for ever, so screens settle.

/// The page's own curves: a quick settle, and a spring that goes a little
/// past and comes back.
abstract final class AuraCurves {
  static const out = Cubic(0.2, 0.8, 0.2, 1);
  static const spring = Cubic(0.3, 1.5, 0.5, 1);
}

/// Whether the phone asks for less motion.
bool motionOff(BuildContext context) =>
    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Gives under the finger and springs back, so a tap feels like a press. It
/// only listens, so taps still reach the button or card inside.
class Pressable extends StatefulWidget {
  const Pressable({super.key, required this.child, this.enabled = true});

  final Widget child;
  final bool enabled;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    if (motionOff(context)) return widget.child;
    return Listener(
      onPointerDown: widget.enabled ? (_) => _set(true) : null,
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: Duration(milliseconds: _down ? 70 : 300),
        curve: _down ? Curves.easeOut : AuraCurves.spring,
        child: widget.child,
      ),
    );
  }
}

/// Rises and fades into place the first time it's built. The [index]-th
/// item starts a [step] later than the one before, so a screen's cards
/// arrive one after another, and cards further down rise as they're
/// scrolled to.
class Entrance extends StatefulWidget {
  const Entrance({
    super.key,
    required this.index,
    required this.child,
    this.step = const Duration(milliseconds: 60),
    this.maxIndex = 6,
    this.rise = 24,
    this.grow = false,
  });

  final int index;
  final Widget child;
  final Duration step;

  /// Items past this one don't wait any longer.
  final int maxIndex;

  /// How far below its place it starts, in pixels.
  final double rise;

  /// Also grows from smaller, like a calendar day popping in.
  final bool grow;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance>
    with SingleTickerProviderStateMixin {
  static const _length = Duration(milliseconds: 420);

  late final Duration _wait =
      widget.step * widget.index.clamp(0, widget.maxIndex);
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: _wait + _length,
  );
  late final Animation<double> _t = CurvedAnimation(
    parent: _controller,
    curve: Interval(
      _wait.inMicroseconds / (_wait + _length).inMicroseconds,
      1,
      curve: Curves.easeOutCubic,
    ),
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (motionOff(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The same widgets once it's in: with them gone, everything inside would
    // be built afresh, and count up, fill and arrive a second time.
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) {
        final t = _t.value;
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, (1 - t) * widget.rise),
            child: widget.grow
                ? Transform.scale(scale: 0.7 + 0.3 * t, child: child)
                : child,
          ),
        );
      },
    );
  }
}

/// A number that counts to [value]: from zero the first time when
/// [fromZero], and from where it was whenever it changes.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.fromZero = true,
    this.maxLines,
    this.softWrap,
    this.builder,
  });

  final double value;
  final String Function(double value) format;
  final TextStyle? style;
  final bool fromZero;
  final int? maxLines;
  final bool? softWrap;

  /// Draws the number on show, when it takes more than plain text.
  final Widget Function(String words)? builder;

  @override
  Widget build(BuildContext context) {
    Widget text(double v) =>
        builder?.call(format(v)) ??
        Text(format(v), style: style, maxLines: maxLines, softWrap: softWrap);
    if (motionOff(context)) return text(value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: fromZero ? 0 : value, end: value),
      duration: const Duration(milliseconds: 750),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => text(v),
    );
  }
}

/// A [CountUp] in tall letters that end up as big as they fit in [width], but
/// no bigger than [max].
///
/// On the way it can have more digits than at the end: 1,093 goes to 899
/// through 1,069. So the letters go by the number on show, which is never
/// wider than [width], and spring into the room once a digit drops off.
class FitCountUp extends StatelessWidget {
  const FitCountUp({
    super.key,
    required this.value,
    required this.format,
    required this.width,
    required this.max,
    this.color,
  });

  final double value;
  final String Function(double value) format;
  final double width;
  final double max;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    double fit(String words, double max) =>
        AuraType.fit(words, AuraType.tall, width: width, max: max);
    Text number(String words, double size) => Text(
      words,
      style: AuraType.tall(size, color: color),
      // It's as big as it fits already.
      textScaler: TextScaler.noScaling,
      maxLines: 1,
      softWrap: false,
    );
    final end = format(value);
    final rest = fit(end, max);
    if (motionOff(context)) return number(end, rest);
    return CountUp(
      value: value,
      format: format,
      fromZero: false,
      builder: (words) {
        final widest = fit(words, double.infinity);
        return TweenAnimationBuilder<double>(
          // Down ahead of a digit that's coming, and up once one has gone.
          tween: Tween(end: math.min(widest, rest)),
          duration: const Duration(milliseconds: 420),
          curve: AuraCurves.spring,
          // The spring goes a little past its end, but not out of the room.
          builder: (context, size, _) => number(words, math.min(size, widest)),
        );
      },
    );
  }
}

/// A fraction from 0 to 1 that fills to [value], from empty the first time:
/// rings and bars. [child] is passed through, unbuilt again.
class FillUp extends StatelessWidget {
  const FillUp({
    super.key,
    required this.value,
    required this.builder,
    this.child,
  });

  final double value;
  final Widget Function(BuildContext context, double value, Widget? child)
  builder;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    if (motionOff(context)) return builder(context, value, child);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: builder,
      child: child,
    );
  }
}

/// A screen's cards with a [gap] between them, each rising in after the one
/// before.
List<Widget> staggered(List<Widget> children, {double gap = 12}) => [
  for (final (index, child) in children.indexed)
    Padding(
      padding: EdgeInsets.only(top: index == 0 ? 0 : gap),
      child: Entrance(index: index, child: child),
    ),
];
