import 'dart:math' as math;

import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/onboarding/onboarding_controller.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/features/targets/plan_card.dart';
import 'package:aurafit/services/day_targets.dart';
import 'package:aurafit/services/targets.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:aurafit/widgets/buddy_picture.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

/// Tells [onSize] how big [child] came out, whenever that changes.
class SizeTold extends SingleChildRenderObjectWidget {
  const SizeTold({super.key, required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderTold(onSize);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderTold).onSize = onSize;
}

class _RenderTold extends RenderProxyBox {
  _RenderTold(this.onSize);

  ValueChanged<Size> onSize;
  Size? _told;

  @override
  void performLayout() {
    super.performLayout();
    if (size == _told) return;
    final now = _told = size;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (attached && _told == now) onSize(now);
    });
  }
}

/// Words over the hello: "Hi, I'm" and a name as wide as the screen, then a
/// [line] under it.
class StoryHello extends StatelessWidget {
  const StoryHello({
    super.key,
    required this.name,
    required this.width,
    required this.unit,
    this.tall = false,
    this.tallest = 104,
    this.line,
  });

  final String name;
  final double width;
  final double unit;

  /// Jeet's letters rather than Josh's.
  final bool tall;
  final double tallest;
  final String? line;

  @override
  Widget build(BuildContext context) {
    TextStyle letters(double size) => tall
        ? AuraType.tallWords(size, color: AuraColors.volt)
        : AuraType.wide(size, color: AuraColors.volt, height: 1);
    final size = AuraType.fit(name, letters, width: width, max: tallest);
    final line = this.line;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PopWords(
          'Hi, I’m',
          gap: const Duration(milliseconds: 95),
          style: AuraType.wide(30 * unit, color: AuraColors.volt),
        ),
        const SizedBox(height: 2),
        BigWords(
          name,
          wait: Duration(milliseconds: tall ? 130 : 190),
          style: letters(size),
        ),
        const SizedBox(height: 9),
        if (line != null)
          PopWords(
            line,
            gap: const Duration(milliseconds: 45),
            width: width,
            style: AuraType.body(17, color: AuraColors.soft),
          ),
      ],
    );
  }
}

/// Back, how far through the questions this is, and its number.
class QuestionHead extends StatelessWidget {
  const QuestionHead({super.key, required this.step, required this.onBack});

