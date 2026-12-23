import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/scenes.dart';
import 'package:aurafit/features/onboarding/onboarding_controller.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/story/story_questions.dart';
import 'package:aurafit/features/story/story_stage.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:aurafit/widgets/aura_icon.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How far the opening has got.
enum StoryPart {
  /// Josh runs, Jeet drops by and leans on the wrong button.
  mill,

  /// Josh on the glass, then his hello.
  hello,

  /// Josh looks over the edge while the questions are answered.
  questions,

  /// He's back down, beside the plan.
  plan,

  /// Jeet pushes him off.
  push,

  /// Jeet asks how long a streak.
  streak,
}

/// What someone says beside himself, and where.
@immutable
class StorySays {
  const StorySays(
    this.text, {
    required this.x,
    required this.reach,
    required this.bottom,
    required this.widest,
  });

  final String text;
  final double x;
  final double reach;
  final double bottom;
  final double widest;
}

/// The opening, scene by scene: who does what on [stage], and what's on the
/// screen round them. The screen draws it, and tells it what was tapped.
///
/// It goes at the pace of whoever's watching: every scene ends in a wait,
/// for a tap anywhere or for a key.
class Story extends ChangeNotifier {
  Story(this.stage) {
    stage.play.onWait = notifyListeners;
  }

  final StoryStage stage;

  Buddy get _josh => stage.josh;
  Buddy get _jeet => stage.jeet;
  Play get _play => stage.play;
  Fx get _fx => stage.fx;

  /// Nothing's on the screen until it starts.
  bool started = false;
  StoryPart part = StoryPart.hello;

  /// This scene is over, and the next one comes with a tap.
  bool get waiting => _play.waiting;

  /// The screen was tapped: on to the next scene.
  void tap() {
    if (waiting) HapticFeedback.selectionClick().ignore();
    _play.tapped();
    stage.wake();
  }

  @override
  void dispose() {
    // The stage goes on without the story, to pull the app down.
    stage.play.onWait = null;
    super.dispose();
  }

  // The treadmill: the round floor behind it, its speed in huge numbers,
  // the rays as he flies, and what he leaves on the glass.
  bool disc = false;
  bool number = false;
  bool rays = false;
  bool smack = false;
  bool crack = false;

  /// "Hi, I'm JEET", over everything.
  bool jeetsName = false;
  CloudWords? cloud;
  List<(AuraIcons, String)> perks = const [];

  /// 0: nothing yet. 1: "Hi, I'm JOSH". 2: the line under it too.
  int hello = 0;

  /// The button at the foot of the screen is up.
  bool keyUp = false;

  // The questions.
  OnboardingStep step = OnboardingStep.goal;

  /// Which way the question came in.
  bool forward = true;

  /// Goes up with every question shown, so each one slides in.
  int turn = 0;

  /// The answers are on their way out.
  bool leaving = false;

  /// The back button and the progress over the questions.
  bool head = false;
  StorySays? says;

  /// The plan can be seen.
  bool planShown = false;

  /// How many of the push's six words are up, and whether they're there at
  /// all with the pale floor under them.
  int words = 0;
  bool wordsOn = false;

  /// The streak's page is up.
  bool asking = false;

  /// The plan is saved and on the page, so Josh can come down beside it.
  bool _planReady = false;

  /// A question's page height without its top, and whether it has keys.
  final Map<OnboardingStep, double> _heights = {};

  void _set(VoidCallback change) {
    change();
    notifyListeners();
  }

  /// Starts [scene] in place of whatever's playing.
  void _start(Scene scene) {
    _play
      ..stop()
      ..go(scene);
    stage.wake();
  }

  void _clear() {
    started = true;
    stage.clear();
    disc = number = rays = smack = crack = jeetsName = false;
    cloud = null;
    perks = const [];
    hello = 0;
    keyUp = leaving = head = planShown = wordsOn = asking = false;
    says = null;
    words = 0;
  }

  // ---- 1. the treadmill, and the smack ----

