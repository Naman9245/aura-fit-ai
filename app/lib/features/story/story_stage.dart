import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/scenes.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/opening/shutter.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Where the opening is looked at from.
enum StoryView { mill, hello, ledge, plan, push, ask }

/// The one stage the whole opening plays on, so Josh goes from the
/// treadmill to the glass, up behind the questions and back down beside the
/// plan without ever being swapped.
class StoryStage extends ShutterStage {
  StoryStage({super.random}) {
    clear();
    // Nobody's here until it starts.
    josh.visible = false;
  }

  late Buddy josh;
  late Buddy jeet;
  final Mill mill = Mill();

  // The view slides and grows on springs.
  final Spring _ox = Spring(0, 14, 0.85);
  final Spring oy = Spring(0, 14, 0.85);
  final Spring ppm = Spring(100, 14, 0.85);

  /// How far below its place the questions' page is.
  final Spring sheet = Spring(1200, 15, 0.74);

  bool millOn = false;

  /// Josh is on his way to the glass, in front of everything.
  bool flying = false;
  Lens? flight;

  /// Josh is behind the questions' page: only his hands come over it.
  bool behindPage = false;

  /// Jeet is behind the streak's page, up to his knees.
  bool behindAsk = false;

  /// The view he's drawn from now.
  StoryView view = StoryView.hello;

  /// The space the phone's own bars take at the top and the bottom.
  EdgeInsets insets = EdgeInsets.zero;

  /// The number on the treadmill, and whether it makes way for Jeet.
  final ValueNotifier<(int, bool)> dial = ValueNotifier((6, false));

  /// How see-through the scene is, and how fast it goes.
  double alpha = 1;
  double fade = 0;

  /// How much lower a short question's page sits, so more of him shows. Under
  /// 0 it's higher, to fit a long one on a small phone.
  double low = 0;

  /// The top of the streak's page.
  double askTop = 0;

  /// The big card's place on the plan.
  Rect planCard = Rect.zero;

  static ui.Image? _back;
  static ui.Image? _front;

