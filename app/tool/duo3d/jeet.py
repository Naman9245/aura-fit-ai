"""Jeet, the slim one of AURA FIT AI's two characters, built in Blender from code.

One script makes everything in design/duo3d/jeet/: the model and its skeleton,
ten looping moves, the renders (Cycles on the CPU), the sheets and the preview.
design/duo3d/SPEC.md is the contract he shares with Josh, and
design/duo3d/reference/jeet.webp is the design.

    pip install bpy==5.3.0 Pillow

    python app/tool/duo3d/jeet.py                       # everything
    python app/tool/duo3d/jeet.py --blend               # jeet.blend only
    python app/tool/duo3d/jeet.py --match               # match.png, his four poses beside the sheet
    python app/tool/duo3d/jeet.py --front               # front.png, without a face, and where it goes in front.json
    python app/tool/duo3d/jeet.py --moves idle,wave     # the clips of those moves
    python app/tool/duo3d/jeet.py --keys idle,wave      # eight small frames of each, to look at before a full render
    python app/tool/duo3d/jeet.py --post                # only the clips, manifest, sheet and preview, from the raw renders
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
  hip turn toward the hand and foot by themselves, and slide the root of the
  limb round his body, so the join stays soft; turn them too for a shrug. The
  face, the drops and the gear are custom properties on Jeet_rig, all from 0 to
  1 but look_x and look_y (-1 to 1). A drop's whole life is 0 to 1: it wells
  up, rolls and is gone again. sit flattens him where he touches the ground.
  Every move is an action on a muted track of Jeet_rig, so appending the
  collection Jeet brings them all. walk and run stay on the spot: their
  metres_per_second is how fast to move him, or the floor, so no foot slides.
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
SKIN = '#184FE1'
EYE = '#0B0C14'
MOUTH = '#1B2FB0'
WHITE = '#E4E4E4'               # under his bright light this comes out near white, with shading left to see it by
PERIWINKLE = '#8E8FF2'
SKY = '#E3E3E3'               # neutral, like his shadow: the app is white, and only he is blue
SKY_MIRRORED = '#6E86F5', '#F0F0F0'
SHADOW = '#3A3A3A'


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

HIP = (0.122, 0.0, 0.25)
LEG_R = 0.080
KNEE_Z, ANKLE_Z = 0.155, 0.060
FOOT = dict(a=0.083, b=0.098, y=-0.034, top=0.084, wide=0.034)
TOE = 0.13

# Where a limb's base turns: about the middle of his chest, and about the middle
# of his round bottom. The skin round the base goes with it, so the join slides
# over him and never pulls out into a web.
COLLAR, SOCKET = (0.0, 0.0, 0.885), (0.0, 0.0, 0.427)
ARM_SLIDE, LEG_SLIDE = 0.25, 0.40       # how much of a limb's swing its base takes on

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

    ARM_JOIN, LEG_JOIN, THUMB_JOIN, FOOT_JOIN = 0.075, 0.032, 0.020, 0.042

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
        s = np.clip(z, ANKLE_Z, HIP[2] + 0.04)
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
    mats['skin'], _ = principled('Jeet skin', SKIN, Roughness=0.42, Specular_IOR_Level=1.0, Specular_Tint=(0.95, 1, 1, 1),
                                 Subsurface_Weight=0.12, Subsurface_Scale=0.05, Subsurface_Radius=(0.25, 0.4, 1.0))
    mats['eye'], _ = principled('Jeet eye', EYE, Roughness=0.22, Specular_IOR_Level=0.42)
    mats['eyeball'], _ = principled('Jeet eye white', '#F2F2F2', Roughness=0.30, Specular_IOR_Level=0.4)
    mats['glint'], _ = principled('Jeet eye glint', '#FFFFFF', Roughness=0.30, Emission_Color=(1, 1, 1, 1), Emission_Strength=0.6)
    mats['plastic'], _ = principled('Jeet white plastic', WHITE, Roughness=0.40)
    mats['pad'], _ = principled('Jeet ear pad', PERIWINKLE, Roughness=0.55)
    mats['cushion'], _ = principled('Jeet band cushion', '#3F4FD0', Roughness=0.55)
    mats['terry'], b = principled('Jeet towelling', WHITE, Roughness=0.95, Specular_IOR_Level=0.15, Sheen_Weight=0.25)
    n = Nodes(mats['terry'].node_tree)
    loops = n('ShaderNodeTexNoise', n('ShaderNodeTexCoord').outputs['Object'])
    loops.inputs['Scale'].default_value, loops.inputs['Detail'].default_value = 120.0, 3.0
    bump = n('ShaderNodeBump')
    bump.inputs['Strength'].default_value, bump.inputs['Distance'].default_value = 0.45, 0.005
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
    'eyes_big': (0, 'Large white eyes with a black pupil, for a shock or close to the screen'),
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
        reach = Vector(w) - Vector(COLLAR)
        bone(f'shoulder.{side}', COLLAR, Vector(COLLAR) + reach.normalized() * .2, 'spine.02', up, deform=True)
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
        reach = Vector(a) - Vector(SOCKET)
        bone(f'hip.{side}', SOCKET, Vector(SOCKET) + reach.normalized() * .2, 'hips', front, deform=True)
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
        if b.use_deform and not b.name.startswith(('hand', 'foot', 'shoulder', 'hip.', 'root', 'towel')):
            b.bbone_segments = SEGMENTS
        b.bbone_x = b.bbone_z = 0.02
    data.display_type = 'BBONE'
    rig.show_in_front = True
    for b in rig.pose.bones:
        b.rotation_mode = 'QUATERNION'
    for side in 'LR':
        limb(rig, side, ('shoulder', 'aim_arm', 'elbow', 'upper_arm', 'forearm', 'hand', 'ik_hand', 'pole_hand'),
             ELBOW, WRIST, ARM_SLIDE, bend=0.88)
        limb(rig, side, ('hip', 'aim_leg', 'knee', 'thigh', 'shin', 'foot', 'ik_foot', 'pole_foot'),
             HIP[2] - KNEE_Z, HIP[2] - ANKLE_Z, LEG_SLIDE, bend=0.40, bulge=0.45)
    held = rig.pose.bones['towel'].constraints.new('COPY_LOCATION')
    held.target, held.subtarget, held.head_tail = rig, 'hand.R', .75
    for name, (low, about) in CONTROLS.items():
        rig[name] = 0.0
        rig.id_properties_ui(name).update(min=low, max=1, soft_min=low, soft_max=1, default=0.0, description=about)
        rig.property_overridable_library_set(f'["{name}"]', True)
    return rig


def limb(rig, side, names, first, length, slide, bend, bulge=1.0, soft=0.05):
    """A noodle from its base to its target, worked out exactly by drivers, not
    by an IK solver: the middle joint stands off the straight line toward the
    pole by what's left over of the limb's length. It never quite straightens,
    so it doesn't snap, and past its reach it stretches and keeps its volume.
    With bend under 1 some of the slack is taken up by squashing instead. Its
    base takes on a share of the swing, slide."""
    base, aim, mid, upper, lower, end, target, pole = (f'{n}.{side}' for n in names)

    def constrain(bone, kind, **settings):
        c = rig.pose.bones[bone].constraints.new(kind)
        for k, v in settings.items():
            setattr(c, k, v)

    constrain(base, 'DAMPED_TRACK', target=rig, subtarget=target, track_axis='TRACK_Y', influence=slide)
    constrain(aim, 'DAMPED_TRACK', target=rig, subtarget=target, track_axis='TRACK_Y')
    constrain(aim, 'LOCKED_TRACK', target=rig, subtarget=pole, track_axis='TRACK_X', lock_axis='LOCK_Y')

    def place(axis, expr):
        d = rig.pose.bones[mid].driver_add('location', axis).driver
        d.type = 'SCRIPTED'
        v = d.variables.new()
        v.name, v.type = 'd', 'LOC_DIFF'
        for t, b in zip(v.targets, (aim, target)):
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
    keep = dict(volume='VOLUME_XZX', keep_axis='SWING_Y', bulge=bulge)
    constrain(upper, 'STRETCH_TO', target=rig, subtarget=mid, rest_length=first, **keep)
    constrain(lower, 'STRETCH_TO', target=rig, subtarget=target, rest_length=length - first, **keep)
    constrain(end, 'COPY_ROTATION', target=rig, subtarget=target)


# --------------------------------------------------------------------------
# Blender: his skin

ARM_REACH, LEG_REACH = 0.070, 0.045      # how far a join spreads over the skin
PATCH = 0.17                 # how far round a limb's base the skin slides along with it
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
    near = {f'{n}.{side}': 1 - smooth(0, PATCH, d)
            for n, side, d in (('shoulder', 'L', arm_l), ('shoulder', 'R', arm_r), ('hip', 'L', leg_l), ('hip', 'R', leg_r))}
    total = np.maximum(1, sum(near.values()))
    out = {n: w / total * (1 - arm - leg) for n, w in near.items()}
    left_over = 1 - sum(near.values()) / total
    out.update({n: w * left_over * (1 - arm - leg) for n, w in spine_weights(v[:, 2]).items()})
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
BIG_EYE = (0.0470, 0.0600)   # half the width and height of a big white eye
PUPIL = (0.0270, 0.0320)
PUPIL_IN = 0.006             # a little toward his nose, so he looks at you and not past you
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
                eyes_big=oval(*PUPIL, .0055) + (-side * PUPIL_IN, .0135, 0),
                lids_sad=lid)


def draw_whites(art):
    """What's behind his pupils when his eyes are big: a white oval, flat enough
    in the middle for a pupil to slide on. Shut, it closes to a line under the skin."""
    s, t = spread(EYE_N), spread(EYE_M)
    faces = grid_faces(EYE_N, EYE_M)
    a, b = BIG_EYE
    for side in (1, -1):
        cu, cv = side * EYES[0], EYES[1]
        r = np.sqrt(1 - s * s)
        u, v = np.repeat(cu + a * s, EYE_M), cv + b * np.outer(r, t).ravel()
        round_ = np.clip(1 - (((u - cu) / a) ** 2 + ((v - cv) / b) ** 2) ** 2.2, 0, 1) ** .5
        art.add(np.stack([u, np.full(len(u), -.006), np.full(len(u), cv - .010)], 1), faces, 4,
                eyes_big=np.stack([u, .0135 * round_ - .001, v], 1))


def draw_glints(art):
    """The one highlight on each pupil."""
    s, t = spread(13), spread(7)
    faces = grid_faces(13, 7)
    for side in (1, -1):
        cu, cv = side * (EYES[0] - PUPIL_IN) + .0095, EYES[1] + .0125
        r = np.sqrt(1 - s * s)
        u, v = np.repeat(cu + .0068 * s, 7), cv + .0075 * np.outer(r, t).ravel()
        dome = np.sqrt(np.clip(1 - ((u - cu) / .0068) ** 2 - ((v - cv) / .0075) ** 2, 0, 1))
        art.add(np.tile([cu, -.008, cv - .02], (len(u), 1)), faces, 5, eyes_big=np.stack([u, .0170 + .0030 * dome, v], 1))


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
    for draw, x, y in ((draw_eyes, .0220, .0160), (draw_whites, .0050, .0010), (draw_glints, .0220, .0160),
                       (draw_brows, .0160, .0130), (draw_mouth, .0110, .0080), (draw_drops, 0, 0)):
        start = art.count
        draw(art)
        art.slide('look_x', start, x, 0)
        art.slide('look_y', start, 0, y)
    ob = art.build(col, rig, [mats['eye'], mats['mouth'], mats['skin'], mats['drop'], mats['eyeball'], mats['glint']])
    keys = ob.data.shape_keys.key_blocks
    shut = dict(h=(rig, 'eyes_happy'), s=(rig, 'eyes_shut'), q=(rig, 'eyes_squeeze'))
    for name in art.keys:
        if name == 'blink':
            driver(keys[name], 'value', 'v*(1-min(1,h+s+q))', v=(rig, name), **shut)
        elif name == 'eyes_wide':
            driver(keys[name], 'value', 'v*(1-min(1,b+h+s+q+g))', v=(rig, name), b=(rig, 'blink'), g=(rig, 'eyes_big'), **shut)
        elif name == 'eyes_big':
            driver(keys[name], 'value', 'v*(1-min(1,b+h+s+q))', v=(rig, name), b=(rig, 'blink'), **shut)
        elif name == 'lids_sad':
            driver(keys[name], 'value', 'v*(1-min(1,b+h+s+q+w+g))', v=(rig, 'brows_sad'), b=(rig, 'blink'),
                   w=(rig, 'eyes_wide'), g=(rig, 'eyes_big'), **shut)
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


SEATED = 0.17                                # how far back he sits down, so his feet stay about where he stood
SEATED_GRIP = (-0.380, -0.068, 0.242)       # where his right hand is when he sits with his towel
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
    bg.inputs['Strength'].default_value = SKY_LIGHT
    n = Nodes(world.node_tree)

    def mix(name, by, a, b):
        m = n('ShaderNodeMix', data_type='RGBA', name=name)
        n.put(m.inputs[0], by)
        for socket, v in zip([k for k in m.inputs if k.type == 'RGBA'], (a, b)):
            n.put(socket, v)
        return next(k for k in m.outputs if k.type == 'RGBA')

    # What lights him is neutral. What his gloss mirrors is a deep blue on the left and pale on the right.
    x = n('ShaderNodeSeparateXYZ', n('ShaderNodeTexCoord').outputs['Generated']).outputs[0]
    mirrored = mix('Mirrored', n('ShaderNodeMapRange', x, -.1, .9).outputs[0], lin(SKY_MIRRORED[0]), lin(SKY_MIRRORED[1]))
    n.put(bg.inputs['Color'], mix('Seen', n('ShaderNodeLightPath').outputs['Is Glossy Ray'], lin(SKY), mirrored))

    mat, _ = principled('Floor', '#E9E9E9', Roughness=0.9, Specular_IOR_Level=0.1)
    square = np.array([(-9, -7, 0), (9, -7, 0), (9, 9, 0), (-9, 9, 0)], float)
    floors = {}
    for name in ('Floor', 'Shadow floor'):
        c = bpy.data.collections.new(name)
        col.children.link(c)
        floors[name] = add_mesh(c, name, square, [(0, 1, 2, 3)], [mat])
    floors['Floor'].visible_camera = floors['Floor'].visible_glossy = False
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
    'Key': dict(at=(2.95, -1.70, 3.88), size=3.2, watts=180),
    'Fill': dict(at=(-3.0, -2.5, 2.2), size=3.0, watts=9),
    'Rim': dict(at=(-0.4, 1.7, 4.1), size=2.6, size_y=1.6, watts=18),
}
SKY_LIGHT = 0.55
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
    for layer, tail, n in (('Shadow', '_shadow', shadow_samples), ('Him', '', samples)):
        if n:
            scene.cycles.samples = n
            scene.render.resolution_percentage = 50 if tail else 100       # a shadow is soft
            part = Path(folder) / f'part_{os.getpid()}.png'
            scene.render.filepath = str(part)
            bpy.ops.render.render(write_still=True, layer=layer)
            os.replace(part, Path(folder) / f'{name}{tail}.png')           # so a stopped render leaves nothing half done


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
    # each arm: which way the upper arm, forearm and hand point (up, fore), how far its base has turned
    # up (sh) and forward (sf) besides what it does by itself, its length, and where the thumb points
    Ru=-62, Ruf=10, Rf=-78, Rff=22, Rh=-88, Rhf=30, Rsh=0, Rsf=0, Rlong=1, Rthumb=(-.45, -1, .0),
    Lu=-62, Luf=10, Lf=-78, Lff=22, Lh=-88, Lhf=30, Lsh=0, Lsf=0, Llong=1, Lthumb=(-.45, -1, .0),
    # each foot: moved out x, back y and up z; p lifts the toes, w turns them out, r rolls the outside up
    Rx=0, Ry=0, Rz=0, Rp=0, Rw=6, Rr=0, Lx=0, Ly=0, Lz=0, Lp=0, Lw=6, Lr=0,
    fold=0,                  # how far the bases of his legs have come round to the front of him, sitting, in degrees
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
        even = abs(turn.determinant()) ** (1 / 3)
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

    def swing(self, name, joint, toward, share):
        """A limb's base turns a share of the way toward where the limb goes. Returns where its joint ends up."""
        m = self.now[name]
        at, y = m.translation, m.to_3x3().col[1].normalized()
        turn = Quaternion().slerp(y.rotation_difference(toward - at), share)
        return at + turn @ (m @ (self.rest[name].inverted() @ joint) - at)

    def arm(self, side, p):
        sx, chest = 1 if side == 'L' else -1, self.frame('spine.02')
        name = f'shoulder.{side}'
        own = Matrix.Rotation(-R(p[side + 'sf']) * sx, 3, 'Z') @ Matrix.Rotation(-R(p[side + 'sh']) * sx, 3, 'Y')
        self.put(name, self.above(name)[0].translation, chest @ own @ self.rest[name].to_3x3())
        up, fore, hand = (chest @ direction(p[side + k], p[side + k + 'f'], sx) for k in 'ufh')
        thumb = Vector(p[side + 'thumb'])
        thumb = chest @ Vector((thumb.x * sx, thumb.y, thumb.z))
        joint, long = self.rest[f'upper_arm.{side}'].translation, p[side + 'long']
        reach = (up * ELBOW + fore * (WRIST - ELBOW)) * long
        root = self.now[name] @ (self.rest[name].inverted() @ joint)
        for _ in range(12):                     # the base follows the wrist, and the wrist hangs from the base
            root = self.swing(name, joint, root + reach, ARM_SLIDE)
        elbow, wrist = root + up * ELBOW * long, root + reach
        self.put(f'ik_hand.{side}', wrist, basis(hand, thumb))
        out = elbow - (root + wrist) / 2
        out = out.normalized() if out.length > 2e-3 else chest @ Vector((.15 * sx, .7, -.7)).normalized()
        self.put(f'pole_hand.{side}', (root + wrist) / 2 + out * .6)
        self.joints = {**getattr(self, 'joints', {}), f'upper_arm.{side}': root}

    def leg(self, side, p):
        sx = 1 if side == 'L' else -1
        name = f'hip.{side}'
        rest = self.rest[f'ik_foot.{side}']
        at = rest.translation + Vector((p[side + 'x'] * sx, p[side + 'y'], p[side + 'z']))
        turn = (Matrix.Rotation(R(p[side + 'w']) * sx, 3, 'Z') @ Matrix.Rotation(-R(p[side + 'p']), 3, 'X')
                @ Matrix.Rotation(R(p[side + 'r']) * sx, 3, 'Y'))
        ground = self.now['root'] @ self.rest['root'].inverted()
        self.put(f'ik_foot.{side}', ground @ at, ground.to_3x3() @ turn @ rest.to_3x3())
        own = Matrix.Rotation(-R(p['fold']), 3, 'X')
        self.put(name, self.above(name)[0].translation, self.frame('hips') @ own @ self.rest[name].to_3x3())
        self.joints[f'thigh.{side}'] = self.swing(name, self.rest[f'thigh.{side}'].translation, ground @ at, LEG_SLIDE)
        self.set(f'pole_foot.{side}')


