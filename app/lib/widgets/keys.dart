import 'dart:math' as math;

import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// What a button looks like: [volt] for a screen's main action, [ice] for
/// the next one, [white] on a blue or ice card, and [link] with no pill.
enum KeyTone {
  volt(AuraColors.volt, AuraColors.white),
  ice(AuraColors.ice, AuraColors.ink),
  white(AuraColors.white, AuraColors.volt),
  ink(AuraColors.ink, AuraColors.white),
  link(Colors.transparent, AuraColors.volt);

  const KeyTone(this.background, this.foreground);

  final Color background;
  final Color foreground;
}

/// The app's button: a round pill that gives when pressed. As wide as it
/// can be, unless it's [small] or told not to [fill].
class AuraKey extends StatelessWidget {
  const AuraKey(
    this.label, {
    super.key,
    required this.onPressed,
    this.icon,
    this.tone = KeyTone.volt,
    this.small = false,
    bool? fill,
  }) : fill = fill ?? !small;

  final String label;
  final VoidCallback? onPressed;
  final AuraIcons? icon;
  final KeyTone tone;
  final bool small;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final height = small ? 44.0 : 56.0;
    final icon = this.icon;
    return Pressable(
      enabled: onPressed != null,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: tone.background,
          foregroundColor: tone.foreground,
          disabledBackgroundColor: tone == KeyTone.link
              ? Colors.transparent
              : AuraColors.mist,
          minimumSize: fill ? Size.fromHeight(height) : Size(48, height),
          padding: EdgeInsets.symmetric(horizontal: small ? 16 : 24),
          tapTargetSize: MaterialTapTargetSize.padded,
          textStyle: small
              ? AuraType.body(14.5, weight: FontWeight.w600, height: 1.25)
              : null,
        ),
        onPressed: onPressed,
        child: icon == null
            ? Text(label, textAlign: TextAlign.center)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Builder(
                    builder: (context) => AuraIcon(
                      icon,
                      size: small ? 18 : 22,
                      color: DefaultTextStyle.of(context).style.color,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(child: Text(label, textAlign: TextAlign.center)),
                ],
              ),
      ),
    );
  }
}

/// A round button with just an icon. [label] is what a screen reader says.
class RoundKey extends StatelessWidget {
  const RoundKey(
    this.icon, {
    super.key,
    required this.label,
    required this.onPressed,
    this.tone = KeyTone.ice,
    this.on = false,
    this.size = 44,
    this.iconSize = 24,
  });

  final AuraIcons icon;
  final String label;
  final VoidCallback? onPressed;
  final KeyTone tone;

  /// Picked or done: solid blue.
  final bool on;
  final double size;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final tone = on ? KeyTone.volt : this.tone;
    final foreground = tone == KeyTone.ice ? AuraColors.volt : tone.foreground;
    return Pressable(
      enabled: onPressed != null,
      child: IconButton(
        tooltip: label,
        isSelected: on ? true : null,
        style: IconButton.styleFrom(
          backgroundColor: tone.background,
          foregroundColor: foreground,
          disabledForegroundColor: AuraColors.hint,
          fixedSize: Size.square(size),
          minimumSize: Size.square(size),
          padding: EdgeInsets.zero,
        ),
        onPressed: onPressed,
        icon: AnimatedSwitcher(
          duration: motionOff(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          switchInCurve: AuraCurves.spring,
          switchOutCurve: Curves.easeOut,
          transitionBuilder: (child, t) =>
              ScaleTransition(scale: t, child: child),
          child: AuraIcon(
            icon,
            key: ValueKey(icon),
            size: iconSize,
            color: onPressed == null ? AuraColors.hint : foreground,
          ),
        ),
      ),
    );
  }
}

/// A round pill to pick or tap: solid blue when it's the one picked.
class AuraChip extends StatelessWidget {
  const AuraChip(
    this.label, {
    super.key,
    required this.onTap,
    this.selected = false,
    this.icon,
    this.onWhite = true,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final AuraIcons? icon;

  /// Whether it sits on white; on an ice card it's white instead.
  final bool onWhite;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    return Pressable(
      enabled: onTap != null,
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: onTap == null ? null : (_) => onTap!(),
        color: onWhite
            ? null
            : WidgetStateColor.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? AuraColors.volt
                    : AuraColors.white,
              ),
        avatar: icon == null
            ? null
            : AuraIcon(
                icon,
                size: 18,
                color: selected ? AuraColors.white : AuraColors.volt,
              ),
      ),
    );
  }
}

/// − value +, in a white pill, for amounts that go a step at a time.
class StepKeys extends StatelessWidget {
  const StepKeys({
    super.key,
    required this.value,
    required this.less,
    required this.more,
    required this.onLess,
    required this.onMore,
    this.color = AuraColors.white,
    this.child,
  });

  final String value;

  /// What a screen reader says for each button.
  final String less;
  final String more;
  final VoidCallback? onLess;
  final VoidCallback? onMore;
  final Color color;

