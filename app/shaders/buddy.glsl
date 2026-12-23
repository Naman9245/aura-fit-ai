#include <flutter/runtime_effect.glsl>
precision highp float;

// Josh or Jeet, drawn live. His body, arms and legs are one soft shape that is
// worked out for every pixel, lit by a small picture of light on clay
// (assets/buddies/light.png). BuddyBrush fills the numbers in every frame.
//
// Most pixels only ever see his body, which is a curve spun round, so where
// they meet it is solved in a few sums. Only by his arms, his legs and his
// gear does a pixel feel its way in, and only past the parts it can meet.
//
// A phone's graphics chip keeps about 120 numbers close at hand for a shader.
// With more, it fetches them from memory at every step, and he took three
// times as long to draw. So what never changes about each of them is written
// out here, what moves is packed tight, and what they carry has a version of
// its own (GEAR). Time it on a phone before adding a row or a branch.
//
// Flutter only watches the .frag files that include this one. After an edit
// here, touch them (touch shaders/*.frag), or it goes on with the old one.
//
// Space is in metres: x to the right, y up, z towards you.

uniform vec2 uOrigin;   // where metre 0,0 lands on the canvas
uniform float uMetre;   // metres in one step of the canvas
uniform float uPixel;   // metres in one real pixel, for soft edges
uniform float uClip;    // below this line only hands show: he holds an edge
uniform float uShadow;  // how strong the shadow on the floor is
uniform float uAlpha;   // how solid the whole drawing is
// What moves, as Buddy.pack writes it:
//  0-2   into his body at rest, turned, moved and squashed
//  3     how his top trails (x, z), his belly, the floor
//  4-6   his right arm: shoulder, elbow, fingertips
//  7-9   his left arm
//  10-13 his right hip and foot, his left hip and foot
//  14-18 his right arm as part of a circle: its middle and radius; along it,
//        and the sine of half its angle; towards the elbow, and the cosine;
//        which way his fingers point, and half the angle; his thumb, and how
//        thin he's stretched. All of an arm's own, seen from that circle.
//  19-23 his left arm, the same
//  24-26 where his feet stand, which way each turns (sine and cosine), and how
//        the right one tips (the same)
//  27-30 his face
//  31    how what he carries turns, and how his left foot tips
// The ends of 4-13: his smallest squash, how wide his feet spread, the glass
// he's against, what he carries, how far round each arm bends out (2), his
// smallest squash seen from in front, how high he is, and his place (x, z).
uniform vec4 U[32];
uniform sampler2D uLight;

out vec4 fragColor;

// How each of them is built, from their Blender models: the same numbers as
// BuddyShape, which a test holds them to.
#ifdef JEET
const vec4 OUTLINE0 = vec4(0.27211, 0.13051, 0.36286, 0.02852);
const vec4 OUTLINE1 = vec4(0.52919, 0.26952, -0.2845, -0.26529);
const float TOP = 1.60;
const float UNDER = 0.13;
const float DEPTH = 0.95;
const vec3 ARM_R = vec3(0.080, 0.066, 0.070);
const float HAND = 0.042;
const vec2 LEG = vec2(0.080, 0.074);
const float ANKLE = 0.070;
const vec3 FOOT = vec3(0.088, 0.080, 0.118);
const float TOE = 0.032;
const float SHOULDER_BLEND = 0.070;
const float HIP_BLEND = 0.06;
const vec2 EYE = vec2(0.105, 1.300);
const float BAND = 1.462;
#else
const vec4 OUTLINE0 = vec4(0.80695, 0.78366, 0.60285, -0.89307);
const vec4 OUTLINE1 = vec4(-0.13061, 0.89903, 0.60304, 0.21702);
const float TOP = 1.36;
const float UNDER = 0.12;
const float DEPTH = 0.93;
const vec3 ARM_R = vec3(0.122, 0.098, 0.100);
const float HAND = 0.055;
const vec2 LEG = vec2(0.140, 0.128);
const float ANKLE = 0.085;
const vec3 FOOT = vec3(0.138, 0.108, 0.160);
const float TOE = 0.040;
const float SHOULDER_BLEND = 0.085;
const float HIP_BLEND = 0.09;
const vec2 EYE = vec2(0.150, 1.065);
const float BAND = 1.190;
#endif
const float BAND_HALF = 0.052;

// The camera looks a little down: the sine and cosine of its tilt.
const float ST = 0.087;
const float CT = 0.99620831;

float smin(float a, float b, float k) {
  float h = max(k - abs(a - b), 0.0) / k;
  return min(a, b) - h * h * h * k * (1.0 / 6.0);
}

float smax(float a, float b, float k) { return -smin(-a, -b, k); }