# --------------------------------------------------------------------------
# The four poses of his sheet

STILLS = {
    'workout': dict(
        px=395.1, x=455.2, ground=755.2, yaw=23.5, hz=-.053, q=1.033,
        hp=-1.5, hs=-1.8, ap=4.4, as_=3.7, bp=-10.4, bs=-3.1, cp=8, cs=7.2,
        Ru=-55.5, Ruf=2.5, Rf=-74.2, Rff=24, Rh=-98.1, Rhf=28.5, Rsh=-1, Rsf=2, Rlong=.997, Rthumb=(-0.8, -0.5, 0.1),
        Lu=-15.8, Luf=21.4, Lf=43.4, Lff=31.7, Lh=79.7, Lhf=40.6, Lsh=-4.7, Lsf=3.1, Llong=1.002, Lthumb=(0, -1, 0.2),
        Rx=.019, Ry=.008, Rw=2.3, Lx=-.007, Ly=-.015, Lw=15.5,
        gear_headband=1, gear_dumbbell=1, sweat=.5),
    'happy': dict(
        px=380.4, x=457.7, ground=750, yaw=-11.3, hz=.064, q=.99,
        hp=4.4, hs=.4, ap=-2.8, as_=1.6, bp=-2.7, bs=-6.3, cp=-6, cs=-5,
        Ru=30.5, Ruf=-1.1, Rf=48.8, Rff=-23.7, Rh=66.9, Rhf=16.1, Rsh=2.5, Rsf=-1.3, Rlong=.983, Rthumb=(-1, -0.2, 0),
        Lu=27.2, Luf=34.4, Lf=59.2, Lff=-3, Lh=70.4, Lhf=.9, Lsh=-2.2, Lsf=2.7, Llong=.971, Lthumb=(-1, -0.2, 0),
        Rx=-.01, Ry=.11, Rz=.066, Rp=-64.3, Rw=4.2, Rr=2.5, Lx=.104, Ly=.173, Lz=.11, Lp=-71.6, Lw=15.5, Lr=-2.5,
        eyes_happy=1, mouth_laugh=1),
    'sad': dict(
        px=430.6, x=456.9, ground=741.7, yaw=36.7, hx=-.003, hz=-.13, q=.945, tummy=.1,
        hp=-21.7, hs=2, ap=15.8, as_=-1.8, bp=21.1, bs=-7.2, cp=12.8, cs=-.3,
        Ru=-44.8, Ruf=58.6, Rf=-48.6, Rff=74.4, Rh=-92.2, Rhf=30.4, Rsh=-4.8, Rsf=12.1, Rlong=1.208, Rthumb=(-0.8, -0.5, 0.1),
        Lu=-46.6, Luf=26.7, Lf=-50.1, Lff=21.8, Lh=-68.2, Lhf=43.2, Lsh=-5.4, Lsf=3.1, Llong=1.24, Lthumb=(-0.8, -0.5, 0.1),
        Rx=-.005, Ry=-.245, Rz=.058, Rp=71.4, Rw=-11.3, Rr=-1.9, Lx=.078, Ly=-.246, Lz=.052, Lp=70.3, Lw=8.1, Lr=-5.5,
        fold=8.8, sit=1, brows_sad=1, mouth_sad=1, tear=.45, gear_towel=1, ct=-8, at=1.3, bt=.8),
    'dance': dict(
        px=387.9, x=461.5, ground=756, yaw=-3, hz=-.003, q=1.028,
        hp=-5.3, hs=.9, ap=-1.3, as_=4.1, bp=-4.3, bs=-8.7, cp=6.4, cs=-9.6,
        Ru=1.4, Ruf=-2.7, Rf=47.4, Rff=10.8, Rh=67.9, Rhf=-5, Rsh=-1.2, Rsf=-2.1, Rlong=.979, Rthumb=(-1, -0.2, 0),
        Lu=-39.9, Luf=18.4, Lf=-19, Lff=9.6, Lh=-2.1, Lhf=-21, Lsh=1.3, Lsf=.4, Llong=.939, Lthumb=(-0.2, -0.35, 1),
        Rx=-.037, Ry=-.025, Rw=17.1, Lx=.175, Ly=-.008, Lz=.077, Lp=7.8, Lw=13.4, Lr=-32.1,
        mouth_smile=1, gear_headphones=1),
}


