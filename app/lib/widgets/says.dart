import 'dart:math' as math;

import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

/// A speech bubble with its tail towards whoever says it. It pops out of
/// the tail when it's new.
class SaysBubble extends StatelessWidget {
  const SaysBubble(
    this.text, {
    super.key,
    this.tailOnRight = false,
    this.color = AuraColors.ice,
    this.widest = double.infinity,
  });

  final String text;
  final bool tailOnRight;
  final Color color;

  /// The room there is. Its letters shrink a little rather than break a
  /// word in two.
  final double widest;

  static const _size = 14.5;
  static const _sides = 26.0;

  /// How tall a bubble saying [text] is, in [room].
  static double heightFor(BuildContext context, String text, double room) {
    final scaler = _scalerOf(context);
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AuraType.wide(
          SaysBubble(text, widest: room)._fits(scaler),
          height: 1.25,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout(maxWidth: room - _sides);
    final height = painter.height + 23;
    painter.dispose();
    return height;
  }

  static TextScaler _scalerOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);

  double _fits(TextScaler scaler) {
    if (widest.isInfinite) return _size;
    var longest = 0.0;
    for (final word in text.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: AuraType.wide(_size)),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      if (painter.width > longest) longest = painter.width;
      painter.dispose();
    }
    final room = widest - _sides - 1;
    return longest <= room ? _size : (_size * room / longest).clamp(9.0, _size);
  }

  @override
  Widget build(BuildContext context) {
    final scaler = _scalerOf(context);
    final bubble = CustomPaint(
      painter: _BubblePainter(color, tailOnRight: tailOnRight),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 11, 13, 12),
        child: Text(
          text,
          textScaler: scaler,
          style: AuraType.wide(
            _fits(scaler),
            height: 1.25,
            color: AuraColors.ink,
          ),
        ),
      ),
    );
    if (motionOff(context)) return bubble;
    return TweenAnimationBuilder<double>(
      key: ValueKey(text),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, t, child) => Opacity(
        opacity: (t * 3).clamp(0.0, 1.0),
        child: Transform.scale(
          scale: 0.3 + 0.7 * AuraCurves.spring.transform(t),
          alignment: Alignment(tailOnRight ? 1 : -1, 0.2),
          child: child,
        ),
      ),
      child: bubble,
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.color, {required this.tailOnRight});

  final Color color;
  final bool tailOnRight;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        Radius.circular(size.height < 44 ? size.height / 2 : 20),
      ),
      paint,
    );
    // The tail sits a little under the first line.
    final top = (size.height * 0.5 - 6).clamp(8.0, 24.0);
    final tail = Path()
      ..moveTo(16, 0)
      ..cubicTo(14, 7, 8, 12, 0, 14)
      ..cubicTo(7, 15, 13, 18, 16, 22)
      ..close();
    canvas.save();
    if (tailOnRight) {
      canvas
        ..translate(size.width + 13, top)
        ..scale(-1, 1);
    } else {
      canvas.translate(-13, top);
    }
    canvas
      ..drawPath(tail, paint)
      ..restore();
  }

  @override
  bool shouldRepaint(_BubblePainter old) =>
      old.color != color || old.tailOnRight != tailOnRight;
}

/// Puts a bubble beside someone standing [x] pixels along, on whichever
/// side has room. [reach] is how far his side is from his middle, and
/// [bottom] how far up the bubble's foot sits.
class SaysBeside extends StatelessWidget {
  const SaysBeside({
    super.key,
    required this.text,
    required this.x,
    required this.reach,
    required this.bottom,
    required this.width,
    this.maxWidth = 138,
    this.spare = 12,
    this.color = AuraColors.ice,
    this.onLeft,
    this.highest,
  });

  final String text;
  final double x;
  final double reach;
  final double bottom;
  final double width;
  final double maxWidth;

  /// How far past the box's edge it may go.
  final double spare;
  final Color color;

  /// Which side it goes on, when it matters.
  final bool? onLeft;

  /// The most room over the box's foot it may take up, so it keeps clear of
  /// what's at the top.
  final double? highest;

  @override
  Widget build(BuildContext context) {
    final onLeft =
        this.onLeft ?? (x + reach + 92 > width + spare && x > width * 0.4);
    final room = ((onLeft ? x : width - x) - reach + spare)
        .clamp(60.0, maxWidth)
        .toDouble();
    final highest = this.highest;
    final foot = highest == null
        ? bottom
        : math.min(bottom, highest - SaysBubble.heightFor(context, text, room));
    return Positioned(
      bottom: foot,
      left: onLeft ? null : x + reach,
      right: onLeft ? width - x + reach : null,
      child: IgnorePointer(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: room),
          child: SaysBubble(
            text,
            tailOnRight: onLeft,
            color: color,
            widest: room,
          ),
        ),
      ),
    );
  }
}
