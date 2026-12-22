"""Jeet, the slim one of AURA FIT AI's two characters, built in Blender from code.

One script makes everything in design/duo3d/jeet/: the model and its skeleton,
ten looping moves, the renders (Cycles on the CPU), the sheets and the preview.
design/duo3d/SPEC.md is the contract he shares with Josh, and
design/duo3d/reference/jeet.webp is the design.

    pip install bpy==5.3.0 Pillow

    python app/tool/duo3d/jeet.py                       # everything
    python app/tool/duo3d/jeet.py --blend               # jeet.blend only
    python app/tool/duo3d/jeet.py --match               # match.png, his four poses beside the sheet
    python app/tool/duo3d/jeet.py --moves idle,wave     # those moves: frames, then the sheets
    python app/tool/duo3d/jeet.py --keys                # a few small frames of each move, to look at
    python app/tool/duo3d/jeet.py --post                # only the manifest, sheets and preview
    python app/tool/duo3d/jeet.py --check               # the spec's checks

Raw renders go to app/build/duo3d/jeet/, which git ignores. A render that was
stopped carries on where it left off; --fresh starts it again.

How he's made
  The bean, arms, legs, hands and feet are one implicit surface, so they melt
  into each other, and the skin is a single mesh lying exactly on it. A
  skeleton of bendy bones moves it and a Corrective Smooth keeps the joins
  soft. His face is drawn flat, round the front of his head, and a node group
  wraps it onto the skin wherever the skin goes.

How to move him
  hips, spine.01, spine.02 and head bend the bean. Scaling one of them along
  its length squashes or stretches him; make up for it across to keep his
  volume. ik_hand and ik_foot place the hands and feet, and turn them. The
  limb between is a noodle: it bulges toward pole_hand or pole_foot, and
  stretches when the target is out of reach, thinning as it does. shoulder and
  hip slide where a limb leaves the body. The face, the drops and the gear are
  custom properties on Jeet_rig, all from 0 to 1 but look_x and look_y (-1 to
  1). A drop's whole life is 0 to 1: it wells up, rolls and is gone again.
  sit flattens him where he touches the ground.
"""

import argparse
import json
import math
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

import numpy as np

try:
    import bpy
    from mathutils import Matrix, Quaternion, Vector
except ImportError:          # plain Python: only the sheets can be made
    bpy = None

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[2]
OUT = REPO / 'design' / 'duo3d' / 'jeet'
SHEET = REPO / 'design' / 'duo3d' / 'reference' / 'jeet.webp'
BUILD = REPO / 'app' / 'build' / 'duo3d' / 'jeet'

# The spec's frame, the same for both characters.
FPS = 24
PX_PER_M = 273               # at his depth
CANVAS = 560
GROUND = 40                  # the ground line, up from the bottom edge
LENS = 70
CAM_Z = 1.05
CAM_TILT = math.radians(5)
CAM_BACK = 480 / PX_PER_M * LENS / 36     # the camera Josh's 480 px frame gives on a 36 mm sensor

# His colours.
SKIN = '#1D52D6'
EYE = '#0B0C14'
MOUTH = '#1B2FB0'
WHITE = '#F6F7FC'
PERIWINKLE = '#8E8FF2'
SKY = '#DDE3F5'
SHADOW = '#3A49B8'


# --------------------------------------------------------------------------
# Small maths

R = math.radians


def clamp(v, lo=0.0, hi=1.0):
    return min(hi, max(lo, v))


def smooth(lo, hi, x):
    """0 below lo, 1 above hi, and an S between."""
    u = np.clip((np.asarray(x, float) - lo) / (hi - lo), 0, 1)
    return u * u * (3 - 2 * u)


def smin(a, b, k):
    """The lower of two fields. Where they meet it's rounded over a width of about k."""
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * h * k / 6


def smax(a, b, k):
    return -smin(-a, -b, k)


def unit(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v)


# --------------------------------------------------------------------------
# His shape, in metres, standing at rest with his arms held out

TOP, UNDER = 1.60, 0.13      # the bean, top to underside
DEPTH = 0.95                 # his depth against his width
PROFILE = (                  # t down the bean and his half width: the spec's table, a little slimmer, as on the sheet
    (0.02, .115), (0.058, .1755), (0.108, .2165), (0.158, .2330), (0.208, .2405), (0.258, .2440), (0.308, .2455),
    (0.358, .2475), (0.408, .2505), (0.458, .2560), (0.558, .2695), (0.608, .2750), (0.658, .2825), (0.708, .2905),
    (0.758, .2970), (0.808, .2990), (0.858, .2885), (0.908, .2610), (0.945, .2200), (0.975, .1550))

SHOULDER = (0.230, 0.0, 0.885)
ARM_DROP, ARM_FORE = math.radians(8), math.radians(8)       # how his arms point at rest: down, and forward
ELBOW, WRIST, HAND, TIP = 0.158, 0.316, 0.385, 0.447         # along the arm, from the shoulder
ARM_R = ((0.0, .080), (0.08, .0775), (0.16, .075), (0.24, .073), (0.32, .0725), (0.355, .071), (0.385, .062))
THUMB = dict(base=(0.316, 0.028), tip=(0.379, 0.077), r=0.0225)
THUMB_TURN = math.radians(40)                                # about the arm, up from straight ahead

HIP = (0.122, 0.0, 0.33)
LEG_R = 0.082
KNEE_Z, ANKLE_Z = 0.19, 0.060
FOOT = dict(a=0.087, b=0.104, y=-0.026, top=0.088, wide=0.032)
TOE = 0.13

FACE_R = 0.24                # the cylinder his face is drawn round
EYES = (0.1093, 1.300)       # along it from the middle, and up
MOUTH_Z = 1.247


class Bean:
    """The outline of the bean: a fair curve through the table, as a field of distances."""

    def __init__(self, terms=5):
        t, w = np.array(PROFILE).T
        u = 1 - t
        a = self._terms(u, terms) * (u * (1 - u))[:, None] / (2 * w[:, None])
        self.c = np.linalg.lstsq(a, w / 2, rcond=None)[0]     # the width squared, so both ends come out round
        th = np.linspace(0, math.pi, 1500)
        uu = (1 - np.cos(th)) / 2
        self.line = np.stack([self._radius(uu), UNDER + uu * (TOP - UNDER)], 1)
        self.h, self.r0, self.z0 = 0.004, -0.02, -0.12
        r = self.r0 + self.h * np.arange(int(0.75 / self.h))
        z = self.z0 + self.h * np.arange(int(2.0 / self.h))
        R, Z = np.meshgrid(r, z, indexing='ij')
        self.table = self._distance(np.stack([np.abs(R).ravel(), Z.ravel()], 1)).reshape(R.shape)

    @staticmethod
    def _terms(u, n):
        return np.stack([np.polynomial.chebyshev.chebval(2 * u - 1, [0] * k + [1]) for k in range(n)], -1)

    def _radius(self, u):
        return np.sqrt(np.maximum(self._terms(u, len(self.c)) @ self.c * u * (1 - u), 0))

    def radius(self, z):
        """His half width at height z."""
        return self._radius(np.clip((np.asarray(z, float) - UNDER) / (TOP - UNDER), 0, 1))

    def _distance(self, p):
        """Signed distance to the outline: the nearest of a few points, then the segments round it."""
        line, step, span = self.line, 12, 18
        coarse = np.arange(0, len(line), step)
        out = np.empty(len(p))
        for i in range(0, len(p), 20000):
            q = p[i:i + 20000]
            near = coarse[((q[:, None] - line[coarse]) ** 2).sum(2).argmin(1)]
            k = np.clip(near[:, None] + np.arange(-span, span), 0, len(line) - 2)
            a, d = line[k], line[k + 1] - line[k]
            s = np.clip(((q[:, None] - a) * d).sum(2) / (d * d).sum(2), 0, 1)
            e = q[:, None] - a - s[..., None] * d
            out[i:i + 20000] = np.sqrt((e * e).sum(2).min(1))
        inside = (p[:, 1] > UNDER) & (p[:, 1] < TOP) & (p[:, 0] < self.radius(p[:, 1]))
        return np.where(inside, -out, out)

    def __call__(self, r, z):
        t = self.table
        i = np.clip((r - self.r0) / self.h, 0, t.shape[0] - 1.001)
        j = np.clip((z - self.z0) / self.h, 0, t.shape[1] - 1.001)
        i0, j0 = i.astype(int), j.astype(int)
        fi, fj = i - i0, j - j0
        return ((1 - fi) * ((1 - fj) * t[i0, j0] + fj * t[i0, j0 + 1]) +
                fi * ((1 - fj) * t[i0 + 1, j0] + fj * t[i0 + 1, j0 + 1]))


class Shape:
    """Jeet at rest as one implicit surface, below 0 inside him. Every part
    melts into the next, so the skin made from it has no seam and no crease."""

    ARM_JOIN, LEG_JOIN, THUMB_JOIN, FOOT_JOIN = 0.075, 0.055, 0.020, 0.055

    def __init__(self):
        self.bean = Bean()
        self.s = np.array(SHOULDER)
        c = math.cos(ARM_DROP)
        self.d = np.array([c * math.cos(ARM_FORE), -c * math.sin(ARM_FORE), -math.sin(ARM_DROP)])   # along his left arm
        ahead = np.array([0, -1.0, 0])
        ahead = unit(ahead - self.d * (ahead @ self.d))
        up = np.cross(ahead, self.d)
        up *= np.sign(up[2])
        self.t = math.cos(THUMB_TURN) * ahead + math.sin(THUMB_TURN) * up      # where the thumb points
        self.n = np.cross(self.d, self.t)

    # Each limb is made for his left side; the right one mirrors x.

    def body(self, p):
        return self.bean(np.hypot(p[:, 0], p[:, 1] / DEPTH), p[:, 2])

    def along_arm(self, p):
        q = p - self.s
        return q @ self.d, q @ self.t, q @ self.n

    def arm(self, p):
        a, t, n = self.along_arm(p)
        s = np.clip(a, 0, HAND)
        r = np.interp(s, *zip(*ARM_R))
        mitten = smooth(0.26, 0.37, s)
        arm = np.sqrt((a - s) ** 2 + (t + 0.004 * mitten) ** 2 + (n * (1 + 0.10 * mitten)) ** 2) - r
        (a0, t0), (a1, t1) = THUMB['base'], THUMB['tip']
        da, dt = a1 - a0, t1 - t0
        w = np.clip(((a - a0) * da + (t - t0) * dt) / (da * da + dt * dt), 0, 1)
        thumb = np.sqrt((a - a0 - w * da) ** 2 + (t - t0 - w * dt) ** 2 + n ** 2) - THUMB['r']
        return smin(arm, thumb, self.THUMB_JOIN)

    def leg(self, p):
        x, y, z = p[:, 0] - HIP[0], p[:, 1], p[:, 2]
        s = np.clip(z, ANKLE_Z, HIP[2])
        leg = np.sqrt(x * x + y * y + (z - s) ** 2) - LEG_R
        f, e = FOOT, 2.4
        yy, zz = y - f['y'], z - f['wide']
        g = (np.abs(x / f['a']) ** e + np.abs(yy / f['b']) ** e + np.abs(zz / (f['top'] - f['wide'])) ** e) ** (1 / e)
        foot = np.sqrt(x * x + yy * yy + zz * zz) * (1 - 1 / np.maximum(g, 1e-6))
        return smax(smin(leg, foot, self.FOOT_JOIN), -z, 0.024)      # a flat sole with a round edge

    def parts(self, p):
        m = p * (-1, 1, 1)
        return self.body(p), self.arm(p), self.arm(m), self.leg(p), self.leg(m)

    def __call__(self, p):
        b, al, ar, ll, lr = self.parts(p)
        f = smin(b, np.minimum(ll, lr), self.LEG_JOIN)
        return smin(f, np.minimum(al, ar), self.ARM_JOIN)

    def gradient(self, p, e=0.0015):
        g = np.empty_like(p)
        for k in range(3):
            d = np.zeros(3)
            d[k] = e
            g[:, k] = (self(p + d) - self(p - d)) / (2 * e)
        return g

    def skin(self, h=0.011, rounds=25):
        """The surface as an even mesh of quads, each vertex exactly on it."""
        verts, faces = surface_net(self, (-72.5 * h, -0.33, -0.03), (72.5 * h, 0.36, 1.64), h)
        return relax(self, verts, faces, rounds), faces


