import 'dart:math' as math;

import 'package:aurafit/buddies/buddy.dart';
import 'package:aurafit/buddies/maths.dart';
import 'package:flutter/painting.dart';

/// A scene, written in the order it happens. It yields what to wait for: a
/// number of seconds, a check that turns true, another [Job] to finish, or a
/// tap.
typedef Scene = Iterable<Object>;

/// Something to wait for in a [Scene].
typedef Until = bool Function();

/// What a [Scene] can wait for that comes from outside it.
enum Wait {
  /// A tap on the screen, however long it takes.
  tap,
}

/// One scene as it plays.
class Job {
  Job._(Scene scene, this._at) : _steps = scene.iterator;

  final Iterator<Object> _steps;
  double _at;
  Until? _until;
  bool on = true;
  bool done = false;

  /// Something that runs for ever, like rocking on his feet: it doesn't
  /// keep the drawing at full speed.
  bool idle = false;

  /// Got to where only a tap takes it on.
  bool _forTap = false;
}

/// Where a stage is drawn from.
class Lens {
  const Lens({
    required this.ox,
    required this.oy,
    required this.ppm,
    this.clip,
    this.shadow = 1,
    this.alpha = 1,
  });

  /// Where metre 0,0 lands on the canvas.
  final double ox;
  final double oy;

  /// Pixels in a metre.
  final double ppm;

  /// Below this line only hands show: he's behind an edge, holding it.
  final double? clip;
  final double shadow;
  final double alpha;

  Lens withAlpha(double a) =>
      Lens(ox: ox, oy: oy, ppm: ppm, clip: clip, shadow: shadow, alpha: a);
}

/// Runs scenes and moves everyone in them, in small even steps, so a move
/// looks the same on any phone.
class Play {
  double t = 0;
  final List<Job> _jobs = [];
  List<Buddy> who = [];

  /// Slow motion, for the moment something hits.
  double rate = 1;
  final Spring camX = Spring(0, 8, 0.95);
  final Spring camY = Spring(0, 8, 0.95);
  final Spring zoom = Spring(1, 8, 0.95);

  /// A knock to the camera that dies away.
  double kick = 0;

  /// Runs with every small step.
  void Function(double h)? each;

  /// Whether something is happening that isn't [Job.idle].
  bool get busy => _jobs.any((j) => !j.idle && !j._forTap);

  /// Whether a scene has got to where only a tap takes it on.
  bool get waiting => _jobs.any((j) => j._forTap);

  /// How long it has waited there, in seconds.
  double get waited => t - _waitsFrom;
  double _waitsFrom = 0;

  /// Runs when a scene starts waiting for a tap, and when it goes on.
  void Function()? onWait;

  /// A tap that came before the scene had got there.
  bool _early = false;

  /// When the last tap counted, or the scene began.
  double _tappedAt = 0;

  /// Straight to the end, so nothing waits for a tap.
  bool _settling = false;

  /// The screen was tapped. A scene that waits for it goes on, and one still
  /// on its way there won't stop when it is. The second half of a double tap
  /// doesn't count: it would jump over what comes next.
  void tapped() {
    if (t - _tappedAt < 0.3) return;
    if (!waiting) {
      _early = true;
      return;
    }
    _tappedAt = t;
    for (final j in _jobs) {
      j._forTap = false;
    }
    onWait?.call();
  }

  /// Forgets any tap so far: what comes now is to be seen, so the scene stops
  /// there however quick the taps were.
  void freshTap() {
    _early = false;
    _tappedAt = t;
  }

  Lens lens(Lens v) {
    final z = zoom.x;
    final q = kick > 0.001 ? kick * kick : 0.0;
    return Lens(
      ppm: v.ppm * z,
      ox: v.ox - camX.x * v.ppm * z + math.sin(t * 97) * 7 * q,
      oy: v.oy + camY.x * v.ppm * z + math.cos(t * 83) * 6 * q,
      clip: v.clip,
      shadow: v.shadow,
      alpha: v.alpha,
    );
  }

