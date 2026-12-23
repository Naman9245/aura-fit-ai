import 'dart:math' as math;

import 'package:aurafit/buddies/art.dart';
import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/gaze.dart';
import 'package:aurafit/buddies/play.dart';
import 'package:aurafit/widgets/motion.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Somewhere Josh or Jeet is: who's there, what they're doing, and where
/// they're drawn from. A [StageView] plays it.
abstract class Stage extends ChangeNotifier {
  Stage({math.Random? random})
    : random = random ?? math.Random(),
      fx = Fx(random: random) {
    play.each = everyStep;
  }

  final math.Random random;
  final Play play = Play();
  final Fx fx;

  /// The view's size, once it's been laid out.
  Size size = Size.zero;

  /// Runs even when the characters can't be drawn, because something else
  /// waits for the scene, like the opening's words.
  bool get mustRun => false;

  /// Where he's drawn from, in the view's own pixels.
  Lens get lens;

  /// Where [buddy] in particular is drawn from: someone flying at the glass
  /// has a view of his own.
  Lens lensOf(Buddy buddy, Lens view) => view;

  /// How far past the view's edges he may be drawn.
  Rect get area => (Offset.zero & size).inflate(60);

  /// Drawn under and over the characters, and right before each of them, the
  /// farthest first.
  void paintBehind(Canvas canvas, Lens lens) {}
  void paintUnder(Canvas canvas, Lens lens, Buddy buddy) {}
  void paintFront(Canvas canvas, Lens lens) {}

  void everyStep(double h) => fx.step(h);

  /// Called when the view is laid out, or changes size.
  void resized(Size size) => this.size = size;

  double _awake = 0;
  double _asked = 0;

  /// Draws at full speed for a while; left alone he moves so little that
  /// half the frames are plenty. [himself] is when he does something of his
  /// own accord, with nobody there.
  void wake([double seconds = 2.6, bool himself = false]) {
    _awake = math.max(_awake, seconds);
    if (!himself) _asked = math.max(_asked, seconds);
    notifyListeners();
  }

  /// Something moved: draw it.
  void moved() => notifyListeners();

  bool get quiet => _awake <= 0 && !play.busy && !play.waiting && fx.isEmpty;

  /// Whether nobody has touched anything for a while: only [Job.idle] things
  /// are going on.
  bool get alone => _asked <= 0 && !play.busy;

  /// On by [dt] seconds. [origin] is where the view's corner is on the
  /// screen, for looking at a finger.
  void advance(double dt, Offset origin) {
    _awake = math.max(0, _awake - dt);
    _asked = math.max(0, _asked - dt);
    final view = play.lens(lens);
    for (final c in play.who) {
      _look(c, view, origin, dt);
    }
    play.step(dt);
  }

  /// Straight to where everything settles.
  void settle() {
    play.settle();
    for (final c in play.who) {
      c.pose();
    }
    fx.clear();
    _awake = _asked = 0;
  }

  int _seen = Gaze.now.looks;
  double _watch = 0;
  double _nextGlance = 0;
  Offset _glance = Offset.zero;

  static const _glances = [
    Offset(-0.9, 0.1), Offset(0.9, 0.1), Offset(-0.7, -0.5), //
    Offset(0.7, -0.5), Offset(0, -0.8), Offset(0, 0.8),
    Offset(-0.5, 0.6), Offset(0.5, 0.6),
  ];

  // Eyes and head go to what you touch; with nothing to watch, he glances
  // about.
  void _look(Buddy c, Lens v, Offset origin, double dt) {
    if (c.follow == 0) return;
    final gaze = Gaze.now;
    if (gaze.looks != _seen) {
      _seen = gaze.looks;
      _watch = gaze.hold;
    }
    double x, y;
    if (_watch > 0) {
      _watch -= dt;
      final eye = c.body(0, c.shape.eyeY, 0.3);
      final reach = math.max(90.0, v.ppm * 0.75);
      final p = gaze.at - origin;
      x = (p.dx - v.ox - eye.x * v.ppm) / reach;
      y = (v.oy - eye.y * v.ppm - p.dy) / reach;
      _nextGlance = 0.25 + random.nextDouble() * 0.45;
      _glance = Offset.zero;
    } else {
      _nextGlance -= dt;
      if (_nextGlance <= 0) {
        _glance = random.nextDouble() < 0.4
            ? Offset.zero
            : _glances[random.nextInt(_glances.length)];
        _nextGlance = 0.7 + random.nextDouble() * 1.2;
      }
      x = _glance.dx;
      y = _glance.dy;
    }
    final far = math.sqrt(x * x + y * y);
    if (far > 1) {
      x /= far;
      y /= far;
    }
    c.look(x, y);
    c.sp.faceYaw.t = x * 20;
    c.sp.faceUp.t = y * 0.030;
    if (c.follow > 1) c.sp.tilt.t = x * 3.2;
  }
}

/// Draws a [Stage] another [StageView] is playing, somewhere else.
class StagePicture extends StatefulWidget {
  const StagePicture({required this.stage, super.key});

  final Stage stage;

  @override
  State<StagePicture> createState() => _StagePictureState();
}

class _StagePictureState extends State<StagePicture> {
  final _brushes = _Brushes();

  @override
  void dispose() {
    _brushes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _StagePainter(
          widget.stage,
          _brushes,
          still: false,
          pixels: MediaQuery.devicePixelRatioOf(context),
        ),
      ),
    ),
  );
}

/// Plays a [Stage]: moves it on with the screen, and draws it.
class StageView extends StatefulWidget {
  const StageView({required this.stage, this.hidden = false, super.key});

  final Stage stage;

  /// Plays on without drawing: a [StagePicture] shows it instead.
  final bool hidden;

