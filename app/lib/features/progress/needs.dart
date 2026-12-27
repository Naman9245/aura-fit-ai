import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/services/streak.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

extension StreakNeedLook on StreakNeed {
  AuraIcons get icon => switch (this) {
    StreakNeed.water => AuraIcons.drop,
    StreakNeed.steps => AuraIcons.shoe,
    StreakNeed.weight => AuraIcons.scale,
  };
}

/// What a day needs to count for the streak, side by side: water, steps and
/// weight. What's in has a tick; what's left is a key that logs it.
class NeedsRow extends StatelessWidget {
  const NeedsRow({super.key, required this.has, this.onTap});

  final Set<StreakNeed> has;

  /// Opens one of them. Null when they only say how a day went.
  final ValueChanged<StreakNeed>? onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final need in StreakNeed.values) ...[
        if (need.index > 0) const SizedBox(width: 8),
        Expanded(
          child: _Need(
            need,
            on: has.contains(need),
            onTap: onTap == null ? null : () => onTap!(need),
          ),
        ),
      ],
    ],
  );
}

class _Need extends StatelessWidget {
  const _Need(this.need, {required this.on, required this.onTap});

  final StreakNeed need;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final still = motionOff(context);
    // Only what's left to do looks like something to press.
    final isKey = !on && onTap != null;
    final inside = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 11),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The tick springs in where the icon was.
            AnimatedSwitcher(
              duration: still
                  ? Duration.zero
                  : const Duration(milliseconds: 420),
              reverseDuration: Duration.zero,
              switchInCurve: AuraCurves.spring,
              transitionBuilder: (child, t) =>
                  ScaleTransition(scale: t, child: child),
              child: SizedBox.square(
                key: ValueKey((on, isKey)),
                dimension: 22,
                child: isKey ? AuraIcon(need.icon, size: 22) : _Tick(on: on),
              ),
            ),
            const SizedBox(width: 7),
            Text(
              need.label,
              style: AuraType.body(
                15.5,
                weight: FontWeight.w600,
                height: 1.3,
                color: isKey
                    ? AuraColors.volt
                    : on
                    ? AuraColors.ink
                    : AuraColors.soft,
              ),
            ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      button: onTap != null,
      label: '${need.label}, ${on ? 'logged' : 'not logged'}',
      onTap: onTap,
      excludeSemantics: true,
      child: Pressable(
        enabled: onTap != null,
        child: Material(
          color: isKey ? AuraColors.white : Colors.transparent,
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: onTap == null
              ? inside
              : InkWell(
                  onTap: onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Center(child: inside),
                  ),
                ),
        ),
      ),
    );
  }
}

/// In, or not: a blue disc with a tick, or an empty ring.
class _Tick extends StatelessWidget {
  const _Tick({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: on ? AuraColors.volt : null,
      border: on ? null : Border.all(color: AuraColors.hint, width: 2),
    ),
    child: on
        ? const Center(
            child: AuraIcon(AuraIcons.check, size: 14, color: AuraColors.white),
          )
        : null,
  );
}
