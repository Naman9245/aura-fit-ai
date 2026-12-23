import 'dart:async';
import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/scenes.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// How far up the screen they stand, as a share of it.
const _feet = 0.26;

/// Josh with his suitcase, and Jeet bounding in.
class HandoverStage extends ShutterStage {
  HandoverStage({super.random}) {
    josh = Buddy(Who.josh, random: random)..visible = false;
    jeet = Buddy(Who.jeet, random: random)..visible = false;
    play.who = [josh, jeet];
  }

  late final Buddy josh;
  late final Buddy jeet;

  @override
  Lens get lens =>
      Lens(ox: w / 2, oy: h * (1 - _feet), ppm: math.min(150 * u, h * 0.195));

  void begin(OnCue cue) {
    josh.visible = true;
    play.go(sixtyScene(play, josh, jeet, fx, cue));
    wake();
  }

  /// The screen was tapped: on to what comes next.
  void tap() {
    if (play.waiting) HapticFeedback.selectionClick().ignore();
    play.tapped();
    wake();
  }

  /// Jeet watches what's touched while he waits.
  void waits() {
    jeet.follow = 1;
    play.go(_rocks(), idle: true);
  }

  Scene _rocks() sync* {
    for (var n = 0; ; n++) {
      yield 1.5;
      jeet
        ..tilt(n.isEven ? 5 : -6)
        ..squash(-0.8);
    }
  }

  void pull() {
    play
      ..stop()
      ..go(_pull());
    wake();
  }

  Scene _pull() sync* {
    jeet
      ..follow = 0
      ..tilt(0)
      ..mouth(Mouth.laugh)
      ..arms(Arms.down, w: 20, z: 0.45);
    jeet.sp.x.to(0, 14, 0.8);
    yield 0.16;
    yield* haul(jeet);
  }
}

/// Day 60: Josh has done his bit and goes off on a break. Jeet takes over,
/// and pulls the app down with him in it.
class HandoverScreen extends ConsumerStatefulWidget {
  const HandoverScreen({super.key});

  @override
  ConsumerState<HandoverScreen> createState() => _HandoverScreenState();
}

class _HandoverScreenState extends ConsumerState<HandoverScreen> {
  final HandoverStage _stage = HandoverStage();
  bool _handedOver = false;