# --------------------------------------------------------------------------
# Motion: every channel is one loop, a number for each frame


def loop(n, keys, lag=0.0):
    """A smooth loop of n frames through (frame, value) keys. It eases to a stop
    at every high and low, and two equal keys hold. Values can be tuples."""
    keys = sorted((f % n, v) for f, v in keys)
    f = np.array([k[0] for k in keys], float)
    v = np.array([k[1] for k in keys], float).reshape(len(keys), -1)
    f, v = np.concatenate([f - n, f, f + n]), np.concatenate([v, v, v])
    gap = np.diff(f)[:, None]
    rise = np.diff(v, axis=0) / gap
    a, b, ga, gb = rise[:-1], rise[1:], gap[:-1], gap[1:]
    with np.errstate(divide='ignore', invalid='ignore'):
        slope = np.where(a * b > 0, 3 * (ga + gb) / ((2 * gb + ga) / a + (gb + 2 * ga) / b), 0)
    slope = np.concatenate([0 * v[:1], slope, 0 * v[:1]])
    t = (np.arange(n) - lag) % n
    i = np.clip(np.searchsorted(f, t, 'right') - 1, 0, len(f) - 2)
    g = gap[i]
    u = (t - f[i])[:, None] / g
    out = ((1 + 2 * u) * (1 - u) ** 2 * v[i] + u * (1 - u) ** 2 * g * slope[i]
           + u * u * (3 - 2 * u) * v[i + 1] + u * u * (u - 1) * g * slope[i + 1])
    return out[:, 0] if out.shape[1] == 1 else out


def shift(x, late):
    """The same loop, late frames later."""
    n = len(x)
    t = np.arange(n) - late
    i = np.floor(t).astype(int)
    u = (t - i).reshape(-1, *[1] * (np.ndim(x) - 1))
    a, b, c, d = (x[(i + k) % n] for k in (-1, 0, 1, 2))
    return b + u / 2 * (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a)))


def spring(x, hz, damping):
    """Something loose that follows x: it comes after, goes past and settles. Run round until it repeats."""
    n, sub = len(x), 12
    fine = np.concatenate([shift(x, -k / sub)[:, None] for k in range(sub)], 1).ravel()
    w, dt = 2 * math.pi * hz, 1 / FPS / sub
    p, v, out = fine[0], 0.0, None
    for _ in range(12):
        out = np.empty(len(fine))
        for i, target in enumerate(fine):
            v += (w * w * (target - p) - 2 * damping * w * v) * dt
            p += v * dt
            out[i] = p
    return np.roll(out, 1)[::sub]


def cycle(n, times=1, peak=0.0):
    """A cosine that goes round so many times in the loop, 1 at the frame peak."""
    return np.cos(2 * math.pi * times * (np.arange(n) - peak) / n)


def whip(kind, x, gains=(1, 1, 1, 1), lags=(0, 1.5, 3, 4.5)):
    """Bend the bean along x, a lean in degrees: hips first and the head last."""
    held, out = 0, {}
    for key, g, late in zip('habc', gains, lags):
        lean = shift(x, late) * g
        out['as_' if key + kind == 'as' else key + kind] = lean - held
        held = lean
    return out


def add(*channels):
    """Several sets of channels as one. Where they share one, it's their sum."""
    out = {}
    for ch in channels:
        for k, v in ch.items():
            out[k] = out[k] + v if k in out else v
    return out


LATE = dict(f=1.5, ff=1.5, h=3.0, hf=3.0, thumb=2.5)      # a hand trails its forearm, which trails the arm


def arm(side, u, uf, f, ff, h, hf, thumb, **more):
    return {side + k: v for k, v in dict(u=u, uf=uf, f=f, ff=ff, h=h, hf=hf, thumb=thumb, **more).items()}


def play(n, *keys, trail=1.0):
    """Channels through whole poses: (frame, pose, pose...). A channel is keyed only where a pose names it."""
    at = {}
    for frame, *poses in keys:
        for pose in poses:
            for k, v in pose.items():
                at.setdefault(k, []).append((frame, v))
    return {k: loop(n, v, trail * LATE.get(k[1:], 0) if k[0] in 'RL' else 0) for k, v in at.items()}


def blink(n, *frames):
    """Shut at each of these frames."""
    out = np.zeros(n)
    for f in frames:
        for k, v in ((-2, .25), (-1, .85), (0, 1), (1, .8), (2, .35), (3, .08)):
            out[(f + k) % n] = max(out[(f + k) % n], v)
    return out


def swing(out, fore):
    """A hanging arm as (up, fore): so far out from his side, and swung so far forward. Arrays welcome."""
    a, b = np.radians(out), np.radians(fore)
    x, y, z = np.sin(a), np.cos(a) * np.sin(b), -np.cos(a) * np.cos(b)
    return np.degrees(np.arcsin(z)), np.degrees(np.arctan2(y, x))


def belly(hz, much=1.0):
    """How far his tummy spreads, a beat after his hips stop."""
    return much * 1.6 * (hz - spring(hz, 3.4, .28))


class Sole:
    """The underside of his foot, to stand it on the ground however it's turned."""

    def __init__(self, shape):
        g = np.stack(np.meshgrid(np.linspace(-.09, .09, 25), np.linspace(-.14, .09, 40), np.linspace(0, .10, 14), indexing='ij'), -1).reshape(-1, 3)
        p = g + (HIP[0], 0, 0)
        self.p = g[np.abs(shape.leg(p)) < .006] - (0, 0, ANKLE_Z)

    def lift(self, pitch, roll=0.0):
        """How far up his ankle has to go for the lowest bit of the foot to just touch the ground."""
        a, b = -R(pitch), R(roll)
        x, y, z = self.p.T
        z1 = -x * math.sin(b) + z * math.cos(b)
        return max(0.0, -ANKLE_Z - (y * math.sin(a) + z1 * math.cos(a)).min())


def roll(pitch):
    """How far back his ankle goes as the foot rocks on its heel (toes up) or rolls onto its toes (toes down)."""
    a = np.radians(np.abs(pitch))
    onto_toes = -.110 * (1 - np.cos(a)) - ANKLE_Z * np.sin(a)
    on_heel = .050 * (1 - np.cos(a)) + ANKLE_Z * np.sin(a)
    return np.where(np.asarray(pitch) < 0, onto_toes, on_heel)


