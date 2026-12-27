import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';

/// A round-cornered card: pale ice, or solid [AuraColors.volt] with white
/// letters. Text and icons inside take the colour that reads on it.
class AuraCard extends StatelessWidget {
  const AuraCard({
    super.key,
    required this.child,
    this.color = AuraColors.ice,
    this.padding = const EdgeInsets.all(16),
    this.radius = 28,
    this.onTap,
    this.label,
  });

  final Widget child;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  /// What a screen reader says for the tap, if the text inside isn't enough.
  final String? label;

  static Color textOn(Color color) =>
      color == AuraColors.volt || color == AuraColors.ink
      ? AuraColors.white
      : AuraColors.ink;

  @override
  Widget build(BuildContext context) {
    final fg = textOn(color);
    final inner = Padding(
      padding: padding,
      child: DefaultTextStyle.merge(
        style: TextStyle(color: fg),
        child: IconTheme.merge(
          data: IconThemeData(
            color: color == AuraColors.volt ? fg : AuraColors.volt,
          ),
          child: child,
        ),
      ),
    );
    final card = Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.all(Radius.circular(radius)),
      child: onTap == null ? inner : InkWell(onTap: onTap, child: inner),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      label: label,
      child: Pressable(child: card),
    );
  }
}

/// How far along something is: a pale track that fills with blue. [over]
/// stripes its end, calmly: past the target, not an alarm.
class Track extends StatelessWidget {
  const Track({
    super.key,
    required this.value,
    this.height = 14,
    this.over = false,
    this.onVolt = false,
  });

  final double value;
  final double height;
  final bool over;