  @override
  State<StageView> createState() => _StageViewState();
}

class _StageViewState extends State<StageView>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final _brushes = _Brushes();
  Duration _last = Duration.zero;
  double _owed = 0;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    Gaze.now.addListener(_touched);
    widget.stage.addListener(_changed);
    if (BuddyArt.ready == null) {
      BuddyArt.load().then((art) {
        if (art != null && mounted) setState(_start);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = motionOff(context);
    final rate = View.of(context).display.refreshRate;
    _frame = 1000 / (rate > 20 ? rate : 60);
    _start();
  }

  @override
  void didUpdateWidget(StageView old) {
    super.didUpdateWidget(old);
    if (old.stage == widget.stage) return;
    old.stage.removeListener(_changed);
    widget.stage.addListener(_changed);
    _start();
  }

  bool _settling = false;

  // With less motion asked for, each new thing he does is shown finished.
  void _changed() {
    if (!_still) {
      // Something's up: he's been standing still long enough.
      if (_resting && !widget.stage.alone) _start();
      return;
    }
    if (_settling) return;
    _settling = true;
    widget.stage.settle();
    _settling = false;
  }

  bool get _runs => BuddyArt.ready != null || widget.stage.mustRun;

  /// How long nobody has touched anything, in seconds.
  double _alone = 0;
  bool _resting = false;

  /// After this long he draws less often, then stands still until there's a
  /// touch: a screen left on doesn't run the battery down for him.
  static const _slowsAfter = 20.0;
  static const _restsAfter = 60.0;

  void _start() {
    _alone = 0;
    _resting = false;
    if (_still) {
      if (_ticker.isActive) _ticker.stop();
      _changed();
      return;
    }
    if (_runs && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _touched() {
    if (_still || !(_ticker.isActive || _resting)) return;
    widget.stage.wake();
  }

  void _tick(Duration now) {
    final ms = (now - _last).inMicroseconds / 1000;
    final first = _last == Duration.zero;
    _last = now;
    if (first) return;
    final stage = widget.stage;
    // A tab that was hidden comes back with one long frame: it isn't a wait.
    _alone = stage.alone ? _alone + math.min(ms, 100) / 1000 : 0;
    if (_alone > _restsAfter) {
      _resting = true;
      _ticker.stop();
      return;
    }
    _owed += ms;
    // About 60 pictures of him a second, and half that when he's only
    // breathing: the rest of the screen still moves at full speed.
    final least = stage.quiet
        ? (_alone > _slowsAfter ? 62.0 : 30.0)
        : _frame > 10
        ? 0.0
        : 13.0;
    if (_owed < least) return;
    final dt = _owed / 1000;
    _owed = 0;
    if (!stage.quiet) Sharpness.now.pace(ms, _frame);
    stage.advance(dt, _origin);
    stage.moved();
  }

  /// How long the screen gives each frame, in milliseconds.
  double _frame = 1000 / 60;

  Offset get _origin {
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize
        ? box.localToGlobal(Offset.zero)
        : Offset.zero;
  }

  @override
  void dispose() {
    Gaze.now.removeListener(_touched);
    widget.stage.removeListener(_changed);
    _ticker.dispose();
    _brushes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        if (size != widget.stage.size && size.isFinite) {
          widget.stage.resized(size);
        }
        if (widget.hidden) return const SizedBox.expand();
        return RepaintBoundary(
          child: CustomPaint(
            size: size,
            painter: _StagePainter(
              widget.stage,
              _brushes,
              still: _still,
              pixels: MediaQuery.devicePixelRatioOf(context),
            ),
          ),
        );
      },
    ),
  );
}

class _Brushes {
  final Map<Buddy, BuddyBrush> _of = {};

  BuddyBrush of(Buddy b) => _of[b] ??= BuddyBrush();

  /// Lets go of anyone who isn't on the stage any more.
  void keep(List<Buddy> who) {
    if (_of.length <= who.length) return;
    _of.removeWhere((b, brush) {
      final gone = !who.contains(b);
      if (gone) brush.dispose();
      return gone;
    });
  }

  void dispose() {
    for (final b in _of.values) {
      b.dispose();
    }
    _of.clear();
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(
    this.stage,
    this.brushes, {
    required this.still,
    required this.pixels,
  }) : super(repaint: stage);

  final Stage stage;
  final _Brushes brushes;
  final bool still;
  final double pixels;

  @override
  void paint(Canvas canvas, Size size) {
    final view = stage.play.lens(stage.lens);
    stage.paintBehind(canvas, view);
    final area = stage.area;
    // The one nearest you is drawn last.
    double near(Buddy b) =>
        b.sp.z.x + (identical(stage.lensOf(b, view), view) ? 0 : 100);
    final cast = [
      for (final b in stage.play.who)
        if (b.visible) b..pack(),
    ]..sort((a, b) => near(a).compareTo(near(b)));
    var load = 0.0;
    for (final b in cast) {
      final box = BuddyBrush.bounds(b, stage.lensOf(b, view)).intersect(area);
      if (!box.isEmpty) load += box.width * box.height * pixels * pixels;
    }
    final sharp = still ? 1.0 : Sharpness.now.pick(load);
    brushes.keep(stage.play.who);
    for (final b in cast) {
      stage.paintUnder(canvas, view, b);
      brushes
          .of(b)
          .draw(
            canvas,
            b,
            stage.lensOf(b, view),
            area: area,
            pixels: pixels,
            sharp: sharp,
          );
    }
    stage
      ..fx.draw(canvas, view)
      ..paintFront(canvas, view);
  }

  @override
  bool shouldRepaint(_StagePainter old) =>
      old.stage != stage || old.pixels != pixels || old.still != still;
}
