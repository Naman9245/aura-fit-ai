import 'dart:math' as math;
import 'dart:ui';

/// The gooey neck that joins two circles, as in a lava lamp: filled
/// together with both circles, it makes them one soft blob. Null when the
/// circles are too far apart to touch, one sits inside the other, or
/// [stick] is 0.
///
/// [stick] runs from 0, a neck too thin to see, to 1, a full neck: easing
/// it to 0 pulls the blobs apart smoothly instead of snapping them.
///
/// The construction is Hiroyuki Sato's metaball path: where the neck meets
/// each circle, and Bézier handles that pull it in at the waist.
Path? gooBridge(
  Offset c1,
  double r1,
  Offset c2,
  double r2, {
  double stick = 1,
}) {
  final d = (c2 - c1).distance;
  if (stick <= 0 || r1 <= 0 || r2 <= 0) return null;
  if (d <= (r1 - r2).abs()) return null;
  if (d > r1 + r2 + 1.5 * math.min(r1, r2)) return null;

  // How far round each circle the neck spreads: 0.5 is a full neck.
  final v = 0.5 * stick.clamp(0.0, 1.0);
  var u1 = 0.0;
  var u2 = 0.0;
  if (d < r1 + r2) {
    // Overlapping: start from where the circles cross.
    u1 = math.acos(_unit((r1 * r1 + d * d - r2 * r2) / (2 * r1 * d)));
    u2 = math.acos(_unit((r2 * r2 + d * d - r1 * r1) / (2 * r2 * d)));
  }
  final between = math.atan2(c2.dy - c1.dy, c2.dx - c1.dx);
  final spread = math.acos(_unit((r1 - r2) / d));

  final a1 = between + u1 + (spread - u1) * v;
  final a2 = between - u1 - (spread - u1) * v;
  final a3 = between + math.pi - u2 - (math.pi - u2 - spread) * v;
  final a4 = between - math.pi + u2 + (math.pi - u2 - spread) * v;
  final p1 = c1 + _polar(a1, r1);
  final p2 = c1 + _polar(a2, r1);
  final p3 = c2 + _polar(a3, r2);
  final p4 = c2 + _polar(a4, r2);

  // Longer handles for a wider gap, shorter while the circles overlap.
  final total = r1 + r2;
  final handle =
      math.min(v * 2.4, (p1 - p3).distance / total) *
      math.min(1.0, d * 2 / total);
  final h1 = p1 + _polar(a1 - math.pi / 2, r1 * handle);
  final h2 = p2 + _polar(a2 + math.pi / 2, r1 * handle);
  final h3 = p3 + _polar(a3 + math.pi / 2, r2 * handle);
  final h4 = p4 + _polar(a4 - math.pi / 2, r2 * handle);

  // The ends close across each circle, which is filled anyway.
  return Path()
    ..moveTo(p1.dx, p1.dy)
    ..cubicTo(h1.dx, h1.dy, h3.dx, h3.dy, p3.dx, p3.dy)
    ..lineTo(p4.dx, p4.dy)
    ..cubicTo(h4.dx, h4.dy, h2.dx, h2.dy, p2.dx, p2.dy)
    ..close();
}

double _unit(double x) => x.clamp(-1.0, 1.0);

Offset _polar(double angle, double length) =>
    Offset(math.cos(angle) * length, math.sin(angle) * length);
