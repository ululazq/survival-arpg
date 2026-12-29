"""Builds the heroes, the human enemies and their weapons with Blender as a Python module.

Usage: python tools/make_figures.py <folder> [first step]
Writes one <name>.json per figure: corners, normals, colours, bones and triangles, Y up. Bodies stand in a T-pose whose joints
are those of scripts/figure.gd, so the animations of the KayKit skeleton move them. The fourth colour value is 0 where it glows.
"""
import json
import math
import os
import random
import sys

import bpy  # first, because it brings bmesh and mathutils
import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_props import box, cross_outline, cut, lathe, slab, tube  # noqa: E402

OUT = ""
# Joints in the T-pose. They follow from STRETCH in scripts/figure.gd.
HIPS, SPINE, CHEST, NECK = 0.69, 0.92, 1.333, 1.629
SHOULDER, ELBOW, WRIST, ARM = 0.276, 0.59, 0.928, 1.48
LEG, HIP, KNEE, ANKLE = 0.188, 0.827, 0.43, 0.17

STEEL = (0.62, 0.65, 0.74)
IRON = (0.36, 0.38, 0.46)
BRASS = (0.72, 0.55, 0.3)
BONE = (0.86, 0.8, 0.66)
HIDE = (0.42, 0.31, 0.25)
FUR = (0.34, 0.27, 0.25)
FLESH = (0.66, 0.5, 0.44)
VOID = (0.05, 0.05, 0.07)
DEAD = (0.88, 0.8, 0.64)
RUST = (0.54, 0.41, 0.36)

parts = []  # [bmesh, colour, bones, glow, zone]
# Heroes and what they wear share one order of bones, so scripts/outfit.gd can join their meshes without looking.
BONES = ["hips", "spine", "chest", "head"] + [b + s for b in ("upperarm", "lowerarm", "hand", "upperleg", "lowerleg", "foot") for s in (".l", ".r")]
# Which piece of equipment takes the place of a part. "core" and "mark" always stay: the body and what makes a hero known.
# "trunk" goes with the armor, because every armor brings its own.
ZONES = ["core", "trunk", "mark", "helmet", "armor", "gloves", "belt", "shoes", "necklace", "trim"]
BY_BONE = {"head": "helmet", "lowerarm": "gloves", "hand": "gloves", "hips": "belt", "lowerleg": "shoes", "foot": "shoes"}
zone_now = [None]


def add(bm, colour, bones, glow=False):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    guess = BY_BONE.get(bones.split(".")[0], "armor") if isinstance(bones, str) else "armor"
    parts.append([bm, colour, bones, glow, zone_now[0] or guess])
    return bm


class zone:
    """All parts made inside belong to this zone, unless an outer one is set already."""

    def __init__(self, name):
        self.name = name

    def __enter__(self):
        self.before = zone_now[0]
        zone_now[0] = self.before or self.name

    def __exit__(self, *_):
        zone_now[0] = self.before


def zoned(name):
    def wrap(make):
        def inside(*a, **k):
            with zone(name):
                return make(*a, **k)
        inside.__name__ = make.__name__
        return inside
    return wrap


def move(bm, *steps):
    m = Matrix.Identity(4)
    for s in steps:
        m = s @ m
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return bm


def at(x, y, z):
    return Matrix.Translation((x, y, z))


def turn(axis, a):
    return Matrix.Rotation(a, 4, axis)


def grow(x, y, z):
    return Matrix.Diagonal((x, y, z, 1))