float capsule(vec3 p, vec3 a, vec3 b, float r0, float r1) {
  vec3 q = p - a;
  vec3 e = b - a;
  float h = clamp(dot(q, e) / max(dot(e, e), 1e-6), 0.0, 1.0);
  return length(q - h * e) - mix(r0, r1, h);
}

float roundBox(vec3 q, vec3 h, float r) {
  vec3 d = abs(q) - h + r;
  return length(max(d, 0.0)) + min(max(d.x, max(d.y, d.z)), 0.0) - r;
}

// Into his body at rest, but for how his top trails behind.
vec3 upright(vec3 p) {
  vec4 q = vec4(p, 1.0);
  return vec3(dot(q, U[0]), dot(q, U[1]), dot(q, U[2]));
}

// And with that.
vec3 trailed(vec3 l) {
  float k = max(l.y, 0.0);
  k *= k;
  l.x -= U[3].x * k;
  l.z -= U[3].y * k;
  return l;
}

vec3 rest(vec3 p) { return trailed(upright(p)); }

#ifdef JEET
float tummy(float y) { return 0.0; }
float tummySlope(float y, float belly) { return 0.0; }
#else
float tummy(float y) {
  y = (y - 0.47) / 0.27;
  return U[3].z * exp(-y * y);
}
float tummySlope(float y, float belly) { return (0.47 - y) * (2.0 / (0.27 * 0.27)) * belly; }
#endif

// His outline at a height: the square of how wide he is, and how fast that
// changes going up.
vec2 outline(float y) {
  const float tall = 1.0 / (TOP - UNDER);
  float t = (TOP - y) * tall;
  float k = 2.0 * clamp(t, 0.0, 1.0) - 1.0;
  float f = OUTLINE1.w;
  float g = 0.0;
  g = g * k + f; f = f * k + OUTLINE1.z;
  g = g * k + f; f = f * k + OUTLINE1.y;
  g = g * k + f; f = f * k + OUTLINE1.x;
  g = g * k + f; f = f * k + OUTLINE0.w;
  g = g * k + f; f = f * k + OUTLINE0.z;
  g = g * k + f; f = f * k + OUTLINE0.y;
  g = g * k + f; f = f * k + OUTLINE0.x;
  float inside = step(0.0, t) * step(t, 1.0);
  float w = t * (1.0 - t);
  return vec2(w * f, -((1.0 - 2.0 * t) * f + inside * w * g * 2.0) * tall);
}

// How far his body is: the outline spun round, a little deeper than wide.
float bean(vec3 l) {
  vec2 o = outline(l.y);
  float e = (l.z - tummy(l.y)) * (1.0 / DEPTH);
  float r2 = l.x * l.x + e * e;
  float q = sqrt(r2) + sqrt(max(o.x, 0.0));
  return (r2 - o.x) / (sqrt(q * q * 1.04 + o.y * o.y) + 0.015);
}

// A line of sight through his body, t along: how far outside his outline it
// is (squared), how fast that changes, how it curves, and how far out it is.
vec4 along(vec3 l0, vec3 ld, float t, out float dw) {
  float y = l0.y + ld.y * t;
  float up = max(y, 0.0);
  float bend = up * up;
  float dbend = 2.0 * up * ld.y;
  float belly = tummy(y);
  float x = l0.x + ld.x * t - U[3].x * bend;
  float dx = ld.x - U[3].x * dbend;
  float e = (l0.z + ld.z * t - U[3].y * bend - belly) * (1.0 / DEPTH);
  float de = (ld.z - U[3].y * dbend - tummySlope(y, belly) * ld.y) * (1.0 / DEPTH);
  vec2 o = outline(y);
  dw = o.y;
  float r2 = x * x + e * e;
  return vec4(r2 - o.x, 2.0 * (x * dx + e * de) - o.y * ld.y, dx * dx + de * de, r2);
}

// Which way his body faces at a point on it.
vec3 facing(vec3 p) {
  vec3 l = upright(p);
  float up = max(l.y, 0.0);
  float belly = tummy(l.y);
  float gx = 2.0 * (l.x - U[3].x * up * up);
  float gz = 2.0 * (l.z - U[3].y * up * up - belly) * (1.0 / (DEPTH * DEPTH));
  float gy = -outline(l.y).y - gx * U[3].x * 2.0 * up - gz * (U[3].y * 2.0 * up + tummySlope(l.y, belly));
  return normalize(gx * U[0].xyz + gy * U[1].xyz + gz * U[2].xyz);
}