def surface_net(f, lo, hi, h):
    """Quads round the zero surface of f, one vertex for each grid cell it crosses."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / h - 1e-6).astype(int) + 1
    axes = [lo[k] + h * np.arange(n[k]) for k in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing='ij'), -1).reshape(-1, 3)
    v = np.concatenate([f(grid[i:i + 400000]) for i in range(0, len(grid), 400000)]).reshape(n)
    v = np.where(np.abs(v) < 1e-9, 1e-9, v)
    inside = v < 0
    total, count, quads = np.zeros((*(n - 1), 3)), np.zeros(n - 1), []
    for k in range(3):
        a, b = [slice(None)] * 3, [slice(None)] * 3
        a[k], b[k] = slice(None, -1), slice(1, None)
        cross = inside[tuple(a)] != inside[tuple(b)]
        cell = np.argwhere(cross)
        v0, v1 = v[tuple(a)][cross], v[tuple(b)][cross]
        point = lo + h * cell
        point[:, k] += h * v0 / (v0 - v1)
        i, j = [q for q in range(3) if q != k]
        ring = []
        for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
            c = cell.copy()
            c[:, i] -= di
            c[:, j] -= dj
            ring.append(c)
            np.add.at(total, tuple(c.T), point)
            np.add.at(count, tuple(c.T), 1)
        quad = np.stack(ring, 1)
        turn = (v0 > 0) ^ (k == 1)          # so every face looks outward
        quad[turn] = quad[turn][:, ::-1]
        quads.append(quad)
    used = count > 0
    number = np.cumsum(used.ravel()).reshape(used.shape) - 1
    return total[used] / count[used][:, None], number[tuple(np.moveaxis(np.concatenate(quads), -1, 0))]


def relax(shape, verts, faces, rounds):
    """Spread the vertices evenly, keeping each one on the surface."""
    e = np.concatenate([faces[:, [k, (k + 1) % 4]] for k in range(4)])
    e = np.unique(np.sort(e, 1), axis=0)
    degree = np.bincount(e.ravel(), minlength=len(verts))[:, None]
    for i in range(rounds + 4):
        g = shape.gradient(verts)
        if i < rounds:
            mean = np.zeros_like(verts)
            np.add.at(mean, e[:, 0], verts[e[:, 1]])
            np.add.at(mean, e[:, 1], verts[e[:, 0]])
            step = mean / degree - verts
            step -= g * (step * g).sum(1, keepdims=True) / (g * g).sum(1, keepdims=True)
            verts = verts + 0.6 * step
            g = shape.gradient(verts)
        verts = verts - shape(verts)[:, None] * g / (g * g).sum(1, keepdims=True)
    return verts


# --------------------------------------------------------------------------
# Blender: small helpers


def lin(hexstr, alpha=1.0):
    """An sRGB hex colour as the linear RGBA Blender's nodes take."""
    h = hexstr.lstrip('#')
    rgb = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return (*(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in rgb), alpha)


def add_mesh(col, name, verts, faces, mats, index=None, parent=None):
    me = bpy.data.meshes.new(name)
    me.from_pydata(np.asarray(verts, float).tolist(), [], [list(map(int, f)) for f in faces])
    for m in mats:
        me.materials.append(m)
    if index is not None:
        me.polygons.foreach_set('material_index', np.asarray(index, 'i'))
    me.shade_smooth()
    me.update()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    ob.parent = parent
    return ob


def driver(owner, path, expr, index=-1, **props):
    """Drive owner.path by an expression of custom properties on his armature: name=(rig, 'property')."""
    fc = owner.driver_add(path, index) if index >= 0 else owner.driver_add(path)
    d = fc.driver
    d.type = 'SCRIPTED'
    for name, (rig, prop) in props.items():
        v = d.variables.new()
        v.name = name
        v.type = 'SINGLE_PROP'
        v.targets[0].id = rig
        v.targets[0].data_path = f'["{prop}"]'
    d.expression = expr
    return d


class Nodes:
    """A node tree, built without the ceremony."""

    def __init__(self, tree):
        self.tree = tree

    def __call__(self, kind, *inputs, name=None, **settings):
        n = self.tree.nodes.new(kind)
        if name:
            n.name = n.label = name
        for k, v in settings.items():
            setattr(n, k, v)
        for i, v in enumerate(inputs):
            if v is not None:
                self.put(n.inputs[i], v)
        return n

    def put(self, socket, v):
        if hasattr(v, 'is_output'):
            self.tree.links.new(v, socket)
        elif hasattr(v, 'outputs'):
            self.tree.links.new(v.outputs[0], socket)
        else:
            socket.default_value = v

    def math(self, op, a, b=None, c=None):
        return self('ShaderNodeMath', a, b, c, operation=op).outputs[0]


# --------------------------------------------------------------------------
# Blender: materials


def principled(name, color, **inputs):
    m = bpy.data.materials.new(name)
    if m.node_tree is None:
        m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = lin(color)
    for k, v in inputs.items():
        b.inputs[k.replace('_', ' ')].default_value = v
    m.diffuse_color = lin(color)
    return m, b


def make_materials():
    mats = {}
    mats['skin'], _ = principled('Jeet skin', SKIN, Roughness=0.42, Specular_IOR_Level=0.8, Specular_Tint=(0.88, 1, 1, 1), Subsurface_Weight=0.12, Subsurface_Scale=0.05,
                                 Subsurface_Radius=(0.25, 0.4, 1.0))
    mats['eye'], _ = principled('Jeet eye', EYE, Roughness=0.22, Specular_IOR_Level=0.42)
    mats['plastic'], _ = principled('Jeet white plastic', WHITE, Roughness=0.40)
    mats['pad'], _ = principled('Jeet ear pad', PERIWINKLE, Roughness=0.55)
    mats['cushion'], _ = principled('Jeet band cushion', '#3F4FD0', Roughness=0.55)
    mats['terry'], b = principled('Jeet towelling', WHITE, Roughness=0.95, Specular_IOR_Level=0.15, Sheen_Weight=0.25)
    n = Nodes(mats['terry'].node_tree)
    loops = n('ShaderNodeTexNoise', n('ShaderNodeTexCoord').outputs['Object'])
    loops.inputs['Scale'].default_value, loops.inputs['Detail'].default_value = 120.0, 3.0
    bump = n('ShaderNodeBump')
    bump.inputs['Strength'].default_value, bump.inputs['Distance'].default_value = 0.8, 0.006
    n.put(bump.inputs['Height'], loops.outputs[0])
    n.put(b.inputs['Normal'], bump)
    # A drop looks clear: near his own blue where you look straight into it, and
    # pale where it curves away. 'deep' says how milky the middle is.
    mats['drop'], b = principled('Jeet drop', '#B4C1F8', Roughness=0.16, Specular_IOR_Level=0.8)
    n = Nodes(mats['drop'].node_tree)
    edge = n.math('POWER', n('ShaderNodeLayerWeight', 0.5).outputs['Facing'], 1.5)
    milky = n('ShaderNodeAttribute', attribute_name='deep').outputs['Fac']
    mix = n('ShaderNodeMix', data_type='RGBA')
    n.put(mix.inputs[0], n.math('MAXIMUM', milky, edge))
    colour = [k for k in mix.inputs if k.type == 'RGBA']
    colour[0].default_value, colour[1].default_value = lin('#3358DE'), lin('#C3CFFC')
    n.put(b.inputs['Base Color'], next(k for k in mix.outputs if k.type == 'RGBA'))
    return mats


def mouth_material(rig):
    """A dark line while it's shut. Open, it's his darker blue inside: deepest
    under the lip and lighter toward the bottom, where the light gets in."""
    m, b = principled('Jeet mouth', MOUTH, Roughness=0.5, Specular_IOR_Level=0.25)
    n = Nodes(m.node_tree)
    deep = n('ShaderNodeAttribute', attribute_name='deep')
    ramp = n('ShaderNodeValToRGB', deep.outputs['Fac'])
    e = ramp.color_ramp.elements
    e[0].color, e[1].color = lin('#2A44C4'), lin('#060A38')
    e.new(0.16).color = lin(MOUTH)
    e.new(0.55).color = lin('#0F1A6B')
    mix = n('ShaderNodeMix', data_type='RGBA', name='Open')
    colour = [k for k in mix.inputs if k.type == 'RGBA']
    colour[0].default_value = lin('#15173F')
    n.put(colour[1], ramp.outputs[0])
    n.put(b.inputs['Base Color'], next(k for k in mix.outputs if k.type == 'RGBA'))
    driver(mix.inputs[0], 'default_value', 'min(1,2*(l+o))', l=(rig, 'mouth_laugh'), o=(rig, 'mouth_oh'))
    return m


# --------------------------------------------------------------------------
# Blender: his skeleton

SPINE = (('hips', UNDER, 0.46), ('spine.01', 0.46, 0.78), ('spine.02', 0.78, 1.10), ('head', 1.10, 1.58))
SEGMENTS = 10

CONTROLS = {                 # the custom properties: name -> (lowest, what it does)
    'look_x': (-1, 'His eyes slide to his left (+) or right (-)'),
    'look_y': (-1, 'His eyes slide up (+) or down (-)'),
    'blink': (0, 'Eyes closed'),
    'eyes_happy': (0, 'Thick arches'),
    'eyes_shut': (0, 'Asleep'),
    'eyes_squeeze': (0, '> <'),
    'eyes_wide': (0, 'Alarmed'),
    'mouth_smile': (0, 'A smile'),
    'mouth_laugh': (0, 'An open laugh'),
    'mouth_sad': (0, 'Turned down'),
    'mouth_oh': (0, 'A small round o'),
    'brows_sad': (0, 'Worried brows'),
    'brows_firm': (0, 'Determined brows'),
    'tear': (0, "A tear's whole life: it wells up, rolls and is gone at 1"),
    'sweat': (0, "A sweat drop's whole life: it swells, rolls and is gone at 1"),
    'gear_headband': (0, 'The headband'),
    'gear_headphones': (0, 'The headphones'),
    'gear_dumbbell': (0, 'The dumbbell, in his left hand'),
    'gear_towel': (0, 'The towel, in his right hand'),
    'sit': (0, 'Flattens him where he touches the ground'),
}