  Job go(Scene scene, {bool idle = false}) {
    final job = Job._(scene, t)..idle = idle;
    _jobs.add(job);
    _pump(job);
    return job;
  }

  void end(Job? job) {
    job?.on = false;
    _jobs.remove(job);
  }

  void stop() {
    for (final j in _jobs) {
      j.on = false;
    }
    _jobs.clear();
    _early = false;
    _tappedAt = t;
  }

  void _pump(Job j) {
    while (j.on && j._at <= t + 1e-9) {
      final until = j._until;
      if (until != null) {
        if (!until()) return;
        j
          .._until = null
          .._at = t;
      }
      if (!j._steps.moveNext()) {
        j
          ..on = false
          ..done = true;
        return;
      }
      switch (j._steps.current) {
        case final Until check:
          j
            .._until = check
            .._at = t;
        case final Job other:
          j._until = () => other.done || !other.on;
        case final num seconds:
          j._at += seconds;
        case Wait.tap when _settling:
          break;
        case Wait.tap when _early:
          _early = false;
          _tappedAt = t;
        case Wait.tap:
          _waitsFrom = t;
          j
            .._forTap = true
            .._until = () => !j._forTap;
          onWait?.call();
        case final other:
          throw ArgumentError('A scene can\'t wait for $other');
      }
    }
  }

  /// On by [seconds], in steps of about 1/240 s.
  void step(double seconds) {
    final dt = math.min(seconds, 0.05) * rate;
    // Two frames can carry the same time. Speeds are worked out per second,
    // so a step of none would leave everyone nowhere, for good.
    if (dt <= 0) return;
    final n = math.max(1, (dt * 240).round());
    final h = dt / n;
    for (var i = 0; i < n; i++) {
      t += h;
      for (final j in [..._jobs]) {
        _pump(j);
      }
      for (final c in who) {
        c.step(h);
      }
      camX.step(h);
      camY.step(h);
      zoom.step(h);
      kick = math.max(0, kick - h * 3.4);
      each?.call(h);
    }
    _jobs.removeWhere((j) => !j.on);
  }

  /// Straight to where things settle, for phones that ask for less motion.
  void settle([double seconds = 12]) {
    _settling = true;
    for (var left = seconds; left > 0 && busy; left -= 1 / 60) {
      step(1 / 60);
    }
    for (var i = 0; i < 60; i++) {
      step(1 / 60);
    }
    _settling = false;
  }
}

enum _Bit { puff, drop, bang, line, wind, paper, snore }

class _Particle {
  _Particle(
    this.kind,
    this.x,
    this.y, {
    this.vx = 0,
    this.vy = 0,
    this.g = 0,
    this.drag = 0,
    this.r = 0.05,
    this.turn = 0,
    this.spin = 0,
    this.dir = 1,
    this.color,
    this.round = false,
    required this.life,
  });

  final _Bit kind;
  double x;
  double y;
  double vx;
  double vy;
  final double g;
  final double drag;
  final double r;
  double turn;
  final double spin;
  final double dir;
  final Color? color;
  final bool round;
  final double life;
  double t = 0;
}

/// Little extras round them: puffs, sweat, speed lines, stars, confetti.
class Fx {
  Fx({math.Random? random}) : _random = random ?? math.Random();

  final math.Random _random;
  final List<_Particle> _all = [];

  static const _volt = Color(0xFF0628FD);
  static const _pale = Color(0xFFC9D3FF);
  static const _papers = [_volt, _pale, Color(0xFF8E9BFF), _volt];

  bool get isEmpty => _all.isEmpty;

  void clear() => _all.clear();

  double get _r => _random.nextDouble();

  void puff(double x, double y, [int n = 5, double dir = 0, double s = 1]) {
    for (var i = 0; i < n; i++) {
      final a = _r;
      _all.add(
        _Particle(
          _Bit.puff,
          x + (a - 0.5) * 0.16 * s,
          y + 0.03,
          vx: (dir != 0 ? dir : (a - 0.5) * 2) * (0.5 + _r) * s,
          vy: 0.25 + _r * 0.5,
          drag: 5,
          r: (0.045 + _r * 0.045) * s,
          life: 0.34 + _r * 0.22,
        ),
      );
    }
  }

