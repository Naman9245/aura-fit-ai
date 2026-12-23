import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:aurafit/buddies/moves.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/buddies/shape.dart';
import 'package:aurafit/buddies/stage.dart';
import 'package:aurafit/buddies/stages.dart';
import 'package:aurafit/core/format.dart';
import 'package:aurafit/core/theme/aura_colors.dart';
import 'package:aurafit/core/theme/aura_type.dart';
import 'package:aurafit/features/progress/streak.dart';
import 'package:aurafit/widgets/buddy_host.dart';
import 'package:aurafit/widgets/cards.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:aurafit/widgets/says.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The road's shape: along, up and round, along, up and round, along. Drawn
/// for a card 388 wide, and stretched to the one it's on.
class RoadShape {
  RoadShape(this.width, this.who) {
    final k = width / 388;
    final path = Path()
      ..moveTo(48, 500)
      ..lineTo(300, 500)
      ..arcToPoint(
        const Offset(300, 380),
        radius: const Radius.circular(60),
        clockwise: false,
      )
      ..lineTo(84, 380)
      ..arcToPoint(const Offset(84, 260), radius: const Radius.circular(60))
      ..lineTo(268, 260);
    this.path = path.transform(Matrix4.diagonal3Values(k, 1, 1).storage);
    metric = this.path.computeMetrics().first;
    final marks = who == Who.josh ? joshRoad : jeetRoad;
    nodes = {
      for (final (i, day) in marks.indexed)
        day: Offset(_places[i].dx * k, _places[i].dy),
    };
    final from = who == Who.josh ? 1 : jeetFromDay;
    _keys = [
      (from.toDouble(), 0),
      for (final MapEntry(key: day, value: place) in nodes.entries)
        (day.toDouble(), near(place)),
    ];
    // Round the first bend the days go by evenly.
    if (who == Who.josh) {
      _keys.insert(3, (14, near(Offset(232 * k, 380))));
    }
  }

  static const height = 560.0;
  static const _places = [
    Offset(148, 500), Offset(258, 500), Offset(118, 380), //
    Offset(118, 260), Offset(268, 260),
  ];

  final double width;
  final Who who;
  late final Path path;
  late final PathMetric metric;

  /// Where each mark on the road is.
  late final Map<int, Offset> nodes;
  late final List<(double, double)> _keys;

  double get length => metric.length;
  int get lastDay => _keys.last.$1.round();

  Offset at(double along) =>
      metric.getTangentForOffset(along.clamp(0.0, length))!.position;

  /// Which way the road goes there: 1 is right, -1 left.
  double heading(double along) =>
      metric.getTangentForOffset(along.clamp(0.0, length))!.vector.dx;

  /// The place on the road nearest [point], from [from] to [to] along it.
  double near(Offset point, {double from = 0, double? to}) {
    var best = from;
    var least = double.infinity;
    for (var l = from; l <= (to ?? length); l += 3) {
      final d = (at(l) - point).distanceSquared;
      if (d < least) {
        least = d;
        best = l;
      }
    }
    return best;
  }

  /// How far along the road [day] is.
  double alongFor(int day) {
    for (var i = 1; i < _keys.length; i++) {
      if (day > _keys[i].$1) continue;
      final (d0, l0) = _keys[i - 1];
      final (d1, l1) = _keys[i];
      return lerp(l0, l1, limit((day - d0) / (d1 - d0), 0, 1));
    }
    return _keys.last.$2;
  }

  /// The day [along] the road.
  int dayAt(double along) {
    for (var i = 1; i < _keys.length; i++) {
      if (along > _keys[i].$2) continue;
      final (d0, l0) = _keys[i - 1];
      final (d1, l1) = _keys[i];
      return lerp(d0, d1, (along - l0) / math.max(1, l1 - l0)).round();
    }
    return lastDay;
  }
}

