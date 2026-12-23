"""Josh, the AURA FIT AI mascot, as a 3D panda cub, built in Blender from code.

One script makes everything: the model and its rig, the looping moves, four
body builds he grows through with the user's streak, the renders (Cycles on
the CPU) and the previews, in design/josh3d/:

    josh.blend                    the cub, with every move on the timeline, named by markers
    app/<build>/<move>/NNN.webp   the app's clips: 240 px, 12 fps, with alpha
    app/manifest.json             every clip: its build, move, fps, frames, seconds and rest frame
    sheet_app.png                 a key frame of every clip, and the seven streak looks
    growth.gif                    the seven looks one after another
    frames/<move>/NNN.webp        the intro's six moves, 360 px, 24 fps
    sheet.png, preview.gif/.mp4   the intro's key frames and preview

Run it from anywhere:

    blender -b -P app/tool/josh3d/build_josh.py                    # josh.blend and the app's clips
    blender -b -P app/tool/josh3d/build_josh.py -- --builds beast --moves lift,sleep
    blender -b -P app/tool/josh3d/build_josh.py -- --stills        # the clips' key frames only, quick
    blender -b -P app/tool/josh3d/build_josh.py -- --intro         # the intro's six moves, as before

It needs Blender 4.0 or newer. It also runs with Blender as a Python module
(pip install bpy==5.3.0 Pillow) as `python app/tool/josh3d/build_josh.py`.
Raw renders go to app/build/josh3d/, which git ignores. The frames and
previews need Pillow, and the GIFs and MP4 ffmpeg; if Blender's own Python
has no Pillow, that step runs with the system's python3 (`python3
build_josh.py --post-only` does just that step).

Josh is an original character: a chubby panda cub in an orange sweatband,
wristbands and sneakers. Keep him that way: no costume, shorts, sash or belt,
no martial-arts master look, and no lines or references from films. As he
gets fitter he keeps the same head, face and gear; only his body changes.
"""

import argparse
import json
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

FPS = 24          # the moves are made at 24 fps, and the intro plays them so
APP_FPS = 12      # the app's clips play them at 12 fps,
APP_RES = 360     # rendered at 360 px
APP_SIZE = 240    # and scaled down to 240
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

# His props: a clipboard (a warm tan board, a sheet of paper, an orange clip)
# and a dumbbell (a dark handle and orange plates).
BOARD = '#D9A46A'
PAPER = '#FBFAF6'
LINES = '#C9C3D4'
IRON = '#24212E'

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
# His builds. He grows with the user's streak, from the cub to the beast, and
# fit says how far along he is: 0 is the cub, 1 the beast. His head, face and
# gear never change; his body does.

BUILDS = (('cub', 0.0), ('toned', 0.4), ('strong', 0.7), ('beast', 1.0))


