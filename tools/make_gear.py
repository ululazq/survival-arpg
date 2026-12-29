"""Builds what heroes wear and the weapons of the unique items, with the same tools as the heroes themselves.

Usage: python tools/make_gear.py <folder> [first step]
Writes gear_<shape>.json and weapon_<shape>.json. The parts of the zone "trim" take the colour of an item's rarity in the game.
A piece is fitted on a mannequin as broad as the broadest hero. The mannequin only casts shade and is not written.
"""
import math
import os
import sys

import bpy  # first, because it brings mathutils
from mathutils import Vector

import make_figures as mf
from make_figures import (ARM, BONE, BRASS, HIDE, IRON, KNEE, LEG, RUST, STEEL, VOID, add, at, ball, blade, both, box, cloth, cut,
                          gauntlets, greaves, grow, hood, hoop, horn, lathe, move, path, pauldrons, plate, robe, skirt, skull, slab, smooth, spike,
                          tassets, turn, zone)

TRIM = (0.7, 0.7, 0.7)
LINEN = (0.68, 0.63, 0.53)
DARK = (0.24, 0.22, 0.25)
CLOTH = (0.36, 0.36, 0.44)
WAX = (0.85, 0.78, 0.62)


def ghost(without=""):
    """What a piece replaces is left out, or it would lie in its shade."""
    with zone("ghost"):
        mf.body(IRON, IRON, IRON, IRON, IRON, IRON, 1.1, trunk=without != "trunk")
        if without != "head":
            skull(IRON, 1.82, 1.0)


def trim(bm, bones, glow=False, colour=TRIM):
    with zone("trim"):
        return add(bm, colour, bones, glow)


def ring(z, r, high=0.02, thick=0.014, sides=16, flat=1.0, where=(0, 0, 0)):
    return lathe([(z - high, r - 0.02), (z - high * 0.7, r + thick), (z + high * 0.7, r + thick), (z + high, r - 0.02)], sides, where, flat=flat)


def face(size=1.0):
    """Darkness with two eyes that burn in the colour of the item."""
    skull(VOID, 1.82, 0.95)
    with zone("trim"):
        mf.eyes(TRIM, 1.84, 0.062, -0.165, 1.15 * size)


def embers():
    """The fire in a dead skull takes the colour of the item."""
    for part in mf.parts:
        if part[3] and part[4] == "helmet":
            part[1], part[4] = TRIM, "trim"


def link(r):
    """One link of a chain, lying flat."""
    return hoop(0.0, r * 0.6, r * 0.4, r * 0.24, 7)


def trunk(chest, belly, legs, bulk=1.08):
    """Takes the place of the hero's own trunk."""
    add(lathe([(0.68, 0.13), (0.74, 0.2), (0.86, 0.225), (0.97, 0.2)], 14, (0, 0, 0), flat=0.78), legs, "hips")
    add(lathe([(0.9, 0.195), (1.02, 0.19 * bulk), (1.14, 0.205 * bulk), (1.24, 0.22 * bulk)], 14, (0, 0, 0), flat=0.76), belly, "spine")
    add(lathe([(1.12, 0.2 * bulk), (1.24, 0.275 * bulk), (1.38, 0.32 * bulk), (1.5, 0.29 * bulk), (1.57, 0.17), (1.6, 0.1)], 16, (0, 0, 0), flat=0.7), chest, "chest")
    add(lathe([(1.54, 0.105), (1.7, 0.09)], 10, (0, 0, 0)), belly, "chest")


# --- helmets -------------------------------------------------------------------


def ironhood():
    ghost("head")
    face()
    tail = lathe([(1.5, 0.29), (1.56, 0.25), (1.68, 0.212), (1.86, 0.2)], 18, (0, 0, 0), 0.03, 9)
    add(cut(tail, box((0.24, 0.3, 0.4), (0, -0.26, 1.77), 0.0)), IRON, "head")
    add(move(ball(0.21, 18, 11, 0.0), grow(0.96, 1.05, 1.12), at(0, 0.005, 1.87)), STEEL, "head")
    trim(ring(1.885, 0.21, 0.034, 0.012, 18, 1.06), "head")
    trim(slab([(-0.02, 1.7), (0.02, 1.7), (0.032, 1.9), (-0.032, 1.9)], 0.05, (0, -0.215, 0), 0.01), "head")
    trim(slab([(-0.018, 1.92), (0.018, 1.92), (0.022, 2.1), (0, 2.18), (-0.022, 2.1)], 0.3, (0, 0.0, 0), 0.01), "head")
    for s in (-1, 1):
        cheek = slab([(-0.05, 0.0), (0.05, 0.0), (0.075, 0.17), (-0.075, 0.17)], 0.035, (0, 0, 0), 0.012)
        add(move(cheek, turn("Z", s * 0.95), at(s * 0.165, -0.115, 1.7)), STEEL, "head")


def bonemask():
    ghost("head")
    hood(DARK, 0.04, 0.0, False)
    face()
    mask = slab([(-0.045, 1.6), (0.045, 1.6), (0.085, 1.69), (0.12, 1.77), (0.13, 1.9), (0.08, 1.97), (-0.08, 1.97), (-0.13, 1.9), (-0.12, 1.77), (-0.085, 1.69)], 0.1, (0, -0.16, 0), 0.03)
    add(mask, BONE, "head")
    for s in (-1, 1):
        add(slab([(s * 0.02, 1.815), (s * 0.06, 1.79), (s * 0.108, 1.82), (s * 0.108, 1.885), (s * 0.03, 1.86)], 0.03, (0, -0.205, 0), 0.0), VOID, "head")
        trim(move(ball(0.022, 8, 5), at(s * 0.066, -0.225, 1.838)), "head", True)
    add(slab([(-0.018, 1.735), (0.018, 1.735), (0, 1.79)], 0.03, (0, -0.205, 0), 0.0), VOID, "head")
    for i in range(6):
        add(box((0.007, 0.03, 0.07), (-0.045 + 0.018 * i, -0.205, 1.665), 0.0), VOID, "head")
    trim(slab([(0, 1.89), (0.018, 1.925), (0, 1.965), (-0.018, 1.925)], 0.03, (0, -0.21, 0), 0.0), "head", True)
    horn([(0.1, -0.12, 1.95, 0.03), (0.16, -0.12, 2.06, 0.022), (0.17, -0.18, 2.17, 0.003)], BONE)


def cowl():
    ghost("head")
    hood(CLOTH, 0.16, 0.05, False)
    face(1.1)
    add(lathe([(1.5, 0.3), (1.56, 0.27), (1.63, 0.19), (1.68, 0.15)], 18, (0, 0, 0), 0.05, 6, 0.86), CLOTH, "head")
    trim(ring(1.52, 0.3, 0.016, 0.012, 18, 0.86), "head")
    # A thin chain with a small sign hangs over the brow.
    for i in range(9):
        a = math.pi * (1.14 + 0.72 * i / 8)
        trim(move(ball(0.014, 6, 4), at(math.cos(a) * 0.215, math.sin(a) * 0.3, 1.965 - 0.045 * math.sin(math.pi * i / 8))), "head")
    trim(slab([(0, 1.83), (0.025, 1.875), (0, 1.92), (-0.025, 1.875)], 0.025, (0, -0.31, 0), 0.0), "head", True)


