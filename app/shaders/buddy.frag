#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Josh or Jeet, drawn live. His body, arms and legs are one soft shape that is
// worked out for every pixel, lit by a small picture of light on clay
// (assets/buddies/light.png). BuddyPainter fills the numbers in every frame.
//
// Space is in metres: x to the right, y up, z towards you.

uniform vec2 uOrigin;   // where metre 0,0 lands on the canvas
uniform float uMetre;   // metres in one step of the canvas
uniform float uPixel;   // metres in one real pixel, for soft edges
uniform float uTilt;    // sine of the camera's tilt
uniform float uClip;    // below this line only hands show: he holds an edge
uniform float uShadow;  // how strong the shadow on the floor is
uniform float uAlpha;   // how solid the whole drawing is
// 0-4 where he is, 5-7 his outline, 8-9 the box round him and two blends,
// 10-23 arms, 24-33 legs, 34-39 face and gear.
uniform vec4 U[40];
uniform sampler2D uLight;

out vec4 fragColor;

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

// Into his body at rest.
vec3 rest(vec3 p) {
  vec3 q = p - vec3(U[0].w, U[1].w, U[2].w);
  vec3 l = vec3(dot(q, U[0].xyz), dot(q, U[1].xyz) + U[3].w, dot(q, U[2].xyz)) / U[3].xyz;
  float k = max(l.y, 0.0);
  k *= k;
  l.x -= U[4].x * k;
  l.z -= U[4].y * k;
  return l;
}

float tummy(float y, float a) {
  y = (y - 0.47) / 0.27;
  return a * exp(-y * y);
}

// His body: an outline spun round, a little deeper than it is wide.
float bean(vec3 l) {
  vec4 c0 = U[5];
  vec4 c1 = U[6];
  vec4 s = U[7];
  l.z -= tummy(l.y, U[4].z);
  float t = (s.x - l.y) / (s.x - s.y);
  float k = 2.0 * clamp(t, 0.0, 1.0) - 1.0;
  float f = c1.w;
  float g = 0.0;
  g = g * k + f; f = f * k + c1.z;
  g = g * k + f; f = f * k + c1.y;
  g = g * k + f; f = f * k + c1.x;
  g = g * k + f; f = f * k + c0.w;
  g = g * k + f; f = f * k + c0.z;
  g = g * k + f; f = f * k + c0.y;
  g = g * k + f; f = f * k + c0.x;
  float inside = step(0.0, t) * step(t, 1.0);
  float w = t * (1.0 - t) * f;
  float dw = ((1.0 - 2.0 * t) * f + inside * t * (1.0 - t) * g * 2.0) / (s.x - s.y);
  float e = l.z / s.z;
  float r2 = l.x * l.x + e * e;
  float q = sqrt(r2) + sqrt(max(w, 0.0));
  return (r2 - w) / (sqrt(q * q * 1.04 + dw * dw) + 0.015);
}

// An arm is part of a circle, with a mitten and a thumb on its end. The
// second number is how near the mitten is.
vec2 arm(vec3 p, vec4 a0, vec4 a1, vec4 a2, vec4 a3, vec4 a4, vec4 a5, vec4 a6, float d, float blend) {
  float far = capsule(p, a6.xyz, a3.xyz + a4.xyz * (a5.w + a4.w * 0.5), a6.w, a6.w);
  if (far > 0.11) return vec2(min(d, far), 1000.0);
  vec3 q = p - a0.xyz;
  float x = dot(q, a1.xyz);
  float y = dot(q, a2.xyz);
  float z2 = max(dot(q, q) - x * x - y * y, 0.0);
  float an = clamp(atan(x, y), -a1.w, a1.w);
  vec2 e = vec2(x, y) - a0.w * vec2(sin(an), cos(an));
  float r = sqrt(dot(e, e) + z2) - mix(a2.w, a3.w, smoothstep(-a1.w, a1.w, an));
  vec3 h = a3.xyz;
  float m = capsule(p, h, h + a4.xyz * a5.w, a4.w, a4.w * 0.96);
  vec3 t0 = h + a5.xyz * a4.w * 0.40 - a4.xyz * a4.w * 0.25;
  m = smin(m, capsule(p, t0, t0 + a5.xyz * a4.w * 0.78 + a4.xyz * a4.w * 0.62, a4.w * 0.52, a4.w * 0.36), a4.w * 0.42);
  r = smin(r, m, 0.05);
  float n = length(p - a6.xyz);
  return vec2(smin(d, r, mix(blend, 0.012, smoothstep(0.10, 0.33, n))), m);
}