class Shape:
    """His body at a fit. At 0 every number is the cub's, as he's always been."""

    def __init__(self, fit=0.0):
        self.fit = fit
        self.shoulder = (SHOULDER[0] + 0.075 * fit, SHOULDER[1], SHOULDER[2] + 0.012 * fit)
        self.upper = (0.072 * (1 + 0.42 * fit), 0.066 * (1 + 0.3 * fit))   # upper arm, at the shoulder and elbow
        self.fore = (0.066 * (1 + 0.25 * fit), 0.06 * (1 + 0.25 * fit))    # forearm, at the elbow and wrist
        self.paw = 1 + 0.12 * fit
        self.biceps = 1 + 0.45 * fit      # how big they are
        self.pump = 0.8 * fit             # how much they bunch up as he bends his elbow
        self.delt = 0.32 * fit            # shoulder caps, bigger than the arm
        self.leg = 1 + 0.2 * fit
        self.pecs = 0.022 * smoothstep(0.25, 1.0, fit)   # how far they stand out of his front
        self.abs = 0.012 * smoothstep(0.45, 1.0, fit)

    @property
    def reach(self):
        """Shoulder to the paw's centre, straight: the upper arm, then the forearm."""
        return UPPER_ARM, FOREARM + 0.04 * self.paw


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
    'clipboard': 0.0, 'dumbbell': 0.0,
}
# An arm is four numbers, for his left arm (the right one mirrors): lift (0
# hanging down, 90 level, 180 straight up), aim (which way it points: 0
# forward, 90 out to his side, negative across him), twist (which way the
# elbow bends) and elbow bend. A leg is where its ankle goes, from where it
# stands, plus the sole's pitch (positive lifts the toes). Per side there's
# also: sleep (eyes shut, asleep), bicep (flexed, on top of 'bicep' for both),
# thumb (a thumbs up) and point (a finger pointing).
ARM = ('lift', 'aim', 'twist', 'elbow')
for _s in 'LR':
    REST.update({
        f'arm.{_s}.lift': 32.0, f'arm.{_s}.aim': 70.0, f'arm.{_s}.twist': 0.0, f'arm.{_s}.elbow': 16.0,
        f'leg.{_s}.x': 0.0, f'leg.{_s}.y': 0.0, f'leg.{_s}.z': 0.0, f'leg.{_s}.pitch': 0.0,
        f'sleep.{_s}': 0.0, f'bicep.{_s}': 0.0, f'thumb.{_s}': 0.0, f'point.{_s}': 0.0,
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


def make_idle(n, rig=None):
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


def make_jump(n, rig=None):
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


def make_dance(n, rig=None):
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


def make_punch(n, rig=None):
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


def make_happy(n, rig=None):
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


def make_motivated(n, rig=None):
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


# The moves made for the app. The ones that touch his body or hold a prop
# place his paws with rig (an arm's reach for that build); the rest are keyed
# by hand, like the intro's. His right arm is the one he leads with.

WAVE_IN, WAVE_OUT = (128, 95, 85, 46), (131, 96, 85, 10)   # an arm up, its forearm waving


def make_wave(n, rig=None):
    """A friendly hello: his right arm up and waving, a big smile, and a little
    bob with every wave."""
    def pose(f):
        p = dict(REST)
        w = TAU * f / n
        wv = 3 * w                                      # three waves a loop
        p['arm.R.lift'] = 130 + 3 * math.sin(wv + 0.6)
        p['arm.R.aim'], p['arm.R.twist'] = 96, 85
        p['arm.R.elbow'] = 28 + 24 * math.sin(wv)
        p['arm.L.lift'] = 30 + 2 * math.sin(w)
        p['arm.L.aim'], p['arm.L.elbow'] = 66, 22 + 4 * math.sin(w)
        bob = 0.5 + 0.5 * math.cos(wv)
        p['squash'] = 1.012 - 0.024 * bob
        p['pelvis.ry'] = 2.5 * math.sin(w)
        p['chest.ry'] = -1.5 - 1.5 * math.sin(wv + 1.0)   # leaning into the wave a touch
        p['head.ry'] = -7 + 2.5 * math.sin(w + 0.8)
        p['head.rx'] = -3 + 2.5 * bob
        p['head.rz'] = -4
        p['open'] = 0.42 + 0.06 * math.sin(wv)
        p['blush'] = 1.15
        return p

    return pose


def make_coach(n, rig):
    """Coaching: the clipboard held to his chest in his left arm while his
    right waves, points up to make a point, then gives a thumbs up."""
    w, h, t = BOARD_SIZE
    hold = rig.arm('L', rig.board_point(w / 2 - 0.014, -t / 2 - 0.03, 0.03), (1, 0.45, -0.6))
    rest = (32, 70, 0, 16)
    point = rig.arm('R', rig.at(0.385, -0.05, 0.775), (0.35, 0.25, -1), 85)
    point2 = rig.arm('R', rig.at(0.39, -0.06, 0.795), (0.35, 0.25, -1), 85)
    thumb = rig.arm('R', rig.at(0.22, -0.32, 0.58), (0.3, 0, -1), 0)   # arm out ahead, thumb up
    thumb2 = rig.arm('R', rig.at(0.22, -0.34, 0.61), (0.3, 0, -1), 0)

    def keys(d):
        return d['lift'], d['aim'], d['twist'], d['elbow']

    arm = arm_curves(n, [(0, *rest), (8, *rest, 'flat'), (13, 64, 82, 45, 40), (17, *WAVE_IN), (21, *WAVE_OUT),
                         (25, *WAVE_IN), (29, *WAVE_OUT), (33, *WAVE_IN), (38, 112, 92, 82, 70),
                         (42, *keys(point)), (46, *keys(point2)), (50, *keys(point)), (56, *keys(point), 'flat'),
                         (61, 70, 55, 30, 60), (66, *keys(thumb)), (70, *keys(thumb2)), (80, *keys(thumb), 'flat'),
                         (86, 42, 62, 0, 32), (92, *rest, 'flat')])
    sq = loop_curve(n, [(0, 1.0), (8, 1.0, 'flat'), (11, 0.965), (15, 1.03), (19, 1.0), (36, 1.0), (39, 0.97),
                        (43, 1.025), (47, 1.0), (52, 1.01), (58, 1.0), (63, 0.965), (67, 1.03), (71, 1.0),
                        (84, 1.0), (88, 0.985), (93, 1.0)])
    turn = loop_curve(n, [(0, 0), (10, 0, 'flat'), (18, -5), (34, -5), (42, 0), (56, 0, 'flat'), (66, 7),
                          (80, 7, 'flat'), (90, 0)])
    tilt = loop_curve(n, [(0, 0), (17, -6), (33, -6), (42, 3), (56, 3), (66, 7), (80, 7), (90, 0)])
    nod = loop_curve(n, [(0, 0), (17, -4), (33, -4), (40, -2), (44, 3), (48, -3), (52, 3), (56, -2), (66, -3),
                         (70, 2), (80, -2), (90, 0)])
    look = loop_curve(n, [(0, 0), (12, 0, 'flat'), (18, -7), (34, -7), (42, 0, 'flat')])
    talk = loop_curve(n, [(0, 0), (38, 0, 'flat'), (42, 0.35), (45, 0.1), (48, 0.4), (51, 0.12), (54, 0.3),
                          (57, 0, 'flat')])
    grin = loop_curve(n, [(0, 0), (62, 0, 'flat'), (66, 1, 'flat'), (80, 1, 'flat'), (85, 0, 'flat')])
    brow = loop_curve(n, [(0, 0), (38, 0, 'flat'), (41, 1, 'flat'), (56, 1, 'flat'), (60, 0, 'flat')])
    wink = loop_curve(n, [(0, 0), (67, 0, 'flat'), (69, 1, 'flat'), (76, 1, 'flat'), (78, 0, 'flat')])
    blink = loop_curve(n, [(0, 1), (24, 1, 'flat'), (26, 0.05, 'flat'), (27, 0.05, 'flat'), (29, 1, 'flat')])
    finger = loop_curve(n, [(0, 0), (38, 0, 'flat'), (42, 1, 'flat'), (56, 1, 'flat'), (60, 0, 'flat')])
    thumbs = loop_curve(n, [(0, 0), (61, 0, 'flat'), (65, 1, 'flat'), (82, 1, 'flat'), (86, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        b = 0.5 - 0.5 * math.cos(TAU * 2 * f / n)
        p['breath'] = 0.6 * b
        p['squash'] = sq(f) - 0.008 * b
        p['pelvis.rz'] = turn(f)   # the pelvis, not the chest, so the board stays clear of his tummy
        p['head.ry'] = tilt(f)
        p['head.rx'] = nod(f)
        p['head.rz'] = look(f)
        set_arm(p, 'L', hold)
        apply_arm(p, 'R', arm, f)
        p['point.R'] = finger(f)
        p['thumb.R'] = thumbs(f)
        p['clipboard'] = 1.0
        p['open'] = talk(f)
        p['grin'] = grin(f)
        p['brow'], p['brow.ang'] = brow(f), 14.0
        p['happy.L'] = wink(f)
        p['eye.L'] = p['eye.R'] = blink(f)
        p['blush'] = 1.1
        return p

    return pose


def make_lift(n, rig):
    """An overhead press: a dumbbell in his right paw, racked at his shoulder,
    pressed up (determined) and held there (smiling), then lowered."""
    shoulder = Vector(rig.shape.shoulder) - Vector((0, 0, CHEST_Z))
    rack = rig.arm('R', shoulder + Vector((0.1, -0.07, 0.085)), (1, 0.2, -1))
    dip = rig.arm('R', shoulder + Vector((0.1, -0.07, 0.06)), (1, 0.2, -1), rack['twist'])
    top = rig.arm('R', shoulder + Vector((0.16, -0.05, 0.27)), (1, 0.4, -0.5), rack['twist'])
    held = dict(top, elbow=top['elbow'] + 8)

    def keys(d):
        return d['lift'], d['aim'], d['twist'], d['elbow']

    arm = arm_curves(n, [(0, *keys(rack)), (5, *keys(dip), 'flat'), (11, *keys(top)), (18, *keys(held)),
                         (26, *keys(top), 'flat'), (31, *keys(top), 'flat'), (39, *keys(rack)), (44, *keys(rack))])
    other = arm_curves(n, [(0, 40, 76, 8, 28), (5, 36, 74, 8, 34), (11, 48, 80, 10, 24), (31, 46, 80, 10, 26),
                           (39, 38, 75, 8, 30)])
    sq = loop_curve(n, [(0, 1.0), (5, 0.94, 'flat'), (9, 1.05), (12, 1.0), (20, 1.01), (26, 1.0), (32, 1.0),
                        (37, 0.965), (41, 0.985), (45, 1.0)])
    lean = loop_curve(n, [(0, 1), (10, 4), (31, 4, 'flat'), (40, 1)])        # away from the weight
    tilt = loop_curve(n, [(0, 2), (11, 7), (31, 7, 'flat'), (40, 2)])
    nod = loop_curve(n, [(0, 2), (5, 5, 'flat'), (11, -5), (20, -6), (31, -4), (39, 2)])
    brow = loop_curve(n, [(0, 1), (12, 1, 'flat'), (16, 0, 'flat'), (32, 0, 'flat'), (38, 1, 'flat')])
    tight = loop_curve(n, [(0, 0.6), (12, 0.6, 'flat'), (16, 0, 'flat'), (32, 0, 'flat'), (38, 0.6, 'flat')])
    hup = loop_curve(n, [(0, 0), (6, 0, 'flat'), (9, 0.35), (12, 0, 'flat')])
    grin = loop_curve(n, [(0, 0), (13, 0, 'flat'), (17, 1, 'flat'), (30, 1, 'flat'), (35, 0, 'flat')])
    eyes = loop_curve(n, [(0, 0.85), (12, 0.85, 'flat'), (16, 1.0, 'flat'), (31, 1.0, 'flat'), (36, 0.85, 'flat')])

    def pose(f):
        p = dict(REST)
        apply_arm(p, 'R', arm, f)
        apply_arm(p, 'L', other, f)
        p['dumbbell'] = 1.0
        p['squash'] = sq(f)
        p['pelvis.ry'] = lean(f)
        p['head.ry'] = tilt(f)
        p['head.rx'] = nod(f)
        p['brow'], p['brow.ang'] = brow(f), 28.0
        p['flat'] = tight(f)
        p['open'] = hup(f)
        p['grin'] = grin(f)
        p['eye.L'] = p['eye.R'] = eyes(f)
        return p

    return pose


def make_sleep(n, rig=None):
    """Asleep on his feet: eyes shut, his head drooping lower and lower until it
    nods back up, and one slow breath a loop."""
    droop = loop_curve(n, [(0, 14), (50, 23), (56, 25), (61, 9), (66, 12)])
    perk = loop_curve(n, [(0, 1.0), (56, 1.0, 'flat'), (60, 1.025), (64, 0.995), (68, 1.0)])

    def pose(f):
        p = dict(REST)
        w = TAU * f / n
        b = 0.5 - 0.5 * math.cos(w)
        p['breath'] = 1.4 * b
        p['squash'] = perk(f) - 0.015 * b
        p['pelvis.rx'] = 3 + 1.5 * b
        p['pelvis.ry'] = 2 * math.sin(w + 1.0)
        p['head.rx'] = droop(f)
        p['head.ry'] = 9 + 3 * math.sin(w)
        p['head.rz'] = 3 * math.sin(w + 0.5)
        for side, ph in (('L', 0.0), ('R', 0.9)):
            p[f'arm.{side}.lift'] = 20 + 4 * b
            p[f'arm.{side}.aim'] = 55 + 3 * math.sin(w + ph)
            p[f'arm.{side}.elbow'] = 12 + 6 * b
            p[f'sleep.{side}'] = 1.0
        p['smile'] = 0.75
        p['blush'] = 1.2
        return p

    return pose


def make_walk(n, rig=None):
    """Walking on the spot, turned a little to the camera's right: his arms
    swing against his legs, with a bob on every step."""
    stride, lift = 0.05, 0.05

    def foot(ph):
        """Where a foot is, half a loop planted and sliding back, half swinging forward."""
        ph %= TAU
        y = -stride * math.cos(ph)
        if ph < math.pi:
            return y, 0.0, 0.0
        u = (ph - math.pi) / math.pi
        s = math.sin(math.pi * u)
        return y, lift * s, (-40 * (1 - u) + 28 * u) * s   # toes down as it leaves, up as it lands

    def pose(f):
        p = dict(REST)
        ph = TAU * f / n
        c = math.cos(ph)
        p['root.rz'] = 30
        p['squash'] = 1 - 0.022 * math.cos(2 * ph)             # low on each step, high as the feet pass
        p['pelvis.rx'] = 4
        p['pelvis.ry'] = 2 * math.sin(ph)
        p['pelvis.rz'] = -4 * c                                # hips with the legs, shoulders against them
        p['chest.rz'] = 8 * c
        p['head.rz'] = -12 - 4 * c                             # his face stays to us
        p['head.rx'] = -2 + 2 * math.cos(2 * ph)
        for side, off in (('L', 0.0), ('R', math.pi)):
            y, z, pitch = foot(ph + off)
            p[f'leg.{side}.y'], p[f'leg.{side}.z'], p[f'leg.{side}.pitch'] = y, z, pitch
        for side, s in (('L', -c), ('R', c)):                  # each arm forward with the other leg
            p[f'arm.{side}.lift'] = 27 + 5 * abs(s)
            p[f'arm.{side}.aim'] = 70 - 48 * s
            p[f'arm.{side}.elbow'] = 22 + 16 * max(0.0, s)
        p['open'] = 0.3
        return p

    return pose


def make_flex(n, rig, hip=False):
    """His right arm flexed and pumping three times a loop, with a determined
    grin; his left in a fist at his side or (hip) its paw on his hip."""
    pump = loop_curve(n, [(0, 1.0), (4, 0.15), (11, 0.0), (14, 1.0), (18, 0.15), (25, 0.0), (28, 1.0),
                          (32, 0.15), (39, 0.0)])
    on_hip = rig.hand_on_hip('L') if hip else None

    def pose(f):
        p = dict(REST)
        k = pump(f)
        p['arm.R.lift'], p['arm.R.aim'], p['arm.R.twist'] = 103 + 5 * k, 92, 88
        p['arm.R.elbow'] = 96 + 22 * k
        p['bicep.R'] = 0.85 + 0.4 * k
        if on_hip:
            set_arm(p, 'L', on_hip)
        else:
            p['arm.L.lift'], p['arm.L.aim'], p['arm.L.twist'] = 30, 62, 0
            p['arm.L.elbow'] = 40 + 14 * k
        p['squash'] = 1.01 - 0.03 * k
        p['pelvis.ry'] = -2.5
        p['pelvis.rz'] = 3
        if hip:   # grinning at us
            p['head.rz'], p['head.ry'], p['head.rx'] = -5, -4, -2 + 3 * k
        else:     # admiring his arm
            p['head.rz'], p['head.ry'], p['head.rx'] = -16, -6, 2 + 3 * k
        p['grin'] = 1.0
        p['brow'], p['brow.ang'] = 1.0, 24.0
        p['eye.L'] = p['eye.R'] = 0.92
        return p

    return pose


def make_flex_one(n, rig):
    return make_flex(n, rig)


def make_flex_hip(n, rig):
    return make_flex(n, rig, hip=True)


def make_hips(n, rig):
    """Hands on his hips, proud: chest out, a slow sway and a nod."""
    hands = {side: rig.hand_on_hip(side) for side in 'LR'}
    nod = loop_curve(n, [(0, -6), (12, -7), (18, 6), (24, -3), (31, -6)])
    sq = loop_curve(n, [(0, 1.015), (12, 1.015), (18, 0.985), (24, 1.02), (31, 1.015)])
    happy = loop_curve(n, [(0, 0), (15, 0, 'flat'), (17, 1, 'flat'), (23, 1, 'flat'), (25, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        w = TAU * f / n
        for side in 'LR':
            set_arm(p, side, hands[side])
        p['squash'] = sq(f)
        p['pelvis.rx'] = -3                       # chest out (the pelvis, so his paws stay on his hips)
        p['pelvis.ry'] = 3 * math.sin(w)
        p['head.ry'] = -4 * math.sin(w + 0.5)
        p['head.rx'] = nod(f)
        p['happy.L'] = p['happy.R'] = happy(f)
        p['open'] = 0.3
        p['blush'] = 1.2
        return p

    return pose


FIST, FIST_UP = (0.36, -0.1, 0.80), (0.365, -0.1, 0.845)   # his paw in a fist pump, from the floor


def make_jump_fist(n, rig):
    """The app's jump: the intro's jump, but he lands into a fist pump and holds
    it, so the loop has a still on the ground to rest on."""
    takeoff, landing, height = 9, 25, 0.36
    fist = rig.arm('R', rig.at(*FIST), (0.8, 0.1, -1), 60)
    fist_up = rig.arm('R', rig.at(*FIST_UP), (0.8, 0.1, -1), 60)

    def keys(d):
        return d['lift'], d['aim'], d['twist'], d['elbow']

    sq = loop_curve(n, [(0, 1.0), (3, 0.97), (7, 0.78, 'flat'), (10, 1.16), (13, 1.02), (17, 0.97),
                        (22, 1.0), (24, 1.06), (26, 0.80, 'flat'), (29, 1.04), (32, 0.99), (35, 1.01),
                        (40, 1.0), (44, 0.99)])
    lean = loop_curve(n, [(0, 0), (7, 12, 'flat'), (10, -4), (17, 0), (26, 9), (30, -4), (36, -2), (43, 0)])
    head = loop_curve(n, [(0, 0), (6, 9), (11, -12), (17, -6), (24, -2), (27, 10), (31, -6), (38, -4), (44, 0)])
    head_sq = loop_curve(n, [(0, 1), (25, 1, 'flat'), (27, 0.9), (30, 1.05), (33, 1.0)])
    tilt = loop_curve(n, [(0, 0), (26, 0, 'flat'), (31, -6), (38, -5), (44, 0)])   # toward the fist
    up = [(0, 32, 70, 0, 16), (7, 42, 160, 0, 30), (10, 100, 70, 30, 25), (13, 150, 85, 60, 18),
          (17, 148, 88, 60, 30), (20, 152, 88, 60, 14)]
    left = arm_curves(n, up + [(23, 125, 82, 50, 20), (26, 70, 65, 10, 45), (31, 36, 66, 0, 26),
                               (37, 32, 70, 0, 18, 'flat')])
    right = arm_curves(n, [(f + 1, *rest) for f, *rest in up[1:]] + [
        (0, 32, 70, 0, 16), (24, 135, 82, 55, 30), (28, *keys(fist)), (31, *keys(fist_up)), (34, *keys(fist)),
        (39, *keys(fist), 'flat'), (44, 40, 68, 5, 26)])
    feet_z = loop_curve(n, [(0, 0), (9, 0, 'flat'), (12, 0.02), (17, 0.055), (21, 0.03), (24, 0, 'flat')])
    feet_y = loop_curve(n, [(0, 0), (9, 0, 'flat'), (17, 0.025), (24, 0, 'flat')])
    pitch = loop_curve(n, [(0, 0), (7, 0, 'flat'), (9, -25), (12, -15), (17, -10), (23, 5), (25, 0, 'flat')])
    eyes = loop_curve(n, [(0, 1), (6, 0.8, 'flat'), (10, 1.12), (22, 1.1), (26, 0.72, 'flat'), (30, 1.0)])
    mouth = loop_curve(n, [(0, 0), (9, 0, 'flat'), (12, 0.9), (22, 0.85), (25, 0.3), (27, 0, 'flat')])
    grin = loop_curve(n, [(0, 0), (26, 0, 'flat'), (29, 1, 'flat'), (40, 1, 'flat'), (44, 0, 'flat')])
    brow = loop_curve(n, [(0, 0), (27, 0, 'flat'), (29, 1, 'flat'), (40, 1, 'flat'), (43, 0, 'flat')])
    bicep = loop_curve(n, [(0, 0), (27, 0, 'flat'), (30, 0.8), (40, 0.8, 'flat'), (44, 0, 'flat')])

    def pose(f):
        p = dict(REST)
        p['root.z'] = ballistic(f, takeoff, landing, height)
        p['squash'] = sq(f)
        p['pelvis.rx'] = lean(f)
        p['head.rx'] = head(f)
        p['head.ry'] = tilt(f)
        p['head.sq'] = head_sq(f)
        apply_arm(p, 'L', left, f)
        apply_arm(p, 'R', right, f)
        for side in 'LR':
            p[f'leg.{side}.z'] = feet_z(f)
            p[f'leg.{side}.y'] = feet_y(f)
            p[f'leg.{side}.pitch'] = pitch(f)
        p['eye.L'] = p['eye.R'] = eyes(f)
        p['open'] = mouth(f)
        p['grin'] = grin(f)
        p['brow'], p['brow.ang'] = brow(f), 18.0
        p['bicep.R'] = bicep(f)
        return p

    return pose


class Move:
    def __init__(self, name, n, line, sheet, make):
        self.name, self.n, self.line, self.sheet, self.make = name, n, line, sheet, make

    @property
    def seconds(self):
        return self.n / FPS

    def pose(self, rig=None):
        """The move as a function from a frame (any number, at 24 fps) to a pose."""
        return self.make(self.n, rig)


# Every move, in the order they sit on the .blend's timeline. The intro's six
# come first, in the order its preview plays them, each with a line (written
# fresh, never from a film) and the key frames its contact sheet shows.
MOVES = [
    Move('idle', 48, "Deep breath. You're ready.", (0, 10, 20, 31, 36, 44), make_idle),
    Move('jump', 38, 'Light feet. Strong heart.', (0, 7, 10, 17, 26, 31), make_jump),
    Move('dance', 48, 'Move a little. Smile a lot.', (0, 8, 16, 24, 32, 40), make_dance),
    Move('punch', 43, 'Throw your best at today.', (0, 7, 15, 23, 27, 36), make_punch),
    Move('happy', 34, 'Tiny wins still count.', (0, 4, 8, 17, 21, 25), make_happy),
    Move('motivated', 43, 'You did the work. Flex it.', (0, 5, 8, 20, 24, 28), make_motivated),
    Move('wave', 36, None, (0, 6, 12, 18, 24, 30), make_wave),
    Move('coach', 96, None, (4, 20, 44, 52, 70, 90), make_coach),
    Move('lift', 48, None, (0, 5, 11, 20, 31, 39), make_lift),
    Move('sleep', 72, None, (0, 24, 50, 56, 61, 66), make_sleep),
    Move('walk', 24, None, (0, 4, 8, 12, 16, 20), make_walk),
    Move('flexOne', 42, None, (0, 4, 11, 14, 28, 35), make_flex_one),
    Move('hips', 48, None, (0, 12, 18, 24, 32, 40), make_hips),
    Move('flexHip', 42, None, (0, 4, 11, 14, 28, 35), make_flex_hip),
    Move('jumpFist', 48, None, (0, 7, 17, 26, 34, 44), make_jump_fist),
]
MOVE = {m.name: m for m in MOVES}
INTRO = ('idle', 'jump', 'dance', 'punch', 'happy', 'motivated')
SLOT = 100   # each move starts on its own hundred in the .blend's timeline

# The app's clips. Each move the app shows: the move it plays, its frames at
# 12 fps (one loop), and its rest frame, the one to hold as a still: on the
# ground, eyes open. The app's jump is the one that lands into a fist pump, so
# it has a still to rest on; the intro keeps its own.
APP_MOVES = {
    'idle': ('idle', 24, 0),
    'wave': ('wave', 18, 1),
    'coach': ('coach', 48, 2),
    'punch': ('punch', 22, 0),
    'lift': ('lift', 24, 10),
    'jump': ('jumpFist', 24, 17),
    'sleep': ('sleep', 36, 0),
    'walk': ('walk', 12, 0),
    'flexOne': ('flexOne', 21, 0),
    'hips': ('hips', 24, 0),
    'flexHip': ('flexHip', 21, 0),
    'motivated': ('motivated', 22, 12),
}
EVERYDAY = ('idle', 'wave', 'coach', 'punch', 'lift', 'jump', 'sleep', 'walk')   # in every build
EXTRAS = {'toned': ('flexOne', 'hips'), 'strong': ('flexHip',), 'beast': ('motivated',)}
# His seven looks as the user's streak grows: from which day, in which build, doing what.
LOOKS = ((1, 'cub', 'wave'), (5, 'cub', 'lift'), (15, 'toned', 'flexOne'), (30, 'toned', 'hips'),
         (45, 'strong', 'punch'), (60, 'strong', 'flexHip'), (90, 'beast', 'motivated'))


class Clip:
    """One of the app's clips: a move in a build, at 12 fps."""

    def __init__(self, build, move):
        self.build, self.move = build, move
        self.source, self.frames, self.rest = APP_MOVES[move]

    @property
    def seconds(self):
        return self.frames / APP_FPS

    @property
    def keys(self):
        """A few frames to look at: the rest frame and the loop's quarters."""
        return sorted({self.rest} | {self.frames * q // 4 for q in range(4)})

    def times(self, n):
        """The moments of its move (n frames at 24 fps) its frames show, evenly
        through one loop."""
        return [i * n / self.frames for i in range(self.frames)]


def app_clips():
    return [Clip(b, m) for b, _ in BUILDS for m in EVERYDAY + EXTRAS.get(b, ())]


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
        board=material('Clipboard', BOARD, rough=0.5, sheen=0.1, ao=0.2),
        paper=material('Paper', PAPER, rough=0.7, ao=0.15),
        lines=material('Paper lines', LINES, rough=0.7, ao=0),
        iron=material('Dumbbell handle', IRON, rough=0.4, spec=0.6, ao=0.15),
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
        for m in (mat if isinstance(mat, (list, tuple)) else [mat]):   # one, or one per material index
            if m is not None:
                me.materials.append(m)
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


def lathe_bm(profile, segs=28, axis='z'):
    """A round solid: (radius, height) points from one pole (radius 0) to the
    other, turned about the z axis (or the x axis)."""
    bm = bmesh.new()
    angles = [TAU * k / segs for k in range(segs)]

    def at(r, h, a):
        c, s = r * math.cos(a), r * math.sin(a)
        return (h, c, s) if axis == 'x' else (c, s, h)

    first = bm.verts.new(at(0, profile[0][1], 0))
    last = bm.verts.new(at(0, profile[-1][1], 0))
    rings = [[bm.verts.new(at(r, h, a)) for a in angles] for r, h in profile[1:-1]]
    for a, b in zip(rings, rings[1:]):
        for k in range(segs):
            bm.faces.new((a[k], a[(k + 1) % segs], b[(k + 1) % segs], b[k]))
    for k in range(segs):
        bm.faces.new((first, rings[0][(k + 1) % segs], rings[0][k]))
        bm.faces.new((last, rings[-1][k], rings[-1][(k + 1) % segs]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def puck(radius, thick, rim, at=0.0, steps=4):
    """A disc's profile for lathe_bm: flat faces and rounded rims, centred on at."""
    h = thick / 2
    pts = [(0.0, at - h)]
    for i in range(steps + 1):
        a = -math.pi / 2 + (math.pi / 2) * i / steps
        pts.append((radius - rim + rim * math.cos(a), at - h + rim + rim * math.sin(a)))
    for i in range(steps + 1):
        a = (math.pi / 2) * i / steps
        pts.append((radius - rim + rim * math.cos(a), at + h - rim + rim * math.sin(a)))
    return pts + [(0.0, at + h)]


def slab_bm(w, h, t, r, rim, corner=6, steps=3):
    """A board w wide (x) and h tall (z), t thick (y), with corners rounded to r
    and rims to rim, centred on the origin with its face toward -y."""
    def outline(inset):
        rr, hw, hh = r - inset, w / 2 - inset, h / 2 - inset
        pts = []
        for cx, cz, a0 in ((hw - rr, hh - rr, 0), (rr - hw, hh - rr, 90), (rr - hw, rr - hh, 180),
                           (hw - rr, rr - hh, 270)):
            pts += [(cx + rr * math.cos(math.radians(a0 + 90 * i / corner)),
                     cz + rr * math.sin(math.radians(a0 + 90 * i / corner))) for i in range(corner + 1)]
        return pts

    profile = []   # (inset, y): round the back rim, then the front one
    for i in range(steps + 1):
        a = (math.pi / 2) * (1 - i / steps)
        profile.append((rim - rim * math.cos(a), t / 2 - rim + rim * math.sin(a)))
    for i in range(steps + 1):
        a = (math.pi / 2) * i / steps
        profile.append((rim - rim * math.cos(a), rim - t / 2 - rim * math.sin(a)))
    bm = bmesh.new()
    rings = [[bm.verts.new((x, y, z)) for x, z in outline(inset)] for inset, y in profile]
    m = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    back, front = bm.verts.new((0, t / 2, 0)), bm.verts.new((0, -t / 2, 0))
    for k in range(m):
        bm.faces.new((back, rings[0][(k + 1) % m], rings[0][k]))
        bm.faces.new((front, rings[-1][k], rings[-1][(k + 1) % m]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return bm


def moved(bm, offset=(0, 0, 0), rot=None):
    """A bmesh turned by rot (a 3x3 matrix) about the origin, then moved by offset."""
    if rot is not None:
        bmesh.ops.rotate(bm, verts=bm.verts[:], cent=(0, 0, 0), matrix=rot)
    bmesh.ops.translate(bm, verts=bm.verts[:], vec=offset)
    return bm


def merged(parts):
    """One bmesh from (bmesh, material index) parts."""
    out = bmesh.new()
    for bm, index in parts:
        me = bpy.data.meshes.new('part')
        bm.to_mesh(me)
        bm.free()
        before = len(out.faces)
        out.from_mesh(me)   # appends
        out.faces.ensure_lookup_table()
        for f in out.faces[before:]:
            f.material_index = index
        bpy.data.meshes.remove(me)
    return out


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


def body_point(p, shape=None):
    """The pear-shaped body: round, widest low down, with room for shoulders
    (a squarish superellipse rather than a sphere). Pelvis space. As he gets
    fitter it turns into a V, broad in the chest and slim in the tummy, with
    pecs and abs on his front."""
    fit = shape.fit if shape else 0.0
    t = p.z
    ring = math.sqrt(max(0.0, 1 - t * t))
    v_shape = 0.86 + 0.404 * t + 0.22 * t * t - 0.536 * t * t * t   # the beast's: broad chest, slim waist
    width = (1 - abs(t) ** 2.3) ** (1 / 2.3) * mix(1 - 0.2 * t, v_shape, fit)
    m = width / ring if ring > 1e-6 else 0.0
    x = p.x * BODY_R[0] * m
    y = p.y * BODY_R[1] * m
    if p.y < 0:
        y *= 1 + (0.06 - 0.07 * fit) * (1 - t * t)   # the tummy, a little forward
    z = p.z * BODY_R[2]
    if t < -0.55:
        z = -0.55 * BODY_R[2] + (z + 0.55 * BODY_R[2]) * 0.8
    if fit and p.y < 0:
        y -= relief(x, z + BODY_C, shape) * smoothstep(0.3, 0.75, -p.y)
    return Vector((x, y, z + BODY_C - PELVIS_Z))


def relief(x, z, shape):
    """How far his pecs and abs stand out of his front at (x, z), z from the
    floor: soft pads, flat on top, with grooves where they meet."""
    def pad(u, v, soft):
        r = (u ** 4 + v ** 4) ** 0.25
        return smoothstep(1.0, 1.0 - soft, r)

    h = 0.0
    if shape.pecs:   # two broad pads under his chin, fuller toward their lower edge
        for side in (-1, 1):
            v = (z - 0.588) / 0.068
            h += shape.pecs * pad((x - side * 0.104) / 0.098, v, 0.42) * (1 - 0.3 * clamp(v, 0, 1))
    if shape.abs:    # a six-pack
        for zc in (0.476, 0.391, 0.306):
            for xc in (-0.051, 0.051):
                h += shape.abs * pad((x - xc) / 0.047, (z - zc) / 0.041, 0.45)
    return h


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


def build_josh(scene, mats, shape=None):
    shape = shape or Shape()
    B = Builder(scene)
    R = {'shape': shape}   # everything the poses move, by name, and his build
    R['root'] = root = B.empty('Josh', size=0.3)
    R['squash'] = squash = B.empty('Josh.squash', root)
    R['pelvis'] = pelvis = B.empty('Josh.pelvis', squash, (0, 0, PELVIS_Z))
    # The cub's body is as it always was; the fitter ones need a finer mesh for their abs.
    R['body'] = B.mesh('Body', blob_bm(lambda q: body_point(q, shape), cuts=44 if shape.fit else 9),
                       mats['fur'], pelvis)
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
        sleepy = [(ex + 0.039 * math.cos(u), ez + 0.002 + 0.017 * math.sin(u))   # shut and relaxed: a soft dip
                  for u in (math.pi * (1.1 + 0.8 * i / 12) for i in range(13))]
        R[f'sleep.{side}'] = B.mesh(f'Sleepy eye.{side}', tube_bm([q - mid for q in face.path(sleepy, 0.006)],
                                                                  0.0095), mats['lid'], head, mid)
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

    # Arms: shoulder, elbow, a round paw and an orange wristband; for the fitter
    # builds, broader shoulders, thicker arms, shoulder caps and bigger biceps.
    # A thumb and a pointing finger hide in each paw until a move shows them.
    sx, sy, sz = shape.shoulder
    k, pk = shape.biceps, shape.paw
    for side, sg in (('L', 1), ('R', -1)):
        sh = B.empty(f'Josh.shoulder.{side}', chest, (sg * sx, sy, sz - CHEST_Z), mode='QUATERNION')
        B.mesh(f'Upper arm.{side}', capsule_bm(UPPER_ARM, *shape.upper), mats['ink'], sh)
        if shape.delt:
            r = shape.upper[0] * (1 + shape.delt)
            B.mesh(f'Shoulder cap.{side}', ellipsoid_bm((r, r * 0.96, r * 1.08), (0, 0, -0.022)), mats['ink'], sh)
        R[f'bicep.{side}'] = B.mesh(f'Biceps.{side}', ellipsoid_bm((0.054 * k, 0.05 * k, 0.06 * k)), mats['ink'], sh,
                                    (0, -0.035 * (shape.upper[0] / 0.072), -UPPER_ARM * 0.45))
        el = B.empty(f'Josh.elbow.{side}', sh, (0, 0, -UPPER_ARM))
        B.mesh(f'Forearm.{side}', capsule_bm(FOREARM, *shape.fore), mats['ink'], el)
        paw = Vector((0, 0, -FOREARM - 0.04 * pk))
        B.mesh(f'Paw.{side}', ellipsoid_bm((0.08 * pk, 0.075 * pk, 0.082 * pk), paw), mats['ink'], el)
        B.mesh(f'Wristband.{side}', torus_bm(0.062 * (shape.fore[1] / 0.06), 0.022 * (1 + 0.1 * shape.fit),
                                             center=(0, 0, -FOREARM + 0.018)), mats['orange'], el)
        # The thumb sticks out of the inside of the bend: up, when his arm reaches ahead with the
        # elbow down, or his forearm points ahead with the upper arm hanging.
        R[f'thumb.{side}'] = B.mesh(f'Thumb.{side}', tube_bm([(0, -0.03 * pk, 0.006), (0, -0.118 * pk, 0.012)],
                                                             0.03 * pk, up=(1, 0, 0)), mats['ink'], el, paw)
        R[f'finger.{side}'] = B.mesh(f'Finger.{side}', tube_bm([(0, -0.012, -0.03 * pk), (0, -0.018, -0.118 * pk)],
                                                               0.024 * pk, up=(1, 0, 0)), mats['ink'], el, paw)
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
        B.mesh(f'Thigh.{side}', capsule_bm(THIGH, 0.074 * shape.leg, 0.068 * shape.leg), mats['ink'], hip)
        knee = B.empty(f'Josh.knee.{side}', hip, (0, 0, -THIGH))
        B.mesh(f'Shin.{side}', capsule_bm(SHIN, 0.068 * shape.leg, 0.062 * shape.leg), mats['ink'], knee)
        ankle = B.empty(f'Josh.ankle.{side}', knee, (0, 0, -SHIN))
        shoe = upper_bm.copy()
        B.mesh(f'Sneaker.{side}', shoe, mats['shoe'], ankle)
        B.mesh(f'Sole.{side}', blob_bm(sole_point, cuts=8), mats['sole'], ankle)
        B.mesh(f'Sneaker stripe.{side}', tube_bm(stripe, 0.0075, segs=10), mats['orange'], ankle)
        R[f'hip.{side}'], R[f'knee.{side}'], R[f'ankle.{side}'] = hip, knee, ankle
    upper_bm.free()
    build_props(B, R, mats)
    return R


# The clipboard: its size, and where its centre sits in front of him (x, z from
# the floor); its depth and tilt follow his front, whatever his build.
BOARD_SIZE = (0.16, 0.21, 0.016)
BOARD_AT = (0.08, 0.575)
DUMBBELL_TURN = 100.0   # the dumbbell's turn about his forearm, from square across it


def build_props(B, R, mats):
    """His clipboard, against his chest for his left arm to hold, and his
    dumbbell, in his right paw. Both hide until a move shows them."""
    w, h, t = BOARD_SIZE
    face = -t / 2
    parts = [(slab_bm(w, h, t, 0.02, 0.005), 0),
             (moved(slab_bm(w - 0.028, h - 0.048, 0.004, 0.008, 0.0015), (0, face - 0.002, -0.012)), 1)]
    for i, z in enumerate((0.034, 0.002, -0.03, -0.062)):   # lines of a plan, the first two ticked off
        parts.append((moved(slab_bm(0.078, 0.01, 0.0024, 0.0045, 0.0008), (0.018, face - 0.0046, z)), 2))
        parts.append((moved(slab_bm(0.017, 0.017, 0.0024, 0.004, 0.0008), (-0.047, face - 0.0046, z)),
                      3 if i < 2 else 2))
    top = h / 2 - 0.024
    parts.append((moved(slab_bm(0.078, 0.032, 0.018, 0.009, 0.005), (0, face - 0.007, top)), 3))
    loop = [(0.022 * math.cos(a), face - 0.007, top + 0.016 + 0.018 * math.sin(a))
            for a in (math.pi * i / 10 for i in range(11))]
    parts.append((tube_bm(loop, 0.0045, segs=8, up=(0, 1, 0)), 3))
    board = B.mesh('Clipboard', merged(parts), [mats['board'], mats['paper'], mats['lines'], mats['orange']],
                   R['chest'], subsurf=0)
    centre, rot = board_place(R)
    board.location = centre
    board.rotation_euler = rot.to_euler()
    R['clipboard'] = board
    R['board'] = Matrix.Translation(centre) @ rot.to_4x4()   # its place, in the chest's space

    # The dumbbell: a dark handle with an orange plate and a dark collar at each end.
    parts = [(tube_bm([(-0.118, 0, 0), (0.118, 0, 0)], 0.017, segs=16), 0)]
    for s in (-1, 1):
        parts.append((lathe_bm(puck(0.062, 0.036, 0.009, at=s * 0.1), axis='x'), 1))
        parts.append((lathe_bm(puck(0.026, 0.016, 0.006, at=s * 0.126), axis='x'), 0))
    paw = Vector((0, 0, -FOREARM - 0.04 * R['shape'].paw))
    bell = B.mesh('Dumbbell', merged(parts), [mats['iron'], mats['orange']], R['elbow.R'], paw, subsurf=0)
    bell.rotation_euler = (0, 0, math.radians(DUMBBELL_TURN))
    R['dumbbell'] = bell


def body_tree(R):
    """His body as he stands at rest, to cast rays onto (in the pelvis's space)."""
    bpy.context.view_layer.update()
    return BVHTree.FromObject(R['body'], bpy.context.evaluated_depsgraph_get())


def board_place(R, gap=0.014):
    """Where the clipboard goes in the chest's space: its centre and its turn,
    stood just clear of his front and tilted back to lie along it."""
    w, h, t = BOARD_SIZE
    cx, cz = BOARD_AT
    tree = body_tree(R)

    def front(x, z):   # how far forward his front is (most negative y) at x, z
        loc, *_ = tree.ray_cast(Vector((x, -3.0, z - PELVIS_Z)), Vector((0, 1, 0)), 10.0)
        return loc.y if loc is not None else 0.0

    rows = [cz + h * (v - 0.5) for v in (0.0, 0.25, 0.5, 0.75, 1.0)]
    ys = [min(front(cx + w * (u - 0.5), z) for u in (0.0, 0.25, 0.5, 0.75, 1.0)) for z in rows]
    k = (ys[-1] - ys[0]) / (rows[-1] - rows[0])            # his front leans back this much as it rises
    back = min(y - k * (z - cz) for y, z in zip(ys, rows)) - gap
    rot = Matrix.Rotation(-math.atan(k), 3, 'X')
    centre = Vector((cx, back, cz - CHEST_Z)) + rot @ Vector((0, -t / 2, 0))
    return centre, rot


def arm_ik(sg, shape, target, pole, twist_near=None):
    """The lift, aim, twist and elbow (degrees) that put the paw's centre on
    target, with the elbow bent out toward pole; both in the chest's space, for
    his left arm (sg 1) or right (sg -1). A target out of reach gets a straight
    arm pointing at it."""
    l1, l2 = shape.reach
    sx, sy, sz = shape.shoulder
    v = Vector(target) - Vector((sg * sx, sy, sz - CHEST_Z))
    d = clamp(v.length, abs(l1 - l2) + 1e-4, l1 + l2 - 1e-4)
    u = v.normalized()
    e = math.acos(clamp((d * d - l1 * l1 - l2 * l2) / (2 * l1 * l2), -1, 1))
    a = math.acos(clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1))
    w = Vector(pole)
    w = (w - u * w.dot(u)).normalized()
    to = u * math.cos(a) + w * math.sin(a)                 # the upper arm, toward the elbow
    b = (u * d - to * (l1 + l2 * math.cos(e))) / (l2 * math.sin(e)) if e > 1e-3 else -w   # the way it bends
    swing = Vector((0, 0, -1)).rotation_difference(to)
    theta = math.atan2(b.dot(swing @ Vector((1, 0, 0))), b.dot(swing @ Vector((0, -1, 0))))
    twist = sg * math.degrees(theta)
    if twist_near is not None:
        twist += 360 * round((twist_near - twist) / 360)
    return dict(lift=math.degrees(math.acos(clamp(-to.z, -1, 1))), aim=math.degrees(math.atan2(sg * to.x, -to.y)),
                twist=twist, elbow=math.degrees(e))


class Rig:
    """What a move needs to know about the build it's for: how fit he is, and
    where his paws go to rest on his hips or hold his clipboard."""

    def __init__(self, R):
        self.shape = R['shape']
        self.fit = self.shape.fit
        self.board = R['board']
        tree = body_tree(R)
        z = HIPS_Z
        loc, *_ = tree.ray_cast(Vector((2.0, -0.02, z - PELVIS_Z)), Vector((-1, 0, 0)), 10.0)
        self.hip = Vector((loc.x + 0.045 * self.shape.paw, -0.035, z - CHEST_Z))   # a paw on his left hip

    def arm(self, side, target, pole, twist_near=None):
        """An arm reaching for target (chest space, given for his left side and
        mirrored for his right), its elbow out toward pole (likewise)."""
        sg = 1 if side == 'L' else -1
        t, p = Vector(target), Vector(pole)
        return arm_ik(sg, self.shape, (sg * t.x, t.y, t.z), (sg * p.x, p.y, p.z), twist_near)

    def at(self, x, y, z):
        """A point given from the floor, as the chest's space sees it at rest."""
        return Vector((x, y, z - CHEST_Z))

    def hand_on_hip(self, side):
        return self.arm(side, self.hip, (1.0, 0.55, 0.15))

    def board_point(self, x, y, z):
        """A point on the clipboard (its own space), in the chest's."""
        return self.board @ Vector((x, y, z))


HIPS_Z = 0.45   # where his paws rest on his hips (he's short in the arm)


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
    shape = R['shape']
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
        sl = clamp(p[f'sleep.{side}'], 0, 1)
        shut = max(hp, sl)
        op = max(0.05, p[f'eye.{side}'])
        show(R[f'eye.{side}'], (1 - shut, 1 - shut, op * (1 - shut)))
        show(R[f'arc.{side}'], (hp,) * 3)
        show(R[f'sleep.{side}'], (sl,) * 3)
        bv = clamp(p['brow'], 0, 1)
        show(R[f'brow.{side}'], (bv,) * 3)
        R[f'brow.{side}'].rotation_euler = (0, rad(-sg * p['brow.ang']), 0)
        show(R[f'blush.{side}'], (p['blush'],) * 3)
        # His biceps: flexed on cue, and in the fitter builds they bunch up as he bends his elbow.
        bend = smoothstep(25, 115, p[f'arm.{side}.elbow'])
        R[f'bicep.{side}'].scale = (0.55 + 0.7 * max(p['bicep'], p[f'bicep.{side}'], shape.pump * bend),) * 3
        show(R[f'thumb.{side}'], (clamp(p[f'thumb.{side}'], 0, 1),) * 3)
        show(R[f'finger.{side}'], (clamp(p[f'point.{side}'], 0, 1),) * 3)
    sm = clamp(1 - 2.5 * max(p['open'], p['grin']), 0, 1) * p['smile']
    show(R['smile'], (sm, sm, sm * (1 - 0.8 * p['flat'])))
    o = clamp(p['open'], 0, 1.2)
    show(R['mouth'], (0.75 + 0.25 * o, 1, o) if p['grin'] < 0.5 else (0, 0, 0))
    show(R['grin'], (clamp(p['grin'], 0, 1),) * 3)
    for prop in ('clipboard', 'dumbbell'):
        show(R[prop], (clamp(p[prop], 0, 1),) * 3)


def show(ob, scale):
    """Scale a face part; one scaled away is hidden from the render too."""
    tiny = min(abs(v) for v in scale) < 0.02
    ob.scale = tuple(max(abs(v), 1e-3) for v in scale)
    ob.hide_render = tiny


KEYED = {   # what's keyed on each frame
    'root': ('location', 'rotation_euler'), 'squash': ('scale',), 'pelvis': ('location', 'rotation_euler'),
    'body': ('scale',), 'chest': ('location', 'rotation_euler'), 'head': ('rotation_euler', 'scale'),
    'smile': ('scale', 'hide_render'), 'mouth': ('scale', 'hide_render'), 'grin': ('scale', 'hide_render'),
    'clipboard': ('scale', 'hide_render'), 'dumbbell': ('scale', 'hide_render'),
}
for _s in 'LR':
    KEYED.update({
        f'shoulder.{_s}': ('rotation_quaternion',), f'elbow.{_s}': ('rotation_euler',),
        f'hip.{_s}': ('rotation_euler',), f'knee.{_s}': ('rotation_euler',), f'ankle.{_s}': ('rotation_euler',),
        f'eye.{_s}': ('scale', 'hide_render'), f'arc.{_s}': ('scale', 'hide_render'), f'bicep.{_s}': ('scale',),
        f'brow.{_s}': ('scale', 'rotation_euler', 'hide_render'), f'blush.{_s}': ('scale', 'hide_render'),
        f'sleep.{_s}': ('scale', 'hide_render'), f'thumb.{_s}': ('scale', 'hide_render'),
        f'finger.{_s}': ('scale', 'hide_render'),
    })


def animate(scene, R):
    """Key every move's poses on the timeline, each from its own hundred. The
    ears' and tails' swings are all worked out first: once anything is keyed,
    the keys would win over the poses they're worked out from."""
    rig = Rig(R)
    plans = []
    for mv in MOVES:
        pose = mv.pose(rig)
        plans.append((mv, pose, follow_through(R, pose, range(mv.n), FPS)))
    for i, (mv, pose, swings) in enumerate(plans):
        start = 1 + i * SLOT
        for f in range(mv.n):
            apply_pose(R, pose(f))
            for name, props in KEYED.items():
                for prop in props:
                    R[name].keyframe_insert(prop, frame=start + f)
            for name, turns in swings.items():
                R[name].rotation_quaternion = turns[f]
                R[name].keyframe_insert('rotation_quaternion', frame=start + f)
        scene.timeline_markers.new(mv.name, frame=start)
    scene.frame_start = 1
    scene.frame_end = 1 + (len(MOVES) - 1) * SLOT + MOVES[-1].n - 1


# Ears and the band's tails follow the head on springs, so they lag and
# overshoot. Each is simulated over its move three times round, so it settles
# into the loop, and the last time round is used.
DYNAMIC = (
    # pivot, how often it swings (Hz), damping ratio (1 settles without overshooting), how much,
    # and about how far it can swing (degrees)
    ('ear.L', 5.0, 0.5, 0.45, 14),
    ('ear.R', 5.0, 0.5, 0.45, 14),
    ('tail.A', 3.0, 0.5, 0.55, 45),
    ('tail.B', 3.4, 0.5, 0.55, 45),
)


def follow_through(R, pose, times, fps):
    """How each ear and tail is turned at each of times (frames of the move,
    at 24 fps; any numbers) in a loop that shows them at fps: their pivots'
    rotations, by name."""
    track = {name: [] for name, *_ in DYNAMIC}
    for f in times:
        apply_pose(R, pose(f))
        bpy.context.view_layer.update()
        for name, *_ in DYNAMIC:
            pivot = R[name]
            parent = pivot.parent.matrix_world.copy()
            base = Matrix.Translation(pivot.location)
            track[name].append((parent, parent @ base @ R[name + '.tip']))
    turns = {}
    for name, hz, zeta, gain, limit in DYNAMIC:
        pivot = R[name]
        tips = [t for _, t in track[name]]
        x = spring_follow(tips, hz, zeta, fps)
        prev = None
        turns[name] = []
        for f in range(len(tips)):
            parent, tip = track[name][f]
            lagged = tip + (x[f] - tip) * gain
            inv = parent.inverted()
            rest = R[name + '.tip']
            now = inv @ lagged - pivot.location
            q = rest.rotation_difference(now)
            axis, angle = q.to_axis_angle()
            lim = math.radians(limit)
            q = Matrix.Rotation(lim * math.tanh(angle / lim), 3, axis).to_quaternion()   # eases into the limit
            if prev is not None and prev.dot(q) < 0:
                q.negate()
            turns[name].append(q)
            prev = q
    return turns


def spring_follow(targets, hz, zeta, fps=FPS, cycles=3, sub=8):
    """A point on a damped spring chasing a looping path of targets, fps apart."""
    n = len(targets)
    w = TAU * hz
    k, c = w * w, 2 * zeta * w
    dt = 1.0 / (fps * sub)
    x = targets[0].copy()
    v = Vector((0, 0, 0))
    out = [None] * n
    for cycle in range(cycles):
        for f in range(n):
            if cycle == cycles - 1:
                out[f] = x.copy()
            a, b = targets[f], targets[(f + 1) % n]
            tv = (b - a) * fps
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
        cy.samples = samples * 4
        print(f'[josh] no denoiser in this Blender: {cy.samples} samples instead', flush=True)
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


def make_scene(shape=None):
    """A fresh scene: Josh in a build, his props, the camera and the lights."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    prefs = bpy.context.preferences
    prefs.filepaths.save_version = 0                 # no josh.blend1
    prefs.edit.keyframe_new_interpolation_type = 'LINEAR'
    scene = bpy.context.scene
    scene.name = 'Josh'
    mats = make_materials()
    R = build_josh(scene, mats, shape)
    stage(scene, mats)
    return scene, R


def build(args):
    """The cub, with every move keyed on the timeline: josh.blend, and the intro."""
    scene, R = make_scene()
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


SPRING_STEPS = 2   # the springs on his ears and tails see two steps for every app frame


def render_app(args, clips, stills):
    """The app's clips, build by build. Each build gets a fresh scene with
    nothing keyed, and each frame is posed straight from its move at its exact
    moment, so a clip loops evenly whatever its frame count."""
    root = BUILD / ('app_stills' if stills else 'app')
    total, t_all = 0, time.time()
    for build_name, fit in BUILDS:
        mine = [c for c in clips if c.build == build_name]
        if not mine:
            continue
        scene, R = make_scene(Shape(fit))
        render_settings(scene, args.samples, args.res)
        rig = Rig(R)
        for clip in mine:
            mv = MOVE[clip.source]
            pose = mv.pose(rig)
            times = clip.times(mv.n)
            step = mv.n / (clip.frames * SPRING_STEPS)
            swings = follow_through(R, pose, [f + j * step for f in times for j in range(SPRING_STEPS)],
                                    APP_FPS * SPRING_STEPS)
            folder = root / build_name / clip.move
            folder.mkdir(parents=True, exist_ok=True)
            frames = clip.keys if stills else range(clip.frames)
            if not stills:
                for old in folder.glob('*.png'):
                    if int(old.stem) >= clip.frames:
                        old.unlink()
            t = time.time()
            for i in frames:
                path = folder / f'{i:03d}.png'
                if args.resume and path.exists():
                    continue
                apply_pose(R, pose(times[i]))
                for name, turns in swings.items():
                    R[name].rotation_quaternion = turns[i * SPRING_STEPS]
                scene.render.filepath = str(path)
                bpy.ops.render.render(write_still=True)
                total += 1
            print(f'[josh] {build_name}/{clip.move}: {len(frames)} frames in {time.time() - t:.0f}s', flush=True)
    if total:
        print(f'[josh] rendered {total} frames, {(time.time() - t_all) / total:.1f}s each', flush=True)


# --------------------------------------------------------------------------
# Previews (Pillow and ffmpeg, no Blender needed)


def font(name, size):
    from PIL import ImageFont
    try:
        return ImageFont.truetype(str(FONTS / name), size)
    except OSError:
        return ImageFont.load_default()


def rgb(hexstr):
    h = hexstr.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def scaled(img, size):
    """Downscale with premultiplied alpha (Lanczos), so edges keep no dark fringe."""
    from PIL import Image
    return img.convert('RGBa').resize(size, Image.LANCZOS).convert('RGBA')


def post(args, moves, stills):
    from PIL import Image, ImageDraw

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


def post_app(args, clips, stills):
    """The app's frames (WebP with alpha, 240 px), manifest.json, sheet_app.png
    and growth.gif, from the raw renders. Frames are made for the clips asked
    for; the manifest, sheet and GIF cover every clip that has its frames."""
    from PIL import Image

    src = BUILD / ('app_stills' if stills else 'app')
    if stills:
        app_stills_sheet(clips, src)
        return
    dest = OUT / 'app'
    for clip in clips:
        paths = [src / clip.build / clip.move / f'{i:03d}.png' for i in range(clip.frames)]
        if not all(p.exists() for p in paths):
            print(f'[josh] no renders for {clip.build}/{clip.move} in {src}, skipping it', flush=True)
            continue
        folder = dest / clip.build / clip.move
        if folder.exists():
            shutil.rmtree(folder)
        folder.mkdir(parents=True)
        for i, path in enumerate(paths):
            # Lossy at quality 80; its alpha is off by at most 1/255, and encodes 50 times faster than lossless.
            scaled(Image.open(path), (APP_SIZE, APP_SIZE)).save(folder / f'{i:03d}.webp', 'WEBP', quality=80,
                                                                alpha_quality=90, method=6)
    present = []
    for clip in app_clips():
        folder = dest / clip.build / clip.move
        if folder.is_dir():
            count = len(list(folder.glob('*.webp')))
            if count != clip.frames:
                raise RuntimeError(f'{folder} has {count} frames, not {clip.frames}')
            present.append(clip)
    if not present:
        return
    write_manifest(present, dest)
    sheet_app(present, dest, src)
    growth_gif(present, dest, src)
    size = sum(p.stat().st_size for p in dest.rglob('*') if p.is_file())
    print(f'[josh] {dest.relative_to(REPO)}: {len(present)} clips, {sum(c.frames for c in present)} frames, '
          f'{size / 1e6:.2f} MB', flush=True)


def look_label(day):
    return f'DAY {day}+' if day == LOOKS[-1][0] else f'DAY {day}'


def write_manifest(clips, dest):
    """manifest.json: what the app needs to play every clip. Each clip's
    seconds is its frames over its fps, one loop."""
    clip_rows = [dict(build=c.build, move=c.move, fps=APP_FPS, frames=c.frames, seconds=round(c.seconds, 4),
                      rest=c.rest) for c in clips]
    head = dict(fps=APP_FPS, size=APP_SIZE, path='<build>/<move>/NNN.webp',
                builds=[dict(name=b, fit=fit) for b, fit in BUILDS],
                looks=[dict(day=day, label=look_label(day), build=b, move=m) for day, b, m in LOOKS])
    lines = ['{']
    for key, value in head.items():
        if isinstance(value, list):
            items = ',\n'.join('    ' + json.dumps(v, separators=(', ', ': ')) for v in value)
            lines.append(f'  "{key}": [\n{items}\n  ],')
        else:
            lines.append(f'  "{key}": {json.dumps(value)},')
    items = ',\n'.join('    ' + json.dumps(v, separators=(', ', ': ')) for v in clip_rows)
    lines.append(f'  "clips": [\n{items}\n  ]')
    text = '\n'.join(lines) + '\n}\n'
    assert json.loads(text)['clips'] == clip_rows
    (dest / 'manifest.json').write_text(text)
    print(f'[josh] {(dest / "manifest.json").relative_to(REPO)}: {len(clips)} clips', flush=True)


def clip_frame(clip, i, dest, src, size):
    """One frame of a clip at size: from its raw render if there is one, else its WebP."""
    from PIL import Image
    raw = src / clip.build / clip.move / f'{i:03d}.png'
    return scaled(Image.open(raw if raw.exists() else dest / clip.build / clip.move / f'{i:03d}.webp'),
                  (size, size))


def sheet_app(clips, dest, src):
    """sheet_app.png: each clip's rest frame, a row per build, then the seven looks."""
    from PIL import Image, ImageDraw

    have = {(c.build, c.move): c for c in clips}
    fits = dict(BUILDS)
    rows = [b for b, _ in BUILDS if any(c.build == b for c in clips)]
    looks = [(day, have[(b, m)]) for day, b, m in LOOKS if (b, m) in have]
    cell, gap, label_w, margin, head_h, row_h = 180, 6, 170, 40, 132, 222
    cols = max(len(EVERYDAY) + len(EXTRAS.get(b, ())) for b in rows)
    width = margin * 2 + label_w + cols * cell + (cols - 1) * gap
    height = head_h + len(rows) * row_h + (30 + cell + 64 if looks else 0) + margin
    sheet = Image.new('RGBA', (width, height), rgb(APP_BG) + (255,))
    draw = ImageDraw.Draw(sheet)
    grey, dim = (160, 156, 176), (120, 116, 136)
    draw.text((margin, 34), 'JOSH', font=font('BarlowCondensed-ExtraBold.ttf', 54), fill=rgb(APP_PAPER))
    draw.text((margin + 118, 42), 'in the app: four builds, as he grows with the streak',
              font=font('DMSans-Medium.ttf', 26), fill=rgb(APP_PAPER))
    draw.text((margin + 118, 76), f'Each clip\'s rest frame, the still to hold. {APP_SIZE} px, {APP_FPS} fps, '
                                  'and every clip loops.', font=font('DMSans-Regular.ttf', 19), fill=grey)
    caption = font('DMSans-Regular.ttf', 16)
    for r, b in enumerate(rows):
        y = head_h + r * row_h
        draw.text((margin, y + 52), b.upper(), font=font('BarlowCondensed-ExtraBold.ttf', 40), fill=rgb(APP_ORANGE))
        draw.text((margin, y + 100), f'fit {fits[b]:.1f}', font=font('DMSans-Regular.ttf', 19), fill=grey)
        for k, m in enumerate(EVERYDAY + EXTRAS.get(b, ())):
            c = have.get((b, m))
            if c:
                x = margin + label_w + k * (cell + gap)
                sheet.alpha_composite(clip_frame(c, c.rest, dest, src, cell), (x, y))
                draw.text((x + cell // 2, y + cell + 4), m, font=caption, fill=grey if m in EVERYDAY else
                          rgb(APP_ORANGE), anchor='mt')
    if looks:
        y = head_h + len(rows) * row_h + 30
        draw.text((margin, y + 40), 'HIS', font=font('BarlowCondensed-ExtraBold.ttf', 40), fill=rgb(APP_ORANGE))
        draw.text((margin, y + 82), 'SEVEN LOOKS', font=font('BarlowCondensed-ExtraBold.ttf', 40),
                  fill=rgb(APP_ORANGE))
        draw.text((margin, y + 132), 'one per streak', font=font('DMSans-Regular.ttf', 19), fill=grey)
        draw.line((margin, y - 14, width - margin, y - 14), fill=(52, 49, 64), width=2)
        for k, (day, c) in enumerate(looks):
            x = margin + label_w + k * (cell + gap)
            sheet.alpha_composite(clip_frame(c, c.rest, dest, src, cell), (x, y))
            draw.text((x + cell // 2, y + cell + 2), look_label(day), font=font('BarlowCondensed-ExtraBold.ttf', 30),
                      fill=rgb(APP_PAPER), anchor='mt')
            draw.text((x + cell // 2, y + cell + 38), f'{c.build} · {c.move}', font=caption, fill=dim, anchor='mt')
    path = OUT / 'sheet_app.png'
    sheet.convert('RGB').save(path, optimize=True)
    print(f'[josh] {path.relative_to(REPO)}', flush=True)


def growth_gif(clips, dest, src, max_bytes=3.0e6):
    """growth.gif: the seven looks one after another, each for two seconds or
    more, under its day. Smaller and fewer colours until it's under max_bytes."""
    from PIL import Image, ImageDraw

    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        print('[josh] no ffmpeg: skipping growth.gif', flush=True)
        return
    have = {(c.build, c.move): c for c in clips}
    looks = [(day, have[(b, m)]) for day, b, m in LOOKS if (b, m) in have]
    if not looks:
        return
    gif = OUT / 'growth.gif'
    for size, colors in ((300, 128), (280, 96), (256, 64)):
        w, h = size, size * 11 // 10 // 2 * 2
        frames = {id(c): [clip_frame(c, i, dest, src, size) for i in range(c.frames)] for _, c in looks}
        cmd = [ffmpeg, '-y', '-loglevel', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{w}x{h}',
               '-r', str(APP_FPS), '-i', '-', '-vf',
               f'split[a][b];[a]palettegen=max_colors={colors}:stats_mode=full[p];'
               '[b][p]paletteuse=dither=sierra2_4a:diff_mode=rectangle', '-loop', '0', str(gif)]
        proc = subprocess.Popen(cmd, stdin=subprocess.PIPE)
        day_font = font('BarlowCondensed-ExtraBold.ttf', size * 44 // 300)
        sub_font = font('DMSans-Medium.ttf', size * 17 // 300)
        for day, c in looks:
            reps = max(1, math.ceil(2.0 / c.seconds))
            for i in range(reps * c.frames):
                a = min(1.0, (i + 1) / 4)   # the label fades in
                canvas = Image.new('RGBA', (w, h), rgb(APP_BG) + (255,))
                canvas.alpha_composite(frames[id(c)][i % c.frames], (0, h - size))
                d = ImageDraw.Draw(canvas)
                d.text((w // 2, size * 30 // 300), look_label(day), font=day_font, anchor='mm',
                       fill=tuple(int(mix(p, q, a)) for p, q in zip(rgb(APP_BG), rgb(APP_ORANGE))))
                d.text((w // 2, size * 62 // 300), c.build, font=sub_font, anchor='mm',
                       fill=tuple(int(mix(p, q, a)) for p, q in zip(rgb(APP_BG), rgb(APP_PAPER))))
                proc.stdin.write(canvas.convert('RGB').tobytes())
        proc.stdin.close()
        if proc.wait():
            raise RuntimeError('ffmpeg failed making growth.gif')
        print(f'[josh] {gif.relative_to(REPO)}: {gif.stat().st_size / 1e6:.2f} MB at {w}x{h}, {colors} colours',
              flush=True)
        if gif.stat().st_size < max_bytes:
            break


def app_stills_sheet(clips, src):
    """A quick look at --stills: each clip's key frames in a row, its rest frame marked."""
    from PIL import Image, ImageDraw

    rows = [c for c in clips if all((src / c.build / c.move / f'{i:03d}.png').exists() for i in c.keys)]
    if not rows:
        return
    cell, label_w = 160, 170
    cols = max(len(c.keys) for c in rows)
    sheet = Image.new('RGBA', (label_w + cols * cell, len(rows) * (cell + 18)), rgb(APP_BG) + (255,))
    draw = ImageDraw.Draw(sheet)
    small = font('DMSans-Regular.ttf', 15)
    for r, c in enumerate(rows):
        y = r * (cell + 18)
        draw.text((10, y + cell // 2), f'{c.build} {c.move}', font=font('DMSans-Medium.ttf', 18),
                  fill=rgb(APP_PAPER), anchor='lm')
        for k, i in enumerate(c.keys):
            x = label_w + k * cell
            sheet.alpha_composite(scaled(Image.open(src / c.build / c.move / f'{i:03d}.png'), (cell, cell)), (x, y))
            draw.text((x + cell // 2, y + cell + 1), f'{i:02d}' + (' rest' if i == c.rest else ''), font=small,
                      fill=rgb(APP_ORANGE) if i == c.rest else (140, 136, 156), anchor='mt')
    path = BUILD / 'app_stills_sheet.png'
    sheet.convert('RGB').save(path)
    print(f'[josh] {path.relative_to(REPO)}', flush=True)


def run_post(args, picked, stills):
    import importlib.util
    if importlib.util.find_spec('PIL') is None:
        python = shutil.which('python3') or shutil.which('python')
        if not python:
            print('[josh] no Pillow and no python3 for the previews; run with --post-only later', flush=True)
            return
        cmd = [python, str(Path(__file__).resolve()), '--post-only']
        if args.intro:
            cmd += ['--intro', '--moves', ','.join(m.name for m in picked)]
        else:
            cmd += ['--builds', ','.join(b for b, _ in BUILDS if any(c.build == b for c in picked)),
                    '--moves', ','.join(sorted({c.move for c in picked}))]
        if stills:
            cmd.append('--stills')
        print('[josh] previews with', python, flush=True)
        subprocess.run(cmd, check=True)
        return
    (post if args.intro else post_app)(args, picked, stills)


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
    ap.add_argument('--intro', action='store_true',
                    help="the intro's six moves (frames/, sheet.png, the previews) instead of the app's clips")
    ap.add_argument('--builds', default=','.join(b for b, _ in BUILDS),
                    help="which builds to render the app's clips for, comma separated (all)")
    ap.add_argument('--moves', default='',
                    help="which moves to render, comma separated (all): the app's, or with --intro the intro's")
    ap.add_argument('--samples', type=int, help='Cycles samples per pixel (40 for the app, 48 for the intro)')
    ap.add_argument('--res', type=int, help=f'render size in pixels ({APP_RES} for the app, 512 for the intro)')
    ap.add_argument('--stills', action='store_true',
                    help="render only each clip's (or move's) key frames, to app/build/josh3d/, for a quick look")
    ap.add_argument('--resume', action='store_true', help='keep frames already rendered')
    ap.add_argument('--no-render', action='store_true', help='build the scene and save josh.blend only')
    ap.add_argument('--post-only', action='store_true', help='only make the frames and previews from earlier renders')
    args = ap.parse_args(argv)
    if args.samples is None:
        args.samples = 48 if args.intro else 40
    if args.res is None:
        args.res = 512 if args.intro else APP_RES
    names = [m.strip() for m in args.moves.split(',') if m.strip()]
    known = INTRO if args.intro else tuple(APP_MOVES)
    unknown = sorted(set(names) - set(known))
    if unknown:
        ap.error('unknown moves: ' + ', '.join(unknown) + ' (there are: ' + ', '.join(known) + ')')
    if args.intro:
        return args, [MOVE[m] for m in INTRO if not names or m in names]
    builds = [b.strip() for b in args.builds.split(',') if b.strip()]
    unknown = sorted(set(builds) - {b for b, _ in BUILDS})
    if unknown:
        ap.error('unknown builds: ' + ', '.join(unknown))
    return args, [c for c in app_clips() if c.build in builds and (not names or c.move in names)]


def main():
    args, picked = parse_args()
    if args.post_only or bpy is None:
        if not args.post_only:
            print('[josh] no Blender here: making the frames and previews from earlier renders only', flush=True)
        (post if args.intro else post_app)(args, picked, args.stills)
        return
    t = time.time()
    scene = build(args) if args.intro or not args.stills else None   # the cub, every move keyed
    if not args.stills:
        OUT.mkdir(parents=True, exist_ok=True)
        scene.frame_set(1)
        scene.render.filepath = '//render/'
        bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'josh.blend'), compress=True)
        print(f'[josh] saved {(OUT / "josh.blend").relative_to(REPO)}', flush=True)
    if args.no_render:
        return
    if args.intro:
        render_settings(scene, args.samples, args.res)
        render(scene, args, picked, args.stills)
    else:
        render_app(args, picked, args.stills)
    run_post(args, picked, args.stills)
    print(f'[josh] done in {(time.time() - t) / 60:.1f} min with Blender {bpy.app.version_string}', flush=True)


if __name__ == '__main__':
    main()