def crown():
    ghost("head")
    mf.dead_skull(BONE, (1.0, 0.45, 0.14), 0.02, 1.0)
    embers()
    add(lathe([(1.52, 0.23), (1.6, 0.19), (1.74, 0.17), (1.8, 0.155)], 14, (0, 0.03, 0), 0.04, 6), DARK, "head")
    trim(lathe([(1.93, 0.176), (1.935, 0.2), (2.0, 0.206), (2.01, 0.18)], 18, (0, 0.01, 0)), "head")
    for i in range(9):
        a = math.tau * i / 9 - math.pi / 2
        tall = 0.27 if i % 2 == 0 else 0.17
        trim(move(slab([(-0.036, 0), (0.036, 0), (0.026, tall * 0.55), (0, tall), (-0.026, tall * 0.55)], 0.026, (0, 0, 0), 0.006), turn("X", -0.12), turn("Z", a + math.pi / 2), at(math.cos(a) * 0.19, math.sin(a) * 0.19 + 0.01, 1.98)), "head")
    for i in range(4):
        a = math.tau * i / 9 * 2 - math.pi / 2
        trim(move(ball(0.022, 8, 5), at(math.cos(a) * 0.212, math.sin(a) * 0.212 + 0.01, 1.972)), "head", True)


def antlers():
    ghost("head")
    face()
    hood((0.33, 0.29, 0.22), -0.02, 0.0, False)
    snout = lathe([(0.0, 0.05), (0.05, 0.058), (0.17, 0.075), (0.26, 0.13), (0.36, 0.125), (0.42, 0.05)], 10, (0, 0, 0), flat=0.75)
    add(move(snout, turn("X", -0.3), at(0, -0.225, 1.57)), BONE, "head")
    for s in (-1, 1):
        add(move(ball(0.042, 8, 6), at(s * 0.078, -0.2, 1.86)), VOID, "head")
        trim(move(ball(0.022, 7, 5), at(s * 0.082, -0.236, 1.86)), "head", True)
    horn([(0.08, -0.05, 1.97, 0.042), (0.24, 0.02, 2.1, 0.037), (0.42, 0.04, 2.2, 0.031), (0.52, 0.0, 2.38, 0.022), (0.48, -0.06, 2.58, 0.004)], BONE)
    horn([(0.25, 0.02, 2.1, 0.028), (0.27, -0.06, 2.26, 0.021), (0.24, -0.1, 2.4, 0.003)], BONE, "head", 6)
    horn([(0.42, 0.04, 2.2, 0.027), (0.56, 0.06, 2.22, 0.018), (0.66, 0.04, 2.32, 0.003)], BONE, "head", 6)
    for s in (-1, 1):
        for x, y, z in ((0.17, -0.02, 2.045), (0.33, 0.03, 2.15)):
            trim(move(ball(0.046, 8, 5), at(s * x, y, z)), "head")


def beak():
    ghost("head")
    hood((0.27, 0.24, 0.23), 0.0, 0.0, False)
    skull(HIDE, 1.82, 1.0)
    add(move(ball(0.15, 12, 8), grow(0.95, 0.7, 1.1), at(0, -0.11, 1.84)), HIDE, "head")
    add(path([((0, -0.17, 1.81), 0.095), ((0, -0.32, 1.78), 0.07), ((0, -0.47, 1.71), 0.042), ((0, -0.58, 1.6), 0.005)], 9), HIDE, "head")
    for y, r in ((-0.22, 0.092), (-0.36, 0.067)):
        trim(move(lathe([(-0.012, r), (-0.01, r + 0.012), (0.01, r + 0.012), (0.012, r)], 10, (0, 0, 0)), turn("X", math.pi / 2 + 0.2), at(0, y, 1.8 + (y + 0.22) * 0.25)), "head")
    for s in (-1, 1):
        trim(move(lathe([(0.0, 0.056), (0.05, 0.06), (0.06, 0.042)], 12, (0, 0, 0)), turn("X", math.pi / 2), turn("Z", s * 0.35), at(s * 0.078, -0.165, 1.885)), "head")
        trim(move(ball(0.04, 9, 6), grow(1, 0.5, 1), at(s * 0.096, -0.22, 1.885)), "head", True)
    # The wide hat of a doctor.
    add(lathe([(1.99, 0.17), (1.98, 0.33), (1.985, 0.345), (2.01, 0.33), (2.02, 0.19), (2.16, 0.175), (2.18, 0.15), (2.185, 0.02)], 20, (0, 0.02, 0)), DARK, "head")
    trim(ring(2.045, 0.19, 0.022, 0.006, 18, 1.0, (0, 0.02, 0)), "head")


def sack():
    ghost("head")
    cone = lathe([(1.46, 0.32), (1.54, 0.27), (1.64, 0.17), (1.72, 0.198), (1.86, 0.208), (2.0, 0.165), (2.18, 0.1), (2.38, 0.05), (2.52, 0.008)], 16, (0, 0, 0), 0.03, 5)
    for v in cone.verts:
        v.co.y += 0.2 * smooth(2.0, 2.52, v.co.z)
    add(cone, (0.3, 0.13, 0.13), "head")
    for s in (-1, 1):
        add(slab([(s * 0.03, 1.835), (s * 0.075, 1.81), (s * 0.115, 1.85), (s * 0.07, 1.885)], 0.05, (0, -0.19, 0), 0.0), VOID, "head")
        trim(move(ball(0.02, 7, 5), at(s * 0.072, -0.215, 1.848)), "head", True)
    # The rope around the neck.
    for i in range(20):
        a = math.tau * i / 20
        trim(move(ball(0.032, 6, 5), grow(1, 1, 0.8), at(math.cos(a) * 0.185, math.sin(a) * 0.185, 1.64 + 0.008 * (i % 2))), "head")
    trim(path([((0.05, -0.19, 1.62), 0.024), ((0.07, -0.24, 1.52), 0.024), ((0.06, -0.3, 1.38), 0.026), ((0.06, -0.31, 1.33), 0.012)], 6), "head")


def veil():
    ghost("head")
    face()
    add(move(ball(0.2, 16, 10, -0.2), grow(0.97, 1.06, 1.1), at(0, 0.02, 1.86)), DARK, "head")
    cloth((0.4, 0.38, 0.45), 2.0, 1.2, 0.62, lambda k: 0.2 + 0.1 * k, "head", 0.24, 0.2, 5, 0.62)
    low = slab([(-0.12, 1.79), (0.12, 1.79), (0.13, 1.66), (0.07, 1.48), (0.0, 1.55), (-0.06, 1.45), (-0.13, 1.66)], 0.05, (0, -0.165, 0), 0.02)
    add(low, (0.4, 0.38, 0.45), "head")
    trim(ring(1.95, 0.205, 0.018, 0.014, 18, 1.04), "head")
    for i in range(7):
        a = math.pi * (1.12 + 0.76 * i / 6)
        trim(move(spike(0.022, 0.09 + 0.02 * (3 - abs(i - 3)), 4), at(math.cos(a) * 0.212, math.sin(a) * 0.222, 1.955)), "head")
    trim(move(ball(0.026, 8, 6), grow(1, 0.6, 1.4), at(0, -0.232, 1.955)), "head", True)


def blindfold():
    ghost("head")
    hood(DARK, 0.06, 0.02, False)
    skull((0.5, 0.42, 0.38), 1.82, 1.0)
    # Two turns of cloth over the eyes, and what ran down below them.
    for z, lean in ((1.865, 0.1), (1.835, -0.07)):
        add(move(lathe([(-0.034, 0.15), (-0.03, 0.18), (0.03, 0.18), (0.034, 0.15)], 16, (0, 0, 0)), turn("Y", lean), at(0, -0.005, z)), (0.86, 0.8, 0.66), "head")
    for s in (-1, 1):
        trim(slab([(s * 0.05, 1.82), (s * 0.085, 1.82), (s * 0.075, 1.7), (s * 0.066, 1.66), (s * 0.058, 1.72)], 0.02, (0, -0.186, 0), 0.0), "head", True)
    trim(slab(mf.cross_outline(0.07, 0.1, 0.02, 0.065), 0.02, (0, -0.19, 1.805), 0.0), "head")
    add(slab([(-0.05, 1.7), (0.05, 1.7), (0.045, 1.712), (-0.045, 1.712)], 0.02, (0, -0.158, 0), 0.0), VOID, "head")