def ball(r, u=12, v=8, low=None):
    """A ball, or only what lies above "low" (in radii)."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v, radius=r)
    if low is not None:
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, low * r), plane_no=(0, 0, 1), clear_inner=True)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
    return bm


def spike(r, h, sides=5):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=0.004, depth=h)
    return move(bm, at(0, 0, h / 2))


def path(points, sides=8):
    return tube([(Vector(p), r) for p, r in points], sides)


def hoop(z, r, thick, high, sides=20):
    """A ring that is open in the middle."""
    bm = lathe([(z - high, r), (z - high, r + thick), (z + high, r + thick), (z + high, r), (z - high, r)], sides, (0, 0, 0))
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if len(f.verts) == sides], context="FACES_ONLY")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return bm


def both(bone):
    return ((1, bone + ".l"), (-1, bone + ".r"))


def smooth(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def skirt(p):
    """Cloth below the belt follows the leg on its side."""
    t = smooth(0.92, 0.3, p.z) * 0.8
    left = smooth(-0.14, 0.14, p.x)
    return [("hips", 1 - t), ("upperleg.l", t * left), ("upperleg.r", t * (1 - left))]


def back(p):
    """A cape hangs from the shoulders and swings a little with the legs."""
    t = smooth(1.5, 0.2, p.z)
    left = smooth(-0.3, 0.3, p.x)
    return [("chest", 1 - t * 0.75), ("hips", t * 0.35), ("upperleg.l", t * 0.4 * left), ("upperleg.r", t * 0.4 * (1 - left))]


# --- cloth ---------------------------------------------------------------------


def cloth(colour, top, low, wide, y, bones, curve=0.12, torn=0.16, seed=1, narrow=0.7):
    """A hanging piece with a torn lower edge. curve bends its sides toward the body."""
    dice = random.Random(seed)
    cols, rows = 10, 8
    bm = bmesh.new()
    sheets = []
    drop = [dice.uniform(0, torn) * (1.4 if i % 2 else 0.4) for i in range(cols + 1)]
    for layer in (0, 1):
        sheet = []
        for r in range(rows + 1):
            k = r / rows
            row = []
            for c in range(cols + 1):
                u = c / cols * 2 - 1
                w = wide * (narrow + (1 - narrow) * k) * 0.5
                z = top + (low + drop[c] - top) * k
                fold = math.sin(u * 9.0 + seed) * 0.022 * (0.3 + k)
                away = (y(k) if callable(y) else y) + fold
                sign = 1 if away > 0 else -1
                row.append(bm.verts.new((u * w, away - sign * curve * u * u - sign * layer * 0.03, z)))
            sheet.append(row)
        sheets.append(sheet)
    a, b = sheets
    for r in range(rows):
        for c in range(cols):
            bm.faces.new((a[r][c], a[r][c + 1], a[r + 1][c + 1], a[r + 1][c]))
            bm.faces.new((b[r][c], b[r + 1][c], b[r + 1][c + 1], b[r][c + 1]))
    rim = [(0, c) for c in range(cols)] + [(r, cols) for r in range(rows)] + [(rows, c) for c in range(cols, 0, -1)] + [(r, 0) for r in range(rows, 0, -1)]
    for i, (r, c) in enumerate(rim):
        r2, c2 = rim[(i + 1) % len(rim)]
        bm.faces.new((a[r][c], b[r][c], b[r2][c2], a[r2][c2]))
    add(bm, colour, bones)


@zoned("mark")
def cape(colour, low=0.32, wide=1.05, seed=3):
    cloth(colour, 1.56, low, wide, lambda k: 0.2 + 0.2 * k, back, 0.1, 0.24, seed, 0.62)


@zoned("armor")
def robe(colour, low=0.2, r=0.4, seed=2):
    bm = lathe([(low, r), (low + 0.18, r * 0.93), (0.6, r * 0.8), (0.8, 0.27), (0.98, 0.215)], 24, (0, 0, 0), 0.075, 8, 0.86)
    dice = random.Random(seed)
    for v in bm.verts:
        if v.co.z < low + 0.03:
            v.co.z += dice.uniform(0, 0.17)
    add(bm, colour, skirt)


@zoned("armor")
def tabard(colour, low=0.28, wide=0.36, seed=4, behind=True):
    cloth(colour, 0.93, low, wide, lambda k: -0.2 - 0.1 * k, skirt, 0.04, 0.16, seed, 0.85)
    if behind:
        cloth(colour, 0.93, low + 0.05, wide, lambda k: 0.19 + 0.1 * k, skirt, 0.04, 0.16, seed + 9, 0.85)


# --- body ----------------------------------------------------------------------


@zoned("core")
def body(chest, belly, arm, fore, leg, shin, bulk=1.0, hand=None, trunk=True):
    b = bulk
    if trunk:
        first = len(parts)
        add(lathe([(0.68, 0.13), (0.74, 0.2), (0.86, 0.225), (0.97, 0.2)], 14, (0, 0, 0), flat=0.78), leg, "hips")
        add(lathe([(0.9, 0.195), (1.02, 0.19 * b), (1.14, 0.205 * b), (1.24, 0.22 * b)], 14, (0, 0, 0), flat=0.76), belly, "spine")
        add(lathe([(1.12, 0.2 * b), (1.24, 0.275 * b), (1.38, 0.32 * b), (1.5, 0.29 * b), (1.57, 0.17), (1.6, 0.1)], 16, (0, 0, 0), flat=0.7), chest, "chest")
        add(lathe([(1.54, 0.105), (1.7, 0.09)], 10, (0, 0, 0)), belly, "chest")
        for part in parts[first:]:
            part[4] = "trunk" if part[4] == "core" else part[4]
    for s, bone in both("upperarm"):
        add(path([((s * 0.2, 0, ARM), 0.09 * b), ((s * 0.3, 0, ARM + 0.005), 0.115 * b), ((s * 0.42, 0, ARM), 0.105 * b), ((s * 0.6, 0, ARM), 0.075)]), arm, bone)
    for s, bone in both("lowerarm"):
        add(path([((s * 0.55, 0, ARM), 0.075), ((s * 0.67, 0, ARM), 0.095 * b), ((s * 0.82, 0, ARM), 0.075), ((s * 0.94, 0, ARM), 0.06)]), fore, bone)
    for s, bone in both("hand"):
        add(box((0.15, 0.13, 0.15), (s * 1.02, -0.005, ARM - 0.015), 0.035), hand or fore, bone)
        add(box((0.07, 0.06, 0.09), (s * 0.98, -0.085, ARM - 0.01), 0.02), hand or fore, bone)
    for s, bone in both("upperleg"):
        add(path([((s * 0.13, 0, 0.88), 0.12), ((s * 0.175, 0, 0.75), 0.135 * b), ((s * LEG, 0, 0.56), 0.112 * b), ((s * LEG, 0, 0.4), 0.085)]), leg, bone)
    for s, bone in both("lowerleg"):
        add(path([((s * LEG, 0, 0.47), 0.085), ((s * LEG, 0.02, 0.33), 0.1 * b), ((s * LEG, 0.015, 0.2), 0.075), ((s * LEG, 0.01, 0.1), 0.075)]), shin, bone)
    for s, bone in both("foot"):
        shoe = slab([(-0.1, 0), (0.24, 0), (0.23, 0.05), (0.1, 0.1), (0.03, 0.17), (-0.1, 0.17)], 0.155, (0, 0, 0), 0.025)
        add(move(shoe, turn("Z", -math.pi / 2), at(s * LEG, 0, 0.0)), shin, bone)


@zoned("belt")
def belt(colour, buckle, z=0.95):
    add(lathe([(z - 0.05, 0.225), (z - 0.04, 0.24), (z + 0.04, 0.24), (z + 0.05, 0.225)], 16, (0, 0, 0), flat=0.8), colour, "hips")
    add(box((0.13, 0.05, 0.12), (0, -0.2, z), 0.02), buckle, "hips")


@zoned("armor")
def pauldrons(colour, size=1.0, lames=3, spikes=0, trim=None, only=0):
    for s, bone in both("upperarm"):
        if only and s != only:
            continue
        for i in range(lames):
            r = (0.205 - 0.022 * i) * size
            plate = ball(r, 14, 9, -0.12)
            add(move(plate, grow(1.0, 1.02, 0.86), turn("Y", s * (0.35 + 0.3 * i)), at(s * (0.31 + 0.1 * i * size), 0, ARM + 0.05 - 0.028 * i)), colour if i % 2 == 0 or not trim else trim, bone)
        for i in range(spikes):
            a = s * (0.1 + 0.55 * i)
            add(move(spike(0.045 * size, 0.24 * size), at(0, 0, 0.16 * size), turn("Y", a), at(s * 0.32, 0, ARM + 0.05)), BONE if spikes > 2 else IRON, bone)


@zoned("gloves")
def gauntlets(colour, size=1.0, knuckles=False):
    for s, bone in both("lowerarm"):
        cuff = lathe([(0.0, 0.135 * size), (0.06, 0.12 * size), (0.2, 0.092 * size), (0.3, 0.08 * size)], 10, (0, 0, 0))
        add(move(cuff, turn("Y", s * math.pi / 2), at(s * 0.62, 0, ARM)), colour, bone)
    for s, bone in both("hand"):
        add(box((0.17 * size, 0.15 * size, 0.1 * size), (s * 1.02, 0, ARM + 0.045), 0.03), colour, bone)
        if knuckles:
            for y in (-0.05, 0.0, 0.05):
                add(move(spike(0.024, 0.09, 4), turn("Y", s * math.pi / 2), at(s * 1.09, y * size, ARM + 0.03)), BONE, bone)


@zoned("shoes")
def greaves(colour, size=1.0):
    for s, bone in both("lowerleg"):
        plate = slab([(-0.07, 0.12), (0.07, 0.12), (0.095, 0.36), (0.07, 0.47), (0, 0.55), (-0.07, 0.47), (-0.095, 0.36)], 0.09, (s * LEG, -0.07, 0), 0.03)
        add(plate, colour, bone)
    for s, bone in both("upperleg"):
        add(move(ball(0.1 * size, 10, 7), grow(1, 0.8, 1), at(s * LEG, -0.05, KNEE + 0.02)), colour, bone)
        add(slab([(-0.09, 0.5), (0.09, 0.5), (0.12, 0.78), (-0.12, 0.78)], 0.08, (s * 0.195, -0.1, 0), 0.03), colour, bone)


def plate(colour, trim=None):
    """Breastplate with a ridge, a gorget and three rows over the belly."""
    add(lathe([(1.13, 0.235), (1.26, 0.31), (1.4, 0.345), (1.5, 0.31), (1.56, 0.2)], 16, (0, 0, 0), flat=0.73), colour, "chest")
    add(slab([(-0.03, 1.14), (0.03, 1.14), (0.05, 1.42), (0, 1.52), (-0.05, 1.42)], 0.08, (0, -0.235, 0), 0.02), trim or colour, "chest")
    add(lathe([(1.5, 0.215), (1.58, 0.165), (1.68, 0.17)], 12, (0, 0, 0)), trim or colour, "chest")
    for i in range(3):
        add(lathe([(0.93 + 0.075 * i, 0.232), (1.02 + 0.075 * i, 0.218)], 14, (0, 0, 0), flat=0.8), colour, "spine")


def tassets(colour, n=3):
    for s, bone in both("upperleg"):
        for i in range(n):
            p = slab([(-0.1, 0), (0.1, 0), (0.085, 0.13), (-0.085, 0.13)], 0.045, (0, 0, 0), 0.015)
            add(move(p, turn("X", -0.12), turn("Z", s * 0.75), at(s * (0.2 + 0.012 * (n - i)), -0.14, 0.6 + 0.09 * i)), colour, bone)


def fur(colour, r=0.3, z=1.5, n=17, seed=5, long=0.2):
    """Tufts around the shoulders."""
    dice = random.Random(seed)
    for ring in range(2):
        for i in range(n):
            a = math.tau * (i + 0.5 * ring) / n
            tuft = spike(0.075, long * dice.uniform(0.8, 1.3), 4)
            lean = 2.05 + dice.uniform(-0.2, 0.2) - 0.4 * ring
            add(move(tuft, turn("Y", lean), turn("Z", a), at(math.cos(a) * r * (0.95 - 0.25 * ring), math.sin(a) * r * 0.7 * (0.95 - 0.25 * ring), z + 0.07 * ring)), colour, "chest")


@zoned("necklace")
def beads(colour, r, z, bone, n=16, size=0.045, low=0.12):
    for i in range(n):
        a = math.tau * i / n
        add(move(ball(size, 7, 5), at(math.cos(a) * r, math.sin(a) * r * 0.78, z - low * max(0.0, -math.sin(a)))), colour, bone)


# --- heads ---------------------------------------------------------------------


def eyes(colour, z=1.84, gap=0.062, y=-0.17, size=1.0, one=False):
    """Two slanted slits, or a single round one."""
    if one:
        add(move(ball(0.042 * size, 10, 6), grow(1, 0.5, 1), at(0, y, z)), colour, "head", True)
        return
    for s in (-1, 1):
        shape = [(-0.034, -0.004), (0.0, -0.018), (0.036, 0.002), (0.034, 0.02), (-0.03, 0.006)]
        if s < 0:
            shape = [(-x, w) for x, w in shape[::-1]]
        add(slab([(x * size, w * size) for x, w in shape], 0.03, (s * gap, y, z), 0.0), colour, "head", True)


def hood(colour, tall=0.0, deep=0.0, mantle=True):
    shell = lathe([(1.58, 0.15), (1.66, 0.2), (1.8, 0.235), (1.95, 0.205), (2.06 + tall * 0.5, 0.12), (2.12 + tall, 0.02)], 16, (0, 0, 0))
    for v in shell.verts:
        # The tip falls back and the brow reaches forward.
        k = smooth(1.9, 2.12 + tall, v.co.z)
        v.co.y += 0.12 * k + (-0.05 - deep if v.co.y < 0 and v.co.z > 1.7 and v.co.z < 2.0 else 0.02)
    shell = cut(shell, lathe([(1.62, 0.05), (1.72, 0.125), (1.84, 0.135), (1.94, 0.09), (2.0, 0.01)], 12, (0, -0.27 - deep, 0), flat=1.5))
    add(shell, colour, "head")
    if mantle:
        add(lathe([(1.4, 0.36), (1.44, 0.375), (1.54, 0.27), (1.64, 0.17), (1.68, 0.14)], 18, (0, 0, 0), 0.05, 6, 0.76), colour, "chest")


def skull(colour=VOID, z=1.82, size=1.0):
    add(move(ball(0.165 * size, 14, 10), grow(0.92, 1.0, 1.16), at(0, 0, z)), colour, "head")


def horn(points, colour, bone="head", sides=7):
    for s in (-1, 1):
        add(path([((s * x, y, z), r) for x, y, z, r in points], sides), colour, bone)


# --- figures -------------------------------------------------------------------


def reaver():
    red = (0.56, 0.17, 0.16)
    body(FLESH, FLESH, FLESH, HIDE, (0.3, 0.24, 0.24), HIDE, 1.12)
    # Straps over a scarred chest, one huge shoulder, furs.
    for s in (-1, 1):
        strap = slab([(-0.045, 0), (0.045, 0), (0.045, 0.62), (-0.045, 0.62)], 0.05, (0, 0, 0), 0.012)
        add(move(strap, turn("Y", s * 0.5), at(s * -0.15, -0.245, 1.0)), HIDE, "chest")
    add(move(ball(0.07, 10, 6), grow(1, 0.5, 1), at(0, -0.275, 1.28)), IRON, "chest")
    fur(FUR, 0.33, 1.52, 17, 5, 0.24)
    pauldrons(IRON, 1.25, 2, 3, red, 1)
    pauldrons(HIDE, 0.95, 2, 0, None, -1)
    gauntlets(IRON, 1.1)
    greaves(IRON, 1.0)
    tabard(red, 0.3, 0.4, 4)
    fur(FUR, 0.27, 0.9, 13, 8, 0.2)
    belt(HIDE, BRASS, 0.97)
    add(move(ball(0.075, 10, 7), grow(0.9, 0.8, 1.1), at(0.16, -0.21, 0.85)), BONE, "hips")
    cape(red, 0.42, 1.0, 6)
    # A helm like a skull, with horns.
    skull(VOID, 1.82, 1.0)
    add(move(ball(0.2, 16, 10, 0.02), grow(0.96, 1.06, 1.2), at(0, 0.005, 1.84)), IRON, "head")
    add(slab([(-0.035, 1.72), (0.035, 1.72), (0.055, 1.86), (0.2, 1.88), (0.19, 1.95), (-0.19, 1.95), (-0.2, 1.88), (-0.055, 1.86)], 0.07, (0, -0.19, 0), 0.018), IRON, "head")
    for s in (-1, 1):
        cheek = slab([(-0.07, 0.0), (0.05, -0.03), (0.085, 0.14), (0.0, 0.17), (-0.085, 0.14)], 0.05, (0, 0, 0), 0.015)
        add(move(cheek, turn("Z", s * 0.75), at(s * 0.135, -0.135, 1.66)), IRON, "head")
    add(slab([(-0.022, 1.93), (0.022, 1.93), (0.03, 2.06), (0, 2.12), (-0.03, 2.06)], 0.3, (0, -0.06, 0), 0.01), red, "head")
    horn([(0.16, 0.0, 1.94, 0.062), (0.3, 0.0, 1.97, 0.056), (0.4, -0.03, 2.08, 0.043), (0.41, -0.08, 2.23, 0.026), (0.36, -0.13, 2.34, 0.004)], BONE)
    eyes((1.0, 0.32, 0.12), 1.835, 0.075, -0.175, 1.15)


def dancer():
    night = (0.27, 0.31, 0.46)
    silk = (0.68, 0.66, 0.72)
    body(night, night, night, IRON, (0.24, 0.26, 0.36), IRON, 0.9)
    add(lathe([(1.13, 0.2), (1.26, 0.26), (1.4, 0.295), (1.48, 0.26)], 16, (0, 0, 0), flat=0.73), STEEL, "chest")
    add(slab([(-0.02, 1.15), (0.02, 1.15), (0.09, 1.4), (0, 1.36), (-0.09, 1.4)], 0.06, (0, -0.2, 0), 0.012), night, "chest")
    # Blades at one shoulder like the feathers of a wing.
    for i in range(4):
        blade = slab([(-0.045, 0), (0.045, 0), (0.05, 0.26 - 0.03 * i), (0, 0.42 - 0.05 * i)], 0.03, (0, 0, 0), 0.01)
        add(move(blade, turn("Y", 0.55 + 0.33 * i), at(0.29 + 0.03 * i, 0.03 * i, ARM + 0.06)), STEEL, "upperarm.l")
    pauldrons(STEEL, 0.8, 2, 0, night)
    gauntlets(STEEL, 0.9)
    greaves(STEEL, 0.9)
    tabard(night, 0.22, 0.26, 7)
    belt(silk, STEEL)
    cloth(silk, 0.95, 0.35, 0.2, lambda k: -0.21 - 0.12 * k, skirt, 0.01, 0.2, 12, 0.5)
    with zone("mark"):
        # Two long ends of the scarf.
        for s in (-1, 1):
            cloth(silk, 1.6, 0.62, 0.2, lambda k, s=s: 0.2 + 0.28 * k + 0.04 * s, back, 0.01, 0.3, 20 + s, 0.6)
            move(parts[-1][0], at(s * 0.13, 0, 0))
    add(lathe([(1.5, 0.23), (1.56, 0.26), (1.66, 0.2), (1.7, 0.15)], 14, (0, 0, 0), 0.06, 5, 0.85), silk, "chest")
    hood(night, 0.06, 0.0, False)
    skull(VOID, 1.82, 0.95)
    # A smooth mask without a mouth.
    mask = slab([(-0.03, 1.64), (0.03, 1.64), (0.1, 1.74), (0.115, 1.88), (0.07, 1.95), (-0.07, 1.95), (-0.115, 1.88), (-0.1, 1.74)], 0.09, (0, -0.15, 0), 0.035)
    add(mask, (0.84, 0.83, 0.86), "head")
    add(slab([(-0.007, 1.7), (0.007, 1.7), (0.012, 1.94), (-0.012, 1.94)], 0.1, (0, -0.155, 0), 0.0), (0.6, 0.2, 0.22), "head")
    eyes((0.7, 0.88, 1.0), 1.84, 0.058, -0.2, 0.95)


def monk():
    ochre = (0.64, 0.4, 0.2)
    skin = (0.5, 0.42, 0.42)
    body(skin, skin, skin, skin, (0.28, 0.24, 0.26), HIDE, 1.1, IRON)
    # Chest and belly muscles.
    for s in (-1, 1):
        add(move(ball(0.13, 12, 8), grow(1.05, 0.5, 0.75), at(s * 0.115, -0.175, 1.41)), skin, "chest")
        for i in range(3):
            add(move(ball(0.06, 8, 6), grow(1.1, 0.5, 0.75), at(s * 0.058, -0.15, 1.02 + 0.085 * i)), skin, "spine")
    gauntlets(IRON, 1.55, True)
    for s, bone in both("lowerarm"):
        for i in range(2):
            ring = lathe([(0.0, 0.15 - 0.02 * i), (0.05, 0.15 - 0.02 * i)], 10, (0, 0, 0))
            add(move(ring, turn("Y", s * math.pi / 2), at(s * (0.68 + 0.12 * i), 0, ARM)), BRASS, bone)
    robe(ochre, 0.3, 0.38, 5)
    belt((0.3, 0.2, 0.2), BRASS)
    cloth((0.3, 0.2, 0.2), 0.95, 0.3, 0.24, lambda k: -0.23 - 0.14 * k, skirt, 0.02, 0.18, 6, 0.8)
    beads((0.36, 0.2, 0.17), 0.27, 1.55, "chest", 16, 0.052, 0.3)
    sash = slab([(-0.09, 0), (0.09, 0), (0.09, 0.72), (-0.09, 0.72)], 0.05, (0, 0, 0), 0.015)
    add(move(sash, turn("Y", -0.52), at(0.18, -0.225, 0.95)), ochre, "chest")
    add(move(ball(0.17, 12, 8, -0.1), grow(1, 1, 0.8), turn("Y", -0.4), at(-0.29, 0, ARM + 0.03)), ochre, "upperarm.r")
    # Shaved head, a knot of hair and a mask of iron with tusks.
    skull(skin, 1.83, 1.0)
    for s in (-1, 1):
        add(move(ball(0.035, 7, 5), grow(0.5, 1, 1.4), at(s * 0.155, 0.01, 1.8)), skin, "head")
    add(path([((0, 0.08, 1.98), 0.05), ((0, 0.13, 2.06), 0.055), ((0, 0.22, 2.08), 0.04), ((0, 0.3, 1.98), 0.006)], 7), VOID, "head")
    brow = slab([(-0.15, 1.88), (-0.02, 1.845), (0.02, 1.845), (0.15, 1.88), (0.13, 1.92), (-0.13, 1.92)], 0.08, (0, -0.135, 0), 0.015)
    add(brow, skin, "head")
    jaw = slab([(-0.07, 1.62), (0.07, 1.62), (0.14, 1.72), (0.15, 1.8), (0.03, 1.79), (0, 1.83), (-0.03, 1.79), (-0.15, 1.8), (-0.14, 1.72)], 0.12, (0, -0.13, 0), 0.03)
    add(jaw, IRON, "head")
    for i in range(6):
        add(box((0.014, 0.03, 0.05), (-0.055 + 0.022 * i, -0.195, 1.7), 0.0), BONE, "head")
    horn([(0.075, -0.18, 1.69, 0.02), (0.1, -0.21, 1.75, 0.016), (0.1, -0.21, 1.83, 0.003)], BONE, "head", 5)
    eyes((1.0, 0.72, 0.25), 1.838, 0.062, -0.165, 1.0)


def sniper():
    moss = (0.33, 0.4, 0.29)
    dark = (0.27, 0.27, 0.25)
    body(HIDE, HIDE, moss, HIDE, dark, HIDE, 0.92)
    add(lathe([(1.13, 0.21), (1.26, 0.265), (1.4, 0.3), (1.5, 0.26)], 16, (0, 0, 0), flat=0.73), (0.36, 0.28, 0.24), "chest")
    strap = slab([(-0.035, 0), (0.035, 0), (0.035, 0.7), (-0.035, 0.7)], 0.05, (0, 0, 0), 0.01)
    add(move(strap, turn("Y", 0.55), at(-0.18, -0.215, 0.98)), dark, "chest")
    for i in range(4):
        add(box((0.035, 0.05, 0.11), (-0.12 + 0.075 * i, -0.24, 1.09 + 0.12 * i), 0.01), BRASS, "chest")
    with zone("mark"):
        # A quiver full of bolts on the back.
        quiver = lathe([(0.0, 0.085), (0.55, 0.11), (0.58, 0.12), (0.62, 0.11)], 9, (0, 0, 0))
        add(move(quiver, turn("Y", -0.5), at(0.16, 0.27, 1.0)), HIDE, "chest")
        for i in range(5):
            a = math.tau * i / 5
            bolt = path([((0, 0, 0.5), 0.012), ((0, 0, 0.74), 0.012), ((0, 0, 0.75), 0.034), ((0, 0, 0.86), 0.02)], 4)
            add(move(bolt, at(math.cos(a) * 0.055, math.sin(a) * 0.055, 0), turn("Y", -0.5), at(0.16, 0.27, 1.0)), BONE, "chest")
    pauldrons((0.36, 0.28, 0.24), 0.9, 3, 0, dark, 1)
    gauntlets(dark, 0.95)
    greaves((0.36, 0.28, 0.24), 0.9)
    belt(dark, BRASS)
    for x in (-0.17, 0.17):
        add(box((0.11, 0.09, 0.13), (x, -0.17, 0.87), 0.02), HIDE, "hips")
    cloth(moss, 0.93, 0.35, 0.62, lambda k: 0.19 + 0.13 * k, skirt, 0.18, 0.24, 14, 0.8)
    cape(moss, 0.55, 0.95, 9)
    # Feathers on the mantle, a deep hood and a mask of bone with one eye.
    fur((0.24, 0.27, 0.24), 0.32, 1.47, 15, 3, 0.2)
    hood(moss, 0.12, 0.03)
    skull(VOID, 1.82, 0.95)
    mask = slab([(0.0, 1.6), (0.06, 1.69), (0.115, 1.8), (0.11, 1.93), (0.05, 1.97), (-0.05, 1.97), (-0.11, 1.93), (-0.115, 1.8), (-0.06, 1.69)], 0.1, (0, -0.15, 0), 0.035)
    add(mask, BONE, "head")
    add(move(lathe([(0.0, 0.062), (0.05, 0.066), (0.07, 0.05)], 12, (0, 0, 0)), turn("X", math.pi / 2), at(0, -0.17, 1.85)), IRON, "head")
    eyes((0.62, 1.0, 0.45), 1.85, 0, -0.24, 1.0, True)


def sage():
    ash = (0.42, 0.36, 0.38)
    ember = (1.0, 0.45, 0.12)
    body(ash, ash, ash, VOID, ash, IRON, 0.92, VOID)
    robe(ash, 0.16, 0.42, 8)
    cloth((0.6, 0.24, 0.12), 0.95, 0.24, 0.27, lambda k: -0.24 - 0.17 * k, skirt, 0.03, 0.16, 5, 0.85)
    add(lathe([(1.12, 0.225), (1.26, 0.28), (1.4, 0.32), (1.52, 0.29), (1.56, 0.2)], 16, (0, 0, 0), flat=0.75), ash, "chest")
    # Cracks that still burn.
    for x, z, a, h in ((-0.1, 1.3, 0.5, 0.2), (0.07, 1.36, -0.6, 0.17), (0.0, 1.2, 0.15, 0.16)):
        crack = slab([(-0.012, 0), (0.008, 0.02), (0.016, h * 0.5), (0.0, h), (-0.01, h * 0.5)], 0.05, (0, 0, 0), 0.0)
        add(move(crack, turn("Y", a), at(x, -0.225, z)), ember, "chest", True)
    for s, bone in both("upperarm"):
        sleeve = lathe([(0.0, 0.11), (0.2, 0.13), (0.3, 0.15)], 12, (0, 0, 0), 0.05, 5)
        add(move(sleeve, turn("Y", s * math.pi / 2), at(s * 0.28, 0, ARM)), ash, bone)
    with zone("armor"):
        for s, bone in both("lowerarm"):
            sleeve = lathe([(0.0, 0.12), (0.18, 0.17), (0.3, 0.215)], 12, (0, 0, 0), 0.06, 5)
            for v in sleeve.verts:
                v.co.x += 0.2 * smooth(0.05, 0.3, v.co.z) * (1 if v.co.x > 0 else 0)
            add(move(sleeve, turn("Y", math.pi / 2), turn("Z", 0 if s > 0 else math.pi), at(s * 0.56, 0, ARM)), ash, bone)
            add(slab([(-0.1, -0.01), (0.1, -0.006), (0.11, 0.004), (-0.09, 0.01)], 0.14, (s * 0.88, 0, ARM + 0.01), 0.0), ember, bone, True)
    pauldrons(IRON, 0.95, 2, 2)
    # A high broken collar.
    for i in range(9):
        a = math.pi * (0.02 + 0.96 * i / 8)
        shard = slab([(-0.065, 0), (0.065, 0), (0.05, 0.3 + 0.12 * math.sin(a)), (-0.02, 0.38 + 0.14 * math.sin(a))], 0.035, (0, 0, 0), 0.01)
        add(move(shard, turn("X", -0.25), turn("Z", a - math.pi / 2), at(math.cos(a) * 0.25, math.sin(a) * 0.2 + 0.03, 1.5)), IRON, "chest")
    belt(HIDE, BRASS)
    skull((0.16, 0.14, 0.15), 1.82, 1.0)
    add(slab([(-0.06, 1.62), (0.06, 1.62), (0.1, 1.74), (-0.1, 1.74)], 0.13, (0, -0.09, 0), 0.03), (0.16, 0.14, 0.15), "head")
    add(slab([(-0.075, 1.675), (0, 1.7), (0.075, 1.675), (0.05, 1.71), (0, 1.722), (-0.05, 1.71)], 0.05, (0, -0.15, 0), 0.0), ember, "head", True)
    eyes(ember, 1.835, 0.066, -0.155, 1.3)
    # A crown of iron thorns with a coal in the middle.
    add(lathe([(1.9, 0.178), (1.95, 0.186), (1.99, 0.176)], 14, (0, 0, 0)), IRON, "head")
    for i in range(9):
        a = math.tau * (i + 0.5) / 9 - math.pi / 2
        add(move(spike(0.034, 0.3 if i % 2 else 0.2), turn("Y", 0.2), turn("Z", a), at(math.cos(a) * 0.165, math.sin(a) * 0.165, 1.95)), IRON, "head")
    add(move(ball(0.03, 8, 5), at(0, -0.185, 1.945)), ember, "head", True)


def oath():
    white = (0.74, 0.7, 0.62)
    body(IRON, IRON, IRON, IRON, IRON, STEEL, 1.08)
    plate(STEEL, BRASS)
    pauldrons(STEEL, 1.2, 3, 0, BRASS)
    # A raised guard at the neck of the left shoulder.
    guard = slab([(-0.12, 0), (0.12, 0), (0.13, 0.16), (0, 0.24), (-0.13, 0.16)], 0.045, (0, 0, 0), 0.015)
    add(move(guard, turn("Z", math.pi / 2), at(0.27, 0, ARM + 0.13)), STEEL, "upperarm.l")
    gauntlets(STEEL, 1.15)
    greaves(STEEL, 1.1)
    tabard(white, 0.24, 0.36, 3)
    cross = slab(cross_outline(0.2, 0.34, 0.05, 0.22), 0.05, (0, -0.265, 0.5), 0.008)
    add(cross, (0.55, 0.2, 0.18), skirt)
    tassets(STEEL)
    belt(HIDE, BRASS)
    cape((0.36, 0.38, 0.5), 0.2, 1.1, 2)
    # Great helm: a flat top, a narrow slit and a cross of brass.
    helm = lathe([(1.6, 0.17), (1.68, 0.2), (1.82, 0.21), (1.97, 0.2), (2.06, 0.165), (2.09, 0.06)], 14, (0, 0, 0), flat=1.08)
    helm = cut(helm, box((0.3, 0.2, 0.042), (0, -0.22, 1.85), 0.0))
    add(helm, STEEL, "head")
    add(box((0.32, 0.06, 0.07), (0, -0.115, 1.85), 0.0), VOID, "head")
    add(box((0.045, 0.05, 0.44), (0, -0.215, 1.83), 0.012), BRASS, "head")
    for s in (-1, 1):
        add(move(box((0.17, 0.035, 0.035), (0, 0, 0), 0.01), turn("Z", s * 0.45), at(s * 0.095, -0.2, 1.895)), BRASS, "head")
        for i in range(3):
            add(box((0.014, 0.05, 0.05), (s * (0.05 + 0.032 * i), -0.2 + 0.016 * i, 1.72), 0.0), VOID, "head")
    for i in range(7):
        a = math.tau * i / 7 - math.pi / 2
        add(move(spike(0.036, 0.17 if i else 0.24, 4), turn("Y", 0.25), turn("Z", a), at(math.cos(a) * 0.165, math.sin(a) * 0.17, 2.02)), BRASS, "head")
    eyes((1.0, 0.86, 0.5), 1.85, 0.07, -0.16, 1.05)


def binder():
    plum = (0.39, 0.31, 0.44)
    dark = (0.27, 0.23, 0.31)
    glow = (0.35, 1.0, 0.62)
    body(plum, dark, plum, dark, dark, HIDE, 0.92, (0.5, 0.47, 0.46))
    robe(plum, 0.17, 0.41, 11)
    cloth(dark, 0.95, 0.22, 0.3, lambda k: -0.24 - 0.16 * k, skirt, 0.03, 0.2, 15, 0.8)
    add(lathe([(1.12, 0.215), (1.26, 0.27), (1.4, 0.305), (1.52, 0.26)], 16, (0, 0, 0), flat=0.75), dark, "chest")
    # Ribs worn over the robe.
    for i in range(4):
        for s in (-1, 1):
            z = 1.44 - 0.075 * i
            add(path([((s * 0.02, -0.245, z), 0.02), ((s * 0.13, -0.24, z + 0.02), 0.021), ((s * (0.245 - 0.012 * i), -0.13, z), 0.017), ((s * (0.28 - 0.015 * i), 0.0, z - 0.02), 0.006)], 5), BONE, "chest")
    add(box((0.045, 0.045, 0.33), (0, -0.25, 1.33), 0.012), BONE, "chest")
    with zone("armor"):
        for s, bone in both("lowerarm"):
            sleeve = lathe([(0.0, 0.11), (0.18, 0.16), (0.3, 0.2)], 12, (0, 0, 0), 0.06, 5)
            for v in sleeve.verts:
                v.co.x += 0.2 * smooth(0.05, 0.3, v.co.z) * (1 if v.co.x > 0 else 0)
            add(move(sleeve, turn("Y", math.pi / 2), turn("Z", 0 if s > 0 else math.pi), at(s * 0.56, 0, ARM)), plum, bone)
    # A skull on each shoulder.
    for s, bone in both("upperarm"):
        add(move(ball(0.125, 12, 8), grow(0.95, 1.1, 0.95), at(s * 0.33, -0.01, ARM + 0.09)), BONE, bone)
        add(box((0.13, 0.08, 0.08), (s * 0.33, -0.09, ARM + 0.01), 0.02), BONE, bone)
        for e in (-1, 1):
            add(move(ball(0.034, 7, 5), at(s * 0.33 + e * 0.048, -0.115, ARM + 0.095)), VOID, bone)
    belt(HIDE, BONE)
    add(move(ball(0.06, 9, 6), at(-0.18, -0.2, 0.84)), BONE, "hips")
    lamp = lathe([(0.0, 0.03), (0.02, 0.055), (0.12, 0.055), (0.16, 0.015)], 7, (0.2, -0.2, 0.74))
    add(lamp, glow, "hips", True)
    cape(dark, 0.36, 1.0, 13)
    hood(plum, 0.02, 0.0)
    skull(VOID, 1.82, 0.95)
    # The skull of a stag.
    face = lathe([(0.0, 0.055), (0.05, 0.062), (0.17, 0.075), (0.26, 0.125), (0.34, 0.12), (0.4, 0.05)], 10, (0, 0, 0), flat=0.75)
    add(move(face, turn("X", -0.34), at(0, -0.235, 1.56)), BONE, "head")
    for s in (-1, 1):
        add(move(ball(0.042, 8, 6), at(s * 0.078, -0.19, 1.845)), VOID, "head")
        add(move(ball(0.02, 7, 5), at(s * 0.082, -0.225, 1.845)), glow, "head", True)
        add(move(ball(0.016, 6, 4), at(s * 0.025, -0.285, 1.6)), VOID, "head")
    horn([(0.07, -0.1, 1.95, 0.034), (0.17, -0.02, 2.1, 0.031), (0.3, 0.03, 2.24, 0.026), (0.33, 0.0, 2.4, 0.019), (0.27, -0.05, 2.54, 0.004)], BONE, "head", 6)
    horn([(0.2, -0.01, 2.13, 0.024), (0.21, -0.1, 2.24, 0.017), (0.18, -0.16, 2.33, 0.003)], BONE, "head", 5)
    horn([(0.31, 0.03, 2.27, 0.021), (0.42, 0.02, 2.33, 0.015), (0.48, -0.02, 2.43, 0.003)], BONE, "head", 5)


def witch():
    gown = (0.31, 0.35, 0.27)
    dark = (0.2, 0.19, 0.21)
    glow = (0.72, 1.0, 0.36)
    pale = (0.52, 0.54, 0.46)
    body(gown, dark, gown, pale, dark, HIDE, 0.86, pale)
    robe(gown, 0.13, 0.44, 21)
    cloth(dark, 0.95, 0.2, 0.34, lambda k: -0.23 - 0.18 * k, skirt, 0.04, 0.24, 22, 0.75)
    add(lathe([(1.12, 0.2), (1.26, 0.25), (1.4, 0.285), (1.52, 0.24)], 16, (0, 0, 0), flat=0.74), dark, "chest")
    # Laces of dried gut over the chest.
    for i in range(4):
        for s in (-1, 1):
            add(path([((s * 0.075, -0.205 - 0.012 * i, 1.14 + 0.075 * i), 0.011), ((-s * 0.075, -0.215 - 0.012 * i, 1.2 + 0.075 * i), 0.011)], 4), BONE, "chest")
    with zone("armor"):
        for s, bone in both("lowerarm"):
            sleeve = lathe([(0.0, 0.11), (0.16, 0.17), (0.3, 0.25)], 12, (0, 0, 0), 0.08, 5)
            for v in sleeve.verts:
                v.co.x += 0.28 * smooth(0.05, 0.3, v.co.z) * (1 if v.co.x > 0 else 0)
            add(move(sleeve, turn("Y", math.pi / 2), turn("Z", 0 if s > 0 else math.pi), at(s * 0.56, 0, ARM)), gown, bone)
    # Long nails.
    for s, bone in both("hand"):
        for y in (-0.05, 0.0, 0.05):
            add(move(spike(0.017, 0.17, 4), turn("Y", s * math.pi / 2), at(s * 1.08, y, ARM)), VOID, bone)
    beads(BONE, 0.27, 1.55, "chest", 13, 0.04, 0.32)
    belt(HIDE, BONE)
    # Small heads and herbs on the belt.
    for x, r in ((-0.2, 0.062), (0.19, 0.055), (0.07, 0.042)):
        add(move(ball(r, 9, 6), grow(0.9, 0.9, 1.15), at(x, -0.21, 0.82)), (0.46, 0.36, 0.28), "hips")
    for i in range(5):
        add(move(spike(0.022, 0.2, 4), turn("X", math.pi + 0.15 * (i - 2)), at(-0.1 + 0.02 * i, -0.24, 0.92)), (0.42, 0.48, 0.26), "hips")
    # Straggling hair, then the hat: a wide bent brim and a tall broken tip.
    for i in range(11):
        a = math.pi * (0.02 + 0.96 * i / 10)
        x, y = math.cos(a) * 0.17, math.sin(a) * 0.15
        add(path([((x, y, 1.92), 0.045), ((x * 1.2, y * 1.25, 1.68), 0.038), ((x * 1.35, y * 1.5 + 0.02, 1.42 - 0.05 * (i % 3)), 0.006)], 5), pale, "head")
    skull(VOID, 1.8, 0.95)
    brim = lathe([(1.925, 0.17), (1.915, 0.3), (1.88, 0.46), (1.895, 0.47), (1.945, 0.31), (1.965, 0.16)], 20, (0, 0, 0), 0.05, 5)
    for v in brim.verts:
        v.co.z += -0.35 * v.co.x * v.co.x + 0.16 * max(0.0, v.co.y)
    add(brim, dark, "head")
    add(path([((0, 0.01, 1.92), 0.19), ((0, 0.02, 2.08), 0.145), ((0.02, 0.05, 2.25), 0.095), ((0.05, 0.14, 2.38), 0.06), ((0.09, 0.27, 2.41), 0.036), ((0.12, 0.37, 2.33), 0.006)], 11), dark, "head")
    add(lathe([(1.95, 0.192), (1.96, 0.2), (2.02, 0.186), (2.03, 0.175)], 14, (0, 0, 0)), (0.42, 0.24, 0.2), "head")
    add(move(ball(0.05, 9, 6), grow(1, 0.7, 1.1), at(0, -0.2, 1.99)), BONE, "head")
    # A veil of sewn cloth below the eyes.
    veil = slab([(-0.1, 1.79), (0.1, 1.79), (0.105, 1.66), (0.05, 1.54), (0.0, 1.57), (-0.045, 1.5), (-0.105, 1.66)], 0.06, (0, -0.15, 0), 0.02)
    add(veil, pale, "head")
    eyes(glow, 1.84, 0.062, -0.16, 1.15)


def crow():
    black = (0.17, 0.18, 0.23)
    sheen = (0.27, 0.31, 0.42)
    body(black, black, black, HIDE, black, IRON, 0.94)
    add(lathe([(1.13, 0.21), (1.26, 0.27), (1.4, 0.305), (1.5, 0.26)], 16, (0, 0, 0), flat=0.73), HIDE, "chest")
    for i in range(3):
        add(box((0.3 - 0.03 * i, 0.03, 0.03), (0, -0.215 - 0.005 * i, 1.18 + 0.1 * i), 0.008), IRON, "chest")
    greaves(IRON, 0.85)
    belt(HIDE, BONE)
    # Claws of iron.
    for s, bone in both("hand"):
        for y in (-0.055, 0.0, 0.055):
            add(path([((s * 1.06, y, ARM), 0.026), ((s * 1.17, y, ARM + 0.01), 0.02), ((s * 1.25, y, ARM - 0.05), 0.003)], 5), IRON, bone)

    def feather(long, wide):
        return slab([(-wide * 0.4, 0), (wide * 0.4, 0), (wide * 0.55, long * 0.6), (0, long), (-wide * 0.55, long * 0.6)], 0.025, (0, 0, 0), 0.006)

    with zone("mark"):
        # Two folded wings: rows of long feathers from the shoulders down the back.
        for s in (-1, 1):
            for i in range(6):
                quill = feather(1.18 - 0.1 * i, 0.15)
                add(move(quill, turn("Y", math.pi - s * (0.02 + 0.115 * i)), turn("X", 0.17 + 0.012 * i), at(s * (0.06 + 0.055 * i), 0.2 - 0.012 * i, 1.55)), black if i % 2 else sheen, back)
            for i in range(5):
                quill = feather(0.52 - 0.03 * i, 0.13)
                add(move(quill, turn("Y", math.pi - s * (0.1 + 0.2 * i)), turn("X", 0.28), at(s * (0.07 + 0.065 * i), 0.21 - 0.012 * i, 1.58)), sheen if i % 2 else black, "chest")
    for s, bone in both("upperarm"):
        for i in range(5):
            quill = feather(0.46 - 0.035 * i, 0.12)
            add(move(quill, turn("Y", s * (0.5 + 0.34 * i)), at(s * (0.27 + 0.045 * i), 0.02 * i - 0.03, ARM + 0.07)), sheen if i % 2 else black, bone)
    fur(black, 0.31, 1.5, 19, 31, 0.22)
    for i in range(5):
        cloth(black if i % 2 else sheen, 0.95, 0.5 - 0.06 * (i % 2), 0.13, lambda k: -0.21 - 0.12 * k, skirt, 0.01, 0.1, 40 + i, 0.6)
        move(parts[-1][0], at(-0.2 + 0.1 * i, 0.02 * abs(i - 2), 0))
    hood(black, 0.03, 0.0, False)
    skull(VOID, 1.82, 0.95)
    # The skull of a raven, its beak bent down.
    add(move(ball(0.14, 12, 8), grow(0.92, 0.75, 1.0), at(0, -0.115, 1.86)), BONE, "head")
    add(path([((0, -0.17, 1.84), 0.085), ((0, -0.29, 1.81), 0.062), ((0, -0.42, 1.75), 0.038), ((0, -0.5, 1.66), 0.004)], 8), BONE, "head")
    add(path([((0, -0.17, 1.765), 0.05), ((0, -0.29, 1.74), 0.034), ((0, -0.39, 1.69), 0.004)], 6), BONE, "head")
    for s in (-1, 1):
        add(move(ball(0.046, 9, 6), at(s * 0.073, -0.185, 1.88)), VOID, "head")
        add(move(ball(0.024, 7, 5), at(s * 0.08, -0.222, 1.88)), (1.0, 0.3, 0.2), "head", True)
    # A crest of feathers over the brow.
    for i in range(5):
        a = (i - 2) * 0.38
        add(move(feather(0.34 - 0.04 * abs(i - 2), 0.085), turn("X", -0.75), turn("Y", a), at(0.045 * (i - 2), -0.02, 1.99)), sheen if i % 2 else black, "head")


def alchemist():
    apron = (0.45, 0.34, 0.26)
    coat = (0.35, 0.33, 0.3)
    brew = (0.55, 1.0, 0.25)
    amber = (1.0, 0.66, 0.2)
    body(coat, coat, coat, HIDE, coat, HIDE, 1.08, (0.24, 0.22, 0.21))
    robe(coat, 0.32, 0.36, 41)
    # A stained leather apron.
    cloth(apron, 0.98, 0.3, 0.42, lambda k: -0.235 - 0.13 * k, skirt, 0.05, 0.08, 42, 0.8)
    bib = slab([(-0.16, 1.0), (0.16, 1.0), (0.17, 1.3), (0.12, 1.46), (-0.12, 1.46), (-0.17, 1.3)], 0.07, (0, -0.235, 0), 0.02)
    add(bib, apron, "chest")
    for s in (-1, 1):
        strap = slab([(-0.03, 0), (0.03, 0), (0.03, 0.2), (-0.03, 0.2)], 0.05, (0, 0, 0), 0.01)
        add(move(strap, turn("Y", s * 0.35), at(s * 0.11, -0.215, 1.41)), HIDE, "chest")
    gauntlets((0.24, 0.22, 0.21), 1.3)
    pauldrons(HIDE, 0.95, 2, 0)
    with zone("mark"):
        # The still on the back: two glass vessels, a copper dome and a pipe over the shoulder.
        for s in (-1, 1):
            add(lathe([(1.06, 0.05), (1.08, 0.115), (1.42, 0.115), (1.46, 0.05)], 10, (s * 0.155, 0.33, 0)), brew if s > 0 else amber, "chest", True)
            for z in (1.07, 1.25, 1.44):
                add(lathe([(z - 0.022, 0.12), (z - 0.018, 0.13), (z + 0.018, 0.13), (z + 0.022, 0.12)], 10, (s * 0.155, 0.33, 0)), BRASS, "chest")
        add(move(ball(0.17, 12, 8, -0.1), at(0, 0.34, 1.52)), BRASS, "chest")
        add(path([((0, 0.34, 1.68), 0.045), ((0.03, 0.36, 1.86), 0.042), ((0.2, 0.32, 1.95), 0.04), ((0.32, 0.16, 1.85), 0.036), ((0.33, 0.04, 1.68), 0.034)], 7), BRASS, "chest")
        add(box((0.4, 0.08, 0.42), (0, 0.22, 1.27), 0.02), HIDE, "chest")
    belt(HIDE, BRASS)
    # Vials on the belt and across the chest.
    for i, x in enumerate((-0.21, -0.12, 0.12, 0.21)):
        add(lathe([(0.76, 0.02), (0.77, 0.036), (0.86, 0.036), (0.89, 0.016)], 7, (x, -0.24 + 0.05 * (abs(x) > 0.15), 0)), (brew, amber, (0.5, 0.75, 1.0), brew)[i], "hips", True)
        add(box((0.035, 0.035, 0.03), (x, -0.24 + 0.05 * (abs(x) > 0.15), 0.9), 0.0), HIDE, "hips")
    # A mask of leather and brass: two round glasses, a snout with a filter.
    hood(coat, -0.03, -0.01)
    skull(HIDE, 1.82, 1.0)
    add(slab([(-0.1, 1.64), (0.1, 1.64), (0.135, 1.78), (0.12, 1.95), (-0.12, 1.95), (-0.135, 1.78)], 0.1, (0, -0.14, 0), 0.035), HIDE, "head")
    for s in (-1, 1):
        add(move(lathe([(0.0, 0.066), (0.06, 0.07), (0.075, 0.052)], 12, (0, 0, 0)), turn("X", math.pi / 2), at(s * 0.077, -0.165, 1.865)), BRASS, "head")
        add(move(ball(0.046, 10, 6), grow(1, 0.45, 1), at(s * 0.077, -0.235, 1.865)), amber, "head", True)
        add(move(lathe([(0.0, 0.05), (0.09, 0.055), (0.1, 0.03)], 9, (0, 0, 0)), turn("Y", s * math.pi / 2), at(s * 0.06, -0.225, 1.69)), IRON, "head")
    add(move(lathe([(0.0, 0.075), (0.09, 0.07), (0.13, 0.055)], 10, (0, 0, 0)), turn("X", math.pi / 2 + 0.25), at(0, -0.16, 1.71)), BRASS, "head")


def anchorite():
    wool = (0.47, 0.43, 0.37)
    stone = (0.52, 0.52, 0.54)
    wax = (0.85, 0.78, 0.62)
    flame = (1.0, 0.72, 0.3)
    body(wool, wool, wool, wool, wool, IRON, 1.14, IRON)
    robe(wool, 0.16, 0.42, 51)
    # Slabs of his own cell hang over chest and back.
    for y, tilt in ((-0.3, 0.05), (0.29, -0.05)):
        slate = slab([(-0.22, 0.98), (0.2, 0.96), (0.25, 1.2), (0.23, 1.5), (0.05, 1.54), (-0.2, 1.52), (-0.25, 1.25)], 0.09, (0, y, 0), 0.02)
        add(slate, stone, "chest")
    add(slab(cross_outline(0.2, 0.36, 0.045, 0.24), 0.05, (0, -0.345, 1.08), 0.006), VOID, "chest")
    for s in (-1, 1):
        for i in range(3):
            add(box((0.05, 0.6, 0.05), (s * 0.23, 0, 1.08 + 0.17 * i), 0.012), IRON, "chest")
    # Chains crossed over the hips.
    for s in (-1, 1):
        for i in range(8):
            link = lathe([(-0.016, 0.03), (0.0, 0.043), (0.016, 0.03)], 7, (0, 0, 0))
            k = i / 7
            add(move(link, turn("X", math.pi / 2 if i % 2 else 0.4), at(s * (0.24 - 0.42 * k), -0.255 - 0.05 * math.sin(k * math.pi), 0.96 - 0.3 * math.sin(k * math.pi * 0.5))), IRON, "hips")
    gauntlets(IRON, 1.25)
    # Shoulders of broken stone with candles that have burned down on them.
    for s, bone in both("upperarm"):
        rock = ball(0.23, 9, 6, -0.25)
        for v in rock.verts:
            v.co += Vector((noise.noise(v.co * 6 + Vector((s, 0, 3))), noise.noise(v.co * 6 + Vector((5, s, 0))), noise.noise(v.co * 6 + Vector((0, 9, s))))) * 0.05
        add(move(rock, grow(1.05, 1.0, 0.8), turn("Y", s * 0.3), at(s * 0.34, 0, ARM + 0.05)), stone, bone)
        for x, y, h in ((0.26, -0.05, 0.2), (0.36, -0.08, 0.13), (0.34, 0.06, 0.25), (0.44, 0.0, 0.1)):
            base = ARM + 0.18 - 0.25 * max(0.0, x - 0.3)
            add(lathe([(base, 0.055), (base + 0.03, 0.04), (base + h, 0.034), (base + h + 0.01, 0.02)], 7, (s * x, y, 0)), wax, bone)
            add(move(ball(0.022, 6, 5), grow(1, 1, 2.0), at(s * x, y, base + h + 0.05)), flame, bone, True)
    belt(IRON, BRASS)
    hood(wool, -0.02, 0.0)
    skull(VOID, 1.82, 0.95)
    eyes((1.0, 0.78, 0.4), 1.84, 0.062, -0.165, 1.1)
    # An iron cage locked around the head.
    for i in range(10):
        a = math.tau * (i + 0.5) / 10
        x, y = math.cos(a), math.sin(a)
        add(path([((x * 0.3, y * 0.3, 1.6), 0.017), ((x * 0.31, y * 0.31, 1.95), 0.017), ((x * 0.22, y * 0.22, 2.16), 0.017), ((x * 0.03, y * 0.03, 2.25), 0.017)], 5), IRON, "head")
    for z, r in ((1.6, 0.3), (1.97, 0.31)):
        add(hoop(z, r, 0.028, 0.022), IRON, "head")
    add(lathe([(2.22, 0.06), (2.25, 0.075), (2.3, 0.05), (2.36, 0.012)], 8, (0, 0, 0)), IRON, "head")
    add(box((0.09, 0.05, 0.11), (0, -0.335, 1.6), 0.012), BRASS, "head")


def crier():
    wine = (0.47, 0.18, 0.2)
    dark = (0.25, 0.22, 0.26)
    bronze = (0.62, 0.5, 0.28)
    body(dark, dark, wine, IRON, dark, IRON, 1.02)
    add(lathe([(1.12, 0.23), (1.26, 0.3), (1.4, 0.33), (1.52, 0.29), (1.57, 0.19)], 16, (0, 0, 0), flat=0.73), wine, "chest")
    # A long coat that is open in front, with a row of clasps.
    cloth(wine, 0.98, 0.24, 0.62, lambda k: 0.2 + 0.17 * k, skirt, 0.16, 0.14, 61, 0.75)
    for s in (-1, 1):
        cloth(wine, 0.98, 0.26, 0.24, lambda k: -0.19 - 0.12 * k, skirt, 0.02, 0.14, 62 + s, 0.8)
        move(parts[-1][0], at(s * 0.17, 0, 0))
    for i in range(4):
        add(box((0.17, 0.035, 0.03), (0, -0.235 - 0.006 * i, 1.13 + 0.1 * i), 0.01), bronze, "chest")
    pauldrons(IRON, 1.1, 3, 0, bronze)
    gauntlets(IRON, 1.05)
    greaves(IRON, 1.0)
    belt(HIDE, bronze)
    # Small bells on the belt.
    for x in (-0.21, -0.11, 0.11, 0.21):
        bell = lathe([(0.0, 0.05), (0.015, 0.052), (0.05, 0.033), (0.085, 0.026), (0.1, 0.008)], 9, (0, 0, 0))
        add(move(bell, at(x, -0.235 + 0.05 * (abs(x) > 0.15), 0.79)), bronze, "hips")
    with zone("mark"):
        # Two torn banners on poles behind the shoulders, with skulls on their tips.
        for s in (-1, 1):
            add(path([((s * 0.13, 0.24, 1.0), 0.022), ((s * 0.42, 0.3, 2.35), 0.02)], 6), HIDE, "chest")
            add(move(ball(0.07, 9, 6), grow(0.9, 1, 1.1), at(s * 0.43, 0.3, 2.41)), BONE, "chest")
            flag = slab([(0, 0), (0.0, -0.62), (0.07, -0.5), (0.13, -0.72), (0.2, -0.55), (0.27, -0.66), (0.27, 0)], 0.025, (0, 0, 0), 0.0)
            if s < 0:
                flag = move(flag, grow(-1, 1, 1))
            add(move(flag, turn("Y", s * 0.06), at(s * 0.4, 0.31, 2.28)), wine, "chest")
    # The helm is a cracked bell. A voice glows behind the slits of its mouth.
    add(lathe([(1.55, 0.3), (1.57, 0.305), (1.63, 0.262), (1.76, 0.222), (1.95, 0.205), (2.07, 0.17), (2.14, 0.09), (2.15, 0.03)], 20, (0, 0, 0)), bronze, "head")
    for z, r in ((1.655, 0.262), (1.96, 0.213)):
        add(lathe([(z - 0.018, r - 0.01), (z - 0.012, r + 0.014), (z + 0.012, r + 0.014), (z + 0.018, r - 0.01)], 20, (0, 0, 0)), IRON, "head")
    add(path([((-0.06, 0, 2.13), 0.024), ((-0.05, 0, 2.23), 0.024), ((0.05, 0, 2.23), 0.024), ((0.06, 0, 2.13), 0.024)], 6), IRON, "head")
    mouth = slab([(-0.095, 1.69), (0.095, 1.69), (0.12, 1.75), (0.08, 1.8), (-0.08, 1.8), (-0.12, 1.75)], 0.05, (0, -0.218, 0), 0.0)
    add(mouth, VOID, "head")
    for i in range(5):
        add(box((0.02, 0.02, 0.08), (-0.075 + 0.0375 * i, -0.24, 1.745), 0.0), (1.0, 0.5, 0.2), "head", True)
    crack = slab([(-0.008, 0), (0.01, 0.05), (-0.012, 0.12), (0.014, 0.2), (0.022, 0.2), (0.0, 0.12), (0.022, 0.05), (0.008, 0)], 0.04, (0.11, -0.185, 1.87), 0.0)
    add(crack, VOID, "head")
    eyes((1.0, 0.6, 0.25), 1.885, 0.072, -0.2, 1.2)


# Enemies. Simpler, because up to 220 of them walk at once.


def penitent():
    rust = (0.5, 0.39, 0.35)
    body(IRON, IRON, HIDE, IRON, HIDE, IRON, 1.0)
    add(lathe([(1.12, 0.23), (1.28, 0.31), (1.44, 0.33), (1.55, 0.19)], 12, (0, 0, 0), flat=0.74), rust, "chest")
    pauldrons(rust, 1.0, 2)
    tabard((0.4, 0.33, 0.33), 0.32, 0.38, 3)
    helm = lathe([(1.58, 0.18), (1.7, 0.2), (1.95, 0.19), (2.1, 0.05)], 10, (0, 0, 0))
    add(cut(helm, box((0.27, 0.2, 0.04), (0, -0.2, 1.84), 0.0)), rust, "head")
    add(box((0.28, 0.06, 0.07), (0, -0.1, 1.84), 0.0), VOID, "head")
    eyes((1.0, 0.45, 0.15), 1.84, 0.065, -0.145, 1.1)
    # A tower shield with a cross.
    shield = slab([(-0.26, -0.3), (0, -0.5), (0.26, -0.3), (0.28, 0.42), (-0.28, 0.42)], 0.06, (0, 0, 0), 0.02)
    sign = slab(cross_outline(0.3, 0.62, 0.07, 0.42), 0.06, (0, -0.04, -0.3), 0.01)
    # In the T-pose the back of the hand looks up.
    for bm, c in ((shield, IRON), (sign, BRASS)):
        add(move(bm, turn("X", -math.pi / 2), turn("Z", math.pi / 2), at(0.92, 0, ARM + 0.14)), c, "lowerarm.l")


def cantor():
    grey = (0.44, 0.4, 0.44)
    body(grey, grey, grey, grey, grey, HIDE, 0.9, FLESH)
    robe(grey, 0.14, 0.42, 21)
    cloth((0.5, 0.42, 0.3), 1.5, 0.5, 0.2, lambda k: -0.27 - 0.05 * k, lambda p: [("chest", 1.0)] if p.z > 0.95 else skirt(p), 0.02, 0.1, 5, 1.0)
    hood(grey, 0.16, 0.03)
    skull(VOID, 1.82, 0.95)
    eyes((1.0, 0.5, 0.2), 1.84, 0.055, -0.17, 1.1)


def flagellant():
    sack = (0.62, 0.53, 0.42)
    body(FLESH, FLESH, FLESH, sack, HIDE, HIDE, 0.95)
    robe((0.44, 0.34, 0.3), 0.28, 0.36, 4)
    belt(HIDE, IRON)
    # A sack over the head, tied at the neck.
    bag = lathe([(1.56, 0.17), (1.62, 0.13), (1.72, 0.19), (1.88, 0.2), (2.02, 0.15), (2.1, 0.05)], 12, (0, 0, 0), 0.05, 5)
    add(bag, sack, "head")
    for s in (-1, 1):
        add(move(ball(0.045, 8, 5), grow(1, 0.5, 1), at(s * 0.07, -0.185, 1.86)), VOID, "head")
    eyes((1.0, 0.4, 0.15), 1.86, 0.07, -0.215, 0.7)


def brute():
    body(FLESH, FLESH, FLESH, HIDE, (0.3, 0.26, 0.27), HIDE, 1.25)
    for s in (-1, 1):
        add(move(ball(0.14, 10, 7), grow(1.05, 0.55, 0.75), at(s * 0.125, -0.2, 1.42)), FLESH, "chest")
    apron = lambda p: [("chest", 1.0)] if p.z > 1.0 else skirt(p)
    cloth((0.45, 0.24, 0.21), 1.42, 0.36, 0.44, lambda k: -0.29 - 0.06 * math.sin(k * 3), apron, 0.1, 0.1, 4, 0.8)
    pauldrons(IRON, 1.2, 2, 2, None, 1)
    belt(HIDE, IRON)
    # The hood of an executioner.
    add(lathe([(1.4, 0.34), (1.52, 0.27), (1.62, 0.19), (1.8, 0.205), (1.96, 0.17), (2.2, 0.03)], 14, (0, 0, 0), 0.03, 5, 0.9), (0.27, 0.22, 0.24), "head")
    eyes((1.0, 0.35, 0.12), 1.83, 0.075, -0.18, 1.2)


def plague():
    coat = (0.4, 0.4, 0.36)
    body(coat, coat, coat, HIDE, coat, HIDE, 1.0)
    robe(coat, 0.16, 0.42, 6)
    belt(HIDE, BRASS)
    for x in (-0.19, -0.07, 0.19):
        add(lathe([(0.0, 0.035), (0.09, 0.04), (0.11, 0.018), (0.15, 0.02)], 8, (x, -0.22, 0.78)), (0.5, 1.0, 0.3), "hips", True)
    fur((0.25, 0.25, 0.27), 0.34, 1.5, 17, 9, 0.24)
    cape((0.3, 0.3, 0.3), 0.3, 1.0, 4)
    skull(HIDE, 1.82, 1.02)
    # A long beak, round glasses and a wide hat.
    add(path([((0, -0.12, 1.79), 0.1), ((0, -0.27, 1.78), 0.075), ((0, -0.42, 1.72), 0.045), ((0, -0.54, 1.63), 0.006)], 8), BONE, "head")
    for s in (-1, 1):
        add(move(lathe([(0, 0.052), (0.05, 0.05)], 10, (0, 0, 0)), turn("X", math.pi / 2), turn("Z", s * 0.4), at(s * 0.085, -0.125, 1.87)), BRASS, "head")
        add(move(ball(0.036, 8, 5), at(s * 0.105, -0.175, 1.87)), (0.6, 1.0, 0.3), "head", True)
    hat = lathe([(1.93, 0.42), (1.95, 0.43), (1.97, 0.2), (2.18, 0.165), (2.21, 0.1)], 16, (0, 0, 0))
    for v in hat.verts:
        v.co.z += 0.12 * v.co.x * v.co.x - 0.1 * v.co.y * v.co.y
    add(hat, (0.24, 0.23, 0.24), "head")


# The dead. Bare bones under rags, thin where people are broad.


def skeleton(bone=DEAD, jaw=0.0, ribs=5):
    add(path([((0, 0.03, 0.72), 0.05), ((0, 0.06, 0.95), 0.038), ((0, 0.05, 1.18), 0.038)], 5), bone, "spine")
    add(path([((0, 0.05, 1.12), 0.04), ((0, 0.08, 1.35), 0.04), ((0, 0.02, 1.62), 0.035)], 5), bone, "chest")
    for i in range(ribs):
        z = 1.5 - 0.085 * i
        w = 0.2 + 0.035 * math.sin(i * 0.8) - 0.012 * i
        for s in (-1, 1):
            add(path([((s * 0.02, 0.09, z + 0.03), 0.018), ((s * w, 0.06, z + 0.02), 0.022), ((s * w * 0.95, -0.1, z - 0.03), 0.022), ((s * 0.03, -0.17, z - 0.02), 0.014)], 4), bone, "chest")
    add(box((0.06, 0.035, 0.3), (0, -0.175, 1.36), 0.0), bone, "chest")
    add(lathe([(0.66, 0.07), (0.72, 0.15), (0.82, 0.19), (0.84, 0.14)], 8, (0, 0.01, 0), flat=0.6), bone, "hips")
    for s, b in both("upperarm"):
        add(path([((s * 0.05, -0.08, 1.54), 0.018), ((s * 0.27, 0, 1.53), 0.03)], 4), bone, "chest")
        add(path([((s * 0.24, 0, ARM), 0.065), ((s * 0.33, 0, ARM), 0.035), ((s * 0.52, 0, ARM), 0.03), ((s * 0.6, 0, ARM), 0.05)], 5), bone, b)
    for s, b in both("lowerarm"):
        add(path([((s * 0.59, 0, ARM), 0.048), ((s * 0.68, 0, ARM), 0.038), ((s * 0.88, 0, ARM), 0.026), ((s * 0.94, 0, ARM), 0.04)], 5), bone, b)
    for s, b in both("hand"):
        add(box((0.1, 0.1, 0.07), (s * 1.0, 0, ARM), 0.02), bone, b)
        for y in (-0.04, 0.0, 0.04):
            add(path([((s * 1.04, y, ARM), 0.018), ((s * 1.12, y * 1.4, ARM - 0.02), 0.016), ((s * 1.17, y * 1.4, ARM - 0.08), 0.005)], 4), bone, b)
    for s, b in both("upperleg"):
        add(path([((s * 0.14, 0, 0.8), 0.065), ((s * LEG, 0, 0.72), 0.045), ((s * LEG, 0, 0.5), 0.036), ((s * LEG, 0, 0.42), 0.062)], 5), bone, b)
    for s, b in both("lowerleg"):
        add(path([((s * LEG, -0.01, 0.44), 0.056), ((s * LEG, 0, 0.36), 0.044), ((s * LEG, 0.01, 0.16), 0.028), ((s * LEG, 0.01, 0.08), 0.05)], 5), bone, b)
    for s, b in both("foot"):
        add(move(slab([(-0.07, 0), (0.22, 0), (0.2, 0.03), (0.06, 0.09), (-0.07, 0.09)], 0.11, (0, 0, 0), 0.0), turn("Z", -math.pi / 2), at(s * LEG, 0, 0)), bone, b)


def dead_skull(colour=DEAD, glow=(1.0, 0.45, 0.14), open_jaw=0.03, size=1.0):
    add(move(ball(0.165 * size, 10, 7), grow(0.92, 1.1, 1.0), at(0, 0.02, 1.9)), colour, "head")
    # Brow, cheeks and a long upper jaw.
    add(slab([(-0.055, 1.7), (0.055, 1.7), (0.075, 1.79), (0.135, 1.82), (0.15, 1.93), (-0.15, 1.93), (-0.135, 1.82), (-0.075, 1.79)], 0.17, (0, -0.09, 0), 0.025), colour, "head")
    low = slab([(-0.05, 1.59), (0.05, 1.59), (0.085, 1.65), (0.1, 1.76), (0.07, 1.76), (0.055, 1.67), (-0.055, 1.67), (-0.07, 1.76), (-0.1, 1.76), (-0.085, 1.65)], 0.16, (0, -0.08, -open_jaw), 0.012)
    add(low, colour, "head")
    for i in range(5):
        add(box((0.014, 0.02, 0.045), (-0.04 + 0.02 * i, -0.18, 1.705), 0.0), VOID, "head")
    add(slab([(-0.02, 1.765), (0.02, 1.765), (0, 1.82)], 0.03, (0, -0.172, 0), 0.0), VOID, "head")
    for s in (-1, 1):
        socket = slab([(s * 0.02, 1.835), (s * 0.055, 1.81), (s * 0.115, 1.835), (s * 0.12, 1.9), (s * 0.03, 1.875)], 0.03, (0, -0.172, 0), 0.0)
        add(socket, VOID, "head")
        add(move(ball(0.024, 6, 4), at(s * 0.07, -0.19, 1.855)), glow, "head", True)


def husk():
    skeleton()
    dead_skull()
    cloth((0.42, 0.33, 0.3), 0.86, 0.44, 0.34, lambda k: -0.16 - 0.06 * k, skirt, 0.08, 0.2, 3, 0.9)
    cloth((0.42, 0.33, 0.3), 0.86, 0.5, 0.36, lambda k: 0.15 + 0.06 * k, skirt, 0.08, 0.2, 7, 0.9)


def stalker():
    rag = (0.4, 0.36, 0.42)
    skeleton(DEAD, 0, 4)
    dead_skull()
    hood(rag, 0.1, 0.0)
    cape(rag, 0.6, 0.8, 5)
    cloth(rag, 0.88, 0.42, 0.36, lambda k: -0.17 - 0.06 * k, skirt, 0.08, 0.2, 9, 0.9)


def caller():
    rag = (0.52, 0.24, 0.34)
    skeleton(DEAD, 0, 3)
    dead_skull(DEAD, (0.75, 0.5, 1.0))
    robe(rag, 0.2, 0.36, 3)
    add(lathe([(1.36, 0.3), (1.46, 0.31), (1.56, 0.2), (1.66, 0.19)], 12, (0, 0, 0), 0.06, 5, 0.8), rag, "chest")
    # A crown of small bones.
    for i in range(7):
        a = math.tau * i / 7 - math.pi / 2
        add(move(spike(0.028, 0.24, 4), turn("Y", 0.3), turn("Z", a), at(math.cos(a) * 0.13, math.sin(a) * 0.15 + 0.02, 1.98)), DEAD, "head")


def guard():
    skeleton(DEAD, 0, 3)
    dead_skull()
    add(lathe([(1.14, 0.2), (1.28, 0.27), (1.44, 0.3), (1.54, 0.18)], 10, (0, 0, 0), flat=0.76), RUST, "chest")
    pauldrons(RUST, 1.0, 2)
    tabard((0.45, 0.24, 0.24), 0.4, 0.34, 3, False)
    belt(HIDE, IRON, 0.9)
    helm = ball(0.205, 12, 8, 0.1)
    add(move(helm, grow(0.95, 1.12, 1.1), at(0, 0.01, 1.89)), RUST, "head")
    add(box((0.04, 0.03, 0.17), (0, -0.2, 1.85), 0.0), RUST, "head")
    horn([(0.17, 0.0, 1.96, 0.045), (0.28, -0.02, 2.02, 0.035), (0.31, -0.06, 2.15, 0.004)], DEAD, "head", 5)


def keeper():
    coat = (0.38, 0.34, 0.42)
    skeleton(DEAD, 0, 5)
    dead_skull(DEAD, (1.0, 0.4, 0.12), 0.05)
    pauldrons(IRON, 1.45, 3, 3, RUST)
    gauntlets(IRON, 1.3)
    greaves(IRON, 1.15)
    fur(FUR, 0.31, 1.53, 17, 5, 0.26)
    cape(coat, 0.24, 1.25, 6)
    tabard(coat, 0.24, 0.44, 8)
    belt(HIDE, IRON, 0.9)
    # Chains across the ribs and a lamp at the belt.
    for i in range(11):
        k = i / 10
        add(move(ball(0.036, 6, 4), at(-0.24 + 0.48 * k, -0.235 + 0.05 * abs(k - 0.5), 1.5 - 0.5 * k)), IRON, "chest")
    add(lathe([(0.0, 0.07), (0.03, 0.08), (0.05, 0.05), (0.2, 0.05), (0.22, 0.08), (0.3, 0.01)], 6, (-0.24, -0.23, 0.56)), IRON, "hips")
    add(lathe([(0.05, 0.062), (0.19, 0.062)], 6, (-0.24, -0.23, 0.56)), (1.0, 0.6, 0.2), "hips", True)
    helm = ball(0.215, 14, 9, 0.12)
    add(move(helm, grow(0.95, 1.12, 1.15), at(0, 0.01, 1.89)), IRON, "head")
    add(lathe([(1.91, 0.2), (1.96, 0.225), (2.0, 0.205)], 12, (0, 0.01, 0), flat=1.1), RUST, "head")
    horn([(0.18, 0.0, 1.98, 0.075), (0.36, 0.02, 1.98, 0.067), (0.5, -0.02, 2.1, 0.052), (0.52, -0.1, 2.3, 0.032), (0.44, -0.18, 2.44, 0.004)], DEAD)


def abbot():
    wine = (0.47, 0.22, 0.27)
    gold = BRASS
    skeleton(DEAD, 0, 4)
    dead_skull(DEAD, (1.0, 0.75, 0.3), 0.04)
    robe(wine, 0.12, 0.46, 9)
    add(lathe([(1.1, 0.24), (1.24, 0.31), (1.42, 0.35), (1.54, 0.25), (1.6, 0.2)], 16, (0, 0, 0), 0.05, 6, 0.78), wine, "chest")
    for s in (-1, 1):
        cloth(gold, 1.5, 0.4, 0.12, lambda k: -0.29 - 0.06 * k, lambda p: [("chest", 1.0)] if p.z > 0.98 else skirt(p), 0.01, 0.06, 5 + s, 1.0)
        move(parts[-1][0], at(s * 0.12, 0, 0))
    with zone("armor"):
        for s, bone in both("lowerarm"):
            sleeve = lathe([(0.0, 0.12), (0.18, 0.18), (0.3, 0.23)], 12, (0, 0, 0), 0.06, 5)
            for v in sleeve.verts:
                v.co.x += 0.22 * smooth(0.05, 0.3, v.co.z) * (1 if v.co.x > 0 else 0)
            add(move(sleeve, turn("Y", math.pi / 2), turn("Z", 0 if s > 0 else math.pi), at(s * 0.56, 0, ARM)), wine, bone)
    for s, bone in both("upperarm"):
        add(path([((s * 0.24, 0, ARM), 0.14), ((s * 0.42, 0, ARM), 0.12), ((s * 0.6, 0, ARM), 0.12)]), wine, bone)
    cape(wine, 0.14, 1.2, 4)
    beads(DEAD, 0.33, 1.52, "chest", 16, 0.05, 0.3)
    # A tall split mitre, cracked at the top.
    for y, k in ((-0.11, 1.0), (0.12, 0.9)):
        front = slab([(-0.18, 1.95), (0.18, 1.95), (0.22, 2.2 * k + 0.1), (0.05, 2.62 * k), (0.02, 2.48 * k), (-0.03, 2.58 * k), (-0.22, 2.2 * k + 0.1)], 0.06, (0, y, 0), 0.02)
        add(front, wine, "head")
    add(lathe([(1.92, 0.19), (1.95, 0.2), (2.02, 0.2), (2.03, 0.18)], 12, (0, 0.01, 0)), gold, "head")
    add(slab(cross_outline(0.2, 0.36, 0.045, 0.24), 0.04, (0, -0.15, 2.08), 0.008), gold, "head")


def king():
    violet = (0.4, 0.28, 0.46)
    skeleton(DEAD, 0, 3)
    dead_skull(DEAD, (0.8, 0.55, 1.0), 0.04, 1.05)
    plate(STEEL, BRASS)
    pauldrons(STEEL, 1.4, 3, 2, BRASS)
    gauntlets(STEEL, 1.25)
    greaves(STEEL, 1.15)
    tassets(STEEL)
    tabard(violet, 0.22, 0.42, 5)
    belt(HIDE, BRASS)
    cape(violet, 0.08, 1.35, 8)
    fur((0.8, 0.78, 0.74), 0.31, 1.52, 17, 6, 0.2)
    add(lathe([(1.93, 0.19), (1.97, 0.2), (2.04, 0.21), (2.05, 0.19)], 14, (0, 0.01, 0), flat=1.05), BRASS, "head")
    for i in range(8):
        a = math.tau * i / 8 - math.pi / 2
        add(move(spike(0.05, 0.36 if i % 2 == 0 else 0.22, 4), turn("Y", 0.18), turn("Z", a), at(math.cos(a) * 0.18, math.sin(a) * 0.19 + 0.01, 2.02)), BRASS, "head")
    for s in (-1, 1):
        hair = path([((s * 0.13, 0.06, 1.9), 0.05), ((s * 0.2, 0.05, 1.7), 0.045), ((s * 0.24, 0.0, 1.45), 0.03), ((s * 0.22, -0.06, 1.25), 0.005)], 5)
        add(hair, (0.7, 0.68, 0.7), "head")


# --- weapons -------------------------------------------------------------------
# The grip is at the origin and the blade points up.


def blade(rings, x=0.0, z=0.0, flat=0.22):
    return move(lathe(rings, 4, (0, 0, 0), flat=flat), at(x, 0, z))


def sword():
    add(path([((0, 0, -0.26), 0.03), ((0, 0, 0.14), 0.032)], 7), HIDE, "hand")
    add(move(ball(0.055, 8, 6), at(0, 0, -0.3)), BRASS, "hand")
    add(slab([(-0.25, 0.19), (-0.23, 0.12), (0, 0.15), (0.23, 0.12), (0.25, 0.19), (0.08, 0.21), (-0.08, 0.21)], 0.075, (0, 0, 0), 0.015), IRON, "hand")
    add(blade([(0.18, 0.09), (0.3, 0.075), (1.15, 0.062), (1.45, 0.003)]), STEEL, "hand")
    with zone("trim"):
        add(blade([(0.2, 0.03), (0.95, 0.018), (1.0, 0.002)], flat=0.95), IRON, "hand")


def crescent(s, big=1.0, holes=True):
    out = [(0.03, 0.62), (0.16, 0.66), (0.33, 0.5), (0.42, 0.56), (0.5, 0.78), (0.5, 0.98), (0.42, 1.2), (0.3, 1.32), (0.17, 1.02), (0.03, 1.02)]
    mid = 0.85
    pts = [(s * x * big, mid + (z - mid) * big) for x, z in out]
    return slab(pts if s > 0 else pts[::-1], 0.06, (0, 0, 0), 0.026)


def axe():
    add(path([((0, 0, -0.45), 0.034), ((0, 0, 0.4), 0.032), ((0, 0, 1.16), 0.034)], 7), HIDE, "hand")
    add(move(spike(0.045, 0.16), turn("X", math.pi), at(0, 0, -0.44)), IRON, "hand")
    for s in (-1, 1):
        add(crescent(s), STEEL, "hand")
        with zone("trim"):
            add(slab([(s * 0.02, 0.68), (s * 0.24, 0.74), (s * 0.24, 0.94), (s * 0.02, 0.98)][:: s], 0.1, (0, 0, 0), 0.02), IRON, "hand")
    add(blade([(1.12, 0.05), (1.2, 0.06), (1.44, 0.003)]), IRON, "hand")


def hatchet():
    add(path([((0, 0, -0.3), 0.03), ((0, 0, 0.86), 0.03)], 7), HIDE, "hand")
    add(move(crescent(1, 0.85), at(0, 0, -0.18)), IRON, "hand")
    add(move(spike(0.05, 0.22, 4), turn("Y", -math.pi / 2), at(-0.02, 0, 0.67)), IRON, "hand")


def knife():
    add(path([((0, 0, -0.2), 0.028), ((0, 0, 0.1), 0.03)], 6), HIDE, "hand")
    add(box((0.2, 0.06, 0.05), (0, 0, 0.13), 0.012), IRON, "hand")
    add(slab([(-0.05, 0.14), (0.05, 0.14), (0.07, 0.4), (0.03, 0.44), (0.07, 0.6), (0.02, 0.92), (-0.05, 0.6)], 0.035, (0, 0, 0), 0.014), STEEL, "hand")


def staff():
    glow = (1.0, 0.5, 0.15)
    add(path([((0, 0, -0.9), 0.02), ((0.015, 0, -0.4), 0.034), ((-0.015, 0, 0.3), 0.036), ((0, 0, 0.78), 0.044)], 7), HIDE, "hand")
    with zone("trim"):
        add(lathe([(0.72, 0.05), (0.78, 0.085), (0.84, 0.06)], 9, (0, 0, 0)), IRON, "hand")
        add(lathe([(0.42, 0.04), (0.45, 0.056), (0.55, 0.056), (0.58, 0.04)], 9, (0, 0, 0)), IRON, "hand")
    # Iron claws around a coal.
    for i in range(5):
        a = math.tau * i / 5
        c, s = math.cos(a), math.sin(a)
        add(path([((c * 0.05, s * 0.05, 0.8), 0.026), ((c * 0.17, s * 0.17, 0.92), 0.026), ((c * 0.19, s * 0.19, 1.07), 0.021), ((c * 0.1, s * 0.1, 1.25), 0.004)], 5), IRON, "hand")
    coal = ball(0.115, 8, 6)
    dice = random.Random(2)
    for v in coal.verts:
        v.co *= dice.uniform(0.86, 1.12)
    add(move(coal, at(0, 0, 1.0)), glow, "hand", True)


def crossbow():
    # Laid along the arm: forward is -Y, as the model it replaces.
    add(slab([(-0.28, -0.1), (-0.1, -0.13), (0.1, -0.05), (0.9, -0.03), (0.92, 0.05), (-0.05, 0.06), (-0.28, 0.02)], 0.085, (0, 0, 0), 0.02), HIDE, "hand")
    move(parts[-1][0], turn("Z", -math.pi / 2))
    with zone("trim"):
        add(box((0.035, 0.86, 0.03), (0, -0.45, 0.065), 0.0), STEEL, "hand")
    for s in (-1, 1):
        add(path([((s * 0.02, -0.86, 0.03), 0.045), ((s * 0.25, -0.88, 0.03), 0.04), ((s * 0.45, -0.78, 0.03), 0.032), ((s * 0.6, -0.6, 0.03), 0.02), ((s * 0.64, -0.62, 0.03), 0.006)], 6), IRON, "hand")
        add(path([((s * 0.6, -0.61, 0.045), 0.009), ((0, -0.2, 0.06), 0.009)], 4), BONE, "hand")
        add(move(spike(0.035, 0.16, 4), turn("X", math.pi / 2), at(s * 0.07, -0.92, 0.03)), IRON, "hand")
    add(path([((0, -0.18, 0.095), 0.016), ((0, -0.96, 0.095), 0.016), ((0, -0.98, 0.095), 0.035), ((0, -1.12, 0.095), 0.003)], 5), BONE, "hand")


# --- writing -------------------------------------------------------------------


def finish(name, fine=0.15, most=700):
    corners, normals, colours, bones, weights, index = [], [], [], [], [], []
    names = list(BONES)
    cuts = []  # [zone, first corner, corners, first index, indices]
    parts.sort(key=lambda p: ZONES.index(p[4]) if p[4] in ZONES else 99)
    for bm, *_ in parts:
        bmesh.ops.triangulate(bm, faces=bm.faces)
        for _ in range(2):
            long = [e for e in bm.edges if e.calc_length() > fine]
            if not long or len(bm.faces) > most:
                break
            bmesh.ops.subdivide_edges(bm, edges=long, cuts=1)
            bmesh.ops.triangulate(bm, faces=bm.faces)
    whole = bmesh.new()
    for bm, *_ in parts:
        mesh = bpy.data.meshes.new("tmp")
        bm.to_mesh(mesh)
        whole.from_mesh(mesh)
        bpy.data.meshes.remove(mesh)
    shape = BVHTree.FromBMesh(whole)
    dice = random.Random(name)
    ways = []
    for _ in range(24):
        z = dice.uniform(0.08, 1.0)
        a = dice.uniform(0, math.tau)
        ways.append(Vector((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)))
    for bm, colour, bone, glow, where in parts:
        if where == "ghost":
            # A mannequin that only casts shade on what is worn over it.
            bm.free()
            continue
        if not cuts or cuts[-1][0] != where:
            cuts.append([where, len(corners) // 3, 0, len(index), 0])
        bm.normal_update()
        bm.verts.index_update()
        edge = {}
        for v in bm.verts:
            # Worn edges are lighter, creases darker.
            near = [(e.other_vert(v).co - v.co).normalized().dot(v.normal) for e in v.link_edges if e.calc_length() > 1e-6]
            edge[v.index] = -sum(near) / max(1, len(near))
        mesh = bpy.data.meshes.new("part")
        bm.to_mesh(mesh)
        mesh.set_sharp_from_angle(angle=math.radians(42))
        known = {}
        for tri in mesh.polygons:
            for l in tri.loop_indices:
                v = mesh.loops[l].vertex_index
                n = mesh.corner_normals[l].vector
                key = (v, round(n.x, 2), round(n.y, 2), round(n.z, 2))
                if key not in known:
                    p = mesh.vertices[v].co
                    known[key] = len(corners) // 3
                    if glow:
                        c = list(colour) + [0.0]
                    else:
                        side = Vector((0, 0, 1)).rotation_difference(n)
                        free = sum(shape.ray_cast(p + n * 0.012, side @ w, 0.45)[0] is None for w in ways) / len(ways)
                        light = 0.66 + 0.86 * free
                        light *= 1.0 + max(-0.2, min(0.42, (edge[v] - 0.22) * 1.1))
                        light *= 1.0 + 0.13 * noise.noise(p * 5.0) + 0.09 * noise.noise(p * 17.0)
                        c = [max(0.0, min(1.0, a * light)) for a in colour] + [1.0]
                    pull = [(bone, 1.0)] if isinstance(bone, str) else [w for w in bone(p) if w[1] > 0.01]
                    total = sum(w for _, w in pull)
                    for i in range(4):
                        b, w = pull[i] if i < len(pull) else (pull[0][0], 0.0)
                        if b not in names:
                            names.append(b)
                        bones.append(names.index(b))
                        weights.append(round(w / total, 3))
                    corners.extend((round(p.x, 4), round(p.z, 4), round(-p.y, 4)))
                    normals.extend((round(n.x, 3), round(n.z, 3), round(-n.y, 3)))
                    colours.extend(round(x, 3) for x in c)
                index.append(known[key])
            index[-1], index[-2] = index[-2], index[-1]
        bpy.data.meshes.remove(mesh)
        bm.free()
        cuts[-1][2] = len(corners) // 3 - cuts[-1][1]
        cuts[-1][4] = len(index) - cuts[-1][3]
    whole.free()
    count = len(index) // 3
    print("FIGURE %-16s %5d triangles, %5d corners, %d parts" % (name, count, len(corners) // 3, len(parts)))
    if count < 40 or count > 22000:
        raise SystemExit("FIGURE FAILED: %s has %d triangles" % (name, count))
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump({"v": corners, "n": normals, "c": colours, "b": bones, "w": weights, "names": names, "cuts": cuts, "i": index}, f, separators=(",", ":"))
    parts.clear()


ALL = {
    0.15: (reaver, dancer, monk, sniper, sage, oath, binder, witch, crow, alchemist, anchorite, crier, plague, keeper, abbot, king),
    0.3: (penitent, cantor, flagellant, brute, husk, stalker, caller, guard),
    0.2: (sword, axe, hatchet, knife, staff, crossbow),
}

if __name__ == "__main__":
    # A second and third argument build only every n-th shape, so several of these can run side by side.
    OUT = sys.argv[1]
    first, step = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (0, 1)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shapes = [(fine, make) for fine, group in ALL.items() for make in group]
    for fine, make in shapes[first::step]:
        make()
        finish(("weapon_" if fine == 0.2 else "figure_") + make.__name__, fine)
    print("FIGURES DONE")