  /// From the very start.
  void begin() {
    _set(() {
      _clear();
      part = StoryPart.mill;
      disc = number = true;
    });
    stage
      ..jumpTo(StoryView.mill)
      ..millOn = true;
    _start(_opening());
  }

  Scene _opening() sync* {
    yield* millScene(_play, _josh, _jeet, stage.mill, _fx, _cue);
    yield* _launch();
    yield* _meet(hit: true);
  }

  int _clouds = 1;

  /// The line that's up.
  Cue? _saying;

  /// The good reasons that go with a line, and when each comes. With room
  /// for only one at a time, there's time to read the first.
  List<(double, AuraIcons, String)> _perksOf(Cue cue) => switch (cue) {
    Cue.sleepBetter => const [(0.52, AuraIcons.moon, 'Better sleep')],
    Cue.moveEasier => [
      (0.16, AuraIcons.bolt, 'More energy'),
      (stage.perksFit > 1 ? 0.64 : 1.6, AuraIcons.dumbbell, 'Strong body'),
    ],
    _ => const [],
  };

  void _cue(Cue cue) {
    if (cue != Cue.beep) _saying = cue;
    switch (cue) {
      case Cue.hush:
        _set(() {
          cloud = null;
          jeetsName = false;
        });
      case Cue.hiImJeet:
        _set(() {
          cloud = null;
          jeetsName = true;
        });
      case Cue.beep:
        thump();
      default:
        if (cue.words.isEmpty) return;
        for (final (wait, icon, words) in _perksOf(cue)) {
          _play.go(_perk(cue, wait, icon, words), idle: true);
        }
        _set(() {
          // On a short screen the last ones make room for the new.
          if (cue == Cue.itsEasy ||
              (cue == Cue.moveEasier && stage.perksFit < 3)) {
            perks = const [];
          }
          cloud = CloudWords(
            cue.words,
            at: stage.over(cue.jeet ? _jeet : _josh),
            shaking: cue == Cue.whoa,
            gap: Duration(
              milliseconds: switch (cue) {
                Cue.everyDay => 300,
                Cue.whoa => 150,
                _ => 85,
              },
            ),
            seed: _clouds++,
          );
        });
    }
  }

  Scene _perk(Cue cue, double wait, AuraIcons icon, String words) sync* {
    yield wait;
    if (_saying != cue) return;
    _set(() => perks = [if (stage.perksFit > 1) ...perks, (icon, words)]);
  }