def build_rig(col, shape):
    data = bpy.data.armatures.new('Jeet_rig')
    rig = bpy.data.objects.new('Jeet_rig', data)
    col.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')

    def bone(name, head, tail, parent, z, joined=False, deform=False, scale='FULL'):
        b = data.edit_bones.new(name)
        b.head, b.tail = Vector(head), Vector(tail)
        b.align_roll(Vector(z))
        if parent:
            b.parent = data.edit_bones[parent]
        b.use_connect = joined
        b.use_deform = deform
        b.inherit_scale = scale

    front, up = (0, -1, 0), (0, 0, 1)
    bone('root', (0, 0, 0), (0, 0.25, 0), None, up, deform=True)      # its axes are the world's; it holds what lies on the floor
    last = 'root'
    for name, a, b in SPINE:
        bone(name, (0, 0, a), (0, 0, b), last, front, last != 'root', True, 'FULL' if last == 'root' else 'ALIGNED')
        last = name
    for side, sx in (('L', 1), ('R', -1)):
        def at(p):
            return p[0] * sx, p[1], p[2]
        # The arm. 'AVERAGE' passes his size down a limb, but not his squash.
        s, e, w, t = (at(shape.s + shape.d * a) for a in (0, ELBOW, WRIST, TIP))
        z = at(shape.t)
        stub = at(shape.s + shape.d * 0.05)
        bone(f'shoulder.{side}', s, stub, 'spine.02', z, scale='AVERAGE')
        bone(f'upper_arm.{side}', s, e, f'shoulder.{side}', z, False, True, 'AVERAGE')
        bone(f'forearm.{side}', e, w, f'upper_arm.{side}', z, True, True, 'AVERAGE')
        bone(f'hand.{side}', w, t, f'forearm.{side}', z, True, True, 'AVERAGE')
        bone(f'ik_hand.{side}', w, t, 'root', z)
        bone(f'pole_hand.{side}', at((.90, .60, .60)), at((.90, .60, .68)), 'spine.02', front, scale='NONE')
        bone(f'aim_arm.{side}', s, stub, f'shoulder.{side}', z, scale='AVERAGE')
        bone(f'elbow.{side}', e, at(shape.s + shape.d * (ELBOW + 0.04)), f'aim_arm.{side}', z, scale='AVERAGE')
        # The leg.
        h, k, a = (at((HIP[0], HIP[1], zz)) for zz in (HIP[2], KNEE_Z, ANKLE_Z))
        stub, toe = at((HIP[0], 0, HIP[2] - 0.05)), at((HIP[0], -TOE, ANKLE_Z))
        bone(f'hip.{side}', h, stub, 'hips', front, scale='AVERAGE')
        bone(f'thigh.{side}', h, k, f'hip.{side}', front, False, True, 'AVERAGE')
        bone(f'shin.{side}', k, a, f'thigh.{side}', front, True, True, 'AVERAGE')
        bone(f'foot.{side}', a, toe, f'shin.{side}', up, True, True, 'AVERAGE')
        bone(f'ik_foot.{side}', a, toe, 'root', up)
        bone(f'pole_foot.{side}', at((HIP[0], -.80, .45)), at((HIP[0], -.80, .53)), 'hips', front, scale='NONE')
        bone(f'aim_leg.{side}', h, stub, f'hip.{side}', front, scale='AVERAGE')
        bone(f'knee.{side}', k, at((HIP[0], 0, KNEE_Z - 0.04)), f'aim_leg.{side}', front, scale='AVERAGE')
    grip = Vector(shape.s + shape.d * (WRIST + .75 * (TIP - WRIST))) * Vector((-1, 1, 1))
    bone('towel', grip, grip + Vector((0, 0, -.1)), 'root', front, deform=True)
    bpy.ops.object.mode_set(mode='OBJECT')

    shown = data.collections.new('Bones')
    hidden = data.collections.new('Workings')
    hidden.is_visible = False
    for b in data.bones:
        (hidden if b.name.startswith(('aim_', 'elbow', 'knee', 'towel')) else shown).assign(b)
        if b.use_deform and not b.name.startswith(('hand', 'foot')):
            b.bbone_segments = SEGMENTS
        b.bbone_x = b.bbone_z = 0.02
    data.display_type = 'BBONE'
    rig.show_in_front = True
    for b in rig.pose.bones:
        b.rotation_mode = 'QUATERNION'
    for side in 'LR':
        limb(rig, side, ('shoulder', 'aim_arm', 'elbow', 'upper_arm', 'forearm', 'hand', 'ik_hand', 'pole_hand'),
             ELBOW, WRIST, bend=0.88)
        limb(rig, side, ('hip', 'aim_leg', 'knee', 'thigh', 'shin', 'foot', 'ik_foot', 'pole_foot'),
             HIP[2] - KNEE_Z, HIP[2] - ANKLE_Z, bend=0.55)
    held = rig.pose.bones['towel'].constraints.new('COPY_LOCATION')
    held.target, held.subtarget, held.head_tail = rig, 'hand.R', .75
    for name, (low, about) in CONTROLS.items():
        rig[name] = 0.0
        rig.id_properties_ui(name).update(min=low, max=1, soft_min=low, soft_max=1, default=0.0, description=about)
        rig.property_overridable_library_set(f'["{name}"]', True)
    return rig


def limb(rig, side, names, first, length, bend, soft=0.05):
    """A noodle from its base to its target, worked out exactly by drivers, not
    by an IK solver: the middle joint stands off the straight line toward the
    pole by what's left over of the limb's length. It never quite straightens,
    so it doesn't snap, and past its reach it stretches and keeps its volume.
    With bend under 1 some of the slack is taken up by squashing instead."""
    base, aim, mid, upper, lower, end, target, pole = (f'{n}.{side}' for n in names)

    def constrain(bone, kind, **settings):
        c = rig.pose.bones[bone].constraints.new(kind)
        for k, v in settings.items():
            setattr(c, k, v)

    # The base turns part of the way, so the limb leaves the body in the direction it's going.
    constrain(base, 'DAMPED_TRACK', target=rig, subtarget=target, track_axis='TRACK_Y', influence=0.65)
    constrain(aim, 'DAMPED_TRACK', target=rig, subtarget=target, track_axis='TRACK_Y')
    constrain(aim, 'LOCKED_TRACK', target=rig, subtarget=pole, track_axis='TRACK_X', lock_axis='LOCK_Y')

    def place(axis, expr):
        d = rig.pose.bones[mid].driver_add('location', axis).driver
        d.type = 'SCRIPTED'
        v = d.variables.new()
        v.name, v.type = 'd', 'LOC_DIFF'
        for t, b in zip(v.targets, (base, target)):
            t.id, t.bone_target = rig, b
        v = d.variables.new()
        v.name, v.type = 's', 'TRANSFORMS'
        t = v.targets[0]
        t.id, t.bone_target, t.transform_type, t.transform_space = rig, 'root', 'SCALE_AVG', 'WORLD_SPACE'
        d.expression = expr

    a = first / length
    slack = f'(1-pow(d/s/{length:g},2))'
    place(0, f'{bend * length * math.sqrt(a * (1 - a)):.5f}*sqrt(0.5*({slack}+sqrt({slack}*{slack}+{soft * soft:g})))')
    place(1, f'd/s*{a:.5f}-{first:g}')
    keep = dict(volume='VOLUME_XZX', keep_axis='SWING_Y', bulge=1.0)
    constrain(upper, 'STRETCH_TO', target=rig, subtarget=mid, rest_length=first, **keep)
    constrain(lower, 'STRETCH_TO', target=rig, subtarget=target, rest_length=length - first, **keep)
    constrain(end, 'COPY_ROTATION', target=rig, subtarget=target)


# --------------------------------------------------------------------------
# Blender: his skin

ARM_REACH, LEG_REACH = 0.070, 0.070      # how far a join spreads over the skin
SPINE_REACH = 0.09


def spine_weights(z):
    """How much each bone of the spine holds the skin at height z."""
    up = [smooth(a - SPINE_REACH, a + SPINE_REACH, z) for _, a, _ in SPINE[1:]]
    return dict(zip([s[0] for s in SPINE], [1 - up[0], up[0] - up[1], up[1] - up[2], up[2]]))


def skin_weights(shape, v):
    """Bone -> its hold on every vertex. The body lets go of a limb gradually,
    by how deep each point is in the one and in the other."""
    body, arm_l, arm_r, leg_l, leg_r = shape.parts(v)
    left = v[:, 0] >= 0
    arm = smooth(-ARM_REACH, ARM_REACH, body - np.where(left, arm_l, arm_r))
    leg = smooth(-LEG_REACH, LEG_REACH, body - np.where(left, leg_l, leg_r))
    arm = arm * (1 - leg)
    out = {n: w * (1 - arm - leg) for n, w in spine_weights(v[:, 2]).items()}
    a, _, _ = shape.along_arm(np.abs(v[:, :1]) * (1, 0, 0) + v * (0, 1, 1))
    fore, hand = smooth(ELBOW - .05, ELBOW + .05, a), smooth(WRIST - .025, WRIST + .035, a)
    shin = 1 - smooth(KNEE_Z - .03, KNEE_Z + .03, v[:, 2])
    foot = 1 - smooth(ANKLE_Z, ANKLE_Z + .045, v[:, 2])
    for side, mine in (('L', left), ('R', ~left)):
        out[f'upper_arm.{side}'] = mine * arm * (1 - fore)
        out[f'forearm.{side}'] = mine * arm * fore * (1 - hand)
        out[f'hand.{side}'] = mine * arm * fore * hand
        out[f'thigh.{side}'] = mine * leg * (1 - shin)
        out[f'shin.{side}'] = mine * leg * shin * (1 - foot)
        out[f'foot.{side}'] = mine * leg * shin * foot
    return out


def hold(ob, rig, weights):
    """Skin an object to his skeleton."""
    for name, w in weights.items():
        group = ob.vertex_groups.new(name=name)
        w = np.broadcast_to(w, len(ob.data.vertices))
        for i in np.flatnonzero(w > 1e-4):
            group.add([int(i)], float(w[i]), 'REPLACE')
    ob.parent = rig
    m = ob.modifiers.new('Skeleton', 'ARMATURE')
    m.object = rig
    m.use_deform_preserve_volume = True


