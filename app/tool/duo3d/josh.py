"""Josh, the round one of AURA FIT AI's two mascots, built in Blender from code.

He follows design/duo3d/SPEC.md and the owner's sheet, design/duo3d/reference/josh.webp.
Everything this makes is in design/duo3d/josh:

    pip install bpy==5.3.0 Pillow
    python app/tool/duo3d/josh.py match    # match.png: the sheet's four poses, each beside its tile
    python app/tool/duo3d/josh.py front    # front.png with no eyes or mouth, and front.json: where they go
    python app/tool/duo3d/josh.py clips    # clips/<move>/NNN.webp: every frame of every move
    python app/tool/duo3d/josh.py files    # josh.blend, manifest.json, sheet.png and preview.gif

The clips take a couple of hours on 4 cores. They can stop and go on: frames
that are already there are kept, so delete a move's folder to render it again.
On a machine with several cores it's quicker to run a few side by side:

    for i in 1 2 3 4; do python app/tool/duo3d/josh.py clips --share $i/4 --threads 1 & done; wait

preview.gif needs ffmpeg.
"""

import argparse
import json
import math
import shutil
import subprocess
import time
from pathlib import Path

import bpy
import numpy as np
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Euler, Matrix, Quaternion, Vector
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = REPO / 'design' / 'duo3d' / 'josh'
REFERENCE = REPO / 'design' / 'duo3d' / 'reference' / 'josh.webp'
FONT = REPO / 'app' / 'assets' / 'fonts' / 'DMSans-Medium.ttf'
BUILD = REPO / 'app' / 'build' / 'duo3d' / 'josh'   # raw renders; git ignores app/build

FPS = 24
TAU = 2 * math.pi

# --------------------------------------------------------------------------
# The spec: sizes in metres, colours, camera. See design/duo3d/SPEC.md.

TOP, UNDER = 1.36, 0.12
PROFILE = ((.02, .133), (.05, .197), (.10, .267), (.15, .304), (.20, .332), (.25, .351), (.30, .363),
           (.40, .402), (.50, .455), (.60, .481), (.70, .495), (.80, .474), (.86, .438), (.93, .36), (.97, .27))
DEPTH = 0.93
TUMMY = 0.045        # how far his tummy sits forward

# The spec's sizes for his face are as the camera sees them. His face is nearer
# the camera than his middle, so they're about a tenth smaller here.
EYE_Z, EYE_X = 1.06, 0.140
EYE_W, EYE_H = 0.065, 0.080
MOUTH_Z = 1.015
BIG_W, BIG_H, BIG_Z = 0.094, 0.120, 1.070    # the big white eyes: 1.5 times as tall as the black ones
PUPIL_W, PUPIL_H = 0.052, 0.064
GAZE_X, GAZE_Y = 0.016, 0.021                # how far a pupil slides in its white, at look 1

SHOULDER = (0.320, 0.0, 0.815)       # the arm turns about here, inside the body
UPPER_ARM, FOREARM, HAND = 0.185, 0.165, 0.155   # to the tip of his mitten
ARM_R = (0.138, 0.115, 0.092)        # shoulder, wrist, mitten: the sheet's, fatter than the spec's table
HIP = (0.21, 0.0, 0.290)
ANKLE_Z = 0.078
LEG_R = 0.143
FOOT = (0.27, 0.30, 0.122)           # width, length, height

SKIN = '#184BDC'       # the spec's #2F4BE0, adjusted until he reads like the sheet once lit
GLOW = '#0A2CFF'        # the light that bleeds through his skin
SHEEN = 0.22
MOUTH = '#1B2FB0'       # how the inside of his mouth reads
EYE = '#0B0C14'
HANDLE = '#33384E'
PAD = '#9FA2F4'        # reads as the spec's #8E8FF2 in the shade and paler in the light, like the sheet
WATER = '#CFE0FF'
SKY = '#E4E4E6'        # neutral, like the app's white pages, so his white gear stays white
SHADOW = '#3A3A3A'

CANVAS, PX_PER_M, GROUND_PX = 480, 273, 40
LENS, SENSOR = 70.0, 36.0
CAM_Z, CAM_TILT = 1.05, 5.0


# --------------------------------------------------------------------------
# Small maths


def clamp(v, lo=0.0, hi=1.0):
    return lo if v < lo else hi if v > hi else v


def mix(a, b, t):
    return a + (b - a) * t


def smoothstep(e0, e1, x):
    t = clamp((x - e0) / (e1 - e0))
    return t * t * (3 - 2 * t)


def np_smooth(e0, e1, x):
    """A softer smoothstep (its curvature is smooth too), for arrays."""
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * t * (t * (t * 6 - 15) + 10)


def smin(a, b, k):
    """The smooth minimum Blender's Math node uses: joins two shapes softly."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def smax(a, b, k):
    return -smin(-a, -b, k)


# --------------------------------------------------------------------------
# Modelling: shapes are distance functions, turned into even quad meshes.


def surface(f, lo, hi, h, relax=6):
    """The surface f(points) = 0 as quads about h across: surface nets, then
    every vertex is slid onto the exact surface."""
    axes = [np.arange(a - 2 * h, b + 3 * h, h) for a, b in zip(lo, hi)]
    grid = np.stack(np.meshgrid(*axes, indexing='ij'), -1)
    shape = grid.shape[:3]
    v = f(grid.reshape(-1, 3)).reshape(shape)
    neg = v < 0
    cells = tuple(s - 1 for s in shape)
    total, count = np.zeros(cells + (3,)), np.zeros(cells)
    corner = [(i, j, k) for i in (0, 1) for j in (0, 1) for k in (0, 1)]

    def at(a, c):
        return a[c[0]:c[0] + cells[0], c[1]:c[1] + cells[1], c[2]:c[2] + cells[2]]

    for c0 in corner:
        for ax in range(3):
            if c0[ax]:
                continue
            c1 = tuple(1 if i == ax else c for i, c in enumerate(c0))
            v0, v1 = at(v, c0), at(v, c1)
            cross = at(neg, c0) != at(neg, c1)
            t = np.where(cross, v0 / np.where(cross, v0 - v1, 1), 0)
            p = np.array(c0, float) + np.eye(3)[ax] * t[..., None]
            total += p * cross[..., None]
            count += cross
    used = count > 0
    index = -np.ones(cells, int)
    index[used] = np.arange(used.sum())
    where = np.argwhere(used)
    verts = np.array([a[0] for a in axes]) + (where + total[used] / count[used][:, None]) * h
    quads = []
    for ax in range(3):
        a, b = (ax + 1) % 3, (ax + 2) % 3
        v0 = np.take(neg, range(shape[ax] - 1), ax)
        v1 = np.take(neg, range(1, shape[ax]), ax)
        e = np.argwhere(v0 != v1)
        e = e[(e[:, a] > 0) & (e[:, b] > 0) & (e[:, a] < shape[a] - 1) & (e[:, b] < shape[b] - 1)]
        flip = v0[e[:, 0], e[:, 1], e[:, 2]]
        da, db = np.eye(3, dtype=int)[a], np.eye(3, dtype=int)[b]
        q = np.stack([index[tuple((e - da - db).T)], index[tuple((e - db).T)],
                      index[tuple(e.T)], index[tuple((e - da).T)]], 1)
        q[~flip] = q[~flip][:, ::-1]
        quads.append(q)
    quads = np.concatenate(quads)
    verts = project(f, verts, h)
    for _ in range(relax):   # even the quads out, keeping them on the surface
        verts = project(f, mix(verts, neighbour_mean(verts, quads), 0.5), h, steps=1)
    return project(f, verts, h), quads


def neighbour_mean(verts, quads):
    edges = np.concatenate([quads[:, [i, (i + 1) % 4]] for i in range(4)])
    total, count = np.zeros_like(verts), np.zeros(len(verts))
    for a, b in ((0, 1), (1, 0)):
        np.add.at(total, edges[:, a], verts[edges[:, b]])
        np.add.at(count, edges[:, a], 1)
    return total / count[:, None]


def gradient(f, p, e=1e-4):
    return np.stack([(f(p + d) - f(p - d)) / (2 * e) for d in np.eye(3) * e], 1)


def project(f, p, h, steps=3):
    for _ in range(steps):
        g = gradient(f, p)
        step = f(p)[:, None] * g / np.maximum((g * g).sum(1), 1e-12)[:, None]
        far = np.linalg.norm(step, axis=1, keepdims=True)
        p = p - step * np.minimum(1, h / np.maximum(far, 1e-12))
    return p


def fit_profile():
    """His half width squared, as a smooth polynomial of t (0 at his top, 1 at
    his underside) through the spec's table."""
    t, w = np.array(PROFILE).T
    basis = np.stack([t * (1 - t) * (2 * t - 1) ** i for i in range(9)], 1)
    c, *_ = np.linalg.lstsq(basis / (2 * w)[:, None], w ** 2 / (2 * w), rcond=None)
    return c


PROFILE_C = fit_profile()


def width2(z):
    """His half width squared at height z, going smoothly negative past his ends."""
    t = (TOP - np.asarray(z, float)) / (TOP - UNDER)
    inner = np.clip(t, 0, 1)
    poly = np.polynomial.polynomial.polyval(2 * inner - 1, PROFILE_C)
    out = np.where(t < 0, t, 0) - np.where(t > 1, t - 1, 0)
    return inner * (1 - inner) * poly + out * np.abs(poly)


def tummy(z):
    """His middle at height z: his tummy sits a little forward, and so does
    his face, with a soft dip between them that parts the light on his forehead
    from the light on his tummy."""
    z = np.asarray(z, float)
    return (-TUMMY * np.exp(-((z - 0.45) / 0.27) ** 2) - 0.012 * np.exp(-((z - 0.985) / 0.075) ** 2)
            + 0.008 * np.exp(-((z - 0.83) / 0.07) ** 2))


def body_f(p):
    """Zero on his body. Scaled to be close to a distance."""
    x, y, z = p.T
    w2 = width2(z)
    return (x * x + ((y - tummy(z)) / DEPTH) ** 2 - w2) / (2 * np.sqrt(np.abs(w2) + 0.02))


def face_point(x, z, out=0.0):
    """The point on his front at (x, z), out metres proud of the skin."""
    x, z = np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float))
    y = tummy(z) - DEPTH * np.sqrt(np.maximum(width2(z) - x * x, 1e-6))
    p = np.stack([x, y, z], -1)
    flat = p.reshape(-1, 3)
    n = gradient(body_f, flat)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return p + n.reshape(p.shape) * np.asarray(out, float)[..., None]


def skin_point(a, z, out=0.0):
    """The point on his body at height z, a radians round from the front toward
    his left, out metres proud of the skin."""
    a, z = np.broadcast_arrays(np.asarray(a, float), np.asarray(z, float))
    w = np.sqrt(np.maximum(width2(z), 1e-6))
    p = np.stack([w * np.sin(a), tummy(z) - DEPTH * w * np.cos(a), z], -1)
    n = gradient(body_f, p.reshape(-1, 3))
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    return p + n.reshape(p.shape) * np.asarray(out, float)[..., None]


def sit_shape(p):
    """How far each point of his body at rest moves out when he sits: his tummy
    rounds out in front and his seat spreads. Returns the moves."""
    n = gradient(body_f, p)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    z = p[:, 2]
    front = np.clip(-n[:, 1], 0, 1) ** 1.5
    belly = 0.060 * np.exp(-((z - 0.67) / 0.17) ** 2) * front
    seat = 0.022 * np.exp(-((z - 0.23) / 0.13) ** 2)
    return n * belly[:, None] + n * (1, 1, 0) * seat[:, None]


def capsule(p, a, b, ra, rb):
    """A round bar from a to b, going from radius ra to rb."""
    a, b = np.array(a), np.array(b)
    ab = b - a
    u = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - u[:, None] * ab, axis=1) - mix(ra, rb, u * u * (3 - 2 * u))


def arm_f(p):
    """One arm along +x from his shoulder at 0, thumb toward -y. It keeps its
    thickness right to the end: a round mitten, with a small nub of a thumb
    split off by a short notch."""
    wrist, tip = UPPER_ARM + FOREARM, UPPER_ARM + FOREARM + HAND
    q = p * (1, 1, 1.06)                    # a touch flatter than it's wide
    x = q[:, 0]
    r = ARM_R[2]
    tube = capsule(q, (0, 0, 0), (wrist - 0.02, 0, 0), ARM_R[0], ARM_R[1])
    mitten = capsule(q, (wrist - 0.07, 0.004, 0), (tip - r, 0.024, 0), ARM_R[1] - 0.004, r)
    thumb = capsule(q, (wrist - 0.05, -0.052, 0), (tip - 0.070, -0.079, 0), 0.056, 0.036)
    return smin(smin(tube, mitten, 0.05), thumb, mix(0.080, 0.018, np_smooth(wrist - 0.01, tip - 0.050, x)))


def leg_f(p):
    """One leg from his hip down, round the z axis, with its foot flat on the
    ground and its toes toward -y."""
    x, y, z = p.T
    top = HIP[2]
    t = np.clip(z, ANKLE_Z - 0.02, top)
    r = LEG_R - 0.007 * np_smooth(0.24, 0.10, t)
    tube = np.sqrt(x * x + y * y + (z - t) ** 2) - r
    tube = smax(tube, 0.028 - z, 0.05)
    w, l, h = FOOT
    q = np.abs(np.stack([x / (w / 2 + 0.006), (y + 0.034) / (l / 2 + 0.004)], 1))
    rim = np.sum(q ** 2.3, 1) ** (1 / 2.3)                # a rounded sole, seen from above
    side = (rim - 1) * w / 2
    e = mix(0.021, 0.050, np_smooth(0.0, h, z))           # how round its edges are: crisp below, soft on top
    a, b = side + e, np.abs(z - h / 2) - h / 2 + e
    slab = np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - e
    return smin(tube, slab, 0.085)


# --------------------------------------------------------------------------
# His rest pose: standing, arms hanging relaxed and a little forward.

ARM_LIFT, ARM_AIM, ARM_BEND = 42.0, 12.0, 14.0   # degrees: out from hanging, forward, elbow


def unit(v):
    return Vector(v).normalized()


def arm_rest():
    """The rest line of his left arm: a gentle arc. Returns a function from
    the distance along it to (point, along, thumb side, third axis)."""
    lift, aim = math.radians(ARM_LIFT), math.radians(ARM_AIM)
    along = unit((math.sin(lift) * math.cos(aim), -math.sin(aim), -math.cos(lift) * math.cos(aim)))
    thumb = unit(Vector((0, -1, 0)) - along * along.dot(Vector((0, -1, 0))))
    third = along.cross(-thumb)
    wrist = UPPER_ARM + FOREARM
    turn = math.radians(ARM_BEND) / wrist      # radians a metre, bending toward the thumb
    start = Vector(SHOULDER)

    def at(s):
        a = turn * clamp(s, 0, wrist)
        d = along * math.cos(a) + thumb * math.sin(a)
        t = thumb * math.cos(a) - along * math.sin(a)
        p = start + (along * math.sin(a) + thumb * (1 - math.cos(a))) / turn
        extra = s - clamp(s, 0, wrist)
        return p + d * extra, d, t, third

    return at


def place_arm(p):
    """Points in arm_f's space, onto his left arm's rest line."""
    at = arm_rest()
    out = np.empty_like(p)
    for i, (x, y, z) in enumerate(p):
        c, d, t, n = at(x)
        out[i] = c - t * y + n * z
    return out


BODY_JOINTS = (0.22, 0.46, 0.69, 0.92, TOP)     # hips, spine.01, spine.02, head
SPINE = ('hips', 'spine.01', 'spine.02', 'head')


def body_weights(z):
    """How much each bone of his spine moves a point at height z. Wide, smooth
    overlaps, so he bends like a bean."""
    z = np.asarray(z, float)
    steps = [np_smooth(j - w, j + w, z) for j, w in zip(BODY_JOINTS[1:4], (0.17, 0.17, 0.15))]
    return dict(zip(SPINE, (1 - steps[0], steps[0] - steps[1], steps[1] - steps[2], steps[2])))


def arm_weights(s, side):
    elbow, wrist = UPPER_ARM, UPPER_ARM + FOREARM
    a = np_smooth(elbow - 0.03, elbow + 0.03, s)
    b = np_smooth(wrist - 0.100, wrist + 0.075, s)
    return {f'upper_arm.{side}': 1 - a, f'forearm.{side}': a * (1 - b), f'hand.{side}': a * b}


def leg_weights(z, side):
    knee = (HIP[2] + ANKLE_Z) / 2
    a = np_smooth(knee + 0.04, knee - 0.04, z)
    b = np_smooth(ANKLE_Z + 0.055, ANKLE_Z - 0.012, z)
    return {f'thigh.{side}': 1 - a, f'shin.{side}': np.maximum(a - b, 0), f'foot.{side}': np.minimum(a, b)}


def rest_bones():
    """Every bone: name -> (head, tail, parent, the way its z axis faces)."""
    front = Vector((0, -1, 0))
    z = BODY_JOINTS
    bones = {
        'root': ((0, 0, 0), (0, 0, 0.12), None, front),
        'hips': ((0, 0, z[0]), (0, 0, z[1]), 'root', front),
        'spine.01': ((0, 0, z[1]), (0, 0, z[2]), 'hips', front),
        'spine.02': ((0, 0, z[2]), (0, 0, z[3]), 'spine.01', front),
        'head': ((0, 0, z[3]), (0, 0, z[4]), 'spine.02', front),
    }
    at = arm_rest()
    marks = (0, UPPER_ARM, UPPER_ARM + FOREARM, UPPER_ARM + FOREARM + HAND)
    line = [at(s)[0] for s in marks]
    thumb = [at(s)[2] for s in (UPPER_ARM / 2, UPPER_ARM + FOREARM / 2, marks[3])]
    knee = (HIP[0], -0.010, (HIP[2] + ANKLE_Z) / 2)
    ankle = (HIP[0], 0.0, ANKLE_Z)
    toe = (HIP[0], -0.12, ANKLE_Z)
    for side, s in (('L', 1), ('R', -1)):
        def m(v):
            return Vector((s * v[0], v[1], v[2]))
        # Two helpers that aren't in the spec's list: they pass his body's moves
        # on to his limbs without its squash, which Blender's IK can't follow.
        up = Vector((0, 0, 0.05))
        bones[f'shoulder.{side}'] = (m(line[0]), m(line[0]) + up, 'spine.02', front)
        bones[f'hip.{side}'] = (m(HIP), m(HIP) + up, 'hips', front)
        for i, name in enumerate(('upper_arm', 'forearm', 'hand')):
            parent = f"{('shoulder', 'upper_arm', 'forearm')[i]}.{side}"
            bones[f'{name}.{side}'] = (m(line[i]), m(line[i + 1]), parent, m(thumb[i]))
        bones[f'thigh.{side}'] = (m(HIP), m(knee), f'hip.{side}', front)
        bones[f'shin.{side}'] = (m(knee), m(ankle), f'thigh.{side}', front)
        bones[f'foot.{side}'] = (m(ankle), m(toe), f'shin.{side}', Vector((0, 0, 1)))
        bones[f'ik_hand.{side}'] = (m(line[2]), m(line[3]), 'root', m(thumb[2]))
        bones[f'ik_foot.{side}'] = (m(ankle), m(toe), 'root', Vector((0, 0, 1)))
    # One more helper: it follows his left hand without turning with it, and carries the top of the towel.
    bones['towel'] = (line[2], line[2] + Vector((0, 0, 0.05)), 'root', front)
    return bones