  void land(double x, double y, [double s = 1]) {
    for (final d in [-1, 1]) {
      for (var i = 0; i < 3; i++) {
        _all.add(
          _Particle(
            _Bit.puff,
            x + d * 0.22 * s,
            y + 0.02 + i * 0.012,
            vx: d * (1.0 + i * 0.7) * s,
            vy: 0.15 + _r * 0.3,
            drag: 7,
            r: (0.058 - i * 0.010) * s,
            life: 0.30 + _r * 0.14,
          ),
        );
      }
    }
  }

  void bang(double x, double y, [double s = 1]) {
    _all.add(_Particle(_Bit.bang, x, y, r: 0.20 * s, life: 0.17, turn: _r));
    for (var i = 0; i < 7; i++) {
      final a = i / 7 * 6.283 + 0.3;
      final v = 2.6 + _r * 1.6;
      _all.add(
        _Particle(
          _Bit.line,
          x + math.cos(a) * 0.16 * s,
          y + math.sin(a) * 0.16 * s,
          vx: math.cos(a) * v * s,
          vy: math.sin(a) * v * s,
          drag: 9,
          r: 0.10 * s,
          life: 0.22,
        ),
      );
    }
  }

  void sweat(double x, double y, [double dir = 0, int n = 2]) {
    for (var i = 0; i < n; i++) {
      _all.add(
        _Particle(
          _Bit.drop,
          x,
          y,
          vx: dir * (0.7 + _r * 0.9) + (_r - 0.5) * 0.8,
          vy: 1.3 + _r * 1.0,
          g: 9,
          r: 0.024 + _r * 0.012,
          life: 0.55,
        ),
      );
    }
  }

  void wind(double x, double y, double dir, [int n = 3, double len = 0.5]) {
    for (var i = 0; i < n; i++) {
      _all.add(
        _Particle(
          _Bit.wind,
          x - dir * _r * 0.3,
          y + (i - (n - 1) / 2) * 0.26 + (_r - 0.5) * 0.1,
          vx: -dir * 1.2,
          dir: dir,
          r: len * (0.6 + _r * 0.5),
          life: 0.22 + _r * 0.08,
        ),
      );
    }
  }

  void confetti(double x, double y, [int n = 34, double s = 1]) {
    for (var i = 0; i < n; i++) {
      final a = math.pi * (0.12 + _r * 0.76);
      final v = (3.2 + _r * 3.6) * s;
      _all.add(
        _Particle(
          _Bit.paper,
          x,
          y,
          vx: math.cos(a) * v,
          vy: math.sin(a) * v,
          g: 7.5,
          drag: 1.5,
          r: 0.020 + _r * 0.016,
          turn: _r * 6,
          spin: (_r - 0.5) * 22,
          color: _papers[i % 4],
          round: i % 5 == 0,
          life: 1.5 + _r * 0.7,
        ),
      );
    }
  }

  /// A z drifting up from someone asleep.
  void snore(double x, double y, [double s = 1]) => _all.add(
    _Particle(
      _Bit.snore,
      x,
      y,
      vx: 0.10 + _r * 0.05,
      vy: 0.20 + _r * 0.05,
      r: 0.055 * s,
      turn: 0.2 - _r * 0.3,
      life: 1.7,
    ),
  );

  void step(double h) {
    if (_all.isEmpty) return;
    for (final q in _all) {
      q.t += h;
      if (q.g != 0) q.vy -= q.g * h;
      if (q.drag != 0) {
        final d = math.exp(-q.drag * h);
        q
          ..vx *= d
          ..vy *= d;
      }
      q
        ..x += q.vx * h
        ..y += q.vy * h
        ..turn += q.spin * h;
    }
    _all.removeWhere((q) => q.t >= q.life);
  }

