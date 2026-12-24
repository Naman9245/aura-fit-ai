import 'dart:async';
import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/core/error_reporter.dart';
import 'package:aurafit/core/router.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/data/account.dart';
import 'package:aurafit/data/providers.dart';
import 'package:aurafit/features/account/sign_in_screen.dart';
import 'package:aurafit/features/onboarding/onboarding_controller.dart';
import 'package:aurafit/features/opening/opening.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/features/story/story.dart';
import 'package:aurafit/features/story/story_pages.dart';
import 'package:aurafit/features/story/story_questions.dart';
import 'package:aurafit/features/story/story_seen.dart';
import 'package:aurafit/features/story/story_stage.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/services/today.dart';
import 'package:aurafit/widgets/keys.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Where [StoryScreen] starts.
enum StoryStart {
  /// Someone new: the treadmill and the smack first.
  opening,

  /// Someone who has seen it: Josh's hello, then the questions.
  questions,

  /// Someone whose plan is older than Josh and Jeet, once: all of it but the
  /// questions, and then their own app.
  update,

  /// Opened again from the account sheet. It skips the questions and goes
  /// back where it came from.
  replay,
}

/// The opening. Josh runs, Jeet leans on the machine, and Josh hits the
/// glass. He says hello, jumps up to the edge and watches while the
/// questions are answered, then lands beside the plan. Jeet pushes him off,
/// asks for a streak and pulls the app down like a shutter.
class StoryScreen extends ConsumerStatefulWidget {
  const StoryScreen({
    super.key,
    this.from = StoryStart.opening,
    this.then = const StoryThen(Routes.today),
  });

  final StoryStart from;

  /// What opens at the end.
  final StoryThen then;

  @override
  ConsumerState<StoryScreen> createState() => _StoryScreenState();
}

class _StoryScreenState extends ConsumerState<StoryScreen> {
  final StoryStage _stage = StoryStage();
  late final Story _story = Story(_stage);

  /// The shutter has the stage now, and looks after it.
  bool _handedOver = false;
  bool _begun = false;
  bool _saving = false;
  bool _saved = false;
  bool _seen = false;
  int? _streak;
  Timer? _patience;

  bool get _replay => widget.from == StoryStart.replay;

  /// They have a plan already, so there's nothing to ask.
  bool get _planned => _replay || widget.from == StoryStart.update;

  @override
  void initState() {
    super.initState();
    _story.addListener(_changed);
    // The answers are kept for as long as the story's on.
    ref.listenManual(onboardingProvider, (_, _) {});
    WidgetsBinding.instance.addPostFrameCallback((_) => _begin());
  }

  void _begin() {
    if (!mounted) return;
    if (motionOff(context) || widget.from == StoryStart.questions) {
      return _go(_story.greet);
    }
    // The treadmill and the two of them first, so it starts whole; but it
    // never waits long for them.
    void go() => _go(_story.begin);
    _patience = Timer(const Duration(milliseconds: 1800), go);
    unawaited(
      Future.wait([BuddyArt.loadAll(geared: false), StoryStage.loadMill()])
          .then(
            (_) => go(),
            onError: (Object error, StackTrace stack) {
              reportAuraError(error, stack, where: 'story.pictures');
              go();
            },
          ),
    );
  }

  void _go(VoidCallback start) {
    _patience?.cancel();
    if (_begun || !mounted) return;
    _begun = true;
    start();
  }

  void _changed() {
    if (!mounted) return;
    if (_story.hello > 0 && !_seen) {
      _seen = true;
      unawaited(StorySeen.remember());
    }
    // With less motion, a scene can finish while its view is being built.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _patience?.cancel();
    _story
      ..removeListener(_changed)
      ..dispose();
    if (!_handedOver) _stage.dispose();
    super.dispose();
  }

  // ---- the questions ----

  void _next() {
    final at = _story.step.index;
    if (at == OnboardingStep.values.length - 1) {
      unawaited(_save());
      return;
    }
    _story.leave(() => _story.show(OnboardingStep.values[at + 1]));
  }