// An arm is part of a circle, with a mitten and a thumb on its end. It's
// worked out from the middle of that circle: along the arm, towards the elbow
// and across. The second number is how near the mitten is.
vec2 arm(vec3 p, vec4 a0, vec4 a1, vec4 a2, vec4 a3, vec4 a4, vec4 a5, vec4 a6, float round, float d) {
  float far = capsule(p, a5.xyz, a6.xyz, round, round);
  if (far > 0.11) return vec2(min(d, far), 1000.0);
  vec3 q = p - a0.xyz;
  q = vec3(dot(q, a1.xyz), dot(q, a2.xyz), dot(q, cross(a1.xyz, a2.xyz)));
  vec3 h = vec3(a0.w * a1.w, a0.w * a2.w, 0.0);
  float r2 = dot(q.xy, q.xy);
  float len = sqrt(r2);
  // The nearest spot on the arc: straight out from its middle, or an end.
  bool inside = q.y > a2.w * len;
  vec2 e = inside ? vec2(len - a0.w, 0.0) : vec2(abs(q.x) - h.x, q.y - h.y);
  // Its angle, near enough for how thick he is there.
  float an = q.x / max(len + q.y, 0.0001);
  an = inside ? 2.0 * an / (1.0 + 0.28 * an * an) : (q.x < 0.0 ? -a3.w : a3.w);
  float r = sqrt(dot(e, e) + q.z * q.z) - mix(ARM_R.x, ARM_R.y, smoothstep(-a3.w, a3.w, an)) * a4.w;
  float m = capsule(q, h, h + a3.xyz * HAND, ARM_R.z, ARM_R.z * 0.96);
  if (m > ARM_R.z * 1.8) {
    // Too far for his thumb to matter, but not to walk past it.
    m -= ARM_R.z * 0.9;
  } else {
    vec3 t0 = h + a4.xyz * (ARM_R.z * 0.40) - a3.xyz * (ARM_R.z * 0.25);
    m = smin(m, capsule(q, t0, t0 + a4.xyz * (ARM_R.z * 0.78) + a3.xyz * (ARM_R.z * 0.62), ARM_R.z * 0.52, ARM_R.z * 0.36), ARM_R.z * 0.42);
  }
  r = smin(r, m, 0.05);
  float n = length(p - a5.xyz);
  return vec2(smin(d, r, mix(SHOULDER_BLEND, 0.012, smoothstep(0.10, 0.33, n))), m);
}

// A leg from his hip to a foot, whose toes turn out (sine and cosine) and tip
// up (the same).
float leg(vec3 p, vec3 hip, vec3 mid, vec4 foot, float turn, vec2 tip, float d) {
  float wide = U[5].w;
  float far = capsule(p, hip, mid, LEG.x + 0.015, FOOT.z * wide + 0.03);
  if (far > 0.11) return min(d, far);
  vec3 toe = vec3(foot.w * tip.y, tip.x, turn * tip.y);
  vec3 up = vec3(-tip.x * foot.w, tip.y, -tip.x * turn);
  float r = capsule(p, hip, foot.xyz + up * ANKLE, LEG.x, LEG.y);
  vec3 q = p - mid;
  q = vec3(q.x * turn - q.z * foot.w, dot(q, up), dot(q, toe));
  vec3 a = q / vec3(FOOT.x * wide, FOOT.y, FOOT.z * wide);
  vec3 b = a / vec3(FOOT.x * wide, FOOT.y, FOOT.z * wide);
  float k0 = length(a);
  float f = k0 * (k0 - 1.0) / max(length(b), 1e-4);
  float sole = -q.y - FOOT.y * 0.52 - 1.0 + smoothstep(-0.15, 0.30, dot(hip - mid, up) / max(length(hip - mid), 0.001));
  r = smax(smin(r, f, 0.06), sole, 0.035);
  return smin(d, r, HIP_BLEND);
}

#ifdef GEAR
// What he carries: 2-3 a dumbbell, 4-5 a suitcase, the odd ones in his left
// hand, and 8 more with his headband on. And what it is made of: 1 white, 2 dark, 3 pale blue.
vec2 carried(vec3 p) {
  float what = mod(U[7].w, 8.0);
  bool left = mod(what, 2.0) > 0.5;
  vec4 a0 = left ? U[19] : U[14];
  vec4 a1 = left ? U[20] : U[15];
  vec4 a2 = left ? U[21] : U[16];
  vec3 point = left ? U[22].xyz : U[17].xyz;
  point = point.x * a1.xyz + point.y * a2.xyz + point.z * cross(a1.xyz, a2.xyz);
  vec3 q = p - a0.xyz - a0.w * (a1.w * a1.xyz + a2.w * a2.xyz) - point * (ARM_R.z * 0.35);
  if (what < 3.5) {
    // a dumbbell
    vec3 ax = normalize(vec3(0.92, 0.05, 0.40));
    float x = dot(q, ax);
    float r = length(q - ax * x);
    float bar = length(max(vec2(abs(x) - 0.200, r - 0.030) + 0.012, 0.0)) - 0.012;
    vec2 e = vec2(abs(abs(x) - 0.150) - 0.040, r - 0.096) + 0.024;
    float d = length(max(e, 0.0)) + min(max(e.x, e.y), 0.0) - 0.024;
    return bar < d ? vec2(bar, 2.0) : vec2(d, 1.0);
  }
  // a suitcase
  vec3 c = q + vec3(0.0, 0.365, 0.0);
  c = vec3(U[31].x * c.x - U[31].y * c.z, c.y, U[31].y * c.x + U[31].x * c.z);
  float body = roundBox(c, vec3(0.10, 0.215, 0.19), 0.05);
  vec2 e = abs(c.yz - vec2(0.28, 0.0)) - vec2(0.075, 0.075);
  float handle = length(vec2(length(max(e, 0.0)) + min(max(e.x, e.y), 0.0), c.x)) - 0.016;
  if (handle < body) return vec2(handle, 2.0);
  return vec2(body, abs(abs(c.z) - 0.095) < 0.022 ? 3.0 : 1.0);
}
#endif