def build_body(col, rig, shape, mats, h=0.011):
    verts, faces = shape.skin(h)
    ob = add_mesh(col, 'Jeet_body', verts, faces, [mats['skin']])
    rest = ob.data.attributes.new('rest', 'FLOAT_VECTOR', 'POINT')      # where each point of him was, for his face
    rest.data.foreach_set('vector', verts.astype('f').ravel())
    hold(ob, rig, skin_weights(shape, verts))
    m = ob.modifiers.new('Soft joins', 'CORRECTIVE_SMOOTH')
    m.factor, m.iterations, m.smooth_type = 0.5, 20, 'LENGTH_WEIGHTED'
    m = ob.modifiers.new('Ground', 'NODES')
    m.node_group = ground_nodes()
    sit = next(i.identifier for i in m.node_group.interface.items_tree if i.name == 'Sit')
    driver(ob, f'modifiers["Ground"].properties.inputs.{sit}.value', 'v', v=(rig, 'sit'))
    return ob


def ground_nodes():
    """When he sits, press whatever is under the ground flat against it."""
    g = bpy.data.node_groups.new('Jeet ground', 'GeometryNodeTree')
    g.interface.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
    g.interface.new_socket('Sit', in_out='INPUT', socket_type='NodeSocketFloat')
    g.interface.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
    n = Nodes(g)
    given = n('NodeGroupInput')
    xyz = n('ShaderNodeSeparateXYZ', n('GeometryNodeInputPosition'))
    z = xyz.outputs[2]
    root = n.math('SQRT', n.math('ADD', n.math('MULTIPLY', z, z), 0.012 ** 2))
    flat = n.math('MULTIPLY', n.math('ADD', z, root), 0.5)
    mixed = n.math('MULTIPLY_ADD', n.math('SUBTRACT', flat, z), given.outputs['Sit'], z)
    placed = n('ShaderNodeCombineXYZ', xyz.outputs[0], xyz.outputs[1], mixed)
    moved = n('GeometryNodeSetPosition')
    n.put(moved.inputs['Geometry'], given.outputs['Geometry'])
    n.put(moved.inputs['Position'], placed)
    n('NodeGroupOutput', moved)
    return g


# --------------------------------------------------------------------------
# Blender: his face, drawn flat: u metres round the front of his head, v up,
# and a height h off the skin. A node group wraps it on.


def ends(s, part):
    """1 along a stroke, and round to 0 at both ends over that part of it."""
    return np.sqrt(1 - np.clip((np.abs(s) - (1 - part)) / part, 0, 1) ** 2)


class Drawing:
    """The meshes of his face: every piece at rest, and as it is in each expression."""

    def __init__(self):
        self.points, self.faces, self.mats, self.deep, self.anchors, self.keys = [], [], [], [], [], {}
        self.count = 0

    def add(self, rest, faces, mat, deep=0.0, anchor=(0, 0, 0), **keys):
        """rest and each key are (n, 3) arrays of u, h, v. What has an anchor hangs from it."""
        self.points.append(rest)
        self.faces += [tuple(self.count + i for i in f) for f in faces]
        self.mats += [mat] * len(faces)
        self.deep.append(np.broadcast_to(deep, len(rest)))
        self.anchors.append(np.broadcast_to(anchor, (len(rest), 3)))
        for name, p in keys.items():
            self.keys.setdefault(name, []).append((self.count, p - rest))
        self.count += len(rest)

    def slide(self, name, start, du, dv):
        """A key that moves everything added since start along the skin."""
        n = self.count - start
        self.keys.setdefault(name, []).append((start, np.tile([du, 0.0, dv], (n, 1))))

    def build(self, col, rig, mats):
        flat = lambda p: np.stack([p[:, 0], -p[:, 1], p[:, 2]], 1)
        rest = np.concatenate(self.points)
        ob = add_mesh(col, 'Jeet_face', flat(rest), self.faces, mats, self.mats, rig)
        deep = ob.data.attributes.new('deep', 'FLOAT', 'POINT')
        deep.data.foreach_set('value', np.concatenate(self.deep).astype('f'))
        anchor = ob.data.attributes.new('anchor', 'FLOAT_VECTOR', 'POINT')
        anchor.data.foreach_set('vector', flat(np.concatenate(self.anchors)).astype('f').ravel())
        ob.shape_key_add(name='Basis')
        for name, moves in self.keys.items():
            p = rest.copy()
            for start, d in moves:
                p[start:start + len(d)] += d
            key = ob.shape_key_add(name=name)
            key.slider_min = -1
            key.data.foreach_set('co', flat(p).astype('f').ravel())
        return ob


def grid_faces(n, m):
    return [(i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1) for i in range(n - 1) for j in range(m - 1)]


EYE_N, EYE_M = 29, 13
MOUTH_N, MOUTH_M = 31, 9


def spread(n):
    """n places from -1 to 1, closer together near the ends."""
    return np.sin(np.linspace(-math.pi / 2, math.pi / 2, n))


def stroke(u, v, width, height, across=EYE_M, sink=0.003):
    """A domed line through the points (u, v)."""
    t = spread(across)
    du, dv = np.gradient(u), np.gradient(v)
    d = np.maximum(np.hypot(du, dv), 1e-9)
    nu, nv = -dv / d, du / d
    dome = np.sqrt(np.maximum(1 - t * t, 0))
    return np.stack([(u[:, None] + (nu * width)[:, None] * t).ravel(),
                     (height[:, None] * dome - sink).ravel(),
                     (v[:, None] + (nv * width)[:, None] * t).ravel()], 1)


def draw_eyes(art):
    s, one = spread(EYE_N), np.ones(EYE_N)
    faces = grid_faces(EYE_N, EYE_M)
    for side in (1, -1):
        cu, cv = side * EYES[0], EYES[1]

        def oval(a, b, h, up=0.0):
            r = np.sqrt(1 - s * s)
            return stroke(cu + a * s, (cv + up) * one, b * r, h * r)

        rest = oval(.0332, .0390, .0150)
        lid = rest.copy()                       # sad: the top is cut off on a slant, lower outside
        edge = cv + .0205 - side * .22 * (lid[:, 0] - cu)
        lid[:, 2] = smin(lid[:, 2], edge, .012)
        turn = np.radians(84) * s
        round_ = ends(s, .22)
        x = np.abs(s)
        art.add(rest, faces, 0,
                blink=stroke(cu + .035 * s, cv - .006 - .005 * (1 - s * s), .0055 * round_, .0065 * round_),
                eyes_happy=stroke(cu + .0345 * np.sin(turn), cv - .018 + .0330 * np.cos(turn),
                                  .0115 * round_, .0120 * round_),
                eyes_shut=stroke(cu + .0330 * np.sin(np.radians(74) * s), cv + .008 - .0215 * np.cos(np.radians(74) * s),
                                 .0068 * round_, .0080 * round_),
                eyes_squeeze=stroke(cu + side * (-.019 + .040 * np.sqrt(x * x + .012)), cv - .027 * s,
                                    .0082 * round_, .0100 * round_),
                eyes_wide=oval(.0385, .0500, .0175, .004),
                lids_sad=lid)


def draw_brows(art):
    s = spread(EYE_N)
    faces = grid_faces(EYE_N, EYE_M)
    round_ = ends(s, .2)
    for side in (1, -1):
        cu = side * .1045
        gone = np.tile([cu, -.010, EYES[1] + .055], (EYE_N * EYE_M, 1))
        x = side * s                            # -1 at the inner end
        art.add(gone, faces, 0,
                brows_sad=stroke(cu + .0375 * s, EYES[1] + .0625 - .0105 * x + .0090 * s * s,
                                 .0080 * round_, .0095 * round_),
                brows_firm=stroke(cu + .0375 * s, EYES[1] + .0555 + .0125 * x - .0030 * s * s,
                                  .0085 * round_, .0100 * round_))


def draw_mouth(art):
    s, t = spread(MOUTH_N), np.linspace(0, 1, MOUTH_M)
    lip = ((-.0020, -.0030), (.0002, .0008), (.0020, .0026), (.0044, .0028), (.0072, .0015), (.0104, .0001), (.0140, -.0020))

    def pair(u, v, r):
        """The two edges of a stroke of half width r."""
        du, dv = np.gradient(u), np.gradient(v)
        d = np.hypot(du, dv)
        k = r * ends(s, .26) / d
        return (np.stack([u + dv * k, v - du * k], 1), np.stack([u - dv * k, v + du * k], 1))

    def shape(low, high, dome, rim):
        """The dark inside, between its lower and upper edge, then the soft lip round it."""
        u = low[:, None] + (high - low)[:, None] * t[:, None]
        h = dome * np.sqrt(np.maximum(1 - (2 * t - 1) ** 2, 0)) * ends(s, .26)[:, None] + .0004
        inner = np.stack([u[..., 0].ravel(), np.broadcast_to(h, u.shape[:2]).ravel(), u[..., 1].ravel()], 1)
        loop = np.concatenate([low, high[-2:0:-1]])
        d = np.roll(loop, -1, 0) - np.roll(loop, 1, 0)
        d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
        out = np.stack([d[:, 1], -d[:, 0]], 1)
        for _ in range(2):                      # even out the turn at the corners
            out = out + .5 * (np.roll(out, 1, 0) + np.roll(out, -1, 0))
            out /= np.linalg.norm(out, axis=1, keepdims=True)
        rings = [np.stack([loop[:, 0] + out[:, 0] * o, np.full(len(loop), hh * (rim if hh > 0 else 1)),
                           loop[:, 1] + out[:, 1] * o], 1) for o, hh in lip]
        return inner, np.stack(rings, 1).reshape(-1, 3)

    z = MOUTH_Z
    top = z + .0200 + .0060 * s * s - .0150 * (1 - np.sqrt(1 - np.abs(s) ** 8))
    drop = top[0] - (top[0] - z + .0390) * (1 - np.abs(s) ** 2.6) ** .56
    oval = np.sqrt(1 - s * s)
    looks = dict(
        rest=shape(*pair(.0300 * s, z - .0010 * (1 - s * s), .0072), .0020, .20),
        mouth_smile=shape(*pair(.0425 * s, z + .0060 - .0215 * (1 - s * s), .0078), .0020, .35),
        mouth_sad=shape(*pair(.0320 * s, z - .0085 + .0165 * (1 - s * s), .0078), .0020, .25),
        mouth_laugh=shape(np.stack([.0530 * s, drop], 1), np.stack([.0530 * s, top], 1), 0.0, 1.0),
        mouth_oh=shape(np.stack([.0190 * s, z - .002 - .0235 * oval], 1), np.stack([.0190 * s, z - .002 + .0235 * oval], 1),
                       0.0, .9))
    inner, rim = (dict((k, v[i]) for k, v in looks.items()) for i in (0, 1))
    art.add(inner.pop('rest'), grid_faces(MOUTH_N, MOUTH_M), 1, np.tile(t, MOUTH_N), **inner)
    n, m = 2 * MOUTH_N - 2, len(lip)
    ring = [(((i + 1) % n) * m + j, i * m + j, i * m + j + 1, ((i + 1) % n) * m + j + 1) for i in range(n) for j in range(m - 1)]
    art.add(rim.pop('rest'), ring, 2, **rim)