def step(n, sole, start, reach, duty, lift, heel, toe, high=.42):
    """One foot of a walk on the spot. It lands on its heel at frame start, goes
    back under him at the ground's own speed, rolls off its toes and swings through."""
    y, z, p = np.empty(n), np.empty(n), np.empty(n)
    speed = 2 * reach / duty                    # over the whole loop
    for i in range(n):
        u = ((i - start) / n) % 1
        if u < duty:
            s = u / duty
            pitch = heel * (1 - float(smooth(0, .22, s))) - toe * float(smooth(.62, 1.02, s))
            y[i], air = -reach + speed * u + float(roll(pitch)), 0
        else:
            s = (u - duty) / (1 - duty)
            pitch = float(np.interp(0, [0], [0])) + (-toe * (1 - float(smooth(.0, .62, s))) + heel * float(smooth(.55, 1, s)))
            v = speed * (1 - duty)              # leaves and lands at the ground's speed, so nothing jerks
            h = 2 * s ** 3 - 3 * s ** 2 + 1, s ** 3 - 2 * s ** 2 + s, 3 * s ** 2 - 2 * s ** 3, s ** 3 - s ** 2
            flat = h[0] * reach + h[1] * v - h[2] * reach + h[3] * v
            y[i] = flat + float(roll(pitch))
            air = lift * math.sin(math.pi * s ** (math.log(.5) / math.log(high))) ** 1.5
        p[i], z[i] = pitch, sole.lift(pitch) + air
    return dict(y=y, z=z, p=p)


def feet(right, left):
    return {**{'R' + k: v for k, v in right.items()}, **{'L' + k: v for k, v in left.items()}}

# --------------------------------------------------------------------------
# His ten moves


def still(name, *without):
    """One of the sheet's poses, without the framing of its tile."""
    return {k: v for k, v in STILLS[name].items() if k not in ('px', 'x', 'ground', *without)}


def mirror(pose):
    """The same pose the other way round."""
    out = {}
    for k, v in pose.items():
        if k[0] in 'RL':
            out[('L' if k[0] == 'R' else 'R') + k[1:]] = v
        else:
            out[k] = -np.asarray(v, float) if k in ('yaw', 'x', 'hx', 'hs', 'as_', 'bs', 'cs', 'ht', 'at', 'bt', 'ct', 'look_x') else v
    return out


def hanging(side, out=(38, 21, 5), fore=(8, 9, 8), thumb=(-.45, -1, 0), **more):
    """An arm at his side: upper arm, forearm and hand, each so far out and swung so far forward."""
    ch = {side + k: v for k, v in more.items()}
    for k, o, f in zip('ufh', out, fore):
        ch[side + k], ch[side + k + 'f'] = swing(o, f)
    ch[side + 'thumb'] = thumb
    return ch


def trailing(side, swings, out=(37, 21, 7), rest=(8, 14, 16), much=(1, 1.15, 1.3), late=(0, 1.8, 3.6), **more):
    """A hanging arm that swings: the forearm and hand follow it through."""
    fore = [r + m * shift(swings, l) for r, m, l in zip(rest, much, late)]
    return hanging(side, out, fore, **more)


def idle(n, sole):
    breath, sway = -cycle(n), cycle(n, 1, 13)
    return add(
        dict(hx=-.021 * sway, hz=-.010 + .005 * breath, q=1 + .008 * breath, tummy=.022 * shift(breath, 2),
             ht=1.5 * shift(sway, 3), blink=blink(n, 34), mouth_smile=.55, gear_headband=1,
             look_x=loop(n, [(0, 0), (12, 0), (16, .32), (32, .32), (36, 0)]), look_y=loop(n, [(0, 0), (12, 0), (17, .12), (32, .12), (36, 0)])),
        whip('s', 2.6 * sway, (1, .1, -.9, -.4), (0, 2, 4, 6)),
        whip('p', 1.1 * -breath, (.4, .6, 1, 1.6), (0, 1, 2, 4)),
        hanging('R', (38 + 1.6 * breath - 1.2 * sway, 21 + 1.5 * shift(breath - sway, 3), 5 + 2 * shift(breath - sway, 6)), sh=2 * breath),
        hanging('L', (38 + 1.6 * breath + 1.2 * sway, 21 + 1.5 * shift(breath + sway, 3), 5 + 2 * shift(breath + sway, 6)), sh=2 * breath))


def wave(n, sole):
    to, bob = cycle(n, 2, 4), cycle(n, 2, 12)           # to: his hand is out; two waves in the loop
    joy = loop(n, [(0, 0), (12, 0), (15, 1), (27, 1), (30, 0)])
    return add(
        dict(hx=.020 + .006 * to, hz=-.010 + .010 * bob, q=1 + .012 * shift(bob, -1.5), ht=-3 + 0 * to, bt=-3 + 0 * to,
             eyes_happy=joy, mouth_smile=1 - joy, mouth_laugh=joy, gear_headband=1, look_x=-.12, Rsh=5 + 0 * to),
        whip('s', -4.0 + 2.4 * to, (.5, .9, 1.1, .3), (0, 1.5, 3, 5)),
        whip('p', 1.5 * bob, (.3, .5, .8, 1.6), (0, 1, 2, 3.5)),
        arm('R', 24 - 6 * shift(to, -1.5), 16, 65 - 24 * to, 10, 71 - 33 * shift(to, 2.6), 12, (-1, -.25, 0)),
        hanging('L', (40 + 3 * shift(to, 1), 25 + 5 * shift(to, 3), 12 + 8 * shift(to, 5)), (6, 10, 10)))


def talk(n, sole):
    ready = lambda s: arm(s, -50, 30, -4, 58, 10, 62, (.75, -.25, .75))            # both hands before him, open
    give = lambda s: arm(s, -40, 26, 16, 38, 22, 30, (.95, -.15, .55))             # palms up and out: 'you see?'
    point = lambda s: arm(s, -20, 30, 58, 44, 82, 40, (-1, -.35, 0))               # one hand up: 'listen'
    sweep = lambda s: arm(s, -14, 16, 14, 4, 4, -6, (.1, -.55, 1))                 # and one swept out to the side
    low = lambda s: arm(s, -58, 22, -38, 52, -16, 66, (.3, -.6, .8))
    hands = play(n, (0, ready('R'), ready('L')), (7, give('R'), give('L')), (13, ready('R'), ready('L')), (18, low('L')),
                 (22, point('R')), (27, arm('R', -24, 32, 50, 46, 66, 44, (-1, -.35, 0))), (32, point('R')), (36, low('L')),
                 (43, low('R')), (45, sweep('L')), (50, arm('L', -20, 20, 6, 10, -6, 2, (.1, -.55, 1))), (54, sweep('L')),
                 (64, ready('R'), ready('L')))
    beat = loop(n, [(0, 0), (5, -1), (8, .8), (14, 0), (20, -1), (24, .9), (29, -.3), (32, .5), (40, -.8), (46, 1), (51, 0), (54, .5), (62, -.9), (67, .4)])
    lean = loop(n, [(0, 0), (8, -.5), (23, 3.4), (33, 3.0), (46, -4.2), (55, -3.6), (66, 0)])
    nod = loop(n, [(0, 0), (4, 5), (8, -2), (14, 2), (22, -3), (28, 3), (32, 0), (42, 2), (46, -3), (52, 4), (58, 0), (62, 6), (67, -1)])
    say = dict(
        mouth_oh=loop(n, [(0, 0), (3, .75), (6, .1), (10, .1), (13, .85), (16, .1), (21, 0), (24, .8), (27, .15), (31, .1), (34, .7), (37, 0),
                          (44, 0), (48, .85), (51, .1), (55, .15), (58, .65), (61, 0), (68, 0)]),
        mouth_laugh=loop(n, [(0, 0), (3, 0), (7, .62), (10, .30), (13, 0), (17, .5), (20, .1), (24, .1), (28, .55), (31, .3), (34, 0), (37, 0),
                             (43, .1), (46, .55), (49, .05), (53, .7), (57, .1), (61, 0), (68, 0)]),
        mouth_smile=loop(n, [(0, .8), (4, .15), (36, .15), (40, .7), (43, .3), (58, .2), (63, .85), (69, .85)]))
    return add(
        hands, say,
        dict(hx=-.005 * lean, hz=-.012 + .010 * beat, q=1 + .013 * beat, tummy=belly(.010 * beat), yaw=-4 + 0 * beat,
             ht=1.2 * lean * -1, bt=loop(n, [(0, 0), (22, 5), (33, 5), (46, -7), (55, -6), (66, 0)]),
             look_x=loop(n, [(0, .1), (17, .1), (20, -.75), (33, -.7), (37, .1), (44, .1), (47, .35), (56, .3), (60, .1)]),
             look_y=loop(n, [(0, 0), (17, 0), (20, .45), (33, .4), (37, 0)]), blink=np.maximum(blink(n, 18), blink(n, 59)),
             brows_firm=0, gear_headband=1),
        whip('s', lean, (.4, .8, 1.1, 1.5), (0, 1.5, 3, 4.5)),
        whip('p', 2.5 + nod, (.15, .3, .6, 1.7), (0, 1, 2, 3)))


WALK, RUN = (.150, .55), (.165, .36)            # how far a foot reaches out, and its share of the loop on the ground
GROUND_SPEED = {k: 2 * reach / duty for k, (reach, duty) in (('walk', WALK), ('run', RUN))}       # metres a loop


def walk(n, sole):
    ahead, side, up = cycle(n), cycle(n, 1, n / 4), cycle(n, 2, 8.3)       # his right foot leads; his weight is on it; he's at his highest
    hz = -.003 + .021 * up
    return add(
        dict(yaw=35, hx=-.030 * side, hy=.004 * shift(up, 3), hz=hz, q=1 + .031 * shift(up, -1.6), tummy=belly(hz),
             ht=8 * ahead, at=-7 * shift(ahead, 1), bt=-9 * shift(ahead, 1.5), ct=6.5 * shift(ahead, 2.5),
             mouth_smile=.85, look_x=-.15, gear_headband=1, Rsh=-3 * side, Lsh=3 * side),
        whip('s', 6.0 * side, (1, .8, .2, -.7), (0, 1, 2.2, 3.6)),
        whip('p', 5 - 3 * shift(up, 1), (.9, 1.1, .9, -.2), (0, .8, 1.8, 3)),
        whip('p', 3.2 * shift(up, 3), (0, 0, .2, 1.3), (0, 0, 0, 0)),
        trailing('R', -29 * shift(ahead, .8), sf=-9 * ahead), trailing('L', 29 * shift(ahead, .8), sf=9 * ahead),
        feet({**step(n, sole, 0, *WALK, .066, 20, 40), 'w': 7}, {**step(n, sole, n / 2, *WALK, .066, 20, 40), 'w': 7}))