// Jeet always has his headband on, and Josh does when he trains.
#if defined(JEET) || defined(GEAR)
#define HEADBAND
#endif

#ifdef HEADBAND
#ifdef GEAR
bool banded() { return U[7].w > 7.5; }
#else
bool banded() { return true; }
#endif

// How far his headband stands out from his head, at this height.
float headband(vec3 l) {
  float y = (l.y - BAND - 0.05 * l.x) / BAND_HALF;
  y *= y;
  y *= y;
  return 0.026 * max(1.0 - y, 0.0);
}
#endif

// All of him that's in this area: how far, what it is (0 skin), and how near
// a hand is. l is p in his body at rest. Only with the limbs that are on:
// right arm, left arm, legs.
vec3 him(vec3 p, vec3 l, vec4 on) {
  float d = bean(l) * U[4].w;
  if (U[6].w < 9.0) d = smax(d, p.z - U[6].w, 0.09);
#ifdef HEADBAND
  if (banded()) d -= headband(l);
#endif
  float near = 1000.0;
  if (on.z > 0.5) d = leg(p, U[10].xyz, U[11].xyz, U[24], U[26].x, U[26].yz, d);
  if (on.x > 0.5) {
    vec2 a = arm(p, U[14], U[15], U[16], U[17], U[18], U[4], U[6], U[8].w, d);
    d = a.x;
    near = a.y;
  }
  if (on.w > 0.5) d = leg(p, U[12].xyz, U[13].xyz, U[25], U[26].w, U[31].zw, d);
  if (on.y > 0.5) {
    vec2 a = arm(p, U[19], U[20], U[21], U[22], U[23], U[7], U[9], U[9].w, d);
    d = a.x;
    near = min(near, a.y);
  }
  vec3 o = vec3(d, 0.0, near);
#ifdef GEAR
  if (mod(U[7].w, 8.0) > 1.0) {
    vec2 g = carried(p);
    if (g.x < o.x) o = vec3(g.x, g.y, g.x);
  }
#endif
  return o;
}

// Roughly how far everything is, for the shade between his parts: the same
// in every area, so no edge shows where they meet.
float around(vec3 p) {
  float d = bean(rest(p)) * U[4].w;
  if (U[6].w < 9.0) d = smax(d, p.z - U[6].w, 0.09);
  d = smin(d, capsule(p, U[10].xyz, U[11].xyz, LEG.x, FOOT.x), HIP_BLEND);
  d = smin(d, capsule(p, U[12].xyz, U[13].xyz, LEG.x, FOOT.x), HIP_BLEND);
  float a = min(capsule(p, U[4].xyz, U[5].xyz, ARM_R.x, ARM_R.y), capsule(p, U[5].xyz, U[6].xyz, ARM_R.y, ARM_R.z));
  float b = min(capsule(p, U[7].xyz, U[8].xyz, ARM_R.x, ARM_R.y), capsule(p, U[8].xyz, U[9].xyz, ARM_R.y, ARM_R.z));
  return smin(d, min(a, b), 0.03);
}

// A point as the camera sees it: right, up, and how near.
vec3 seen(vec3 p) { return vec3(p.x, p.y * CT - p.z * ST, p.y * ST + p.z * CT); }

// Something from a to b, r thick, against the line of sight at s: how far to
// the side of it that passes, and the stretch of it that's in there, with what
// blends into it, which reaches further out at a than at b. Off to the side,
// or all of it further in than his skin, the stretch ends before it starts.
vec3 beside(vec2 s, vec3 a, vec3 b, float r, vec2 reach, float skin) {
  a = seen(a);
  b = seen(b);
  vec2 q = s - a.xy;
  vec2 e = b.xy - a.xy;
  float e2 = max(dot(e, e), 1e-6);
  float h = clamp(dot(q, e) / e2, 0.0, 1.0);
  q -= h * e;
  float gap = length(q);
  float dz = b.z - a.z;
  float wide = r + mix(reach.x, reach.y, h);
  float deep = gap > wide ? -1.0 : min(sqrt((wide * wide - gap * gap) * (1.0 + dz * dz / e2)), wide + abs(dz));
  float mid = 5.0 - a.z - h * dz;
  return vec3(gap - r, mid - deep, mid - deep > skin ? -1000.0 : mid + deep);
}