  /// On a solid blue card: a white bar on deeper blue.
  final bool onVolt;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: FillUp(
      value: value.isFinite ? value.clamp(0.0, 1.0) : 0,
      builder: (context, v, _) => CustomPaint(
        size: Size(double.infinity, height),
        painter: _TrackPainter(v, over: over, onVolt: onVolt),
      ),
    ),
  );
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter(this.value, {required this.over, required this.onVolt});

  final double value;
  final bool over;
  final bool onVolt;

  @override
  void paint(Canvas canvas, Size size) {
    final round = Radius.circular(size.height / 2);
    final all = RRect.fromRectAndRadius(Offset.zero & size, round);
    canvas
      ..save()
      ..clipRRect(all)
      ..drawRRect(
        all,
        Paint()..color = onVolt ? AuraColors.deep : AuraColors.mist,
      );
    // The whole bar slides in from the left, so its end is always round.
    final bar = Rect.fromLTWH(
      (value - 1) * size.width,
      0,
      size.width,
      size.height,
    );
    if (value > 0) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, round),
        Paint()..color = onVolt ? AuraColors.white : AuraColors.volt,
      );
    }
    if (over) {
      final end = Rect.fromLTRB(size.width * 0.87, 0, size.width, size.height);
      canvas
        ..clipRect(end)
        ..drawRect(end, Paint()..color = AuraColors.volt);
      final stripe = Paint()
        ..color = AuraColors.onVolt
        ..strokeWidth = 3;
      for (var x = end.left - size.height; x < end.right; x += 8.5) {
        canvas.drawLine(
          Offset(x, size.height + 2),
          Offset(x + size.height + 4, -2),
          stripe,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.value != value || old.over != over || old.onVolt != onVolt;
}

/// A ring that fills as a goal gets nearer, and turns solid with a tick
/// when it's met.
class GoalRing extends StatelessWidget {
  const GoalRing({
    super.key,
    required this.icon,
    required this.value,
    required this.done,
    this.size = 60,
  });

  final AuraIcons icon;
  final double value;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mark = AuraIcon(
      done ? AuraIcons.check : icon,
      key: ValueKey(done),
      size: size * 0.38,
      color: done ? AuraColors.white : AuraColors.ink,
    );
    return SizedBox.square(
      dimension: size,
      child: FillUp(
        value: value.clamp(0.0, 1.0),
        builder: (context, v, child) => CustomPaint(
          painter: _RingPainter(v, done: done && v >= 0.99),
          child: child,
        ),
        child: Center(
          child: motionOff(context)
              ? mark
              : AnimatedSwitcher(
                  duration: const Duration(milliseconds: 420),
                  switchInCurve: AuraCurves.spring,
                  switchOutCurve: Curves.easeOut,
                  transitionBuilder: (child, t) =>
                      ScaleTransition(scale: t, child: child),
                  child: mark,
                ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.value, {required this.done});

  final double value;
  final bool done;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    if (done) {
      canvas.drawOval(box, Paint()..color = AuraColors.volt);
      return;
    }
    final width = size.width * 0.103;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = AuraColors.mist;
    final arc = box.deflate(width / 2);
    canvas.drawOval(arc, ring);
    if (value > 0) {
      canvas.drawArc(
        arc,
        -math.pi / 2,
        2 * math.pi * value,
        false,
        ring..color = AuraColors.volt,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value || old.done != done;
}

/// The small square at the start of a row: an icon, or a number.
class IconSquare extends StatelessWidget {
  const IconSquare(
    this.icon, {
    super.key,
    this.text,
    this.size = 48,
    this.color = AuraColors.ice,
    this.round = false,
  });

  final AuraIcons? icon;
  final String? text;
  final double size;
  final Color color;
  final bool round;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(round ? size / 2 : size / 3),
      ),
      child: text != null
          ? Text(
              text!,
              textScaler: TextScaler.noScaling,
              style: AuraType.tall(20, color: AuraColors.volt),
            )
          : AuraIcon(icon!, color: AuraColors.volt),
    ),
  );
}

/// A row in a list: a square, a name with a line under it, then what's at
/// the end.
class AuraRow extends StatelessWidget {
  const AuraRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing = const [],
    this.onTap,
    this.minHeight = 64,
    this.maxTitleLines = 2,
  });

  final Widget? leading;
  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final VoidCallback? onTap;
  final double minHeight;
  final int? maxTitleLines;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final stack =
        trailing.isNotEmpty && MediaQuery.textScalerOf(context).scale(16) > 20;
    final line = Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: maxTitleLines,
                overflow: maxTitleLines == null ? null : TextOverflow.ellipsis,
                style: text.titleMedium,
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: text.bodyMedium?.copyWith(color: AuraColors.soft),
                ),
            ],
          ),
        ),
        if (!stack)
          for (final end in trailing) ...[const SizedBox(width: 12), end],
      ],
    );
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: stack
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  line,
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: trailing,
                  ),
                ],
              )
            : line,
      ),
    );
    if (onTap == null) return row;
    return InkWell(
      onTap: onTap,
      borderRadius: const BorderRadius.all(Radius.circular(20)),
      child: row,
    );
  }
}

/// A row's energy: a tall number with "kcal" under it.
class KcalMark extends StatelessWidget {
  const KcalMark(this.kcal, {super.key, this.color});

  final String kcal;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Text(kcal, style: AuraType.tall(21, color: color, height: 1)),
      Text('kcal', style: AuraType.body(12, height: 1, color: AuraColors.soft)),
    ],
  );
}

/// A big tall number with its unit beside it: "63.9 kg".
class BigNumber extends StatelessWidget {
  const BigNumber(
    this.value, {
    super.key,
    this.unit,
    this.size = 54,
    this.color,
    this.unitColor = AuraColors.soft,
  });

  final String value;
  final String? unit;
  final double size;
  final Color? color;
  final Color unitColor;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text.rich(
      TextSpan(
        text: value,
        style: AuraType.tall(size, color: color),
        children: [
          if (unit != null)
            TextSpan(
              text: ' $unit',
              style: AuraType.body(16, height: 1, color: unitColor),
            ),
        ],
      ),
      maxLines: 1,
    ),
  );
}

/// A section's heading, with something at the end of the line.
class SectionHead extends StatelessWidget {
  const SectionHead(this.title, {super.key, this.trailing, this.size = 22});