float leg(vec3 p, vec4 l0, vec4 l1, vec4 l2, vec4 l3, vec4 l4, float d, float blend) {
  float far = capsule(p, l0.xyz, l2.xyz, l0.w + 0.015, l4.w + 0.03);
  if (far > 0.11) return min(d, far);
  float r = capsule(p, l0.xyz, l1.xyz, l0.w, l1.w);
  vec3 q = p - l2.xyz;
  vec3 size = vec3(l2.w, l3.w, l4.w);
  vec3 s = cross(l4.xyz, l3.xyz);
  q = vec3(dot(q, s), dot(q, l4.xyz), dot(q, l3.xyz));
  float k0 = length(q / size);
  float k1 = length(q / (size * size));
  float f = k0 * (k0 - 1.0) / max(k1, 1e-4);
  vec3 up = l0.xyz - l2.xyz;
  float sole = -q.y - size.y * 0.52 - 1.0 + smoothstep(-0.15, 0.30, dot(up, l4.xyz) / max(length(up), 0.001));
  r = smax(smin(r, f, 0.06), sole, 0.035);
  return smin(d, r, blend);
}

// What he carries, and what it is made of: 1 white, 2 dark, 3 pale blue.
vec2 carried(vec3 p) {
  vec4 g = U[37];
  if (g.x < 0.5) return vec2(1000.0, 0.0);
  vec3 h = g.y < 0.5 ? U[13].xyz + U[14].xyz * U[14].w * 0.35 : U[20].xyz + U[21].xyz * U[21].w * 0.35;
  vec3 q = p - h;
  if (g.x < 1.5) {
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
  c = vec3(g.z * c.x - g.w * c.z, c.y, g.w * c.x + g.z * c.z);
  float body = roundBox(c, vec3(0.10, 0.215, 0.19), 0.05);
  vec2 e = abs(c.yz - vec2(0.28, 0.0)) - vec2(0.075, 0.075);
  float handle = length(vec2(length(max(e, 0.0)) + min(max(e.x, e.y), 0.0), c.x)) - 0.016;
  if (handle < body) return vec2(handle, 2.0);
  return vec2(body, abs(abs(c.z) - 0.095) < 0.022 ? 3.0 : 1.0);
}

// How far his headband stands out from his head, at this height.
float headband(vec3 l) {
  float y = (l.y - U[36].x - 0.05 * l.x) / U[36].y;
  y *= y;
  y *= y;
  return 0.026 * max(1.0 - y, 0.0) * step(0.5, l.y);
}

// All of him: how far, what it is (0 skin), and how near a hand is.
vec3 him(vec3 p) {
  vec3 l = rest(p);
  float scale = min(U[3].x, min(U[3].y, U[3].z));
  float d = bean(l) * scale;
  if (U[36].z < 9.0) d = smax(d, p.z - U[36].z, 0.09);
  if (U[36].y > 0.0) d -= headband(l);
  d = leg(p, U[24], U[25], U[26], U[27], U[28], d, U[9].w);
  vec2 a = arm(p, U[10], U[11], U[12], U[13], U[14], U[15], U[16], d, U[8].w);
  float near = a.y;
  d = leg(p, U[29], U[30], U[31], U[32], U[33], a.x, U[9].w);
  a = arm(p, U[17], U[18], U[19], U[20], U[21], U[22], U[23], d, U[8].w);
  near = min(near, a.y);
  vec3 o = vec3(a.x, 0.0, near);
  vec2 g = carried(p);
  if (g.x < o.x) o = vec3(g.x, g.y, g.x);
  return o;
}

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
  vec4 e0 = U[34];
  vec4 e1 = U[35];
  float kind = e1.x;
  float big = e0.z;
  float grow = 1.0 + max(big - 1.0, 0.0) * 0.5;
  float round = min(big, 1.0);
  vec2 pupil = mix(vec2(0.036, 0.0445), vec2(0.0315, 0.0405), round) * grow;
  vec2 white = vec2(0.0660, 0.0815) * round * grow;
  if (U[7].x > 1.5) {
    pupil *= 0.90;
    white *= vec2(0.86, 0.92);
  }
  vec2 at = vec2(U[36].w, U[7].w);
  vec2 q = l - vec2(side * at.x, at.y);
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
    float lift = U[39].z;
    c = mix(c, ink, stroke(q, vec2(-0.036, lift - t * 0.036), vec2(0.036, lift + t * 0.036), 0.0082, w) * e1.w);
  }
  return c;
}