vec2 both(vec2 a, vec3 b) { return b.y < b.z ? vec2(min(a.x, b.y), max(a.y, b.z)) : a; }

float ellipse(vec2 q, vec2 r, float w) {
  float k = length(q / r);
  return clamp(0.5 - (k - 1.0) * min(r.x, r.y) / w, 0.0, 1.0);
}

float stroke(vec2 p, vec2 a, vec2 b, float r, float w) {
  vec2 q = p - a;
  vec2 e = b - a;
  float h = clamp(dot(q, e) / dot(e, e), 0.0, 1.0);
  return clamp(0.5 - (length(q - h * e) - r) / w, 0.0, 1.0);
}

// One eye; side is -1 or 1.
vec3 eye(vec3 c, vec3 skin, vec2 l, float side, float w) {
  vec3 ink = vec3(0.043, 0.047, 0.078);
  vec4 e0 = U[27];
  vec4 e1 = U[28];
  float kind = e1.x;
  float big = e0.z;
  float grow = 1.0 + max(big - 1.0, 0.0) * 0.5;
  float round = min(big, 1.0);
  vec2 pupil = mix(vec2(0.036, 0.0445), vec2(0.0315, 0.0405), round) * grow;
  vec2 white = vec2(0.0660, 0.0815) * round * grow;
#ifdef JEET
  pupil *= 0.90;
  white *= vec2(0.86, 0.92);
#endif
  vec2 q = l - vec2(side * EYE.x, EYE.y);
  if (kind < 0.5) {
    // open, with a lid that comes down to blink
    float bl = e0.w;
    vec2 o = round > 0.02 ? white : pupil;
    float top = o.y * (1.0 - bl * 1.34);
    float low = -o.y * (1.0 - max(e1.y * 0.9, bl * 0.68));
    float seen = clamp((top - q.y) / w + 0.5, 0.0, 1.0) * clamp((q.y - low) / w + 0.5, 0.0, 1.0);
    vec2 look = e0.xy * (round > 0.02 ? max(white - pupil * 0.86, vec2(0.012)) : vec2(0.013, 0.010));
    if (round > 0.02) {
      c = mix(c, skin * 0.74, ellipse(q + vec2(0.0, 0.003), white * 1.055, w * 1.6) * seen * 0.55);
      c = mix(c, vec3(1.0) * (0.965 + 0.035 * smoothstep(-white.y, white.y, q.y)), ellipse(q, white, w) * seen);
    }
    float inside = round > 0.02 ? ellipse(q, white * 0.985, w) : 1.0;
    c = mix(c, ink, ellipse(q - look, pupil, w) * seen * inside);
    c = mix(c, vec3(1.0), ellipse(q - look - pupil * vec2(0.30, 0.40), pupil * vec2(0.33, 0.30), w) * seen * inside * 0.96);
    if (bl > 0.55) {
      float x = q.x / o.x;
      float y = q.y + o.y * (0.25 + 0.12 * (1.0 - x * x));
      c = mix(c, ink, clamp(0.5 - (length(vec2(max(abs(q.x) - o.x * 0.86, 0.0), y)) - 0.0070) / w, 0.0, 1.0) * smoothstep(0.55, 0.95, bl));
    }
  } else if (kind < 1.5) {
    // happy: an arc
    float x = q.x / 0.046;
    float y = q.y - (0.032 * (1.0 - x * x) - 0.014);
    c = mix(c, ink, clamp(0.5 - (length(vec2(max(abs(q.x) - 0.044, 0.0), y / sqrt(1.0 + x * x * 1.6))) - 0.0098) / w, 0.0, 1.0));
  } else if (kind < 2.5) {
    // squeezed shut
    vec2 a = vec2(side * 0.036, 0.036);
    vec2 m = vec2(-side * 0.032, 0.0);
    c = mix(c, ink, max(stroke(q, a, m, 0.0100, w), stroke(q, m, vec2(a.x, -a.y), 0.0100, w)));
  }
  if (e1.w > 0.02) {
    float t = e1.z * side;
    float lift = U[30].z;
    c = mix(c, ink, stroke(q, vec2(-0.036, lift - t * 0.036), vec2(0.036, lift + t * 0.036), 0.0082, w) * e1.w);
  }
  return c;
}

