import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Opens a white sheet from the bottom, with Josh or Jeet looking over its
/// top edge and saying [says]. Without [says], he isn't there. [builder]'s
/// widgets scroll when they don't fit, unless it sees to that itself
/// ([scrolls] false); [fixed] ones under them don't. [shy], he keeps his
/// eyes shut.
Future<T?> showAuraSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  WidgetBuilder? fixed,
  String? says,
  double at = 0.26,
  bool shy = false,
  bool scrolls = true,
}) async {
  if (says != null) StageHand.leave();
  try {
    return await showModalBottomSheet<T>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: AuraColors.veil,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      clipBehavior: Clip.none,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 380),
        reverseDuration: Duration(milliseconds: 220),
        curve: Cubic(0.2, 0.8, 0.2, 1),
      ),
      builder: (context) => AuraSheet(
        says: says,
        at: at,
        shy: shy,
        scrolls: scrolls,
        fixed: fixed?.call(context),
        child: builder(context),
      ),
    );
  } finally {
    if (says != null) StageHand.comeBack();
  }
}

/// Closes the sheet, dialog or page [context] is on with [result], after
/// something it waited for. If it was closed meanwhile, with the back button,
/// this does nothing: a plain pop would close whatever is under it.
void closeIfOpen(BuildContext context, [Object? result]) {
  if (!context.mounted) return;
  if (ModalRoute.isCurrentOf(context) ?? false) {
    Navigator.of(context).pop(result);
  }
}

/// The sheet itself.
class AuraSheet extends ConsumerWidget {
  const AuraSheet({
    super.key,
    required this.child,
    this.fixed,
    this.says,
    this.at = 0.26,
    this.shy = false,
    this.scrolls = true,
  });

  final Widget child;
  final Widget? fixed;
  final String? says;
  final double at;

  /// He shuts his eyes.
  final bool shy;
  final bool scrolls;

  static const _ledge = 112.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final media = MediaQuery.of(context);
    final held = says != null;
    final who = ref.watch(whoProvider);
    // Room above for him, and never under the status bar.
    final tallest =
        media.size.height - media.padding.top - (held ? _ledge + 12 : 24);
    final bottom = media.viewInsets.bottom + media.padding.bottom;
    final pad = EdgeInsets.fromLTRB(
      20,
      held ? 42 : 32,
      20,
      fixed == null ? 24 + bottom : 12,
    );
    const round = BorderRadius.vertical(top: Radius.circular(36));
    final body = ConstrainedBox(
      constraints: BoxConstraints(maxHeight: tallest),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          color: AuraColors.white,
          borderRadius: round,
          boxShadow: AuraShadows.sheet,
        ),
        child: ClipRRect(
          borderRadius: round,
          child: Material(
            color: AuraColors.white,
            child: Stack(
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: scrolls
                          ? SingleChildScrollView(padding: pad, child: child)
                          : Padding(padding: pad, child: child),
                    ),
                    if (fixed != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottom),
                        child: fixed,
                      ),
                  ],
                ),
                // The fine line along the top, and the handle to pull.
                const Positioned.fill(
                  child: IgnorePointer(child: CustomPaint(painter: _TopEdge())),
                ),
                // When he's there, he's what you pull it by.
                if (!held)
                  Positioned(
                    top: 12,
                    left: 0,
                    right: 0,
                    child: Center(
                      child: Container(
                        width: 44,
                        height: 5,
                        decoration: const ShapeDecoration(
                          color: AuraColors.mist,
                          shape: StadiumBorder(),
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
    if (!held) return body;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: _ledge),
          child: body,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: _ledge,
          child: BuddyHost(
            who: who,
            main: false,
            wait: const Duration(milliseconds: 240),
            stage: (who) =>
                LedgeStage(who, ppm: who == Who.josh ? 200 : 180, shy: shy),
            at: at,
            says: says,
          ),
        ),
      ],
    );
  }
}

class _TopEdge extends CustomPainter {
  const _TopEdge();

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = AuraColors.mist;
    canvas.drawPath(
      Path()
        ..moveTo(1, 60)
        ..lineTo(1, 36)
        ..arcToPoint(const Offset(36, 1), radius: const Radius.circular(35))
        ..lineTo(size.width - 36, 1)
        ..arcToPoint(
          Offset(size.width - 1, 36),
          radius: const Radius.circular(35),
        )
        ..lineTo(size.width - 1, 60),
      line
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AuraColors.mist, AuraColors.mist.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(0, 0, size.width, 60)),
    );
  }

  @override
  bool shouldRepaint(_TopEdge old) => false;
}