# --------------------------------------------------------------------------
# Blender: small helpers


def rgb(hexstr):
    h = hexstr.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lin(hexstr, alpha=1.0):
    """An sRGB hex colour as the linear RGBA Blender's nodes take."""
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
                 for v in (c / 255 for c in rgb(hexstr))) + (alpha,)


class Graph:
    """A node tree, written as calls: g.add(type, {input: value or socket}, property=...)."""

    def __init__(self, tree):
        self.tree = tree

    def add(self, kind, inputs=None, out=0, **props):
        n = self.tree.nodes.new(kind)
        for k, v in props.items():
            setattr(n, k, v)
        for k, v in (inputs or {}).items():
            sock = n.inputs[k]
            if isinstance(v, bpy.types.NodeSocket):
                self.tree.links.new(v, sock)
            elif isinstance(v, (list, tuple)) and v and isinstance(v[0], bpy.types.NodeSocket):
                for s in v:
                    self.tree.links.new(s, sock)
            else:
                sock.default_value = v
        return n if out is None else n.outputs[out]

    def math(self, op, a, b=0.0, c=0.0, clamp=False):
        n = self.add('ShaderNodeMath', {0: a, 1: b, 2: c}, out=None, operation=op)
        n.use_clamp = clamp
        return n.outputs[0]

    def vec(self, op, a, b=(0, 0, 0), scale=None):
        n = self.add('ShaderNodeVectorMath', {0: a, 1: b}, out=None, operation=op)
        if scale is not None:
            if isinstance(scale, bpy.types.NodeSocket):
                self.tree.links.new(scale, n.inputs['Scale'])
            else:
                n.inputs['Scale'].default_value = scale
        return n.outputs['Value' if op in ('LENGTH', 'DISTANCE', 'DOT_PRODUCT') else 'Vector']

    def smooth(self, value, lo, hi, a=0.0, b=1.0):
        """A smoothstep from a at lo to b at hi."""
        return self.add('ShaderNodeMapRange', {'Value': value, 'From Min': lo, 'From Max': hi, 'To Min': a, 'To Max': b},
                        interpolation_type='SMOOTHERSTEP')

    def named(self, name, kind='FLOAT'):
        n = self.add('GeometryNodeInputNamedAttribute', {'Name': name}, out=None, data_type=kind)
        return n.outputs['Attribute']


def new_mesh(name, verts, faces, materials=(), smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(map(float, v)) for v in verts], [], [tuple(map(int, f)) for f in faces])
    if smooth:
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
    for m in materials:
        me.materials.append(m)
    me.update()
    return me


def add_nodes(ob, name, tree, **values):
    """A geometry nodes modifier, with its inputs set by name."""
    mod = ob.modifiers.new(name, 'NODES')
    mod.node_group = tree
    for item in tree.interface.items_tree:
        if item.in_out == 'INPUT' and item.name in values:
            getattr(mod.properties.inputs, item.identifier).value = values[item.name]
    return mod


def drive_input(mod, name, rig, control):
    """Let one of his controls set a node modifier's input."""
    drive(getattr(mod.properties.inputs, input_id(mod, name)), 'value', rig, control, control)


def input_id(mod, name):
    return next(i.identifier for i in mod.node_group.interface.items_tree if i.name == name and i.in_out == 'INPUT')


def set_weights(ob, weights, start=0):
    """Vertex groups from arrays: {bone: one weight a vertex, from vertex start}."""
    for bone, w in weights.items():
        vg = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
        for i, x in enumerate(np.atleast_1d(w)):
            if x > 1e-4:
                vg.add([start + i], float(x), 'REPLACE')


# --------------------------------------------------------------------------
# His skeleton


UNSCALED = ('shoulder', 'hip', 'shin', 'forearm', 'hand')    # bones that don't take on their parent's scale


def build_rig(col):
    data = bpy.data.armatures.new('Josh_rig')
    rig = bpy.data.objects.new('Josh_rig', data)
    col.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for name, (head, tail, parent, face) in rest_bones().items():
        b = data.edit_bones.new(name)
        b.head, b.tail = head, tail
        b.align_roll(face)
        if parent:
            b.parent = data.edit_bones[parent]
            b.use_connect = name.split('.')[0] in ('forearm', 'hand', 'shin')
        b.use_deform = name.split('.')[0] not in ('shoulder', 'hip', 'ik_hand', 'ik_foot')
        if name.split('.')[0] in UNSCALED:
            b.inherit_scale = 'NONE'                  # his limbs keep their size when his body squashes
        if name.split('.')[0] in ('upper_arm', 'forearm'):
            b.bbone_segments = 10                     # his arms bend in a curve, like noodles
            b.bbone_x = b.bbone_z = 0.02
    bpy.ops.object.mode_set(mode='OBJECT')
    data.display_type = 'BBONE'
    rig.show_in_front = True
    for pb in rig.pose.bones:
        pb.rotation_mode = 'QUATERNION'
        kind, _, side = pb.name.partition('.')
        if kind == 'forearm' or kind == 'shin':
            c = pb.constraints.new('IK')
            c.target, c.subtarget = rig, f"{'ik_hand' if kind == 'forearm' else 'ik_foot'}.{side}"
            c.chain_count = 2
            c.use_stretch = True
            pb.ik_stretch = pb.parent.ik_stretch = 0.05
        elif kind == 'hand':
            c = pb.constraints.new('COPY_ROTATION')
            c.target, c.subtarget = rig, f'ik_hand.{side}'
            c.target_space = c.owner_space = 'POSE'
        elif kind == 'foot':                          # his foot is always where its control is
            c = pb.constraints.new('COPY_TRANSFORMS')
            c.target, c.subtarget = rig, f'ik_foot.{side}'
            c.target_space = c.owner_space = 'POSE'
        elif kind == 'towel':
            c = pb.constraints.new('COPY_LOCATION')
            c.target, c.subtarget = rig, 'hand.L'
            c.target_space = c.owner_space = 'POSE'
    return rig


# --------------------------------------------------------------------------
# His skin. The mesh holds five closed shapes: his body, arms and legs, each on
# its own bones. After the skeleton has posed them, the 'Josh skin' nodes join
# them into one closed skin with a soft blend at every shoulder and hip, so the
# joins are made afresh in every pose and can't pinch, however he's bent or
# squashed.

PARTS = ('body', 'arm.L', 'arm.R', 'leg.L', 'leg.R')
VOXEL = 0.0075


def build_parts():
    """The five shapes: (vertices, quads, weights, joint, the joint's bone)."""
    parts = []
    v, q = surface(body_f, (-0.51, -0.52, UNDER), (0.51, 0.47, TOP), 0.017)
    parts.append((v, q, body_weights(v[:, 2]), None, None))
    length = UPPER_ARM + FOREARM + HAND
    v, q = surface(arm_f, (-0.15, -0.15, -0.15), (length, 0.15, 0.15), 0.009)
    along = v[:, 0].copy()
    placed = place_arm(v)
    for side, s in (('L', 1), ('R', -1)):
        parts.append((placed * (s, 1, 1), q if s > 0 else q[:, ::-1], arm_weights(along, side),
                      Vector(SHOULDER) * Vector((s, 1, 1)), f'upper_arm.{side}'))
    v, q = surface(leg_f, (-0.16, -0.20, 0.0), (0.16, 0.16, HIP[2] + LEG_R), 0.011)
    for side, s in (('L', 1), ('R', -1)):
        parts.append((v * (s, 1, 1) + (s * HIP[0], 0, 0), q if s > 0 else q[:, ::-1], leg_weights(v[:, 2], side),
                      Vector(HIP) * Vector((s, 1, 1)), f'thigh.{side}'))
    return parts


def skin_nodes():
    """The 'Josh skin' geometry nodes."""
    tree = bpy.data.node_groups.new('Josh skin', 'GeometryNodeTree')
    tree.is_modifier = True
    face = tree.interface
    face.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
    face.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
    for name, value, text in (('Voxel', VOXEL, 'How fine the skin is, in metres. Halve it for close-ups'),
                              ('Shoulder blend', 0.085, 'How softly his arms flow into his body'),
                              ('Hip blend', 0.090, 'How softly his legs flow into his body')):
        s = face.new_socket(name, in_out='INPUT', socket_type='NodeSocketFloat')
        s.default_value, s.description = value, text
    s = face.new_socket('Sit', in_out='INPUT', socket_type='NodeSocketFloat')
    s.description = 'At 1, whatever would sink below the ground settles flat on it'
    s = face.new_socket('Glass', in_out='INPUT', socket_type='NodeSocketFloat')
    s.description = 'Presses his front flat against a pane, which comes closer up to 1'
    face.new_socket('Mouth', in_out='INPUT', socket_type='NodeSocketObject')
    face.new_socket('Material', in_out='INPUT', socket_type='NodeSocketMaterial')
    g = Graph(tree)
    inp = g.add('NodeGroupInput', out=None).outputs
    posed, voxel = inp['Geometry'], inp['Voxel']
    band = g.add('FunctionNodeFloatToInt', {0: g.math('DIVIDE', 0.110, voxel)}, rounding_mode='CEILING')

    part = g.named('part', 'INT')
    grids, meshes = [], []
    for i, _ in enumerate(PARTS):
        pick = g.add('FunctionNodeCompare', out=None, data_type='INT', operation='EQUAL')
        a, b = [s for s in pick.inputs if s.enabled and s.type == 'INT']
        tree.links.new(part, a)
        b.default_value = i
        piece = g.add('GeometryNodeSeparateGeometry', {'Geometry': posed, 'Selection': pick.outputs[0]}, domain='FACE')
        meshes.append(piece)
        grids.append(g.add('GeometryNodeMeshToSDFGrid', {'Mesh': piece, 'Voxel Size': voxel, 'Band Width': band}))

    here = g.add('GeometryNodeInputPosition')
    where = g.add('GeometryNodeInputPosition')

    def soft(i, amount, reach):
        """How soft limb i's blend is: full at its joint, and by reach metres away
        just enough for a clean crease, so a hand on his tummy never melts into it."""
        joint = g.add('GeometryNodeSampleIndex', {'Geometry': posed, 'Value': where,
                                                  'Index': g.add('FunctionNodeInputInt', integer=i - 1)},
                      data_type='FLOAT_VECTOR', domain='POINT')
        near = g.smooth(g.vec('DISTANCE', here, joint), 0.10, reach, 1.0, 0.25)
        n = g.add('GeometryNodeFieldToGrid', {'Topology': grids[i]}, out=None, data_type='FLOAT')
        n.grid_items.new('FLOAT', 'Blend')
        tree.links.new(g.math('MULTIPLY', near, amount), n.inputs[1])
        return n.outputs[0]

    body = grids[0]
    pieces = [g.math('SMOOTH_MIN', body, grids[i], soft(i, inp['Shoulder blend'], 0.36)) for i in (1, 2)]
    lower = body
    for i in (3, 4):
        lower = g.math('SMOOTH_MIN', lower, grids[i], soft(i, inp['Hip blend'], 0.40))
    whole = g.add('GeometryNodeSDFGridBoolean', {'Grid 2': pieces + [lower] + grids}, operation='UNION')
    skin = g.add('GeometryNodeGridToMesh', {'Grid': whole, 'Threshold': 0.0})
    even = g.add('GeometryNodeBlurAttribute', {'Value': here, 'Iterations': 5}, data_type='FLOAT_VECTOR')
    skin = g.add('GeometryNodeSetPosition', {'Geometry': skin, 'Position': even})
    low = g.add('ShaderNodeSeparateXYZ', {0: here}, out='Z')
    lift = g.math('SQRT', g.math('MULTIPLY_ADD', low, low, 0.018 ** 2))
    lift = g.math('MULTIPLY', g.math('SUBTRACT', lift, low), g.math('MULTIPLY', inp['Sit'], 0.5))
    skin = g.add('GeometryNodeSetPosition', {'Geometry': skin, 'Offset': g.add('ShaderNodeCombineXYZ', {'Z': lift})})
    skin = g.add('GeometryNodeSetPosition', {'Geometry': skin, 'Offset': against_glass(g, inp['Glass'])})
    skin = press_mouth(g, skin, meshes[0], inp['Mouth'])
    skin = g.add('GeometryNodeSetShadeSmooth', {'Geometry': skin, 'Shade Smooth': True})
    skin = g.add('GeometryNodeSetMaterial', {'Geometry': skin, 'Material': inp['Material']})
    g.add('NodeGroupOutput', {0: skin}, out=None)
    return tree


GLASS_FAR, GLASS_NEAR = 0.62, 0.20     # how far the pane is in front of his middle, at glass 0 and 1


def against_glass(g, glass, proud=0.0):
    """How far to move a point back so it stays behind the pane of glass."""
    past = g.math('ADD', g.add('ShaderNodeSeparateXYZ', {0: g.add('GeometryNodeInputPosition')}, out='Y'),
                  g.math('MULTIPLY_ADD', glass, GLASS_NEAR - GLASS_FAR, GLASS_FAR))
    back = g.math('SUBTRACT', g.math('SQRT', g.math('MULTIPLY_ADD', past, past, 0.055 ** 2)), past)
    back = g.math('MULTIPLY_ADD', back, 0.5, -proud)
    return g.add('ShaderNodeCombineXYZ', {'Y': g.math('MULTIPLY', back, g.math('MULTIPLY', glass, 10.0, clamp=True))})


def glass_nodes():
    """The same press for his eyes and what he wears, kept just proud of his skin."""
    tree = bpy.data.node_groups.get('Josh glass')
    if not tree:
        tree = bpy.data.node_groups.new('Josh glass', 'GeometryNodeTree')
        tree.is_modifier = True
        tree.interface.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
        tree.interface.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
        tree.interface.new_socket('Glass', in_out='INPUT', socket_type='NodeSocketFloat')
        g = Graph(tree)
        inp = g.add('NodeGroupInput', out=None).outputs
        g.add('NodeGroupOutput', {0: g.add('GeometryNodeSetPosition', {'Geometry': inp['Geometry'],
              'Offset': against_glass(g, inp['Glass'], 0.004)})}, out=None)
    return tree


def press_mouth(g, skin, body, mouth):
    """Press his mouth into the skin: find how far each point is from the mouth's
    outline (measured on his face at rest, so it follows him), make the skin
    finer there, and push the inside in. 'mouth' tells the material where it is."""
    link = g.tree.links.new
    outline = g.add('GeometryNodeObjectInfo', {'Object': mouth}, out='Geometry', transform_space='ORIGINAL')
    here = g.add('GeometryNodeInputPosition')
    rest = g.add('GeometryNodeSampleNearestSurface', {'Mesh': body, 'Value': g.named('rest', 'FLOAT_VECTOR'),
                                                      'Sample Position': here}, data_type='FLOAT_VECTOR')
    at = g.add('ShaderNodeSeparateXYZ', {0: rest}, out=None).outputs
    flat = g.add('ShaderNodeCombineXYZ', {'X': at['X'], 'Z': at['Z']})
    edge, fill = (g.add('GeometryNodeProximity', {'Geometry': outline, 'Sample Position': flat}, out='Distance',
                        target_element=kind) for kind in ('EDGES', 'FACES'))
    inside = g.math('LESS_THAN', fill, 1e-5)
    far = g.math('MULTIPLY', edge, g.math('MULTIPLY_ADD', inside, -2.0, 1.0))        # below zero inside
    far = g.math('ADD', far, g.math('GREATER_THAN', at['Y'], -0.05))                 # only on his front

    near = g.add('GeometryNodeSeparateGeometry', {'Geometry': skin, 'Selection': g.math('LESS_THAN', far, 0.034)},
                 out=None, domain='FACE').outputs
    border = g.add('GeometryNodeInputMeshEdgeNeighbors')
    border = g.add('GeometryNodeFieldOnDomain', {'Value': g.math('COMPARE', border, 1.0, 0.1)},
                   data_type='FLOAT', domain='EDGE')
    fine = g.add('GeometryNodeSubdivisionSurface', {'Mesh': near['Selection'], 'Level': 2, 'Edge Crease': border,
                                                    'Vertex Crease': g.math('MULTIPLY', border, 8.0, clamp=True)})
    fine = g.add('GeometryNodeStoreNamedAttribute', {'Geometry': fine, 'Name': 'mouth', 'Value': g.math('MULTIPLY', far, -1.0)},
                 data_type='FLOAT', domain='POINT')
    far = g.math('MULTIPLY', g.named('mouth'), -1.0)
    deep = g.math('MAXIMUM', g.math('MULTIPLY', far, -1.0), 0.0)
    shallow = g.math('SUBTRACT', 1.0, g.math('MINIMUM', g.math('DIVIDE', deep, 0.0125), 1.0))
    push = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, g.math('POWER', shallow, 2.2)), -0.038)   # steep sides, a flat floor
    lip = g.math('DIVIDE', g.math('SUBTRACT', far, 0.0055), 0.0042)
    lip = g.math('MULTIPLY', g.math('EXPONENT', g.math('MULTIPLY', g.math('MULTIPLY', lip, lip), -1.0)), 0.0007)
    lip = g.math('MULTIPLY', lip, g.math('GREATER_THAN', far, 0.0))
    normal = g.add('GeometryNodeInputNormal')
    fine = g.add('GeometryNodeSetPosition', {'Geometry': fine, 'Offset': g.vec('SCALE', normal, scale=g.math('ADD', push, lip))})
    whole = g.add('GeometryNodeJoinGeometry', {'Geometry': [near['Inverted'], fine]})
    return g.add('GeometryNodeMergeByDistance', {'Geometry': whole, 'Distance': 1e-5})