def scholar():
    ghost("head")
    mf.dead_skull(BONE, (1.0, 0.45, 0.14), 0.05, 1.12)
    embers()
    add(lathe([(1.5, 0.3), (1.58, 0.25), (1.7, 0.185), (1.82, 0.17)], 16, (0, 0.03, 0), 0.05, 6), CLOTH, "head")
    # Candles burn on it, and wax runs down.
    for x, y, h in ((0.0, 0.0, 0.2), (-0.085, 0.04, 0.12), (0.08, 0.06, 0.15), (0.03, -0.08, 0.08)):
        add(lathe([(2.02, 0.055), (2.06, 0.036), (2.06 + h, 0.03), (2.07 + h, 0.015)], 8, (x, y, 0)), WAX, "head")
        trim(move(ball(0.021, 6, 5), grow(1, 1, 2.1), at(x, y, 2.115 + h)), "head", True)
    for x, z in ((-0.06, 1.97), (0.05, 1.95), (0.1, 1.98)):
        add(path([((x, -0.15, 2.05), 0.018), ((x * 1.1, -0.19, z), 0.016), ((x * 1.1, -0.195, z - 0.06), 0.004)], 5), WAX, "head")


def goggles():
    ghost("head")
    hood((0.25, 0.27, 0.38), 0.08, 0.0, False)
    face()
    add(slab([(-0.1, 1.62), (0.1, 1.62), (0.13, 1.72), (0.12, 1.8), (-0.12, 1.8), (-0.13, 1.72)], 0.08, (0, -0.14, 0), 0.03), DARK, "head")
    # One large lens and two smaller ones on a brass band.
    trim(ring(1.87, 0.185, 0.026, 0.008, 18, 1.05), "head")
    for x, z, r, y in ((0.075, 1.86, 0.082, -0.19), (-0.07, 1.85, 0.05, -0.18), (0.165, 1.95, 0.036, -0.12)):
        trim(move(lathe([(0.0, r), (0.06, r + 0.006), (0.078, r - 0.018)], 14, (0, 0, 0)), turn("X", math.pi / 2), at(x, y, z)), "head")
        trim(move(ball(r - 0.014, 10, 6), grow(1, 0.35, 1), at(x, y - 0.066, z)), "head", True)


# --- armor ---------------------------------------------------------------------


def mail():
    ghost("trunk")
    trunk(IRON, IRON, DARK)
    add(lathe([(1.1, 0.24), (1.26, 0.325), (1.42, 0.365), (1.53, 0.31), (1.6, 0.17)], 18, (0, 0, 0), flat=0.74), RUST, "chest")
    # Rows of rings in the mail.
    for i in range(5):
        r = (0.27, 0.31, 0.343, 0.36, 0.345)[i]
        add(ring(1.16 + 0.08 * i, r, 0.012, 0.012, 22, 0.75), IRON, "chest")
    robe((0.36, 0.3, 0.32), 0.52, 0.31, 7)
    pauldrons(IRON, 1.12, 3)
    for s, bone in both("upperarm"):
        trim(move(ring(0.0, 0.142, 0.02, 0.01, 12), turn("Y", math.pi / 2), at(s * 0.5, 0, ARM)), bone)
    trim(ring(1.555, 0.21, 0.022, 0.03, 16, 0.85), "chest")
    trim(slab(mf.cross_outline(0.17, 0.24, 0.045, 0.16), 0.05, (0, -0.285, 1.27), 0.008), "chest")


def shroud():
    ghost("trunk")
    trunk(LINEN, LINEN, LINEN)
    robe(LINEN, 0.17, 0.42, 12)
    cloth((0.55, 0.5, 0.42), 0.95, 0.24, 0.3, lambda k: -0.24 - 0.17 * k, skirt, 0.03, 0.22, 15, 0.8)
    add(lathe([(1.1, 0.23), (1.26, 0.3), (1.4, 0.345), (1.53, 0.3), (1.6, 0.17)], 18, (0, 0, 0), 0.02, 7, 0.75), LINEN, "chest")
    # Bands wound around the chest.
    for i, lean in enumerate((0.3, -0.25, 0.2, -0.32)):
        band = ring(0.0, 0.3 + 0.022 * i, 0.03, 0.022, 20, 0.77)
        add(move(band, turn("Y", lean), at(0, 0, 1.17 + 0.085 * i)), (0.78, 0.73, 0.62), "chest")
    with zone("armor"):
        for s, bone in both("lowerarm"):
            sleeve = lathe([(0.0, 0.12), (0.18, 0.17), (0.3, 0.22)], 12, (0, 0, 0), 0.06, 5)
            for v in sleeve.verts:
                v.co.x += 0.2 * smooth(0.05, 0.3, v.co.z) * (1 if v.co.x > 0 else 0)
            add(move(sleeve, turn("Y", math.pi / 2), turn("Z", 0 if s > 0 else math.pi), at(s * 0.56, 0, ARM)), LINEN, bone)
        for s, bone in both("upperarm"):
            add(move(lathe([(0.0, 0.135), (0.15, 0.142), (0.32, 0.128)], 12, (0, 0, 0), 0.04, 5), turn("Y", s * math.pi / 2), at(s * 0.27, 0, ARM)), LINEN, bone)
    add(lathe([(1.42, 0.39), (1.46, 0.4), (1.55, 0.3), (1.63, 0.18)], 18, (0, 0, 0), 0.06, 6, 0.78), (0.55, 0.5, 0.42), "chest")
    trim(ring(1.44, 0.4, 0.014, 0.01, 22, 0.78), "chest")
    trim(slab(mf.cross_outline(0.13, 0.2, 0.034, 0.13), 0.04, (0, -0.31, 1.22), 0.006), "chest")


def coat():
    leather = (0.36, 0.27, 0.22)
    ghost("trunk")
    trunk(leather, DARK, DARK)
    add(lathe([(1.1, 0.235), (1.26, 0.31), (1.4, 0.35), (1.52, 0.31), (1.6, 0.17)], 18, (0, 0, 0), flat=0.74), leather, "chest")
    cloth(leather, 0.98, 0.26, 0.66, lambda k: 0.2 + 0.17 * k, skirt, 0.17, 0.12, 71, 0.75)
    for s in (-1, 1):
        cloth(leather, 0.98, 0.28, 0.25, lambda k: -0.2 - 0.12 * k, skirt, 0.02, 0.12, 72 + s, 0.8)
        move(mf.parts[-1][0], at(s * 0.18, 0, 0))
        # A broad collar and straps.
        flap = slab([(-0.07, 0), (0.05, 0.02), (0.09, 0.2), (-0.03, 0.26)], 0.04, (0, 0, 0), 0.012)
        if s < 0:
            flap = move(flap, grow(-1, 1, 1))
        add(move(flap, at(s * 0.13, -0.245, 1.33)), (0.28, 0.2, 0.17), "chest")
    pauldrons(leather, 1.02, 3, 0, (0.28, 0.2, 0.17))
    add(lathe([(1.53, 0.23), (1.6, 0.2), (1.69, 0.215)], 14, (0, 0.02, 0)), (0.28, 0.2, 0.17), "chest")
    for i in range(4):
        trim(box((0.15, 0.03, 0.028), (0, -0.25 - 0.006 * i, 1.13 + 0.09 * i), 0.008), "chest")
    for s, bone in both("upperarm"):
        trim(move(ring(0.0, 0.14, 0.014, 0.01, 12), turn("Y", math.pi / 2), at(s * 0.52, 0, ARM)), bone)


