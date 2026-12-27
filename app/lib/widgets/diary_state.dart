import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:flutter/material.dart';

/// In place of numbers that aren't known: they're still being read, or
/// reading them [failed]. A zero there would be taken for a real one.
class DiaryMissing extends StatelessWidget {
  const DiaryMissing({super.key, required this.failed, required this.onRetry});

  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => failed
      ? AuraCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  'Your diary couldn’t be read',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'So there are no numbers to show just now. It doesn’t mean '
                'nothing is logged. If trying again doesn’t help, close the '
                'app and open it again.',
                style: AuraType.body(15, height: 1.35, color: AuraColors.soft),
              ),
              const SizedBox(height: 14),
              AuraKey('Try again', onPressed: onRetry),
            ],
          ),
        )
      : const _Reading();
}

class _Reading extends StatelessWidget {
  const _Reading();

  // It nearly always takes a blink, so nothing shows until it hasn't.
  static const _all = Duration(milliseconds: 600);

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 180,
    child: Center(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: _all,
        curve: const Interval(0.6, 1),
        builder: (context, shown, child) =>
            Opacity(opacity: shown, child: child),
        child: const CircularProgressIndicator(
          semanticsLabel: 'Reading your diary',
        ),
      ),
    ),
  );
}

/// Over numbers that were right at [readAt], when newer ones couldn't be read.
class DiaryStale extends StatelessWidget {
  const DiaryStale({super.key, required this.readAt, required this.onRetry});

  final DateTime? readAt;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(
            readAt == null
                ? 'These may be out of date: the newest couldn’t be read.'
                : 'As of ${formatTime(readAt!)}. Anything newer couldn’t be '
                      'read.',
            style: AuraType.body(14.5, height: 1.3, color: AuraColors.ink),
          ),
        ),
      ),
      const SizedBox(width: 8),
      AuraKey('Try again', small: true, tone: KeyTone.ice, onPressed: onRetry),
    ],
  );
}