vec3 face(vec3 skin, vec3 l, float w) {
  float cf = cos(U[30].y);
  float sf = sin(U[30].y);
  l = vec3(l.x * cf - l.z * sf, l.y - U[30].w, l.x * sf + l.z * cf);
  if (l.z < 0.02 || abs(l.x) > 0.36 || l.y < EYE.y - 0.36 || l.y > EYE.y + 0.30) return skin;
  vec3 ink = vec3(0.043, 0.047, 0.078);
  vec3 c = eye(skin, skin, l.xy, -1.0, w);
  c = eye(c, skin, l.xy, 1.0, w);
  if (U[28].x > 2.5) {
    // sunglasses
    vec2 q = l.xy - vec2(0.0, EYE.y);
    float x = abs(q.x) - 0.112;
    vec2 z = abs(vec2(x, q.y - 0.004 * sign(x))) - vec2(0.090, 0.056) + 0.040;
    float g = length(max(z, 0.0)) + min(max(z.x, z.y), 0.0) - 0.040;
    g = min(g, max(abs(q.y - 0.030) - 0.010, abs(q.x) - 0.05));
    float on = clamp(0.5 - g / w, 0.0, 1.0);
    c = mix(c, ink, on);
    vec2 shine = vec2(x - 0.030, q.y - 0.020);
    shine = vec2(0.94 * shine.x - 0.34 * shine.y, 0.34 * shine.x + 0.94 * shine.y);
    c = mix(c, vec3(0.62, 0.68, 0.88), ellipse(shine, vec2(0.034, 0.011), w) * 0.8 * on);
  }
  // his mouth: a line that opens, with a tongue in it
  vec4 m0 = U[29];
  float m1 = U[30].x;
  vec2 q = l.xy - m0.xy;
  float k = sqrt(max(1.0 - q.x * q.x / (m0.z * m0.z), 0.0));
  float hi = m0.w * k;
  float lo = m1 * k;
  float open = smoothstep(0.010, 0.030, m0.w - m1);
  float thick = mix(0.0062, 0.0035, open);
  float ex = max(abs(q.x) - m0.z, 0.0);
  float dy = max(max(q.y - hi, lo - q.y), 0.0);
  float a = clamp(0.5 - (length(vec2(ex, dy)) - thick) / w, 0.0, 1.0);
  vec3 inner = mix(ink, vec3(0.070, 0.110, 0.440), open);
  float tongue = ellipse(q - vec2(0.0, m1 * 0.98), vec2(m0.z * 0.66, max((m0.w - m1) * 0.36, 0.001)), w) * open;
  inner = mix(inner, vec3(0.36, 0.47, 0.98), tongue * 0.9);
  return mix(c, inner, a);
}

vec3 corner(int k) {
  if (k == 0) return vec3(1.0, -1.0, -1.0);
  if (k == 1) return vec3(-1.0, -1.0, 1.0);
  if (k == 2) return vec3(-1.0, 1.0, -1.0);
  return vec3(1.0);
}