DROPS = {                    # where each starts, how far it rolls, half width, length, how pointed, how solid
    'tear': dict(at=(-.1420, 1.2620), roll=.150, r=.0215, length=.068, point=1.1, solid=.72),
    'sweat': dict(at=(-.2330, 1.3000), roll=.150, r=.0195, length=.088, point=2.2, solid=.10),
}


def draw_drops(art):
    n, m = 25, 13
    th = np.linspace(0, math.pi, n)
    for name, d in DROPS.items():
        w = np.sin(th) * np.sin(th / 2) ** d['point']
        w = d['r'] * w / w.max()
        u, v = d['at'][0] + 0 * th, d['at'][1] + d['length'] / 2 * np.cos(th)
        full = stroke(u, v, w, .70 * w, m, sink=.0005)
        gone = np.tile([d['at'][0], -.012, d['at'][1] + d['length'] * .2], (n * m, 1))
        art.add(gone, grid_faces(n, m), 3, d['solid'], (d['at'][0], 0, d['at'][1]),
                **{name: full, f'{name}_roll': gone - (0, 0, d['roll'])})


def build_face(col, rig, body, mats):
    art = Drawing()
    for draw, x, y in ((draw_eyes, .0220, .0160), (draw_brows, .0160, .0130), (draw_mouth, .0110, .0080), (draw_drops, 0, 0)):
        start = art.count
        draw(art)
        art.slide('look_x', start, x, 0)
        art.slide('look_y', start, 0, y)
    ob = art.build(col, rig, [mats['eye'], mats['mouth'], mats['skin'], mats['drop']])
    keys = ob.data.shape_keys.key_blocks
    shut = dict(h=(rig, 'eyes_happy'), s=(rig, 'eyes_shut'), q=(rig, 'eyes_squeeze'))
    for name in art.keys:
        if name == 'blink':
            driver(keys[name], 'value', 'v*(1-min(1,h+s+q))', v=(rig, name), **shut)
        elif name == 'eyes_wide':
            driver(keys[name], 'value', 'v*(1-min(1,b+h+s+q))', v=(rig, name), b=(rig, 'blink'), **shut)
        elif name == 'lids_sad':
            driver(keys[name], 'value', 'v*(1-min(1,b+h+s+q+w))', v=(rig, 'brows_sad'), b=(rig, 'blink'),
                   w=(rig, 'eyes_wide'), **shut)
        elif name in DROPS:
            driver(keys[name], 'value', 'smoothstep(0,0.2,v)*(1-smoothstep(0.84,1,v))', v=(rig, name))
        elif name.endswith('_roll'):
            driver(keys[name], 'value', 'pow(max(0,(v-0.1)/0.9),1.5)', v=(rig, name[:-5]))
        else:
            driver(keys[name], 'value', 'v', v=(rig, name))
    m = ob.modifiers.new('On his skin', 'NODES')
    m.node_group = face_nodes(body)
    return ob


def face_nodes(body):
    """Wraps the flat drawing on: from the middle of his head, out through his
    skin as it was at rest, to wherever that spot of skin is now. A drop hangs
    from its anchor straight down, however he holds his head."""
    g = bpy.data.node_groups.new('Jeet face on skin', 'GeometryNodeTree')
    g.interface.new_socket('Geometry', in_out='INPUT', socket_type='NodeSocketGeometry')
    g.interface.new_socket('Geometry', in_out='OUTPUT', socket_type='NodeSocketGeometry')
    n = Nodes(g)

    def vector(op, a, b=None, out=0):
        return n('ShaderNodeVectorMath', a, b, operation=op).outputs[out]

    def split(v):
        return n('ShaderNodeSeparateXYZ', v).outputs

    def named(name):
        a = n('GeometryNodeInputNamedAttribute', data_type='FLOAT_VECTOR')
        a.inputs['Name'].default_value = name
        return a.outputs['Attribute']

    given = n('NodeGroupInput')
    skin = n('GeometryNodeObjectInfo', transform_space='RELATIVE')
    skin.inputs['Object'].default_value = body
    now = n('GeometryNodeCaptureAttribute', domain='POINT')
    now.capture_items.new('VECTOR', 'place')
    now.capture_items.new('VECTOR', 'normal')
    n.put(now.inputs['Geometry'], skin.outputs['Geometry'])
    n.put(now.inputs['place'], n('GeometryNodeInputPosition'))
    n.put(now.inputs['normal'], n('GeometryNodeInputNormal').outputs[0])
    rest = n('GeometryNodeSetPosition')
    n.put(rest.inputs['Geometry'], now.outputs['Geometry'])
    n.put(rest.inputs['Position'], named('rest'))

    def there(what, u, v):
        """What the skin carries at (u, v) on the drawing."""
        turn = n.math('DIVIDE', u, FACE_R)
        ray = n('GeometryNodeRaycast', data_type='FLOAT_VECTOR')
        n.put(ray.inputs['Target Geometry'], rest)
        n.put(ray.inputs['Attribute'], now.outputs[what])
        n.put(ray.inputs['Source Position'], n('ShaderNodeCombineXYZ', 0.0, 0.0, v))
        n.put(ray.inputs['Ray Direction'],
              n('ShaderNodeCombineXYZ', n.math('SINE', turn), n.math('MULTIPLY', n.math('COSINE', turn), -1.0), 0.0))
        ray.inputs['Ray Length'].default_value = 2.0
        return ray.outputs['Attribute']

    x, y, z = split(n('GeometryNodeInputPosition'))
    au, _, av = split(named('anchor'))
    step = 0.01
    here = there('place', au, av)
    slope_u = split(vector('SUBTRACT', there('place', n.math('ADD', au, step), av), here))[2]
    slope_v = split(vector('SUBTRACT', there('place', au, n.math('ADD', av, step)), here))[2]
    down = split(vector('NORMALIZE', n('ShaderNodeCombineXYZ', slope_u, 0.0, slope_v)))       # uphill, really
    ou, ov = n.math('SUBTRACT', x, au), n.math('SUBTRACT', z, av)
    hung_u = n.math('ADD', au, n.math('ADD', n.math('MULTIPLY', ou, down[2]), n.math('MULTIPLY', ov, down[0])))
    hung_v = n.math('ADD', av, n.math('SUBTRACT', n.math('MULTIPLY', ov, down[2]), n.math('MULTIPLY', ou, down[0])))
    hangs = n.math('GREATER_THAN', av, 0.5)
    u = n.math('MULTIPLY_ADD', hangs, n.math('SUBTRACT', hung_u, x), x)
    v = n.math('MULTIPLY_ADD', hangs, n.math('SUBTRACT', hung_v, z), z)
    off = n('ShaderNodeVectorMath', vector('NORMALIZE', there('normal', u, v)), operation='SCALE')
    n.put(off.inputs['Scale'], n.math('MULTIPLY', y, -1.0))
    moved = n('GeometryNodeSetPosition')
    n.put(moved.inputs['Geometry'], given.outputs['Geometry'])
    n.put(moved.inputs['Position'], vector('ADD', there('place', u, v), off))
    n('NodeGroupOutput', moved)
    return g


# --------------------------------------------------------------------------
# Blender: his gear


def tube(path, across, profile, closed=False):
    """Sweep a closed profile of (out, along-across) points along a path. path is
    (n, 3), across the (n, 3) direction the profile's second axis takes."""
    path, across = np.asarray(path, float), np.asarray(across, float)
    ahead = np.roll(path, -1, 0) - np.roll(path, 1, 0) if closed else np.gradient(path, axis=0)
    ahead /= np.linalg.norm(ahead, axis=1, keepdims=True)
    across = across / np.linalg.norm(across, axis=1, keepdims=True)
    out = np.cross(across, ahead)
    n = len(path)
    profile = np.asarray(profile, float)
    if profile.ndim == 2:
        profile = np.broadcast_to(profile, (n, *profile.shape))
    m = profile.shape[1]
    pts = path[:, None] + out[:, None] * profile[:, :, :1] + across[:, None] * profile[:, :, 1:]
    faces = [(i * m + j, i * m + (j + 1) % m, ((i + 1) % n) * m + (j + 1) % m, ((i + 1) % n) * m + j)
             for i in range(n if closed else n - 1) for j in range(m)]
    pts = pts.reshape(-1, 3)
    if not closed:
        k = len(pts)
        pts = np.concatenate([pts, path[:1], path[-1:]])
        faces += [(k, (j + 1) % m, j) for j in range(m)] + [(k + 1, (n - 1) * m + j, (n - 1) * m + (j + 1) % m) for j in range(m)]
    return pts, faces


def rounded(a, b, power=3.0, n=24):
    """A soft-cornered box outline, half a by half b."""
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    c, s = np.cos(t), np.sin(t)
    return np.stack([a * np.sign(c) * np.abs(c) ** (2 / power), b * np.sign(s) * np.abs(s) ** (2 / power)], 1)


def lathe(profile, n=40):
    """Turn (x along the axis, r) points about the x axis."""
    t = np.linspace(0, 2 * math.pi, n, endpoint=False)
    x, r = np.asarray(profile, float).T
    pts = np.stack([np.repeat(x, n), np.outer(r, np.cos(t)).ravel(), np.outer(r, np.sin(t)).ravel()], 1)
    m = len(x)
    faces = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(m - 1) for j in range(n)]
    return pts, faces


def disc(x0, x1, r, edge, steps=6):
    """The outline of a disc from x0 to x1 with round edges, for the lathe."""
    a = np.linspace(0, math.pi / 2, steps)
    left = [(x0 + edge * (1 - math.sin(t)), r - edge * (1 - math.cos(t))) for t in a[::-1]]
    right = [(x1 - edge * (1 - math.sin(t)), r - edge * (1 - math.cos(t))) for t in a]
    return [(x0, 0.0), (x0, (r - edge) * .5)] + left + right + [(x1, (r - edge) * .5), (x1, 0.0)]


def joined(*parts):
    """(points, faces, material index) parts as one mesh."""
    pts, faces, mats, k = [], [], [], 0
    for p, f, m in parts:
        pts.append(np.asarray(p, float))
        faces += [tuple(k + i for i in q) for q in f]
        mats += [m] * len(f)
        k += len(p)
    return np.concatenate(pts), faces, mats


def switch(ob, rig, prop, center):
    """Show a piece of gear by its custom property, growing from its middle."""
    ob.shape_key_add(name='Basis')
    key = ob.shape_key_add(name='gone')
    n = len(ob.data.vertices)
    key.data.foreach_set('co', np.tile(np.asarray(center, 'f'), n))
    driver(key, 'value', '1-v', v=(rig, prop))
    for path in ('hide_render', 'hide_viewport'):
        driver(ob, path, 'v<0.002', v=(rig, prop))


BAND = dict(z=1.412, tilt=0.024, half=0.051, thick=0.0130)