def fullplate():
    ghost("trunk")
    trunk(IRON, IRON, IRON)
    plate(STEEL)
    for part in mf.parts[-6:]:
        # Fits over the broadest chest.
        if part[2] == "chest":
            move(part[0], grow(1.08, 1.1, 1))
    pauldrons(STEEL, 1.3, 3)
    tassets(STEEL, 3)
    cloth(DARK, 0.93, 0.3, 0.32, lambda k: -0.19 - 0.1 * k, skirt, 0.03, 0.12, 5, 0.85)
    trim(slab([(-0.03, 1.14), (0.03, 1.14), (0.055, 1.42), (0, 1.53), (-0.055, 1.42)], 0.07, (0, -0.285, 0), 0.02), "chest")
    trim(move(ball(0.055, 12, 7), grow(1, 0.6, 1.15), at(0, -0.315, 1.375)), "chest", True)
    trim(ring(1.6, 0.18, 0.02, 0.025, 14), "chest")
    for s, bone in both("upperarm"):
        trim(move(ring(0.0, 0.262, 0.014, 0.008, 16), grow(1, 1, 1), turn("Y", s * 0.35), at(s * 0.325, 0, ARM + 0.03)), bone)


def briar():
    ghost("trunk")
    mail_dark = (0.27, 0.27, 0.31)
    trunk(mail_dark, mail_dark, DARK)
    add(lathe([(1.1, 0.24), (1.26, 0.32), (1.42, 0.36), (1.53, 0.31), (1.6, 0.17)], 18, (0, 0, 0), flat=0.74), mail_dark, "chest")
    pauldrons(IRON, 1.1, 2)
    tassets(IRON, 2)
    # A vine of iron winds around the chest, with thorns that point away.
    points = []
    for i in range(27):
        a = math.tau * i / 12.0
        z = 1.1 + 0.42 * i / 26
        r = 0.25 + 0.13 * math.sin(math.pi * min(1.0, (z - 1.0) / 0.75))
        points.append(((math.cos(a) * r, math.sin(a) * r * 0.78, z), 0.019))
    trim(path(points, 6), "chest")
    for i in range(1, 26, 2):
        (x, y, z), _ = points[i]
        a = math.atan2(y, x)
        trim(move(spike(0.02, 0.13, 5), turn("Y", math.pi / 2 - 0.3), turn("Z", a), at(x, y, z)), "chest")
    for s, bone in both("upperarm"):
        for i in range(5):
            lean = s * (0.05 + 0.33 * i)
            add(move(spike(0.034, 0.27 - 0.03 * i, 6), at(0, 0, 0.17), turn("X", (i % 2 - 0.5) * 0.7), turn("Y", lean), at(s * 0.32, 0, ARM + 0.04)), IRON, bone)


def ribs():
    ghost("trunk")
    dark = (0.26, 0.23, 0.29)
    trunk(dark, dark, dark)
    robe(dark, 0.46, 0.33, 9)
    for i in range(5):
        for s in (-1, 1):
            z = 1.47 - 0.072 * i
            r = 1.12 - 0.05 * i
            add(path([((s * 0.02, -0.29 * r, z), 0.026), ((s * 0.17 * r, -0.27 * r, z + 0.02), 0.028), ((s * 0.33 * r, -0.1, z + 0.01), 0.026), ((s * 0.33 * r, 0.1, z), 0.022), ((s * 0.1, 0.27 * r, z - 0.01), 0.016)], 7), BONE, "chest")
    add(box((0.065, 0.05, 0.4), (0, -0.315, 1.33), 0.016), BONE, "chest")
    # The spine stands out at the back.
    for i in range(8):
        add(move(spike(0.045, 0.2 - 0.012 * abs(i - 5), 5), turn("X", -math.pi / 2 - 0.35), at(0, 0.24, 1.0 + 0.078 * i)), BONE, "chest" if i > 2 else "spine")
    for s, bone in both("upperarm"):
        add(move(ball(0.17, 12, 8), grow(0.95, 1.12, 0.92), at(s * 0.34, -0.01, ARM + 0.08)), BONE, bone)
        add(box((0.17, 0.09, 0.09), (s * 0.34, -0.13, ARM), 0.02), BONE, bone)
        for e in (-1, 1):
            add(move(ball(0.044, 7, 5), at(s * 0.34 + e * 0.064, -0.15, ARM + 0.085)), VOID, bone)
            trim(move(ball(0.02, 6, 4), at(s * 0.34 + e * 0.064, -0.185, ARM + 0.085)), bone, True)
    trim(move(ball(0.05, 10, 7), grow(1, 0.6, 1), at(0, -0.34, 1.4)), "chest", True)


def apron():
    ghost("trunk")
    leather = (0.44, 0.32, 0.24)
    shirt = (0.33, 0.31, 0.3)
    trunk(shirt, shirt, DARK)
    robe(shirt, 0.42, 0.33, 33)
    cloth(leather, 0.98, 0.28, 0.46, lambda k: -0.235 - 0.13 * k, skirt, 0.06, 0.07, 34, 0.82)
    add(slab([(-0.18, 1.0), (0.18, 1.0), (0.2, 1.3), (0.13, 1.5), (-0.13, 1.5), (-0.2, 1.3)], 0.08, (0, -0.265, 0), 0.02), leather, "chest")
    for s in (-1, 1):
        strap = slab([(-0.035, 0), (0.035, 0), (0.035, 0.2), (-0.035, 0.2)], 0.05, (0, 0, 0), 0.01)
        add(move(strap, turn("Y", s * 0.3), at(s * 0.11, -0.235, 1.42)), HIDE, "chest")
        trim(box((0.07, 0.03, 0.06), (s * 0.115, -0.31, 1.45), 0.012), "chest")
    pauldrons(HIDE, 1.1, 2, 0, IRON)
    trim(slab([(-0.1, 0.0), (0.1, 0.0), (0.1, 0.13), (-0.1, 0.13)], 0.03, (0, -0.31, 1.1), 0.01), "chest")
    for i in range(3):
        add(path([((-0.06 + 0.06 * i, -0.335, 1.06), 0.013), ((-0.06 + 0.06 * i, -0.335, 1.3), 0.012)], 5), STEEL, "chest")


# --- gloves --------------------------------------------------------------------


def ironhands():
    ghost()
    gauntlets(STEEL, 1.22)
    for s, bone in both("lowerarm"):
        for x in (0.645, 0.88):
            r = 0.165 if x < 0.7 else 0.108
            trim(move(ring(0.0, r, 0.018, 0.01, 12), turn("Y", math.pi / 2), at(s * x, 0, ARM)), bone)
    for s, bone in both("hand"):
        for y in (-0.05, 0.0, 0.05):
            trim(move(ball(0.022, 7, 5), at(s * 1.09, y, ARM + 0.09)), bone)


def bandages():
    ghost()
    for s, bone in both("lowerarm"):
        for i in range(6):
            r = 0.118 - 0.007 * i
            add(move(ring(0.0, r, 0.034, 0.016, 11), turn("X", 0.22 if i % 2 else -0.2), turn("Y", math.pi / 2), at(s * (0.62 + 0.056 * i), 0, ARM)), LINEN, bone)
    for s, bone in both("hand"):
        add(box((0.1, 0.155, 0.17), (s * 1.0, -0.005, ARM - 0.012), 0.035), LINEN, bone)
        trim(move(ring(0.0, 0.074, 0.016, 0.012, 11), turn("Y", math.pi / 2), at(s * 0.93, 0, ARM)), bone)
        cloth(LINEN, ARM - 0.05, ARM - 0.22, 0.07, 0.03, bone, 0.0, 0.1, 6, 0.8)
        move(mf.parts[-1][0], at(s * 0.95, 0, 0))