  /// The treadmill's two halves, behind Josh and in front of him.
  static Future<void> loadMill() async {
    if (_back != null && _front != null) return;
    Future<ui.Image> image(String name) async {
      final data = await rootBundle.load('assets/buddies/$name.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    }

    final (back, front) = await (image('mill_back'), image('mill_front')).wait;
    _back = back;
    _front = front;
  }

  /// The top of the questions' page.
  double get pageTop =>
      limit((h - insets.top) * 0.255, 150, 226).roundToDouble() + insets.top;

  /// Pixels in a metre when he's behind the page: as much of him as fits
  /// under the progress bar.
  double get ledgePpm => ledgePpmAt(low);

  double ledgePpmAt(double low) => limit(
    (pageTop + low - insets.top - 54) / (josh.shape.top - cutOf(josh)),
    100,
    258 * u,
  );

  /// How far up the page may go on a short screen: he's small then, but his
  /// face is still over it.
  double get highest => math.min(0, insets.top + 126 - pageTop);

  /// How low something can hang over the treadmill and still be clear of the
  /// two of them, hands up and all.
  double get overHeads {
    final (_, floor, metre) = _view(StoryView.mill);
    return floor - 1.72 * metre;
  }

  /// Where the good reasons to get fit are stacked from.
  double get perksTop => math.max(h * 0.056, insets.top + 8);

  /// How many of them fit over what Jeet's saying, three lines of it.
  int get perksFit =>
      ((over(jeet).dy - 164 * u - perksTop + 9) / 55).floor().clamp(1, 3);

  (double, double, double) _view(StoryView view) => switch (view) {
    StoryView.mill => ((w - 390 * u) / 2 + 146 * u, h * 0.725, 122 * u),
    StoryView.hello => (
      w / 2,
      math.max(h * 0.335, 214 + insets.top) + 1.40 * 359 * u,
      359 * u,
    ),
    StoryView.ledge => (0, pageTop + low, ledgePpm),
    StoryView.plan => (
      planCard.left + planCard.width * 0.745,
      planCard.bottom - 22,
      math.min(planCard.height * 0.485, 176) / josh.shape.top,
    ),
    StoryView.push => (w / 2, h * 0.855, math.min(150 * u, h * 0.172)),
    StoryView.ask => (
      w / 2,
      askTop + 50 * u,
      math.min(178 * u, (askTop - insets.top - 34) / 1.40),
    ),
  };

  @override
  Lens get lens => Lens(
    ox: _ox.x,
    oy: oy.x,
    ppm: ppm.x,
    alpha: alpha,
    clip: behindPage
        ? pageTop + sheet.x
        : behindAsk
        ? askTop
        : null,
  );

  @override
  void leftTheFloor() => behindAsk = false;

  @override
  void resized(Size size) {
    final first = this.size.isEmpty;
    super.resized(size);
    // A window that changes size, like a split screen, keeps its scene.
    if (!first) jumpTo(view);
  }

  @override
  Lens lensOf(Buddy buddy, Lens view) =>
      buddy == josh && flight != null ? flight! : view;

  /// Looks from [view] at once.
  void jumpTo(StoryView view) {
    this.view = view;
    final (x, y, p) = _view(view);
    _ox.set(x);
    oy.set(y);
    ppm.set(p);
  }

  /// Looks from [view] without anyone moving on the screen; then whoever's
  /// here goes to his new floor.
  void rebase(StoryView view, [double quick = 17, double calm = 0.95]) {
    this.view = view;
    final (x, y, p) = _view(view);
    final m = ppm.x;
    final by = V3((_ox.x - x) / m, (y - oy.x) / m, 0);
    for (final c in play.who) {
      if (!c.visible) continue;
      c.sp.x
        ..x += by.x
        ..t = c.sp.x.x;
      c.sp.y
        ..x += by.y
        ..t = c.sp.y.x;
      for (final limb in [...c.hands, ...c.feet]) {
        limb.p += by;
      }
    }
    _ox.set(x);
    oy.set(y);
    ppm.to(p, quick, calm);
  }

  /// Puts the view exactly where [flight] was.
  void takeFlight() {
    final f = flight!;
    flight = null;
    _ox.set(f.ox);
    oy.set(f.oy);
    ppm.set(f.ppm);
  }

  /// Jumps to a floor above or below, going [height] over it. The seconds
  /// it takes.
  double leap(Buddy c, double height, [double? x]) {
    final rise = math.max(0.02, c.floor + height - c.sp.y.x);
    final up = math.sqrt(2 * rise / c.gravity);
    final time = up + math.sqrt(2 * height / c.gravity);
    c.jump(rise);
    if (x != null) c.sp.x.to(x, 5.2 / time, 1);
    return time;
  }

  /// A little hop, then down to his floor.
  void drop(Buddy c, [double speed = 2.2, double? x]) {
    c.jump(speed * speed / 2 / c.gravity);
    if (x != null) c.sp.x.to(x, 12, 1);
  }

  /// Where a point of the scene is on the screen.
  Offset place(double x, double y) {
    final v = play.lens(lens);
    return Offset(v.ox + x * v.ppm, v.oy - y * v.ppm);
  }

  /// Just over his head: where his words come from.
  Offset over(Buddy c) => place(
    c.sp.x.t + (c == josh ? 0.02 : 0),
    c.floor + c.shape.top + (c == josh ? 0.20 : 0.14),
  );

  @override
  void everyStep(double h) {
    super.everyStep(h);
    for (final s in [_ox, oy, ppm, sheet]) {
      s.step(h);
    }
    mill.step(h, play.t);
    if (fade > 0) alpha = math.max(0, alpha - fade * h);
    final speed = mill.speed.round();
    dial.value = (speed, jeet.visible && speed <= 6);
  }

  @override
  void dispose() {
    dial.dispose();
    super.dispose();
  }

  /// Everyone and everything back to the start.
  void clear() {
    play.stop();
    play.camX.set(0);
    play.camY.set(0);
    play.zoom.set(1);
    play
      ..kick = 0
      ..rate = 1;
    fx.clear();
    low = 0;
    millOn = flying = behindPage = behindAsk = pulling = landed = false;
    flight = null;
    alpha = 1;
    fade = 0;
    sheet.set(h);
    josh = Buddy(Who.josh, random: random);
    jeet = Buddy(Who.jeet, random: random)..visible = false;
    play.who = [josh, jeet];
  }

  // ---- the treadmill ----

  static const _backBox = Rect.fromLTWH(-0.9091, -0.327, 1.9639, 0.601);
  static const _frontBox = Rect.fromLTWH(0.0716, -1.1636, 1.1298, 1.3413);

  void _part(Canvas canvas, Lens v, ui.Image? image, Rect box) {
    if (image == null) return;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(
        v.ox + box.left * v.ppm + mill.jx,
        v.oy + box.top * v.ppm + mill.jy,
        box.width * v.ppm,
        box.height * v.ppm,
      ),
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(0, 0, 0, v.alpha.clamp(0, 1)),
    );
  }

  void _millBack(Canvas canvas, Lens v) {
    _part(canvas, v, _back, _backBox);
    // The lines on the belt run back as it turns.
    final cos = math.cos(38 * rad);
    final sin = math.sin(38 * rad);
    Offset at(double x, double z) => Offset(
      v.ox + (cos * x + sin * z) * v.ppm + mill.jx,
      v.oy - (0.166 - (cos * z - sin * x) * 0.087) * v.ppm + mill.jy,
    );
    final line = Paint()
      ..color = Color.fromRGBO(150, 164, 214, 0.42 * v.alpha.clamp(0, 1))
      ..strokeWidth = math.max(1.2, 0.013 * v.ppm);
    for (var z = 0.68 - mill.roll; z > -0.88; z -= 0.3) {
      canvas.drawLine(at(-0.33, z), at(0.33, z), line);
    }
  }

  void _millFront(Canvas canvas, Lens v) {
    _part(canvas, v, _front, _frontBox);
    // The speed, in the middle of its little screen.
    final size = 0.160 * v.ppm;
    final number = TextPainter(
      text: TextSpan(
        text: '${mill.speed.round()}',
        style: AuraType.wide(
          size,
          color: AuraColors.white.withValues(alpha: v.alpha.clamp(0, 1)),
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas
      ..save()
      ..translate(
        v.ox + 0.795 * v.ppm + mill.jx,
        v.oy - 0.968 * v.ppm + mill.jy,
      )
      ..transform(
        Matrix4(
          1,
          -0.024,
          0,
          0, //
          -0.38,
          1,
          0,
          0,
          0,
          0,
          1,
          0,
          0,
          0,
          0,
          1,
        ).storage,
      );
    // Digits stand on the line, so their middle isn't the line's.
    final middle =
        number.computeDistanceToActualBaseline(TextBaseline.alphabetic) -
        0.337 * size;
    number.paint(canvas, Offset(-number.width / 2, -middle));
    canvas.restore();
    number.dispose();
  }

  @override
  void paintBehind(Canvas canvas, Lens lens) {
    if (!millOn || lens.alpha <= 0) return;
    _millBack(canvas, lens);
    if (flying) _millFront(canvas, lens);
  }

  /// Jeet's hand is on it, for all to see. Josh is behind it until he flies.
  @override
  void paintUnder(Canvas canvas, Lens lens, Buddy buddy) {
    if (identical(buddy, jeet)) _millOver(canvas, lens);
  }

  @override
  void paintFront(Canvas canvas, Lens lens) {
    if (!jeet.visible) _millOver(canvas, lens);
  }

  void _millOver(Canvas canvas, Lens lens) {
    if (millOn && !flying && lens.alpha > 0) _millFront(canvas, lens);
  }
}
