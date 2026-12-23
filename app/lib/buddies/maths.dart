import 'dart:math' as math;

/// A point or direction in the buddies' space, in metres: x to the right,
/// y up, z towards you.
class V3 {
  const V3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  static const zero = V3(0, 0, 0);
  static const up = V3(0, 1, 0);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);

  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  double get length => math.sqrt(x * x + y * y + z * z);

  V3 get unit {
    final l = length;
    return l == 0 ? this : V3(x / l, y / l, z / l);
  }

  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);

  /// Partway to [o]: 0 is here, 1 is there.
  V3 to(V3 o, double t) =>
      V3(x + (o.x - x) * t, y + (o.y - y) * t, z + (o.z - z) * t);

  @override
  String toString() =>
      '(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, '
      '${z.toStringAsFixed(3)})';
}

/// One degree in radians.
const rad = math.pi / 180;

double lerp(double a, double b, double t) => a + (b - a) * t;

double limit(double v, double a, double b) => v < a ? a : (v > b ? b : v);

double signOf(double v) => v > 0 ? 1 : (v < 0 ? -1 : 0);

/// A value on a spring: [w] is how quick it is, [z] how calm. Under 1 it
/// overshoots, which is where the bounce in every move comes from.
class Spring {
  Spring([this.x = 0, this.w = 22, this.z = 0.6]) : t = x, w0 = w, z0 = z;

  /// Where it is, and how fast it's going.
  double x;
  double v = 0;

  /// Where it's heading.
  double t;
  double w;
  double z;
  final double w0;
  final double z0;

  void step(double h) {
    v += (w * w * (t - x) - 2 * z * w * v) * h;
    x += v * h;
  }

  /// There at once, and still.
  void set(double value) {
    x = t = value;
    v = 0;
  }

  void to(double target, [double? quick, double? calm]) {
    t = target;
    if (quick != null) w = quick;
    if (calm != null) z = calm;
  }

  /// Its own speed again, after [to] lent it another.
  void asBefore() {
    w = w0;
    z = z0;
  }
}