def silk():
    ghost()
    for s, bone in both("lowerarm"):
        cuff = lathe([(0.0, 0.15), (0.05, 0.128), (0.2, 0.1), (0.31, 0.082)], 12, (0, 0, 0), 0.05, 5)
        add(move(cuff, turn("Y", s * math.pi / 2), at(s * 0.62, 0, ARM)), (0.42, 0.33, 0.46), bone)
        trim(move(ring(0.0, 0.142, 0.012, 0.012, 14), turn("Y", math.pi / 2), at(s * 0.635, 0, ARM)), bone)
    for s, bone in both("hand"):
        add(box((0.165, 0.142, 0.162), (s * 1.02, -0.005, ARM - 0.014), 0.04), (0.42, 0.33, 0.46), bone)
        trim(slab([(0, -0.035), (0.03, 0), (0, 0.035), (-0.03, 0)], 0.02, (0, 0, 0), 0.0), bone, True)
        move(mf.parts[-1][0], turn("X", math.pi / 2), at(s * 1.02, 0, ARM + 0.07))


def claws():
    ghost()
    gauntlets((0.3, 0.28, 0.32), 1.18)
    for s, bone in both("hand"):
        for y in (-0.062, 0.0, 0.062):
            trim(path([((s * 1.06, y, ARM + 0.03), 0.03), ((s * 1.18, y * 1.1, ARM + 0.045), 0.023), ((s * 1.31, y * 1.2, ARM - 0.05), 0.003)], 6), bone)
    for s, bone in both("lowerarm"):
        for i in range(3):
            add(move(spike(0.028, 0.15 - 0.02 * i, 5), turn("Y", -s * 0.5), at(s * (0.68 + 0.07 * i), 0, ARM + 0.1 - 0.012 * i)), BONE, bone)


def shackles():
    ghost()
    for s, bone in both("lowerarm"):
        add(move(lathe([(-0.09, 0.105), (-0.085, 0.135), (0.085, 0.13), (0.09, 0.1)], 12, (0, 0, 0)), turn("Y", math.pi / 2), at(s * 0.82, 0, ARM)), IRON, bone)
        for x in (0.755, 0.885):
            trim(move(ring(0.0, 0.132, 0.014, 0.012, 12), turn("Y", math.pi / 2), at(s * x, 0, ARM)), bone)
        # A few links are left of the chain.
        for i in range(4 if s > 0 else 6):
            loop = link(0.05)
            add(move(loop, turn("X", math.pi / 2), turn("Z", math.pi / 2 if i % 2 else 0.0), at(s * (0.82 + 0.05 * i), 0.015, ARM - 0.15 - 0.055 * i)), IRON, bone)
    for s, bone in both("hand"):
        add(box((0.165, 0.142, 0.1), (s * 1.02, -0.005, ARM + 0.03), 0.03), DARK, bone)


# --- belts ---------------------------------------------------------------------


def strap(colour, z=0.95):
    add(lathe([(z - 0.055, 0.245), (z - 0.045, 0.262), (z + 0.045, 0.262), (z + 0.055, 0.245)], 18, (0, 0, 0), flat=0.82), colour, "hips")


def buckle(z=0.95):
    trim(box((0.15, 0.05, 0.13), (0, -0.222, z), 0.022), "hips")
    add(box((0.08, 0.05, 0.065), (0, -0.234, z), 0.012), VOID, "hips")


def chainbelt():
    ghost()
    strap(HIDE)
    for i in range(18):
        a = math.tau * i / 18
        loop = link(0.045)
        add(move(loop, turn("X", math.pi / 2 if i % 2 else 0.5), turn("Z", a + math.pi / 2), at(math.cos(a) * 0.275, math.sin(a) * 0.228, 0.95 - 0.03 * (i % 2))), STEEL, "hips")
    buckle()
    for i in range(4):
        loop = link(0.038)
        add(move(loop, turn("X", math.pi / 2), turn("Z", math.pi / 2 if i % 2 else 0), at(0.17, -0.225, 0.86 - 0.06 * i)), STEEL, "hips")


def rope():
    ghost()
    for k in range(2):
        for i in range(26):
            a = math.tau * i / 26
            add(move(ball(0.036, 6, 5), grow(1.2, 1, 0.9), turn("Z", a + math.pi / 2), at(math.cos(a) * 0.26, math.sin(a) * 0.215, 0.985 - 0.062 * k + 0.008 * (i % 2))), (0.58, 0.48, 0.33), "hips")
    trim(move(ball(0.07, 9, 7), grow(1.1, 0.8, 1), at(0.06, -0.24, 0.95)), "hips")
    for x, low in ((0.03, 0.5), (0.1, 0.58)):
        add(path([((x, -0.25, 0.93), 0.026), ((x + 0.01, -0.28, 0.75), 0.026), ((x + 0.01, -0.3, low), 0.028)], 6), (0.58, 0.48, 0.33), skirt)
        trim(move(ball(0.04, 7, 5), at(x + 0.01, -0.3, low)), skirt)


def vials():
    ghost()
    strap(HIDE)
    buckle()
    for i, x in enumerate((-0.235, -0.165, -0.1, 0.1, 0.165, 0.235)):
        y = -0.255 + 0.45 * max(0.0, abs(x) - 0.1)
        trim(lathe([(0.77, 0.02), (0.78, 0.034), (0.88, 0.034), (0.91, 0.016)], 8, (x, y, 0)), "hips", True)
        add(box((0.034, 0.034, 0.03), (x, y, 0.92), 0.0), HIDE, "hips")
        add(ring(0.855, 0.036, 0.012, 0.006, 8, 1.0, (x, y, 0)), HIDE, "hips")


def lantern():
    ghost()
    strap(IRON)
    buckle()
    x, y = 0.25, -0.17
    add(path([((x, y, 0.95), 0.012), ((x + 0.03, y - 0.05, 0.93), 0.012), ((x + 0.03, y - 0.05, 0.88), 0.01)], 5), IRON, "hips")
    x, y = x + 0.03, y - 0.05
    trim(lathe([(0.68, 0.04), (0.7, 0.052), (0.8, 0.052), (0.82, 0.03)], 8, (x, y, 0)), "hips", True)
    for z, r in ((0.665, 0.072), (0.83, 0.07)):
        add(lathe([(z - 0.014, r - 0.02), (z - 0.01, r), (z + 0.01, r), (z + 0.03, r - 0.035)], 8, (x, y, 0)), IRON, "hips")
    for i in range(4):
        a = math.tau * (i + 0.5) / 4
        add(path([((x + math.cos(a) * 0.063, y + math.sin(a) * 0.063, 0.67), 0.008), ((x + math.cos(a) * 0.063, y + math.sin(a) * 0.063, 0.83), 0.008)], 4), IRON, "hips")
    add(box((0.11, 0.09, 0.12), (-0.2, -0.17, 0.85), 0.02), HIDE, "hips")


def satchel():
    ghost()
    strap(HIDE)
    buckle()
    bag = ball(0.15, 12, 9)
    for v in bag.verts:
        v.co.z *= 1.0 if v.co.z < 0 else 0.75
    add(move(bag, grow(1.0, 0.7, 1.1), at(-0.27, 0.08, 0.8)), (0.47, 0.38, 0.27), "hips")
    trim(move(ring(0.0, 0.085, 0.016, 0.018, 10), at(-0.27, 0.08, 0.9)), "hips")
    for x in (-0.17, 0.12, 0.22):
        add(box((0.1, 0.09, 0.13), (x, -0.215 + 0.25 * max(0.0, abs(x) - 0.12), 0.86), 0.02), HIDE, "hips")
        trim(box((0.03, 0.02, 0.03), (x, -0.265 + 0.25 * max(0.0, abs(x) - 0.12), 0.85), 0.006), "hips")


# --- shoes ---------------------------------------------------------------------