def build_headband(col, rig, shape, mats):
    n = 120
    th = np.linspace(0, 2 * math.pi, n, endpoint=False)
    z = BAND['z'] + BAND['tilt'] * np.cos(th)

    def at(zz):
        r = shape.bean.radius(zz) / np.sqrt(np.sin(th) ** 2 + (np.cos(th) / DEPTH) ** 2)
        return np.stack([r * np.sin(th), -r * np.cos(th), zz], 1)

    low, high = at(z - BAND['half'] * .8), at(z + BAND['half'] * .8)
    out = at(z) * (1, 1, 0)
    out /= np.linalg.norm(out, axis=1, keepdims=True)
    pts, faces = tube((low + high) / 2 + out * .0150, high - low, rounded(BAND['thick'], BAND['half'], 3.4, 40), True)
    ob = add_mesh(col, 'Jeet_headband', pts, faces, [mats['terry']])
    hold(ob, rig, spine_weights(pts[:, 2]))
    switch(ob, rig, 'gear_headband', (0, 0, BAND['z']))
    return ob


def build_headphones(col, rig, shape, mats):
    parts = []
    z, wide = 1.300, float(shape.bean.radius(1.300))
    for sx in (1, -1):
        pad, f = lathe(disc(wide - .030, wide + .042, .112, .031), 48)
        cup, g = lathe(disc(wide + .034, wide + .096, .087, .022), 48)
        for p, faces, m in ((pad, f, 1), (cup, g, 0)):
            p = p * (sx, .92, 1) + (0, 0, z)
            parts.append((p, faces if sx > 0 else [q[::-1] for q in faces], m))

    def arc(a, b, lo, hi, n):
        t = np.radians(np.linspace(lo, hi, n))
        return np.stack([a * np.cos(t), 0 * t, z + .02 + b * np.sin(t)], 1)

    across = lambda p: np.tile([0.0, 1.0, 0.0], (len(p), 1))
    for (a, b, lo, hi, n), prof, m in (((.314, .354, 34, 146, 60), rounded(.0140, .031, 3), 0),       # the band
                                       ((.294, .328, 47, 133, 50), rounded(.0130, .025, 2.4), 2),     # its cushion
                                       ((.314, .354, 6, 42, 20), rounded(.0085, .020, 3), 0),         # the sliders
                                       ((.314, .354, 138, 174, 20), rounded(.0085, .020, 3), 0)):
        p = arc(a, b, lo, hi, n)
        s = np.linspace(-1, 1, n)
        prof = prof[None] * ends(s, .05)[:, None, None].clip(.35)
        pts, faces = tube(p, across(p), prof)
        parts.append((pts, faces, m))
    pts, faces, index = joined(*parts)
    ob = add_mesh(col, 'Jeet_headphones', pts, faces, [mats['plastic'], mats['pad'], mats['cushion']], index)
    hold(ob, rig, spine_weights(pts[:, 2]))
    switch(ob, rig, 'gear_headphones', (0, 0, 1.45))
    return ob


SEATED_GRIP = (-0.313, 0.103, 0.252)       # where his right hand is when he sits with his towel
GRIP = 0.064                 # where he holds things: along his hand from the wrist


def build_dumbbell(col, rig, mats):
    parts = []
    for sx in (1, -1):
        p, f = lathe(disc(.112, .186, .096, .018), 56)
        h, g = lathe(disc(.170, .200, .027, .008), 32)
        for q, faces in ((p, f), (h, g)):
            parts.append((q * (sx, 1, 1), faces if sx > 0 else [k[::-1] for k in faces], 0))
    bar, f = lathe([(-.13, 0), (-.13, .021), (.13, .021), (.13, 0)], 24)
    parts.append((bar, f, 0))
    pts, faces, index = joined(*parts)
    ob = add_mesh(col, 'Jeet_dumbbell', pts, faces, [mats['plastic']], index, rig)
    in_hand(ob, rig, 'hand.L', Matrix.Translation((0, GRIP, 0)) @ Matrix.Rotation(R(12), 4, 'Y') @ Matrix.Rotation(R(8), 4, 'Z'))
    switch(ob, rig, 'gear_dumbbell', (0, 0, 0))
    return ob


def in_hand(ob, rig, bone, place):
    """Hang an object from a bone, placed from the bone's head along its own axes."""
    ob.parent = rig
    ob.parent_type = 'BONE'
    ob.parent_bone = bone
    ob.matrix_basis = Matrix.Translation((0, -rig.data.bones[bone].length, 0)) @ place


def curve(points, n):
    """n points along a smooth curve through the given ones."""
    p = np.asarray(points, float)
    k = np.linspace(0, len(p) - 1, n)
    i = np.clip(k.astype(int), 0, len(p) - 2)
    f = (k - i)[:, None]
    before, after = p[np.maximum(i - 1, 0)], p[np.minimum(i + 2, len(p) - 1)]
    a, b = p[i], p[i + 1]
    ta, tb = (b - before) / 2, (after - a) / 2
    return ((2 * f ** 3 - 3 * f ** 2 + 1) * a + (f ** 3 - 2 * f ** 2 + f) * ta + (3 * f ** 2 - 2 * f ** 3) * b + (f ** 3 - f ** 2) * tb)


TOWEL = dict(across=61, down=33, thick=.010)
# Where the towel's hem lies, from his right to his left, measured from right under
# his hand: out to his left, forward, and up off the floor.
HEM_FLOOR = ((-.335, .03, .000), (-.270, .07, .012), (-.200, .125, .000), (-.150, .10, .020), (-.095, .165, .000), (-.020, .15, .014),
             (.035, .175, .000), (.070, .13, .030), (.060, .08, .045), (.085, .125, .060), (.125, .10, .066))
HEM_HANGING = ((-.095, -.02, 0), (-.075, .04, 0), (-.045, .005, 0), (-.02, .055, 0), (.005, .01, 0), (.03, .06, 0),
               (.055, .012, 0), (.075, .05, 0), (.095, .0, 0))


def drape(grip, hem, spread):
    """A cloth from a fist at grip down to its hem: folds that start in the hand
    and open out. Where the hem is on the floor it lands and runs along it."""
    n, m = TOWEL['across'], TOWEL['down']
    a = np.linspace(-1, 1, n)
    end = curve(hem, n)
    top = np.stack([.030 * a, .012 * a + .010 * np.cos(9 * a), 0 * a + .012 - .020 * a * a], 1)
    end = end * (1, -1, 1)
    top = top * (1, -1, 1) + grip
    drop = grip[2] - end[:, 2]
    side = (end - top) * (1, 1, 0)
    p1 = top + side * .18 + np.stack([0 * a, 0 * a, -.42 * drop], 1)
    p2 = top + side * spread + np.stack([0 * a, 0 * a, -drop * (1.0 if spread > .3 else .72)], 1)
    t = np.linspace(0, 1, m)[None, :, None]
    pts = (1 - t) ** 3 * top[:, None] + 3 * t * (1 - t) ** 2 * p1[:, None] + 3 * t * t * (1 - t) * p2[:, None] + t ** 3 * end[:, None]
    return pts.reshape(-1, 3)


def build_towel(col, rig, mats):
    """It hangs free from his right hand. Sitting, its lower half lies on the floor and stays there."""
    n, m = TOWEL['across'], TOWEL['down']
    rest = np.array(rig.data.bones['towel'].head_local)
    hang = drape(np.zeros(3), np.array(HEM_HANGING) - (0, 0, .36), .12) + rest
    grip = np.array(SEATED_GRIP)
    lie = drape(grip * (0, 0, 1), np.array(HEM_FLOOR) + (0, 0, .004), .52) + grip * (1, 1, 0)
    down = np.tile(np.linspace(0, 1, m), n)
    held = 1 - smooth(.10, .95, down)          # what goes with his hand; the rest stays on the floor
    faces = grid_faces(n, m)
    ob = add_mesh(col, 'Jeet_towel', hang, faces, [mats['terry']])
    for name, w in (('towel', held), ('root', 1 - held)):
        group = ob.vertex_groups.new(name=name)
        for i, k in enumerate(w):
            group.add([i], float(k), 'REPLACE')
    ob.parent = rig
    ob.shape_key_add(name='Basis')
    # Undo what his bones will do to each point, so it lands exactly where it was laid.
    key = ob.shape_key_add(name='lying')
    key.data.foreach_set('co', (lie - held[:, None] * (grip - rest)).astype('f').ravel())
    driver(key, 'value', 'v', v=(rig, 'sit'))
    skin = ob.modifiers.new('Skeleton', 'ARMATURE')
    skin.object = rig
    thick = ob.modifiers.new('Thick', 'SOLIDIFY')
    thick.thickness, thick.offset, thick.use_even_offset = TOWEL['thick'], 0, False
    soft = ob.modifiers.new('Soft', 'SUBSURF')
    soft.levels = soft.render_levels = 1
    for path in ('hide_render', 'hide_viewport'):
        driver(ob, path, 'v<0.5', v=(rig, 'gear_towel'))
    return ob


def ribbon(path, width, thick, edge=.018):
    """A thick strip of folded cloth: a path in (across, up), swept over a width with soft edges."""
    path = np.asarray(path, float)
    d = np.gradient(path, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    normal = np.stack([-d[:, 1], d[:, 0]], 1)
    cut = rounded(width / 2, thick / 2, 5, 56)
    pts = np.stack([np.repeat(path[:, None, 0], len(cut), 1) + normal[:, None, 0] * cut[None, :, 1],
                    np.broadcast_to(cut[None, :, 0], (len(path), len(cut))),
                    path[:, None, 1] + normal[:, None, 1] * cut[None, :, 1]], -1)
    s = np.linspace(-1, 1, len(path))
    n, m = len(path), len(cut)
    faces = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(n - 1) for j in range(m)]
    pts = pts.reshape(-1, 3)
    k = len(pts)
    pts = np.concatenate([pts, [pts[:m].mean(0) - (d[0, 0] * edge * .5, 0, d[0, 1] * edge * .5)],
                          [pts[-m:].mean(0) + (d[-1, 0] * edge * .5, 0, d[-1, 1] * edge * .5)]])
    faces += [(k, (j + 1) % m, j) for j in range(m)] + [(k + 1, (n - 1) * m + j, (n - 1) * m + (j + 1) % m) for j in range(m)]
    return pts, faces


