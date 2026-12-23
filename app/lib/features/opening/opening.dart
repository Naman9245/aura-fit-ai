import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:aurafit/features/story/story_words.dart';
import 'package:clock/clock.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Every start of the app: the dot from the phone's launch screen jumps,
// lands as Josh (or Jeet, once he's taken over), and he pulls the app down.

/// The starting dot's radius on screen, in logical pixels. The phone's own
/// launch screen shows the same dot (res/drawable/launch_dot.xml), so the
/// hand-over to the app doesn't show.
const openingDotRadius = 11.0;

/// Which version of the opening plays as the app starts.
enum OpeningCut {
  /// The day's first open: with the app's name, and two heaves.
  full,

  /// Every other open: he lands, jumps and pulls, in about a second and a
  /// half.
  quick,
}

/// What plays as the app starts, and who's in it.
@immutable
class Opening {
  const Opening(this.cut, [this.who = Who.josh]);

  final OpeningCut cut;
  final Who who;

  /// The app coming down like a shutter, once.
  Shutter shutter() {
    final stage = OpeningStage(who, cut: cut);
    return Shutter(
      stage: stage,
      play: stage.begin,
      behind: OpeningName(shown: stage.named),
    );
  }
}

/// The full opening on the day's first open, the quick one after it.
OpeningCut openingCutFor(DateTime now, {required String? lastFullDay}) =>
    lastFullDay == _dayKey(now) ? OpeningCut.quick : OpeningCut.full;

String _dayKey(DateTime day) =>
    '${day.year}-${_two(day.month)}-${_two(day.day)}';

String _two(int n) => n.toString().padLeft(2, '0');

// Named afresh with each new opening, so the first start after an update
// plays all of it even if the old one already played that day.
const _lastFullKey = 'opening.full_shutter_day';

/// Which opening to play as the app starts, remembering a full one. It
/// never holds the app up: if the phone's settings can't be read quickly,
/// the quick one plays.
Future<Opening> openingForToday() async {
  const patience = Duration(milliseconds: 400);
  try {
    final settings = await SharedPreferences.getInstance().timeout(patience);
    final now = clock.now();
    final cut = openingCutFor(
      now,
      lastFullDay: settings.getString(_lastFullKey),
    );
    if (cut == OpeningCut.full) {
      settings.setString(_lastFullKey, _dayKey(now)).ignore();
    }
    // Once Josh has said goodbye, Jeet does the pulling.
    final jeet = settings.getBool('handover_seen') ?? false;
    return Opening(cut, jeet ? Who.jeet : Who.josh);
  } on Object catch (error) {
    debugPrint('AURA: the quick opening plays (${error.runtimeType})');
    return const Opening(OpeningCut.quick);
  }
}

/// The dot, then whoever it turns into, then the pull.
class OpeningStage extends ShutterStage {
  OpeningStage(Who who, {required this.cut, super.random}) {
    buddy = Buddy(who, random: random)..visible = false;
    play.who = [buddy];
  }

  final OpeningCut cut;
  late final Buddy buddy;

  /// The app's name is up.
  final ValueNotifier<bool> named = ValueNotifier(false);

  /// The dot's height over the floor in pixels, its size, and how squashed
  /// it is. Until it moves it's where the launch screen left it, from the
  /// very first frame. No size: it isn't there.
  double? _dotY;
  double _dotR = openingDotRadius;
  double _dotFlat = 1;

  double get _floor => (h * 0.685).roundToDouble();
  double get _start => _floor - h / 2;
  double get _ppm => math.min(190 * u, h * 0.215);

  @override
  Lens get lens => Lens(ox: w / 2, oy: _floor, ppm: _ppm);

  void begin() {
    play.go(_scene());
    wake();
  }

  Scene _scene() sync* {
    final full = cut == OpeningCut.full;
    final c = buddy;
    // It starts where the launch screen left it: the middle of the screen.
    final start = _start;
    // It waits for the phone to fade its launch screen away, or there would
    // be two of them for a moment.
    yield full ? 0.24 : 0.17;
    // And for him, or nobody would land: the first start after an update has
    // to build his drawing. But it never waits long.
    final late = play.t + 1.5;
    yield () => !BuddyArt.pending || play.t > late;
    for (var t = 0.0; t < 0.09; t += 1 / 240) {
      _dotFlat = lerp(1, 0.66, t / 0.09);
      yield 1 / 240;
    }
    // Up, over and down, coming nearer all the way.
    final up = 0.085 * h;
    final g = 7.2 * h;
    final speed = math.sqrt(2 * g * up);
    final time = speed / g + math.sqrt(2 * (up + start) / g);
    for (var t = 0.0; t < time; t += 1 / 240) {
      _dotY = start + speed * t - g * t * t / 2;
      _dotR = lerp(openingDotRadius, 0.23 * _ppm, math.pow(t / time, 1.6) + 0);
      final v = (speed - g * t).abs() / speed;
      _dotFlat = 1 + 0.16 * math.min(v, 1.6);
      yield 1 / 240;
    }

    // It lands as him: flat as a puddle, then springing up out of it.
    _dotR = 0;
    c.visible = true;
    c
      ..arms(Arms.up)
      ..mouth(Mouth.laugh)
      ..snap();
    c.sp.squash
      ..set(0.46)
      ..t = 1
      ..asBefore();
    c.sp.width
      ..set(1.24)
      ..to(1, 22, 0.36);
    fx
      ..land(0, 0, 1.25)
      ..puff(0, 0, 6);
    shake(0.55);
    thump();
    yield full ? 0.16 : 0.13;
    if (full) {
      named.value = true;
      c.eyes(Eyes.happy);
      yield* hop(
        c,
        h: 0.20,
        pre: 0.05,
        k: 0.80,
        arms: Arms.high,
        end: Arms.up,
        fx: fx,
      );
      yield 0.18;
      c
        ..eyes(Eyes.open)
        ..blink(0.05)
        ..mouth(Mouth.smile)
        ..arms(Arms.down, w: 18, z: 0.4);
      yield 0.14;
    }
    yield* haul(c, heaves: full ? 1 : 0);
  }

  @override
  void paintFront(Canvas canvas, Lens lens) {
    if (_dotR <= 0 || size.isEmpty) return;
    final r = _dotR;
    canvas
      ..save()
      ..translate(w / 2, _floor - (_dotY ?? _start))
      ..scale(1 / math.sqrt(_dotFlat), _dotFlat)
      ..drawCircle(Offset.zero, r, Paint()..color = AuraColors.volt)
      ..restore();
  }

  @override
  void dispose() {
    named.dispose();
    super.dispose();
  }
}

/// "AURA", as wide as the screen, over whoever's there.
class OpeningName extends StatelessWidget {
  const OpeningName({super.key, required this.shown});

  final ValueListenable<bool> shown;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final letters = AuraType.fit(
      'AURA',
      AuraType.wide,
      width: size.width - 44,
      max: 150,
    );
    return Padding(
      padding: EdgeInsets.only(top: size.height * 0.15),
      child: Align(
        alignment: Alignment.topCenter,
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (context, shown, _) => !shown
              ? const SizedBox.shrink()
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    BigWords(
                      'AURA',
                      style: AuraType.wide(
                        letters,
                        height: 1,
                        color: AuraColors.volt,
                      ),
                    ),
                    const SizedBox(height: 4),
                    BigWords(
                      'FIT AI',
                      wait: const Duration(milliseconds: 90),
                      style: AuraType.wide(
                        letters * 0.30,
                        height: 1.1,
                        color: AuraColors.ink,
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}