def boot(colour, sole, high=0.44, wide=1.0):
    for s, bone in both("lowerleg"):
        add(path([((s * LEG, 0, high), 0.128 * wide), ((s * LEG, 0.02, 0.33), 0.126 * wide), ((s * LEG, 0.015, 0.2), 0.098 * wide), ((s * LEG, 0.01, 0.09), 0.098 * wide)], 11), colour, bone)
    for s, bone in both("foot"):
        shoe = slab([(-0.12, 0.0), (0.27, 0.0), (0.27, 0.06), (0.13, 0.125), (0.04, 0.19), (-0.12, 0.19)], 0.185 * wide, (0, 0, 0), 0.032)
        add(move(shoe, turn("Z", -math.pi / 2), at(s * LEG, 0, 0.0)), sole, bone)


def ironshoes():
    ghost()
    boot(IRON, STEEL)
    greaves(STEEL, 1.12)
    for s, bone in both("lowerleg"):
        trim(slab([(-0.014, 0.14), (0.014, 0.14), (0.022, 0.42), (0, 0.55), (-0.022, 0.42)], 0.05, (s * LEG, -0.12, 0), 0.008), bone)
    for s, bone in both("upperleg"):
        trim(move(ball(0.05, 9, 6), grow(1, 0.6, 1), at(s * LEG, -0.145, KNEE + 0.02)), bone)


def boots():
    leather = (0.34, 0.24, 0.19)
    ghost()
    boot(leather, (0.24, 0.17, 0.14), 0.46)
    for s, bone in both("lowerleg"):
        add(lathe([(0.4, 0.135), (0.41, 0.152), (0.5, 0.162), (0.5, 0.135)], 12, (s * LEG, 0, 0), 0.02, 5), (0.44, 0.32, 0.24), bone)
        for z in (0.16, 0.27):
            trim(ring(z, 0.108 + (0.012 if z > 0.2 else 0), 0.014, 0.012, 11, 1.0, (s * LEG, 0.016, 0)), bone)


def slippers():
    ghost()
    for s, bone in both("lowerleg"):
        for i in range(5):
            add(move(ring(0.0, 0.092 + 0.009 * i, 0.034, 0.016, 11), turn("Y", 0.2 if i % 2 else -0.18), at(s * LEG, 0.014, 0.13 + 0.058 * i)), (0.32, 0.34, 0.42), bone)
        trim(ring(0.4, 0.13, 0.014, 0.012, 11, 1.0, (s * LEG, 0, 0)), bone)
    for s, bone in both("foot"):
        shoe = slab([(-0.11, 0.0), (0.24, 0.0), (0.3, 0.07), (0.25, 0.07), (0.1, 0.11), (0.03, 0.17), (-0.11, 0.17)], 0.17, (0, 0, 0), 0.03)
        add(move(shoe, turn("Z", -math.pi / 2), at(s * LEG, 0, 0.0)), (0.32, 0.34, 0.42), bone)


def furboots():
    ghost()
    boot((0.4, 0.34, 0.3), (0.28, 0.22, 0.2), 0.42, 1.05)
    dice = mf.random.Random(4)
    for s, bone in both("lowerleg"):
        for row in range(2):
            for i in range(11):
                a = math.tau * (i + 0.5 * row) / 11
                tuft = spike(0.05, 0.17 * dice.uniform(0.8, 1.25), 4)
                add(move(tuft, turn("Y", 2.35 + dice.uniform(-0.2, 0.2)), turn("Z", a), at(s * LEG + math.cos(a) * 0.115, math.sin(a) * 0.115, 0.47 - 0.07 * row)), (0.72, 0.72, 0.76), bone)
        for z in (0.17, 0.27):
            trim(ring(z, 0.118, 0.014, 0.012, 11, 1.0, (s * LEG, 0.016, 0)), bone)
    for s, bone in both("foot"):
        for x in (-0.05, 0.0, 0.05):
            trim(move(spike(0.018, 0.09, 4), turn("X", math.pi / 2), at(s * LEG + x, -0.25, 0.035)), bone)


def anchors():
    ghost()
    boot(IRON, IRON, 0.36, 1.04)
    for s, bone in both("lowerleg"):
        trim(lathe([(0.21, 0.11), (0.215, 0.142), (0.285, 0.142), (0.29, 0.11)], 12, (s * LEG, 0.016, 0)), bone)
        for i in range(4):
            loop = link(0.046)
            add(move(loop, turn("X", math.pi / 2), turn("Z", math.pi / 2 if i % 2 else 0.0), at(s * (LEG + 0.15), 0.02, 0.22 - 0.052 * i)), STEEL, bone)
    for s, bone in both("foot"):
        add(move(ball(0.085, 11, 8), at(s * (LEG + 0.18), 0.06, 0.085)), IRON, bone)


# --- necklaces -----------------------------------------------------------------


def _on_chest(i, n, r=0.27, low=0.24):
    """Points of a chain that hangs from the neck over the chest."""
    a = math.tau * i / n - math.pi / 2
    down = max(0.0, -math.sin(a))
    return Vector((math.cos(a) * r, math.sin(a) * r * (0.86 + 0.34 * down), 1.585 - low * down * down)), a


def silverchain():
    ghost()
    for i in range(26):
        p, a = _on_chest(i, 26)
        add(move(ball(0.026, 6, 5), at(*p)), STEEL, "chest")
    p, _ = _on_chest(0, 26)
    trim(slab([(0, -0.09), (0.05, -0.02), (0.028, 0.05), (-0.028, 0.05), (-0.05, -0.02)], 0.04, (p.x, p.y - 0.02, p.z - 0.05), 0.01), "chest", True)


def teeth():
    ghost()
    for i in range(26):
        p, a = _on_chest(i, 26, 0.275, 0.2)
        add(move(ball(0.022, 6, 4), at(*p)), HIDE, "chest")
        if math.sin(a) < 0.1:
            big = 0.1 + 0.05 * max(0.0, -math.sin(a))
            make = trim if i in (0, 1, 25) else lambda bm, b: add(bm, BONE, b)
            make(move(spike(0.024, big, 5), turn("X", math.pi - 0.15), at(p.x, p.y - 0.012, p.z)), "chest")


def candles():
    ghost()
    for i in range(24):
        p, a = _on_chest(i, 24, 0.27, 0.22)
        add(move(ball(0.024, 6, 4), at(*p)), BRASS, "chest")
        if i in (0, 2, 22, 4, 20):
            h = 0.09 if i else 0.13
            add(lathe([(p.z, 0.03), (p.z + 0.02, 0.024), (p.z + h, 0.022), (p.z + h + 0.01, 0.01)], 7, (p.x, p.y - 0.035, 0)), WAX, "chest")
            trim(move(ball(0.015, 6, 4), grow(1, 1, 2.0), at(p.x, p.y - 0.035, p.z + h + 0.035)), "chest", True)


def amulet():
    ghost()
    for i in range(20):
        p, a = _on_chest(i, 20, 0.275, 0.18)
        loop = link(0.035)
        add(move(loop, turn("X", math.pi / 2 if i % 2 else 0.3), turn("Z", a), at(*p)), IRON, "chest")
    p, _ = _on_chest(0, 20, 0.275, 0.18)
    add(move(lathe([(0.0, 0.075), (0.03, 0.092), (0.05, 0.072)], 14, (0, 0, 0)), turn("X", math.pi / 2), at(p.x, p.y + 0.01, p.z - 0.09)), IRON, "chest")
    trim(move(ball(0.06, 12, 8), grow(1.15, 0.5, 0.8), at(p.x, p.y - 0.045, p.z - 0.09)), "chest", True)
    add(slab([(0, -0.035), (0.012, 0), (0, 0.035), (-0.012, 0)], 0.02, (p.x, p.y - 0.078, p.z - 0.09), 0.0), VOID, "chest")