  /// The belt drags him back, his feet go from under him, and he comes at
  /// you.
  Scene _launch() sync* {
    final c = _josh;
    final (w, h, u) = (stage.w, stage.h, stage.u);
    c.gait?.cadence = 7;
    c.sp.x.to(c.sp.x.x - 0.26, 8, 1);
    c.sp.z.to(c.sp.z.x - 0.34, 8, 1);
    yield 0.24;
    _set(() {
      cloud = null;
      perks = const [];
      number = disc = false;
      rays = true;
    });
    final v = _play.lens(stage.lens);
    final k0 = v.ppm;
    final k1 = math.min(300 * u, w * 0.77);
    final y0 = c.sp.y.x + c.addY;
    final from = Offset(v.ox + c.sp.x.x * k0, v.oy - (y0 + 0.68) * k0);
    c
      ..steps(null)
      ..shiver = 0
      ..floor = -60
      ..noShadow = true
      ..pivot = 0.68
      ..turn(0, 30)
      ..pitch(0)
      ..arms(Arms.high, w: 24, z: 0.4)
      ..mouth(Mouth.big)
      ..look(0, 0)
      ..face(0)
      ..eyes(Eyes.open)
      ..auto = false;
    c.sp.y.set(y0);
    for (final foot in c.feet) {
      foot
        ..planted = false
        ..at = V3(foot.s * 0.30, -0.02, 0.06)
        ..pitch.t = -50;
    }
    stage.mill.shake = 0.5;
    stage.flying = true;
    _fx.puff(0.02, 0.22, 6, -1);
    const length = 0.44;
    for (var t = 0.0; t < length; t += 1 / 120) {
      final q = t / length;
      final x = lerp(from.dx, w / 2, q);
      final y =
          lerp(from.dy, h * 0.47, q) -
          math.sin(math.pi * q) * 78 * u * (1 - q * 0.4);
      final k = lerp(k0, k1, math.pow(q, 2.5).toDouble());
      c.sp.tilt.set(-360 * math.pow(q, 1.25).toDouble());
      c.sp.squash
        ..t = 1.1
        ..x = 1.1;
      stage.flight = Lens(
        ox: x - c.sp.x.x * k,
        oy: y + (y0 + 0.68) * k,
        ppm: k,
      );
      yield 1 / 120;
    }

    // Smack.
    c.sp.tilt.set(0);
    splat(c);
    c
      ..floor = -60
      ..flat = 0.20
      ..hold = 0.96;
    c.sp.thick
      ..set(0.56)
      ..to(0.62, 20, 0.3);
    c.sp.width
      ..set(1.38)
      ..to(1.17, 22, 0.28);
    c.sp.squash
      ..set(0.80)
      ..w = 22
      ..z = 0.26;
    final stuck = Lens(
      ox: w / 2 - c.sp.x.x * k1,
      oy: h * 0.47 + (y0 + 0.64) * k1,
      ppm: k1,
    );
    stage
      ..flight = stuck
      ..fade = 4.2
      ..shake(1.2);
    stage.mill.shake = 0;
    thump(heavy: true);
    _set(() {
      rays = false;
      smack = crack = true;
    });
    yield 0.30;
    _jeet.visible = false;
    _play.camX.set(0);
    _play.camY.set(0);
    _play.zoom.set(1);
    stage
      ..millOn = false
      ..flying = false
      ..fade = 0
      ..alpha = 1
      ..takeFlight();
    yield 0.22;
    // Stuck. He blinks at you, and slips a little at a time.
    var slips = 0;
    c.eyes(Eyes.open);
    stage.oy.to(stuck.oy + 10 * u, 4.5, 1);
    yield 0.25;
    yield* untilTapped(_play, () sync* {
      for (var i = 0; i < 2; i++) {
        c.blink(0.09);
        yield 0.26;
      }
      yield 0.7;
      if (slips++ < 5) {
        c.sp.tilt.v += slips.isOdd ? 26 : -26;
        stage.oy.to(stuck.oy + (10 + 7 * slips) * u, 9, 0.8);
      }
      yield 0.5;
    });
    stage.oy.to(stage.oy.x + 24 * u, 4.5, 1);
    yield* dizzy(c);
    yield 0.06;
  }

  // ---- 2. hello ----

  /// Straight to Josh's hello, for a skip or less motion.
  void greet() {
    _set(() {
      _clear();
      part = StoryPart.hello;
    });
    stage.jumpTo(StoryView.hello);
    _josh.sp.y.set(-1.9);
    _josh.snap();
    _start(_meet(hit: false));
  }

  Scene _meet({required bool hit}) sync* {
    final c = _josh;
    _set(() {
      part = StoryPart.hello;
      smack = false;
      hello = 0;
    });
    if (hit) {
      stage.rebase(StoryView.hello, 12, 0.7);
      unsplat(c);
      c
        ..floor = 0
        ..mouth(Mouth.smile)
        ..arms(Arms.up, w: 20, z: 0.4);
      stage.drop(c, 1.9, 0);
    } else {
      c
        ..arms(Arms.high, w: 24, z: 0.45)
        ..mouth(Mouth.laugh);
      stage.leap(c, 0.16, 0);
    }
    yield () => !c.air;
    stage.shake(0.35);
    thump();
    c.arms(Arms.down, w: 18, z: 0.35);
    yield 0.14;
    _set(() => hello = 1);
    c.say(0.6, Mouth.laugh);
    yield* hop(c, h: 0.05, pre: 0.05, k: 0.93, arms: null);
    yield* wave(c);
    c
      ..arms(Arms.down, w: 18, z: 0.4)
      ..mouth(Mouth.smile);
    _set(() {
      hello = 2;
      keyUp = true;
    });
    c.follow = 2;
  }