def build_skin(col, rig, material, mouth):
    parts = build_parts()
    verts = [[tuple(j) for _, _, _, j, _ in parts if j is not None]]     # the joints first, as loose points
    faces, part, start = [], [], len(verts[0])
    for i, (v, q, _, _, _) in enumerate(parts):
        verts.append(v)
        faces.append(q + start)
        part += [i] * len(q)
        start += len(v)
    verts = np.concatenate(verts)
    me = new_mesh('Josh_skin', verts, np.concatenate(faces), [material])
    me.attributes.new('part', 'INT', 'FACE').data.foreach_set('value', part)
    me.attributes.new('rest', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', verts.ravel())
    ob = bpy.data.objects.new('Josh_skin', me)
    col.objects.link(ob)
    for i, (_, _, _, _, bone) in enumerate([p for p in parts if p[3] is not None]):
        set_weights(ob, {bone: [1.0]}, i)
    first = start = sum(p[3] is not None for p in parts)
    for v, _, w, _, _ in parts:
        set_weights(ob, w, start)
        start += len(v)
    sat = verts.copy()
    sat[first:first + len(parts[0][0])] += sit_shape(parts[0][0])
    add_keys(ob, {'sit': sat})
    drive(ob.data.shape_keys.key_blocks['sit'], 'value', rig, 'sit', 'sit')
    ob.parent = rig
    ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
    mod = add_nodes(ob, 'Skin', skin_nodes(), Material=material, Mouth=mouth)
    drive_input(mod, 'Sit', rig, 'sit')
    drive_input(mod, 'Glass', rig, 'glass')
    return ob


# --------------------------------------------------------------------------
# His controls: custom properties on the skeleton, and the drivers that listen.

CONTROL_NOTES = {
    'look_x': 'Eyes slide toward the camera\'s right (1) or left (-1)',
    'look_y': 'Eyes slide up (1) or down (-1)',
    'blink': 'Eyes close', 'eyes_happy': 'Thick arches', 'eyes_shut': 'Asleep',
    'eyes_squeeze': '> <', 'eyes_wide': 'Alarmed',
    'eyes_big': 'Extra: large white eyes with a black pupil that follows look_x and look_y',
    'mouth_smile': 'A smile', 'mouth_laugh': 'An open laugh', 'mouth_sad': 'Turned down', 'mouth_oh': 'Round',
    'brows_sad': 'Sad upper lids', 'brows_firm': 'Determined upper lids',
    'tear': '0 is no tear; it wells up, then rolls down his cheek to 1. Past 1 it dries up, gone by 1.2',
    'sweat': '0 is no drop; it swells at his temple, then rolls down to 1. Past 1 it dries up, gone by 1.2',
    'gear_headband': 'Show the headband', 'gear_headphones': 'Show the headphones',
    'sit': 'Extra, for sitting: his tummy rounds out, his seat spreads and his skin settles flat on the ground',
    'glass': 'Extra: presses his front flat against a pane of glass, 20 cm in front of his middle at 1',
    'gear_dumbbell': 'Show the dumbbell in his left hand', 'gear_towel': 'Show the towel in his left hand (sitting)',
    'gear_sunglasses': 'Extra: show the sunglasses',
}


def add_controls(rig):
    for k, note in CONTROL_NOTES.items():
        rig[k] = 0.0
        lo, hi = -1.0 if k.startswith('look') else 0.0, 1.2 if k in ('tear', 'sweat') else 1.0
        rig.id_properties_ui(k).update(min=lo, max=hi, soft_min=lo, soft_max=1.0, description=note)


def drive(owner, path, rig, expression, *names):
    """Drive a value from his controls. The expressions are simple enough for
    Blender to run them without Python, so they work with scripts switched off."""
    d = owner.driver_add(path).driver
    for n in names:
        v = d.variables.new()
        v.name = n
        v.targets[0].id = rig
        v.targets[0].data_path = f'["{n}"]'
    d.expression = expression


def show_when(ob, rig, control):
    for path in ('hide_render', 'hide_viewport'):
        drive(ob, path, rig, f'{control} < 0.5', control)


# --------------------------------------------------------------------------
# His face. Each eye is one small glossy shape with a shape key for every look.

def ball(rings, around):
    """A unit ball with its poles at x = -1 and 1: (points, faces)."""
    a = np.linspace(-1, 1, rings + 1)[1:-1] * np.pi / 2
    b = np.arange(around) * TAU / around
    r = np.repeat(np.cos(a), around)
    p = np.stack([np.repeat(np.sin(a), around), r * np.tile(np.cos(b), len(a)), r * np.tile(np.sin(b), len(a))], 1)
    faces = []
    for j in range(around):
        k = (j + 1) % around
        for i in range(0, (len(a) - 1) * around, around):
            faces.append((i + j, i + around + j, i + around + k, i + k))
        end = (len(a) - 1) * around
        faces += [(len(p), j, k), (len(p) + 1, end + k, end + j)]
    return np.concatenate([p, [(-1, 0, 0), (1, 0, 0)]]), faces


def stroke(p, line, thick, proud, base, upright=False):
    """The ball drawn out into a thick rounded line. line(s) is its middle and
    thick(s) its half thickness, for s from -1 to 1."""
    x, y, z = p.T
    if upright:
        x, y = y, x
    t = np.arcsin(np.clip(x, -1, 1)) * 2 / np.pi
    r = np.sqrt(np.maximum(1 - x * x, 1e-12))
    w, o = np.where(r > 1e-5, y / r, 0), np.where(r > 1e-5, z / r, 0)
    core = 0.74                                    # the rest of the ball makes the round ends
    s = np.clip(t / core, -1, 1)
    cap = np.clip((np.abs(t) - core) / (1 - core), 0, 1) * np.pi / 2
    e = 1e-3
    d = line(np.minimum(s + e, 1)) - line(np.maximum(s - e, -1))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    n = np.stack([-d[:, 1], d[:, 0]], 1)
    h = thick(s)
    uv = line(s) + d * (np.sign(t) * np.sin(cap) * h)[:, None] + n * (w * h * np.cos(cap))[:, None]
    return np.column_stack([uv, base + proud * o * np.cos(cap)])


def eye_looks(p):
    """Every shape of one eye, as (away from his nose, up, out) from its middle."""
    x, y, z = p.T
    a, b = EYE_W / 2, EYE_H / 2
    open_ = np.column_stack([x * a, y * b, z * 0.0190 - 0.0025])
    looks = {'open': open_}

    def arc(half, sag):
        """A bow half either side of the middle, sag high (or low, if below 0)."""
        def line(s):
            q = s * math.asin(min(1, 2 * half * abs(sag) / (half * half + sag * sag)) if abs(sag) < half else 1)
            r = (half * half + sag * sag) / (2 * abs(sag))
            return np.column_stack([r * np.sin(q), math.copysign(1, sag) * (r * np.cos(q) - r + abs(sag) / 2)])
        return line

    looks['happy'] = stroke(p, arc(0.0305, 0.0205), lambda s: mix(0.0118, 0.0088, np.abs(s) ** 1.5), 0.0120, 0.0005)
    looks['shut'] = stroke(p, arc(0.0340, -0.0150), lambda s: mix(0.0072, 0.0052, s * s), 0.0080, 0.0)
    looks['blink'] = stroke(p, arc(0.0340, -0.0070), lambda s: mix(0.0072, 0.0052, s * s), 0.0080, 0.0)

    def chevron(s):                                # its point toward his nose
        return np.column_stack([0.052 * (np.sqrt(s * s + 0.03) - 0.62), s * 0.0270])

    looks['squeeze'] = stroke(p, chevron, lambda s: mix(0.0100, 0.0080, s * s), 0.0110, 0.0005, upright=True)
    looks['wide'] = open_ * (1.15, 1.20, 1.15)

    def lid(edge):
        """The eye with a lid cut across it at height edge(across)."""
        r = np.sqrt(np.maximum(1 - x * x, 1e-12))
        low, top = -b * r, smin(b * r, edge(x), 0.012)
        v = low + (top - low) * np.where(r > 1e-5, y / r + 1, 1) / 2
        return np.column_stack([x * a, np.where(r > 1e-5, v, 0), open_[:, 2]])

    # x runs from his nose (-1) outward (1)
    looks['sad'] = lid(lambda q: 0.0155 - 0.0145 * q)
    looks['firm'] = lid(lambda q: 0.0155 + 0.0135 * q)
    return looks


SHUT = ('eyes_happy', 'eyes_shut', 'eyes_squeeze', 'blink')
OPEN = f"max(0, 1 - ({' + '.join(SHUT)}))"        # 1 with his eyes open, 0 when anything closes them


def build_eyes(col, rig, mats):
    """His small black eyes. With eyes_big they turn into the pupils of large white ones."""
    p, faces = ball(36, 32)
    looks = eye_looks(p)
    for side, s in (('L', 1), ('R', -1)):
        def place(q, dx=0.0, dy=0.0):
            return face_point(s * (EYE_X + q[:, 0]) + dx, EYE_Z + q[:, 1] + dy, q[:, 2])

        def on_white(q, dx=0.0, dy=0.0):
            """Points on the big white: across and up from its middle, and how proud of it."""
            u, v = q[:, 0] + dx, q[:, 1] + dy
            return face_point(s * EYE_X + u, BIG_Z + v, white_dome(u, v) + q[:, 2])

        rest = place(looks['open'])
        ob = skinned(col, rig, f'Josh_eye.{side}', rest, faces, mats['eye'], body_weights(rest[:, 2]))
        keys = {k: place(v) for k, v in looks.items() if k != 'open'}
        keys['look_x'] = place(looks['open'], dx=0.022)
        keys['look_y'] = place(looks['open'], dy=0.018)
        pupil = p * (s * PUPIL_W / 2, PUPIL_H / 2, 0.0045)
        keys.update(big=on_white(pupil), big_x=on_white(pupil, dx=GAZE_X), big_y=on_white(pupil, dy=GAZE_Y))
        add_keys(ob, keys)
        k = ob.data.shape_keys.key_blocks
        for key, control in (('happy', 'eyes_happy'), ('shut', 'eyes_shut'), ('squeeze', 'eyes_squeeze'), ('blink', 'blink')):
            drive(k[key], 'value', rig, f"{control} / max(1, {' + '.join(SHUT)})", *SHUT)
        for key, control in (('wide', 'eyes_wide'), ('sad', 'brows_sad'), ('firm', 'brows_firm')):
            drive(k[key], 'value', rig, f'{control} * (1 - eyes_big) * {OPEN}', control, 'eyes_big', *SHUT)
        drive(k['big'], 'value', rig, f'eyes_big * {OPEN}', 'eyes_big', *SHUT)
        for way in 'xy':
            k[f'look_{way}'].slider_min = k[f'big_{way}'].slider_min = -1
            k[f'big_{way}'].relative_key = k['big']
            drive(k[f'look_{way}'], 'value', rig, f'look_{way} * (1 - eyes_big)', f'look_{way}', 'eyes_big')
            drive(k[f'big_{way}'], 'value', rig, f'look_{way} * eyes_big * {OPEN}', f'look_{way}', 'eyes_big', *SHUT)
        ob['big'] = 0.0                                   # the material turns its own soft highlight off with this
        drive(ob, '["big"]', rig, 'eyes_big', 'eyes_big')

        # The white, and the one highlight that sits on the pupil.
        full = on_white(np.column_stack([p[:, 0] * BIG_W / 2, p[:, 1] * BIG_H / 2, np.where(p[:, 2] < 0, p[:, 2] * 0.010, 0)]))
        tiny = face_point(s * EYE_X + p[:, 0] * .004, BIG_Z + p[:, 1] * .004, p[:, 2] * .002 - .012)
        line = face_point(s * EYE_X + p[:, 0] * BIG_W * .4, EYE_Z + p[:, 1] * .004, p[:, 2] * .002 - .012)
        white = skinned(col, rig, f'Josh_white.{side}', full, faces, mats['eye white'], body_weights(full[:, 2]))
        add_keys(white, {'gone': tiny, 'closed': line})
        k = white.data.shape_keys.key_blocks
        drive(k['gone'], 'value', rig, '1 - eyes_big', 'eyes_big')
        drive(k['closed'], 'value', rig, f'eyes_big * (1 - {OPEN})', 'eyes_big', *SHUT)
        dot = np.column_stack([p[:, 0] * .0078 + .0095, p[:, 1] * .0092 + .0140, p[:, 2] * .0022 + .0040])
        glint = skinned(col, rig, f'Josh_glint.{side}', on_white(dot), faces, mats['glint'], body_weights(full[:, 2]))
        add_keys(glint, {'gone': tiny, 'big_x': on_white(dot, dx=GAZE_X), 'big_y': on_white(dot, dy=GAZE_Y)})
        k = glint.data.shape_keys.key_blocks
        drive(k['gone'], 'value', rig, f'1 - eyes_big * {OPEN}', 'eyes_big', *SHUT)
        for way in 'xy':
            k[f'big_{way}'].slider_min = -1
            drive(k[f'big_{way}'], 'value', rig, f'look_{way} * eyes_big * {OPEN}', f'look_{way}', 'eyes_big', *SHUT)
        for part in (white, glint):
            for path in ('hide_render', 'hide_viewport'):
                drive(part, path, rig, 'eyes_big < 0.005', 'eyes_big')


def white_dome(u, v):
    """How far a big white eye stands proud of his face, u across and v up from its middle."""
    return 0.026 * np.sqrt(np.maximum(1 - (2 * u / BIG_W) ** 2 - (2 * v / BIG_H) ** 2, 0)) - 0.006


def skinned(col, rig, name, verts, faces, material, weights):
    """A mesh that moves with his bones."""
    v = np.asarray(verts, float)
    faces = [tuple(int(i) for i in f) for f in faces]
    # Faces must look outward: check with the volume they enclose.
    volume = sum(np.dot(v[f[0]], np.cross(v[f[i]], v[f[i + 1]])) for f in faces for i in range(1, len(f) - 1))
    if volume < 0:
        faces = [f[::-1] for f in faces]
    ob = bpy.data.objects.new(name, new_mesh(name, v, faces, [material]))
    col.objects.link(ob)
    if isinstance(weights, str):
        weights = {weights: np.ones(len(v))}
    set_weights(ob, weights)
    ob.parent = rig
    ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
    drive_input(add_nodes(ob, 'Glass', glass_nodes()), 'Glass', rig, 'glass')
    return ob


def add_keys(ob, keys):
    ob.shape_key_add(name='Basis')
    for name, v in keys.items():
        k = ob.shape_key_add(name=name)
        k.data.foreach_set('co', np.asarray(v, float).ravel())


# His mouth: an outline on his face at rest. The first list runs along the top
# from his right corner (the camera's left) to his left, the second back along
# the bottom.
MOUTHS = {
    'line': (((-.0265, .0005), (-.017, .0040), (0, .0052), (.017, .0040), (.0265, .0005)),
             ((.017, -.0058), (0, -.0082), (-.017, -.0058))),
    'smile': (((-.0470, .0120), (-.0390, .0125), (-.021, .0015), (0, -.0025), (.021, .0015), (.0390, .0125), (.0470, .0120)),
              ((.0445, .0010), (.025, -.0165), (0, -.0225), (-.025, -.0165), (-.0445, .0010))),
    'laugh': (((-.0590, .0060), (-.0515, .0185), (-.0365, .0185), (0, .0105), (.0365, .0185), (.0515, .0185), (.0590, .0060)),
              ((.0520, -.0170), (.0310, -.0375), (0, -.0450), (-.0310, -.0375), (-.0520, -.0170))),
    'sad': (((-.0310, -.0080), (-.0200, .0048), (0, .0105), (.0200, .0048), (.0310, -.0080)),
            ((.0245, -.0095), (.0140, -.0022), (0, .0008), (-.0140, -.0022), (-.0245, -.0095))),
    'oh': (((-.0250, -.0060), (-.0180, .0160), (0, .0250), (.0180, .0160), (.0250, -.0060)),
           ((.0180, -.0290), (0, -.0380), (-.0180, -.0290))),
}


def mouth_outline(name, n=40):
    """A smooth closed outline: n points along the top, then n along the bottom."""
    top, bottom = MOUTHS[name]
    loop = np.array(top + bottom, float)
    m, fine = len(loop), 24
    t = np.arange(m * fine) / fine
    i, f = t.astype(int), (t % 1)[:, None]
    a, b, c, d = (loop[(i + k) % m] for k in (-1, 0, 1, 2))
    path = 0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3)
    path = np.concatenate([path, path[:1]])
    out = []
    for lo, hi in ((0, (len(top) - 1) * fine), ((len(top) - 1) * fine, m * fine)):
        part = path[lo:hi + 1]
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(part, axis=0), axis=1))])
        q = np.linspace(0, s[-1], n, endpoint=False)
        out.append(np.stack([np.interp(q, s, part[:, k]) for k in (0, 1)], 1))
    p = np.concatenate(out)
    return np.column_stack([p[:, 0], np.zeros(len(p)), p[:, 1] + MOUTH_Z])


def build_mouth(col, rig):
    """The outline the skin nodes press in. It isn't drawn itself."""
    line = mouth_outline('line')
    ob = bpy.data.objects.new('Josh_mouth', new_mesh('Josh_mouth', line, [tuple(range(len(line)))], smooth=False))
    col.objects.link(ob)
    ob.parent = rig
    ob.hide_render = True
    ob.display_type = 'WIRE'
    add_keys(ob, {k: mouth_outline(k) for k in MOUTHS if k != 'line'})
    names = [f'mouth_{k}' for k in MOUTHS if k != 'line']
    for k in MOUTHS:
        if k != 'line':
            drive(ob.data.shape_keys.key_blocks[k], 'value', rig, f"mouth_{k} / max(1, {' + '.join(names)})", *names)
    return ob


# --------------------------------------------------------------------------
# Drops: a tear and a sweat drop. Each is one drop with a shape key for each
# place on its way down his face.


def drop_shape(rings=26, around=24):
    """A drop with its tip up: (points, faces), 1 wide and 1 tall, its back at 0."""
    p, faces = ball(rings, around)
    q = np.arccos(np.clip(p[:, 0], -1, 1))        # 0 at the tip
    r = np.sin(q) * np.sin(q / 2) ** 1.5
    round_ = np.hypot(p[:, 1], p[:, 2])
    k = np.where(round_ > 1e-6, r / np.maximum(round_, 1e-6), 0) / r.max() / 2
    return np.column_stack([p[:, 1] * k, p[:, 0] / 2, p[:, 2] * k]), faces


def build_drop(col, rig, control, path, size, material):
    """path: where the drop is (x on his face, z) at the top, halfway and at the end."""
    unit, faces = drop_shape()

    def place(at, k=1.0, out=0.0, long=1.0):
        a0 = math.asin(at[0] / math.sqrt(float(width2(at[1]))))
        w, h, d = size
        z = at[1] + unit[:, 1] * h * k * long
        return skin_point(a0 + unit[:, 0] * w * k / np.sqrt(np.maximum(width2(z), 0.01)), z, unit[:, 2] * d * k * 2 + out)

    top, mid, end = path
    keys = {'top': place(top), 'mid': place(mid, 1.0, long=1.06), 'end': place(end), 'gone': place(end, 0.03, -0.015)}
    rest = place((top[0], top[1] + 0.012), 0.03, -0.015)
    ob = skinned(col, rig, f'Josh_{control}', rest, faces, material, body_weights(np.full(len(rest), mid[1])))
    add_keys(ob, keys)
    c = control
    k = ob.data.shape_keys.key_blocks
    for key, e in (('top', f'min({c} / 0.15, (0.55 - {c}) / 0.4)'), ('mid', f'min(({c} - 0.15) / 0.4, (1 - {c}) / 0.45)'),
                   ('end', f'min(({c} - 0.55) / 0.45, (1.2 - {c}) / 0.2)'), ('gone', f'({c} - 1) / 0.2')):
        drive(k[key], 'value', rig, f'max(0, min(1, {e}))', c)
    for path_ in ('hide_render', 'hide_viewport'):
        drive(ob, path_, rig, f'{c} < 0.005', c)
    return ob