def run(n, sole):
    ahead, side, up = cycle(n), cycle(n, 1, 3), cycle(n, 2, 7)             # up: between two steps, off the ground
    hz = .027 + .034 * up
    pump = lambda s, c: hanging(s, (34 + 4 * c, 24 + 3 * shift(c, 1), 17), (2 + 50 * c, 82 + 38 * shift(c, .9), 100 + 42 * shift(c, 2)), (-.6, -.3, .9))
    return add(
        dict(yaw=60, hx=-.014 * side, hz=hz, q=1 + .032 * shift(up, -1.1), tummy=belly(hz, .7), ht=11 * ahead, at=-10 * shift(ahead, .6),
             bt=-13 * shift(ahead, 1), ct=11 * shift(ahead, 1.5), mouth_laugh=.65, mouth_smile=.35, look_x=-.2, Rsf=-12 * ahead, Lsf=12 * ahead),
        whip('s', 2.4 * side, (1, .7, .2, -.4), (0, .7, 1.5, 2.4)),
        whip('p', 16 - 3 * up, (.8, 1.15, 1.05, .30), (0, .6, 1.3, 2.1)),
        pump('R', -shift(ahead, .4)), pump('L', shift(ahead, .4)),
        feet({**step(n, sole, 0, *RUN, .140, 6, 52, .36), 'w': 3}, {**step(n, sole, n / 2, *RUN, .140, 6, 52, .36), 'w': 3}))


def workout(n, sole):
    top = still('workout', 'sweat')
    low = {**top, **arm('L', -34, 30, -14, 40, 6, 36, (0, -.30, -1)), 'hs': 1.5, 'as_': 1.0, 'bs': .5, 'cs': 1.5, 'cp': 8, 'bp': -4, 'q': 1.012,
           'Ru': -47, 'Rf': -62, 'Rh': -78}          # his other arm swings out a little, to balance
    dip = {**low, 'q': .972, 'hz': top['hz'] - .012, 'ap': 8, 'cp': 9, 'Luf': 28, 'Lu': -38, 'Lf': -20}
    heave = {'q': 1.050, 'hz': top['hz'] + .008, 'hs': -3.5, 'as_': 0, 'bs': -.5, 'cs': 2, 'ap': 2.5, 'bp': -9, 'cp': 1}
    arms = {k for k in low if k[0] == 'L' and k[1] in 'ufht'}
    ch = play(n, (0, top), (7, top), (24, low), (28, {k: v for k, v in dip.items() if k[0] != 'L' or k in arms}), (36, heave),
              (38, {k: v for k, v in top.items() if k in arms}), (43, top), trail=.7)
    drop = np.array([.42 + .58 * i / 24 if i <= 24 else (i - 25) / (n - 25) * .42 for i in range(n)])
    puff = loop(n, [(0, 0), (30, 0), (35, 0), (39, .7), (43, .55), (47, 0)])
    return add({k: v for k, v in ch.items() if k not in ('gear_headband', 'gear_dumbbell')},
               dict(gear_headband=1, gear_dumbbell=1, sweat=drop, mouth_oh=puff, tummy=belly(ch['hz'], 1.0),
                    brows_firm=loop(n, [(0, .0), (22, 0), (27, 1), (38, 1), (44, 0)]), blink=np.maximum(blink(n, 12), 0),
                    look_x=loop(n, [(0, .15), (20, .15), (26, .5), (38, .5), (44, .15)])))


def happy(n, sole):
    up = still('happy')
    air = {k: up[k] for k in up if k[1:] in ('u', 'uf', 'f', 'ff', 'h', 'hf', 'thumb') and k[0] in 'RL'}
    high = {**air, 'Ru': 42, 'Lu': 38, 'Rf': 66, 'Lf': 70, 'Rh': 78, 'Lh': 80}
    rest = {**air, 'Ru': 24, 'Lu': 22, 'Rf': 50, 'Lf': 54, 'Rh': 62, 'Lh': 62}
    back = {**arm('R', -48, -28, -62, -20, -70, 0, (-.4, -1, .2)), **arm('L', -48, -28, -62, -20, -70, 0, (-.4, -1, .2))}
    flop = {**air, 'Ru': 2, 'Lu': 2, 'Rf': 16, 'Lf': 18, 'Rh': 20, 'Lh': 20}
    arms = play(n, (0, rest), (3, rest), (10, back), (16, high), (20, high), (27, flop), (32, {**rest, 'Ru': 28, 'Lu': 26}), trail=.8)
    leap = lambda a, b, h: np.array([max(0.0, h * (1 - ((i - (a + b) / 2) / ((b - a) / 2)) ** 2)) if a < i < b else 0 for i in range(n)])
    off, on_ = 12.4, 24.6
    fly = leap(off, on_, .185)
    legs = loop(n, [(0, -.008), (3, -.008), (9.5, -.088), (12.5, .030), (18, .018), (24.5, .022), (27, -.078), (31, .010), (34, -.010)])
    hz = legs + fly
    q = loop(n, [(0, 1), (3, 1), (9, .905), (13, 1.075), (18, .995), (23, 1.045), (27, .895), (31, 1.022), (34, .996)])
    tuck = loop(n, [(0, 0), (12.8, 0), (18.5, 1), (24, 0)])
    air_ = (fly > 0).astype(float)
    toes = loop(n, [(0, 0), (9.5, 0), (12.6, -38), (18, -58), (23, -20), (25.5, 0)])
    foot = lambda more, y: dict(z=np.array([sole.lift(p) for p in toes]) + (fly + .030 * tuck) + more * tuck, p=toes - 6 * more / .03 * tuck,
                                y=np.array([float(roll(p)) for p in toes]) * (1 - tuck) + y * tuck, w=8, r=0)
    return add(
        arms, feet(foot(.0, .085), foot(.028, .130)),
        dict(yaw=-10, hz=hz, q=q, tummy=belly(hz, .5), eyes_happy=1, mouth_laugh=loop(n, [(0, .85), (3, .85), (9, .45), (14, 1), (24, 1), (28, .7)]),
             hx=.0, Lx=.020 * tuck),
        whip('p', loop(n, [(0, -3), (3, -3), (9.5, 17), (14, -9), (19, -5), (24, 0), (27.5, 13), (32, -5)]), (.8, 1, 1, .6), (0, .7, 1.5, 2.3)),
        whip('s', loop(n, [(0, -2), (8, 0), (18, -7), (27, 0)]), (.2, .6, 1, 1.5), (0, 1, 2, 3)))


def dance(n, sole):
    a = still('dance', 'yaw', 'gear_headphones', 'mouth_smile')
    a.update(hx=-.046, Rx=-.004, Ry=0, Rw=8, Lx=a['Lx'] - .046, hz=.004, yaw=-3)
    mid = {**{k: v for k, v in a.items() if k[0] not in 'RL'}, 'hx': 0, 'hz': -.024, 'q': .940, 'hp': 2, 'ap': 5, 'bp': 3, 'cp': 7, 'hs': 0, 'as_': 0, 'bs': 0, 'cs': 0, 'yaw': 0,
           'Lx': 0, 'Ly': 0, 'Lz': 0, 'Lp': 0, 'Lw': 8, 'Lr': 0, 'Rx': 0, 'Rw': 8}
    for s in 'RL':
        mid.update(arm(s, -24, 14, 0, 22, 14, 24, (-.5, -.5, .7)))
    over = {**a, 'hx': -.054, 'hs': a['hs'] + 2.0, 'bs': a['bs'] - 3, 'cs': a['cs'] - 4, 'q': 1.035, 'hz': .012, 'Lz': a['Lz'] + .02, 'Lr': a['Lr'] - 6, 'Ru': a['Ru'] + 5, 'Rf': a['Rf'] + 6}
    set_ = {**a, 'hz': -.002, 'q': .982, 'Lz': a['Lz'] - .012}
    h = n // 2
    ch = play(n, (3, over), (8, set_), (11, {**a, 'q': 1.005, 'hz': -.002}), (17, mid), (3 + h, mirror(over)), (8 + h, mirror(set_)),
              (11 + h, mirror({**a, 'q': 1.005, 'hz': -.002})), (17 + h, mirror(mid)), trail=.8)
    beat = cycle(n, 4, 8)
    ch['cp'] = ch['cp'] + 2.6 * beat
    for s in 'RL':                              # however he turns it, the foot he stands on touches the ground
        ch[s + 'z'] = np.maximum(ch[s + 'z'], [sole.lift(p, r) for p, r in zip(np.broadcast_to(ch.get(s + 'p', 0), n), np.broadcast_to(ch.get(s + 'r', 0), n))])
    return add(ch, dict(tummy=belly(ch['hz'], .8), gear_headphones=1, mouth_smile=1 - loop(n, [(20, 0), (25, 1), (36, 1), (41, 0)]),
                        mouth_laugh=loop(n, [(20, 0), (25, 1), (36, 1), (41, 0)]), eyes_happy=loop(n, [(20, 0), (24, 1), (36, 1), (40, 0)])))


def sad(n, sole):
    base = still('sad', 'tear')
    sigh = cycle(n, 1, 14)                      # breathing: full at 14
    sniff = loop(n, [(0, 0), (43, 0), (46, 1), (48, .55), (50, 1.15), (57, -.35), (64, 0)])
    slump = loop(n, [(0, 0), (12, -.6), (30, .5), (43, .4), (50, -1), (60, 1), (70, 0)])
    out = {k: v + np.zeros(n) if np.ndim(v) == 0 else v for k, v in base.items()}
    more = dict(y=np.full(n, SEATED), q=.006 * sigh + .012 * sniff, tummy=.010 * shift(sigh, 1), cp=2.4 * slump - 5.0 * shift(sniff, .6), bp=1.4 * slump - 1.6 * sniff, cs=1.6 * shift(slump, 3),
                Rsh=5 * sniff + 1.5 * sigh, Lsh=6 * sniff + 1.5 * sigh, Lf=2.5 * shift(sniff, 1), Lh=4 * shift(sniff, 2), Rp=2.5 * shift(slump, 4), Lp=-3 * shift(slump, 7),
                blink=np.maximum(blink(n, 25), blink(n, 52)), look_y=np.full(n, -.45), look_x=np.full(n, -.1),
                tear=np.array([clamp((i + 8) % n / 62) if (i + 8) % n <= 62 else 0 for i in range(n)]))
    return add(out, more)