  // ---- 3. up to the edge, then the questions ----

  /// How far along the page he stands for [step], in metres.
  double _spot(OnboardingStep step) {
    final p = stage.ledgePpm;
    final half = (reachOf(_josh) + 0.13) * p + 6;
    final w = stage.w;
    final x = 24 + (step.index + 0.4) / OnboardingStep.values.length * (w - 48);
    return limit(x, half, w - half) / p;
  }

  void _talk(String text) {
    final p = stage.ppm.t;
    final edge = stage.pageTop + stage.low;
    _set(
      () => says = StorySays(
        text,
        x: _josh.sp.x.t * p,
        // Beside his head, where he's narrower than at the edge.
        reach: p * 0.385,
        bottom: stage.h - edge + p * 0.36,
        // On a small phone he's small, and leaves room for one long line.
        widest: p < 150 ? 210 : 138,
      ),
    );
  }

  /// Room on the page, over the words, for his hands.
  double get handRoom => handRoomAt(stage.low);
  double handRoomAt(double low) =>
      (stage.ledgePpmAt(low) * 0.155 + 9).roundToDouble();

  /// Told how tall [step]'s words and answers are.
  void measured(OnboardingStep step, double height) {
    if (_heights[step] == height) return;
    _heights[step] = height;
    if (step == this.step) _settlePage();
  }

  /// A shorter question's page sits lower, so more of him shows.
  void _settlePage() {
    final height = _heights[step];
    if (height == null || stage.size.isEmpty) return;
    final foot = (step.hasKeys ? 0 : 26) + stage.insets.bottom;
    var low = 0.0;
    // His hands need more room the bigger he is, so it's worked out twice.
    for (var i = 0; i < 2; i++) {
      low = limit(
        stage.h - stage.pageTop - handRoomAt(low) - height - foot,
        stage.highest,
        stage.h * 0.25,
      );
    }
    if (low == stage.low) return;
    stage.low = low;
    if (part == StoryPart.questions && stage.behindPage) {
      stage.oy.to(stage.pageTop + low, 15, 0.78);
      stage.sheet.to(low, 15, 0.78);
      stage.ppm.to(stage.ledgePpm, 15, 0.9);
      _josh.sp.x.to(_spot(step), 15, 0.9);
      if (says case final said?) _talk(said.text);
      stage.wake();
    }
    notifyListeners();
  }

  /// "Let's go": up behind the questions.
  void climb() {
    _set(() {
      part = StoryPart.questions;
      keyUp = false;
      forward = true;
      step = OnboardingStep.goal;
    });
    _settlePage();
    _start(_up());
  }

  Scene _up() sync* {
    final c = _josh;
    c
      ..follow = 0
      ..look(0, 1)
      ..face(0, 0.02)
      ..mouth(Mouth.oh)
      ..crouch(0.66, 30)
      ..arms(Arms.back, w: 26);
    yield 0.15;
    // Off the floor, up past the edge and down behind it, while the page
    // comes up in front.
    _set(() {
      hello = 0;
      turn++;
    });
    stage
      ..behindPage = true
      ..sheet.set(stage.h - stage.pageTop + 40)
      ..sheet.to(stage.low, 13.5, 0.72)
      ..rebase(StoryView.ledge, 13, 1);
    c
      ..floor = -cutOf(c)
      ..noShadow = true
      ..soft = 1.7
      ..arms(Arms.high, w: 22, z: 0.4)
      ..mouth(Mouth.laugh);
    stage.leap(c, 0.30, _spot(step));
    yield 0.20;
    _set(() => head = true);
    yield () => !c.air;
    grab(c);
    c
      ..look(0, -1)
      ..face(0, -0.03);
    stage.shake(0.25);
    thump();
    yield 0.16;
    c
      ..mouth(Mouth.smile)
      ..blink();
    _talk(step.says);
    yield 0.35;
    c.follow = 2;
  }