/// Josh or Jeet on the road, and Jeet waiting at the end of Josh's.
class RoadStage extends BuddyStage {
  RoadStage(super.who, {super.random}) {
    buddy.follow = 1;
    ppm = (buddy.josh ? 104 : 118) / buddy.shape.top;
    if (who == Who.josh) {
      waiting = Buddy(Who.jeet, random: random)
        ..alpha = 0.34
        ..arms(Arms.hips)
        ..turn(-16)
        ..look(-0.5, -0.4)
        ..mouth(Mouth.smile);
      play.who = [waiting!, buddy];
    }
  }

  late final double ppm;
  Buddy? waiting;
  RoadShape? road;
  double along = 0;

  Who get who => buddy.who;

  @override
  double xOf(double at) => road?.at(along).dx ?? 0;

  @override
  Lens get lens => Lens(
    ox: 0,
    oy: RoadShape.height,
    ppm: ppm,
    shadow: 0.6,
    alpha: limit(fade.x, 0, 1),
  );

  @override
  Rect get area => Offset.zero & size;

  @override
  void resized(Size size) {
    super.resized(size);
    final day = road?.dayAt(along);
    road = RoadShape(size.width, who);
    if (day != null) along = road!.alongFor(day);
    stand(along);
    final jeet = waiting;
    if (jeet == null) return;
    final end = road!.nodes[jeetFromDay]!;
    jeet
      ..frozen = false
      ..floor = (RoadShape.height - end.dy + 14) / ppm;
    jeet.sp.x.set((size.width * 0.875) / ppm);
    jeet.sp.y.set(jeet.floor);
    jeet
      ..snap()
      ..pack()
      ..frozen = true;
  }

  /// Puts him [along] the road, at once.
  void stand(double along) {
    this.along = along;
    final p = road!.at(along);
    final y = (RoadShape.height - p.dy + 7) / ppm;
    buddy.floor = y;
    buddy.sp.x.set(p.dx / ppm);
    buddy.sp.y.set(y);
  }

  @override
  void up() {
    if (isUp) return;
    isUp = true;
    play
      ..stop()
      ..go(_enter());
    wake();
  }

  Scene _enter() sync* {
    final c = buddy
      ..visible = true
      ..steps(null)
      ..drive = 0;
    fade.set(1);
    final floor = c.floor;
    c.sp.y.set(floor + 1.3);
    c
      ..snap()
      ..air = true
      ..fall = -2
      ..arms(Arms.high, w: 24, z: 0.4)
      ..mouth(Mouth.laugh);
    yield () => !c.air;
    fx.land(c.x, floor, 0.8);
    c.arms(Arms.up);
    yield 0.14;
    c
      ..arms(Arms.down, w: 18, z: 0.4)
      ..mouth(Mouth.smile);
    yield* wave(c, 0, 2);
    c.arms(Arms.down, w: 18, z: 0.4);
  }

  @override
  void down() {
    isUp = false;
    play.stop();
    fade.t = 0;
    wake();
  }

  /// He starts running along the road under a finger.
  void lift() {
    play.stop();
    buddy
      ..air = false
      ..mouth(Mouth.laugh)
      ..steps(_run);
    wake();
  }

  Gait get _run => Gait(
    cadence: 4.2,
    stride: 0.16,
    lift: 0.15,
    bob: 0.05,
    duty: 0.46,
    press: 0.05,
    sway: 6,
  );

  /// Follows a finger to [to].
  void walk(double to) {
    final way = road!.heading(to) * signOf(to - along);
    buddy.turn(way * 44);
    stand(to);
    wake();
  }

  void rest() {
    buddy
      ..steps(null)
      ..turn(0)
      ..arms(Arms.down)
      ..mouth(Mouth.smile);
    wake();
  }

  void cheer() {
    if (!isUp || buddy.gait != null || buddy.air) return;
    play.go(_cheer(buddy));
    wake();
  }

  Scene _cheer(Buddy c) sync* {
    c
      ..mouth(Mouth.laugh)
      ..eyes(Eyes.happy);
    yield* hop(c, h: 0.22, pre: 0.07, k: 0.76, arms: Arms.high, fx: fx);
    yield 0.12;
    yield* calmDown();
  }