  void _picked() {
    final step = _story.step;
    _story.picked(() {
      if (mounted && _story.step == step && !_story.leaving) _next();
    });
  }

  void _back() {
    if (_story.leaving || _saving) return;
    final at = _story.step.index;
    if (at == 0) return _story.greet();
    _story.leave(
      () => _story.show(OnboardingStep.values[at - 1], forward: false),
      forward: false,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final draft = ref.read(onboardingProvider);
    final answers = draft.toAnswers();
    if (answers == null) {
      // An answer was cleared on the way: straight to it.
      return _story.show(
        OnboardingStep.values.firstWhere((s) => !draft.canContinue(s)),
        forward: false,
      );
    }
    _saving = true;
    _story.ready();
    try {
      await ref.read(profileRepositoryProvider).saveProfile(answers);
      if (mounted) setState(() => _saved = true);
    } catch (error, stack) {
      reportAuraError(error, stack, where: 'onboarding.save');
      if (!mounted) return;
      _story.notReady();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your details couldn’t be saved. Please try again.'),
        ),
      );
    } finally {
      _saving = false;
    }
  }

  // ---- in to the app ----

  void _signIn() => unawaited(
    context.push(
      Routes.signIn,
      extra: const SignInArgs(reason: SignInReason.returning),
    ),
  );

  /// Opens the app: [pulled] down by Jeet, or at once.
  void _open({bool pulled = false}) {
    if (!mounted || _handedOver) return;
    if (pulled && !motionOff(context)) {
      _handedOver = true;
      ref
          .read(shutterProvider.notifier)
          .pull(
            Shutter(
              stage: _stage,
              play: null,
              behind: Align(
                alignment: Alignment.bottomCenter,
                child: _streakPage(live: false),
              ),
            ),
          );
    }
    if (_replay && context.canPop()) {
      context.pop();
    } else {
      context.go(widget.then.location, extra: widget.then.extra);
    }
  }

  void _deal() {
    unawaited(ref.read(streakGoalProvider.notifier).set(_picks));
    if (motionOff(context)) return _open();
    _story.deal(() => _open(pulled: true));
  }

  int get _picks => _streak ?? ref.read(streakGoalProvider);

  /// Someone with a plan in their account can sign in instead.
  bool _canSignIn = false;

  // ---- what's on the screen ----

  Widget _streakPage({required bool live}) {
    final size = _stage.size;
    return StreakPage(
      picked: _picks,
      width: size.width,
      tileHeight: (size.height * 0.116).clamp(70.0, 116.0),
      bottom: _stage.insets.bottom,
      onPick: !live
          ? null
          : (days) {
              setState(() => _streak = days);
              _story.chose(days);
            },
      onGo: live ? _deal : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(streakGoalProvider);
    _canSignIn =
        ref.watch(accountServiceProvider).canSignIn &&
        ref.watch(accountProvider).value == null;
    final part = _story.part;
    final size = MediaQuery.sizeOf(context);
    _stage.insets = MediaQuery.viewPaddingOf(context);
    if (size != _stage.size) _stage.resized(size);
    return PopScope(
      // The phone's back button steps back through the questions, and hurries
      // the last scenes along.
      canPop: switch (part) {
        StoryPart.questions || StoryPart.push || StoryPart.streak => false,
        _ => true,
      },
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        part == StoryPart.questions ? _back() : _open();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: AuraColors.white,
          resizeToAvoidBottomInset: false,
          body: ListenableBuilder(
            listenable: _stage,
            builder: (context, child) =>
                Transform.translate(offset: _stage.shaken, child: child),
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: _layers(context, size),
            ),
          ),
        ),
      ),
    );
  }

  /// Everything, from the back to the front.
  List<Widget> _layers(BuildContext context, Size size) {
    final s = _story;
    final still = motionOff(context);
    final u = _stage.u;
    final vh = size.height / 100;
    final top = _stage.insets.top;
    final foot = math.max(30.0, _stage.insets.bottom + 14);
    final width = size.width - 40;
    final part = s.part;
    final mill = part == StoryPart.mill;

    /// In at once, and out in [out] milliseconds.
    Widget swap(int out, Widget? child, {double rise = 0}) => AnimatedSwitcher(
      duration: Duration.zero,
      reverseDuration: still ? Duration.zero : Duration(milliseconds: out),
      switchOutCurve: Curves.easeIn,
      layoutBuilder: (current, before) =>
          Stack(clipBehavior: Clip.none, children: [...before, ?current]),
      transitionBuilder: (child, t) => FadeTransition(
        opacity: t,
        child: rise == 0
            ? child
            : AnimatedBuilder(
                animation: t,
                builder: (context, child) => Transform.translate(
                  offset: Offset(0, -rise * (1 - t.value)),
                  child: child,
                ),
                child: child,
              ),
      ),
      child: child ?? const SizedBox.shrink(),
    );

    final skip = switch (part) {
      _ when !s.started => null,
      StoryPart.mill => ('Skip', s.greet),
      StoryPart.hello when _replay => ('Close', () => _open()),
      StoryPart.hello when _planned => ('Skip', () => _open()),
      StoryPart.hello when _canSignIn => ('Sign in', _signIn),
      StoryPart.push || StoryPart.streak => ('Skip', () => _open()),
      _ => null,
    };
    final (String, VoidCallback)? key = !s.keyUp
        ? null
        : switch (part) {
            StoryPart.hello => ('Let’s go', _planned ? s.push : s.climb),
            StoryPart.plan => ('Start my journey', s.push),
            _ => null,
          };

    return [
      // The phone's launch screen leaves a dot here. The scene grows out of
      // it as soon as it's ready.
      if (!s.started &&
          (widget.from == StoryStart.opening ||
              widget.from == StoryStart.update))
        const Center(
          key: ValueKey('dot'),
          child: SizedBox.square(
            dimension: 2 * openingDotRadius,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AuraColors.volt,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),

      // The treadmill's floor, its speed, and the rays.
      if (mill || part == StoryPart.hello)
        IgnorePointer(
          key: const ValueKey('disc'),
          child: AnimatedOpacity(
            opacity: s.disc ? 1 : 0,
            duration: const Duration(milliseconds: 220),
            child: s.disc || mill ? _Disc(unit: u) : const SizedBox.expand(),
          ),
        ),
      if (mill)
        Positioned(
          key: const ValueKey('speed'),
          left: 0,
          right: 0,
          top: 18.5 * vh,
          child: _Speed(
            dial: _stage.dial,
            shown: s.number && !s.jeetsName,
            size: 400 * u,
            // Under Skip, and over their heads.
            from: top + 46 - 18.5 * vh,
            to: _stage.overHeads - 18.5 * vh,
          ),
        ),
      if (s.rays)
        Positioned.fill(
          key: const ValueKey('rays'),
          child: Rays(unit: u),
        ),

      // The push's words.
      Positioned.fill(
        key: const ValueKey('push'),
        child: IgnorePointer(
          child: swap(
            200,
            s.wordsOn
                ? PushWords(
                    size: size,
                    top: math.max(4.6 * vh, top + 8),
                    shown: s.words,
                  )
                : null,
          ),
        ),
      ),

      // Hello, from each of them.
      Positioned(
        key: const ValueKey('jeet'),
        left: 20,
        right: 20,
        top: math.max(6.5 * vh, top + 14),
        child: IgnorePointer(
          child: swap(
            120,
            rise: 24,
            s.jeetsName
                ? StoryHello(
                    name: 'JEET',
                    width: width,
                    unit: u,
                    tall: true,
                    tallest: size.height * 0.34,
                  )
                : null,
          ),
        ),
      ),
      Positioned(
        key: const ValueKey('josh'),
        left: 20,
        right: 20,
        top: math.max(8.6 * vh, top + 18),
        child: IgnorePointer(
          child: swap(
            170,
            rise: 46,
            s.hello > 0
                ? StoryHello(
                    key: const ValueKey('josh'),
                    name: 'JOSH',
                    width: width,
                    unit: u,
                    line: s.hello < 2
                        ? null
                        : switch (widget.from) {
                            StoryStart.update => 'New look, same plan.',
                            StoryStart.replay => 'Good to see you again.',
                            _ => 'Six quick questions, about a minute.',
                          },
                  )
                : null,
          ),
        ),
      ),

      // The plan, laid out as soon as it's saved.
      if (_saved)
        Positioned(
          key: const ValueKey('plan'),
          left: 12,
          right: 12,
          top: top + 1.7 * vh,
          bottom: foot + 56 + 10,
          child: AnimatedOpacity(
            opacity: part == StoryPart.push || part == StoryPart.streak ? 0 : 1,
            duration: Duration(milliseconds: still ? 0 : 140),
            child: IgnorePointer(
              child: ExcludeSemantics(
                excluding: !s.planShown,
                child: _Plan(
                  shown: s.planShown || part.index > StoryPart.plan.index,
                  tallest: size.height * 0.40,
                  onCard: s.planAt,
                ),
              ),
            ),
          ),
        ),

      // The questions' page.
      if (part == StoryPart.questions ||
          part == StoryPart.hello ||
          part == StoryPart.plan)
        Positioned(
          key: const ValueKey('page'),
          left: 0,
          right: 0,
          top: _stage.pageTop,
          // It goes on under the foot of the screen, for when it bounces.
          height: size.height - _stage.pageTop + 60 - math.min(0, _stage.low),
          child: _page(size),
        ),

      // The streak's page.
      if (part == StoryPart.push || part == StoryPart.streak)
        Positioned(
          key: const ValueKey('ask'),
          left: 0,
          right: 0,
          bottom: 0,
          child: SizeTold(
            onSize: (told) => s.askAt(size.height - told.height),
            child: Once(
              length: const Duration(milliseconds: 460),
              go: s.asking,
              builder: (context, t, child) {
                final e = AuraCurves.out.transform(t);
                return FractionalTranslation(
                  translation: Offset(0, through(e, const [(0, 1), (1, 0)])),
                  child: Transform.translate(
                    // A little past its place and back; and before it comes,
                    // far enough down to hide its shadow.
                    offset: Offset(
                      0,
                      50 * (1 - e) -
                          14 * math.sin(math.pi * ((e - 0.5) * 2).clamp(0, 1)),
                    ),
                    child: child,
                  ),
                );
              },
              child: ExcludeSemantics(
                excluding: !s.asking,
                child: IgnorePointer(
                  ignoring: !s.asking,
                  child: _streakPage(live: true),
                ),
              ),
            ),
          ),
        ),

      if (s.says case final says?)
        SaysBeside(
          key: ValueKey('says ${says.text}'),
          text: says.text,
          x: says.x,
          reach: says.reach,
          bottom: says.bottom,
          width: size.width,
          maxWidth: says.widest,
          spare: -7,
          // Clear of the progress bar, or of Skip.
          highest: size.height - top - 58,
        ),

      Positioned.fill(
        key: const ValueKey('stage'),
        child: IgnorePointer(child: StageView(stage: _stage)),
      ),

      // In front of them: good reasons, the cloud, and the broken glass.
      Positioned(
        key: const ValueKey('perks'),
        left: 18,
        top: _stage.perksTop,
        child: IgnorePointer(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (icon, words) in s.perks)
                Padding(
                  key: ValueKey(words),
                  padding: const EdgeInsets.only(bottom: 9),
                  child: Perk(icon: icon, words: words),
                ),
            ],
          ),
        ),
      ),
      if (mill)
        StoryCloud(
          key: const ValueKey('cloud'),
          words: s.cloud,
          size: size,
          unit: u,
          highest: top + 54,
        ),
      if (s.crack)
        Positioned.fill(
          key: const ValueKey('crack'),
          child: IgnorePointer(child: Crack(off: !s.smack)),
        ),
      if (s.smack)
        Positioned(
          key: const ValueKey('smack'),
          left: 18,
          right: 18,
          bottom: 11 * vh,
          child: Center(child: Smack(width: size.width - 36)),
        ),

      // A tap anywhere takes the story on, and once a scene is over, it says
      // so.
      if (mill || part == StoryPart.push)
        Positioned.fill(
          key: const ValueKey('taps'),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: s.tap,
          ),
        ),
      if (s.waiting)
        Positioned(
          key: const ValueKey('hint'),
          left: 20,
          right: 20,
          bottom: foot,
          child: Center(
            child: TapHint(stage: _stage, onTap: s.tap),
          ),
        ),

      // The controls.
      if (part == StoryPart.questions)
        Positioned(
          key: const ValueKey('head'),
          left: 4,
          right: 20,
          top: top + 8,
          child: AnimatedOpacity(
            opacity: s.head ? 1 : 0,
            duration: Duration(milliseconds: still ? 0 : 300),
            child: QuestionHead(step: s.step, onBack: _back),
          ),
        ),
      if (key != null)
        Positioned(
          key: const ValueKey('key'),
          left: 20,
          right: 20,
          bottom: foot,
          child: PopUp(
            key: ValueKey(key.$1),
            child: AuraKey(key.$1, onPressed: key.$2),
          ),
        ),
      if (skip != null)
        Positioned(
          key: const ValueKey('skip'),
          right: 8,
          top: top + 8,
          child: TextButton(
            style: TextButton.styleFrom(
              minimumSize: const Size(48, 44),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              textStyle: AuraType.body(
                14.5,
                weight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            onPressed: skip.$2,
            child: Text(skip.$1),
          ),
        ),
    ];
  }

  Widget _page(Size size) {
    final s = _story;
    final compact = size.height - _stage.insets.vertical < 700;
    final live = s.part == StoryPart.questions;
    final away = size.height - _stage.pageTop + 80;
    return ListenableBuilder(
      listenable: _stage,
      builder: (context, child) => Transform.translate(
        offset: Offset(0, _stage.behindPage ? _stage.sheet.x : away),
        child: child,
      ),
      child: ExcludeSemantics(
        excluding: !live,
        child: IgnorePointer(
          ignoring: !live || s.leaving,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: AuraColors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(36)),
              boxShadow: AuraShadows.sheet,
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(36),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 60),
                child: SingleChildScrollView(
                  clipBehavior: Clip.none,
                  physics: const ClampingScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(
                    20,
                    s.handRoom,
                    20,
                    _stage.insets.bottom + (s.step.hasKeys ? 0 : 20),
                  ),
                  child: SizeTold(
                    key: ValueKey(s.step),
                    onSize: (told) => s.measured(s.step, told.height),
                    child: _Leaving(
                      leaving: s.leaving,
                      forward: s.forward,
                      child: StoryQuestion(
                        key: ValueKey(s.turn),
                        step: s.step,
                        forward: s.forward,
                        compact: compact,
                        onPicked: _picked,
                        onNext: _next,
                        onSkip: () {
                          ref.read(onboardingProvider.notifier).skipDiet();
                          _next();
                        },
                        onKey: s.tapped,
                        onLook: s.looksAt,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The saved plan on its page, once it's been read back.
class _Plan extends ConsumerWidget {
  const _Plan({
    required this.shown,
    required this.tallest,
    required this.onCard,
  });

  final bool shown;
  final double tallest;
  final ValueChanged<Rect> onCard;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      switch (ref.watch(explainedGoalProvider).value) {
        final plan? => PlanPage(
          today: ref.watch(dayTargetsProvider(ref.watch(todayProvider)))!,
          targets: plan.targets,
          shown: shown,
          tallest: tallest,
          onCard: onCard,
        ),
        null => const SizedBox.shrink(),
      };
}

/// The answers slide out as the next ones come.
class _Leaving extends StatelessWidget {
  const _Leaving({
    required this.leaving,
    required this.forward,
    required this.child,
  });

  final bool leaving;
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: leaving ? 1 : 0),
    duration: motionOff(context) || !leaving
        ? Duration.zero
        : const Duration(milliseconds: 110),
    curve: Curves.easeIn,
    builder: (context, t, child) => Opacity(
      opacity: 1 - t,
      child: Transform.translate(
        offset: Offset((forward ? -50 : 50) * t, 0),
        child: child,
      ),
    ),
    child: child,
  );
}

/// The round floor that grows behind the treadmill until it's the whole
/// screen. It comes out of the dot the phone starts the app with.
class _Disc extends StatelessWidget {
  const _Disc({required this.unit});

  final double unit;

  @override
  Widget build(BuildContext context) => Once(
    length: const Duration(milliseconds: 640),
    builder: (context, t, _) =>
        CustomPaint(size: Size.infinite, painter: _DiscPainter(t, unit)),
  );
}

class _DiscPainter extends CustomPainter {
  const _DiscPainter(this.t, this.unit);

  final double t;
  final double unit;

  static const _ease = Cubic(0.3, 0.7, 0.3, 1);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.51);
    if (t >= 1) {
      canvas.drawRect(Offset.zero & size, Paint()..color = AuraColors.ice);
      return;
    }
    // It starts as the dot, blue and small, and pales as it grows.
    final eased = _ease.transform(t);
    canvas.drawCircle(
      Offset.lerp(size.center(Offset.zero), centre, eased)!,
      openingDotRadius + (226 * 2.8 * unit - openingDotRadius) * eased,
      Paint()
        ..color = Color.lerp(
          AuraColors.volt,
          AuraColors.ice,
          (eased * 7).clamp(0, 1),
        )!,
    );
  }

  @override
  bool shouldRepaint(_DiscPainter old) => old.t != t || old.unit != unit;
}

/// The treadmill's speed in huge numbers behind them. It steps aside for
/// Jeet, and turns electric when he leans on the button.
class _Speed extends StatelessWidget {
  const _Speed({
    required this.dial,
    required this.shown,
    required this.size,
    required this.from,
    required this.to,
  });

  final ValueNotifier<(int, bool)> dial;
  final bool shown;
  final double size;

  /// Where there's room for it once it's fast, down from its own top. It's
  /// as blue as Josh and Jeet are then, and they'd vanish in front of it.
  final double from;
  final double to;

  /// Where the digits start and end in their line, for a size of 1.
  static const _head = 0.027;
  static const _foot = 0.692;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: IgnorePointer(
      child: AnimatedOpacity(
        opacity: shown ? 1 : 0,
        duration: const Duration(milliseconds: 250),
        child: ValueListenableBuilder(
          valueListenable: dial,
          builder: (context, now, _) {
            final (speed, aside) = now;
            final fast = speed > 6;
            final fits = math.min(1.0, (to - from) / ((_foot - _head) * size));
            final lift = math.min(0.0, to - _foot * size * fits);
            return AnimatedSlide(
              offset: Offset(aside ? -0.23 : 0, 0),
              duration: const Duration(milliseconds: 700),
              curve: AuraCurves.spring,
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: fast ? 1 : 0),
                duration: const Duration(milliseconds: 420),
                curve: AuraCurves.spring,
                builder: (context, up, child) => Transform.translate(
                  offset: Offset(0, lift * up),
                  child: Transform.scale(
                    alignment: Alignment.topCenter,
                    scale: 1 + (fits - 1) * up,
                    child: child,
                  ),
                ),
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(
                    end: fast ? AuraColors.volt : AuraColors.mist,
                  ),
                  duration: const Duration(milliseconds: 250),
                  builder: (context, color, _) => Text(
                    '$speed',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: AuraType.tall(size, color: color),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