  /// The next question, or the one before: he jumps along the edge to it.
  void show(OnboardingStep to, {bool forward = true}) {
    if (_josh.shut) _josh.open();
    _set(() {
      step = to;
      this.forward = forward;
      leaving = false;
      head = true;
      says = null;
      turn++;
    });
    _settlePage();
    _start(_across(to));
  }

  Scene _across(OnboardingStep to) sync* {
    // His last cheer may still have been going on.
    final c = _josh
      ..eyes(Eyes.open)
      ..mouth(Mouth.smile)
      ..crouch(0.82)
      ..follow = 2;
    // The page is measured before he lands.
    yield 0.06;
    final dx = _spot(to) - c.x;
    letGo(c);
    c
      ..jump(0.13, dx)
      ..tilt(signOf(dx) * 12);
    yield () => !c.air;
    grab(c);
    c.sp.x.to(_spot(to), 15, 0.9);
    c.tilt(0);
    yield 0.05;
    _talk(to.says);
  }

  int _cheers = 0;

  /// An answer was tapped: a cheer, a different one each time, then [next].
  void picked(VoidCallback next) {
    _play.go(switch (_cheers++ % 3) {
      0 => _jumpForJoy(),
      1 => _thumbUp(),
      _ => _clap(),
    });
    _play.go(_after(0.62, next));
    stage.wake();
  }

  /// The answers leave, then [next].
  void leave(VoidCallback next, {bool forward = true}) {
    _set(() {
      leaving = true;
      this.forward = forward;
    });
    _play.go(_after(0.11, next));
    stage.wake();
  }

  Scene _after(double seconds, VoidCallback then) sync* {
    yield seconds;
    then();
  }

  /// A key was tapped: he feels it.
  void tapped() {
    _josh.squash(-0.35);
    stage.wake();
  }

  /// A box is being filled in, and what he says about it. Your weight is
  /// none of his business.
  void looksAt(String text, {required bool shy}) {
    if (part != StoryPart.questions) return;
    if (_josh.shut != shy) shy ? _josh.close() : _josh.open();
    if (says?.text != text) _talk(text);
    stage.wake();
  }