  /// Jeet comes alive for a moment, to say see you soon.
  void greet() {
    final jeet = waiting;
    if (jeet == null) return;
    jeet
      ..frozen = false
      ..alpha = 1;
    play.go(_hello(jeet));
    wake(3);
  }

  Scene _hello(Buddy jeet) sync* {
    jeet
      ..turn(-10)
      ..look(-0.4, 0)
      ..mouth(Mouth.laugh);
    yield* hop(jeet, h: 0.16, pre: 0.06, k: 0.8, fx: fx);
    yield* wave(jeet, 0);
    jeet
      ..arms(Arms.hips, w: 18, z: 0.4)
      ..mouth(Mouth.smile);
    yield 1;
    for (var i = 0; i < 12; i++) {
      jeet.alpha = 1 - 0.66 * (i + 1) / 12;
      yield 0.03;
    }
    jeet.frozen = true;
  }
}

/// The road to day 60, or the new one Jeet is on: the streak in big
/// numbers, and whoever's here on the day it's at. Hold him and walk him
/// along to see what's coming.
class RoadCard extends StatefulWidget {
  const RoadCard({
    super.key,
    required this.who,
    required this.streak,
    required this.today,
  });

  final Who who;
  final int streak;
  final DateTime today;

  @override
  State<RoadCard> createState() => _RoadCardState();
}