def sleep(n, sole):
    legs = {k: v for k, v in still('sad').items() if k[0] in 'RL' and k[1:] in ('x', 'y', 'z', 'p', 'w', 'r')}
    sink = loop(n, [(0, .12), (6, .10), (52, 1), (55, 1.05), (60.5, -.16), (65, .20), (69, .10)])       # how far his head has gone
    snore = -cycle(n, 2, 0)
    legs = {k: (v + mirror(legs)[k]) / 2 for k, v in legs.items()}
    return add(
        {k: v + np.zeros(n) for k, v in legs.items()},
        dict(y=SEATED, yaw=18, hz=-.128 + .002 * snore, q=.962 + .009 * snore, tummy=.075 + .026 * shift(snore, 1.5), hp=-17, sit=1, fold=9, eyes_shut=1,
             mouth_oh=np.clip(.22 + .24 * shift(snore, 2), 0, 1), ap=9 + 2 * shift(sink, -2), bp=7 + 9 * shift(sink, -1), cp=4 + 27 * sink, cs=-1 - 5 * shift(sink, 2),
             bs=-1 - 2.5 * sink, ct=-4 * sink, Rsh=2 * snore - 3 * sink, Lsh=2 * snore - 3 * sink),
        hanging('R', (39.5, 23, 10), (20 + 5 * sink, 20 + 5 * shift(sink, 1.5), 10 + 5 * shift(sink, 3)), long=1.06),
        hanging('L', (39.5, 23, 10), (20 + 5 * sink, 20 + 5 * shift(sink, 1.5), 10 + 5 * shift(sink, 3)), long=1.06))


MOVES = {                    # frames, and the one to hold as a still
    'idle': (48, idle, 0), 'wave': (36, wave, 4), 'talk': (72, talk, 7), 'workout': (48, workout, 2), 'happy': (36, happy, 1),
    'dance': (48, dance, 6), 'sad': (72, sad, 20), 'sleep': (72, sleep, 40), 'walk': (24, walk, 8), 'run': (16, run, 4)}


def poses(name, sole):
    """A move as one pose for each frame."""
    n, move, _ = MOVES[name]
    channels = {k: np.broadcast_to(np.asarray(v, float), (n, *np.shape(v)[1:])) if np.ndim(v) and len(v) == n and not (k.endswith('thumb') and np.ndim(v) == 1)
                else np.broadcast_to(np.asarray(v, float), (n, *np.shape(v))) for k, v in move(n, sole).items()}
    return [{k: (float(v[i]) if v.ndim == 1 else tuple(map(float, v[i]))) for k, v in channels.items()} for i in range(n)]

# --------------------------------------------------------------------------
# His moves as Blender actions


def bake(rig, poser, name, sole):
    """Key every bone and control on every frame, as the action jeet.<name>. The
    key after the last frame is the first one again, so it loops by itself."""
    frames = poses(name, sole)
    n = len(frames)
    rows = {}
    turned = {}
    for pose in frames:
        poser.pose(pose)
        for b in Poser.BONES:
            bone = rig.pose.bones[b]
            q = bone.rotation_quaternion.copy()
            if b in turned and q.dot(turned[b]) < 0:
                q.negate()                      # the same turn, reached the short way
            turned[b] = q
            for path, value in (('location', bone.location), ('rotation_quaternion', q), ('scale', bone.scale)):
                rows.setdefault((b, path), []).append(tuple(value))
        for c in CONTROLS:
            rows.setdefault((None, c), []).append((rig[c],))
    action = bpy.data.actions.new(f'jeet.{name}')
    action.use_fake_user = True
    slot = action.slots.new(id_type='OBJECT', name=rig.name)
    bag = action.layers.new('Layer').strips.new(type='KEYFRAME').channelbag(slot, ensure=True)
    at = np.arange(n + 1, dtype=float)
    for (b, what), values in rows.items():
        values = np.array(values + values[:1])
        path, group = (f'["{what}"]', 'Controls') if b is None else (f'pose.bones["{b}"].{what}', b)
        for i, v in enumerate(values.T):
            fc = bag.fcurves.new(path, index=i, group_name=group)
            fc.keyframe_points.add(n + 1)
            fc.keyframe_points.foreach_set('co', np.stack([at, v], 1).ravel())
            fc.keyframe_points.foreach_set('interpolation', np.full(n + 1, 1, 'i'))       # straight from frame to frame
            fc.modifiers.new('CYCLES')
            fc.update()
    action.use_frame_range = action.use_cyclic = True
    action.frame_start, action.frame_end = 0, n
    if name in GROUND_SPEED:                    # how fast the ground goes by under him, so his feet don't slide
        action['metres_per_second'] = GROUND_SPEED[name] * FPS / n
    return action, slot


def bake_all(rig, shape, names=None):
    """Every move as an action, each on its own muted track, so they come along when his collection is appended."""
    poser, sole, actions = Poser(rig), Sole(shape), {}
    data = rig.animation_data or rig.animation_data_create()
    for name in names or MOVES:
        action, slot = actions[name] = bake(rig, poser, name, sole)
        track = data.nla_tracks.new()
        track.name, track.mute = action.name, True
        strip = track.strips.new(action.name, 0, action)
        strip.action_slot = slot
    return actions


def act(rig, actions, name):
    """Put him on a move."""
    rig.animation_data.action, rig.animation_data.action_slot = actions[name]


# --------------------------------------------------------------------------
# Pictures: him over his shadow, with alpha

SHADOW_DEPTH, SHADOW_CURVE = 0.42, 1.25