# --- weapons of unique items ---------------------------------------------------
# The grip is at the origin and the blade points up, as in make_figures.py.


def grip(low=-0.26, high=0.14):
    add(path([((0, 0, low), 0.03), ((0, 0, high), 0.032)], 7), HIDE, "hand")
    trim(move(ball(0.055, 8, 6), at(0, 0, low - 0.04)), "hand")


def twin():
    grip()
    trim(slab([(-0.24, 0.24), (-0.2, 0.12), (0, 0.16), (0.2, 0.12), (0.24, 0.24), (0.1, 0.21), (-0.1, 0.21)], 0.08, (0, 0, 0), 0.015), "hand")
    for s in (-1, 1):
        add(move(blade([(0.18, 0.055), (0.35, 0.05), (1.15, 0.042), (1.42, 0.003)]), turn("Y", s * 0.05), at(s * 0.075, 0, 0)), STEEL, "hand")
        trim(move(blade([(0.22, 0.018), (0.95, 0.012), (1.0, 0.002)], flat=0.95), turn("Y", s * 0.05), at(s * 0.075, 0, 0)), "hand", True)


def branded():
    grip()
    add(slab([(-0.2, 0.2), (-0.16, 0.12), (0.16, 0.12), (0.2, 0.2)], 0.09, (0, 0, 0), 0.02), IRON, "hand")
    add(slab([(-0.085, 0.2), (0.085, 0.2), (0.1, 1.05), (0.12, 1.3), (0.0, 1.46), (-0.12, 1.3), (-0.1, 1.05)], 0.05, (0, 0, 0), 0.02), IRON, "hand")
    # Signs that still glow from the forge.
    for i in range(5):
        z = 0.36 + 0.18 * i
        trim(slab([(-0.035, z), (0.0, z - 0.05), (0.035, z), (0.0, z + 0.05)] if i % 2 else [(-0.04, z - 0.02), (0.04, z - 0.02), (0.04, z + 0.02), (-0.04, z + 0.02)], 0.062, (0, 0, 0), 0.0), "hand", True)


def rapier():
    grip()
    cup = ball(0.12, 14, 8, 0.1)
    trim(move(cup, turn("X", math.pi), at(0, 0, 0.24)), "hand")
    trim(path([((-0.2, 0, 0.17), 0.016), ((0.2, 0, 0.17), 0.016)], 6), "hand")
    trim(path([((0.05, 0, 0.17), 0.012), ((0.12, 0, 0.02), 0.012), ((0.07, 0, -0.18), 0.012), ((0, 0, -0.26), 0.012)], 6), "hand")
    add(blade([(0.18, 0.034), (0.5, 0.028), (1.35, 0.018), (1.68, 0.002)], flat=0.5), (0.66, 0.42, 0.44), "hand")


def sickle():
    grip(-0.32, 0.22)
    trim(ring(0.24, 0.045, 0.04, 0.014, 9), "hand")
    outer, inner = [], []
    for i in range(11):
        a = math.radians(200 - 20.5 * i)
        outer.append((0.3 + math.cos(a) * 0.36, 0.62 + math.sin(a) * 0.42))
        inner.append((0.3 + math.cos(a) * (0.36 - 0.1 * math.sin(math.pi * min(1.0, (10 - i) / 12.0))), 0.6 + math.sin(a) * (0.42 - 0.11 * math.sin(math.pi * min(1.0, (10 - i) / 12.0)))))
    for i in range(10):
        quad = [outer[i], outer[i + 1], inner[i + 1], inner[i]]
        add(slab(quad, 0.036, (0, 0, 0), 0.0), STEEL, "hand")
    add(path([((0, 0, 0.2), 0.036), ((-0.02, 0, 0.36), 0.034), ((-0.035, 0, 0.5), 0.03)], 7), IRON, "hand")


