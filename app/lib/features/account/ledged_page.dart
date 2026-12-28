import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A page with something to fill in: its name, then a white box with Josh
/// looking over it. He shuts his eyes when it's private ([shy]).
class LedgedPage extends ConsumerWidget {
  const LedgedPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.says,
    required this.children,
    this.shy = false,
    this.after = const [],
    this.action,
  });

  final String title;
  final String subtitle;
  final String says;
  final bool shy;
  final List<Widget> children;

  /// Under the box.
  final List<Widget> after;

  /// At the top on the right, like a way past the page.
  final Widget? action;

  static const _ledge = 118.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(
      actions: [
        if (action case final action?)
          Padding(padding: const EdgeInsets.only(right: 8), child: action),
      ],
    ),
    body: ListView(
      padding: EdgeInsets.only(
        bottom: 24 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: headingStyle(
                    context,
                    28,
                    color: AuraColors.volt,
                    height: 1.1,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(subtitle, style: AuraType.body(16, color: AuraColors.soft)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(11, 12, 11, 0),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: _ledge),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AuraColors.white,
                    borderRadius: const BorderRadius.all(Radius.circular(36)),
                    border: Border.all(color: AuraColors.ice, width: 1.5),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x290628FD),
                        offset: Offset(0, 14),
                        blurRadius: 40,
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 36, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _ledge,
                child: BuddyHost(
                  who: ref.watch(whoProvider),
                  stage: (who) =>
                      LedgeStage(who, ppm: who == Who.josh ? 172 : 160),
                  at: 0.3,
                  says: shy ? 'I’m not looking!' : says,
                  keepSpeechInside: MediaQuery.sizeOf(context).width < 360,
                  shy: shy,
                ),
              ),
            ],
          ),
        ),
        if (after.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: after,
            ),
          ),
      ],
    ),
  );
}

/// What went wrong, in the calm amber.
class FormProblem extends StatelessWidget {
  const FormProblem(this.message, {super.key, this.good = false});

  final String message;

  /// Good news instead: in blue.
  final bool good;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      style: AuraType.body(
        15,
        weight: FontWeight.w500,
        height: 1.3,
        color: good ? AuraColors.volt : AuraColors.amber,
      ),
    ),
  );
}