  Scene _jumpForJoy() sync* {
    final c = _josh
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy)
      ..crouch(0.78);
    yield 0.06;
    letGo(c, Arms.high);
    c.jump(0.17);
    yield () => !c.air;
    grab(c);
    yield 0.16;
    c
      ..eyes(Eyes.open)
      ..blink(0.04)
      ..mouth(Mouth.smile);
  }

  Scene _thumbUp() sync* {
    // One hand stays on the edge.
    final c = _josh
      ..mouth(Mouth.grin)
      ..arm(
        1,
        const V3(0.50, 1.22, 0.34),
        w: 30,
        z: 0.42,
        elbow: const V3(1, -0.4, 0),
        point: const V3(0.1, 1, 0),
        thumb: const V3(-1, 0.3, 0.3),
      )
      ..tilt(-7)
      ..squash(-2.4);
    yield 0.15;
    c.squash(-1.6);
    yield 0.22;
    c.tilt(0);
    grab(c);
    c.mouth(Mouth.smile);
  }

  Scene _clap() sync* {
    final c = _josh..mouth(Mouth.laugh);
    letGo(c);
    void hands(double x, double z, double w, double calm) {
      for (final (i, hand) in c.hands.indexed) {
        c.arm(
          i,
          V3(hand.s * x, 0.93, z),
          w: w,
          z: calm,
          point: V3(-hand.s * 0.25, 1, 0),
          thumb: const V3(0, 0.2, 1),
        );
      }
    }

    for (var i = 0; i < 2; i++) {
      hands(0.05, 0.52, 44, 0.7);
      yield 0.07;
      c.squash(-1.2);
      _fx.puff(c.x, 0.20, 1, 0.4, 0.7);
      hands(0.26, 0.46, 40, 0.6);
      yield 0.08;
    }
    yield 0.05;
    grab(c);
    c.mouth(Mouth.smile);
  }

  // ---- 4. he drops back down beside your plan ----

  /// The last answer is in: he comes down as soon as the plan is there.
  void ready() {
    _planReady = false;
    if (_josh.shut) _josh.open();
    _set(() {
      leaving = true;
      forward = true;
      says = null;
      head = false;
    });
    _start(_down());
  }

  /// The plan couldn't be saved: back to the last question.
  void notReady() => show(step, forward: false);

  /// The plan is saved and laid out, with its big card at [card].
  void planAt(Rect card) {
    if (stage.planCard == card && _planReady) return;
    stage.planCard = card;
    _planReady = true;
    if (stage.view == StoryView.plan) stage.jumpTo(StoryView.plan);
    stage.wake();
  }

  Scene _down() sync* {
    final c = _josh
      ..eyes(Eyes.open)
      ..follow = 0
      ..look(0, -1)
      ..face(0, -0.03)
      ..mouth(Mouth.oh)
      ..crouch(0.74, 34);
    yield 0.12;
    yield () => _planReady;
    _set(() {
      part = StoryPart.plan;
      planShown = true;
    });
    stage.sheet.to(stage.h - stage.pageTop + 60, 11, 1);
    stage.rebase(StoryView.plan, 15, 1);
    c
      ..floor = 0
      ..noShadow = false
      ..soft = 2.4
      ..mouth(Mouth.laugh);
    letGo(c, Arms.high);
    stage.drop(c, 3, 0);
    yield () => !c.air;
    stage.behindPage = false;
    _fx.land(0, 0, 1.3);
    stage.shake(0.6);
    thump(heavy: true);
    c
      ..arms(Arms.up, w: 22, z: 0.35)
      ..eyes(Eyes.happy);
    _fx.confetti(0, 0.9, 26, 0.8);
    yield 0.20;
    yield* hop(
      c,
      h: 0.16,
      pre: 0.06,
      k: 0.8,
      arms: Arms.high,
      end: Arms.up,
      fx: _fx,
    );
    yield 0.16;
    c
      ..eyes(Eyes.open)
      ..arms(Arms.down, w: 18, z: 0.4)
      ..mouth(Mouth.smile)
      ..follow = 2;
    _set(() => keyUp = true);
  }

  // ---- 5. Jeet pushes him off ----

  /// "Start my journey".
  void push() {
    _set(() {
      part = StoryPart.push;
      keyUp = planShown = head = false;
      hello = 0;
      says = null;
      crack = false;
      words = 0;
      wordsOn = true;
    });
    _start(_away());
  }

  Scene _away() sync* {
    final c = _josh
      ..follow = 0
      ..look(0, -0.6);
    stage.rebase(StoryView.push, 9, 1);
    c
      ..floor = 0
      ..arms(Arms.up, w: 22, z: 0.4);
    stage.drop(c, 1.2, 0.10);
    yield () => !c.air;
    _fx.land(c.x, 0);
    stage.shake(0.35);
    thump();
    c
      ..arms(Arms.down, w: 18, z: 0.4)
      ..look(0, 0);
    yield 0.1;
    yield* pushScene(_play, c, _jeet, _fx, (cue) {
      switch (cue) {
        case Cue.start:
          _set(() => words = 3);
        case Cue.hit:
          _set(() => words = 6);
          stage.shake(0.9);
          thump(heavy: true);
        case Cue.thud:
          stage.shake(0.45);
          thump();
        default:
      }
    });
    yield 0.30;
    yield* _streak();
  }

  // ---- 6. how long a streak ----

  /// The streak's page is laid out, with its top at [top].
  void askAt(double top) {
    if (stage.askTop == top) return;
    stage.askTop = top;
    if (part == StoryPart.streak) {
      stage.jumpTo(StoryView.ask);
      if (says != null) _pickOne();
      stage.wake();
    }
  }

  void _pickOne() {
    final p = stage.ppm.t;
    _set(
      () => says = StorySays(
        'Pick one!',
        x: stage.w / 2,
        reach: p * 0.53,
        bottom: stage.h - stage.askTop + p * 0.90,
        widest: 120,
      ),
    );
  }

  Scene _streak() sync* {
    final c = _jeet;
    _set(() {
      part = StoryPart.streak;
      wordsOn = false;
      asking = true;
    });
    stage.behindAsk = true;
    c
      ..arms(Arms.down)
      ..crouch(0.74);
    yield 0.10;
    stage.rebase(StoryView.ask, 14, 1);
    c
      ..noShadow = true
      ..arms(Arms.up, w: 24);
    stage.leap(c, 0.16, 0);
    yield () => !c.air;
    c
      ..say(1.1, Mouth.grin)
      ..arms(Arms.hips, only: 0, w: 22, z: 0.42)
      ..tilt(-6);
    _point(c);
    _pickOne();
    _play.go(_waits(), idle: true);
    c.follow = 1;
  }

  void _point(Buddy c) => c.arm(
    1,
    const V3(0.40, 1.12, 0.34),
    w: 24,
    z: 0.42,
    elbow: const V3(1, -0.5, 0),
    point: const V3(0.1, 0.5, 1),
    thumb: const V3(-1, 0.4, 0),
  );

  Scene _waits() sync* {
    final c = _jeet;
    final random = stage.random;
    yield 0.9;
    for (;;) {
      c
        ..tilt(random.nextDouble() * 14 - 7)
        ..squash(-1.4);
      yield 0.5;
      c.arm(
        1,
        const V3(0.44, 1.24, 0.22),
        w: 24,
        z: 0.4,
        elbow: const V3(1, -0.5, 0),
        point: const V3(0.1, 1, 0.2),
        thumb: const V3(-1, 0.2, 0.3),
      );
      yield 0.35;
      _point(c);
      yield 0.8 + random.nextDouble() * 0.8;
      if (random.nextBool()) {
        yield* hop(c, h: 0.10, pre: 0.06, k: 0.85, arms: null, end: null);
      }
    }
  }

  /// A streak was tapped: the longer it is, the higher he jumps.
  void chose(int days) {
    if (part != StoryPart.streak || _jeet.air) return;
    _play.go(_likes(days >= 60));
    stage.wake();
  }

  Scene _likes(bool best) sync* {
    final c = _jeet..mouth(Mouth.laugh);
    yield* hop(
      c,
      h: best ? 0.26 : 0.10,
      pre: 0.05,
      k: 0.84,
      arms: best ? Arms.high : null,
      end: null,
    );
    yield 0.3;
    c.mouth(Mouth.smile);
  }

  /// "Let's go!": it's a deal. [onPull] is when the app comes down, still
  /// on the same stage; he carries on there with [haul].
  void deal(VoidCallback onPull) {
    _set(() => says = null);
    _start(_deal(onPull));
  }

  Scene _deal(VoidCallback onPull) sync* {
    final c = _jeet
      ..follow = 0
      ..look(0, 0)
      ..face(0)
      ..tilt(0)
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy)
      ..crouch(0.68)
      ..arms(Arms.back, w: 28);
    yield 0.09;
    c
      ..jump(0.36)
      ..arms(Arms.high, w: 28, z: 0.4);
    _fx.confetti(0, 1.2, 22, 0.75);
    yield () => !c.air;
    c.arms(Arms.up, w: 22, z: 0.4);
    yield 0.18;
    c
      ..eyes(Eyes.open)
      ..blink(0.05)
      ..arms(Arms.down, w: 18, z: 0.4)
      ..mouth(Mouth.smile);
    yield 0.12;
    onPull();
    yield* stage.haul(c);
  }
}
