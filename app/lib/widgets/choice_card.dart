import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

/// One answer to pick from a list, like a radio button the size of a card.
/// The one picked turns solid blue and its tick draws itself, so it doesn't
/// rely on colour alone.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
    this.dimmed = false,
  });

  final String title;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onTap;

  /// Another answer has just been picked.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    const quick = Duration(milliseconds: 160);
    final still = motionOff(context);
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: AnimatedOpacity(
        duration: still ? Duration.zero : const Duration(milliseconds: 250),
        opacity: dimmed && !selected ? 0.55 : 1,
        child: Pressable(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: AnimatedContainer(
              duration: still ? Duration.zero : quick,
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.fromLTRB(18, 9, 14, 9),
              decoration: BoxDecoration(
                color: selected ? AuraColors.volt : AuraColors.ice,
                borderRadius: const BorderRadius.all(Radius.circular(26)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: AuraType.body(
                            16,
                            weight: FontWeight.w600,
                            height: 1.3,
                            color: selected ? AuraColors.white : AuraColors.ink,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: AuraType.body(
                              14,
                              height: 1.3,
                              color: selected
                                  ? AuraColors.onVolt
                                  : AuraColors.soft,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  TickDot(on: selected),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A round tick that draws itself when it's on.
class TickDot extends StatelessWidget {
  const TickDot({super.key, required this.on, this.size = 28});

  final bool on;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: on ? 1 : 0),
    duration: motionOff(context)
        ? Duration.zero
        : Duration(milliseconds: on ? 330 : 120),
    curve: AuraCurves.out,
    builder: (context, t, _) =>
        CustomPaint(size: Size.square(size), painter: _DotPainter(t)),
  );
}

class _DotPainter extends CustomPainter {
  const _DotPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.width / 2;
    if (t < 1) {
      canvas.drawCircle(
        centre,
        r - 1,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = Color.lerp(const Color(0xFF8E97C6), AuraColors.white, t)!,
      );
    }
    if (t <= 0) return;
    canvas.drawCircle(
      centre,
      r,
      Paint()..color = AuraColors.white.withValues(alpha: t.clamp(0, 1)),
    );
    final k = size.width / 28;
    final tick = Path()
      ..moveTo(8.7 * k, 14.4 * k)
      ..lineTo(12.5 * k, 18.1 * k)
      ..lineTo(19.3 * k, 10.6 * k);
    final line = tick.computeMetrics().first;
    canvas.drawPath(
      line.extractPath(0, line.length * ((t - 0.15) / 0.85).clamp(0.0, 1.0)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6 * k
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AuraColors.volt,
    );
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.t != t;
}
