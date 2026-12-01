"""Josh, the AURA FIT AI mascot, as a 3D panda cub, built in Blender from code.

One script makes everything: the model and its rig, six looping moves, the
renders (Cycles on the CPU) and the previews, in design/josh3d/:

    josh.blend                the scene; every move is on the timeline, named by markers
    frames/<move>/NNN.webp    each move's frames with alpha, 360 px tall, for the app
    sheet.png                 key frames of every move on the app's background
    preview.gif, preview.mp4  the moves one after another, each with its line

Run it from anywhere:

    blender -b -P app/tool/josh3d/build_josh.py
    blender -b -P app/tool/josh3d/build_josh.py -- --moves jump,happy --samples 16
    blender -b -P app/tool/josh3d/build_josh.py -- --stills     # key frames only, quick

It needs Blender 4.0 or newer. It also runs with Blender as a Python module
(pip install bpy==5.3.0 Pillow) as `python app/tool/josh3d/build_josh.py`.
Raw renders go to app/build/josh3d/, which git ignores. The previews need
Pillow and ffmpeg; if Blender's own Python has no Pillow, that step runs with
the system's python3 (`python3 build_josh.py --post-only` does just that step).

Josh is an original character: a chubby panda cub in an orange sweatband,
wristbands and sneakers. Keep him that way: no costume, shorts, sash or belt,
no martial-arts master look, and no lines or references from films.
"""

import argparse
import math
import shutil
import subprocess
import sys
import time
from pathlib import Path

try:
    import bpy
    import bmesh
    from mathutils import Euler, Matrix, Quaternion, Vector
    from mathutils.bvhtree import BVHTree
except ImportError:  # plain Python: only the preview step can run
    bpy = None

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = REPO / 'design' / 'josh3d'
BUILD = REPO / 'app' / 'build' / 'josh3d'
FONTS = REPO / 'app' / 'assets' / 'fonts'

FPS = 24
TAU = 2 * math.pi

# The app's colours.
APP_BG = '#17151F'
APP_ORANGE = '#FF7A00'
APP_PAPER = '#F4F1EA'

# Josh's colours.
FUR = '#F4F1EA'       # warm off-white
INK = '#1E1C24'       # soft black: ears, arms, legs and eye patches
ORANGE = '#FF7A00'    # the AURA gear
SHOE = '#FBFAF6'
SOLE = '#DDD7CC'
MOUTH = '#3A1824'
TONGUE = '#FF8C98'
BLUSH = '#FF9FAE'

# Proportions, in metres (only the ratios matter). He's 1.29 tall and his head
# 0.57: about 2.3 heads. The head is wider than it is tall.
HEAD_R = (0.345, 0.30, 0.285)   # half width, depth and height
NECK_Z = 0.70                   # the head turns about here
HEAD_C = 0.305                  # the head's centre, above the neck
PELVIS_Z = 0.20                 # the body leans and twists about here
CHEST_Z = 0.50                  # the arms and head hang from here
BODY_C = 0.435                  # the body's centre
BODY_R = (0.31, 0.285, 0.35)    # before the pear shape
SHOULDER = (0.235, 0.0, 0.61)
UPPER_ARM, FOREARM = 0.15, 0.12
HIP = (0.125, 0.0, 0.20)
THIGH = SHIN = 0.072
ANKLE_Z = 0.068

# The face, seen from the front, relative to the head's centre (x, z).
EYE = dict(x=0.118, z=-0.018, r=0.058)
PATCH = dict(x=0.128, z=-0.034, a=0.072, b=0.104, tilt=28.0)
BROW = dict(x=0.114, z=0.08, half=0.034, r=0.012)
MUZZLE = dict(z=-0.155, r=(0.108, 0.075, 0.082), out=0.05)
NOSE_Z = -0.112
MOUTH_Z = -0.160
BLUSH_AT = dict(x=0.222, z=-0.128, a=0.034, b=0.021)
BAND = dict(z_front=0.165, z_back=0.21, width=0.075, thick=0.024)
EAR_AT = (0.215, 0.015)

# The camera frames this much of the scene at Josh's depth, for every move.
FRAME_LO, FRAME_HI = -0.08, 1.78
CAM_Z, LENS = 0.72, 70.0


# --------------------------------------------------------------------------
# Small maths


def clamp(v, lo, hi):
    return lo if v < lo else hi if v > hi else v


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def ballistic(f, t0, t1, height):
    """Height of a hop that leaves the ground at frame t0 and lands at t1."""
    if f <= t0 or f >= t1:
        return 0.0
    u = (f - t0) / (t1 - t0)
    return 4 * height * u * (1 - u)


def loop_curve(n, keys):
    """A curve that loops over n frames through (frame, value[, mode]) keys.

    It's smooth through the keys, with Catmull-Rom slopes clamped so it never
    overshoots, and flat at every peak and dip and at keys marked 'flat'. A key
    marked 'lin' goes straight to the next one, 'step' holds until it. Frame n
    is frame 0 again, so the loop has no seam.
    """
    ks = sorted((float(k[0]), float(k[1]), k[2] if len(k) > 2 else '') for k in keys)
    ks = [k for k in ks if k[0] < n]
    if not ks or ks[0][0] != 0:
        raise ValueError('a loop needs a key at frame 0')
    count = len(ks)

    def key(j):
        q, r = divmod(j, count)
        t, v, m = ks[r]
        return t + q * n, v, m

    slopes = []
    for i in range(count):
        t, v, m = ks[i]
        tp, vp, _ = key(i - 1)
        tn, vn, _ = key(i + 1)
        d0, d1 = (v - vp) / (t - tp), (vn - v) / (tn - t)
        if m == 'flat' or d0 * d1 <= 0:
            slopes.append(0.0)
        else:
            lim = 3 * min(abs(d0), abs(d1))
            slopes.append(clamp((vn - vp) / (tn - tp), -lim, lim))

    def curve(f):
        f = f % n
        i = count - 1
        for j in range(1, count):
            if ks[j][0] > f:
                i = j - 1
                break
        t0, v0, m0 = key(i)
        t1, v1, _ = key(i + 1)
        h = t1 - t0
        u = (f - t0) / h
        if m0 == 'step':
            return v0
        if m0 == 'lin':
            return v0 + (v1 - v0) * u
        s0, s1 = slopes[i % count], slopes[(i + 1) % count]
        return ((2 * u ** 3 - 3 * u ** 2 + 1) * v0 + (u ** 3 - 2 * u ** 2 + u) * h * s0
                + (-2 * u ** 3 + 3 * u ** 2) * v1 + (u ** 3 - u ** 2) * h * s1)

    return curve


# --------------------------------------------------------------------------
# The moves. Each is a function from a frame to a pose: a dict of channels,
# with angles in degrees. Every move loops: its frame n is its frame 0.

REST = {
    'root.x': 0.0, 'root.y': 0.0, 'root.z': 0.0, 'root.rz': 0.0,
    'squash': 1.0, 'breath': 0.0,
    'pelvis.dz': 0.0, 'pelvis.rx': 0.0, 'pelvis.ry': 0.0, 'pelvis.rz': 0.0,
    'chest.rx': 0.0, 'chest.ry': 0.0, 'chest.rz': 0.0,
    'head.rx': 0.0, 'head.ry': 0.0, 'head.rz': 0.0, 'head.sq': 1.0,
    'eye.L': 1.0, 'eye.R': 1.0, 'happy.L': 0.0, 'happy.R': 0.0,
    'brow': 0.0, 'brow.ang': 0.0,
    'smile': 1.0, 'flat': 0.0, 'open': 0.0, 'grin': 0.0, 'blush': 1.0, 'bicep': 0.0,
}
# An arm is four numbers, for his left arm (the right one mirrors): lift (0
# hanging down, 90 level, 180 straight up), aim (which way it points: 0
# forward, 90 out to his side, negative across him), twist (which way the
# elbow bends) and elbow bend. A leg is where its ankle goes, from where it
# stands, plus the sole's pitch (positive lifts the toes).
ARM = ('lift', 'aim', 'twist', 'elbow')
for _s in 'LR':
    REST.update({
        f'arm.{_s}.lift': 32.0, f'arm.{_s}.aim': 70.0, f'arm.{_s}.twist': 0.0, f'arm.{_s}.elbow': 16.0,
        f'leg.{_s}.x': 0.0, f'leg.{_s}.y': 0.0, f'leg.{_s}.z': 0.0, f'leg.{_s}.pitch': 0.0,
    })


def set_arm(p, side, pose):
    for k in ARM:
        p[f'arm.{side}.{k}'] = pose[k]


def arm_curves(n, keys):
    """Curves for one arm from keys of (frame, lift, aim, twist, elbow[, mode])."""
    return {k: loop_curve(n, [(key[0], key[1 + i]) + tuple(key[5:]) for key in keys])
            for i, k in enumerate(ARM)}


def apply_arm(p, side, curves, f):
    for k, c in curves.items():
        p[f'arm.{side}.{k}'] = c(f)


def make_idle(n):
    blink = loop_curve(n, [(0, 1), (29, 1, 'flat'), (31, 0.05, 'flat'), (32, 0.05, 'flat'), (35, 1, 'flat')])

    def pose(f):
        p = dict(REST)
        w = TAU * f / n
        b = 0.5 - 0.5 * math.cos(w)
        p['breath'] = b
        p['squash'] = 1.0 - 0.012 * b
        p['pelvis.ry'] = 2.4 * math.sin(w)
        p['chest.ry'] = 1.2 * math.sin(w - 0.6)
        p['head.ry'] = -3.0 * math.sin(w - 1.1)
        p['head.rx'] = -2.0 + 2.0 * math.sin(2 * w - 0.4)
        p['head.rz'] = 4.0 * math.sin(w + 0.9)
        p['root.x'] = 0.004 * math.sin(w)
        for side, ph in (('L', 0.0), ('R', math.pi)):
            p[f'arm.{side}.lift'] = 32 + 2.5 * math.sin(w + ph - 0.7)
            p[f'arm.{side}.aim'] = 70 - 4 * math.sin(w + ph + 0.4)
            p[f'arm.{side}.elbow'] = 16 + 6 * (0.5 - 0.5 * math.cos(w + ph))
        p['eye.L'] = p['eye.R'] = blink(f)
        return p

    return pose


