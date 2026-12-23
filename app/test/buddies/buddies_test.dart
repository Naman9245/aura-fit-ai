import 'dart:io';
import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/scenes.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/progress/road.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Every number the drawing code gets has to be a real one: a single NaN
/// makes him vanish.
void _expectSound(Buddy buddy, String when) {
  buddy.pack();
  for (final (i, number) in buddy.packed.indexed) {
    expect(number.isFinite, isTrue, reason: '${buddy.who.name}, $when: $i');
  }
  expect(buddy.high.y, greaterThan(buddy.low.y));
}

/// Plays [play] on until nothing's happening, with a tap [after] so many
/// seconds wherever it waits for one, and says how long it took.
double _playOut(Play play, {double atMost = 30, double after = 0.3}) {
  final start = play.t;
  var waited = 0.0;
  while (play.busy || play.waiting) {
    waited = play.waiting ? waited + 1 / 60 : 0;
    if (waited > after) play.tapped();
    play.step(1 / 60);
    expect(play.t - start, lessThan(atMost), reason: 'it never ends');
    for (final buddy in play.who) {
      if (buddy.visible) _expectSound(buddy, 'at ${play.t}');
    }
  }
  return play.t - start;
}

class _Hauling extends ShutterStage {
  _Hauling(Who who) : super(random: math.Random(4)) {
    buddy = Buddy(who, random: random);
    play.who = [buddy];
    resized(const Size(412, 915));
  }

  late final Buddy buddy;

  @override
  Lens get lens => Lens(ox: w / 2, oy: h * 0.68, ppm: 185);

  /// Where the bar he pulls is, in metres.
  double get barAt => (lens.oy - bar.x) / lens.ppm;
}

/// Somebody breathing, who counts how often he's moved on.
class _Ticking extends Stage {
  _Ticking() : super(random: math.Random(1)) {
    play.who = [Buddy(Who.josh, random: random)];
  }

  int moves = 0;

  @override
  bool get mustRun => true;

  // He waves to nobody now and then, which doesn't keep him up.
  @override
  void everyStep(double h) {
    super.everyStep(h);
    _since += h;
    if (_since < 5) return;
    _since = 0;
    wake(0.4, true);
  }

  double _since = 0;

  @override
  Lens get lens => const Lens(ox: 100, oy: 200, ppm: 100);

  @override
  void advance(double dt, Offset origin) {
    moves++;
    super.advance(dt, origin);
  }
}