void main() {
  vec2 at = FlutterFragCoord().xy;
  vec2 s = vec2(at.x - uOrigin.x, uOrigin.y - at.y) * uMetre;
  vec3 rd = vec3(0.0, -ST, -CT);
  vec3 up = vec3(0.0, CT, -ST);
  vec3 ro = vec3(s.x, 0.0, 0.0) + up * s.y - rd * 5.0;
  bool under = at.y > uClip;

  // His body: where this line of sight comes nearest to the middle of it, how
  // far outside it that is, and from that, where it goes in.
  vec3 l0 = upright(ro);
  vec3 ld = vec3(dot(rd, U[0].xyz), dot(rd, U[1].xyz), dot(rd, U[2].xyz));
  const float deep = 1.0 / (DEPTH * DEPTH);
  float tm = -(l0.x * ld.x + l0.z * ld.z * deep) / max(ld.x * ld.x + ld.z * ld.z * deep, 0.05);
  float dw = 0.0;
  vec4 f = along(l0, ld, tm, dw);
  tm -= clamp(f.y / (2.0 * max(f.z, 0.05)), -0.4, 0.4);
  f = along(l0, ld, tm, dw);
  tm -= clamp(f.y / (2.0 * max(f.z, 0.05)), -0.4, 0.4);
  f = along(l0, ld, tm, dw);
  float out0 = f.x;
  float curve = max(f.z, 0.05);
  float q0 = sqrt(f.w) + sqrt(max(f.w - f.x, 0.0));
  float miss = f.x / (sqrt(q0 * q0 * 1.04 + dw * dw) + 0.015) * U[4].w;
  float tr = tm;
  if (out0 < 0.0) {
    tr = tm - sqrt(-out0 / curve);
    f = along(l0, ld, tr, dw);
    tr -= clamp(f.x / min(f.y, -0.02), -0.1, 0.1);
  }
  bool body = !under && miss < uPixel * 1.15;
  bool steep = abs(dot(rd, normalize(U[1].xyz))) > 0.70;
  bool glass = U[6].w < 9.0 && body && ro.z + rd.z * tr > U[6].w - 0.10;
  // Nothing further in than his skin can matter.
  float skin = body && out0 < 0.0 && !steep && !glass ? tr : 1000.0;

  // The limbs and gear here: which of them this pixel can meet, and from where
  // to where. An arm goes from his shoulder to its elbow, and on from there.
  vec4 on = vec4(0.0);
  vec2 span = vec2(1000.0, -1000.0);
  float bend = ARM_R.z * 1.45 + U[14].w * (1.0 - cos(U[17].w * 0.5));
  vec3 a = beside(s, U[4].xyz, U[5].xyz, bend, vec2(SHOULDER_BLEND), skin);
  vec3 b = beside(s, U[5].xyz, U[6].xyz, bend, vec2(SHOULDER_BLEND, 0.03), skin);
  span = both(both(span, a), b);
  on.x = max(step(a.y, a.z), step(b.y, b.z));
  bend = ARM_R.z * 1.45 + U[19].w * (1.0 - cos(U[22].w * 0.5));
  a = beside(s, U[7].xyz, U[8].xyz, bend, vec2(SHOULDER_BLEND), skin);
  b = beside(s, U[8].xyz, U[9].xyz, bend, vec2(SHOULDER_BLEND, 0.03), skin);
  span = both(both(span, a), b);
  on.y = max(step(a.y, a.z), step(b.y, b.z));
  if (!under) {
    vec3 c = beside(s, U[10].xyz, U[11].xyz, FOOT.z * U[5].w + 0.005, vec2(HIP_BLEND, 0.01), skin);
    vec3 d = beside(s, U[12].xyz, U[13].xyz, FOOT.z * U[5].w + 0.005, vec2(HIP_BLEND, 0.01), skin);
    span = both(both(span, c), d);
    on.zw = vec2(step(c.y, c.z), step(d.y, d.z));
  }
  bool feel = dot(on, vec4(1.0)) > 0.5;
#ifdef GEAR
  float what = mod(U[7].w, 8.0);
  if (!under && what > 1.0) {
    vec3 hand = mod(what, 2.0) > 0.5 ? U[9].xyz : U[6].xyz;
    vec3 it = beside(s, hand, hand - vec3(0.0, what > 3.5 ? 0.40 : 0.0, 0.0), 0.40, vec2(0.0), skin);
    feel = feel || it.y < it.z;
    span = both(span, it);
  }
#endif

  if (!under) {
    // By his headband, against the glass, and lying towards the camera he
    // isn't that simple curve: feel for those too.
    feel = feel || steep || glass;
#ifdef HEADBAND
    feel = feel || (banded() && miss < 0.05 && abs(l0.y + ld.y * tr - BAND) < BAND_HALF + 0.05);
#endif
    if (steep) {
      vec3 lo = (vec3(-0.65, 0.0, -0.65) - l0) / (ld + vec3(1e-5));
      vec3 hi = (vec3(0.65, TOP + 0.1, 0.65) - l0) / (ld + vec3(1e-5));
      vec3 first = min(lo, hi);
      vec3 last = max(lo, hi);
      vec3 box = vec3(0.0, max(first.x, max(first.y, first.z)), min(last.x, min(last.y, last.z)));
      feel = feel && (box.y < box.z || span.x < span.y);
      body = false;
      span = both(span, box);
    } else if (out0 < 0.05) {
      // A little before he starts, for what blends into him.
      float from = tm - sqrt((0.05 - out0) / curve);
      if (glass) from = max(from, (U[6].w - ro.z) / rd.z - 0.005);
      span = vec2(min(span.x, from), max(span.y, tm + 0.06));
    }
  } else if ((at.y - uClip) * uMetre > 0.17) {
    feel = false;
  }

  vec4 col = vec4(0.0);
  if (feel || body) {
    float cover = 0.0;
    vec3 p = vec3(0.0);
    vec3 n = vec3(0.0);
    vec3 m = vec3(0.0, 0.0, 1000.0);
    if (!feel) {
      cover = out0 < 0.0 ? 1.0 : clamp(1.15 - miss / uPixel, 0.0, 1.0);
      p = ro + rd * tr;
      n = facing(p);
    } else {
      // Walk to his skin, never further than the nearest part of him.
      float t = span.x;
      float tn = t;
      float nearest = 1000.0;
      for (int i = 0; i < 72; i++) {
        vec3 a = him(ro + rd * t, trailed(l0 + ld * t), on);
        if (under) a.x = a.z > 9.0 ? max(a.x, 0.085) : max(a.x, a.z - 0.030);
        if (a.x < nearest) {
          nearest = a.x;
          tn = t;
          m = a;
        }
        if (a.x < uPixel * 0.30) break;
        t += max(a.x * 0.94, uPixel * 2.6);
        if (t > span.y) break;
      }
      cover = nearest < uPixel * 0.30 ? 1.0 : clamp(1.15 - nearest / uPixel, 0.0, 1.0);
      if (under && m.z > 0.040) cover = 0.0;
      if (cover > 0.0) {
        // The way it slopes there.
        p = ro + rd * tn;
        for (int k = 0; k < 4; k++) {
          vec3 c = corner(k);
          n += c * him(p + c * 0.0045, rest(p + c * 0.0045), on).x;
        }
        n = normalize(n);
      }
    }
    if (cover < 0.004) cover = 0.0;
    if (cover > 0.0) {
      // How much of him is close by, a little and further out from his skin.
      float shade = max(0.052 - around(p + n * 0.052), 0.0);
      shade += 0.58 * max(0.175 - around(p + n * 0.175), 0.0);
      shade += max(0.17 - p.y + U[3].w, 0.0) * max(0.30 - n.y, 0.0) * 0.8 * step(-50.0, U[3].w);
      shade = clamp(1.0 - 2.7 * shade, 0.0, 1.0);
      vec2 uv = vec2(n.x * 0.5 + 0.5, 0.5 - dot(n, up) * 0.5) * 0.984 + 0.008;
      vec3 base = texture(uLight, uv).rgb;
      vec3 l = rest(p);
      float bright = dot(base, vec3(0.21, 0.72, 0.07));
      float px = uPixel * 1.25 / U[10].w;
      vec3 white = mix(vec3(0.715, 0.755, 0.885), vec3(1.0), smoothstep(0.20, 0.42, bright)) * mix(0.80, 1.0, shade);
      if (m.y > 0.5) {
        if (m.y < 1.5) base = white;
        else if (m.y < 2.5) base = vec3(0.115, 0.130, 0.215) + white * 0.14;
        else base = white * vec3(0.66, 0.75, 1.0);
      } else {
        base = mix(vec3(0.098, 0.165, 0.640), base, 0.30 + 0.70 * shade);
        // How far out it is from his body, band and all. His face and the
        // band are only on that: an arm in front of them, and the fold where
        // they meet, stand further out and stay blue.
        float off = 0.0;
        if (feel) {
          off = bean(l) * U[4].w - uPixel * 1.2;
#ifdef HEADBAND
          if (banded()) off -= headband(l);
#endif
        }
        if (m.z > 0.012 && off < 0.022) {
          base = mix(base, face(base, l, px), smoothstep(0.05, 0.24, -dot(n, rd)) * (1.0 - smoothstep(0.010, 0.022, off)));
        }
#ifdef HEADBAND
        float band = banded() ? clamp((BAND_HALF - abs(l.y - BAND - 0.05 * l.x)) / px + 0.5, 0.0, 1.0) : 0.0;
        base = mix(base, white, band * (1.0 - smoothstep(0.003, 0.009, off)));
#endif
      }
      if (U[6].w < 9.0) {
        float g = smoothstep(0.10, 0.0, U[6].w - p.z);
        base = mix(base, vec3(0.44, 0.56, 0.99), g * 0.26 * step(m.y, 0.5));
      }
      col = vec4(base * cover, cover);
    }
  }

  // A soft shadow on the floor, thrown a little to the left and back.
  float floor0 = U[3].w;
  if (col.a < 0.996 && uShadow > 0.0 && !under && floor0 > -50.0) {
    float dark = 0.0;
    vec2 f2 = vec2(s.x, (floor0 * CT - s.y) / ST);
    for (int j = 0; j < 2; j++) {
      vec3 q = j == 0 ? U[11].xyz : U[13].xyz;
      float r = FOOT.x * U[5].w;
      float h = max(q.y - floor0 - 0.055, 0.0);
      vec2 d = (f2 - q.xz + vec2(0.05 + h * 0.25, 0.12 + h * 0.3)) / vec2(r * 1.7 + h * 0.4, r * 3.6 + h * 1.4);
      dark += 0.36 * exp(-dot(d, d) * 1.5) / (1.0 + h * 7.0) * (1.0 - smoothstep(0.6, 1.5, h));
    }
    float h = max(U[11].w - floor0, 0.0);
#ifdef JEET
    const float broad = 0.31;
#else
    const float broad = 0.50;
#endif
    vec2 d = (f2 - vec2(U[12].w - 0.16 - h * 0.3, U[13].w - 0.35)) / vec2(broad / length(U[0].xyz) + h * 0.4, 2.3 + h * 2.0);
    dark += 0.24 * exp(-dot(d, d) * 1.7) / (1.0 + h * 3.2) * (1.0 - smoothstep(0.6, 1.5, h));
    dark = max(min(dark, 0.5) - 0.022, 0.0) * uShadow * (1.0 - col.a);
    col += vec4(vec3(0.10, 0.17, 0.50) * dark, dark);
  }
  fragColor = col * uAlpha;
}