  /// Drawn instead of [value].
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    Widget key(AuraIcons icon, String label, VoidCallback? onTap) => IconButton(
      tooltip: label,
      onPressed: onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick().ignore();
              onTap();
            },
      constraints: const BoxConstraints.tightFor(width: 48, height: 48),
      padding: EdgeInsets.zero,
      icon: AuraIcon(
        icon,
        size: 20,
        color: onTap == null ? AuraColors.hint : AuraColors.volt,
      ),
    );
    return DecoratedBox(
      decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          key(AuraIcons.minus, less, onLess),
          Flexible(
            child:
                child ??
                Text(
                  value,
                  textAlign: TextAlign.center,
                  style: AuraType.body(
                    15,
                    weight: FontWeight.w600,
                    height: 1.2,
                    color: AuraColors.ink,
                  ),
                ),
          ),
          key(AuraIcons.plus, more, onMore),
        ],
      ),
    );
  }
}

/// A row of chips that scrolls sideways past the screen's edges when they
/// don't fit. [inset] is the page's own margin.
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.children, this.inset = 20});

  final List<Widget> children;
  final double inset;

  /// For rows that run over a list's margins in an OverflowBox.
  static double heightOf(BuildContext context) {
    final line = MediaQuery.textScalerOf(context).scale(14.5) * 1.25;
    return line > 22 ? line + 30 : 52;
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    clipBehavior: Clip.none,
    padding: EdgeInsets.symmetric(horizontal: inset),
    child: Row(
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          child,
        ],
      ],
    ),
  );
}

/// A few choices in one pill, with a blue one that slides to what's picked.
class AuraSeg<T> extends StatelessWidget {
  const AuraSeg({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.expand = false,
    this.color = AuraColors.ice,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelect;

  /// As wide as it can be, not just as wide as its words.
  final bool expand;
  final Color color;

  // Widths in font-size units let us measure each word just once. Keep equal
  // slots where possible, otherwise give each word the same padding.
  (double, List<double>) _layout(
    double room,
    List<double> words,
    double requested,
  ) {
    const padding = 14.0;
    final equal = room / words.length;
    if (words.every((word) => word * requested + padding <= equal)) {
      return (requested, List<double>.filled(words.length, equal));
    }

    // Reserve 48 for any short labels (like AI) before sharing what is left.
    var total = words.reduce((a, b) => a + b);
    var count = words.length;
    var size = requested;
    var extra = padding;
    for (final word in words.toList()..sort()) {
      size = ((room - count * padding) / total).clamp(_base, requested);
      extra = (room - size * total) / count;
      if (word * size + extra >= 48) break;
      total -= word;
      room -= 48;
      count--;
    }
    return (
      size,
      [for (final word in words) math.max(48.0, word * size + extra)],
    );
  }

  static const _base = 14.5;

  @override
  Widget build(BuildContext context) {
    final still = motionOff(context);
    final keys = options.keys.toList();
    final at = keys.indexOf(selected);
    final requested = math.max(
      _base,
      MediaQuery.textScalerOf(context).scale(_base),
    );
    final style = AuraType.body(_base, weight: FontWeight.w600, height: 1.25);
    final words = [
      for (final label in options.values)
        TextPainter.computeWidth(
              text: TextSpan(text: label, style: style),
              textDirection: Directionality.of(context),
            ) /
            _base,
    ];

    return LayoutBuilder(
      builder: (context, box) {
        // The compact day switch keeps 18 points on either side of its words.
        final width = expand && box.hasBoundedWidth
            ? box.maxWidth
            : box.constrainWidth(
                8 + keys.length * (words.reduce(math.max) * requested + 36),
              );
        final (size, widths) = _layout(width - 8, words, requested);
        return DecoratedBox(
          decoration: ShapeDecoration(
            color: color,
            shape: const StadiumBorder(),
          ),
          child: Stack(
            children: [
              AnimatedPositionedDirectional(
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 420),
                curve: AuraCurves.spring,
                start: widths.take(at).fold<double>(4, (x, w) => x + w),
                width: widths[at],
                top: 4,
                bottom: 4,
                child: const DecoratedBox(
                  decoration: ShapeDecoration(
                    color: AuraColors.volt,
                    shape: StadiumBorder(),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (index, key) in keys.indexed)
                    Semantics(
                      button: true,
                      selected: key == selected,
                      inMutuallyExclusiveGroup: true,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onSelect(key),
                        // Let taps reach the outer edges without shifting the
                        // words away from the centre of their painted slots.
                        child: Padding(
                          padding: EdgeInsetsDirectional.fromSTEB(
                            index == 0 ? 4 : 0,
                            0,
                            index == keys.length - 1 ? 4 : 0,
                            0,
                          ),
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: widths[index],
                              maxWidth: widths[index],
                              minHeight: 48,
                            ),
                            // Leave enough height for large words to clear
                            // the rounded ends of the selected pill.
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Center(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: AnimatedDefaultTextStyle(
                                  duration: still
                                      ? Duration.zero
                                      : const Duration(milliseconds: 200),
                                  style: style.copyWith(
                                    fontSize: size,
                                    color: key == selected
                                        ? AuraColors.white
                                        : AuraColors.soft,
                                  ),
                                  child: Text(
                                    options[key]!,
                                    maxLines: 1,
                                    textScaler: TextScaler.noScaling,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