vec3 face(vec3 skin, vec3 l, float w) {
  float cf = cos(U[39].y);
  float sf = sin(U[39].y);
  l = vec3(l.x * cf - l.z * sf, l.y - U[39].w, l.x * sf + l.z * cf);
  if (l.z < 0.02) return skin;
  vec3 ink = vec3(0.043, 0.047, 0.078);
  vec3 c = eye(skin, skin, l.xy, -1.0, w);
  c = eye(c, skin, l.xy, 1.0, w);
  if (U[35].x > 2.5) {
    // sunglasses
    vec2 q = l.xy - vec2(0.0, U[7].w);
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
  vec4 m0 = U[38];
  float m1 = U[39].x;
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
  float st = uTilt;
  float ct = sqrt(1.0 - st * st);
  float sx = (at.x - uOrigin.x) * uMetre;
  float sy = (uOrigin.y - at.y) * uMetre;
  vec3 rd = vec3(0.0, -max(st, 0.0005), -ct);
  vec3 up = vec3(0.0, ct, -st);
  vec3 ro = vec3(sx, 0.0, 0.0) + up * sy - rd * 5.0;

  // Only look where he could be.
  float t0 = 1000.0;
  float t1 = -1.0;
  vec3 lo = U[8].xyz - ro;
  vec3 hi = U[9].xyz - ro;
  if (lo.x < 0.0 && hi.x > 0.0) {
    vec2 ya = vec2(lo.y, hi.y) / rd.y;
    vec2 za = vec2(lo.z, hi.z) / rd.z;
    float from = max(min(ya.x, ya.y), min(za.x, za.y));
    float to = min(max(ya.x, ya.y), max(za.x, za.y));
    if (to > from) {
      t0 = from;
      t1 = to;
    }
  }
  bool under = at.y > uClip;
  if (under && (at.y - uClip) * uMetre > 0.17) t1 = -1.0;

  vec4 col = vec4(0.0);
  if (t1 > 0.0) {
    // One loop does it all: walk to his skin, feel its slope, then look for
    // shade nearby.
    int phase = 0;
    int k = 0;
    float t = t0;
    float nearest = 1000.0;
    float tm = t0;
    float shade = 0.0;
    float weight = 1.0;
    float reach = 0.0;
    float cover = 0.0;
    vec3 p = vec3(0.0);
    vec3 n = vec3(0.0);
    vec3 q = ro + rd * t;
    vec3 m = vec3(1000.0, 0.0, 1000.0);
    for (int i = 0; i < 80; i++) {
      vec3 a = him(q);
      if (phase == 0) {
        if (under) a.x = a.z > 9.0 ? max(a.x, 0.085) : max(a.x, a.z - 0.030);
        bool hit = a.x < uPixel * 0.30;
        if (hit || a.x < nearest) {
          nearest = a.x;
          tm = t;
          m = a;
        }
        t += max(a.x * 0.94, uPixel * 2.6);
        if (hit || t > t1 || i >= 71) {
          cover = hit ? 1.0 : clamp(1.15 - nearest / uPixel, 0.0, 1.0);
          if (cover < 0.004 || (under && m.z > 0.040)) {
            cover = 0.0;
            break;
          }
          p = ro + rd * tm;
          phase = 1;
          q = p + corner(0) * 0.0045;
        } else {
          q = ro + rd * t;
        }
      } else if (phase == 1) {
        n += corner(k) * a.x;
        k++;
        if (k > 3) {
          n = normalize(n);
          phase = 2;
          k = 1;
          reach = 0.052;
          q = p + n * reach;
        } else {
          q = p + corner(k) * 0.0045;
        }
      } else {
        shade += max(reach - a.x, 0.0) * weight;
        weight = 0.58;
        k++;
        if (k > 2) break;
        reach = 0.175;
        q = p + n * reach;
      }
    }
    if (cover > 0.0) {
      shade += max(0.17 - p.y + U[4].w, 0.0) * max(0.30 - n.y, 0.0) * 0.8 * step(-50.0, U[4].w);
      shade = clamp(1.0 - 2.7 * shade, 0.0, 1.0);
      vec2 uv = vec2(n.x * 0.5 + 0.5, 0.5 - dot(n, up) * 0.5) * 0.984 + 0.008;
      vec3 base = texture(uLight, uv).rgb;
      vec3 l = rest(p);
      float bright = dot(base, vec3(0.21, 0.72, 0.07));
      float px = uPixel * 1.25 / min(U[3].x, U[3].y);
      vec3 white = mix(vec3(0.715, 0.755, 0.885), vec3(1.0), smoothstep(0.20, 0.42, bright)) * mix(0.80, 1.0, shade);
      if (m.y > 0.5) {
        if (m.y < 1.5) base = white;
        else if (m.y < 2.5) base = vec3(0.115, 0.130, 0.215) + white * 0.14;
        else base = white * vec3(0.66, 0.75, 1.0);
      } else {
        base = mix(vec3(0.098, 0.165, 0.640), base, 0.30 + 0.70 * shade);
        if (m.z > 0.012) base = mix(base, face(base, l, px), smoothstep(0.05, 0.24, -dot(n, rd)));
        if (U[36].y > 0.0) {
          float band = clamp((U[36].y - abs(l.y - U[36].x - 0.05 * l.x)) / px + 0.5, 0.0, 1.0);
          // Only where it is the band: an arm against it, and the fold where
          // they meet, stand further out and stay blue.
          float off = bean(l) * min(U[3].x, min(U[3].y, U[3].z)) - headband(l);
          base = mix(base, white, band * (1.0 - smoothstep(0.003, 0.009, off - uPixel * 1.2)));
        }
      }
      if (U[36].z < 9.0) {
        float g = smoothstep(0.10, 0.0, U[36].z - p.z);
        base = mix(base, vec3(0.44, 0.56, 0.99), g * 0.26 * step(m.y, 0.5));
      }
      col = vec4(base * cover, cover);
    }
  }

  // A soft shadow on the floor, thrown a little to the left and back.
  if (col.a < 0.996 && uShadow > 0.0 && !under && U[4].w > -50.0) {
    float s = 0.0;
    float fl = U[4].w;
    vec2 f = vec2(sx, (fl * ct - sy) / max(st, 0.02));
    for (int j = 0; j < 2; j++) {
      vec4 q = j == 0 ? U[26] : U[31];
      float h = max(q.y - fl - 0.055, 0.0);
      vec2 d = (f - q.xz + vec2(0.05 + h * 0.25, 0.12 + h * 0.3)) / vec2(q.w * 1.7 + h * 0.4, q.w * 3.6 + h * 1.4);
      s += 0.36 * exp(-dot(d, d) * 1.5) / (1.0 + h * 7.0) * (1.0 - smoothstep(0.6, 1.5, h));
    }
    float h = max(U[1].w - U[3].w - fl, 0.0);
    vec2 d = (f - vec2(U[0].w - 0.16 - h * 0.3, U[2].w - 0.35)) / vec2(0.50 * U[3].x * (U[7].x > 1.5 ? 0.62 : 1.0) + h * 0.4, 2.3 + h * 2.0);
    s += 0.24 * exp(-dot(d, d) * 1.7) / (1.0 + h * 3.2) * (1.0 - smoothstep(0.6, 1.5, h));
    s = max(min(s, 0.5) - 0.022, 0.0) * uShadow * (1.0 - col.a);
    col += vec4(vec3(0.10, 0.17, 0.50) * s, s);
  }
  fragColor = col * uAlpha;
}