def scythe():
    add(path([((0.03, 0, -0.75), 0.03), ((-0.03, 0, -0.2), 0.034), ((0.02, 0, 0.5), 0.034), ((0, 0, 1.2), 0.036)], 7), HIDE, "hand")
    trim(ring(1.15, 0.05, 0.07, 0.014, 9), "hand")
    # The blade is a waning moon.
    for i in range(12):
        def edge(k):
            a = math.radians(96 - 9.0 * k)
            wide = 0.17 * math.sin(math.pi * min(1.0, (13 - k) / 15.0)) + 0.004
            return (-0.05 + math.cos(a) * 0.86, 0.42 + math.sin(a) * 0.86), (-0.05 + math.cos(a) * (0.86 - wide), 0.42 + math.sin(a) * (0.86 - wide))
        (a, b), (c, d) = edge(i), edge(i + 1)
        add(slab([a, c, d, b], 0.04, (0, 0, 0), 0.0), STEEL, "hand")
        if i % 2:
            trim(move(ball(0.018, 6, 4), grow(1, 1.6, 1), at((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2)), "hand", True)


def femur():
    add(path([((0, 0, -0.45), 0.05), ((0, 0, -0.3), 0.038), ((0.01, 0, 0.3), 0.046), ((0, 0, 0.85), 0.066), ((0, 0, 1.05), 0.1)], 9), BONE, "hand")
    for s in (-1, 1):
        add(move(ball(0.15, 12, 9), grow(1, 0.85, 1.05), at(s * 0.115, 0, 1.16)), BONE, "hand")
        add(move(ball(0.065, 9, 6), at(s * 0.045, 0, -0.48)), BONE, "hand")
    for z in (-0.12, 0.0, 0.12):
        add(ring(z, 0.046, 0.045, 0.012, 9), HIDE, "hand")
    for z in (0.62, 0.8):
        trim(ring(z, 0.066, 0.022, 0.016, 10), "hand")
    for i in range(6):
        a = math.tau * i / 6
        trim(move(spike(0.03, 0.15, 5), turn("Y", math.pi / 2), turn("Z", a), at(math.cos(a) * (0.2 if i % 3 == 0 else 0.11), math.sin(a) * 0.1, 1.14)), "hand")


def maul():
    add(path([((0, 0, -0.5), 0.034), ((0, 0, 0.9), 0.034)], 8), HIDE, "hand")
    add(box((0.62, 0.27, 0.3), (0, 0, 1.02), 0.05), IRON, "hand")
    for s in (-1, 1):
        trim(box((0.07, 0.32, 0.35), (s * 0.27, 0, 1.02), 0.03), "hand")
    trim(ring(0.84, 0.05, 0.035, 0.016, 9), "hand")
    # A chain is wound around the head.
    for i in range(12):
        a = math.tau * i / 12
        loop = link(0.045)
        add(move(loop, turn("X", math.pi / 2 if i % 2 else 0.4), turn("X", a), at(-0.05 + 0.1 * (i % 2), math.cos(a) * 0.165, 1.02 + math.sin(a) * 0.18)), STEEL, "hand")


def toll():
    add(path([((0, 0, -0.5), 0.034), ((0, 0, 0.74), 0.034)], 8), HIDE, "hand")
    bronze = (0.62, 0.5, 0.28)
    bell = lathe([(0.0, 0.265), (0.03, 0.27), (0.1, 0.205), (0.28, 0.155), (0.42, 0.13), (0.49, 0.07), (0.5, 0.02)], 18, (0, 0, 0))
    add(move(bell, at(0, 0, 0.72)), bronze, "hand")
    for z, r in ((0.79, 0.222), (1.1, 0.142)):
        trim(ring(z, r, 0.018, 0.014, 18), "hand")
    trim(move(ball(0.07, 9, 6), at(0, 0, 0.7)), "hand", True)
    trim(path([((-0.05, 0, 1.2), 0.02), ((-0.045, 0, 1.3), 0.02), ((0.045, 0, 1.3), 0.02), ((0.05, 0, 1.2), 0.02)], 6), "hand")


def knuckles():
    # Worn over the fist that swings.
    trim(box((0.24, 0.1, 0.11), (0, -0.02, 0.05), 0.03), "hand")
    for x in (-0.085, 0.0, 0.085):
        trim(move(spike(0.036, 0.16, 6), at(x, -0.02, 0.09)), "hand")
    add(ring(-0.02, 0.09, 0.04, 0.02, 10), HIDE, "hand")


def _stock(colour):
    add(slab([(-0.28, -0.1), (-0.1, -0.13), (0.1, -0.05), (0.95, -0.03), (0.97, 0.05), (-0.05, 0.06), (-0.28, 0.02)], 0.085, (0, 0, 0), 0.02), colour, "hand")
    move(mf.parts[-1][0], turn("Z", -math.pi / 2))
    trim(box((0.035, 0.9, 0.03), (0, -0.47, 0.065), 0.0), "hand")
    add(path([((0, -0.18, 0.095), 0.016), ((0, -1.0, 0.095), 0.016), ((0, -1.02, 0.095), 0.035), ((0, -1.18, 0.095), 0.003)], 5), BONE, "hand")


def goodbye():
    _stock((0.26, 0.22, 0.24))
    for s in (-1, 1):
        add(path([((s * 0.02, -0.92, 0.03), 0.052), ((s * 0.3, -0.98, 0.03), 0.045), ((s * 0.6, -0.86, 0.03), 0.034), ((s * 0.82, -0.6, 0.03), 0.02), ((s * 0.88, -0.63, 0.03), 0.005)], 7), BONE, "hand")
        add(path([((s * 0.82, -0.61, 0.045), 0.009), ((0, -0.2, 0.06), 0.009)], 4), LINEN, "hand")
        trim(move(ball(0.05, 8, 6), at(s * 0.3, -0.98, 0.03)), "hand", True)
        # Three bolts lie side by side.
        add(path([((s * 0.045, -0.25, 0.09), 0.012), ((s * 0.045, -0.98, 0.09), 0.012), ((s * 0.045, -1.0, 0.09), 0.028), ((s * 0.045, -1.12, 0.09), 0.003)], 5), BONE, "hand")


def quill():
    _stock((0.2, 0.21, 0.27))
    for s in (-1, 1):
        for i in range(5):
            long = 0.6 - 0.07 * i
            feather = slab([(-0.035, 0), (0.035, 0), (0.06, long * 0.6), (0, long), (-0.06, long * 0.6)], 0.02, (0, 0, 0), 0.005)
            add(move(feather, turn("X", math.pi / 2), turn("Z", s * (1.15 + 0.16 * i)), at(s * 0.03, -0.85 + 0.05 * i, 0.03 - 0.012 * i)), (0.2, 0.21, 0.27) if i % 2 else (0.3, 0.34, 0.46), "hand")
        add(path([((s * 0.52, -0.62, 0.045), 0.009), ((0, -0.2, 0.06), 0.009)], 4), BONE, "hand")
    trim(move(ball(0.055, 9, 6), at(0, -0.9, 0.03)), "hand", True)


def bough():
    add(path([((0.02, 0, -0.9), 0.022), ((-0.03, 0.02, -0.4), 0.036), ((0.03, -0.01, 0.2), 0.038), ((-0.01, 0, 0.8), 0.05), ((0.03, 0, 1.05), 0.04)], 7), (0.22, 0.18, 0.18), "hand")
    for i, (x, y, z, tx, ty, tz) in enumerate(((0.0, 0, 0.7, 0.26, 0.05, 1.02), (0.0, 0, 0.85, -0.24, -0.04, 1.2), (0.03, 0, 1.0, 0.2, -0.05, 1.38), (0.02, 0, 1.0, -0.06, 0.08, 1.45))):
        mid = ((x + tx) / 2 + 0.03, (y + ty) / 2, (z + tz) / 2 - 0.03)
        add(path([((x, y, z), 0.034), (mid, 0.026), ((tx, ty, tz), 0.006)], 6), (0.22, 0.18, 0.18), "hand")
        trim(move(ball(0.034 + 0.01 * (i % 2), 7, 5), at(tx, ty, tz)), "hand", True)
        trim(move(ball(0.024, 6, 4), at(*mid)), "hand", True)
    for z in (0.1, 0.35, 0.6):
        trim(slab([(-0.008, z), (0.01, z + 0.04), (0.0, z + 0.13), (-0.012, z + 0.06)], 0.09, (0, 0, 0), 0.0), "hand", True)


def candelabra():
    add(path([((0, 0, -0.85), 0.03), ((0, 0, 0.8), 0.03)], 8), IRON, "hand")
    for z in (-0.6, -0.2, 0.25, 0.6):
        trim(ring(z, 0.034, 0.03, 0.016, 9), "hand")
    for s in (-1, 1):
        add(path([((0, 0, 0.72), 0.026), ((s * 0.16, 0, 0.74), 0.024), ((s * 0.26, 0, 0.86), 0.024), ((s * 0.26, 0, 0.98), 0.022)], 7), IRON, "hand")
    for x, z in ((0, 0.86), (-0.26, 0.98), (0.26, 0.98)):
        trim(lathe([(z - 0.02, 0.03), (z, 0.075), (z + 0.02, 0.08), (z + 0.03, 0.05)], 10, (x, 0, 0)), "hand")
        add(lathe([(z + 0.02, 0.042), (z + 0.05, 0.034), (z + 0.26, 0.032), (z + 0.27, 0.015)], 8, (x, 0, 0)), WAX, "hand")
        trim(move(ball(0.03, 7, 6), grow(1, 1, 2.2), at(x, 0, z + 0.34)), "hand", True)


def rod():
    add(path([((0, 0, -0.85), 0.024), ((0, 0, 0.9), 0.034)], 9), (0.3, 0.22, 0.2), "hand")
    for z in (-0.5, 0.3, 0.7):
        trim(ring(z, 0.034, 0.04, 0.012, 10), "hand")
    # A small skull bites on the end of the rod.
    add(move(ball(0.12, 11, 8), grow(0.95, 1.08, 1), at(0, 0, 1.08)), BONE, "hand")
    add(box((0.12, 0.1, 0.09), (0, -0.06, 0.98), 0.02), BONE, "hand")
    for s in (-1, 1):
        add(move(ball(0.034, 7, 5), at(s * 0.045, -0.105, 1.09)), VOID, "hand")
        trim(move(ball(0.018, 6, 4), at(s * 0.045, -0.135, 1.09)), "hand", True)
    for i in range(6):
        a = math.tau * i / 6
        trim(move(spike(0.018, 0.13, 5), turn("Y", 0.25), turn("Z", a), at(math.cos(a) * 0.075, math.sin(a) * 0.08, 1.15)), "hand")


WORN = (ironhood, bonemask, cowl, crown, antlers, beak, sack, veil, blindfold, scholar, goggles, mail, shroud, coat, fullplate, briar, ribs, apron,
        ironhands, bandages, silk, claws, shackles, chainbelt, rope, vials, lantern, satchel, ironshoes, boots, slippers, furboots, anchors,
        silverchain, teeth, candles, amulet)
HELD = (twin, branded, rapier, sickle, scythe, femur, maul, toll, knuckles, goodbye, quill, bough, candelabra, rod)

if __name__ == "__main__":
    mf.OUT = sys.argv[1]
    first, step = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) > 3 else (0, 1)
    os.makedirs(mf.OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    shapes = [("gear_", make) for make in WORN] + [("weapon_", make) for make in HELD]
    for kind, make in shapes[first::step]:
        make()
        mf.finish(kind + make.__name__, 0.17, 420)
    print("GEAR DONE")