def build_still_props(scene, mats):
    """What lies on the floor in the sheet's stills and in none of his moves."""
    col = bpy.data.collections.new('Stills')
    scene.collection.children.link(col)
    # the mat: a rounded slab
    outline = rounded(.76, .30, 13, 120)
    layers = [(0, .985), (.004, 1), (.012, 1), (.016, .985)]
    pts = np.concatenate([np.concatenate([outline * k, np.full((len(outline), 1), z)], 1) for z, k in layers])
    m = len(outline)
    faces = [(i * m + j, i * m + (j + 1) % m, (i + 1) * m + (j + 1) % m, (i + 1) * m + j) for i in range(len(layers) - 1) for j in range(m)]
    faces += [tuple(range(m))[::-1], tuple((len(layers) - 1) * m + j for j in range(m))]
    mat = add_mesh(col, 'Mat', pts, faces, [mats['pad']])
    mat.location, mat.rotation_euler = (.27, .56, 0), (0, 0, R(-22))
    # the folded towel: over, round and back in on itself
    t, h, a = .034, .112, .115
    arc = lambda cx, cz, r, lo, hi, n: [(cx + r * math.cos(R(k)), cz + r * math.sin(R(k))) for k in np.linspace(lo, hi, n)]
    line = lambda x0, x1, z, n: [(x, z) for x in np.linspace(x0, x1, n)]
    r1, r2 = (h - t) / 2, (h - t) / 4 + .001
    path = (line(a + .02, -a + .01, t / 2, 24)[:-1] + arc(-a + .01, h / 2, r1, 270, 90, 18) + line(-a + .01, a, h - t / 2, 24)[1:-1]
            + arc(a, h - t / 2 - r2, r2, 90, -90, 12) + line(a, -a + .07, h - t / 2 - 2 * r2, 20)[1:])
    pts, faces = ribbon(path, .30, t)
    pts[:, 2] += .006 * np.sin(pts[:, 1] * 11 + 1) * smooth(.02, .10, pts[:, 2])
    towel = add_mesh(col, 'Folded towel', pts, faces, [mats['terry']])
    towel.location, towel.rotation_euler, towel.scale = (-.59, -.10, 0), (0, 0, R(62)), (1.2, 1.2, 1.15)
    # the puddle
    th = np.linspace(0, 2 * math.pi, 120, endpoint=False)
    parts = []
    for cx, cy, rx, ry, k in ((0, 0, .185, .085, 0), (.03, -.005, .0, .0, 1), (.155, .135, .034, .016, 2)):
        if rx:
            rr = 1 + (.10 * np.cos(3 * th + .6) + .08 * np.cos(5 * th + 2) + .05 * np.cos(2 * th)) * (k == 0)
            rings = [np.stack([cx + rx * rr * q * np.cos(th), cy + ry * rr * q * np.sin(th), 0 * th + z], 1)
                     for q, z in ((1, .0003), (.985, .0028), (.95, .0042), (.6, .0046))]
            f = [(i * 120 + j, i * 120 + (j + 1) % 120, (i + 1) * 120 + (j + 1) % 120, (i + 1) * 120 + j) for i in range(3) for j in range(120)]
            parts.append((np.concatenate(rings), f + [tuple(360 + j for j in range(120))], 0))
    pts, faces, index = joined(*parts)
    wet, b = principled('Puddle', '#D3DBFA', Roughness=0.10, Specular_IOR_Level=0.5, Alpha=0.55, Emission_Color=lin('#CBD5F8'), Emission_Strength=0.35)
    puddle = add_mesh(col, 'Puddle', pts, faces, [wet], index)
    puddle.location, puddle.rotation_euler = (.33, -.32, 0), (0, 0, R(4))
    return {'workout': (mat, towel), 'sad': (puddle,)}


# --------------------------------------------------------------------------
# Blender: the stage


def build_stage(scene):
    """Camera, lights and floor, and two view layers: him, lit by the light
    that comes back up off the floor, and the shadow he leaves on it."""
    col = bpy.data.collections.new('Stage')
    scene.collection.children.link(col)
    data = bpy.data.cameras.new('Camera')
    cam = bpy.data.objects.new('Camera', data)
    col.objects.link(cam)
    data.clip_start, data.clip_end = 0.1, 60
    scene.camera = cam
    Frame().aim(scene)
    groups = {}
    for name in ('Lights', 'Shadow lights'):
        groups[name] = bpy.data.collections.new(name)
        col.children.link(groups[name])
    for name, spec in {**LIGHTS, **SHADOW_LIGHTS}.items():
        d = bpy.data.lights.new(name, 'AREA')
        size_y = spec.get('size_y')
        d.shape = 'RECTANGLE' if size_y else 'DISK'
        d.size, d.energy = spec['size'], spec['watts']
        if size_y:
            d.size_y = size_y
        ob = bpy.data.objects.new(name, d)
        groups['Lights' if name in LIGHTS else 'Shadow lights'].objects.link(ob)
        at, target = Vector(spec['at']), Vector(spec.get('target', (0, 0, .8)))
        ob.location = at
        ob.rotation_euler = (target - at).to_track_quat('-Z', 'Y').to_euler()
    world = bpy.data.worlds.new('Sky')
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == 'BACKGROUND')
    bg.inputs['Color'].default_value = lin(SKY)
    bg.inputs['Strength'].default_value = SKY_LIGHT

    mat, _ = principled('Floor', '#E3E8F8', Roughness=0.9, Specular_IOR_Level=0.1)
    square = np.array([(-9, -7, 0), (9, -7, 0), (9, 9, 0), (-9, 9, 0)], float)
    floors = {}
    for name in ('Floor', 'Shadow floor'):
        c = bpy.data.collections.new(name)
        col.children.link(c)
        floors[name] = add_mesh(c, name, square, [(0, 1, 2, 3)], [mat])
    floors['Floor'].visible_camera = False
    floors['Shadow floor'].is_shadow_catcher = True
    him = scene.view_layers[0]
    him.name = 'Him'
    shadow = scene.view_layers.new('Shadow')

    def layer(view, *path):
        c = view.layer_collection
        for name in path:
            c = c.children[name]
        return c

    layer(him, 'Stage', 'Shadow floor').exclude = True
    layer(him, 'Stage', 'Shadow lights').exclude = True
    layer(shadow, 'Stage', 'Floor').exclude = True
    layer(shadow, 'Stage', 'Lights').exclude = True
    layer(shadow, 'Jeet').indirect_only = True
    dark = bpy.data.worlds.new('No sky')
    if dark.node_tree is None:
        dark.use_nodes = True
    next(n for n in dark.node_tree.nodes if n.type == 'BACKGROUND').inputs['Strength'].default_value = 0
    shadow.world_override = dark
    return col


LIGHTS = {                   # solved from the sheet's shading, tile by tile
    'Key': dict(at=(2.95, -1.70, 3.88), size=3.2, watts=175),
    'Fill': dict(at=(-3.0, -2.5, 2.2), size=3.0, watts=9),
    'Rim': dict(at=(-0.4, 1.7, 4.1), size=2.6, size_y=1.6, watts=18),
}
SKY_LIGHT = 0.47
SHADOW_LIGHTS = {            # only his shadow sees these: it falls to the left, and nothing darkens the floor before him
    'Shadow key': dict(at=(4.3, -1.9, 3.1), size=3.0, watts=100),
    'Shadow top': dict(at=(0.5, -0.2, 4.5), size=3.0, watts=32),
}


class Frame:
    """The spec's camera and a canvas: px to the metre at his depth, his origin across at x and the ground line up at ground."""

    def __init__(self, width=CANVAS, height=CANVAS, px=PX_PER_M, x=None, ground=GROUND):
        self.width, self.height, self.px = width, height, px
        self.x = width / 2 if x is None else x
        self.y = height - ground
        self.focal = px * CAM_BACK
        s, c = math.sin(CAM_TILT), math.cos(CAM_TILT)
        self.across = self.x
        self.level = self.y + self.focal * (CAM_BACK * s - CAM_Z * c) / (CAM_BACK * c + CAM_Z * s)

    def aim(self, scene, scale=1.0):
        cam, m = scene.camera, max(self.width, self.height)
        cam.location = (0, -CAM_BACK, CAM_Z)
        cam.rotation_euler = (math.pi / 2 - CAM_TILT, 0, 0)
        d = cam.data
        d.lens = LENS
        d.sensor_fit = 'HORIZONTAL' if self.width >= self.height else 'VERTICAL'
        d.sensor_width = d.sensor_height = LENS * m / self.focal
        d.shift_x = (self.width / 2 - self.across) / m
        d.shift_y = (self.level - self.height / 2) / m
        scene.render.resolution_x = round(self.width * scale)
        scene.render.resolution_y = round(self.height * scale)

    def project(self, p):
        """Where points land on the canvas, and how far they are."""
        p = np.asarray(p, float)
        s, c = math.sin(CAM_TILT), math.cos(CAM_TILT)
        y, z = p[..., 1] + CAM_BACK, p[..., 2] - CAM_Z
        far, up = y * c - z * s, y * s + z * c
        return np.stack([self.across + self.focal * p[..., 0] / far, self.level - self.focal * up / far, far], -1)


def render_settings(scene, samples):
    scene.render.engine = 'CYCLES'
    c = scene.cycles
    c.device = 'CPU'
    c.samples = samples
    c.use_adaptive_sampling = True
    c.adaptive_threshold = 0.02
    c.use_denoising = True
    c.denoiser = 'OPENIMAGEDENOISE'
    c.denoising_input_passes = 'RGB_ALBEDO_NORMAL'
    c.denoising_prefilter = 'NONE'
    c.denoising_quality = 'BALANCED'
    c.max_bounces, c.diffuse_bounces, c.glossy_bounces = 4, 2, 1
    c.transmission_bounces, c.volume_bounces, c.transparent_max_bounces = 1, 0, 6
    c.caustics_reflective = c.caustics_refractive = False
    c.blur_glossy = 1.0
    c.sample_clamp_indirect = 5.0
    r = scene.render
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


def render(scene, folder, name, samples, shadow_samples):
    """Render him and his shadow as folder/name.png and folder/name_shadow.png."""
    for layer, tail, n in (('Him', '', samples), ('Shadow', '_shadow', shadow_samples)):
        if n:
            scene.cycles.samples = n
            scene.render.resolution_percentage = 50 if tail else 100       # a shadow is soft
            scene.render.filepath = str(Path(folder) / f'{name}{tail}.png')
            bpy.ops.render.render(write_still=True, layer=layer)