  /// The big words over them, and the most each line may take of the
  /// screen's height.
  List<String> _big = const [];
  double _tallest = 0;
  bool _hello = false;
  bool _says = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _stage.play.onWait = () => _change(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      // He walks in with a suitcase, so that's ready first; but it never
      // waits long for it.
      if (!BuddyArt.complete) {
        await BuddyArt.loadAll().timeout(
          const Duration(milliseconds: 1500),
          onTimeout: () {},
        );
      }
      if (mounted) _stage.begin(_cue);
    });
  }

  void _cue(Cue cue) => _change(() {
    switch (cue) {
      case Cue.sixty:
        _big = const ['60'];
        _tallest = 0.47;
        _hello = true;
        thump(heavy: true);
      case Cue.onABreak:
        _big = const ['BREAK'];
        _tallest = 0.27;
        _hello = false;
        _says = true;
      case Cue.slap:
        _says = false;
        thump();
      case Cue.myTurn:
        _big = const ['NOW IT’S', 'MY TURN!'];
        _tallest = 0.16;
      case Cue.done:
        _done = true;
        _stage.waits();
      default:
    }
  });

  void _change(VoidCallback change) {
    if (!mounted) return;
    change();
    // With less motion, the scene finishes while its view is being built.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _go() {
    if (_handedOver) return;
    // The app under this page turns into Jeet's before he brings it down.
    unawaited(ref.read(handoverProvider.notifier).finish());
    if (!motionOff(context)) {
      _handedOver = true;
      ref
          .read(shutterProvider.notifier)
          .pull(
            Shutter(
              stage: _stage,
              play: _stage.pull,
              behind: _Words(lines: _big, tallest: _tallest, still: true),
            ),
          );
    }
    context.canPop() ? context.pop() : context.go(Routes.today);
  }

  @override
  void dispose() {
    _stage.play.onWait = null;
    if (!_handedOver) _stage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final insets = MediaQuery.viewPaddingOf(context);
    final foot = math.max(30.0, insets.bottom + 14);
    final ppm = math.min(150 * _stage.u, size.height * 0.195);
    // What they did together goes under his feet, over the button or the
    // sign that says to tap.
    final under =
        foot +
        (motionOff(context)
            ? 56 + 14
            : math.max(26, MediaQuery.textScalerOf(context).scale(20)) + 16);
    if (size != _stage.size) _stage.resized(size);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go();
      },
      child: Scaffold(
        body: ListenableBuilder(
          listenable: _stage,
          builder: (context, child) =>
              Transform.translate(offset: _stage.shaken, child: child),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_big.isNotEmpty)
                _Words(
                  key: ValueKey(_big.first),
                  lines: _big,
                  tallest: _tallest,
                ),
              if (_says)
                SaysBeside(
                  key: const ValueKey('says'),
                  text: 'I’m off on a break!',
                  x: size.width / 2,
                  reach: ppm * 0.5,
                  bottom: size.height * _feet + ppm * 0.86,
                  width: size.width,
                  spare: -7,
                  // He's waving with the other hand.
                  onLeft: true,
                ),
              Positioned.fill(
                key: const ValueKey('stage'),
                child: IgnorePointer(child: StageView(stage: _stage)),
              ),
              if (_hello || (_done && motionOff(context)))
                Positioned(
                  key: const ValueKey('hello'),
                  left: 20,
                  right: 20,
                  bottom: under,
                  child: PopUp(
                    from: 40,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: size.height * _feet - 12 - under,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.bottomCenter,
                        child: SizedBox(
                          width: size.width - 40,
                          child: Column(
                            children: [
                              Text(
                                '60 days!',
                                textAlign: TextAlign.center,
                                style: AuraType.wide(
                                  29,
                                  color: AuraColors.volt,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                motionOff(context)
                                    ? 'We really did it. Josh is off on a '
                                          'break, and Jeet takes it from here.'
                                    : 'We really did it.',
                                textAlign: TextAlign.center,
                                style: AuraType.wide(
                                  15.5,
                                  color: AuraColors.volt,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if (!_done)
                Positioned.fill(
                  key: const ValueKey('taps'),
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onTap: _stage.tap,
                  ),
                ),
              if (_stage.play.waiting)
                Positioned(
                  key: const ValueKey('hint'),
                  left: 20,
                  right: 20,
                  bottom: foot,
                  child: Center(
                    child: TapHint(stage: _stage, onTap: _stage.tap),
                  ),
                ),
              if (_done)
                Positioned(
                  key: const ValueKey('go'),
                  left: 20,
                  right: 20,
                  bottom: foot,
                  child: PopUp(
                    child: AuraKey('Let’s go, Jeet!', onPressed: _go),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The few big words at the top, each as wide as the screen.
class _Words extends StatelessWidget {
  const _Words({
    super.key,
    required this.lines,
    required this.tallest,
    this.still = false,
  });

  final List<String> lines;
  final double tallest;

  /// Just there, without arriving.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = math.max(
      size.height * 0.05,
      MediaQuery.viewPaddingOf(context).top + 10,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, top, 20, 0),
      child: Align(
        alignment: Alignment.topCenter,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, line) in lines.indexed)
              Builder(
                builder: (context) {
                  final style = AuraType.tallWords(
                    AuraType.fit(
                      line,
                      AuraType.tallWords,
                      width: size.width - 40,
                      max: size.height * tallest,
                    ),
                    color: AuraColors.volt,
                  );
                  return still
                      ? Text(
                          line,
                          maxLines: 1,
                          softWrap: false,
                          textScaler: TextScaler.noScaling,
                          style: style,
                        )
                      : BigWords(
                          line,
                          style: style,
                          wait: Duration(milliseconds: 130 * i),
                        );
                },
              ),
          ],
        ),
      ),
    );
  }
}