def picture(folder, name, fade=(0.36, 0.12, 0.03)):
    """A render as (h, w, 4) floats, colour times alpha. fade is how much of the
    canvas his shadow dies away over: on the left, on the right and at the bottom."""
    from PIL import Image
    him = np.asarray(Image.open(Path(folder) / f'{name}.png').convert('RGBA'), float) / 255
    h, w = him.shape[:2]
    dark = Image.open(Path(folder) / f'{name}_shadow.png').convert('RGBA').getchannel('A').resize((w, h), Image.BICUBIC)
    dark = SHADOW_DEPTH * (np.asarray(dark, float) / 255) ** SHADOW_CURVE
    x, y = (np.arange(w) + .5) / w, (np.arange(h) + .5) / h
    dark *= (smooth(0, fade[0], x) * smooth(0, fade[1], 1 - x))[None] * smooth(0, fade[2], 1 - y)[:, None]
    a = him[..., 3]
    under = (1 - a) * dark
    tint = np.array([int(SHADOW[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return np.concatenate([him[..., :3] * a[..., None] + tint * under[..., None], (a + under)[..., None]], -1)


def scaled(pic, size):
    """Resize a picture. Its colour is multiplied by its alpha already, so no edge picks up a fringe."""
    from PIL import Image
    bands = [Image.fromarray(pic[..., k].astype('f')).resize(size, Image.LANCZOS) for k in range(4)]
    return np.clip(np.stack([np.asarray(b, float) for b in bands], -1), 0, 1)


def on(pic, colour):
    """A picture laid on a plain colour, as an image."""
    from PIL import Image
    back = np.array([int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)])
    return Image.fromarray(np.uint8(np.clip(pic[..., :3] + back * (1 - pic[..., 3:]), 0, 1) * 255 + .5))


def cutout(pic):
    """A picture as an RGBA image. Under the clear part lies the colour of the
    nearest edge, so nothing pale creeps in when it's squeezed or scaled."""
    from PIL import Image

    def blur(x):
        for axis in (0, 1):
            pad = [(0, 0)] * x.ndim
            pad[axis] = (r + 1, r)
            total = np.cumsum(np.pad(x, pad), axis)
            n = total.shape[axis]
            x = np.take(total, range(2 * r + 1, n), axis) - np.take(total, range(n - 2 * r - 1), axis)
        return x / (2 * r + 1) ** 2

    a = pic[..., 3]
    near, weight = pic[..., :3] * 1.0, a * 1.0
    for r in (2, 5, 12, 30):
        w = blur(a)
        fill = np.stack([blur(pic[..., k]) for k in range(3)], -1)
        empty = weight < 1e-3
        near[empty], weight[empty] = fill[empty], w[empty]
    colour = near / np.maximum(weight, 1e-6)[..., None]
    return Image.fromarray(np.uint8(np.clip(np.concatenate([colour, a[..., None]], -1), 0, 1) * 255 + .5), 'RGBA')


# --------------------------------------------------------------------------
# match.png: the four poses of his sheet, each beside its tile

TILE, TILES = 925, {'workout': (50, 50), 'happy': (1025, 50), 'sad': (50, 1025), 'dance': (1025, 1025)}


def render_stills(names=tuple(TILES), samples=96, scale=1.0, folder=None, fresh=False):
    folder = Path(folder or BUILD / 'match')
    folder.mkdir(parents=True, exist_ok=True)
    names = [n for n in names if fresh or not (folder / f'{n}.png').exists()]
    if not names:
        return
    scene, rig, _, mats = build()
    props = build_still_props(scene, mats)
    render_settings(scene, samples)
    poser = Poser(rig)
    for name in names:
        pose = dict(STILLS[name])
        Frame(TILE, TILE, pose.pop('px'), pose.pop('x'), TILE - pose.pop('ground')).aim(scene, scale)
        for k, things in props.items():
            for ob in things:
                ob.hide_render = k != name
        poser.pose(pose)
        render(scene, folder, name, samples, samples // 2)
        print('still', name, flush=True)


def make_match(size=740, gap=20):
    from PIL import Image
    sheet = Image.open(SHEET).convert('RGB')
    out = Image.new('RGB', (4 * size + 3 * gap, 2 * size + gap), 'white')
    for i, (name, (x, y)) in enumerate(TILES.items()):
        tile = sheet.crop((x, y, x + TILE, y + TILE)).resize((size, size), Image.LANCZOS)
        him = on(scaled(picture(BUILD / 'match', name), (size, size)), '#FFFFFF')
        at = (i % 2) * 2 * (size + gap), (i // 2) * (size + gap)
        out.paste(tile, at)
        out.paste(him, (at[0] + size + gap, at[1]))
    OUT.mkdir(parents=True, exist_ok=True)
    out.save(OUT / 'match.png', optimize=True)


# --------------------------------------------------------------------------
# front: him facing you with no face, for the app to draw his eyes on live

FRONT = dict(width=900, height=1200, px=687, ground=62)       # he stands 1100 px tall
FRONT_POSE = dict(Ru=-52, Lu=-52, Ruf=12, Luf=12, Rf=-67, Lf=-67, Rff=22, Lff=22, Rh=-83, Lh=-83, Rhf=45, Lhf=45)


def make_front(samples=128, fresh=False):
    """front.png and front.webp, and front.json: where his big eyes and his mouth go, in pixels."""
    folder = BUILD / 'front'
    folder.mkdir(parents=True, exist_ok=True)
    scene, rig, _, _ = build()
    render_settings(scene, samples)
    frame = Frame(FRONT['width'], FRONT['height'], FRONT['px'], None, FRONT['ground'])
    frame.aim(scene)
    poser, face = Poser(rig), bpy.data.objects['Jeet_face']
    face.hide_render = True
    poser.pose(FRONT_POSE)
    if fresh or not (folder / 'front.png').exists():
        render(scene, folder, 'front', samples, samples // 2)

    def box(piece, **look):
        """The pixels a part of his face covers. An eye is one block of points: his left, then his right."""
        poser.pose({**FRONT_POSE, **look})
        bpy.context.view_layer.update()
        me = face.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        eye = EYE_N * EYE_M
        used = (range(piece * eye, (piece + 1) * eye) if piece is not MOUTH else
                {v for f in me.polygons if f.material_index == 1 for v in f.vertices})
        p = frame.project(np.array([tuple(me.vertices[i].co) for i in used]))
        lo, hi = p[:, :2].min(0), p[:, :2].max(0)
        return dict(zip(('x', 'y', 'width', 'height'), (round(float(v), 1) for v in (*(lo + hi) / 2, *(hi - lo)))))

    big = dict(eyes_big=1)
    slide = [box(0, **big, look_x=x, look_y=y) for x, y in ((0, 0), (1, 0), (0, 1))]
    note = dict(                                # laid out like Josh's, so the app reads both the same way
        image='front.png', width=FRONT['width'], height=FRONT['height'], ground=FRONT['ground'], px_per_m=FRONT['px'],
        units="pixels from the picture's top left corner; x and y are the middle of each shape, and the left eye of the picture is first",
        eyes=[box(3, **big), box(2, **big)],
        pupils=[box(1, **big), box(0, **big)],
        gaze=dict(x=round(slide[1]['x'] - slide[0]['x'], 1), y=round(slide[0]['y'] - slide[2]['y'], 1)),       # how far a pupil slides at look_x = 1 and look_y = 1
        mouth=box(MOUTH))
    pic = picture(folder, 'front')
    image = cutout(pic)
    OUT.mkdir(parents=True, exist_ok=True)
    image.save(OUT / 'front.png', optimize=True)
    image.save(OUT / 'front.webp', quality=92, alpha_quality=100, method=6)
    (OUT / 'front.json').write_text(json.dumps(note, indent=2) + '\n')
    print(json.dumps(note, indent=1))


def make_keys(names, count=8, scale=.42):
    """A strip of a few small frames of each move, to look at before the full render."""
    from PIL import Image
    folder = BUILD / 'keys'
    folder.mkdir(parents=True, exist_ok=True)
    scene, rig, shape, _ = build(.014)
    render_settings(scene, 8)
    Frame().aim(scene, scale)
    actions = bake_all(rig, shape, names)
    for m in names:
        act(rig, actions, m)
        strip = []
        for k in range(count):
            scene.frame_set(round(k * MOVES[m][0] / count))
            render(scene, folder, 'key', 8, 6)
            strip.append(on(picture(folder, 'key'), '#FFFFFF'))
        w, h = strip[0].size
        page = Image.new('RGB', (w * count, h), 'white')
        for k, pic in enumerate(strip):
            page.paste(pic, (w * k, 0))
        page.save(folder / f'{m}.png')
        print(f'{folder / m}.png', flush=True)


# --------------------------------------------------------------------------
# The clips

FRAME_SAMPLES, FRAME_SHADOW = 24, 8


def raw(name, i):
    return BUILD / 'frames' / name / f'{i:03d}.png'


def render_moves(names, part=0, parts=1, step_by=1, scale=1.0):
    """Render the frames that aren't there yet, or this process's share of them."""
    todo = [(m, i) for m in names for i in range(0, MOVES[m][0], step_by)][part::parts]
    todo = [(m, i) for m, i in todo if not raw(m, i).exists()]
    if not todo:
        return
    scene, rig, shape, _ = build()
    render_settings(scene, FRAME_SAMPLES)
    if parts > 1:
        scene.render.threads_mode = 'FIXED'
        scene.render.threads = max(1, (os.cpu_count() or 4) // parts)
    Frame().aim(scene, scale)
    actions = bake_all(rig, shape, dict.fromkeys(m for m, _ in todo))
    now = None
    for m, i in todo:
        if m != now:
            act(rig, actions, m)
            now = m
        raw(m, i).parent.mkdir(parents=True, exist_ok=True)
        t = time.time()
        scene.frame_set(i)
        render(scene, raw(m, i).parent, f'{i:03d}', FRAME_SAMPLES, FRAME_SHADOW)
        print(f'{m} {i:03d} {time.time() - t:.1f}s', flush=True)


def render_all(names, workers):
    """Share the frames out, one process to a core: half of a frame's time is spent getting it ready, which uses one core however many there are."""
    if workers < 2:
        return render_moves(names)
    me = [sys.executable, str(Path(__file__).resolve()), '--moves', ','.join(names)]
    jobs = [subprocess.Popen(me + ['--part', f'{k}/{workers}']) for k in range(workers)]
    if any(j.wait() for j in jobs):
        sys.exit('A render stopped early. Run it again and it carries on.')


def done(name):
    return all(raw(name, i).exists() and raw(name, i).with_name(f'{i:03d}_shadow.png').exists() for i in range(MOVES[name][0]))


def pack(name):
    """A move's raw renders as the clip's WebP frames."""
    out = OUT / 'clips' / name
    out.mkdir(parents=True, exist_ok=True)
    for old in out.glob('*.webp'):
        if int(old.stem) >= MOVES[name][0]:
            old.unlink()
    for i in range(MOVES[name][0]):
        frame, made = raw(name, i), out / f'{i:03d}.webp'
        if made.exists() and made.stat().st_mtime > frame.stat().st_mtime:
            continue
        cutout(picture(frame.parent, f'{i:03d}')).save(made, quality=80, alpha_quality=90, method=6)


def clip_frame(name, i):
    """A finished frame, read back as colour times alpha."""
    from PIL import Image
    a = np.asarray(Image.open(OUT / 'clips' / name / f'{i:03d}.webp').convert('RGBA'), float) / 255
    return np.concatenate([a[..., :3] * a[..., 3:], a[..., 3:]], -1)


def packed():
    return [m for m, (n, _, _) in MOVES.items() if len(list((OUT / 'clips' / m).glob('*.webp'))) == n]


def write_manifest():
    clips = [dict(move=m, frames=MOVES[m][0], seconds=round(MOVES[m][0] / FPS, 3), rest=MOVES[m][2]) for m in packed()]
    note = dict(fps=FPS, px_per_m=PX_PER_M, canvas=CANVAS, ground=GROUND, clips=clips)
    text = json.dumps(note, indent=2)
    (OUT / 'manifest.json').write_text(text + '\n')


def font(name, size):
    from PIL import ImageFont
    return ImageFont.truetype(str(REPO / 'app' / 'assets' / 'fonts' / name), size)


def make_sheet(cell=400, across=5):
    """sheet.png: the rest frame of every move, on white like the app."""
    from PIL import Image, ImageDraw
    names = packed()
    rows = math.ceil(len(names) / across)
    page = Image.new('RGB', (cell * across, (cell + 46) * rows), 'white')
    draw = ImageDraw.Draw(page)
    for k, m in enumerate(names):
        x, y = k % across * cell, k // across * (cell + 46)
        page.paste(on(scaled(clip_frame(m, MOVES[m][2]), (cell, cell)), '#FFFFFF'), (x, y))
        draw.text((x + cell / 2, y + cell + 12), m, fill='#1C1D21', font=font('DMSans-Medium.ttf', 22), anchor='mm')
    page.save(OUT / 'sheet.png', optimize=True)


def make_preview(limit=3_000_000):
    """preview.gif: the moves one after another, as big and as smooth as fits."""
    work = BUILD / 'preview'
    names = packed()
    for size, every in ((300, 2), (270, 2), (240, 2), (220, 2), (240, 3), (210, 3), (180, 3)):
        shutil.rmtree(work, ignore_errors=True)
        work.mkdir(parents=True)
        k = 0
        for m in names:
            turns = 2 if MOVES[m][0] <= 24 else 1
            for i in list(range(0, MOVES[m][0], every)) * turns:
                on(scaled(clip_frame(m, i), (size, size)), '#FFFFFF').save(work / f'{k:04d}.png')
                k += 1
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-framerate', str(FPS / every), '-i', str(work / '%04d.png'), '-vf',
                        'split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];[b][p]paletteuse=dither=none:diff_mode=rectangle',
                        str(OUT / 'preview.gif')], check=True)
        if (OUT / 'preview.gif').stat().st_size < limit:
            break


def make_clips(names):
    """The clips of these moves, from the raw renders, and the note of what there is."""
    for m in names:
        if done(m):
            pack(m)
    write_manifest()


def save_blend():
    """jeet.blend: the collection Jeet with every move on his skeleton, and the stage beside it."""
    scene, rig, shape, _ = build()
    render_settings(scene, FRAME_SAMPLES)
    actions = bake_all(rig, shape)
    act(rig, actions, 'idle')
    scene.frame_start, scene.frame_end = 0, MOVES['idle'][0] - 1
    scene.frame_set(0)
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / 'jeet.blend'), compress=True)


# --------------------------------------------------------------------------
# The spec's checks


def seen(ob):
    """An object's points as Blender draws them now."""
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    v = np.empty(len(me.vertices) * 3, 'f')
    me.vertices.foreach_get('co', v)
    m = np.array(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).matrix_world)
    return v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]


def check_moves(names=None):
    """Play every move and measure his skin: nothing pinched or turned inside out,
    no hand or prop inside him, no foot under the floor, and no jump where a loop joins."""
    from mathutils.bvhtree import BVHTree
    scene, rig, shape, _ = build()
    actions = bake_all(rig, shape, names)
    body, bell = bpy.data.objects['Jeet_body'], bpy.data.objects['Jeet_dumbbell']
    rest = np.empty(len(body.data.vertices) * 3, 'f')
    body.data.vertices.foreach_get('co', rest)
    rest = rest.reshape(-1, 3).astype(float)
    quads = np.array([tuple(p.vertices) for p in body.data.polygons])
    parts = shape.parts(rest)
    along, _, _ = shape.along_arm(np.abs(rest[:, :1]) * (1, 0, 0) + rest * (0, 1, 1))
    limb_ = np.minimum(np.minimum(parts[1], parts[2]), np.minimum(parts[3], parts[4]))
    torso = quads[(limb_ > parts[0] + .02)[quads].all(1)]
    arms = np.minimum(parts[1], parts[2]) < parts[0] - .03
    hands, forearms = (np.flatnonzero(arms & where)[::2] for where in (along > WRIST - .05, (along > ELBOW + .02) & (along <= WRIST - .05)))

    def edges(v):
        return np.stack([np.linalg.norm(v[quads[:, k]] - v[quads[:, (k + 1) % 4]], axis=1) for k in range(4)], 1)

    def facing(v):
        return np.cross(v[quads[:, 2]] - v[quads[:, 0]], v[quads[:, 3]] - v[quads[:, 1]])

    before, fine, eye = edges(rest), True, Vector((0, -CAM_BACK, CAM_Z))
    for name, (action, _) in actions.items():
        n = MOVES[name][0]
        act(rig, actions, name)
        path, worst = [], dict(hand=0.0, forearm=0.0, prop=0.0, floor=0.0, short=9.0, folds=0.0)
        for i in range(n):
            scene.frame_set(i)
            v = seen(body)
            path.append(v[::7])
            tree = BVHTree.FromPolygons(v.tolist(), torso.tolist())

            def depth(points):
                deep = 0.0
                for q in points:
                    at, out, _, _ = tree.find_nearest(Vector(q), .15)
                    if at is not None:
                        deep = max(deep, -(Vector(q) - at).dot(out))
                return deep

            worst['hand'] = max(worst['hand'], depth(v[hands]))
            worst['forearm'] = max(worst['forearm'], depth(v[forearms]))
            if rig['gear_dumbbell'] > .5:
                worst['prop'] = max(worst['prop'], depth(seen(bell)[::5]))
            worst['floor'] = max(worst['floor'], -v[:, 2].min())
            worst['short'] = min(worst['short'], float(np.percentile((edges(v) / before).min(1), .05)))
            turn = facing(v)
            near = np.zeros_like(rest)
            np.add.at(near, quads.ravel(), np.repeat(turn, 4, 0))
            over = np.flatnonzero((near[quads].mean(1) * turn).sum(1) < 0)
            whole = BVHTree.FromPolygons(v.tolist(), quads.tolist()) if len(over) else None
            fold = 0.0
            for q, size in zip(v[quads[over]].mean(1), np.linalg.norm(turn[over], axis=1) / 2):
                ray = Vector(q) - eye
                if (whole.ray_cast(eye, ray.normalized())[3] or 0) > ray.length - .004:
                    fold += size * PX_PER_M ** 2
            worst['folds'] = max(worst['folds'], fold)
        path = np.array(path)
        speed = np.linalg.norm(np.roll(path, -1, 0) - path, axis=2).max(1)
        jerk = np.linalg.norm(np.roll(path, -1, 0) - 2 * path + np.roll(path, 1, 0), axis=2).max(1)
        seam = max(jerk[0], jerk[-1]) / max(np.delete(jerk, [0, n - 1]).max(), 1e-6)
        ok = (worst['hand'] < .006 and worst['forearm'] < .035 and worst['prop'] < .006 and worst['floor'] < .004 and worst['short'] > .10 and worst['folds'] < 12 and seam <= 1.05)
        fine &= ok
        print(f"{'ok  ' if ok else 'LOOK'} {name:8s} into his body: hand {worst['hand'] * 1000:.1f} mm, forearm {worst['forearm'] * 1000:.1f} mm, prop {worst['prop'] * 1000:.1f} mm; under the floor "
              f"{worst['floor'] * 1000:.1f} mm; shortest edge {worst['short']:.2f} of rest; folds in sight {worst['folds']:.1f} px square; "
              f"fastest {speed.max() * 100:.1f} cm a frame, loop join {seam:.2f} of the sharpest turn", flush=True)
    return fine


def check_frames():
    """Look at every finished frame: all there, nothing cut off, no pale or dark
    rim on the app's white or its grey, and the last one flows into the first."""
    fine = True
    for name in MOVES:
        n = MOVES[name][0]
        files = sorted((OUT / 'clips' / name).glob('*.webp'))
        if len(files) != n:
            print(f'LOOK {name}: {len(files)} of {n} frames')
            fine = False
            continue
        rim, cut, changes = 0.0, 0.0, []
        first = before = clip_frame(name, 0)
        for i in range(n):
            pic = first if i == 0 else clip_frame(name, i)
            if i:
                changes.append(np.abs(pic - before).mean())
            before = pic
            a = pic[..., 3]
            cut = max(cut, a[0].max(), a[:, 0].max(), a[:, -1].max(), a[-1].max())
            # Where his skin ends, the colour of the last soft pixel against the skin three pixels in.
            him = a > .985
            blue = him & (pic[..., 2] - pic[..., 0] > .2)
            colour = pic[..., :3] @ (.2126, .7152, .0722) / np.maximum(a, 1e-3)
            for axis in (0, 1):
                for d in (-1, 1):
                    edge = ~him & (a > .35) & np.roll(him, d, axis) & np.roll(blue, 3 * d, axis)
                    if edge.sum() > 20:
                        rim = max(rim, abs(float(np.median(colour[edge] - np.roll(colour, 3 * d, axis)[edge]))))
        loop_ = float(np.abs(first - before).mean() / max(changes))
        ok = rim < .06 and cut < .02 and loop_ < 1.15
        fine &= ok
        print(f"{'ok  ' if ok else 'LOOK'} {name:8s} {n} frames, rim against the skin beside it {rim:.3f}, at the canvas edge {cut:.3f}, "
              f"last to first {loop_:.2f} of the biggest change inside", flush=True)
    return fine


def check_append():
    """What the next scene does: a new file, his collection appended, one of his actions on him, a frame."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(str(OUT / 'jeet.blend'), link=False) as (there, here):
        here.collections = ['Jeet']
    scene = bpy.context.scene
    scene.collection.children.link(here.collections[0])
    rig = bpy.data.objects['Jeet_rig']
    moves = sorted(a.name for a in bpy.data.actions)
    missing = [m for m in MOVES if f'jeet.{m}' not in moves]
    action = bpy.data.actions['jeet.dance']
    rig.animation_data.action, rig.animation_data.action_slot = action, action.slots[0]
    build_stage(scene)
    render_settings(scene, 12)
    Frame().aim(scene, .5)
    at = []
    for f in (6, 30):
        scene.frame_set(f)
        at.append(seen(bpy.data.objects['Jeet_body']))
    moved = float(np.linalg.norm(at[1] - at[0], axis=1).max())
    folder = BUILD / 'append'
    folder.mkdir(parents=True, exist_ok=True)
    render(scene, folder, 'dance', 12, 6)
    a = picture(folder, 'dance')[..., 3]
    ok = not missing and moved > .1 and .05 < (a > .9).mean() < .4
    print(f"{'ok  ' if ok else 'LOOK'} appended: {len(moves)} actions, missing {missing or 'none'}, he moves {moved:.2f} m between two beats, fills {(a > .9).mean():.0%} of the frame")
    return ok


# --------------------------------------------------------------------------


def main():
    ap = argparse.ArgumentParser(description='Build Jeet: his model, moves, renders and sheets.')
    ap.add_argument('--blend', action='store_true', help='jeet.blend only')
    ap.add_argument('--match', action='store_true', help='match.png only')
    ap.add_argument('--front', action='store_true', help='front.png, front.webp and front.json only')
    ap.add_argument('--moves', default='', help='only the clips of these moves, such as idle,wave')
    ap.add_argument('--keys', nargs='?', const='all', default='', help='eight small frames of these moves, to look at')
    ap.add_argument('--post', action='store_true', help='only the clips, manifest, sheet and preview, from what is rendered')
    ap.add_argument('--check', action='store_true', help="only the spec's checks")
    ap.add_argument('--fresh', action='store_true', help='throw the old raw renders away first')
    ap.add_argument('--workers', type=int, default=os.cpu_count() or 4, help='how many processes render')
    ap.add_argument('--part', default='', help=argparse.SUPPRESS)
    a = ap.parse_args()
    names = [m for m in (a.keys.replace('all', '') or a.moves).split(',') if m] or list(MOVES)
    for m in names:
        if m not in MOVES:
            ap.error(f'{m} is not one of his moves: {", ".join(MOVES)}')
    if a.part:
        k, n = map(int, a.part.split('/'))
        return render_moves(names, k, n)
    if a.keys:
        return make_keys(names)
    if a.check:
        good = [check_moves(names), check_frames(), check_append()]
        sys.exit(0 if all(good) else 'Some checks need a look.')
    every = not (a.blend or a.match or a.front or a.moves or a.post)
    if a.fresh and (every or a.moves):
        for m in names:
            shutil.rmtree(BUILD / 'frames' / m, ignore_errors=True)
    if a.blend or every:
        save_blend()
    if a.match or every:
        render_stills(fresh=a.fresh)
        make_match()
    if a.front or every:
        make_front(fresh=a.fresh)
    if a.moves or every:
        render_all(names, a.workers)
        make_clips(names)
    if a.post or every:
        make_clips(MOVES)
        make_sheet()
        make_preview()


if __name__ == '__main__':
    main()