  void draw(Canvas c, Lens v) {
    final m = v.ppm;
    for (final q in _all) {
      final u = q.t / q.life;
      c
        ..save()
        ..translate(v.ox + q.x * m, v.oy - q.y * m);
      switch (q.kind) {
        case _Bit.puff:
          final r = q.r * m * (u < 0.3 ? 0.55 + 1.5 * u : 1 - (u - 0.3) * 1.35);
          if (r > 0) {
            c
              ..drawCircle(
                Offset.zero,
                r,
                Paint()..color = const Color(0xFFFFFFFF),
              )
              ..drawCircle(
                Offset.zero,
                r,
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = math.max(1, 0.008 * m)
                  ..color = const Color(0x8C96ACFA),
              );
          }
        case _Bit.drop:
          final r = q.r * m * (u > 0.75 ? (1 - u) * 4 : 1);
          c.rotate(math.atan2(-q.vy, q.vx));
          final path = Path()
            ..moveTo(0, r)
            ..arcToPoint(
              Offset(0, -r),
              radius: Radius.circular(r),
              clockwise: false,
            )
            ..quadraticBezierTo(-r * 1.1, -r, -r * 2.5, 0)
            ..quadraticBezierTo(-r * 1.1, r, 0, r);
          c
            ..drawPath(path, Paint()..color = const Color(0xFF9FC0FF))
            ..drawCircle(
              Offset(r * 0.25, -r * 0.3),
              r * 0.28,
              Paint()..color = const Color(0xD9FFFFFF),
            );
        case _Bit.bang:
          final r = q.r * m * (u < 0.35 ? 0.4 + u * 2 : 1.1 - (u - 0.35) * 0.5);
          c.rotate(q.turn);
          final path = Path();
          for (var i = 0; i < 18; i++) {
            final a = i / 18 * 6.283;
            final d = i.isOdd ? r * 0.56 : r * (1 + (i % 4 != 0 ? 0.12 : 0));
            final p = Offset(math.cos(a) * d, math.sin(a) * d);
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          path.close();
          c
            ..drawPath(path, Paint()..color = const Color(0xFFFFFFFF))
            ..drawPath(
              path,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeJoin = StrokeJoin.round
                ..strokeWidth = math.max(2, 0.018 * m)
                ..color = _volt,
            );
        case _Bit.line:
          c
            ..rotate(math.atan2(-q.vy, q.vx))
            ..drawLine(
              Offset.zero,
              Offset(q.r * m * (1 - u), 0),
              Paint()
                ..strokeCap = StrokeCap.round
                ..strokeWidth = math.max(2, 0.020 * m * (1 - u))
                ..color = _volt,
            );
        case _Bit.wind:
          final l = q.r * m;
          final a = u < 0.4 ? u / 0.4 : 1.0;
          final b = u > 0.4 ? (u - 0.4) / 0.6 : 0.0;
          c.drawLine(
            Offset(-q.dir * l * b, 0),
            Offset(-q.dir * l * a, 0),
            Paint()
              ..strokeCap = StrokeCap.round
              ..strokeWidth = math.max(2, 0.016 * m)
              ..color = const Color(0xF2B2C0FF),
          );
        case _Bit.snore:
          final r = q.r * m * (u < 0.2 ? u * 5 : 1);
          c
            ..rotate(q.turn)
            ..drawPath(
              Path()
                ..moveTo(-r, -r)
                ..lineTo(r, -r)
                ..lineTo(-r, r)
                ..lineTo(r, r),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = math.max(2, r * 0.5)
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = _volt.withValues(alpha: u > 0.6 ? (1 - u) / 0.4 : 1),
            );
        case _Bit.paper:
          final r = q.r * m;
          final fade = u > 0.85 ? (1 - u) / 0.15 : 1.0;
          final paint = Paint()
            ..color = (q.color ?? _volt).withValues(alpha: fade);
          c
            ..rotate(q.turn)
            ..scale(1, math.cos(q.turn * 1.7));
          q.round
              ? c.drawCircle(Offset.zero, r, paint)
              : c.drawRect(Rect.fromLTRB(-r, -r * 0.7, r, r * 0.7), paint);
      }
      c.restore();
    }
  }
}