  final String title;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final style = headingStyle(context, size);
    Widget heading(TextScaler scale) => Semantics(
      header: true,
      child: Text(title, textScaler: scale, style: style),
    );
    final scale = scaler.clamp(maxScaleFactor: 1.15);
    if (trailing == null) {
      return Row(children: [Expanded(child: heading(scale))]);
    }
    final end = DefaultTextStyle.merge(
      style: AuraType.body(16, weight: FontWeight.w600, color: AuraColors.volt),
      child: trailing!,
    );
    if (scaler.scale(16) > 20) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          heading(scale),
          const SizedBox(height: 4),
          Align(alignment: Alignment.centerRight, child: end),
        ],
      );
    }
    return Row(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              // Leave the arrows in place even for the longest month name.
              final longest = title
                  .split(' ')
                  .map(
                    (word) => TextPainter.computeWidth(
                      text: TextSpan(text: word, style: style),
                      textDirection: Directionality.of(context),
                      textScaler: scale,
                    ),
                  )
                  .reduce(math.max);
              if (longest <= box.maxWidth) return heading(scale);
              final font = style.fontSize!;
              final ratio = math.max(1.0, box.maxWidth - 1) / longest;
              return heading(
                TextScaler.linear(scale.scale(font) * ratio / font),
              );
            },
          ),
        ),
        const SizedBox(width: 10),
        end,
      ],
    );
  }
}

/// The letters a heading of [size] is in: Josh's wide ones, or tall ones
/// once Jeet has taken over.
TextStyle headingStyle(
  BuildContext context,
  double size, {
  Color color = AuraColors.ink,
  double height = 1.18,
}) => AuraType.title(
  size,
  tall: Titles.of(context) == Who.jeet,
  color: color,
  height: height,
);

/// Whose letters the titles below are in: those of whoever is in the app.
class Titles extends InheritedWidget {
  const Titles({super.key, required this.who, required super.child});

  final Who who;

  static Who of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<Titles>()?.who ?? Who.josh;

  @override
  bool updateShouldNotify(Titles old) => old.who != who;
}

/// The top of a tab: a small line, the tab's name in big blue letters, and
/// round buttons at the end.
class TabTop extends StatelessWidget {
  const TabTop({
    super.key,
    required this.small,
    required this.title,
    this.actions = const [],
    this.alternate,
  });

  final String small;
  final String title;
  final List<Widget> actions;

  /// Allow for both dates and headings, so switching days moves nothing.
  final (String, String)? alternate;

  @override
  Widget build(BuildContext context) {
    final style = switch (Titles.of(context)) {
      Who.josh => AuraType.wide(31, color: AuraColors.volt, height: 1.08),
      Who.jeet => AuraType.tallWords(47, color: AuraColors.volt, height: 0.9),
    };
    Widget words(String date, String heading) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          date,
          // On a narrow Today the date shares its row with two buttons.
          // Keep both dates to two lines so his words clear the tab bar.
          textScaler:
              alternate != null && MediaQuery.sizeOf(context).width < 360
              ? MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5)
              : null,
          style: AuraType.body(14, height: 1.2, color: AuraColors.soft),
        ),
        Semantics(
          header: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(heading, maxLines: 1, style: style),
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 15, 18, 0),
      child: Row(
        children: [
          Expanded(
            child: alternate == null
                ? words(small, title)
                : IndexedStack(
                    children: [
                      words(small, title),
                      words(alternate!.$1, alternate!.$2),
                    ],
                  ),
          ),
          for (final action in actions) ...[const SizedBox(width: 4), action],
        ],
      ),
    );
  }
}

/// A page's title on one line, smaller if it has to be.
class FitTitle extends StatelessWidget {
  const FitTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    // Clear of the screen's edge, or of what's beside it.
    padding: const EdgeInsets.only(right: 16),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        maxLines: 1,
        style: headingStyle(context, 21.5, color: AuraColors.volt),
      ),
    ),
  );
}