def build(h=0.011):
    """A fresh scene with Jeet in it."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    scene = bpy.context.scene
    scene.name = 'Jeet'
    col = bpy.data.collections.new('Jeet')
    scene.collection.children.link(col)
    shape = Shape()
    mats = make_materials()
    rig = build_rig(col, shape)
    mats['mouth'] = mouth_material(rig)
    body = build_body(col, rig, shape, mats, h)
    build_face(col, rig, body, mats)
    build_headband(col, rig, shape, mats)
    build_headphones(col, rig, shape, mats)
    build_dumbbell(col, rig, mats)
    build_towel(col, rig, mats)
    build_stage(scene)
    return scene, rig, shape, mats


# --------------------------------------------------------------------------
# Posing him


def direction(up, fore, sx):
    """A way to point, in degrees: up from level, and fore round from his side to his front."""
    c = math.cos(R(up))
    return Vector((sx * c * math.cos(R(fore)), -c * math.sin(R(fore)), math.sin(R(up))))


def basis(y, z):
    """The turn whose Y axis is y, with Z as near to z as it can be."""
    y, z = Vector(y).normalized(), Vector(z)
    z = z - y * z.dot(y)
    z = (z if z.length > 1e-4 else y.orthogonal()).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


REST = dict(
    # his place and turn: yaw is to his own left, the camera's right
    x=0, y=0, yaw=0,
    q=1,                     # all of him squashed (under 1) or stretched
    # the hips: where they are and how they lean
    hx=0, hy=0, hz=0, hp=0, hs=0, ht=0, hq=1,
    # the bean above, bone by bone: p leans forward, s to his right, t turns to his left, q squashes or stretches
    ap=0, as_=0, at=0, aq=1, bp=0, bs=0, bt=0, bq=1, cp=0, cs=0, ct=0, cq=1,
    tummy=0,                 # how much wider his tummy is than it should be
    # each arm: which way the upper arm, forearm and hand point (up, fore), how far the shoulder has slid
    # up (sh) and forward (sf), its length, and where the thumb points
    Ru=-62, Ruf=10, Rf=-78, Rff=22, Rh=-88, Rhf=30, Rsh=-.05, Rsf=0, Rlong=1, Rthumb=(-.45, -1, .0),
    Lu=-62, Luf=10, Lf=-78, Lff=22, Lh=-88, Lhf=30, Lsh=-.05, Lsf=0, Llong=1, Lthumb=(-.45, -1, .0),
    # each foot: moved out x, back y and up z; p lifts the toes, w turns them out, r rolls the outside up
    Rx=0, Ry=0, Rz=0, Rp=0, Rw=6, Rr=0, Lx=0, Ly=0, Lz=0, Lp=0, Lw=6, Lr=0,
    fold=0,                  # how far his legs come round to the front of him, sitting
)


class Poser:
    """Sets his bones from a pose: a dict of the numbers in REST and of his custom properties."""

    BONES = ('root', 'hips', 'spine.01', 'spine.02', 'head', 'shoulder.L', 'shoulder.R', 'hip.L', 'hip.R', 'ik_hand.L', 'ik_hand.R',
             'pole_hand.L', 'pole_hand.R', 'ik_foot.L', 'ik_foot.R', 'pole_foot.L', 'pole_foot.R')

    def __init__(self, rig):
        self.rig, self.bones = rig, rig.pose.bones
        self.rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
        self.now = {}

    def above(self, name):
        """What a bone gets from its parent, the way Blender works it out: the
        matrix that places it, the turn it starts from, and the size passed on."""
        b = self.bones[name]
        if b.parent is None:
            return self.rest[name], self.rest[name].to_3x3(), (1, 1, 1)
        parent = self.now[b.parent.name]
        offset = self.rest[b.parent.name].inverted() @ self.rest[name]
        turn = parent.to_3x3()
        kind = b.bone.inherit_scale
        if kind == 'FULL':
            return parent @ offset, turn @ offset.to_3x3(), (1, 1, 1)
        size = [turn.col[i].length for i in range(3)]
        even = (size[0] * size[1] * size[2]) ** (1 / 3)
        size = {'ALIGNED': size, 'AVERAGE': [even] * 3}.get(kind, (1, 1, 1))
        return parent @ offset, turn.normalized() @ offset.to_3x3(), size

    def set(self, name, loc=(0, 0, 0), turn=None, size=(1, 1, 1)):
        """Give a bone its own place, turn and size, and work out where that puts it."""
        place, start, passed = self.above(name)
        turn = turn or Quaternion()
        b = self.bones[name]
        b.location, b.rotation_quaternion, b.scale = loc, turn, size
        m = (start @ turn.to_matrix() @ Matrix.Diagonal([p * k for p, k in zip(passed, size)])).to_4x4()
        m.translation = place @ Vector(loc)
        self.now[name] = m

    def put(self, name, at, turn=None):
        """Place a bone where at is in his armature's space, turned like the 3x3 matrix turn."""
        place, start, _ = self.above(name)
        q = (start.normalized().inverted() @ turn).to_quaternion() if turn else Quaternion()
        self.set(name, place.inverted() @ Vector(at), q)

    def bend(self, name, pitch, side, twist, size, below=(1, 1), loc=(0, 0, 0)):
        """size is (across, along). The bone below has already passed its own up."""
        q = Quaternion((0, 1, 0), R(twist)) @ Quaternion((0, 0, 1), R(side)) @ Quaternion((1, 0, 0), R(pitch))
        w, l = size[0] / below[0], size[1] / below[1]
        self.set(name, (loc[0], loc[2], -loc[1]), q, (w, l, w))

    def pose(self, values):
        p = {**REST, **values}
        self.set('root', (p['x'], p['y'], 0), Quaternion((0, 0, 1), R(p['yaw'])))
        below, loc = (1, 1), (p['hx'], p['hy'], p['hz'])
        for bone, k, soft in (('hips', 'h', 1), ('spine.01', 'a', .7), ('spine.02', 'b', 0), ('head', 'c', 0)):
            long = p['q'] * p[k + 'q']
            size = (1 + soft * p['tummy']) / math.sqrt(long), long
            self.bend(bone, p[k + 'p'], p['as_' if k == 'a' else k + 's'], p[k + 't'], size, below, loc)
            below, loc = size, (0, 0, 0)
        for side in 'RL':
            self.arm(side, p)
            self.leg(side, p)
        for name in CONTROLS:
            self.rig[name] = float(p.get(name, 0))
        self.rig.update_tag()

    def frame(self, bone):
        """The way a bone faces now, against how it stood at rest."""
        return (self.now[bone] @ self.rest[bone].inverted()).to_3x3().normalized()

    def arm(self, side, p):
        sx, chest = 1 if side == 'L' else -1, self.frame('spine.02')
        name = f'shoulder.{side}'
        root = self.above(name)[0].translation + chest @ Vector((0, -p[side + 'sf'], p[side + 'sh']))
        self.put(name, root)
        up, fore, hand = (chest @ direction(p[side + k], p[side + k + 'f'], sx) for k in 'ufh')
        thumb = Vector(p[side + 'thumb'])
        thumb = chest @ Vector((thumb.x * sx, thumb.y, thumb.z))
        long = p[side + 'long']
        elbow = root + up * ELBOW * long
        wrist = elbow + fore * (WRIST - ELBOW) * long
        self.put(f'ik_hand.{side}', wrist, basis(hand, thumb))
        out = elbow - (root + wrist) / 2
        out = out.normalized() if out.length > 2e-3 else chest @ Vector((.15 * sx, .7, -.7)).normalized()
        self.put(f'pole_hand.{side}', (root + wrist) / 2 + out * .6)

    def leg(self, side, p):
        sx, f = 1 if side == 'L' else -1, p['fold']
        name = f'hip.{side}'
        self.put(name, self.above(name)[0].translation + self.frame('hips') @ Vector((0, -.065 * f, -.02 * f)))
        rest = self.rest[f'ik_foot.{side}']
        at = rest.translation + Vector((p[side + 'x'] * sx, p[side + 'y'], p[side + 'z']))
        turn = (Matrix.Rotation(R(p[side + 'w']) * sx, 3, 'Z') @ Matrix.Rotation(-R(p[side + 'p']), 3, 'X')
                @ Matrix.Rotation(R(p[side + 'r']) * sx, 3, 'Y'))
        ground = self.now['root'] @ self.rest['root'].inverted()
        self.put(f'ik_foot.{side}', ground @ at, ground.to_3x3() @ turn @ rest.to_3x3())
        self.set(f'pole_foot.{side}')


# --------------------------------------------------------------------------
# The four poses of his sheet

STILLS = {
    'workout': dict(
        px=392.4, x=454.8, ground=751.4, yaw=24.3, hz=-.055, q=1.03,
        hp=-1.3, hs=-1.3, ap=5.4, as_=1.6, bp=-7.9, bs=1.5, cp=4.8, cs=4.3,
        Ru=-52.3, Ruf=1.9, Rf=-66.5, Rff=26.9, Rh=-90.7, Rhf=23.9, Rsh=-.029, Rsf=.031, Rlong=1, Rthumb=(-0.8, -0.5, 0.1),
        Lu=-9.4, Luf=26.5, Lf=39.1, Lff=35.4, Lh=83.4, Lhf=33.8, Lsh=-.026, Lsf=.004, Llong=1, Lthumb=(0, -1, 0.2),
        Rx=.026, Ry=0, Rw=-3, Lx=-.01, Ly=-.019, Lw=12.7,
        gear_headband=1, gear_dumbbell=1, sweat=.5),
    'happy': dict(
        px=380.3, x=458.9, ground=746.1, yaw=-12.3, hz=.062, q=.987,
        hp=4.2, hs=1.3, ap=-3.6, as_=.9, bp=-3.9, bs=-6.6, cp=-4.1, cs=-5.6,
        Ru=31.5, Ruf=2.3, Rf=54.4, Rff=-17.5, Rh=66.9, Rhf=12.6, Rsh=.023, Rsf=-.011, Rlong=1, Rthumb=(-1, -0.2, 0),
        Lu=22.6, Luf=29.7, Lf=61.6, Lff=-4.2, Lh=72, Lhf=.8, Lsh=.029, Lsf=.024, Llong=1, Lthumb=(-1, -0.2, 0),
        Rx=-.012, Ry=.047, Rz=.051, Rp=-51.6, Rw=.8, Rr=5.4, Lx=.09, Ly=.168, Lz=.068, Lp=-60.1, Lw=11.8, Lr=-.2,
        eyes_happy=1, mouth_laugh=1),
    'sad': dict(
        px=432, x=455.6, ground=743.7, yaw=36, hz=-.124, q=.942, tummy=.06,
        hp=-24, hs=-1.8, ap=14, as_=-.7, bp=21.3, bs=-5.1, cp=16.5, cs=-1.1,
        Ru=-53.2, Ruf=51.2, Rf=-64.1, Rff=53.9, Rh=-95.3, Rhf=28.2, Rsh=-.061, Rsf=.162, Rlong=1.02, Rthumb=(-0.8, -0.5, 0.1),
        Lu=-47.4, Luf=25.7, Lf=-55, Lff=35.4, Lh=-72.9, Lhf=37, Lsh=-.068, Lsf=.039, Llong=1.05, Lthumb=(-0.8, -0.5, 0.1),
        Rx=.009, Ry=-.261, Rz=.077, Rp=72.8, Rw=13.9, Rr=0, Lx=.067, Ly=-.256, Lz=.053, Lp=81.2, Lw=9.4, Lr=0,
        fold=.95, sit=1, brows_sad=1, mouth_sad=1, tear=.45, gear_towel=1),
    'dance': dict(
        px=387, x=459.7, ground=753.2, yaw=-3.4, hz=-.005, q=1.021,
        hp=-4.2, hs=1.8, ap=-1, as_=2.6, bp=-4.2, bs=-9.2, cp=3.9, cs=-7.7,
        Ru=7.1, Ruf=-1.9, Rf=48.1, Rff=-1.2, Rh=63, Rhf=-2.9, Rsh=-.005, Rsf=-.041, Rlong=1, Rthumb=(-1, -0.2, 0),
        Lu=-46.2, Luf=20, Lf=-25.4, Lff=13.6, Lh=-2.2, Lhf=-9.8, Lsh=.043, Lsf=-.015, Llong=1, Lthumb=(-0.2, -0.35, 1),
        Rx=-.041, Ry=-.02, Rw=12.2, Lx=.171, Ly=-.039, Lz=.076, Lp=8, Lw=15, Lr=-38,
        mouth_smile=1, gear_headphones=1),
}