void main() {
  test('a spring goes a little past, then rests where it was sent', () {
    final spring = Spring(0, 20, 0.4)..to(1);
    var furthest = 0.0;
    for (var i = 0; i < 480; i++) {
      spring.step(1 / 240);
      furthest = math.max(furthest, spring.x);
    }
    expect(furthest, inInclusiveRange(1.1, 1.4));
    expect(spring.x, closeTo(1, 0.001));
    expect(spring.v, closeTo(0, 0.01));
  });

  group('jumping', () {
    for (final who in Who.values) {
      test('${who.name} lands where he meant to, and squashes', () {
        final buddy = Buddy(who, random: math.Random(1))..jump(0.3, 0.5);
        expect(buddy.air, isTrue);
        var highest = 0.0;
        var flattest = 1.0;
        for (var i = 0; i < 480; i++) {
          buddy.step(1 / 240);
          highest = math.max(highest, buddy.y);
          flattest = math.min(flattest, buddy.sp.squash.x);
        }
        expect(highest, closeTo(0.3, 0.02));
        expect(buddy.air, isFalse);
        expect(buddy.y, closeTo(0, 0.001));
        expect(buddy.x, closeTo(0.5, 0.01));
        expect(flattest, lessThan(0.95));
        _expectSound(buddy, 'after a jump');
      });
    }
  });

  group('the scenes play to the end', () {
    test('the treadmill: every line in order, and the belt speeds up', () {
      final play = Play();
      final josh = Buddy(Who.josh, random: math.Random(2));
      final jeet = Buddy(Who.jeet, random: math.Random(3))..visible = false;
      final mill = Mill();
      final fx = Fx(random: math.Random(4));
      play.who = [josh, jeet];
      final cues = <Cue>[];
      play.go(millScene(play, josh, jeet, mill, fx, cues.add));
      expect(_playOut(play), inInclusiveRange(10, 22));
      expect(
        cues.where((c) => c.words.isNotEmpty),
        Cue.values.where((c) => c.words.isNotEmpty),
      );
      expect(mill.speed, 20);
      expect(jeet.visible, isTrue);
    });

    test('the push: Josh ends up off the screen, and Jeet in the middle', () {
      final play = Play();
      final josh = Buddy(Who.josh, random: math.Random(2));
      final jeet = Buddy(Who.jeet, random: math.Random(3))..visible = false;
      play.who = [josh, jeet];
      final cues = <Cue>[];
      play.go(
        pushScene(play, josh, jeet, Fx(random: math.Random(4)), cues.add),
      );
      expect(_playOut(play), inInclusiveRange(3, 7));
      expect(cues, [Cue.start, Cue.hit, Cue.thud]);
      expect(josh.visible, isFalse);
      expect(josh.x, greaterThan(2));
      expect(jeet.x, closeTo(0, 0.1));
    });

    test('day 60: Josh leaves with his suitcase, and it\'s Jeet\'s turn', () {
      final play = Play();
      final josh = Buddy(Who.josh, random: math.Random(2));
      final jeet = Buddy(Who.jeet, random: math.Random(3));
      play.who = [josh, jeet];
      final cues = <Cue>[];
      play.go(
        sixtyScene(play, josh, jeet, Fx(random: math.Random(4)), cues.add),
      );
      expect(josh.gear, Gear.suitcase);
      expect(_playOut(play), inInclusiveRange(4, 9));
      expect(cues, [Cue.sixty, Cue.onABreak, Cue.slap, Cue.myTurn, Cue.done]);
      expect(josh.visible, isFalse);
      expect(jeet.visible, isTrue);
    });
  });

  group('a scene goes at the pace of whoever\'s watching', () {
    (Play, List<Cue>, Mill) start() {
      final play = Play();
      final josh = Buddy(Who.josh, random: math.Random(2));
      final jeet = Buddy(Who.jeet, random: math.Random(3))..visible = false;
      final mill = Mill();
      play.who = [josh, jeet];
      final cues = <Cue>[];
      play.go(
        millScene(
          play,
          josh,
          jeet,
          mill,
          Fx(random: math.Random(4)),
          (cue) => cue == Cue.hush ? null : cues.add(cue),
        ),
      );
      return (play, cues, mill);
    }

    void on(Play play, double seconds) {
      for (var t = 0.0; t < seconds; t += 1 / 60) {
        play.step(1 / 60);
        for (final buddy in play.who) {
          if (buddy.visible) _expectSound(buddy, 'at ${play.t}');
        }
      }
    }

    test('each line stays until there\'s a tap, however long that takes', () {
      final (play, cues, mill) = start();
      final lines = [
        [Cue.wantToGetFit],
        [Cue.haveToWork],
        [Cue.everyDay],
        [Cue.myBroIsRight],
        [Cue.hiImJeet],
        [Cue.sleepBetter],
        [Cue.moveEasier],
        [Cue.itsEasy],
        [Cue.beep, Cue.whoa],
      ];
      for (final (i, line) in lines.indexed) {
        on(play, 4);
        expect(cues, line, reason: 'scene $i');
        expect(play.waiting, isTrue);
        // Nobody stands frozen, and nothing else comes.
        on(play, 25);
        expect(cues, line, reason: 'scene $i, half a minute later');
        expect(play.waiting, isTrue);
        // The treadmill only speeds up with the tap that has Jeet lean on
        // it, and then it stays fast.
        expect(mill.speed, line.contains(Cue.whoa) ? 20 : 6);
        cues.clear();
        play.tapped();
      }
      on(play, 1);
      expect(play.busy || play.waiting, isFalse, reason: 'it\'s over');
    });

    test('two frames at the same moment change nothing', () {
      final (play, _, _) = start();
      on(play, 1);
      final before = play.t;
      play.step(0);
      expect(play.t, before);
      on(play, 0.5);
    });

    test('a double tap is one tap, and an early one is kept', () {
      final (play, cues, _) = start();
      on(play, 4);
      play.tapped();
      on(play, 0.1);
      play.tapped();
      on(play, 6);
      expect(cues, [Cue.wantToGetFit, Cue.haveToWork]);

      // Halfway through a line, it's for when that's been said; and however
      // many there are, for no more than that.
      play.tapped();
      on(play, 0.5);
      for (var i = 0; i < 3; i++) {
        play.tapped();
        on(play, 0.1);
      }
      on(play, 8);
      expect(cues.skip(2), [Cue.everyDay, Cue.myBroIsRight]);
      expect(play.waiting, isTrue);
    });

    test('Jeet\'s hand hangs over the buttons, clear of his face', () {
      final (play, cues, _) = start();
      while (!play.waiting || cues.last != Cue.itsEasy) {
        if (play.waiting) play.tapped();
        on(play, 0.1);
        expect(play.t, lessThan(60));
      }
      final jeet = play.who[1];
      final shape = jeet.shape;
      for (var i = 0; i < 240; i++) {
        on(play, 1 / 60);
        final hand = jeet.hands[0].p;
        expect(hand.y, greaterThan(1.14 + shape.armRadius.z));
        // Where his arm is by the time it's as high as his eye.
        final eye = jeet.body(-shape.eyeX, shape.eyeY, 0.25);
        final from = jeet.body(-shape.shoulder.x, shape.shoulder.y, 0);
        final up = (eye.y - from.y) / (hand.y - from.y);
        final arm = from.x + (hand.x - from.x) * limit(up, 0, 1);
        expect(arm + shape.armRadius.y, lessThan(eye.x - 0.057));
      }
    });

    test('at top speed it always stops, however quick the taps', () {
      final (play, cues, mill) = start();
      while (!cues.contains(Cue.whoa)) {
        play.tapped();
        on(play, 0.2);
        expect(play.t, lessThan(60));
      }
      // Tapped all the way up to 20, it stops there all the same...
      while (!play.waiting) {
        play.tapped();
        on(play, 1 / 60);
        expect(play.t, lessThan(60), reason: 'it never stopped');
      }
      expect(mill.speed, 20);
      play.tapped();
      on(play, 0.2);
      expect(play.waiting, isTrue);
      on(play, 20);
      expect(play.waiting, isTrue);
      // ...and goes on with the next tap.
      play.tapped();
      on(play, 0.1);
      expect(play.waiting, isFalse);
    });

    test('with less motion it doesn\'t wait at all', () {
      final (play, cues, _) = start();
      play.settle(40);
      expect(cues.last, Cue.whoa);
      expect(play.waiting, isFalse);
    });
  });

  group('pulling the app down', () {
    for (final who in Who.values) {
      for (final heaves in [0, 1, 2]) {
        test('${who.name}, $heaves heaves: his hands never leave the bar', () {
          final stage = _Hauling(who);
          final buddy = stage.buddy;
          stage.play.go(stage.haul(buddy, heaves: heaves));
          var held = 0;
          while (!stage.landed) {
            stage.play.step(1 / 120);
            expect(stage.play.t, lessThan(6));
            if (!buddy.hands.every((h) => h.stick)) continue;
            held++;
            for (final hand in buddy.hands) {
              expect(hand.p.y, closeTo(stage.barAt - 0.035, 0.03));
            }
            // And the rest of him hangs under it.
            expect(buddy.y, lessThan(stage.barAt - 0.9));
          }
          expect(held, greaterThan(40));
          expect(stage.bar.x, closeTo(stage.h, 4));
          stage.dispose();
        });
      }
    }
  });

  group('on the app\'s screens', () {
    void run(Stage stage, [double seconds = 2]) {
      for (var t = 0.0; t < seconds; t += 1 / 60) {
        stage.advance(1 / 60, Offset.zero);
        for (final buddy in stage.play.who) {
          if (buddy.visible) _expectSound(buddy, 'on $stage');
        }
      }
    }

    for (final who in Who.values) {
      test('${who.name} holds the edge he looks over', () {
        final stage = LedgeStage(who, random: math.Random(5))
          ..resized(const Size(380, 90))
          ..up();
        run(stage);
        expect(stage.buddy.gripping, isTrue);
        for (final hand in stage.buddy.hands) {
          expect(hand.p.y, closeTo(0.03, 0.02), reason: 'on the edge');
        }
        // Along it, a bite, a cheer, and away.
        stage.to(0.9);
        run(stage);
        expect(stage.buddy.x * stage.ppm, closeTo(stage.x, 2));
        stage
          ..gulp()
          ..cheer();
        run(stage);
        stage.down();
        run(stage);
        expect(stage.buddy.y, lessThan(stage.buddy.floor - 0.8));
        stage.dispose();
      });

      test('${who.name} walks along the bar, and nobody\'s there before he '
          'comes in', () {
        final stage = StandStage(who, random: math.Random(6))
          ..at = 0.2
          ..resized(const Size(340, 180));
        expect(stage.buddy.visible, isFalse);
        stage.up();
        run(stage);
        expect(stage.buddy.visible, isTrue);
        stage.to(0.8);
        run(stage, 3);
        expect(stage.buddy.x * stage.ppm, closeTo(stage.x, 2));
        stage
          ..gulp()
          ..cheer();
        run(stage);
        stage.dispose();
      });

      // A page may show him before it knows its own size, or change it while
      // he's there: put somewhere at once, all of him goes.
      for (final (where, make) in <(String, BuddyStage Function())>[
        ('along the bar', () => StandStage(who, random: math.Random(8))),
        ('at an edge', () => LedgeStage(who, random: math.Random(8))),
        ('on the road', () => RoadStage(who, random: math.Random(8))),
        ('on his own', () => SoloStage(who, random: math.Random(8))),
      ]) {
        for (final early in [false, true]) {
          test('${who.name} $where, ${early ? 'before' : 'after'} the page is '
              'laid out: his legs never stretch', () {
            final stage = make()..at = 0.9;
            void look(String when) {
              for (var t = 0.0; t < 1; t += 1 / 60) {
                stage.advance(1 / 60, Offset.zero);
                final him = stage.buddy;
                for (final foot in him.feet) {
                  expect(
                    (foot.p.x - him.x).abs(),
                    lessThan(0.6),
                    reason: '$when, ${t.toStringAsFixed(2)} s in',
                  );
                }
              }
            }

            if (early) {
              stage
                ..up()
                ..advance(1 / 60, Offset.zero);
            }
            stage.resized(const Size(380, 560));
            if (!early) stage.up();
            look('coming in');
            stage.resized(const Size(300, 560));
            look('on a narrower page');
            stage.resized(const Size(600, 560));
            look('on a wider page');
            stage.dispose();
          });
        }
      }

      for (final act in SoloAct.values) {
        test('${who.name} on his own: ${act.name}', () {
          final stage = SoloStage(who, act: act, random: math.Random(7))
            ..resized(const Size(200, 190))
            ..up();
          run(stage, 4);
          stage.poke();
          run(stage, 1);
          stage.dispose();
        });
      }
    }
  });

  testWidgets('left alone he slows down, then stands still until a touch', (
    tester,
  ) async {
    final stage = _Ticking();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: GazeArea(child: StageView(stage: stage)),
      ),
    );
    Future<int> movesIn(int seconds) async {
      final before = stage.moves;
      for (var i = 0; i < seconds * 60; i++) {
        await tester.pump(const Duration(microseconds: 16667));
      }
      return stage.moves - before;
    }

    // Breathing: about half of the screen's frames.
    expect(await movesIn(4), inInclusiveRange(110, 130));
    await movesIn(18);
    expect(await movesIn(4), inInclusiveRange(50, 66));
    await movesIn(40);
    expect(await movesIn(2), 0);
    expect(tester.binding.hasScheduledFrame, isFalse);

    // Any touch, and he's back at full speed.
    await tester.tapAt(const Offset(50, 50));
    await tester.pump();
    expect(await movesIn(2), inInclusiveRange(110, 121));
    await tester.pumpWidget(const SizedBox());
    stage.dispose();
  });

  group('how sharp he\'s drawn', () {
    setUp(Sharpness.now.reset);
    tearDown(Sharpness.now.reset);

    test('it starts from how long he took to draw', () {
      Sharpness.now.begin(pixels: 160000, ms: 1);
      final quick = Sharpness.now.budget;
      Sharpness.now.begin(pixels: 160000, ms: 8);
      expect(Sharpness.now.budget, lessThan(quick));
      // A phone's clock can be off, or the chip half asleep.
      Sharpness.now.begin(pixels: 160000, ms: -3);
      expect(Sharpness.now.budget, inInclusiveRange(1e5, 3e6));
      Sharpness.now.begin(pixels: 160000, ms: 900);
      expect(Sharpness.now.budget, inInclusiveRange(1e5, 3e6));
    });

    test('small, he\'s always at his sharpest', () {
      expect(Sharpness.now.pick(90000), 1);
    });

    test('slow frames bring it down, smooth ones bring it back', () {
      const huge = 2.4e6;
      for (var i = 0; i < 40; i++) {
        Sharpness.now.pick(huge);
      }
      final before = Sharpness.now.budget;
      for (var i = 0; i < 40; i++) {
        Sharpness.now
          ..pace(34, 1000 / 60)
          ..pick(huge);
      }
      final slow = Sharpness.now.budget;
      expect(slow, lessThan(before));
      expect(Sharpness.now.pick(huge), greaterThanOrEqualTo(0.2));
      for (var i = 0; i < 400; i++) {
        Sharpness.now
          ..pace(16.6, 1000 / 60)
          ..pick(huge);
      }
      expect(Sharpness.now.budget, greaterThan(slow));
    });
  });

  group('the drawing code', () {
    // Git may end the lines Windows' way on this computer.
    String read(String name) =>
        File('shaders/$name').readAsStringSync().replaceAll('\r\n', '\n');
    final code = read('buddy.glsl');

    test('has the same measurements as BuddyShape', () {
      final start = code.indexOf('#ifdef JEET\nconst vec4');
      final both = code
          .substring(start, code.indexOf('#endif', start))
          .split('#else');
      for (final (who, text) in [(Who.jeet, both[0]), (Who.josh, both[1])]) {
        final shape = BuddyShape.of(who);
        List<double> of(String name) => [
          for (final number in RegExp(r'-?\d+(\.\d+)?').allMatches(
            RegExp('const \\w+ $name = (?:vec\\d)?([^;]+);')
                .firstMatch(text)!
                .group(1)!,
          ))
            double.parse(number.group(0)!),
        ];
        List<double> xyz(V3 v) => [v.x, v.y, v.z];
        final reason = who.name;
        expect(
          [...of('OUTLINE0'), ...of('OUTLINE1')],
          shape.outline,
          reason: reason,
        );
        expect(of('TOP'), [shape.top], reason: reason);
        expect(of('UNDER'), [shape.under], reason: reason);
        expect(of('DEPTH'), [shape.depth], reason: reason);
        expect(of('ARM_R'), xyz(shape.armRadius), reason: reason);
        expect(of('HAND'), [shape.handLength], reason: reason);
        final (hip, ankle) = shape.legRadius;
        expect(of('LEG'), [hip, ankle], reason: reason);
        expect(of('ANKLE'), [shape.ankle], reason: reason);
        expect(of('FOOT'), xyz(shape.foot), reason: reason);
        expect(of('TOE'), [shape.toe], reason: reason);
        expect(of('SHOULDER_BLEND'), [shape.shoulderBlend], reason: reason);
        expect(of('HIP_BLEND'), [shape.hipBlend], reason: reason);
        expect(of('EYE'), [shape.eyeX, shape.eyeY], reason: reason);
        expect(of('BAND'), [shape.bandY], reason: reason);
        expect(shape.bandHalf, 0.052, reason: 'BAND_HALF is for both');
      }
    });

    test('gets as many numbers as it asks for', () {
      final rows = RegExp(r'uniform vec4 U\[(\d+)\]').firstMatch(code)!;
      expect(Buddy(Who.josh).packed, hasLength(4 * int.parse(rows.group(1)!)));
    });

    test('has a version for each of them, with and without gear', () {
      for (final who in Who.values) {
        for (final gear in ['', '_gear']) {
          expect(
            read('${who.name}$gear.frag'),
            allOf(
              contains('#define ${who.name.toUpperCase()}\n'),
              gear.isEmpty ? isNot(contains('GEAR')) : contains('#define GEAR'),
              contains('#include "buddy.glsl"'),
            ),
          );
        }
      }
    });
  });
}