def build_drops(col, rig, material):
    build_drop(col, rig, 'tear', ((-.150, 1.012), (-.172, .965), (-.184, .910)), (.045, .073, .019), material)
    build_drop(col, rig, 'sweat', ((-.262, 1.130), (-.276, 1.050), (-.298, .960)), (.038, .070, .018), material)
    # The tears that well up along the lower lids: a pale rim peeping out from under each eye.
    p, faces = ball(24, 24)
    verts, all_faces = [], []
    for s in (1, -1):
        q = np.column_stack([s * (EYE_X + .0065 + p[:, 0] * .0270), EYE_Z - .0160 + p[:, 1] * .0270])
        verts.append(face_point(q[:, 0], q[:, 1], p[:, 2] * .0042))
        all_faces += [tuple(i + (0 if s > 0 else len(p)) for i in (f if s > 0 else f[::-1])) for f in faces]
    full = np.concatenate(verts)
    small = np.concatenate([face_point(s * EYE_X + q[:, 0] * .01, EYE_Z + q[:, 1] * .01, q[:, 2] * .004 - .012)
                            for s, q in ((1, p), (-1, p))])
    ob = skinned(col, rig, 'Josh_wells', small, all_faces, material, body_weights(full[:, 2]))
    add_keys(ob, {'full': full})
    drive(ob.data.shape_keys.key_blocks['full'], 'value', rig, 'max(0, min(1, tear / 0.12, (1.2 - tear) / 0.2)) * (1 - blink)', 'tear', 'blink')
    for path in ('hide_render', 'hide_viewport'):
        drive(ob, path, rig, 'tear < 0.005', 'tear')


# --------------------------------------------------------------------------
# Gear


def revolve(profile, around=72):
    """(along x, radius) points spun round the x axis, closed at both ends."""
    n = len(profile)
    a = np.arange(around) * TAU / around
    v = [(x, r * math.cos(t), r * math.sin(t)) for x, r in profile for t in a]
    f = [(i * around + j, i * around + (j + 1) % around, (i + 1) * around + (j + 1) % around, (i + 1) * around + j)
         for i in range(n - 1) for j in range(around)]
    v += [(profile[0][0], 0, 0), (profile[-1][0], 0, 0)]
    for j in range(around):
        f += [(len(v) - 2, (j + 1) % around, j), (len(v) - 1, (n - 1) * around + j, (n - 1) * around + (j + 1) % around)]
    return np.array(v), f


def puck(thick, radius, edge, steps=9, dome=0.0):
    """The profile of a disc with rounded edges, middle at 0."""
    h = thick / 2
    a = np.linspace(0, np.pi / 2, steps)
    rise = [(-h - dome * (1 - (q / (radius - edge)) ** 2), q) for q in np.linspace(0.12, 0.96, 6) * (radius - edge)]
    left = rise + [(-h + edge - edge * math.cos(t), radius - edge + edge * math.sin(t)) for t in a]
    return left + [(-x, r) for x, r in left[::-1]]


def sweep(path, across, up, wide, thick, power=2.6, around=28):
    """A soft-cornered strip along a path. across and up are its axes at each
    point; wide and thick its half sizes there."""
    n = len(path)
    t = np.arange(around) * TAU / around
    c = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / power)
    k = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / power)
    v = (path[:, None] + across[:, None] * (c[None] * wide[:, None])[..., None]
         + up[:, None] * (k[None] * thick[:, None])[..., None]).reshape(-1, 3)
    f = [(i * around + j, i * around + (j + 1) % around, (i + 1) * around + (j + 1) % around, (i + 1) * around + j)
         for i in range(n - 1) for j in range(around)]
    f += [tuple(range(around))[::-1], tuple(range((n - 1) * around, n * around))]
    return v, f


def joined(pieces):
    """Several (points, faces) as one."""
    v, f, start = [], [], 0
    for p, q in pieces:
        v.append(np.asarray(p, float))
        f += [tuple(i + start for i in face) for face in q]
        start += len(p)
    return np.concatenate(v), f


def outward(p, f):
    """The same faces, turned to look out of the shape they close."""
    p = np.asarray(p, float)
    volume = sum(np.dot(p[q[0]], np.cross(p[q[i]], p[q[i + 1]])) for q in f for i in range(1, len(q) - 1))
    return p, (f if volume > 0 else [q[::-1] for q in f])


def weave(ob, points):
    """Where the towelling's loops go: a place in metres for every vertex."""
    ob.data.attributes.new('weave', 'FLOAT_VECTOR', 'POINT').data.foreach_set('vector', np.asarray(points, float).ravel())


def build_headband(col, rig, material):
    """A thick towelling band round his forehead, higher in front."""
    n, m = 176, 30
    a = np.arange(n) * TAU / n
    t = np.arange(m) * TAU / m
    c, k = np.cos(t), np.sin(t)
    high = 0.0610 * np.sign(c) * np.abs(c) ** (2 / 3.4)              # along his skin
    out = 0.0155 * np.sign(k) * np.abs(k) ** (2 / 2.4) * (1 - 0.14 * c)      # a little fuller at its lower hem
    A, H = np.meshgrid(a, high, indexing='ij')
    mid = 1.170 + 0.067 * np.cos(A)
    v = skin_point(A, mid + H, np.broadcast_to(out, A.shape) + 0.0095).reshape(-1, 3)
    f = [(i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j)
         for i in range(n) for j in range(m)]
    ob = skinned(col, rig, 'Josh_headband', v, f, material, body_weights((mid + H).ravel()))
    weave(ob, v)
    show_when(ob, rig, 'gear_headband')
    return ob


def build_headphones(col, rig, mats):
    """Pads and shells over where his ears would be, and an arc over his head."""
    z0 = 1.050
    r0 = math.sqrt(float(width2(z0)))
    tilt = math.radians(9)                                          # the cups lean in with his head
    pads, whites = [], []
    for s in (1, -1):
        def put(profile, at, ry, rz):
            v, f = revolve(profile, 64)
            v = v * (1, ry, rz)
            x = v[:, 0] + at
            p = np.column_stack([s * (r0 - 0.012 + x * math.cos(tilt) - v[:, 2] * math.sin(tilt)), v[:, 1] + 0.004,
                                 z0 + v[:, 2] * math.cos(tilt) + x * math.sin(tilt)])
            return outward(p, f)

        pads.append(put(puck(0.074, 0.125, 0.034), 0.034, 0.86, 1.02))
        whites.append(put(puck(0.052, 0.103, 0.022, dome=0.004), 0.088, 0.86, 1.0))
    q = np.radians(np.linspace(-79, 79, 131))
    rx, rz, zc = 0.398, 0.318, 1.098
    path = np.column_stack([rx * np.sin(q), np.full(len(q), 0.004), zc + rz * np.cos(q)])
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    up = np.column_stack([-d[:, 2], np.zeros(len(q)), d[:, 0]])
    across = np.tile((0.0, 1.0, 0.0), (len(q), 1))
    b = np.abs(np.degrees(q))
    thick = mix(0.0225, 0.0120, np_smooth(56.5, 58.5, b))           # padded on top, slim arms at the ends
    wide = mix(0.0370, 0.0290, np_smooth(56.5, 58.5, b))
    whites.append(outward(*sweep(path, across, up, wide, thick, 2.8)))
    for name, parts, mat in (('Josh_headphone_pads', pads, mats['pad']), ('Josh_headphones', whites, mats['white'])):
        v, f = joined(parts)
        ob = bpy.data.objects.new(name, new_mesh(name, v, f, [mat]))
        col.objects.link(ob)
        set_weights(ob, {'head': np.ones(len(v))})
        ob.parent = rig
        ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
        show_when(ob, rig, 'gear_headphones')


# The dumbbell in his left hand's space: x across the palm, y along the hand,
# z toward the thumb.
GRIP = dict(at=(0.0, 0.060, 0.088), turn=(0.0, 0.0, 0.0))


def build_dumbbell(col, rig, mats):
    hand = rig.data.bones['hand.L']
    turn = Euler([math.radians(v) for v in GRIP['turn']]).to_matrix().to_4x4()
    m = hand.matrix_local @ Matrix.Translation(GRIP['at']) @ turn
    half = 0.198                                                    # from its middle to the middle of a plate

    def put(parts):
        v, f = joined(parts)
        return outward(np.array([m @ Vector(p) for p in v]), f)

    plates = [(p + (s * half, 0, 0), f) for s in (1, -1) for p, f in [revolve(puck(0.092, 0.138, 0.027))]]
    bar = revolve(puck(0.42, 0.034, 0.010), 40)
    collars = [(p + (s * (half - 0.062), 0, 0), f) for s in (1, -1) for p, f in [revolve(puck(0.050, 0.042, 0.010), 40)]]
    caps = [(p + (s * (half + 0.062), 0, 0), f) for s in (1, -1) for p, f in [revolve(puck(0.070, 0.041, 0.012), 40)]]
    for name, parts, mat in (('Josh_dumbbell_plates', plates, mats['white']), ('Josh_dumbbell_bar', [bar] + collars + caps, mats['dark'])):
        v, f = put(parts)
        ob = bpy.data.objects.new(name, new_mesh(name, v, f, [mat]))
        col.objects.link(ob)
        set_weights(ob, {'hand.L': np.ones(len(v))})
        ob.parent = rig
        ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
        show_when(ob, rig, 'gear_dumbbell')


# The towel down its length: its left and right edge, its height, and how deep its folds are.
TOWEL_ROWS = ((.366, .398, .486, .004), (.336, .420, .474, .008), (.322, .440, .430, .012), (.314, .452, .370, .016),
              (.302, .458, .300, .020), (.288, .474, .230, .024), (.274, .492, .160, .028), (.264, .508, .095, .030),
              (.262, .522, .040, .024))
TOWEL_FOLDS = (0.5, -0.8, -1.0, 0.7, 0.9, -0.9, -0.7, 0.8, 0.1)              # across it: out toward us below 0
TOWEL_HEM = ((.268, -.505), (.300, -.556), (.352, -.548), (.400, -.592), (.436, -.606),
             (.500, -.566), (.566, -.512), (.622, -.446), (.640, -.392))     # where its end lies on the floor


def build_towel(col, rig, material):
    """A towel hanging from his left hand to the floor. It's shaped in the
    sitting pose, as the sheet has it, then carried back to his rest pose
    through what holds it: the 'towel' bone at the top, the ground below."""
    poser, sitting = Poser(rig), SHEET['sad']['pose']
    _, posed = poser.solve(sitting)
    n = len(TOWEL_FOLDS)
    across = np.linspace(0, 1, n)
    rows = []
    for left, right, z, deep in TOWEL_ROWS:
        row = []
        for u, fold in zip(across, TOWEL_FOLDS):
            q = Vector((mix(left, right, u), -0.455, z))
            while poser.gap(posed, q, sitting['sit']) < 0.020:             # it hangs clear of his tummy
                q.y -= 0.004
            row.append(q + Vector((0, fold * deep, 0)))
        rows.append(np.array(row))
    foot, hem = rows[-1], np.column_stack([TOWEL_HEM, np.full(n, 0.012)])
    ridge = np.maximum(-np.array(TOWEL_FOLDS), 0)
    for t, high in ((0.35, 0.020), (0.72, 0.014), (1.0, 0.0)):               # and lies out along the floor
        q = mix(foot, hem, t)
        q[:, 2] = 0.012 + ridge * high
        rows.append(q)
    v = np.concatenate(rows)
    f = [(i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j) for i in range(len(rows) - 1) for j in range(n - 1)]
    held = np_smooth(0.10, 0.38, v[:, 2])
    move = {b: posed[b] @ poser.rest[b].inverted() for b in ('towel', 'root')}
    back = [(move['towel'] * float(h) + move['root'] * float(1 - h)).inverted() @ Vector(q) for q, h in zip(v, held)]
    ob = bpy.data.objects.new('Josh_towel', new_mesh('Josh_towel', back, f, [material]))
    col.objects.link(ob)
    weave(ob, v)
    set_weights(ob, {'towel': held, 'root': 1 - held})
    ob.parent = rig
    ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
    thick = ob.modifiers.new('Thickness', 'SOLIDIFY')
    thick.thickness, thick.offset = 0.017, 0.0
    soft = ob.modifiers.new('Soft', 'SUBSURF')
    soft.levels = soft.render_levels = 3
    show_when(ob, rig, 'gear_towel')


def build_sunglasses(col, rig, mats):
    """Big rounded dark glasses. Their arms run back along the sides of his head."""
    wide, high, x0, z0 = 0.222, 0.116, 0.148, 1.092
    around, power = 72, 2.7
    t = np.arange(around) * TAU / around
    c = np.sign(np.cos(t)) * np.abs(np.cos(t)) ** (2 / power)
    k = np.sign(np.sin(t)) * np.abs(np.sin(t)) ** (2 / power)
    c = c * (1 + 0.06 * k)                                          # a little wider on top

    def face(s, u, v, out):
        """A point of the glasses: s the side, u away from his nose, v up."""
        x = x0 + u
        flat = face_point(0.16, z0 + 0 * v, 0.0)[..., 1]                # they're flatter than his face
        q = face_point(s * x, z0 + v)
        q[..., 1] = mix(q[..., 1], flat, 0.45)
        return q + np.stack([np.zeros_like(u), -out, np.zeros_like(u)], -1)

    rims, lenses = [], []
    for s in (1, -1):
        # The lens: a shallow dome that fills the rim.
        r = np.linspace(0.06, 1, 12)
        u, v = (r[:, None] * c[None] * (wide / 2 - 0.006)).ravel(), (r[:, None] * k[None] * (high / 2 - 0.006)).ravel()
        dome = np.repeat(0.030 + 0.007 * (1 - r ** 2), around)
        p = np.concatenate([face(s, u, v, dome), face(s, np.zeros(1), np.zeros(1), np.full(1, 0.037))])
        f = [(i * around + j, i * around + (j + 1) % around, (i + 1) * around + (j + 1) % around, (i + 1) * around + j)
             for i in range(len(r) - 1) for j in range(around)] + [(len(p) - 1, (j + 1) % around, j) for j in range(around)]
        lenses.append((p, f if s < 0 else [q[::-1] for q in f]))
        # The rim: a round bar along the lens's edge.
        m = 14
        a = np.arange(m) * TAU / m
        ring = []
        for q in a:
            grow = 0.0085 * math.cos(q)
            ring.append(face(s, c * (wide / 2 + grow), k * (high / 2 + grow), np.full(around, 0.0265 + 0.0125 * math.sin(q))))
        p = np.stack(ring, 1).reshape(-1, 3)
        rims.append(outward(p, [(i * m + j, i * m + (j + 1) % m, ((i + 1) % around) * m + (j + 1) % m, ((i + 1) % around) * m + j)
                                for i in range(around) for j in range(m)]))
        # The arm: from the rim's outer corner back round his head, sinking in at the end.
        start = face(s, np.array([wide / 2 - 0.004]), np.array([0.026]), np.array([0.026]))[0]
        turn = np.linspace(math.asin(min(1.0, (x0 + wide / 2) / math.sqrt(float(width2(z0 + 0.026))))), 1.95, 40)
        path = skin_point(s * turn, z0 + 0.026 + 0.004 * np.cos(turn), np.interp(turn, (turn[0], 1.0, 1.6, 1.95), (0.020, 0.012, 0.010, -0.016)))
        path[:6] = mix(start, path[:6], np_smooth(0, 1, np.arange(6) / 6)[:, None])
        d = np.gradient(path, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        up = np.tile((0.0, 0.0, 1.0), (len(path), 1))
        side = np.cross(d, up)
        rims.append(outward(*sweep(path, up, side, np.full(len(path), 0.0095), np.full(len(path), 0.0070), 2.6, 20)))
    # The bridge.
    x = np.linspace(-(x0 - wide / 2) - 0.004, x0 - wide / 2 + 0.004, 24)
    path = np.column_stack([x, np.interp(np.abs(x), (0, 0.05), (0, 0)) + face(1, np.full(24, -wide / 2), np.full(24, 0.02), np.full(24, 0.0265))[:, 1] - 0.004,
                            z0 + 0.026 + 0.010 * np.cos(x / 0.045 * np.pi / 2)])
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    back = np.tile((0.0, 1.0, 0.0), (24, 1))
    rims.append(outward(*sweep(path, back, np.cross(d, back), np.full(24, 0.0100), np.full(24, 0.0090), 2.2, 20)))
    for side in 'LR':                              # nobody sees his eyes behind them
        for path in ('hide_render', 'hide_viewport'):
            drive(bpy.data.objects[f'Josh_eye.{side}'], path, rig, 'gear_sunglasses > 0.5', 'gear_sunglasses')
    for name, parts, mat in (('Josh_sunglasses', rims, mats['shades']), ('Josh_lenses', lenses, mats['lens'])):
        v, f = joined(parts)
        ob = bpy.data.objects.new(name, new_mesh(name, v, f, [mat]))
        col.objects.link(ob)
        set_weights(ob, {'head': np.ones(len(v))})
        ob.parent = rig
        ob.modifiers.new('Skeleton', 'ARMATURE').object = rig
        show_when(ob, rig, 'gear_sunglasses')


def build_gear(col, rig, mats):
    build_headband(col, rig, mats['towel'])
    build_headphones(col, rig, mats)
    build_dumbbell(col, rig, mats)
    build_towel(col, rig, mats['towel'])
    build_sunglasses(col, rig, mats)


def build_still_props(scene):
    """The mat and the folded towel. They're only in the still of the workout
    pose, so they stay out of the 'Josh' collection."""
    col = link_collection(scene, 'Still props')
    pad, white = (bpy.data.materials[f'Josh {k}'] for k in ('pad', 'towel'))
    # The mat: a slab with round corners, lying behind him.
    wide, long_, high, corner, edge = 0.77, 1.25, 0.028, 0.06, 0.008
    rings, m = [], 10
    for t in np.linspace(0, np.pi / 2, 5):
        rings.append((edge * (1 - math.sin(t)), edge * (1 - math.cos(t))))
    rings += [(i, high - z) for i, z in rings[::-1]]
    v = []
    for inset, z in rings:
        for k, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for a in np.linspace(0, np.pi / 2, m) + k * np.pi / 2:
                r = corner - inset
                v.append((sx * (wide / 2 - corner) + r * math.cos(a), sy * (long_ / 2 - corner) + r * math.sin(a), z))
    n = 4 * m
    f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(len(rings) - 1) for j in range(n)]
    f += [tuple(range(n))[::-1], tuple(range((len(rings) - 1) * n, len(rings) * n))]
    mat = bpy.data.objects.new('Mat', new_mesh('Mat', v, f, [pad]))
    col.objects.link(mat)
    mat.location, mat.rotation_euler = (0.536, 0.915, 0.0), (0, 0, math.radians(42.1))

    # The folded towel: one thick strip wrapped round on itself, in three layers.
    a = np.linspace(-np.pi / 2, -3 * np.pi / 2, 12)[1:-1]
    left = [(0.036 + 0.038 * math.cos(t), 0.056 + 0.038 * math.sin(t)) for t in a]
    right = [(0.196 + 0.0195 * math.cos(t), 0.0745 + 0.0195 * math.sin(t)) for t in a[::-1] + np.pi]
    line = [(x, 0.018) for x in np.linspace(0.212, 0.040, 8)] + left \
        + [(x, 0.094 + 0.003 * math.sin(x * 30)) for x in np.linspace(0.040, 0.192, 8)] + right \
        + [(x, 0.055) for x in np.linspace(0.190, 0.052, 7)]
    path = np.array([(x, 0.0, z) for x, z in line])
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    v, f = sweep(path, np.tile((0.0, 1.0, 0.0), (len(path), 1)), np.column_stack([-d[:, 2], np.zeros(len(d)), d[:, 0]]),
                 np.full(len(path), 0.175), np.full(len(path), 0.0172), 7.0, 56)
    v, f = outward(v, f)
    towel = bpy.data.objects.new('Folded towel', new_mesh('Folded towel', v, f, [white]))
    col.objects.link(towel)
    weave(towel, v)
    lit = white.copy()                             # it lies in his shade, but the sheet has it bright
    bsdf = next(n for n in lit.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Emission Color'].default_value, bsdf.inputs['Emission Strength'].default_value = lin('#F6F6F6'), 0.17
    towel.data.materials[0] = lit
    towel.location, towel.rotation_euler = (-0.615, -0.150, 0.0), (0, 0, math.radians(36))
    return col


# --------------------------------------------------------------------------
# Materials


def principled(name, color, **inputs):
    m = bpy.data.materials.new(name)
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED')
    bsdf.inputs['Base Color'].default_value = lin(color)
    for k, v in inputs.items():
        bsdf.inputs[k.replace('_', ' ')].default_value = v
    m.diffuse_color = lin(color)   # how it looks in Blender's solid view
    return m, Graph(nt), bsdf


def sky_way(side, up):
    """The direction side degrees round to the camera's right and up degrees up."""
    a, e = math.radians(side), math.radians(up)
    return (math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e))