class _RoadCardState extends State<RoadCard>
    with SingleTickerProviderStateMixin
    implements StageGuest {
  late RoadStage _stage = RoadStage(widget.who);

  @override
  BuddyStage get stage => _stage;
  @override
  bool shown = false;
  @override
  bool get stepsAside => true;

  @override
  void settle() {
    if (shown && !StageHand.isAway) {
      _stage.up();
    } else if (shown) {
      _stage.down();
    } else {
      _stage
        ..isUp = false
        ..play.stop();
    }
  }

  @override
  Offset? get mouth {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return null;
    return box.localToGlobal(_stage.mouthAt);
  }

  @override
  void initState() {
    super.initState();
    StageHand.join(this);
  }

  late final AnimationController _back = AnimationController(vsync: this)
    ..addListener(_running);
  double _from = 0;
  double _home = 0;

  /// The day under him while he's walked along.
  int? _under;
  String? _says;
  bool _moved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = TickerMode.valuesOf(context).enabled;
    if (now == shown) return;
    shown = now;
    settle();
  }

  @override
  void didUpdateWidget(RoadCard old) {
    super.didUpdateWidget(old);
    if (old.who != widget.who) {
      final before = _stage;
      _stage = RoadStage(widget.who)..up();
      WidgetsBinding.instance.addPostFrameCallback((_) => before.dispose());
    } else if (old.streak != widget.streak && _under == null) {
      _home = _stage.road?.alongFor(widget.streak) ?? 0;
      if (_stage.road != null) _stage.stand(_home);
    }
  }

  @override
  void dispose() {
    StageHand.quit(this);
    _back.dispose();
    _stage.dispose();
    super.dispose();
  }

  void _running() {
    final to = lerp(_from, _home, Curves.easeInOutCubic.transform(_back.value));
    _stage.walk(to);
    setState(() => _under = _stage.road!.dayAt(to));
  }

  void _grab() {
    _back.stop();
    _moved = false;
  }

  void _drag(Offset at) {
    final road = _stage.road!;
    final to = road.near(
      at + const Offset(0, 34),
      from: math.max(0, _stage.along - 90),
      to: math.min(road.length, _stage.along + 90),
    );
    if (!_moved) {
      if ((to - _stage.along).abs() < 4) return;
      _moved = true;
      _stage.lift();
    }
    final day = road.dayAt(to);
    if (day != _under) HapticFeedback.selectionClick().ignore();
    _stage.walk(to);
    setState(() {
      _under = day;
      _says = null;
    });
  }

  Future<void> _drop() async {
    if (!_moved) return _stage.cheer();
    final road = _stage.road!;
    _from = _stage.along;
    _home = road.alongFor(widget.streak);
    final met =
        widget.who == Who.josh &&
        widget.streak < jeetFromDay &&
        _from > road.length - 60;
    if (met) {
      _stage
        ..rest()
        ..greet();
      setState(() => _says = 'See you on day 60!');
      await Future<void>.delayed(const Duration(milliseconds: 1500));
      if (!mounted) return;
      setState(() => _says = null);
    }
    if (motionOff(context)) {
      _stage
        ..stand(_home)
        ..rest();
      setState(() => _under = null);
      return;
    }
    _stage.lift();
    await _back
        .animateTo(
          1,
          duration: Duration(
            milliseconds: ((_from - _home).abs() * 1.7).clamp(200, 900).round(),
          ),
        )
        .orCancel
        .then<void>((_) {}, onError: (Object _) {});
    if (!mounted || _back.value < 1) return;
    _back.value = 0;
    _stage.rest();
    setState(() {
      _under = null;
      _says = 'Back to today!';
    });
    await Future<void>.delayed(const Duration(milliseconds: 1800));
    if (mounted) setState(() => _says = null);
  }

  String get _line {
    final under = _under;
    final streak = widget.streak;
    if (under != null && under > streak) {
      final on = DateTime(
        widget.today.year,
        widget.today.month,
        widget.today.day + under - streak,
      );
      return 'by ${formatDayMonth(on)}, if you log every day';
    }
    if (widget.who == Who.jeet) {
      return 'Josh is on a break. A new road starts from here.';
    }
    if (streak == 0) return 'Log a meal or a workout to start the road.';
    final left = jeetFromDay - streak;
    if (left <= 0) return 'Josh’s last day. Jeet is here!';
    return left == 1
        ? '1 day until Jeet takes over'
        : '$left days until Jeet takes over';
  }

  @override
  Widget build(BuildContext context) {
    final day = _under ?? widget.streak;
    // Nothing logged yet: it's the first day, not a nought.
    final first = day == 0;
    final number = first ? '1' : '$day';
    return AuraCard(
      radius: 36,
      padding: EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, box) {
          final width = box.maxWidth;
          final size = Size(width, RoadShape.height);
          if (_stage.size != size) {
            _stage.resized(size);
            _home = _stage.road!.alongFor(widget.streak);
            _stage.stand(_home);
          }
          final road = _stage.road!;
          final here = road.at(_stage.along);
          final k = width / 388;
          final numberSize = AuraType.fit(
            number,
            AuraType.tall,
            width: 158 * k,
            max: 178,
          );
          return SizedBox(
            height: 578,
            child: Stack(
              children: [
                Positioned(
                  left: 18,
                  top: 16,
                  child: Semantics(
                    label: first ? 'Day 1' : '$day-day streak',
                    excludeSemantics: true,
                    child: Text(
                      number,
                      textScaler: TextScaler.noScaling,
                      style: AuraType.tall(
                        numberSize,
                        color: AuraColors.volt,
                        height: 0.8,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 184 * k,
                  top: 22,
                  width: 118 * k,
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ExcludeSemantics(
                          child: Text(
                            first ? 'day\none' : 'day\nstreak',
                            style: AuraType.wide(15.5, height: 1.25),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          _line,
                          style: AuraType.body(
                            14,
                            weight: FontWeight.w600,
                            height: 1.35,
                            color: AuraColors.soft,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned.fill(
                  bottom: 18,
                  child: ExcludeSemantics(
                    child: CustomPaint(
                      painter: _RoadPainter(road, _stage.along),
                    ),
                  ),
                ),
                for (final MapEntry(key: mark, value: place)
                    in road.nodes.entries)
                  Positioned(
                    left: place.dx - 19,
                    top: place.dy - 19,
                    child: _Node(day: mark, on: mark <= day),
                  ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: RoadShape.height,
                  child: StageView(stage: _stage),
                ),
                Positioned(
                  left: here.dx - 52,
                  top: here.dy - 108,
                  width: 104,
                  height: 116,
                  child: Semantics(
                    button: true,
                    label:
                        '${widget.who.label}, on day $day. Drag him along '
                        'to see what’s coming',
                    child: RawGestureDetector(
                      behavior: HitTestBehavior.opaque,
                      gestures: {
                        _HoldRecognizer:
                            GestureRecognizerFactoryWithHandlers<
                              _HoldRecognizer
                            >(_HoldRecognizer.new, (hold) {
                              hold
                                ..onTap = _stage.cheer
                                ..onHold = _grab
                                ..onMove = _dragTo
                                ..onLet = _drop;
                            }),
                      },
                    ),
                  ),
                ),
                if (_says != null)
                  SaysBeside(
                    text: _says!,
                    x: _says!.startsWith('See') ? width * 0.86 : here.dx,
                    reach: _stage.ppm * 0.66,
                    bottom:
                        578 - (_says!.startsWith('See') ? 178 : here.dy - 44),
                    width: width,
                    maxWidth: 150,
                    color: AuraColors.white,
                  ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 14,
                  child: Text(
                    widget.who == Who.jeet
                        ? 'A missed day only pauses the road, and Jeet stays.'
                        : 'A day counts when you log a meal or a workout. '
                              'Missing one only pauses it.',
                    style: AuraType.body(
                      14,
                      height: 1.35,
                      color: AuraColors.soft,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _dragTo(Offset global) {
    final box = context.findRenderObject()! as RenderBox;
    _drag(box.globalToLocal(global));
  }
}

class _Node extends StatelessWidget {
  const _Node({required this.day, required this.on});

  final int day;
  final bool on;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedContainer(
      duration: motionOff(context)
          ? Duration.zero
          : const Duration(milliseconds: 300),
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? AuraColors.volt : AuraColors.white,
        border: Border.all(
          color: on ? AuraColors.white : AuraColors.mist,
          width: on ? 3 : 2,
        ),
      ),
      child: Text(
        '$day',
        textScaler: TextScaler.noScaling,
        style: AuraType.tall(
          day > 99 ? 14 : 16,
          color: on ? AuraColors.white : AuraColors.soft,
          height: 1,
        ),
      ),
    ),
  );
}

class _RoadPainter extends CustomPainter {
  const _RoadPainter(this.road, this.along);

  final RoadShape road;
  final double along;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AuraColors.white;
    canvas
      ..drawPath(road.path, line)
      ..drawPath(
        road.metric.extractPath(0, math.max(0.1, along)),
        line..color = AuraColors.volt,
      );
  }

  @override
  bool shouldRepaint(_RoadPainter old) =>
      old.along != along || old.road != road;
}

/// Takes hold of him when a finger pulls him along or rests on him, and
/// lets the page scroll when it goes up or down.
class _HoldRecognizer extends OneSequenceGestureRecognizer {
  VoidCallback? onTap;
  VoidCallback? onHold;
  void Function(Offset global)? onMove;
  VoidCallback? onLet;

  static const _rest = Duration(milliseconds: 160);
  Offset _start = Offset.zero;
  bool _held = false;
  Timer? _timer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _start = event.position;
    _held = false;
    _timer?.cancel();
    _timer = Timer(_rest, _take);
  }

  void _take() {
    if (_held) return;
    _held = true;
    _timer?.cancel();
    resolve(GestureDisposition.accepted);
    onHold?.call();
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      if (!_held) {
        final by = event.position - _start;
        if (by.distance < 8) return;
        if (by.dx.abs() < by.dy.abs()) {
          _timer?.cancel();
          resolve(GestureDisposition.rejected);
          stopTrackingPointer(event.pointer);
          return;
        }
        _take();
      }
      onMove?.call(event.position);
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _timer?.cancel();
      if (_held) {
        onLet?.call();
      } else if (event is PointerUpEvent) {
        resolve(GestureDisposition.accepted);
        onTap?.call();
      } else {
        resolve(GestureDisposition.rejected);
      }
      stopTrackingPointer(event.pointer);
    }
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _timer?.cancel();

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'hold';
}