def make_jump(n):
    takeoff, landing, height = 9, 25, 0.36
    sq = loop_curve(n, [(0, 1.0), (3, 0.97), (7, 0.78, 'flat'), (10, 1.16), (13, 1.02), (17, 0.97),
                        (22, 1.0), (24, 1.06), (26, 0.80, 'flat'), (30, 1.05), (33, 0.98), (36, 1.0)])
    lean = loop_curve(n, [(0, 0), (7, 12, 'flat'), (10, -4), (17, 0), (26, 9), (31, -2), (35, 0)])
    head = loop_curve(n, [(0, 0), (6, 9), (11, -12), (17, -6), (24, -2), (27, 11), (31, -3), (35, 0)])
    head_sq = loop_curve(n, [(0, 1), (25, 1, 'flat'), (27, 0.9), (30, 1.05), (33, 1.0)])
    arm = arm_curves(n, [(0, 32, 70, 0, 16), (7, 42, 160, 0, 30), (10, 100, 70, 30, 25),
                         (13, 150, 85, 60, 18), (17, 148, 88, 60, 30), (20, 152, 88, 60, 14),
                         (23, 125, 82, 50, 20), (26, 70, 65, 10, 45), (30, 40, 68, 0, 22),
                         (35, 32, 70, 0, 16)])
    feet_z = loop_curve(n, [(0, 0), (9, 0, 'flat'), (12, 0.02), (17, 0.055), (21, 0.03), (24, 0, 'flat')])
    feet_y = loop_curve(n, [(0, 0), (9, 0, 'flat'), (17, 0.025), (24, 0, 'flat')])
    pitch = loop_curve(n, [(0, 0), (7, 0, 'flat'), (9, -25), (12, -15), (17, -10), (23, 5), (25, 0, 'flat')])
    eyes = loop_curve(n, [(0, 1), (6, 0.8, 'flat'), (10, 1.12), (22, 1.1), (26, 0.72, 'flat'), (30, 1)])
    mouth = loop_curve(n, [(0, 0), (9, 0, 'flat'), (12, 0.9), (22, 0.85), (25, 0.3), (27, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        p['root.z'] = ballistic(f, takeoff, landing, height)
        p['squash'] = sq(f)
        p['pelvis.rx'] = lean(f)
        p['head.rx'] = head(f)
        p['head.sq'] = head_sq(f)
        apply_arm(p, 'L', arm, f)
        apply_arm(p, 'R', arm, f - 1)   # a frame behind: not quite in step
        for side in 'LR':
            p[f'leg.{side}.z'] = feet_z(f)
            p[f'leg.{side}.y'] = feet_y(f)
            p[f'leg.{side}.pitch'] = pitch(f)
        p['eye.L'] = p['eye.R'] = eyes(f)
        p['open'] = mouth(f)
        return p

    return pose


def make_dance(n):
    """A step-touch to his left then his right, 120 bpm, waving each side."""
    sway = 0.045
    hip_x = HIP[0]
    # The waving arm, keyed over the whole loop; the other arm plays it half a loop later.
    wave = arm_curves(n, [(0, 40, 75, 15, 34), (4, 128, 95, 85, 12), (7, 132, 95, 85, 48),
                          (10, 134, 95, 85, 8), (13, 132, 95, 85, 48), (16, 130, 95, 85, 8),
                          (19, 128, 95, 85, 40), (24, 45, 80, 20, 30), (30, 38, 55, 10, 50),
                          (38, 40, 58, 12, 44), (44, 38, 62, 12, 38)])
    blink = loop_curve(n, [(0, 1), (39, 1, 'flat'), (41, 0.05, 'flat'), (44, 1, 'flat')])

    def foot_x(f):
        """Where his left foot is on the floor, and how high: it steps out on
        frames 0-12 (lifted), stays put, then slides back in on frames 36-48.
        His right foot does the same, mirrored, half a loop later."""
        f = f % n
        start, end = -sway + hip_x, sway + hip_x
        if f < 12:
            return mix(start, end, smoothstep(0, 1, f / 12)), 0.035 * math.sin(math.pi * f / 12)
        if f < 36:
            return end, 0.0
        return mix(end, start, smoothstep(0, 1, (f - 36) / 12)), 0.0

    def pose(f):
        p = dict(REST)
        w = TAU * f / n
        root_x = -sway * math.cos(w)
        p['root.x'] = root_x
        p['root.rz'] = 9 * math.sin(w)
        beat = 0.5 + 0.5 * math.cos(TAU * f / 12)            # 1 on every count
        late = 0.5 + 0.5 * math.cos(TAU * (f - 2) / 12)      # the head, two frames behind
        s = 1.02 - 0.06 * beat
        p['squash'] = s
        p['pelvis.dz'] = -0.006 * beat
        p['pelvis.ry'] = 7 * math.sin(w)
        p['chest.ry'] = -2 * math.sin(w - 0.5)
        p['head.rx'] = -2 + 8 * late
        p['head.ry'] = -6 * math.sin(w - 0.6)
        apply_arm(p, 'L', wave, f)
        apply_arm(p, 'R', wave, f - n / 2)
        for side, sign in (('L', 1), ('R', -1)):
            x, lift = foot_x(f if side == 'L' else f - n / 2)
            offset = sign * x - (root_x + sign * hip_x)
            p[f'leg.{side}.x'] = offset * math.sqrt(s)
            p[f'leg.{side}.z'] = lift
            p[f'leg.{side}.pitch'] = 12 * lift / 0.035
        p['open'] = 0.35 + 0.1 * beat
        p['eye.L'] = p['eye.R'] = blink(f)
        return p

    return pose


def make_punch(n):
    """Boxing, side on to the camera: guard, jab, cross, a front kick, guard."""
    guard_l = dict(lift=60, aim=18, twist=0, elbow=124)
    guard_r = dict(lift=55, aim=12, twist=0, elbow=132)
    jab = dict(lift=86, aim=-12, twist=0, elbow=4)
    cross = dict(lift=86, aim=34, twist=0, elbow=4)
    tuck = dict(lift=62, aim=20, twist=0, elbow=132)
    jab_w = loop_curve(n, [(0, 0), (4, 0, 'flat'), (7, 1, 'flat'), (8, 1, 'flat'), (11, 0, 'flat')])
    cross_w = loop_curve(n, [(0, 0), (12, 0, 'flat'), (15, 1, 'flat'), (16, 1, 'flat'), (20, 0, 'flat')])
    tuck_w = loop_curve(n, [(0, 0), (20, 0, 'flat'), (23, 1), (32, 1), (36, 0, 'flat')])
    sq = loop_curve(n, [(0, 0.965), (2, 0.95), (4, 0.965), (7, 0.945), (10, 0.97), (12, 0.965),
                        (15, 0.92, 'flat'), (19, 0.97), (22, 1.0), (27, 1.02), (31, 0.99),
                        (35, 0.93, 'flat'), (39, 0.975)])
    chest = loop_curve(n, [(0, 0), (4, 0, 'flat'), (7, -12), (9, -10), (11, 0), (12, 0, 'flat'),
                           (15, 10, 'flat'), (16, 10), (20, 2), (26, -8), (32, -4), (36, 0)])
    hips = loop_curve(n, [(0, 0), (12, 0, 'flat'), (15, 10), (17, 10), (21, 0, 'flat')])
    lean = loop_curve(n, [(0, 6), (7, 9), (11, 6), (15, 10), (20, 6), (23, -4), (26, -14, 'flat'),
                          (29, -13), (33, -2), (36, 8), (40, 6)])
    lunge = loop_curve(n, [(0, 0), (12, 0, 'flat'), (15, -0.03, 'flat'), (19, 0, 'flat')])
    head_turn = loop_curve(n, [(0, 12), (4, 12, 'flat'), (7, 6), (11, 12), (15, 18), (20, 12, 'flat')])
    kick_y = loop_curve(n, [(0, 0.035), (20, 0.035, 'flat'), (23, -0.05), (26, -0.13, 'flat'),
                            (29, -0.13, 'flat'), (32, -0.05), (35, 0.035, 'flat')])
    kick_z = loop_curve(n, [(0, 0), (12, 0, 'flat'), (15, 0.012), (18, 0, 'flat'), (20, 0, 'flat'),
                            (23, 0.07), (26, 0.065), (29, 0.065), (32, 0.07), (35, 0, 'flat')])
    kick_pitch = loop_curve(n, [(0, 0), (12, 0, 'flat'), (15, -18), (18, 0), (23, 10), (26, 35, 'flat'),
                                (29, 35), (32, 10), (35, 0, 'flat')])
    hup = loop_curve(n, [(0, 0), (5, 0, 'flat'), (7, 0.35), (9, 0, 'flat'), (13, 0, 'flat'), (15, 0.45),
                         (18, 0, 'flat'), (24, 0, 'flat'), (26, 0.5), (29, 0.4), (31, 0, 'flat')])

    def blend(a, b, t):
        return {k: mix(a[k], b[k], t) for k in a}

    def pose(f):
        p = dict(REST)
        p['root.rz'] = -36
        p['root.y'] = lunge(f)
        p['squash'] = sq(f)
        p['chest.rz'] = chest(f)
        p['pelvis.rz'] = hips(f)
        p['pelvis.rx'] = lean(f)
        p['head.rx'] = 3
        p['head.rz'] = head_turn(f)   # keeps his face to us
        t = tuck_w(f)
        set_arm(p, 'L', blend(blend(guard_l, tuck, t * 0.6), jab, jab_w(f)))
        set_arm(p, 'R', blend(blend(guard_r, tuck, t), cross, cross_w(f)))
        p['leg.L.y'], p['leg.L.x'] = -0.03, 0.005
        p['leg.R.y'], p['leg.R.x'] = kick_y(f), -0.005
        p['leg.R.z'] = kick_z(f)
        p['leg.R.pitch'] = kick_pitch(f)
        p['brow'], p['brow.ang'] = 1.0, 32.0
        p['flat'] = 0.65
        p['eye.L'] = p['eye.R'] = 0.82
        p['open'] = hup(f)
        return p

    return pose


def make_happy(n):
    """Two bouncy hops, laughing with his eyes shut."""
    hop = n // 2
    keys = [(0, 0.84, 'flat'), (3, 1.09), (6, 1.0), (9, 0.98), (12, 1.02), (14, 1.0), (16, 0.88)]
    sq = loop_curve(n, keys + [(f + hop, v) + tuple(m) for f, v, *m in keys])
    cheer = [(0, 120, 85, 75, 45), (3, 150, 85, 75, 20), (9, 158, 85, 75, 12), (14, 140, 85, 75, 30)]
    arm = arm_curves(n, cheer + [(f + hop, *rest) for f, *rest in cheer])
    tilt = loop_curve(n, [(0, 0), (8, 9), (hop, 0), (hop + 8, -9)])
    nod = loop_curve(n, [(0, 6), (8, -5), (hop, 6), (hop + 8, -5)])
    turn = loop_curve(n, [(0, 0), (8, 7), (hop, 0), (hop + 8, -7)])
    laugh = loop_curve(n, [(0, 0.8), (8, 1.0), (16, 0.8), (hop + 8, 1.0)])
    kick = loop_curve(n, [(0, 0), (3, 0, 'flat'), (8, 1), (13, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        k = f % hop
        p['root.z'] = ballistic(k, 3, 14, 0.12)
        p['squash'] = sq(f)
        p['head.ry'] = tilt(f)
        p['pelvis.ry'] = -0.5 * tilt(f)
        p['head.rx'] = nod(f)
        p['root.rz'] = turn(f)
        apply_arm(p, 'L', arm, f)
        apply_arm(p, 'R', arm, f - 1)
        kick_side = 'L' if f < hop else 'R'
        for side in 'LR':
            amount = kick(k) if side == kick_side else 0.4 * kick(k)
            p[f'leg.{side}.y'] = 0.04 * amount
            p[f'leg.{side}.z'] = 0.05 * amount
            p[f'leg.{side}.pitch'] = -15 * amount
        p['happy.L'] = p['happy.R'] = 1.0
        p['open'] = laugh(f)
        p['blush'] = 1.25
        return p

    return pose


def make_motivated(n):
    """A fist pump, then a double-biceps flex with a grin (and a wink)."""
    flex = [(20, 106, 92, 90, 98), (24, 108, 92, 90, 112), (27, 106, 92, 90, 98), (30, 108, 92, 90, 112),
            (33, 106, 92, 90, 100), (36, 60, 60, 30, 70), (39, 34, 68, 10, 24)]
    pump = arm_curves(n, [(0, 32, 70, 0, 16), (5, 125, 25, 0, 85), (8, 40, 30, 0, 125, 'flat'),
                          (10, 55, 30, 0, 110), (13, 36, 25, 0, 130, 'flat'), (16, 60, 80, 45, 110)] + flex)
    other = arm_curves(n, [(0, 32, 70, 0, 16), (5, 30, 65, 0, 34), (13, 32, 65, 0, 40),
                           (16, 60, 80, 45, 110)] + flex)
    sq = loop_curve(n, [(0, 1.0), (5, 1.03), (8, 0.9, 'flat'), (10, 0.98), (13, 0.93), (16, 1.0),
                        (19, 1.07), (22, 1.0), (24, 0.98), (27, 1.0), (30, 0.98), (33, 1.0),
                        (38, 0.96), (41, 1.0)])
    lean = loop_curve(n, [(0, 0), (5, -5), (8, 10, 'flat'), (10, 4), (13, 8), (16, 0), (20, -5),
                          (33, -5), (38, 2), (42, 0)])
    chest = loop_curve(n, [(0, 0), (16, 0, 'flat'), (20, -5, 'flat'), (33, -5, 'flat'), (38, 0, 'flat')])
    head = loop_curve(n, [(0, 0), (5, -8), (8, 10), (10, 2), (13, 8), (17, 0), (20, -6),
                          (33, -6), (38, 0)])
    head_tilt = loop_curve(n, [(0, 0), (20, 0, 'flat'), (24, 5), (30, -3), (34, 0, 'flat')])
    brow = loop_curve(n, [(0, 0), (3, 1, 'flat'), (14, 1, 'flat'), (18, 0, 'flat')])
    shout = loop_curve(n, [(0, 0), (6, 0, 'flat'), (8, 0.85), (11, 0.6), (13, 0.75), (16, 0, 'flat')])
    grin = loop_curve(n, [(0, 0), (16, 0, 'flat'), (19, 1, 'flat'), (34, 1, 'flat'), (38, 0, 'flat')])
    eyes = loop_curve(n, [(0, 1), (7, 0.8), (14, 0.8), (18, 1), (21, 0.9), (34, 0.9), (38, 1)])
    wink = loop_curve(n, [(0, 0), (25, 0, 'flat'), (26, 1, 'flat'), (30, 1, 'flat'), (31, 0, 'flat')])
    bicep = loop_curve(n, [(0, 0), (16, 0, 'flat'), (20, 0.9), (24, 1.2), (27, 0.9), (30, 1.2), (33, 0.95),
                           (38, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        p['squash'] = sq(f)
        p['pelvis.rx'] = lean(f)
        p['chest.rx'] = chest(f)
        p['chest.ry'] = 2.0 * math.sin(TAU * (f - 20) / 6) if 20 <= f <= 32 else 0.0   # two flexing shakes
        p['head.rx'] = head(f)
        p['head.ry'] = head_tilt(f)
        apply_arm(p, 'R', pump, f)
        apply_arm(p, 'L', other, f)
        p['brow'], p['brow.ang'] = brow(f), 30.0
        p['open'] = shout(f)
        p['grin'] = grin(f)
        p['eye.L'] = p['eye.R'] = eyes(f)
        p['happy.L'] = wink(f)
        p['bicep'] = bicep(f)
        return p

    return pose


class Move:
    def __init__(self, name, n, line, sheet, make):
        self.name, self.n, self.line, self.sheet, self.make = name, n, line, sheet, make

    @property
    def seconds(self):
        return self.n / FPS


# The order they play in the preview, with a line for each (written fresh,
# never from a film) and the key frames the contact sheet shows.
MOVES = [
    Move('idle', 48, "Deep breath. You're ready.", (0, 10, 20, 31, 36, 44), make_idle),
    Move('jump', 38, 'Light feet. Strong heart.', (0, 7, 10, 17, 26, 31), make_jump),
    Move('dance', 48, 'Move a little. Smile a lot.', (0, 8, 16, 24, 32, 40), make_dance),
    Move('punch', 43, 'Throw your best at today.', (0, 7, 15, 23, 27, 36), make_punch),
    Move('happy', 34, 'Tiny wins still count.', (0, 4, 8, 17, 21, 25), make_happy),
    Move('motivated', 43, 'You did the work. Flex it.', (0, 5, 8, 20, 24, 28), make_motivated),
]
SLOT = 100   # each move starts on its own hundred in the .blend's timeline


# --------------------------------------------------------------------------
# Blender: materials


def lin(hexstr, alpha=1.0):
    """An sRGB hex colour as the linear RGBA Blender's nodes take."""
    h = hexstr.lstrip('#')

    def c(v):
        v /= 255
        return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4

    return (c(int(h[0:2], 16)), c(int(h[2:4], 16)), c(int(h[4:6], 16)), alpha)


def node_tree(idblock):
    if idblock.node_tree is None:   # Blender 4.x; 5.x always has one
        idblock.use_nodes = True
    return idblock.node_tree


def material(name, color, rough=0.55, sheen=0.0, sss=0.0, coat=0.0, spec=0.5, emit=0.0, ao=0.3):
    """Smooth and matte, like a vinyl toy: a Principled BSDF with a touch of
    sheen, some with a little subsurface, and ambient occlusion darkening the
    creases."""
    m = bpy.data.materials.new(name)
    nt = node_tree(m)
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    inp = bsdf.inputs

    def put(key, value):
        if key in inp:
            inp[key].default_value = value

    put('Roughness', rough)
    put('Specular IOR Level', spec)
    put('Sheen Weight', sheen)
    put('Sheen Roughness', 0.45)
    put('Subsurface Weight', sss)
    put('Subsurface Radius', (1.0, 0.55, 0.35))
    put('Subsurface Scale', 0.025)
    put('Coat Weight', coat)
    put('Coat Roughness', 0.04)
    col = lin(color)
    if emit:
        put('Emission Color', col)
        put('Emission Strength', emit)
    if ao > 0:
        occ = nt.nodes.new('ShaderNodeAmbientOcclusion')
        occ.samples = 8
        occ.inputs['Distance'].default_value = 0.12
        rng = nt.nodes.new('ShaderNodeMapRange')
        rng.inputs['To Min'].default_value = 1.0 - ao
        rng.inputs['To Max'].default_value = 1.0
        tint = nt.nodes.new('ShaderNodeVectorMath')
        tint.operation = 'SCALE'
        tint.inputs[0].default_value = col[:3]
        nt.links.new(occ.outputs['AO'], rng.inputs['Value'])
        nt.links.new(rng.outputs[0], tint.inputs['Scale'])
        nt.links.new(tint.outputs[0], inp['Base Color'])
    else:
        inp['Base Color'].default_value = col
    m.diffuse_color = col   # how it looks in Blender's solid view
    return m


def eye_material():
    """Glossy and dark, a shade lighter at the rim so the eye reads on the patch."""
    m = material('Eye', '#0C0B10', rough=0.25, coat=1.0, spec=0.6, ao=0)
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    lw = nt.nodes.new('ShaderNodeLayerWeight')
    lw.inputs['Blend'].default_value = 0.35
    ramp = nt.nodes.new('ShaderNodeValToRGB')
    ramp.color_ramp.elements[0].position = 0.25
    ramp.color_ramp.elements[0].color = lin('#0B0A0F')
    ramp.color_ramp.elements[1].position = 0.95
    ramp.color_ramp.elements[1].color = lin('#3E3552')
    nt.links.new(lw.outputs['Facing'], ramp.inputs['Fac'])
    nt.links.new(ramp.outputs['Color'], bsdf.inputs['Base Color'])
    return m


def make_materials():
    return dict(
        fur=material('Fur', FUR, rough=0.55, sheen=0.3, sss=0.08),
        ink=material('Fur dark', INK, rough=0.6, sheen=0.6),
        patch=material('Eye patch', INK, rough=0.62, sheen=0.4, ao=0.15),
        lid=material('Happy eye', FUR, rough=0.4, ao=0),
        orange=material('AURA orange', ORANGE, rough=0.55, sheen=0.35),
        eye=eye_material(),
        shine=material('Eye shine', '#FFFFFF', rough=0.3, emit=1.6, ao=0),
        nose=material('Nose', INK, rough=0.32, spec=0.6, ao=0.1),
        mouth=material('Mouth', MOUTH, rough=0.5, ao=0),
        tongue=material('Tongue', TONGUE, rough=0.45, ao=0),
        teeth=material('Teeth', '#FFFFFF', rough=0.4, ao=0),
        blush=material('Blush', BLUSH, rough=0.6, ao=0),
        shoe=material('Sneaker', SHOE, rough=0.45, sheen=0.15),
        sole=material('Sole', SOLE, rough=0.6),
        floor=material('Floor', APP_BG, rough=0.8, ao=0),
    )


# --------------------------------------------------------------------------
# Blender: meshes


class Builder:
    def __init__(self, scene):
        self.scene = scene
        self.col = scene.collection

    def empty(self, name, parent=None, loc=(0, 0, 0), mode='XYZ', size=0.04):
        ob = bpy.data.objects.new(name, None)
        ob.empty_display_type = 'PLAIN_AXES'
        ob.empty_display_size = size
        ob.rotation_mode = mode
        self.col.objects.link(ob)
        ob.parent = parent
        ob.location = loc
        return ob

    def mesh(self, name, bm, mat, parent=None, loc=(0, 0, 0), subsurf=2):
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        me.update()
        if mat is not None:
            me.materials.append(mat)
        ob = bpy.data.objects.new(name, me)
        self.col.objects.link(ob)
        ob.parent = parent
        ob.location = loc
        if subsurf:
            mod = ob.modifiers.new('Subdivision', 'SUBSURF')
            mod.levels = subsurf
            mod.render_levels = subsurf
        return ob


def sphere_bm(cuts=7):
    """A quad sphere (a cube blown up round): no poles to pinch when subdivided."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    for v in bm.verts:
        v.co.normalize()
    return bm


def blob_bm(shape, cuts=7):
    bm = sphere_bm(cuts)
    for v in bm.verts:
        v.co = Vector(shape(v.co.copy()))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def ellipsoid_bm(r, center=(0, 0, 0), cuts=6, rot=None):
    c = Vector(center)

    def shape(p):
        q = Vector((p.x * r[0], p.y * r[1], p.z * r[2]))
        return (rot @ q if rot else q) + c

    return blob_bm(shape, cuts)


def capsule_bm(length, r0, r1, cuts=7):
    """A rounded limb from the origin down to (0, 0, -length)."""
    def shape(p):
        if p.z >= 0:
            return (p.x * r0, p.y * r0, p.z * r0)
        return (p.x * r1, p.y * r1, -length + p.z * r1)

    return blob_bm(shape, cuts)


def torus_bm(R, r, height=1.3, segs=32, sides=12, center=(0, 0, 0)):
    """A band round the z axis: a torus, taller than it is thick."""
    bm = bmesh.new()
    c = Vector(center)
    rings = []
    for i in range(segs):
        u = TAU * i / segs
        rings.append([bm.verts.new(c + Vector(((R + r * math.cos(v)) * math.cos(u),
                                               (R + r * math.cos(v)) * math.sin(u),
                                               r * height * math.sin(v))))
                      for v in (TAU * j / sides for j in range(sides))])
    for i in range(segs):
        a, b = rings[i], rings[(i + 1) % segs]
        for j in range(sides):
            bm.faces.new((a[j], b[j], b[(j + 1) % sides], a[(j + 1) % sides]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def tube_bm(points, radius, segs=12, cap=3, up=(0, 0, 1)):
    """A tube through points, with round ends. radius is r, (r_wide, r_thin),
    or a function of 0..1 along the tube giving either."""
    pts = [Vector(p) for p in points]
    n = len(pts)
    tan = [(pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized() for i in range(n)]
    upv = Vector(up)
    nrm = (upv - tan[0] * upv.dot(tan[0])).normalized()
    frames = []
    for i in range(n):
        if i:
            nrm = tan[i - 1].rotation_difference(tan[i]) @ nrm
            nrm = (nrm - tan[i] * nrm.dot(tan[i])).normalized()
        frames.append((tan[i], nrm, tan[i].cross(nrm)))

    def rad(i):
        r = radius(i / (n - 1)) if callable(radius) else radius
        return r if isinstance(r, tuple) else (r, r)

    bm = bmesh.new()

    def ring(c, fr, rn, rb):
        _, nn, bb = fr
        return [bm.verts.new(c + nn * (rn * math.cos(a)) + bb * (rb * math.sin(a)))
                for a in (TAU * k / segs for k in range(segs))]

    rings = []
    rn, rb = rad(0)
    tip0 = bm.verts.new(pts[0] - tan[0] * min(rn, rb))
    for j in range(1, cap + 1):
        th = (math.pi / 2) * j / (cap + 1)
        rings.append(ring(pts[0] - tan[0] * (min(rn, rb) * math.cos(th)), frames[0],
                          rn * math.sin(th), rb * math.sin(th)))
    for i in range(n):
        rings.append(ring(pts[i], frames[i], *rad(i)))
    rn, rb = rad(n - 1)
    for j in range(cap, 0, -1):
        th = (math.pi / 2) * j / (cap + 1)
        rings.append(ring(pts[-1] + tan[-1] * (min(rn, rb) * math.cos(th)), frames[-1],
                          rn * math.sin(th), rb * math.sin(th)))
    tip1 = bm.verts.new(pts[-1] + tan[-1] * min(rn, rb))
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    for k in range(segs):
        bm.faces.new((tip0, rings[0][(k + 1) % segs], rings[0][k]))
        bm.faces.new((tip1, rings[-1][k], rings[-1][(k + 1) % segs]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


class Surface:
    """Rays onto the face from the front, to lay features on it."""

    def __init__(self, *objects):
        dg = bpy.context.evaluated_depsgraph_get()
        self.trees = [BVHTree.FromObject(ob, dg) for ob in objects]

    def hit(self, x, z, origin_y=-3.0):
        best = None
        for tree in self.trees:
            loc, nrm, _, dist = tree.ray_cast(Vector((x, origin_y, z)), Vector((0, 1, 0)), 10.0)
            if loc is not None and (best is None or dist < best[2]):
                best = (loc, nrm, dist)
        if best is None:
            raise RuntimeError(f'nothing on the face at x={x:.3f}, z={z:.3f}')
        return best[0], best[1]

    def path(self, pts2d, lift):
        out = []
        for x, z in pts2d:
            p, nrm = self.hit(x, z)
            out.append(p + nrm * lift)
        return out


def decal_bm(surface, outline, center, lift=0.004, sink=0.008, rings=5, origin=None):
    """A thin pad lying on the face, from a 2D outline (x, z) seen from the
    front, counterclockwise. Its edge tucks under the surface, so it looks
    like part of the toy. Coordinates are moved so origin is (0, 0, 0)."""
    o = Vector(origin) if origin is not None else Vector((0, 0, 0))
    bm = bmesh.new()
    cx, cz = center
    m = len(outline)
    grid = []
    for k in range(1, rings + 1):
        t = k / rings
        row = []
        for x, z in outline:
            p, nrm = surface.hit(cx + (x - cx) * t, cz + (z - cz) * t)
            row.append(bm.verts.new(p + nrm * (lift if k < rings else lift * 0.55) - o))
        grid.append(row)
    p, nrm = surface.hit(cx, cz)
    mid = bm.verts.new(p + nrm * lift - o)
    skirt = []
    for x, z in outline:
        p, nrm = surface.hit(x, z)
        skirt.append(bm.verts.new(p - nrm * sink - o))
    for i in range(m):
        bm.faces.new((mid, grid[0][i], grid[0][(i + 1) % m]))
    for a, b in zip(grid, grid[1:]):
        for i in range(m):
            bm.faces.new((a[i], b[i], b[(i + 1) % m], a[(i + 1) % m]))
    for i in range(m):
        bm.faces.new((grid[-1][i], skirt[i], skirt[(i + 1) % m], grid[-1][(i + 1) % m]))
    return bm


def ellipse2d(cx, cz, a, b, tilt_deg=0.0, n=32):
    t = math.radians(tilt_deg)
    ct, st = math.cos(t), math.sin(t)
    pts = []
    for i in range(n):
        u = TAU * i / n
        x, z = a * math.cos(u), b * math.sin(u)
        pts.append((cx + x * ct - z * st, cz + x * st + z * ct))
    return pts


def d_shape2d(cx, top, half_w, depth, n=28):
    """An open mouth: a flat top and a round bottom depth below it, counterclockwise."""
    pts = [(cx + half_w * (1 - 2 * i / 6), top) for i in range(6)]
    pts += [(cx + half_w * math.cos(u), top + depth * math.sin(u))
            for u in (math.pi + math.pi * i / n for i in range(n))]
    return pts


def head_point(p):
    """A point on the unit sphere to the head's surface (head pivot space)."""
    rx, ry, rz = HEAD_R
    k = smoothstep(0.25, -0.65, p.z)   # fuller cheeks and chin
    return Vector((p.x * rx * (1 + 0.06 * k), p.y * ry * (1 + 0.02 * k), p.z * rz + HEAD_C))


def head_top(x, y):
    """The head's surface above (x, y), and its normal, on the upper half."""
    rx, ry, rz = HEAD_R
    z = rz * math.sqrt(max(1e-6, 1 - (x / rx) ** 2 - (y / ry) ** 2))
    nrm = Vector((x / rx ** 2, y / ry ** 2, z / rz ** 2)).normalized()
    return Vector((x, y, z + HEAD_C)), nrm


def body_point(p):
    """The pear-shaped body: round, widest low down, with room for shoulders
    (a squarish superellipse rather than a sphere). Pelvis space."""
    t = p.z
    ring = math.sqrt(max(0.0, 1 - t * t))
    width = (1 - abs(t) ** 2.3) ** (1 / 2.3) * (1 - 0.2 * t)
    m = width / ring if ring > 1e-6 else 0.0
    x = p.x * BODY_R[0] * m
    y = p.y * BODY_R[1] * m
    if p.y < 0:
        y *= 1 + 0.06 * (1 - t * t)   # the tummy, a little forward
    z = p.z * BODY_R[2]
    if t < -0.55:
        z = -0.55 * BODY_R[2] + (z + 0.55 * BODY_R[2]) * 0.8
    return Vector((x, y, z + BODY_C - PELVIS_Z))


def band_bm():
    """The sweatband, hugging the head, a little higher at the back."""
    rx, ry, rz = HEAD_R
    bm = bmesh.new()
    segs = 72
    rings = []
    for i in range(segs):
        phi = TAU * i / segs
        back = 0.5 + 0.5 * math.sin(phi)
        zc = mix(BAND['z_front'], BAND['z_back'], back)
        ring = []
        for dz, out in ((-0.5, -0.006), (-0.5, BAND['thick']), (0.5, BAND['thick']), (0.5, -0.006)):
            z = zc + dz * BAND['width']
            k = math.sqrt(max(1e-6, 1 - (z / rz) ** 2))
            p = Vector((rx * k * math.cos(phi), ry * k * math.sin(phi), z))
            nrm = Vector((p.x / rx ** 2, p.y / ry ** 2, p.z / rz ** 2)).normalized()
            ring.append(bm.verts.new(p + nrm * out + Vector((0, 0, HEAD_C))))
        rings.append(ring)
    for i in range(segs):
        a, b = rings[i], rings[(i + 1) % segs]
        for j in range(4):
            bm.faces.new((a[j], b[j], b[(j + 1) % 4], a[(j + 1) % 4]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def band_side_point():
    """Where the band's knot sits: his left side (+x), on the band."""
    rx, ry, rz = HEAD_R
    phi = 0.12   # a touch behind the side
    zc = mix(BAND['z_front'], BAND['z_back'], 0.5 + 0.5 * math.sin(phi))
    k = math.sqrt(1 - (zc / rz) ** 2)
    p = Vector((rx * k * math.cos(phi), ry * k * math.sin(phi), zc))
    nrm = Vector((p.x / rx ** 2, p.y / ry ** 2, p.z / rz ** 2)).normalized()
    return p + nrm * BAND['thick'] + Vector((0, 0, HEAD_C)), nrm


def shoe_point(p):
    """A chunky sneaker upper, toe toward -y (ankle space; the floor is at -ANKLE_Z)."""
    x = p.x * 0.084 * (1 + 0.07 * max(0.0, -p.y))
    y = p.y * 0.142 - 0.042
    if p.z >= 0:
        z = p.z * (0.072 - 0.028 * max(0.0, -p.y))
    else:
        z = p.z * 0.022
    return Vector((x, y, z - ANKLE_Z + 0.034))


def sole_point(p):
    x = p.x * 0.091 * (1 + 0.07 * max(0.0, -p.y))
    y = p.y * 0.151 - 0.042
    z = p.z * 0.015 if p.z >= 0 else p.z * 0.008
    return Vector((x, y, z - ANKLE_Z + 0.008))


# --------------------------------------------------------------------------
# Blender: Josh


def build_josh(scene, mats):
    B = Builder(scene)
    R = {}   # everything the poses move, by name
    R['root'] = root = B.empty('Josh', size=0.3)
    R['squash'] = squash = B.empty('Josh.squash', root)
    R['pelvis'] = pelvis = B.empty('Josh.pelvis', squash, (0, 0, PELVIS_Z))
    R['body'] = B.mesh('Body', blob_bm(body_point, cuts=9), mats['fur'], pelvis)
    R['chest'] = chest = B.empty('Josh.chest', pelvis, (0, 0, CHEST_Z - PELVIS_Z))
    R['head'] = head = B.empty('Josh.head', chest, (0, 0, NECK_Z - CHEST_Z))

    # Head, muzzle and nose.
    head_mesh = B.mesh('Head', blob_bm(head_point, cuts=10), mats['fur'], head)
    rx, ry, rz = HEAD_R
    zc = MUZZLE['z']
    y_face = -ry * math.sqrt(1 - (zc / rz) ** 2)
    mr = MUZZLE['r']
    muzzle_c = (0, y_face - (MUZZLE['out'] - mr[1]), zc + HEAD_C)
    muzzle = B.mesh('Muzzle', ellipsoid_bm(mr, muzzle_c), mats['fur'], head)
    bpy.context.view_layer.update()
    face = Surface(head_mesh, muzzle)

    p, nrm = face.hit(0, NOSE_Z + HEAD_C)

    def nose_shape(q):
        return (q.x * 0.036 * (1 + 0.3 * q.z), q.y * 0.024, q.z * 0.025)

    nose = blob_bm(nose_shape, 6)
    bmesh.ops.translate(nose, verts=nose.verts[:], vec=p + nrm * 0.008)
    B.mesh('Nose', nose, mats['nose'], head)

    # Eyes: patches, glossy eyes with two highlights, and what replaces them.
    for side, sg in (('L', 1), ('R', -1)):
        ex, ez = sg * EYE['x'], EYE['z'] + HEAD_C
        B.mesh(f'Eye patch.{side}', decal_bm(face, ellipse2d(sg * PATCH['x'], PATCH['z'] + HEAD_C,
                                                              PATCH['a'], PATCH['b'], sg * PATCH['tilt']),
                                              (sg * PATCH['x'], PATCH['z'] + HEAD_C), lift=0.004),
               mats['patch'], head)
        p, nrm = face.hit(ex, ez)
        centre = p - nrm * 0.022
        eye = B.mesh(f'Eye.{side}', ellipsoid_bm((EYE['r'],) * 3), mats['eye'], head, centre)
        R[f'eye.{side}'] = eye
        for size, direction in ((0.0175, (-0.42, -0.72, 0.55)), (0.0085, (0.3, -0.8, -0.42))):
            d = Vector(direction).normalized()
            B.mesh(f'Eye shine.{side}', ellipsoid_bm((size,) * 3, d * (EYE['r'] - size * 0.35), cuts=4),
                   mats['shine'], eye, subsurf=1)
        arc = [(ex + 0.038 * math.cos(u), ez - 0.012 + 0.03 * math.sin(u))
               for u in (math.pi * (0.1 + 0.8 * i / 12) for i in range(13))]
        pts = face.path(arc, 0.006)
        mid = Vector((ex, 0, ez))
        p, _ = face.hit(ex, ez)
        mid.y = p.y
        R[f'arc.{side}'] = B.mesh(f'Happy eye.{side}', tube_bm([q - mid for q in pts], 0.0105),
                                  mats['lid'], head, mid)
        bx, bz = sg * BROW['x'], BROW['z'] + HEAD_C
        brow_pts = [(bx + BROW['half'] * u, bz + 0.006 * (1 - u * u)) for u in (i / 4 - 1 for i in range(9))]
        pts = face.path(brow_pts, 0.006)
        p, _ = face.hit(bx, bz)
        bmid = Vector((bx, p.y, bz))
        R[f'brow.{side}'] = B.mesh(f'Brow.{side}', tube_bm([q - bmid for q in pts], BROW['r']),
                                   mats['ink'], head, bmid)
        bl = (sg * BLUSH_AT['x'], BLUSH_AT['z'] + HEAD_C)
        p, _ = face.hit(*bl)
        bo = Vector((bl[0], p.y, bl[1]))
        R[f'blush.{side}'] = B.mesh(f'Blush.{side}', decal_bm(face, ellipse2d(*bl, BLUSH_AT['a'], BLUSH_AT['b']),
                                                              bl, lift=0.003, origin=bo),
                                    mats['blush'], head, bo)

    # Mouths: a small smile, an open laugh with a tongue, a toothy grin.
    mz = MOUTH_Z + HEAD_C
    p, _ = face.hit(0, mz - 0.02)
    mo = Vector((0, p.y, mz - 0.02))
    smile = [(0.04 * math.cos(u), mz - 0.004 + 0.024 * math.sin(u))
             for u in (math.pi * (1.06 + 0.88 * i / 14) for i in range(15))]
    R['smile'] = B.mesh('Smile', tube_bm([q - mo for q in face.path(smile, 0.003)], 0.0075),
                        mats['ink'], head, mo)
    R['mouth'] = mouth = B.mesh('Mouth open', decal_bm(face, d_shape2d(0, mz, 0.052, 0.058), (0, mz - 0.024),
                                                       lift=0.004, origin=mo), mats['mouth'], head, mo)
    B.mesh('Tongue', decal_bm(face, ellipse2d(0, mz - 0.043, 0.03, 0.014), (0, mz - 0.043), lift=0.007,
                              origin=mo), mats['tongue'], mouth)
    R['grin'] = grin = B.mesh('Mouth grin', decal_bm(face, d_shape2d(0, mz, 0.057, 0.042), (0, mz - 0.017),
                                                     lift=0.004, origin=mo), mats['mouth'], head, mo)
    teeth = [(0.05 * (1 - 2 * i / 8), mz - 0.001) for i in range(9)]
    teeth += [(-0.046 + 0.092 * i / 8, mz - 0.015 - 0.002 * math.sin(math.pi * i / 8)) for i in range(9)]
    B.mesh('Teeth', decal_bm(face, teeth, (0, mz - 0.008), lift=0.007, origin=mo, rings=3), mats['teeth'], grin)
    B.mesh('Tongue grin', decal_bm(face, ellipse2d(0, mz - 0.031, 0.022, 0.008), (0, mz - 0.031), lift=0.007,
                                   origin=mo), mats['tongue'], grin)

    # Ears, on top of the head; they lag behind his moves.
    for side, sg in (('L', 1), ('R', -1)):
        base, nrm = head_top(sg * EAR_AT[0], EAR_AT[1])
        up = (nrm + Vector((0, 0, 0.45))).normalized()
        rot = Vector((0, 0, 1)).rotation_difference(up).to_matrix()
        pivot = B.empty(f'Josh.ear.{side}', head, base, mode='QUATERNION')
        B.mesh(f'Ear.{side}', ellipsoid_bm((0.088, 0.048, 0.082), rot @ Vector((0, 0, 0.042)), rot=rot),
               mats['ink'], pivot)
        R[f'ear.{side}'] = pivot
        R[f'ear.{side}.tip'] = rot @ Vector((0, 0, 0.12))

    # The sweatband, its knot and two short tails that trail behind.
    B.mesh('Sweatband', band_bm(), mats['orange'], head)
    knot, kn = band_side_point()
    B.mesh('Sweatband knot', ellipsoid_bm((0.024, 0.032, 0.03), knot), mats['orange'], head)
    for name, direction, length in (('A', (0.55, 0.25, -0.8), 0.15), ('B', (0.85, 0.3, -0.43), 0.12)):
        pivot = B.empty(f'Josh.tail.{name}', head, knot, mode='QUATERNION')
        d = Vector(direction).normalized()
        bend = (kn - d * kn.dot(d)).normalized()
        pts = [d * (length * u) + bend * (0.012 * math.sin(math.pi * u)) for u in (i / 8 for i in range(9))]
        B.mesh(f'Sweatband tail.{name}', tube_bm(pts, lambda u: (0.017 + 0.011 * u, 0.0065), up=(0, 1, 0)),
               mats['orange'], pivot)
        R[f'tail.{name}'] = pivot
        R[f'tail.{name}.tip'] = d * length

    # Arms: shoulder, elbow, a round paw and an orange wristband.
    for side, sg in (('L', 1), ('R', -1)):
        sh = B.empty(f'Josh.shoulder.{side}', chest,
                     (sg * SHOULDER[0], SHOULDER[1], SHOULDER[2] - CHEST_Z), mode='QUATERNION')
        B.mesh(f'Upper arm.{side}', capsule_bm(UPPER_ARM, 0.072, 0.066), mats['ink'], sh)
        R[f'bicep.{side}'] = B.mesh(f'Biceps.{side}', ellipsoid_bm((0.054, 0.05, 0.06)), mats['ink'], sh,
                                    (0, -0.035, -UPPER_ARM * 0.45))
        el = B.empty(f'Josh.elbow.{side}', sh, (0, 0, -UPPER_ARM))
        B.mesh(f'Forearm.{side}', capsule_bm(FOREARM, 0.066, 0.06), mats['ink'], el)
        B.mesh(f'Paw.{side}', ellipsoid_bm((0.08, 0.075, 0.082), (0, 0, -FOREARM - 0.04)), mats['ink'], el)
        B.mesh(f'Wristband.{side}', torus_bm(0.062, 0.022, center=(0, 0, -FOREARM + 0.018)), mats['orange'], el)
        R[f'shoulder.{side}'], R[f'elbow.{side}'] = sh, el

    # Legs and sneakers. The hips hang from the squash, not the pelvis, so the
    # feet stay planted while the body bobs and leans.
    upper_bm = blob_bm(shoe_point, cuts=8)
    upper_tree = BVHTree.FromBMesh(upper_bm)
    stripe = []
    for i in range(25):
        a = math.radians(38 + 284 * i / 24)            # round the heel, not over the toe
        direction = Vector((math.sin(a), -math.cos(a), 0))
        centre = Vector((0, -0.042, -ANKLE_Z + 0.052))
        loc, nrm, _, _ = upper_tree.ray_cast(centre + direction * 0.4, -direction, 1.0)
        stripe.append(loc + nrm * 0.002)
    for side, sg in (('L', 1), ('R', -1)):
        hip = B.empty(f'Josh.hip.{side}', squash, (sg * HIP[0], HIP[1], HIP[2]), mode='ZXY')
        B.mesh(f'Thigh.{side}', capsule_bm(THIGH, 0.074, 0.068), mats['ink'], hip)
        knee = B.empty(f'Josh.knee.{side}', hip, (0, 0, -THIGH))
        B.mesh(f'Shin.{side}', capsule_bm(SHIN, 0.068, 0.062), mats['ink'], knee)
        ankle = B.empty(f'Josh.ankle.{side}', knee, (0, 0, -SHIN))
        shoe = upper_bm.copy()
        B.mesh(f'Sneaker.{side}', shoe, mats['shoe'], ankle)
        B.mesh(f'Sole.{side}', blob_bm(sole_point, cuts=8), mats['sole'], ankle)
        B.mesh(f'Sneaker stripe.{side}', tube_bm(stripe, 0.0075, segs=10), mats['orange'], ankle)
        R[f'hip.{side}'], R[f'knee.{side}'], R[f'ankle.{side}'] = hip, knee, ankle
    upper_bm.free()
    return R


# --------------------------------------------------------------------------
# Blender: poses and keys


def leg_ik(target):
    """Hip pitch and roll and knee bend that put the ankle at target (hip space)."""
    l1, l2 = THIGH, SHIN
    d = clamp(target.length, abs(l1 - l2) + 1e-4, (l1 + l2) * 0.999)
    u = target.normalized()
    pitch = math.asin(clamp(u.y, -1.0, 1.0))
    roll = math.atan2(-u.x, -u.z)
    knee = math.pi - math.acos(clamp((l1 * l1 + l2 * l2 - d * d) / (2 * l1 * l2), -1, 1))
    alpha = math.acos(clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
    return pitch - alpha, roll, knee


def arm_rotation(sg, lift, aim, twist):
    """The shoulder's turn: twist the arm about itself, then swing it from
    hanging down to point where lift and aim say."""
    lift, aim = math.radians(lift), math.radians(aim)
    to = Vector((sg * math.sin(lift) * math.sin(aim), -math.sin(lift) * math.cos(aim), -math.cos(lift)))
    swing = Vector((0, 0, -1)).rotation_difference(to)
    return swing @ Quaternion((0, 0, 1), math.radians(sg * twist))


def apply_pose(R, p):
    rad = math.radians
    R['root'].location = (p['root.x'], p['root.y'], p['root.z'])
    R['root'].rotation_euler = (0, 0, rad(p['root.rz']))
    s = p['squash']
    k = 1 / math.sqrt(s)
    R['squash'].scale = (k, k, s)
    R['pelvis'].location = (0, 0, PELVIS_Z + p['pelvis.dz'])
    R['pelvis'].rotation_euler = (rad(p['pelvis.rx']), rad(p['pelvis.ry']), rad(p['pelvis.rz']))
    b = p['breath']
    R['body'].scale = (1 + 0.016 * b, 1 + 0.022 * b, 1 + 0.012 * b)
    R['chest'].location = (0, 0, CHEST_Z - PELVIS_Z + 0.006 * b)
    R['chest'].rotation_euler = (rad(p['chest.rx']), rad(p['chest.ry']), rad(p['chest.rz']))
    R['head'].rotation_euler = (rad(p['head.rx']), rad(p['head.ry']), rad(p['head.rz']))
    hs = p['head.sq']
    R['head'].scale = (1 / math.sqrt(hs), 1 / math.sqrt(hs), hs)
    for side, sg in (('L', 1), ('R', -1)):
        sh = R[f'shoulder.{side}']
        q = arm_rotation(sg, p[f'arm.{side}.lift'], p[f'arm.{side}.aim'], p[f'arm.{side}.twist'])
        if sh.rotation_quaternion.dot(q) < 0:   # stay on the same side, frame to frame
            q.negate()
        sh.rotation_quaternion = q
        R[f'elbow.{side}'].rotation_euler = (rad(-p[f'arm.{side}.elbow']), 0, 0)
        target = Vector((p[f'leg.{side}.x'], p[f'leg.{side}.y'], ANKLE_Z - HIP[2] + p[f'leg.{side}.z']))
        hx, hy, kx = leg_ik(target)
        R[f'hip.{side}'].rotation_euler = (hx, hy, 0)
        R[f'knee.{side}'].rotation_euler = (kx, 0, 0)
        chain = Euler((hx, hy, 0), 'ZXY').to_matrix() @ Euler((kx, 0, 0), 'XYZ').to_matrix()
        want = Euler((rad(-p[f'leg.{side}.pitch']), 0, 0), 'XYZ').to_matrix()   # soles flat, unless pitched
        ankle = R[f'ankle.{side}']
        ankle.rotation_euler = (chain.inverted() @ want).to_euler('XYZ', ankle.rotation_euler)
        # The face.
        hp = clamp(p[f'happy.{side}'], 0, 1)
        op = max(0.05, p[f'eye.{side}'])
        show(R[f'eye.{side}'], (1 - hp, 1 - hp, op * (1 - hp)))
        show(R[f'arc.{side}'], (hp,) * 3)
        bv = clamp(p['brow'], 0, 1)
        show(R[f'brow.{side}'], (bv,) * 3)
        R[f'brow.{side}'].rotation_euler = (0, rad(-sg * p['brow.ang']), 0)
        show(R[f'blush.{side}'], (p['blush'],) * 3)
        R[f'bicep.{side}'].scale = (0.55 + 0.7 * p['bicep'],) * 3
    sm = clamp(1 - 2.5 * max(p['open'], p['grin']), 0, 1) * p['smile']
    show(R['smile'], (sm, sm, sm * (1 - 0.8 * p['flat'])))
    o = clamp(p['open'], 0, 1.2)
    show(R['mouth'], (0.75 + 0.25 * o, 1, o) if p['grin'] < 0.5 else (0, 0, 0))
    show(R['grin'], (clamp(p['grin'], 0, 1),) * 3)


def show(ob, scale):
    """Scale a face part; one scaled away is hidden from the render too."""
    tiny = min(abs(v) for v in scale) < 0.02
    ob.scale = tuple(max(abs(v), 1e-3) for v in scale)
    ob.hide_render = tiny


KEYED = {   # what's keyed on each frame
    'root': ('location', 'rotation_euler'), 'squash': ('scale',), 'pelvis': ('location', 'rotation_euler'),
    'body': ('scale',), 'chest': ('location', 'rotation_euler'), 'head': ('rotation_euler', 'scale'),
    'smile': ('scale', 'hide_render'), 'mouth': ('scale', 'hide_render'), 'grin': ('scale', 'hide_render'),
}
for _s in 'LR':
    KEYED.update({
        f'shoulder.{_s}': ('rotation_quaternion',), f'elbow.{_s}': ('rotation_euler',),
        f'hip.{_s}': ('rotation_euler',), f'knee.{_s}': ('rotation_euler',), f'ankle.{_s}': ('rotation_euler',),
        f'eye.{_s}': ('scale', 'hide_render'), f'arc.{_s}': ('scale', 'hide_render'), f'bicep.{_s}': ('scale',),
        f'brow.{_s}': ('scale', 'rotation_euler', 'hide_render'), f'blush.{_s}': ('scale', 'hide_render'),
    })


def animate(scene, R):
    """Key every move's poses on the timeline, each from its own hundred."""
    for i, mv in enumerate(MOVES):
        start = 1 + i * SLOT
        pose = mv.make(mv.n)
        for f in range(mv.n):
            apply_pose(R, pose(f))
            for name, props in KEYED.items():
                for prop in props:
                    R[name].keyframe_insert(prop, frame=start + f)
        scene.timeline_markers.new(mv.name, frame=start)
    follow_through(scene, R)
    scene.frame_start = 1
    scene.frame_end = 1 + (len(MOVES) - 1) * SLOT + MOVES[-1].n - 1


# Ears and the band's tails follow the head on springs, so they lag and
# overshoot. Each is simulated over its move three times round, so it settles
# into the loop, and the last time round is keyed.
DYNAMIC = (
    # pivot, how often it swings (Hz), damping ratio (1 settles without overshooting), how much,
    # and about how far it can swing (degrees)
    ('ear.L', 5.0, 0.5, 0.45, 14),
    ('ear.R', 5.0, 0.5, 0.45, 14),
    ('tail.A', 3.0, 0.5, 0.55, 45),
    ('tail.B', 3.4, 0.5, 0.55, 45),
)


def follow_through(scene, R):
    for i, mv in enumerate(MOVES):
        start = 1 + i * SLOT
        n = mv.n
        track = {name: [] for name, *_ in DYNAMIC}
        for f in range(n):
            scene.frame_set(start + f)
            for name, *_ in DYNAMIC:
                pivot = R[name]
                parent = pivot.parent.matrix_world.copy()
                base = Matrix.Translation(pivot.location)
                track[name].append((parent, parent @ base @ R[name + '.tip']))
        for name, hz, zeta, gain, limit in DYNAMIC:
            pivot = R[name]
            tips = [t for _, t in track[name]]
            x = spring_follow(tips, hz, zeta)
            prev = None
            for f in range(n):
                parent, tip = track[name][f]
                moved = tip + (x[f] - tip) * gain
                inv = parent.inverted()
                rest = R[name + '.tip']
                now = inv @ moved - pivot.location
                q = rest.rotation_difference(now)
                axis, angle = q.to_axis_angle()
                lim = math.radians(limit)
                q = Matrix.Rotation(lim * math.tanh(angle / lim), 3, axis).to_quaternion()   # eases into the limit
                if prev is not None and prev.dot(q) < 0:
                    q.negate()
                pivot.rotation_quaternion = q
                pivot.keyframe_insert('rotation_quaternion', frame=start + f)
                prev = q


def spring_follow(targets, hz, zeta, cycles=3, sub=8):
    """A point on a damped spring chasing a looping path of targets."""
    n = len(targets)
    w = TAU * hz
    k, c = w * w, 2 * zeta * w
    dt = 1.0 / (FPS * sub)
    x = targets[0].copy()
    v = Vector((0, 0, 0))
    out = [None] * n
    for cycle in range(cycles):
        for f in range(n):
            if cycle == cycles - 1:
                out[f] = x.copy()
            a, b = targets[f], targets[(f + 1) % n]
            tv = (b - a) * FPS
            for s in range(sub):
                t = a.lerp(b, s / sub)
                acc = -k * (x - t) - c * (v - tv)
                v = v + acc * dt
                x = x + v * dt
    return out


# --------------------------------------------------------------------------
# Blender: camera, light, render


def stage(scene, mats):
    B = Builder(scene)
    cam_data = bpy.data.cameras.new('Camera')
    cam_data.lens = LENS
    cam_data.sensor_width = 36
    height = FRAME_HI - FRAME_LO
    dist = (height / 2) / (18 / LENS)
    cam_data.shift_y = ((FRAME_HI + FRAME_LO) / 2 - CAM_Z) / height
    cam_data.clip_start, cam_data.clip_end = 0.1, 50
    cam = bpy.data.objects.new('Camera', cam_data)
    B.col.objects.link(cam)
    cam.location = (0, -dist, CAM_Z)   # front on, a little below his eyes
    cam.rotation_euler = (math.radians(90), 0, 0)
    scene.camera = cam

    def area(name, loc, size, energy, shape='DISK', size_y=None, target=(0, 0, 0.75)):
        light = bpy.data.lights.new(name, 'AREA')
        light.shape = shape
        light.size = size
        if size_y:
            light.size_y = size_y
        light.energy = energy
        ob = bpy.data.objects.new(name, light)
        B.col.objects.link(ob)
        ob.location = loc
        ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        return ob

    area('Key', (-2.1, -2.7, 3.1), 2.6, 380)
    area('Fill', (2.7, -2.3, 1.2), 3.2, 110)
    rim = area('Rim', (0.6, 3.2, 3.0), 3.0, 460, shape='RECTANGLE', size_y=1.2, target=(0, 0, 0.9))
    rim.data.use_shadow = False   # or it throws his shadow toward the camera

    world = bpy.data.worlds.new('World')
    scene.world = world
    bg = next(n for n in node_tree(world).nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = lin('#9DA2B8')
    bg.inputs['Strength'].default_value = 0.35

    floor = bmesh.new()
    bmesh.ops.create_grid(floor, x_segments=1, y_segments=1, size=5)
    ground = B.mesh('Floor (shadow catcher)', floor, mats['floor'], subsurf=0)
    ground.is_shadow_catcher = True


def render_settings(scene, samples, res):
    scene.render.engine = 'CYCLES'
    cy = scene.cycles
    cy.device = 'CPU'
    cy.samples = samples
    cy.use_adaptive_sampling = True
    cy.adaptive_threshold = 0.02
    denoise = True
    try:
        cy.denoiser = 'OPENIMAGEDENOISE'
        cy.denoising_input_passes = 'RGB_ALBEDO_NORMAL'
        cy.denoising_prefilter = 'ACCURATE'
    except TypeError:   # a build without OpenImageDenoise (Ubuntu's Blender 4.0)
        denoise = False
    cy.use_denoising = denoise
    cy.max_bounces = 6
    cy.diffuse_bounces = 3
    cy.glossy_bounces = 2
    cy.transmission_bounces = 2
    cy.volume_bounces = 0
    cy.transparent_max_bounces = 4
    cy.caustics_reflective = cy.caustics_refractive = False
    cy.blur_glossy = 1.0
    cy.sample_clamp_indirect = 5.0
    r = scene.render
    r.resolution_x = r.resolution_y = res
    r.resolution_percentage = 100
    r.film_transparent = True
    r.fps = FPS
    r.use_persistent_data = True
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_mode = 'RGBA'
    r.image_settings.color_depth = '8'
    r.image_settings.compression = 15
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'
    return denoise


def build(args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs = bpy.context.preferences
    prefs.filepaths.save_version = 0                 # no josh.blend1
    prefs.edit.keyframe_new_interpolation_type = 'LINEAR'
    scene = bpy.context.scene
    scene.name = 'Josh'
    mats = make_materials()
    R = build_josh(scene, mats)
    stage(scene, mats)
    t = time.time()
    animate(scene, R)
    print(f'[josh] keyed {sum(m.n for m in MOVES)} frames in {time.time() - t:.1f}s', flush=True)
    return scene


def render(scene, args, moves, stills):
    root = BUILD / ('stills' if stills else 'render')
    total = 0
    t_all = time.time()
    for mv in moves:
        start = 1 + MOVES.index(mv) * SLOT
        folder = root / mv.name
        folder.mkdir(parents=True, exist_ok=True)
        frames = mv.sheet if stills else range(mv.n)
        if not stills:
            for old in folder.glob('*.png'):
                if int(old.stem) >= mv.n:
                    old.unlink()
        t = time.time()
        for f in frames:
            path = folder / f'{f:03d}.png'
            if args.resume and path.exists():
                continue
            scene.frame_set(start + f)
            scene.render.filepath = str(path)
            bpy.ops.render.render(write_still=True)
            total += 1
        print(f'[josh] {mv.name}: {len(frames)} frames in {time.time() - t:.0f}s', flush=True)
    if total:
        print(f'[josh] rendered {total} frames, {(time.time() - t_all) / total:.1f}s each', flush=True)


# --------------------------------------------------------------------------
# Previews (Pillow and ffmpeg, no Blender needed)


def post(args, moves, stills):
    from PIL import Image, ImageDraw, ImageFont

    def font(name, size):
        try:
            return ImageFont.truetype(str(FONTS / name), size)
        except OSError:
            return ImageFont.load_default()

    def rgb(hexstr):
        h = hexstr.lstrip('#')
        return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

    def scaled(img, size):
        """Downscale with premultiplied alpha, so edges keep no dark fringe."""
        return img.convert('RGBa').resize(size, Image.LANCZOS).convert('RGBA')

    src = BUILD / ('stills' if stills else 'render')
    frames = {}
    for mv in moves:
        wanted = mv.sheet if stills else range(mv.n)
        paths = [src / mv.name / f'{f:03d}.png' for f in wanted]
        if all(p.exists() for p in paths):
            frames[mv.name] = {f: p for f, p in zip(wanted, paths)}
        else:
            print(f'[josh] no renders for {mv.name} in {src}, skipping it', flush=True)
    moves = [mv for mv in moves if mv.name in frames]
    if not moves:
        return

    # The contact sheet.
    cell, gap, label_w, margin, head_h = 200, 8, 190, 40, 120
    cols = max(len(mv.sheet) for mv in moves)
    width = margin * 2 + label_w + cols * cell + (cols - 1) * gap
    height = head_h + len(moves) * (cell + 22) + margin
    sheet = Image.new('RGBA', (width, height), rgb(APP_BG) + (255,))
    draw = ImageDraw.Draw(sheet)
    draw.text((margin, 34), 'JOSH', font=font('BarlowCondensed-ExtraBold.ttf', 54), fill=rgb(APP_PAPER))
    draw.text((margin + 118, 42), 'in 3D: an original panda cub in AURA gear', font=font('DMSans-Medium.ttf', 26),
              fill=rgb(APP_PAPER))
    draw.text((margin + 118, 76), 'Key frames of each move. Every move loops at 24 fps.',
              font=font('DMSans-Regular.ttf', 19), fill=(160, 156, 176))
    for r, mv in enumerate(moves):
        y = head_h + r * (cell + 22)
        draw.text((margin, y + 58), mv.name.upper(), font=font('BarlowCondensed-ExtraBold.ttf', 40),
                  fill=rgb(APP_ORANGE))
        draw.text((margin, y + 106), f'{mv.seconds:.1f} s loop', font=font('DMSans-Regular.ttf', 19),
                  fill=(160, 156, 176))
        for c, f in enumerate(mv.sheet):
            x = margin + label_w + c * (cell + gap)
            img = scaled(Image.open(frames[mv.name][f]), (cell, cell))
            sheet.alpha_composite(img, (x, y))
            draw.text((x + cell - 34, y + cell + 2), f'{f:02d}', font=font('DMSans-Regular.ttf', 15),
                      fill=(110, 106, 126))
    sheet_path = BUILD / 'stills_sheet.png' if stills else OUT / 'sheet.png'
    sheet_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert('RGB').save(sheet_path, optimize=True)
    print(f'[josh] {sheet_path.relative_to(REPO)}', flush=True)
    if stills:
        return

    # Frames for the app: WebP with alpha, 360 px tall.
    total = 0
    for mv in moves:
        folder = OUT / 'frames' / mv.name
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        for f, path in frames[mv.name].items():
            out = folder / f'{f:03d}.webp'
            scaled(Image.open(path), (360, 360)).save(out, 'WEBP', quality=82, alpha_quality=90, method=6)
            total += out.stat().st_size
    print(f'[josh] frames: {sum(mv.n for mv in moves)} WebPs, {total / 1e6:.2f} MB', flush=True)

    # The previews: each move loops a few times under its line, like an intro page.
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        print('[josh] no ffmpeg: skipping preview.mp4 and preview.gif', flush=True)
        return

    def page(mv, img, alpha, scale):
        w, h = int(512 * scale) // 2 * 2, int(680 * scale) // 2 * 2
        canvas = Image.new('RGBA', (w, h), rgb(APP_BG) + (255,))
        draw = ImageDraw.Draw(canvas)
        label = font('BarlowCondensed-ExtraBold.ttf', int(28 * scale))
        line = font('DMSans-Bold.ttf', int(34 * scale))
        fade = tuple(int(mix(a, b, alpha)) for a, b in zip(rgb(APP_BG), rgb(APP_ORANGE)))
        draw.text((w / 2, 40 * scale), mv.name.upper(), font=label, fill=fade, anchor='mm')
        fade = tuple(int(mix(a, b, alpha)) for a, b in zip(rgb(APP_BG), rgb(APP_PAPER)))
        lines = wrap(draw, mv.line, line, w - 60 * scale)
        top = (104 - 21 * (len(lines) - 1)) * scale
        for i, text in enumerate(lines):
            draw.text((w / 2, top + i * 42 * scale), text, font=line, fill=fade, anchor='mm')
        size = int(512 * scale)
        if img.size != (size, size):
            img = scaled(img, (size, size))
        canvas.alpha_composite(img, ((w - size) // 2, h - size))
        return canvas.convert('RGB')

    def wrap(draw, text, fnt, max_w):
        words, lines, cur = text.split(), [], ''
        for wd in words:
            test = (cur + ' ' + wd).strip()
            if draw.textlength(test, font=fnt) <= max_w or not cur:
                cur = test
            else:
                lines.append(cur)
                cur = wd
        return lines + [cur]

    def sequence(min_seconds):
        for mv in moves:
            reps = max(1, math.ceil(min_seconds * FPS / mv.n))
            imgs = [Image.open(frames[mv.name][f]).convert('RGBA') for f in range(mv.n)]
            for i in range(reps * mv.n):
                yield mv, imgs[i % mv.n], min(1.0, (i + 1) / 6)

    def encode(cmd, scale, min_seconds, step=1):
        proc = subprocess.Popen(cmd, stdin=subprocess.PIPE, stderr=subprocess.DEVNULL)
        for i, (mv, img, alpha) in enumerate(sequence(min_seconds)):
            if i % step == 0:
                proc.stdin.write(page(mv, img, alpha, scale).tobytes())
        proc.stdin.close()
        if proc.wait():
            raise RuntimeError('ffmpeg failed: ' + ' '.join(cmd))

    def raw_in(scale, fps):
        w, h = int(512 * scale) // 2 * 2, int(680 * scale) // 2 * 2
        return [ffmpeg, '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24',
                '-s', f'{w}x{h}', '-r', str(fps), '-i', '-']

    mp4 = OUT / 'preview.mp4'
    encode(raw_in(1.0, FPS) + ['-c:v', 'libx264', '-preset', 'slow', '-crf', '20', '-pix_fmt', 'yuv420p',
                               '-movflags', '+faststart', str(mp4)], 1.0, 3.0)
    print(f'[josh] {mp4.relative_to(REPO)}: {mp4.stat().st_size / 1e6:.2f} MB', flush=True)

    gif = OUT / 'preview.gif'
    for scale, colors, seconds in ((0.75, 128, 3.0), (0.75, 96, 2.5), (0.66, 96, 2.0), (0.6, 64, 1.6)):
        palette = (f'split[a][b];[a]palettegen=max_colors={colors}:stats_mode=full[p];'
                   '[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle')
        encode(raw_in(scale, FPS // 2) + ['-vf', palette, '-loop', '0', str(gif)], scale, seconds, step=2)
        size = gif.stat().st_size
        print(f'[josh] {gif.relative_to(REPO)}: {size / 1e6:.2f} MB at {scale:.2f}x, {colors} colours',
              flush=True)
        if size < 4.0e6:
            break


def run_post(args, moves, stills):
    import importlib.util
    if importlib.util.find_spec('PIL') is None:
        python = shutil.which('python3') or shutil.which('python')
        if not python:
            print('[josh] no Pillow and no python3 for the previews; run with --post-only later', flush=True)
            return
        cmd = [python, str(Path(__file__).resolve()), '--post-only', '--moves', ','.join(m.name for m in moves)]
        if stills:
            cmd.append('--stills')
        print('[josh] previews with', python, flush=True)
        subprocess.run(cmd, check=True)
        return
    post(args, moves, stills)


# --------------------------------------------------------------------------


def parse_args():
    argv = sys.argv
    if '--' in argv:
        argv = argv[argv.index('--') + 1:]
    elif Path(argv[0]).name == Path(__file__).name:
        argv = argv[1:]
    else:   # blender -b -P build_josh.py, with nothing for the script
        argv = []
    ap = argparse.ArgumentParser(description='Build, animate and render Josh in 3D.')
    ap.add_argument('--moves', default=','.join(m.name for m in MOVES),
                    help='which moves to render, comma separated (all are always built)')
    ap.add_argument('--samples', type=int, default=48, help='Cycles samples per pixel (48)')
    ap.add_argument('--res', type=int, default=512, help='render size in pixels (512)')
    ap.add_argument('--stills', action='store_true',
                    help="render only each move's key frames, to app/build/josh3d/, for a quick look")
    ap.add_argument('--resume', action='store_true', help='keep frames already rendered')
    ap.add_argument('--no-render', action='store_true', help='build the scene and save josh.blend only')
    ap.add_argument('--post-only', action='store_true', help='only make the previews from earlier renders')
    args = ap.parse_args(argv)
    names = [m.strip() for m in args.moves.split(',') if m.strip()]
    unknown = sorted(set(names) - {m.name for m in MOVES})
    if unknown:
        ap.error('unknown moves: ' + ', '.join(unknown))
    return args, [m for m in MOVES if m.name in names]


def main():
    args, moves = parse_args()
    if args.post_only or bpy is None:
        if not args.post_only:
            print('[josh] no Blender here: making the previews from earlier renders only', flush=True)
        post(args, moves, args.stills)
        return
    t = time.time()
    scene = build(args)
    denoise = render_settings(scene, args.samples, args.res)
    if not denoise:
        scene.cycles.samples = args.samples * 4
        print(f'[josh] no denoiser in this Blender: {scene.cycles.samples} samples instead', flush=True)
    if not args.stills:
        OUT.mkdir(parents=True, exist_ok=True)
        scene.frame_set(1)
        scene.render.filepath = '//render/'
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'josh.blend'), compress=True)
        print(f'[josh] saved {(OUT / "josh.blend").relative_to(REPO)}', flush=True)
    if args.no_render:
        return
    render(scene, args, moves, args.stills)
    run_post(args, moves, args.stills)
    print(f'[josh] done in {(time.time() - t) / 60:.1f} min with Blender {bpy.app.version_string}', flush=True)


if __name__ == '__main__':
    main()