def make_materials():
    skin, g, bsdf = principled('Josh skin', SKIN, Roughness=0.45, Specular_IOR_Level=0.90, Subsurface_Weight=0.18,
                               Subsurface_Radius=(0.45, 0.55, 1.0), Subsurface_Scale=0.03,
                               Sheen_Weight=SHEEN, Sheen_Roughness=0.30)     # the pale, soft-touch edge
    # 'mouth' is how far inside his mouth a point is, in metres.
    inside = g.add('ShaderNodeAttribute', attribute_name='mouth', out='Fac')
    inside = g.smooth(inside, 0.0004, 0.0016)
    color = g.add('ShaderNodeMix', {0: inside, 6: lin(SKIN), 7: lin('#16249A')}, out=2, data_type='RGBA')
    # The light that bounces off him is grey, or his white gear would turn blue beside him.
    bounced = g.add('ShaderNodeLightPath', out='Is Diffuse Ray')
    color = g.add('ShaderNodeMix', {0: bounced, 6: color, 7: lin('#E2E2E4')}, out=2, data_type='RGBA')
    g.tree.links.new(color, bsdf.inputs['Base Color'])
    # Light bleeding through him: his shade stays a clear blue. The gear doesn't see it either.
    bsdf.inputs['Emission Color'].default_value = lin(GLOW)
    glow = g.math('MULTIPLY', g.math('SUBTRACT', 1.0, bounced), g.math('MULTIPLY_ADD', inside, -0.10, 0.13))
    g.tree.links.new(glow, bsdf.inputs['Emission Strength'])
    g.tree.links.new(g.math('MULTIPLY_ADD', inside, -SHEEN, SHEEN), bsdf.inputs['Sheen Weight'])

    eye, g, bsdf = principled('Josh eye', EYE, Roughness=0.30, Specular_IOR_Level=0.22, Emission_Color=lin('#F4F4F6'))
    # One soft highlight, up and to the camera's right, where the key light would be mirrored.
    mirrored = g.vec('DOT_PRODUCT', g.add('ShaderNodeTexCoord', out='Reflection'), sky_way(42, 36))
    glow = g.smooth(mirrored, 0.70, 1.04)
    small = g.add('ShaderNodeAttribute', attribute_type='OBJECT', attribute_name='big', out='Fac')
    small = g.math('MULTIPLY_ADD', small, -0.27, 0.27)       # the pupils of his big eyes have a bright dot instead
    g.tree.links.new(g.math('MULTIPLY', g.math('MULTIPLY', glow, glow), small), bsdf.inputs['Emission Strength'])
    ball_, _, _ = principled('Josh eye white', '#F4F4F4', Roughness=0.30, Specular_IOR_Level=0.35,
                             Emission_Color=lin('#FFFFFF'), Emission_Strength=0.12)
    glint, _, _ = principled('Josh glint', '#FFFFFF', Roughness=0.30, Emission_Color=lin('#FFFFFF'), Emission_Strength=0.75)

    drop, _, _ = principled('Josh drop', WATER, Roughness=0.10, Transmission_Weight=0.50, IOR=1.33,
                            Emission_Color=lin(WATER), Emission_Strength=0.20)
    white, _, _ = principled('Josh white', '#EBEBEB', Roughness=0.5, Subsurface_Weight=0.1, Subsurface_Scale=0.02)
    dark, _, _ = principled('Josh handle', HANDLE, Roughness=0.42)
    pad, _, _ = principled('Josh pad', PAD, Roughness=0.6, Sheen_Weight=0.2)
    shades, _, _ = principled('Josh sunglasses', '#131417', Roughness=0.42, Specular_IOR_Level=0.45)
    lens, _, _ = principled('Josh lens', '#0D0E11', Roughness=0.24, Specular_IOR_Level=0.55)
    return {'skin': skin, 'eye': eye, 'eye white': ball_, 'glint': glint, 'drop': drop, 'white': white, 'dark': dark,
            'pad': pad, 'towel': towelling(), 'shades': shades, 'lens': lens}


def towelling():
    """White towelling: tiny loops, as bumps. weave() says where they go."""
    m, g, bsdf = principled('Josh towel', '#EBEBEA', Roughness=0.95, Sheen_Weight=0.25, Subsurface_Weight=0.15, Subsurface_Scale=0.01)
    at = g.add('ShaderNodeAttribute', attribute_name='weave', out='Vector')
    loops = g.add('ShaderNodeTexVoronoi', {'Vector': at, 'Scale': 150.0, 'Randomness': 0.7}, out='Distance')
    tufts = g.add('ShaderNodeTexNoise', {'Vector': at, 'Scale': 45.0, 'Detail': 2.0}, out=0)
    height = g.math('MULTIPLY_ADD', loops, -1.0, tufts)
    bump = g.add('ShaderNodeBump', {'Strength': 0.55, 'Distance': 0.0040, 'Height': height})
    g.tree.links.new(bump, bsdf.inputs['Normal'])
    return m


# --------------------------------------------------------------------------
# The stage: camera, light, the floor, and his shadow on its own layer


def link_collection(scene, name, parent=None):
    col = bpy.data.collections.new(name)
    (parent or scene.collection).children.link(col)
    return col


def camera_distance():
    """How far back the camera stands, so a metre at his middle is PX_PER_M wide."""
    depth = LENS / SENSOR * CANVAS / PX_PER_M
    tilt = math.radians(CAM_TILT)
    return (depth - (CAM_Z - 0.68) * math.sin(tilt)) / math.cos(tilt)


def add_camera(scene, col):
    data = bpy.data.cameras.new('Camera')
    data.lens, data.sensor_width = LENS, SENSOR
    data.clip_start, data.clip_end = 0.1, 50
    cam = bpy.data.objects.new('Camera', data)
    col.objects.link(cam)
    d, tilt = camera_distance(), math.radians(CAM_TILT)
    cam.location = (0, -d, CAM_Z)
    cam.rotation_euler = (math.radians(90) - tilt, 0, 0)
    scene.camera = cam
    frame(scene)
    return cam


def frame(scene, across=CANVAS / PX_PER_M, at=(0.5, GROUND_PX / CANVAS)):
    """Show a square across metres wide at his depth, with the ground at his
    feet at a point in it (from its lower left corner, 0 to 1). The camera
    stays where it is: only its film grows and slides."""
    cam = scene.camera.data
    d, tilt = camera_distance(), math.radians(CAM_TILT)
    high = (d * math.sin(tilt) - CAM_Z * math.cos(tilt)) / (d * math.cos(tilt) + CAM_Z * math.sin(tilt))
    k = across * PX_PER_M / CANVAS
    cam.sensor_width = SENSOR * k
    cam.shift_x = 0.5 - at[0]
    cam.shift_y = high * LENS / SENSOR / k + 0.5 - at[1]


def build_stage(scene):
    stage = link_collection(scene, 'Stage')
    add_camera(scene, stage)

    def area(name, loc, size, energy, target=(0, 0, 0.7), color=(1, 1, 1)):
        light = bpy.data.lights.new(name, 'AREA')
        light.shape, light.size, light.energy, light.color = 'DISK', size, energy, color
        ob = bpy.data.objects.new(name, light)
        stage.objects.link(ob)
        ob.location = loc
        ob.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
        return ob

    area('Key', (2.80, -1.90, 3.70), 3.8, 138, target=(0, 0, 0.75))
    area('Top', (0.32, -1.20, 5.08), 3.0, 28, target=(0, 0, 0.75))
    area('Fill', (-3.6, -2.2, 2.2), 4.0, 8)
    rim = area('Rim', (0.4, 3.6, 2.9), 3.6, 22, target=(0, 0, 0.8))
    rim.data.use_shadow = False   # or it throws his shadow at the camera

    world = bpy.data.worlds.new('Sky')
    scene.world = world
    bg = next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = lin(SKY)
    # The sky and the floor light him softly but barely mirror in him, or they would grey his shade.
    g = Graph(world.node_tree)
    mirrored = g.add('ShaderNodeLightPath', out='Is Glossy Ray')
    world.node_tree.links.new(g.math('MULTIPLY_ADD', mirrored, -0.44, 0.54), bg.inputs['Strength'])

    white, _, _ = principled('Floor', '#D4D4D6', Roughness=0.9)
    floors = []
    for name in ('Floor', 'Shadow floor'):
        sub = link_collection(scene, name, stage)
        me = new_mesh(name, [(-6, -6, 0), (6, -6, 0), (6, 6, 0), (-6, 6, 0)], [(0, 1, 2, 3)], [white], smooth=False)
        ob = bpy.data.objects.new(name, me)
        sub.objects.link(ob)
        ob.visible_glossy = False
        floors.append(ob)
    floors[1].is_shadow_catcher = True
    return stage


def build_layers(scene):
    """Two render layers, so his shadow can be tinted without touching him:
    'Josh' (the floor only bounces light) and 'Shadow' (he only casts it)."""
    main = scene.view_layers[0]
    main.name = 'Josh'
    shade = scene.view_layers.new('Shadow')

    def find(layer, name):
        todo = [layer.layer_collection]
        while todo:
            c = todo.pop()
            if c.name == name:
                return c
            todo += c.children

    find(main, 'Floor').indirect_only = True
    find(main, 'Shadow floor').exclude = True
    find(shade, 'Floor').exclude = True
    find(shade, 'Josh').indirect_only = True
    shade.use_sky = False          # so his shadow falls to the left, with no halo all round him
    shade.samples = 20
    return main, shade


def render_settings(scene, samples, res=CANVAS, threads=0):
    scene.render.engine = 'CYCLES'
    cy = scene.cycles
    cy.device = 'CPU'
    cy.samples = samples
    cy.use_adaptive_sampling = True
    cy.adaptive_threshold = 0.03 if samples < 64 else 0.015
    cy.use_denoising = True
    cy.denoiser = 'OPENIMAGEDENOISE'
    cy.denoising_input_passes = 'RGB_ALBEDO_NORMAL'
    cy.denoising_prefilter = 'ACCURATE'
    cy.max_bounces = 6
    cy.diffuse_bounces, cy.glossy_bounces, cy.transmission_bounces = 3, 2, 3
    cy.volume_bounces, cy.transparent_max_bounces = 0, 4
    cy.caustics_reflective = cy.caustics_refractive = False
    cy.blur_glossy = 1.0
    cy.sample_clamp_indirect = 5.0
    r = scene.render
    r.resolution_x = r.resolution_y = res
    r.resolution_percentage = 100
    r.film_transparent = True
    r.threads_mode, r.threads = ('FIXED', threads) if threads else ('AUTO', r.threads)
    r.fps = FPS
    r.use_persistent_data = False
    r.image_settings.file_format = 'PNG'
    r.image_settings.color_mode = 'RGBA'
    r.image_settings.color_depth = '8'
    r.image_settings.compression = 15
    scene.view_settings.view_transform = 'Standard'
    scene.view_settings.look = 'None'