  final OnboardingStep step;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final total = OnboardingStep.values.length;
    final at = step.index + 1;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: onBack,
            icon: const AuraIcon(AuraIcons.back),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Semantics(
              label: 'Question $at of $total',
              child: Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: _Bit(on: i < at)),
                  ],
                ],
              ),
            ),
          ),
          SizedBox(
            width: 36,
            child: ExcludeSemantics(
              child: Text(
                '$at/$total',
                textAlign: TextAlign.right,
                textScaler: TextScaler.noScaling,
                style: AuraType.tall(16, color: AuraColors.volt),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bit extends StatelessWidget {
  const _Bit({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.all(Radius.circular(3)),
    child: ColoredBox(
      color: AuraColors.mist,
      child: SizedBox(
        height: 6,
        child: AnimatedFractionallySizedBox(
          duration: motionOff(context)
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: AuraCurves.out,
          alignment: Alignment.centerLeft,
          widthFactor: on ? 1 : 0,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: AuraColors.volt,
              borderRadius: BorderRadius.all(Radius.circular(3)),
            ),
          ),
        ),
      ),
    ),
  );
}

/// The finished plan: the calories with room for Josh beside them, the
/// rest in tiles, and when to ask a doctor. It's laid out before it's
/// [shown], so Josh knows where to land.
class PlanPage extends StatelessWidget {
  const PlanPage({
    super.key,
    required this.today,
    required this.targets,
    required this.shown,
    required this.tallest,
    required this.onCard,
  });

  final DayTargets today;
  final Targets? targets;
  final bool shown;

  /// The most the big card may take.
  final double tallest;

  /// Told where the big card is on the screen.
  final ValueChanged<Rect> onCard;

  @override
  Widget build(BuildContext context) {
    Widget pop(int wait, Widget child) => PopUp(
      go: shown,
      from: 60,
      wait: Duration(milliseconds: wait),
      child: child,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: pop(0, PlanTitle(goal: today.goal)),
          ),
          const SizedBox(height: 6),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: tallest),
              child: LayoutBuilder(
                builder: (context, box) => _Placed(
                  onPlace: onCard,
                  child: pop(
                    30,
                    PlanStage(
                      today: today,
                      targets: targets,
                      height: box.maxHeight,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          pop(130, PlanTiles(today: today)),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: pop(
              190,
              Text(
                'AURA isn’t a medical device. If you’re pregnant, under a '
                'doctor’s care or have had an eating disorder, check these '
                'targets with a doctor first.',
                style: AuraType.body(
                  12.5,
                  height: 1.32,
                  color: AuraColors.soft,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Tells [onPlace] where [child] is on the screen once it's laid out.
class _Placed extends StatefulWidget {
  const _Placed({required this.onPlace, required this.child});

  final ValueChanged<Rect> onPlace;
  final Widget child;

  @override
  State<_Placed> createState() => _PlacedState();
}

class _PlacedState extends State<_Placed> {
  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final box = context.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      widget.onPlace(box.localToGlobal(Offset.zero) & box.size);
    });
    return widget.child;
  }
}

/// The words stacked up behind the push, each line as wide as the screen,
/// and the pale floor they stand on.
class PushWords extends StatelessWidget {
  const PushWords({
    super.key,
    required this.size,
    required this.top,
    required this.shown,
  });

  final Size size;
  final double top;

  /// How many words are up: none, "Your fitness journey", or all six.
  final int shown;

  static const _lines = ['YOUR', 'FITNESS', 'JOURNEY', 'STARTS'];

  @override
  Widget build(BuildContext context) {
    final width = size.width - 40;
    final tallest = size.height * 0.122;
    final sizes = [
      for (final line in _lines)
        AuraType.fit(
          line,
          AuraType.black,
          // The first line leaves room for Skip.
          width: line == _lines.first ? width - 72 : width,
          max: tallest,
        ),
    ];
    final now = AuraType.fit('RIGHT NOW', AuraType.wide, width: width, max: 60);
    final gap = size.height * 0.016;
    final ground = top + sizes.fold(0.0, (sum, s) => sum + s * 0.98) + gap - 12;
    Widget word(int n, String text, TextStyle style) => n < shown
        ? BigWords(
            text,
            key: ValueKey(text),
            style: style,
            length: const Duration(milliseconds: 340),
            wait: Duration(milliseconds: 105 * (n < 3 ? n : n - 3)),
          )
        : Opacity(opacity: 0, child: Text(text, maxLines: 1, style: style));
    final ink = AuraType.wide(now, color: AuraColors.ink);
    return Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: ground,
          bottom: 0,
          child: const ColoredBox(color: AuraColors.ice),
        ),
        Positioned(
          left: 20,
          top: top,
          child: Semantics(
            label: 'Your fitness journey starts right now',
            excludeSemantics: true,
            child: MediaQuery.withNoTextScaling(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, line) in _lines.indexed)
                    word(
                      i,
                      line,
                      AuraType.black(sizes[i], color: AuraColors.volt),
                    ),
                  SizedBox(height: gap),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [word(4, 'RIGHT ', ink), word(5, 'NOW', ink)],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// How long a streak they're going for: five tiles, with Jeet waiting on
/// the last one.
class StreakPage extends StatelessWidget {
  const StreakPage({
    super.key,
    required this.picked,
    required this.width,
    required this.tileHeight,
    required this.bottom,
    this.onPick,
    this.onGo,
  });

  final int picked;
  final double width;
  final double tileHeight;

  /// The space the phone's own bar takes under it.
  final double bottom;
  final ValueChanged<int>? onPick;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    const title = 'How long a streak?';
    final small = tileHeight < 80;
    Widget tile(int days, {bool wide = false}) => _DayTile(
      days: days,
      on: days == picked,
      height: tileHeight,
      wide: wide,
      onTap: onPick == null ? null : () => onPick!(days),
    );
    final [a, b, c, d, e] = StreakGoal.choices;
    final gap = small ? 7.0 : 9.0;
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.2,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AuraColors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
          boxShadow: AuraShadows.sheet,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            small ? 20 : 27,
            20,
            math.max(small ? 16 : 28, bottom + 12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: AuraType.tallWords(
                    AuraType.fit(
                      title,
                      AuraType.tallWords,
                      width: width - 40,
                      max: 58,
                    ),
                    height: 0.95,
                    color: AuraColors.ink,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Log water, steps and weight every day. You can change your '
                'goal later.',
                style: AuraType.body(16, height: 1.35, color: AuraColors.soft),
              ),
              SizedBox(height: small ? 9 : 14),
              Row(
                children: [
                  Expanded(child: tile(a)),
                  SizedBox(width: gap),
                  Expanded(child: tile(b)),
                  SizedBox(width: gap),
                  Expanded(child: tile(c)),
                ],
              ),
              SizedBox(height: gap),
              Row(
                children: [
                  SizedBox(width: (width - 40 - 2 * gap) / 3, child: tile(d)),
                  SizedBox(width: gap),
                  Expanded(child: tile(e, wide: true)),
                ],
              ),
              SizedBox(height: small ? 10 : 15),
              AuraKey('Let’s go!', onPressed: onGo ?? () {}),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayTile extends StatelessWidget {
  const _DayTile({
    required this.days,
    required this.on,
    required this.height,
    required this.wide,
    required this.onTap,
  });

  final int days;
  final bool on;
  final double height;

  /// The long one, with Jeet on it.
  final bool wide;
  final VoidCallback? onTap;

  void _pick() {
    HapticFeedback.selectionClick().ignore();
    onTap!();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    inMutuallyExclusiveGroup: true,
    label: '$days days',
    onTap: onTap == null ? null : _pick,
    excludeSemantics: true,
    child: Pressable(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : _pick,
        child: AnimatedContainer(
          duration: motionOff(context)
              ? Duration.zero
              : const Duration(milliseconds: 160),
          height: height,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: on ? AuraColors.volt : AuraColors.ice,
            borderRadius: const BorderRadius.all(Radius.circular(24)),
          ),
          child: Stack(
            children: [
              if (wide)
                Positioned(
                  right: 16,
                  bottom: 0,
                  top: height * 0.2,
                  width: height * 0.72,
                  child: const BuddyPicture(who: Who.jeet),
                ),
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 9, 10, 9),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$days',
                          textScaler: TextScaler.noScaling,
                          style: AuraType.tall(
                            math.min(62, height * 0.62),
                            height: 0.95,
                            color: on ? AuraColors.white : AuraColors.ink,
                          ),
                        ),
                        Text(
                          'days',
                          style: AuraType.body(
                            14,
                            weight: FontWeight.w600,
                            height: 1.3,
                            color: on ? AuraColors.onVolt : AuraColors.soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