def freeze(scene):
    """His skin as it is right now, as a plain mesh to render: the nodes run
    once, not once for every layer and pass. thaw() puts the live one back."""
    live = bpy.data.objects['Josh_skin']
    live.modifiers['Skin'].show_viewport = True
    graph = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(live.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    still = bpy.data.objects.new('Josh_frozen', me)
    still.matrix_world = live.matrix_world
    bpy.data.collections['Josh'].objects.link(still)
    live.hide_render = True
    for m in live.modifiers:
        m.show_render = False
    return still


def thaw(still):
    me = still.data
    bpy.data.objects.remove(still)
    bpy.data.meshes.remove(me)
    live = bpy.data.objects['Josh_skin']
    live.hide_render = False
    for m in live.modifiers:
        m.show_render = True


def render_layer(scene, layer, path):
    """Render one of the two layers alone. The shadow is so soft that half the size will do."""
    for v in scene.view_layers:
        v.use = v.name == layer
    scene.render.resolution_percentage = 50 if layer == 'Shadow' else 100
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def make_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0      # no josh.blend1
    scene = bpy.context.scene
    scene.name = 'Josh'
    mats = make_materials()
    col = link_collection(scene, 'Josh')
    rig = build_rig(col)
    add_controls(rig)
    build_skin(col, rig, mats['skin'], build_mouth(col, rig))
    build_eyes(col, rig, mats)
    build_drops(col, rig, mats['drop'])
    build_gear(col, rig, mats)
    build_stage(scene)
    build_layers(scene)
    return scene, rig


# --------------------------------------------------------------------------
# Posing. A pose is a dict of channels in metres and degrees, easy to read and
# to animate; set_pose turns it into bone transforms.
#
# Body: x, y, z move it; sq squashes it (below 1) or stretches it, keeping its
# volume; flat squashes him from front to back and spreads him a little. lean, tilt and twist turn it from the hips; lean1/2, tilt1/2 and
# twist1/2 bend his spine; nod, cock and turn move his head. Positive is
# forward, toward the camera's right, and turning that way. belly.x/y/z shifts
# his tummy alone. yaw turns all of him, and go.x/y moves all of him, feet too.
#
# Arms: lift (0 hanging, 90 level, 180 up), aim (0 out to the side, 90
# forward), bend at the elbow, sway (which way the elbow bends: 0 forward, 90
# up, -90 down), curl of the hand, thumb (0 on the inside of the bend, 90
# toward his body), long (above 1 it stretches, and thins), and shrug.x/y/z to
# move the shoulder.
#
# Legs: where the foot goes from where it stands (x out, y forward, z up), its
# pitch (toes up), roll (sole outward) and turn (toes out), and hip.x/y/z to
# slide the hip.

REST = {k: 0.0 for k in ('go.x', 'go.y', 'x', 'y', 'z', 'yaw', 'lean', 'tilt', 'twist', 'lean1', 'tilt1', 'twist1',
                         'lean2', 'tilt2', 'twist2', 'nod', 'cock', 'turn', 'belly.x', 'belly.y', 'belly.z')}
REST.update({'sq': 1.0, 'sq1': 1.0, 'sq2': 1.0, 'sqh': 1.0, 'flat': 1.0})
for _s in 'LR':
    REST.update({f'arm.{_s}.{k}': v for k, v in
                 dict(lift=ARM_LIFT, aim=ARM_AIM, bend=ARM_BEND, sway=0.0, curl=0.0, thumb=0.0, long=1.0).items()})
    REST.update({f'shrug.{_s}.{k}': 0.0 for k in 'xyz'})
    REST.update({f'leg.{_s}.{k}': 0.0 for k in ('x', 'y', 'z', 'pitch', 'roll', 'turn')})
    REST.update({f'hip.{_s}.{k}': 0.0 for k in 'xyz'})

CONTROLS = tuple(CONTROL_NOTES)
REST.update({k: 0.0 for k in CONTROLS})


def axes_matrix(x, y, z, at):
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = at
    return m


def unscaled(m):
    """A matrix without its scale or shear, squared up around its y axis: just
    what Blender hands to a bone that doesn't inherit scale."""
    x, y, z = (m.col[i].to_3d().normalized() for i in range(3))
    x, z = (x - y * x.dot(y)).normalized(), (z - y * z.dot(y)).normalized()
    a, b = (z + x).normalized(), (z - x).normalized()
    return Matrix(((a - b).normalized(), y, (a + b).normalized())).transposed()


def spine_basis(lean, tilt, twist, shift=(0, 0, 0), sq=1.0, flat=1.0):
    """One spine bone's own transform. Its axes: x to his left, y up, z forward."""
    r = Euler((math.radians(lean), 0, 0)).to_matrix() @ Euler((0, 0, -math.radians(tilt))).to_matrix() \
        @ Euler((0, math.radians(twist), 0)).to_matrix()
    wide = 1 / math.sqrt(sq)
    out = flat ** -0.26
    m = r.to_4x4() @ Matrix.Diagonal((wide * out, sq * out, wide * flat, 1))
    m.translation = Vector((shift[0], shift[2], shift[1]))    # given as x, forward, up
    return m


class Poser:
    """Works out every bone's transform for a pose, from the rest skeleton."""

    def __init__(self, rig):
        self.rig = rig
        self.rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
        self.parent = {b.name: b.parent.name if b.parent else None for b in rig.data.bones}
        self.length = {b.name: b.length for b in rig.data.bones}
        self.local = {n: (self.rest[p].inverted() @ m if p else m)
                      for n, m in self.rest.items() for p in [self.parent[n]]}

    def solve(self, p):
        """{bone: its matrix_basis}, and {bone: its posed matrix} in the rig's space."""
        basis, posed = {}, {}

        def frame(name):
            """Where a bone would be with nothing done to it."""
            if not self.parent[name]:
                return self.local[name]
            up = posed[self.parent[name]]
            m = up @ self.local[name]
            if name.split('.')[0] in UNSCALED:
                m, at = unscaled(up).to_4x4() @ self.local[name], m.translation
                m.translation = at
            return m

        def put(name, b):
            basis[name], posed[name] = b, frame(name) @ b

        def put_at(name, matrix):
            """Pose a bone at a matrix in the rig's space."""
            put(name, frame(name).inverted() @ matrix)

        put('root', spine_basis(0, 0, p['yaw'], (p['go.x'], p['go.y'], 0)))
        put('towel', Matrix())                         # its constraint does the rest
        q = p['sq']
        put('hips', spine_basis(p['lean'], p['tilt'], p['twist'], (p['x'], p['y'], p['z']), q, p['flat']))
        put('spine.01', spine_basis(p['lean1'], p['tilt1'], p['twist1'],
                                    (p['belly.x'], p['belly.y'], p['belly.z']), p['sq1']))
        back = -Vector((p['belly.x'], p['belly.y'], p['belly.z']))
        put('spine.02', spine_basis(p['lean2'], p['tilt2'], p['twist2'], back, p['sq2'] / p['sq1']))
        put('head', spine_basis(p['nod'], p['cock'], p['turn'], sq=p['sqh'] / p['sq2']))

        chest = unscaled(posed['spine.02'])
        X, U, F = (chest.col[i] for i in range(3))       # his left, up and forward
        for side, s in (('L', 1), ('R', -1)):
            for name in ('shoulder', 'hip'):
                part = 'shrug' if name == 'shoulder' else 'hip'
                put(f'{name}.{side}', Matrix.Translation((s * p[f'{part}.{side}.x'], p[f'{part}.{side}.z'],
                                                          p[f'{part}.{side}.y'])))
            a = {k: math.radians(p[f'arm.{side}.{k}']) for k in ('lift', 'aim', 'bend', 'sway', 'curl', 'thumb')}
            out = X * (s * math.cos(a['aim'])) + F * math.sin(a['aim'])
            d1 = out * math.sin(a['lift']) - U * math.cos(a['lift'])
            up = U * math.sin(a['lift']) + out * math.cos(a['lift'])
            fore = X * (-s * math.sin(a['aim'])) + F * math.cos(a['aim'])
            b1 = fore * math.cos(a['sway']) + up * math.sin(a['sway'])
            d2 = d1 * math.cos(a['bend']) + b1 * math.sin(a['bend'])
            b2 = b1 * math.cos(a['bend']) - d1 * math.sin(a['bend'])
            d3 = d2 * math.cos(a['curl']) + b2 * math.sin(a['curl'])
            b3 = b2 * math.cos(a['curl']) - d2 * math.sin(a['curl'])
            # The thumb's side, carried back up the arm without twisting it.
            c, w = math.cos(a['thumb']), s * math.sin(a['thumb'])
            thumbs = [b * c + d.cross(b) * w for b, d in ((b1, d1), (b2, d2), (b3, d3))]
            at = posed[f'shoulder.{side}'].translation
            for name, d, t in zip(('upper_arm', 'forearm', 'hand'), (d1, d2, d3), thumbs):
                k = 1.0 if name == 'hand' else p[f'arm.{side}.long']
                name = f'{name}.{side}'
                m = axes_matrix(d.cross(t), d, t, at) @ Matrix.Diagonal((k ** -0.6, k, k ** -0.6, 1))
                put_at(name, m)
                at = at + d * self.length[name] * k
            put_at(f'ik_hand.{side}', m)

            f = {k: p[f'leg.{side}.{k}'] for k in ('x', 'y', 'z', 'pitch', 'roll', 'turn')}
            r = Euler((0, 0, math.radians(s * f['turn']))).to_matrix() \
                @ Euler((math.radians(-f['pitch']), 0, 0)).to_matrix() \
                @ Euler((0, math.radians(-s * f['roll']), 0)).to_matrix()
            rest = self.rest[f'ik_foot.{side}']
            m = r.to_4x4() @ rest.to_3x3().to_4x4()
            m.translation = rest.translation + Vector((s * f['x'], -f['y'], f['z']))
            foot = posed['root'] @ self.rest['root'].inverted() @ m
            put_at(f'ik_foot.{side}', foot)
            self.leg(side, posed[f'hip.{side}'].translation, foot.translation, unscaled(posed['hips']).col[2], put_at)
            put_at(f'foot.{side}', foot)
        posed['towel'] = posed['towel'].copy()
        posed['towel'].translation = posed['hand.L'].translation
        return basis, posed

    def leg(self, side, hip, ankle, front, put_at):
        """Thigh and shin from his hip to his ankle: the knee gives forward when
        they're close, and both stretch when they're far."""
        a, b = self.length[f'thigh.{side}'], self.length[f'shin.{side}']
        line = ankle - hip
        reach = line.length
        along = line / reach
        front = (front - along * front.dot(along)).normalized()
        stretch = max(1.0, reach / (0.999 * (a + b)))
        a, b = a * stretch, b * stretch
        x = (reach * reach + a * a - b * b) / (2 * reach)
        knee = hip + along * x + front * math.sqrt(max(a * a - x * x, 0.0))
        for name, start, end in (('thigh', hip, knee), ('shin', knee, ankle)):
            d = (end - start).normalized()
            z = (front - d * front.dot(d)).normalized()
            m = axes_matrix(d.cross(z), d, z, start) @ Matrix.Diagonal((1, stretch, 1, 1))
            put_at(f'{name}.{side}', m)

    def gap(self, posed, q, sit=0.0):
        """How far a point is from his body's skin in a pose; below 0 it's inside."""
        move = [posed[b] @ self.rest[b].inverted() for b in SPINE]
        z = 0.7
        for _ in range(12):                       # find where on his resting body that is
            w = [float(v) for v in body_weights(z).values()]
            m = sum((a * x for a, x in zip(move[1:], w[1:])), move[0] * w[0])
            at = m.inverted() @ q
            if abs(at.z - z) < 1e-5:
                break
            z = mix(z, at.z, 0.8)
        at = np.array([at])
        return float(body_f(at)[0] - sit * np.linalg.norm(sit_shape(at)[0]))

    def hand_gap(self, posed, side, sit=0.0):
        """How far his hand is from his body: below 0 it sinks in."""
        hand = posed[f'hand.{side}']
        balls = (((0, 0.020, -0.012), 0.104), ((0, 0.063, -0.024), 0.092), ((0, 0.085, 0.079), 0.036))
        return min(self.gap(posed, hand @ Vector(at), sit) - r for at, r in balls)


def set_pose(rig, poser, p):
    """Put a pose on him: his bones and his controls."""
    basis, posed = poser.solve(p)
    for name, b in basis.items():
        rig.pose.bones[name].matrix_basis = b
    for k in CONTROLS:
        if k in rig:
            rig[k] = float(p[k])
    rig.update_tag()
    return posed


def pose(**changes):
    """The rest pose with some channels changed: pose(yaw=20, arm_L_lift=90)
    or pose(**{'arm.L.lift': 90}). 'arm_' alone sets both arms."""
    p = dict(REST)
    for k, v in changes.items():
        if k in REST:
            p[k] = v
            continue
        dotted = k.replace('_', '.')
        if dotted in REST:
            p[dotted] = v
            continue
        kind, _, channel = dotted.partition('.')
        both = [f'{kind}.{s}.{channel}' for s in 'LR']
        if both[0] not in REST:
            raise KeyError(k)
        for name in both:
            p[name] = v
    return p


# --------------------------------------------------------------------------
# The sheet's four poses: where each tile is in the sheet, where the ground
# under him is in the tile, how many of its pixels make a metre, and his pose.

TILE = 889
SHEET = {
    'workout': dict(tile=(74, 74), at=(421.9, 706), scale=392, pose=pose(
                  yaw=25.7, nod=1, cock=-1.1, turn=3.6,
                  arm_L_lift=60.9, arm_L_aim=33.1, arm_L_bend=62.5, arm_L_sway=68.4, arm_L_curl=35.4, arm_L_thumb=-34, arm_L_long=1.094, shrug_L_x=0.076, shrug_L_y=0.095, shrug_L_z=-0.018,
                  arm_R_lift=44, arm_R_aim=5, arm_R_bend=19.7, arm_R_curl=22, arm_R_thumb=75,
                  leg_L_turn=8,
                  leg_R_turn=8,
                  gear_headband=1, gear_dumbbell=1, sweat=0.5)),
    'happy': dict(tile=(1037, 74), at=(441.1, 734.9), scale=392, pose=pose(
                  z=0.111, yaw=6.4, lean=-6.8, tilt=0.1, nod=-0.8, cock=-2.1, turn=-3.6,
                  arm_L_lift=111.2, arm_L_aim=5, arm_L_bend=30.8, arm_L_sway=107.5, arm_L_curl=18.3, shrug_L_x=0.011, shrug_L_z=-0.005,
                  arm_R_lift=111.7, arm_R_aim=5, arm_R_bend=33.2, arm_R_sway=95, arm_R_curl=7, shrug_R_x=-0.036, shrug_R_z=-0.067,
                  leg_L_x=0.143, leg_L_y=0.02, leg_L_z=0.175, leg_L_pitch=28, leg_L_roll=31.6, leg_L_turn=6,
                  leg_R_x=0.055, leg_R_y=-0.136, leg_R_z=0.173, leg_R_pitch=-32.6, leg_R_roll=15.4, leg_R_turn=27.9,
                  eyes_happy=1, mouth_laugh=1)),
    'sad': dict(tile=(74, 1037), at=(396.8, 677), scale=415.6, pose=pose(
                  z=-0.12, yaw=41.7, lean=3.5, lean1=8.2, tilt1=0.5, lean2=9.3, tilt2=-0.5, nod=-9.5, cock=2.3, turn=-18.3, sq=0.972, sq1=0.97, sq2=1.051,
                  arm_L_lift=91.3, arm_L_aim=92.8, arm_L_bend=42.6, arm_L_sway=-12, arm_L_curl=30.7, arm_L_thumb=-42.3, arm_L_long=1.274, shrug_L_x=-0.014, shrug_L_y=0.172, shrug_L_z=-0.029,
                  arm_R_lift=84.9, arm_R_aim=56.2, arm_R_bend=38.4, arm_R_sway=-5.1, arm_R_curl=79.5, arm_R_thumb=-70.6, arm_R_long=1.255, shrug_R_x=0.006, shrug_R_y=0.072, shrug_R_z=-0.027,
                  leg_L_x=0.192, leg_L_y=0.415, leg_L_z=0.041, leg_L_pitch=88, leg_L_turn=14, hip_L_x=0.09, hip_L_y=0.1, hip_L_z=-0.02,
                  leg_R_x=0.14, leg_R_y=0.402, leg_R_z=0.116, leg_R_pitch=88, leg_R_turn=-5, hip_R_x=-0.012, hip_R_y=0.1, hip_R_z=-0.02,
                  mouth_sad=1, brows_sad=1, tear=0.6, sit=1, gear_towel=1)),
    'dance': dict(tile=(1037, 1037), at=(442, 697.1), scale=392, pose=pose(
                  x=0.05, yaw=10.8, lean=-2.7, tilt=-7.1, tilt1=-0.8, tilt2=-0.2, nod=-1.9, cock=-3.2, turn=-2.3,
                  arm_L_lift=104.6, arm_L_aim=5, arm_L_bend=33, arm_L_sway=84.3, arm_L_curl=21.7, shrug_L_x=0.039, shrug_L_z=-0.052,
                  arm_R_lift=66.3, arm_R_aim=8, arm_R_bend=8.8, arm_R_sway=-111.3, arm_R_curl=9.8, arm_R_thumb=5, shrug_R_x=-0.038, shrug_R_z=-0.048,
                  leg_L_x=0.2, leg_L_y=0.045, leg_L_z=0.08, leg_L_pitch=36, leg_L_roll=30.9, leg_L_turn=8.3,
                  leg_R_x=-0.042, leg_R_turn=2,
                  mouth_laugh=0.9, gear_headphones=1)),
}


# --------------------------------------------------------------------------
# Moving. A move is a dict of channels: a number for one that stays put, an
# array with a value for every frame for one that moves. The helpers below work
# on such arrays, and all of them loop.


def loop(n, *keys):
    """A smooth loop of n frames through (frame, value) keys. It never
    overshoots a key, and it's flat at every peak and dip."""
    t, v = (np.array(q, float) for q in zip(*sorted(keys)))
    t, v = np.concatenate([t - n, t, t + n]), np.concatenate([v, v, v])
    h, d = np.diff(t), np.diff(v) / np.diff(t)
    m = np.zeros(len(t))
    for i in range(1, len(t) - 1):
        if d[i - 1] * d[i] > 0:
            a, b = 2 * h[i] + h[i - 1], h[i] + 2 * h[i - 1]
            m[i] = (a + b) / (a / d[i - 1] + b / d[i])
    f = np.arange(n, dtype=float)
    i = np.clip(np.searchsorted(t, f, 'right') - 1, 0, len(t) - 2)
    u, k = (f - t[i]) / h[i], h[i]
    return (v[i] * (1 + 2 * u) * (1 - u) ** 2 + m[i] * k * u * (1 - u) ** 2
            + v[i + 1] * u * u * (3 - 2 * u) - m[i + 1] * k * u * u * (1 - u))


def swell(n, times=1, start=0.0):
    """A sine that goes round times in n frames, from 0 upward at frame start."""
    return np.sin(TAU * times * (np.arange(n) - start) / n)


def late(a, frames):
    """The same loop, some frames later."""
    n = len(a)
    return np.interp((np.arange(n) - frames) % n, np.arange(n + 1), np.append(a, a[0]))


def spring(a, hz=2.6, damp=0.35, hold=0):
    """Where a weight on a spring goes when what holds it moves like a: it comes
    late and swings past. hold adds still frames first, for a move that doesn't loop."""
    a = np.concatenate([np.full(hold, a[0]), a])
    w, w0 = TAU * np.fft.rfftfreq(len(a), 1 / FPS), TAU * hz
    return np.fft.irfft(np.fft.rfft(a) * w0 ** 2 / (w0 ** 2 - w ** 2 + 2j * damp * w0 * w), len(a))[hold:]


def jiggle(m, much=1.0, hz=3.2, damp=0.28):
    """His tummy settles a beat late: it trails behind every move of his body."""
    n = max(len(np.atleast_1d(v)) for v in m.values())
    for way, k, most in (('x', 0.30, 0.020), ('y', 0.30, 0.020), ('z', 0.42, 0.026)):
        a = np.broadcast_to(np.asarray(m.get(way, 0.0), float), n)
        lag = (spring(a, hz, damp) - a) * k * much
        m[f'belly.{way}'] = m.get(f'belly.{way}', 0.0) + most * np.tanh(lag / most)
    return m


def reach(out, ahead, up, elbow=(0.45, -0.60, -0.65)):
    """An arm that puts the middle of his hand somewhere: metres out to its
    side, ahead and up from his shoulder. elbow is the way the elbow points.
    Too far away, and the arm stretches."""
    a, b = UPPER_ARM, FOREARM + 0.060
    to = np.stack(np.broadcast_arrays(*(np.asarray(v, float) for v in (out, ahead, up))))
    far = np.linalg.norm(to, axis=0)
    long_ = np.maximum(1.0, far / (0.985 * (a + b)))
    a, b, way = a * long_, b * long_, to / far
    e = np.stack(np.broadcast_arrays(*(np.asarray(v, float) for v in elbow), far)[:3])
    e = e - way * (e * way).sum(0)
    e /= np.linalg.norm(e, axis=0)
    c = np.clip((a * a + far * far - b * b) / (2 * a * far), -1, 1)
    d1 = way * c + e * np.sqrt(1 - c * c)
    d2 = (to - d1 * a) / b
    bend = np.arccos(np.clip((d1 * d2).sum(0), -1, 1))
    b1 = (d2 - d1 * np.cos(bend)) / np.maximum(np.sin(bend), 1e-6)
    lift, aim = np.arccos(np.clip(-d1[2], -1, 1)), np.arctan2(d1[1], d1[0])
    fore = np.stack([-np.sin(aim), np.cos(aim), np.zeros_like(aim)])
    high = np.stack([np.cos(aim) * np.cos(lift), np.sin(aim) * np.cos(lift), np.sin(lift)])
    sway = np.arctan2((b1 * high).sum(0), (b1 * fore).sum(0))
    return {'lift': np.degrees(lift), 'aim': np.degrees(aim), 'bend': np.degrees(bend), 'sway': np.degrees(sway), 'long': long_}


def part(name, **channels):
    """Channels of one limb: part('arm.L', lift=90) is {'arm.L.lift': 90}."""
    return {f'{name}.{k}': v for k, v in channels.items()}


def move_splat(n):
    """He hits the glass face first, spreads, wobbles like jelly and stays there."""
    f = np.arange(n, dtype=float)
    fade = np.exp(-np.maximum(f - 2, 0) / 3.2)
    ring = fade * np.cos(TAU * (f - 2) / 5.0)                    # 1 at the hardest squash, frame 2, then in and out
    side = fade * np.sin(TAU * (f - 2) / 4.4) * (f > 2)           # and a wobble from side to side
    press = np.interp(f, (0, 1, 2), (0.30, 0.80, 1.0))
    squash = press * (0.76 + 0.24 * ring)
    late_ = np.interp(f - 1.1, f, press * (0.80 + 0.30 * ring), left=0.05)                  # his limbs arrive late
    m = dict(y=0.03, x=0.012 * side, z=0.060 - 0.050 * squash, flat=1 - 0.50 * squash, sq=1.045 - 0.105 * press - 0.095 * ring * (f > 0),
             glass=np.clip(0.46 + 0.48 * squash, 0, 1), cock=4 * side, tilt=2.5 * side,
             eyes_squeeze=1.0, mouth_oh=np.clip(0.62 + 0.38 * ring, 0.45, 1.0))
    for s, t in (('L', 1), ('R', -1)):
        m.update(part(f'arm.{s}', lift=mix(88, 134, late_) + 6 * side * t, aim=mix(-24, 9, np.minimum(late_, 1)), bend=mix(38, 16, late_), sway=80,
                      curl=mix(24, -8, late_)))
        m.update(part(f'shrug.{s}', y=0.02))
        m.update(part(f'leg.{s}', x=mix(0.02, 0.285, late_) + 0.012 * side * t, y=0.02, z=mix(0.05, 0.105, late_), pitch=-58, roll=mix(10, 58, late_),
                      turn=mix(6, 34, late_)))
        m.update(part(f'hip.{s}', x=0.07 * late_))
    return m


def stride(n, keys, start=0.0):
    """One foot's path: keys are (part of the cycle, forward, up, toes up)."""
    keys = [((k[0] * n + start) % n, *k[1:]) for k in keys]
    return {name: loop(n, *((k[0], k[i]) for k in keys)) for i, name in ((1, 'y'), (2, 'z'), (3, 'pitch'))}


def move_run(n):
    """Runs on the spot: heavy, bouncy steps with his arms pumping."""
    step = n // 2
    m = dict(yaw=60.0, z=0.022 + np.tile(loop(step, (0, .010), (1.8, -.030), (4.6, .045), (6.2, .072)), 2),
             sq=np.tile(loop(step, (0, 1.02), (2.0, .925), (4.8, 1.045), (6.4, 1.03)), 2),
             lean=np.tile(loop(step, (0, 9), (2.4, 13), (6, 8.5)), 2), lean1=2, nod=np.tile(loop(step, (0.6, -8), (3.2, -2), (6.8, -9)), 2),
             turn=-17, look_x=-0.35, mouth_smile=1)
    beat = swell(n, 1, -4)                                       # 1 when his left foot lands, -1 when his right does
    m.update(x=0.020 * late(beat, 2), tilt=3.5 * late(beat, 2.5), twist=8 * beat, twist2=-14 * late(beat, 0.6), cock=-2.5 * late(beat, 4))
    foot = ((0, .215, 0, 16), (.11, .130, 0, 0), (.36, -.170, .012, -34), (.52, -.225, .150, -70), (.70, -.020, .175, -34), (.88, .215, .085, 14))
    for s, start in (('L', 0), ('R', step)):
        m.update(part(f'leg.{s}', x=-0.040, turn=2, **stride(n, foot, start)))
        a = -late(beat, start + 0.4)                              # 1 with this hand ahead, -1 behind: against the leg on its side
        m.update(part(f'arm.{s}', **reach(0.235 - 0.045 * a, 0.075 + 0.225 * a, -0.090 + 0.095 * a + 0.045 * a * a), curl=14, thumb=-15))
        m.update(part(f'shrug.{s}', x=0.030, y=0.030 * a, z=0.012 * np.tile(loop(step, (2, -1), (6, 1)), 2)))
    return jiggle(m, 1.0)


def step_out(n, m, foot, wide, ahead, amount, curl):
    """The legs and arms of a walk: each foot follows foot, and each hand
    swings wide metres out, ahead metres either way, against the leg on its side."""
    beat = swell(n, 1, -n / 4)                                   # 1 when his left foot lands, -1 when his right does
    for s, start in (('L', 0), ('R', n // 2)):
        a = -late(beat, start + 1.0)
        m.update(part(f'leg.{s}', x=-0.030, turn=5, **stride(n, foot, start)))
        m.update(part(f'arm.{s}', **reach(wide - 0.030 * a, 0.060 + ahead * a, -0.275 + 0.050 * a + 0.050 * a * a, elbow=(0.55, -0.70, -0.30)),
                      curl=curl + 9 * amount * late(a, 2), thumb=-8))
        m.update(part(f'shrug.{s}', x=0.018, y=0.018 * a))
    return m


WALK = ((0, .165, 0, 16), (.09, .115, 0, 0), (.48, -.135, 0, -3), (.58, -.175, .020, -34), (.73, -.060, .085, -28), (.88, .110, .065, 6))


def move_walk(n):
    """Walks on the spot with a round one's roll from foot to foot."""
    step, over = n // 2, swell(n, 1, 0.5)                         # over: 1 while he stands on his left foot
    m = dict(yaw=35.0, x=0.032 * over, tilt=4.2 * late(over, 1), tilt2=-1.6 * late(over, 3), cock=-2.6 * late(over, 4),
             z=np.tile(loop(step, (1.8, -.014), (7, .016)), 2), sq=np.tile(loop(step, (2.2, .972), (7.5, 1.014)), 2),
             lean=2.0, twist=6 * swell(n, 1, -6), twist2=-9 * swell(n, 1, -5), nod=np.tile(loop(step, (3, 1.2), (9, -2.2)), 2),
             turn=-11, look_x=-0.2, mouth_smile=0.9)
    return jiggle(step_out(n, m, WALK, 0.275, 0.150, 1.0, 8))


def move_break(n):
    """Strolls off to the camera's right in his sunglasses: chin up, loose arms, no hurry."""
    step, over = n // 2, swell(n, 1, 0.5)
    m = dict(yaw=58.0, x=0.042 * over, tilt=5.6 * late(over, 1), tilt2=-2.4 * late(over, 3), cock=-4.0 * late(over, 4.5),
             z=np.tile(loop(step, (1.8, -.016), (7, .024)), 2), sq=np.tile(loop(step, (2.2, .965), (7.5, 1.020)), 2),
             lean=-3.5, lean2=-1.5, twist=8 * swell(n, 1, -6), twist2=-12 * swell(n, 1, -5), nod=np.tile(loop(step, (3, -4), (9, -8)), 2),
             turn=-16, mouth_smile=1, gear_sunglasses=1)
    return jiggle(step_out(n, m, WALK, 0.290, 0.165, 1.8, 16))


def blinks(n, *at):
    """Quick blinks that are shut at these frames."""
    return np.max([loop(n, (0, 0) if 3 < f < n - 4 else (n // 2, 0), (f - 2, 0), (f, 1), (f + 1, 1), (f + 4, 0)) for f in at], axis=0)


def move_idle(n):
    """Breathes, sways a little and blinks once."""
    breath, sway = swell(n), swell(n, 1, 14)
    m = dict(sq=1 + 0.011 * breath, z=0.004 * breath, x=0.013 * sway, tilt=1.5 * sway, tilt2=-0.7 * late(sway, 3), cock=1.6 * late(sway, 6),
             twist=1.5 * swell(n, 1, 20), nod=-1.2 * late(breath, 3), mouth_smile=0.62, blink=blinks(n, 31))
    m['belly.y'] = 0.009 * late(breath, 1)
    for s, t in (('L', 1), ('R', -1)):
        m.update(part(f'arm.{s}', lift=ARM_LIFT + 5 + 2.4 * late(breath, 4) - 1.6 * t * late(sway, 4), bend=ARM_BEND - 3 + 3 * late(breath, 6), curl=1 + 4 * late(breath, 7)))
        m.update(part(f'shrug.{s}', z=0.007 * late(breath, 2)))
    return m


def move_wave(n):
    """A big hello with his right arm. The wave runs up the arm like a rope."""
    w, sway = swell(n, 3), swell(n, 1, 3)
    m = dict(x=0.028 + 0.012 * sway, z=-0.006 + 0.012 * swell(n, 3, 5), sq=1 + 0.012 * swell(n, 3, 6), tilt=3.4 + 1.8 * sway, tilt2=1.5 * late(sway, 2),
             cock=3.5 + 2.5 * late(sway, 5), twist=-4 - 2.0 * late(w, 1), nod=-2.5 + 1.2 * swell(n, 3, 7), yaw=-4,
             mouth_laugh=loop(n, (0, .92), (15, .92), (21, .3), (27, .3), (33, .92)), mouth_smile=loop(n, (0, .08), (15, .08), (21, .7), (27, .7), (33, .08)),
             eyes_happy=loop(n, (0, 0), (15, 0), (18, 1), (28, 1), (31, 0)))
    m.update(part('arm.R', lift=118 + 7 * late(w, -1.5), aim=8, bend=30 + 30 * w, sway=88, curl=4 + 20 * late(w, 1.8), thumb=0))
    m.update(part('shrug.R', x=0.004, z=0.018 + 0.008 * w))
    m.update(part('arm.L', lift=47 + 3.5 * late(sway, 3), aim=14, bend=12 + 3 * late(w, 3), curl=3))
    m.update(part('leg.R', x=0.005, turn=6))
    m.update(part('leg.L', turn=4))
    return jiggle(m, 1.2)


def move_talk(n):
    """Explains something: tells you, shows it off to the side, and hands it back to you."""
    aside = loop(n, (0, 0), (22, 0), (28, 1), (42, 1), (48, 0))           # 1 while he looks to the side
    push = loop(n, (0, .45), (5, 1), (11, .05), (17, .95), (22, .1), (30, 0), (46, 0), (53, 1), (60, .5), (66, .7))       # his left hand, toward us
    other = loop(n, (0, .6), (4, .15), (10, 1), (16, .25), (20, .5), (25, 0), (46, .1), (55, 1), (61, .6), (67, .75))      # and his right, in between
    show = loop(n, (22, 0), (29, 1), (34, .72), (39, 1), (47, 0))                                                # his right hand, to the side
    m = dict(z=-0.010 * push + 0.006 * show, sq=1 - 0.018 * late(push, 1), lean=2.2 * push - 0.8 * aside, twist=-7 * aside, tilt=-3.0 * aside + 1.0 * swell(n, 1, 50),
             x=-0.012 * aside, turn=-10 * late(aside, -1.5) + 2 * swell(n, 1, 48), nod=2.0 * late(push, 1.5) - 2.5, cock=-3.0 * late(aside, 2) + 1.5 * swell(n, 1, 54),
             look_x=-0.85 * late(aside, -2.5), look_y=0.15 * aside,
             mouth_laugh=loop(n, (0, .15), (3, .75), (6, .2), (9, .8), (12, .25), (15, 0), (19, 0), (22, .6), (25, .1), (29, .7), (32, .2), (35, .75), (38, .1),
                              (41, 0), (46, 0), (49, .6), (52, .2), (55, .85), (59, .2), (62, 0)),
             mouth_oh=loop(n, (12, 0), (16, .75), (19, 0), (38, 0), (42, .7), (46, 0)),
             mouth_smile=loop(n, (0, .55), (3, .1), (6, .5), (9, .1), (13, .1), (19, .1), (25, .5), (29, .1), (33, .5), (38, .3), (43, 0), (49, .1), (52, .5), (55, .1), (60, .8), (66, .9)),
             blink=blinks(n, 25, 47))
    for s, p, k in (('L', push, 0 * show), ('R', other, show)):
        rest = 0.6 * aside * (1 - k)
        m.update(part(f'arm.{s}', **reach(0.262 - 0.012 * p + 0.095 * k, 0.185 + 0.130 * p - 0.050 * k - 0.040 * rest,
                                          -0.215 + 0.185 * p + 0.290 * k - 0.030 * rest, elbow=(0.60, -0.45, -0.75)),
                      curl=10 - 24 * late(p, 2) - 24 * late(k, 2), thumb=25))
        m.update(part(f'shrug.{s}', x=0.020, y=0.040 + 0.025 * p, z=0.012 * p + 0.012 * k))
    return jiggle(m, 1.1)


def blend(a, b, k):
    """From pose a to pose b: k is 0 at a and 1 at b, one value a frame. Gear
    and anything else that's the same in both stays a plain number."""
    return {c: a[c] if a[c] == b[c] else a[c] + (b[c] - a[c]) * np.asarray(k) for c in REST if a[c] != REST[c] or b[c] != REST[c]}


def move_workout(n):
    """Curls the dumbbell: a hard pull up, a tremble at the top, a slow way down."""
    top = SHEET['workout']['pose']
    low = {**top, **part('arm.L', lift=43, aim=40, bend=14, sway=60, curl=6, thumb=-20, long=1.03), **part('shrug.L', x=0.035, y=0.085, z=-0.030)}
    up = loop(n, (0, 0), (3, 0), (10, .42), (17, 1), (25, 1), (33, .5), (42, 0))                 # the curl: 1 is the sheet's pose
    pull = loop(n, (0, 0), (3, .35), (9, 1), (15, .8), (20, .25), (26, .1), (34, .3), (42, 0))      # how hard he works
    shake = 0.9 * np.sin(TAU * np.arange(n) / 3) * loop(n, (0, 0), (11, 0), (17, 1), (22, 1), (26, 0))
    m = blend(low, top, up)
    for c in ('lift', 'bend'):
        m[f'arm.L.{c}'] = m[f'arm.L.{c}'] + shake
    drag = late(up, 1.5)
    m['go.x'] = -0.10                                                     # so the dumbbell stays in the picture
    m.update(x=-0.018 * pull, z=-0.016 * loop(n, (0, .6), (4, 1), (13, 0), (22, .1), (40, .8)), sq=1 + 0.018 * loop(n, (0, -.6), (4, -1), (14, 1), (24, .3), (40, -.8)),
             lean=-3.2 * pull, tilt=-3.4 * pull - 0.6, tilt2=1.2 * late(pull, 2), nod=1 - 2.2 * pull + 1.5 * late(pull, 3), cock=-1.1 - 2.0 * late(pull, 1.5), twist=3 * pull - 1.5 * up,
             brows_firm=loop(n, (0, 0), (3, .2), (6, 1), (16, 1), (21, 0)), eyes_squeeze=0.0,
             mouth_oh=loop(n, (0, .1), (4, 0), (22, 0), (27, .6), (35, .5), (42, .1)),
             blink=blinks(n, 44), sweat=np.interp(np.arange(n), (0, 4, 44), (0, .06, 1.2)), look_x=0.3 * loop(n, (0, 0), (8, 1), (20, 1), (28, 0)))
    m.update(part('arm.R', lift=47 + 3 * pull - 2 * late(up, 3), aim=5 - 6 * pull, bend=19.7 + 8 * pull, curl=22 + 14 * pull, thumb=75))
    return jiggle(m, 1.1)


def move_happy(n):
    """Crouches, jumps with both arms up, lands and settles."""
    f = np.arange(n, dtype=float)
    air = SHEET['happy']['pose']
    off, on = 11.0, 21.0                                                   # he leaves the ground, and lands
    fly = np.clip(1 - ((2 * f - off - on) / (on - off)) ** 2, 0, None)       # his arc through the air
    ground = loop(n, (0, .004), (5.5, -.066), (8, -.074), (11, .030), (21, .030), (23.6, -.078), (27.2, .020), (31, -.004), (34, .004))
    kick = loop(n, (0, 0), (10.6, 0), (15, 1), (17.5, 1), (21, 0))
    arms = loop(n, (0, .70), (5.5, .02), (8, -.04), (13, 1.02), (17, 1.10), (22, 1.0), (25.5, .70), (29, .84), (33, .78))
    m = {k: v for k, v in blend({**air, **{c: 0.0 for c in ('z', 'lean', 'tilt', 'nod', 'cock', 'turn', 'yaw')}}, air, kick).items() if not k.startswith('leg')}
    m.update(yaw=6.4, z=ground + 0.150 * fly, sq=loop(n, (0, 1.005), (6, .885), (8, .875), (11.4, 1.075), (16, 1.015), (20.6, 1.045), (23.8, .868), (27.4, 1.035), (31, .992)),
             lean=loop(n, (0, 0), (7, 7), (11, -4), (16, -6.8), (21, -2), (24, 5), (28, -1)), nod=loop(n, (0, -3), (7, 5), (12, -6), (18, -2), (24, 6), (28, -4)),
             eyes_happy=loop(n, (0, 1), (3, 1), (5, 0), (10, 0), (12, 1)), look_y=loop(n, (0, 0), (4, 0), (7, .9), (11, .9), (13, 0)),
             mouth_laugh=loop(n, (0, 1), (3, .7), (7, .1), (10, .3), (13, 1)), mouth_smile=loop(n, (0, 0), (3, .3), (7, .9), (10, .5), (13, 0)))
    for s, t in (('L', 0.0), ('R', 0.6)):
        k = late(arms, t)
        for c, low in dict(lift=47, aim=-20, bend=14, sway=12, curl=4).items():
            m[f'arm.{s}.{c}'] = mix(low, air[f'arm.{s}.{c}'], k)
        for c in 'xyz':
            m[f'shrug.{s}.{c}'] = air[f'shrug.{s}.{c}'] * np.clip(k, 0, 1)
        m.update({f'leg.{s}.{c}': air[f'leg.{s}.{c}'] * kick for c in ('x', 'y', 'pitch', 'roll', 'turn')})
        m[f'leg.{s}.z'] = 0.150 * fly + (air[f'leg.{s}.z'] - air['z']) * kick
    return jiggle(m, 1.3)


def move_dance(n):
    """Rocks from foot to foot to his music, one arm up and then the other."""
    d, half, beat = SHEET['dance']['pose'], n // 2, n // 4
    a = loop(n, (2, 1), (11, .92), (26, -1), (35, -.92))                    # 1 on his right foot with his left arm up, -1 the other way
    bob = np.tile(loop(beat, (0, 1), (6, -1)), 4)                             # down on every beat
    m = dict(z=-0.012 - 0.018 * bob, sq=1 - 0.022 * late(bob, 0.8), x=d['x'] * a, yaw=d['yaw'] * a, tilt=(d['tilt'] - 1) * a, tilt1=-0.8 * a, tilt2=2.2 * late(a, 2.5),
             lean=-2.7 + 1.5 * bob, nod=-1.9 + 3.0 * late(bob, 1), cock=-4.4 * late(a, 3), turn=-2.3 * a, twist2=5 * late(a, 1), gear_headphones=1,
             mouth_laugh=loop(n, (0, .92), (14, .9), (20, .25), (24, .25), (29, .95), (40, .9), (44, .4)), mouth_smile=loop(n, (0, 0), (14, 0), (20, .75), (24, .75), (29, 0), (40, 0), (44, .6)),
             eyes_happy=loop(n, (0, 0), (24, 0), (27, 1), (38, 1), (41, 0)), look_x=0.35 * late(a, 1))
    raised, low, kicked = ({c: d[f'{k}.{c}'] for c in chans} for k, chans in
                           (('arm.L', ('lift', 'aim', 'bend', 'sway', 'curl', 'thumb')), ('arm.R', ('lift', 'aim', 'bend', 'sway', 'curl', 'thumb')), ('leg.L', ('x', 'y', 'z', 'pitch', 'roll', 'turn'))))
    lift = loop(n, (0, 1), (10, 1), (16, 0), (42, 0), (47, .97))              # his left foot, off the floor
    for s, start in (('L', 0), ('R', half)):
        k = np.roll(late((a + 1) / 2, 1.2), start)
        w = np.roll(late(bob, 2) * (a + 1) / 2, start)
        for c in raised:
            m[f'arm.{s}.{c}'] = mix(low[c], raised[c], k) + {'lift': 5, 'bend': 9, 'curl': 10}.get(c, 0) * w - {'lift': 95}.get(c, 0) * k * (1 - k)
        for c in 'xz':
            m[f'shrug.{s}.{c}'] = mix(d[f'shrug.R.{c}'], d[f'shrug.L.{c}'], k)
        up = np.roll(lift, start)
        for c in kicked:
            m[f'leg.{s}.{c}'] = kicked[c] * up
        m[f'leg.{s}.x'] = kicked['x'] * up - 0.042 * (1 - up)
        m[f'leg.{s}.z'] = (kicked['z'] - 0.012 * bob) * up
    return jiggle(m, 1.2)


def move_sad(n):
    """Sits slumped with his towel. A tear rolls, and he sniffs once."""
    d = SHEET['sad']['pose']
    breath = loop(n, (0, 0), (12, 1), (30, 0), (38, .1), (41, 1), (43, .75), (46, 1.25), (60, -.25), (68, 0))      # a sigh, then two short sniffs in
    sniff = loop(n, (0, 0), (36, 0), (41, .8), (43, .5), (46, 1), (56, 0))
    m = {k: v for k, v in d.items() if v != REST[k]}
    m.update({'go.x': -0.09, 'go.y': -0.26})      # back a little, so his towel stays in the picture
    m.update(z=d['z'] + 0.003 * breath, sq1=d['sq1'] + 0.010 * breath, sq2=d['sq2'] + 0.004 * breath, lean2=d['lean2'] - 1.6 * breath, nod=d['nod'] - 4.5 * sniff + 1.2 * swell(n, 1, 50),
             cock=d['cock'] + 1.4 * swell(n, 1, 20), blink=np.maximum(blinks(n, 44), 0.12 * loop(n, (0, 1), (34, 1), (48, 0), (58, 1))), look_y=-0.45 + 0.3 * sniff,
             mouth_sad=1.0, tear=np.interp(np.arange(n), (0, 3, 12, 34, 52, 62, 62.5), (0, 0, .15, .60, 1.0, 1.2, 0)))
    for s in 'LR':
        m[f'shrug.{s}.z'] = d[f'shrug.{s}.z'] + 0.004 * breath + 0.007 * sniff
    return m


def move_sleep(n):
    """Sits asleep. His head sinks, he catches it, and it settles again."""
    d = SHEET['sad']['pose']
    drop = loop(n, (0, .12), (14, .22), (30, .55), (45, 1), (48, .97), (53, .0), (57, .16), (63, .10))          # his head: slowly down, quickly up
    breath = loop(n, (0, 0), (15, 1), (33, 0), (48, .9), (56, .7), (66, 0))
    m = {'go.x': -0.08, 'go.y': -0.26}
    m.update(z=-0.12, yaw=20.0, lean=2.5, lean1=6.0 + 1.5 * drop, lean2=5.0 + 6.0 * drop - 1.2 * breath, nod=2.0 + 13.0 * drop, cock=3.0 + 6.0 * late(drop, 1), tilt2=2.0 * drop,
             sq=0.972, sq1=0.970 + 0.012 * breath, sq2=1.035 - 0.020 * drop, sit=1.0, eyes_shut=1.0, mouth_oh=0.18 + 0.26 * breath)
    for s in 'LR':
        m.update(part(f'arm.{s}', **reach(-0.060, 0.514, -0.030, elbow=(0.75, -0.25, -0.60)), curl=100, thumb=-125))     # his hands rest on his tummy
        m.update(part(f'shrug.{s}', x=0.015, y=0.090 + 0.004 * breath, z=-0.030 + 0.007 * breath))
        m.update(part(f'leg.{s}', x=0.165, y=0.410, z=0.042, pitch=88, turn=11))
        m.update(part(f'hip.{s}', x=0.04, y=0.10, z=-0.02))
    return m


# name: (frames, the move, its rest frame, whether it loops, whether he stands on the ground)
MOVES = {
    'idle': (48, move_idle, 0, True, True),
    'wave': (36, move_wave, 1, True, True),
    'talk': (72, move_talk, 66, True, True),
    'workout': (48, move_workout, 21, True, True),
    'happy': (36, move_happy, 33, True, True),
    'dance': (48, move_dance, 6, True, True),
    'sad': (72, move_sad, 34, True, True),
    'sleep': (72, move_sleep, 20, True, True),
    'walk': (24, move_walk, 5, True, True),
    'run': (16, move_run, 2, True, True),
    'splat': (12, move_splat, 11, False, False),
    'break': (24, move_break, 5, True, True),
}


def frames_of(name):
    """A move as a list of poses, one a frame."""
    n, make, _, _, _ = MOVES[name]
    m = {k: np.broadcast_to(np.asarray(v, float), n) for k, v in make(n).items()}
    unknown = set(m) - set(REST)
    if unknown:
        raise KeyError(f'{name}: {sorted(unknown)}')
    return [{**REST, **{k: float(v[i]) for k, v in m.items()}} for i in range(n)]


def make_action(rig, poser, name):
    """A move as the action 'josh.<name>': a key on every frame from 1, and for
    a loop one more at the end that's the same as the first."""
    n, _, _, loops, _ = MOVES[name]
    poses = [poser.solve(p)[0] for p in frames_of(name)]
    values = [[p[c] for p in frames_of(name)] for c in CONTROLS]
    act = bpy.data.actions.new(f'josh.{name}')
    act.use_fake_user = True
    slot = act.slots.new(id_type='OBJECT', name=rig.name)
    bag = act.layers.new('Move').strips.new(type='KEYFRAME').channelbag(slot, ensure=True)

    def curve(path, index, v):
        v = np.asarray(v, float)
        if loops:
            v = np.append(v, v[0])
        at = np.arange(1, len(v) + 1)
        if np.ptp(v) < 1e-7:
            at, v = at[:1], v[:1]
        fc = bag.fcurves.new(path, index=index)
        fc.keyframe_points.add(len(v))
        fc.keyframe_points.foreach_set('co', np.column_stack([at, v]).ravel())
        for k in fc.keyframe_points:
            k.interpolation = 'LINEAR'
        if loops and len(v) > 1:
            fc.modifiers.new('CYCLES')
        fc.update()

    for bone in rig.pose.bones:
        if bone.name.split('.')[0] in ('foot', 'towel'):
            continue                                              # these follow their controls
        loc, rot, size = zip(*(p[bone.name].decompose() for p in poses))
        rot = np.array([tuple(q) for q in rot])
        for i in range(1, len(rot)):
            if rot[i] @ rot[i - 1] < 0:
                rot[i] = -rot[i]
        path = f'pose.bones["{bone.name}"].'
        for channel, v in (('location', np.array(loc)), ('rotation_quaternion', rot), ('scale', np.array(size))):
            for i in range(v.shape[1]):
                curve(path + channel, i, v[:, i])
    for c, v in zip(CONTROLS, values):
        curve(f'["{c}"]', 0, v)
    act.use_frame_range = True
    act.frame_start, act.frame_end = 1, n + 1 if loops else n
    act.use_cyclic = loops
    return act


def play(rig, act):
    rig.animation_data_create()
    rig.animation_data.action = act
    rig.animation_data.action_slot = act.slots[0]


# --------------------------------------------------------------------------
# Pictures

SHADOW_DEPTH, SHADOW_CURVE = 0.42, 1.25      # the same as Jeet's


def with_shadow(josh, shade, at=(0.5, GROUND_PX / CANVAS)):
    """His render over his shadow, a soft neutral grey that fades out before
    the edges of the picture. at is where the ground under him is, as in
    frame(). Takes the two renders, returns one RGBA picture."""
    a = np.asarray(Image.open(josh).convert('RGBA'), float) / 255
    h, w = a.shape[:2]
    s = Image.fromarray(np.asarray(Image.open(shade).convert('RGBA'), np.float32)[..., 3])
    s = np.asarray(s.resize((w, h), Image.BICUBIC), float) / 255
    x, y = (np.arange(w) + 0.5) / w - at[0], 1 - at[1] - (np.arange(h) + 0.5) / h
    x = np.where(x < 0, -x / at[0], x / (1 - at[0]))                         # 0 under him, 1 at the edge
    y = np.maximum(-y, 0) / at[1]
    far = [1 - np_smooth(0.45, 0.98, x), 1 - np_smooth(0.45, 0.98, y)]
    s = SHADOW_DEPTH * np.clip(s, 0, 1) ** SHADOW_CURVE * far[1][:, None] * far[0][None]
    him = a[..., 3]
    behind = s * (1 - him)
    alpha = him + behind
    tint = np.array(rgb(SHADOW)) / 255
    color = (a[..., :3] * him[..., None] + tint * behind[..., None]) / np.maximum(alpha, 1e-6)[..., None]
    out = np.dstack([color, alpha])
    return Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8), 'RGBA')


def render_still(scene, name, res):
    """One of the sheet's poses, framed like its tile."""
    s = SHEET[name]
    raw = BUILD / 'match'
    raw.mkdir(parents=True, exist_ok=True)
    at = (s['at'][0] / TILE, 1 - s['at'][1] / TILE)
    frame(scene, TILE / s['scale'], at)
    scene.render.resolution_x = scene.render.resolution_y = res
    still = freeze(scene)
    for layer in ('Josh', 'Shadow'):
        render_layer(scene, layer, raw / f'{name}_{layer.lower()}.png')
    thaw(still)
    return with_shadow(raw / f'{name}_josh.png', raw / f'{name}_shadow.png', at)


def make_match(names, samples, res, threads=0):
    """The sheet's poses, one picture each, into the build folder."""
    scene, rig = make_scene()
    render_settings(scene, samples, res, threads)
    poser = Poser(rig)
    props = build_still_props(scene)
    for name in names:
        set_pose(rig, poser, SHEET[name]['pose'])
        for ob in props.objects:
            ob.hide_render = name != 'workout'
        bpy.context.view_layer.update()
        render_still(scene, name, res).save(BUILD / 'match' / f'{name}.png')


def lay_out_match(cell=640):
    """match.png: every pose beside its tile."""
    sheet = Image.open(REFERENCE).convert('RGB')
    top, gap = 64, 16
    page = Image.new('RGB', (4 * cell + 5 * gap, 2 * cell + 3 * gap + top), '#FFFFFF')
    font = ImageFont.truetype(str(FONT), 30)
    draw = ImageDraw.Draw(page)
    for i, name in enumerate(SHEET):
        x, y = SHEET[name]['tile']
        tile = sheet.crop((x, y, x + TILE, y + TILE))
        mine = Image.open(BUILD / 'match' / f'{name}.png')
        paper = Image.new('RGBA', mine.size, '#FFFFFF')
        paper.alpha_composite(mine)
        for j, im in enumerate((tile, paper.convert('RGB'))):
            at = (gap + (2 * (i % 2) + j) * (cell + gap), top + gap + (i // 2) * (cell + gap))
            page.paste(im.resize((cell, cell), Image.LANCZOS), at)
            if i < 2:
                draw.text((at[0] + cell / 2, (top + gap) / 2), ('The sheet', 'In 3D')[j], '#1B2FB0', font, 'mm')
    page.save(OUT / 'match.png', optimize=True)


# The still the app draws live eyes on.
FRONT, FRONT_SCALE, FRONT_GROUND = 1280, 783, 80       # its size, how many pixels make a metre, his ground line


def in_picture(scene, points, size):
    """Where points in his space are in a square picture: pixels from its top left corner."""
    seen = [world_to_camera_view(scene, scene.camera, Vector(p)) for p in np.asarray(points, float)]
    return np.array([(q.x * size, (1 - q.y) * size) for q in seen])


def make_front(samples, threads=0):
    """front.png: facing us, arms relaxed, with no eyes and no mouth, and
    front.json: where the app should draw them."""
    scene, rig = make_scene()
    render_settings(scene, samples, FRONT, threads)
    set_pose(rig, Poser(rig), pose())
    at = (0.5, FRONT_GROUND / FRONT)
    frame(scene, FRONT / FRONT_SCALE, at)
    skin = bpy.data.objects['Josh_skin'].modifiers['Skin']
    away = mouth_outline('line') + (0, 0, 10)
    nothing = bpy.data.objects.new('No mouth', new_mesh('No mouth', away, [tuple(range(len(away)))], smooth=False))
    getattr(skin.properties.inputs, input_id(skin, 'Mouth')).value = nothing
    for side in 'LR':
        eye = bpy.data.objects[f'Josh_eye.{side}']
        eye.driver_remove('hide_render')
        eye.hide_render = True
    bpy.context.view_layer.update()
    raw = BUILD / 'front'
    raw.mkdir(parents=True, exist_ok=True)
    still = freeze(scene)
    for layer in ('Josh', 'Shadow'):
        render_layer(scene, layer, raw / f'{layer.lower()}.png')
    thaw(still)
    front = with_shadow(raw / 'josh.png', raw / 'shadow.png', at)
    front.save(OUT / 'front.png', optimize=True)
    front.save(OUT / 'front.webp', quality=90, alpha_quality=95, method=6)

    def box(points):
        q = in_picture(scene, points, FRONT)
        lo, hi = q.min(0), q.max(0)
        return dict(zip(('x', 'y', 'width', 'height'), (round(float(v), 1) for v in (*(lo + hi) / 2, *(hi - lo)))))

    def ring(s, wide, high, dx=0.0, dy=0.0):
        a = np.linspace(0, TAU, 73)
        u, v = np.cos(a) * wide / 2 + dx, np.sin(a) * high / 2 + dy
        return face_point(s * EYE_X + u, BIG_Z + v, white_dome(u, v) + 0.004)

    rim = math.sqrt(1 - (0.006 / 0.026) ** 2)                 # where the white comes out of his skin
    eyes = [box(ring(s, BIG_W * rim, BIG_H * rim)) for s in (-1, 1)]
    pupils = [box(ring(s, PUPIL_W, PUPIL_H)) for s in (-1, 1)]
    aside = box(ring(1, PUPIL_W, PUPIL_H, GAZE_X, GAZE_Y))
    smile = mouth_outline('smile')
    info = {'image': 'front.png', 'width': FRONT, 'height': FRONT, 'ground': FRONT_GROUND, 'px_per_m': FRONT_SCALE,
            'units': "pixels from the picture's top left corner; x and y are the middle of each shape, and the left eye of the picture is first",
            'eyes': eyes, 'pupils': pupils,
            'gaze': {'x': round(aside['x'] - pupils[1]['x'], 1), 'y': round(pupils[1]['y'] - aside['y'], 1)},
            'mouth': box(face_point(smile[:, 0], smile[:, 2]))}
    (OUT / 'front.json').write_text(json.dumps(info, indent=2) + '\n')


CLIPS = OUT / 'clips'


def make_clips(names, samples, share=(0, 1), threads=0):
    """The frames of the moves: design/duo3d/josh/clips/<move>/NNN.webp. Frames
    that are already there are kept, so it can stop and go on. share (i, k)
    does every k-th frame from the i-th, so several can run side by side."""
    todo = [(m, f) for m in names for f in range(MOVES[m][0])][share[0]::share[1]]
    todo = [(m, f) for m, f in todo if not (CLIPS / m / f'{f:03d}.webp').exists()]
    if not todo:
        return
    scene, rig = make_scene()
    render_settings(scene, samples, CANVAS, threads)
    poser = Poser(rig)
    raw = BUILD / 'clips'
    raw.mkdir(parents=True, exist_ok=True)
    now = None
    for move, f in todo:
        if move != now:
            play(rig, make_action(rig, poser, move))
            now = move
        begun = time.time()
        bpy.data.objects['Josh_skin'].modifiers['Skin'].show_viewport = False      # freeze() works it out, once
        scene.frame_set(f + 1)
        still = freeze(scene)
        files = {}
        for layer in ('Josh', 'Shadow') if MOVES[move][4] else ('Josh',):
            files[layer] = raw / f'{move}_{f:03d}_{layer.lower()}.png'
            render_layer(scene, layer, files[layer])
        thaw(still)
        picture = with_shadow(files['Josh'], files['Shadow']) if 'Shadow' in files else Image.open(files['Josh']).convert('RGBA')
        out = CLIPS / move / f'{f:03d}.webp'
        out.parent.mkdir(parents=True, exist_ok=True)
        part_ = out.with_suffix('.part')
        picture.save(part_, 'WEBP', quality=80, alpha_quality=90, method=6)
        part_.rename(out)                                          # so a stop never leaves half a frame
        print(f'{move} {f:03d} {time.time() - begun:.1f} s', flush=True)


def make_blend(rig):
    """josh.blend: him, with every move as an action. The actions also sit in
    muted tracks on his skeleton, so they come along when another file appends
    the 'Josh' collection."""
    poser = Poser(rig)
    acts = {name: make_action(rig, poser, name) for name in MOVES}
    rig.animation_data_create()
    for name, act in acts.items():
        act.pose_markers.new('rest').frame = MOVES[name][2] + 1
        track = rig.animation_data.nla_tracks.new()
        track.name = act.name
        strip = track.strips.new(act.name, 1, act)
        strip.action_slot = act.slots[0]
        track.mute = True
    play(rig, acts['idle'])
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 1, MOVES['idle'][0]
    scene.frame_set(1)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'josh.blend'), compress=True)


def picture(move, f, size, paper='#FFFFFF'):
    """One rendered frame on plain paper."""
    im = Image.open(CLIPS / move / f'{f:03d}.webp').convert('RGBA')
    page = Image.new('RGBA', im.size, paper)
    page.alpha_composite(im)
    return page.convert('RGB').resize((size, size), Image.LANCZOS)


def make_manifest():
    clips = [{'move': name, 'frames': n, 'seconds': round(n / FPS, 4), 'rest': rest, 'loop': loops}
             for name, (n, _, rest, loops, _) in MOVES.items()]
    info = {'fps': FPS, 'px_per_m': PX_PER_M, 'canvas': CANVAS, 'ground': GROUND_PX, 'clips': clips}
    (OUT / 'manifest.json').write_text(json.dumps(info, indent=2) + '\n')


def make_sheet(cell=420, across=4, label=46):
    """sheet.png: the rest frame of every move."""
    rows = math.ceil(len(MOVES) / across)
    page = Image.new('RGB', (across * cell, rows * (cell + label)), '#FFFFFF')
    draw, font = ImageDraw.Draw(page), ImageFont.truetype(str(FONT), 24)
    for i, (name, (_, _, rest, _, _)) in enumerate(MOVES.items()):
        x, y = i % across * cell, i // across * (cell + label)
        page.paste(picture(name, rest, cell), (x, y))
        draw.text((x + cell / 2, y + cell + 12), name, '#1B2FB0', font, 'mm')
    page.save(OUT / 'sheet.png', optimize=True)


def make_preview(size=300, every=2):
    """preview.gif: the moves one after another."""
    shots = BUILD / 'preview'
    shutil.rmtree(shots, ignore_errors=True)
    shots.mkdir(parents=True)
    font, k = ImageFont.truetype(str(FONT), 17), 0
    for name, (n, _, _, loops, _) in MOVES.items():
        for f in list(range(0, n, every)) + ([] if loops else [n - 1] * 8):
            im = picture(name, f, size)
            ImageDraw.Draw(im).text((12, 10), name, '#1B2FB0', font)
            im.save(shots / f'{k:04d}.png')
            k += 1
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS / every), '-i', str(shots / '%04d.png'), '-filter_complex',
                    'split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle',
                    str(OUT / 'preview.gif')], check=True)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('step', choices=('match', 'front', 'clips', 'files'))
    ap.add_argument('--only', nargs='*', help='only these poses or moves')
    ap.add_argument('--share', default='1/1', help='the frames this run renders: 1/4 to 4/4 for four side by side')
    ap.add_argument('--samples', type=int, help='how clean a picture is: 32 for clips and 96 for stills, unless you say otherwise')
    ap.add_argument('--size', type=int, default=TILE)
    ap.add_argument('--layout', action='store_true', help='only put the pictures together')
    ap.add_argument('--threads', type=int, default=0, help='how many threads a render uses (0: all)')
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if a.step == 'match':
        if not a.layout:
            make_match(a.only or list(SHEET), a.samples or 96, a.size, a.threads)
        if not a.only:
            lay_out_match()
    elif a.step == 'front':
        make_front(a.samples or 96, a.threads)
    elif a.step == 'clips':
        i, k = (int(v) for v in a.share.split('/'))
        make_clips(a.only or list(MOVES), a.samples or 32, (i - 1, k), a.threads)
    elif a.step == 'files':
        make_blend(make_scene()[1])
        make_manifest()
        make_sheet()
        make_preview()


if __name__ == '__main__':
    main()
