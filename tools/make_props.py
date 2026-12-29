"""Builds the gothic props of all maps with Blender as a Python module (pip install bpy).

Usage: python tools/make_props.py <folder>
Writes one <name>.json per prop: corners, normals, colours and triangles, Y up. tools/bake_models.gd turns them into meshes.
Everything is made from the numbers below, so the same version always gives the same models.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

OUT = sys.argv[-1]
STONE = (0.66, 0.68, 0.76)
PALE = (0.86, 0.85, 0.86)
MOSS = (0.38, 0.5, 0.3)
IRON = (0.27, 0.28, 0.36)
WOOD = (0.44, 0.36, 0.36)
GLASS = (0.95, 0.62, 0.25)
TIMBER = (0.6, 0.48, 0.38)
BONE = (0.85, 0.8, 0.69)
WAX = (0.93, 0.87, 0.74)
FLAME = (1.0, 0.78, 0.36)
CLOTH = (0.6, 0.57, 0.52)
WINE = (0.42, 0.13, 0.17)
GOLD = (0.78, 0.6, 0.3)

parts = []  # [bmesh, colour, moss, roughness of the surface]


def begin():
    parts.clear()


def add(bm, colour=STONE, moss=1.0, chipped=0.012):
    parts.append([bm, colour, moss, chipped])
    return bm


def box(size, at, bevel=0.04, turn=0.0, lean=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", profile=0.7)
    place(bm, at, turn, lean)
    return bm


def place(bm, at, turn=0.0, lean=0.0):
    m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(lean, 4, "Y")
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)


def slab(outline, thick, at, bevel=0.035, turn=0.0, lean=0.0):
    """A flat shape in X and Z, pushed out along Y."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -thick / 2, z)) for x, z in outline]
    back = [bm.verts.new((x, thick / 2, z)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    n = len(outline)
    for i in range(n):
        bm.faces.new((front[i], back[i], back[(i + 1) % n], front[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel:
        rim = [e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-5]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=1, affect="EDGES", profile=0.7)
    place(bm, at, turn, lean)
    return bm


def lancet(w, h, spring, steps=6):
    """Outline of a pointed arch, w wide and h high, whose curve begins at spring."""
    half = w / 2
    rise = h - spring
    r = (half * half + rise * rise) / (2 * half)
    top = math.asin(min(1.0, rise / r))
    right = [(half - r + r * math.cos(top * i / steps), spring + r * math.sin(top * i / steps)) for i in range(steps + 1)]
    return [(-half, 0.0), (half, 0.0)] + right[0 if spring > 0 else 1:] + [(-x, z) for x, z in right[-2::-1]]


def lathe(rings, sides, at, wave=0.0, folds=0, flat=1.0):
    """rings: [height, radius]. folds presses a robe into the sides, strongest where the radius is large."""
    bm = bmesh.new()
    rows = []
    for z, r in rings:
        row = []
        for i in range(sides):
            a = math.tau * i / sides
            k = 1.0 + wave * math.cos(a * folds + z * 1.3) if folds else 1.0
            row.append(bm.verts.new((math.cos(a) * r * k, math.sin(a) * r * k * flat, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    place(bm, at)
    return bm


def tube(points, sides):
    """points: [Vector, radius]"""
    bm = bmesh.new()
    rows = []
    for i, (p, r) in enumerate(points):
        ahead = points[min(i + 1, len(points) - 1)][0] - points[max(i - 1, 0)][0]
        q = ahead.normalized().to_track_quat("Z", "X")
        rows.append([bm.verts.new(p + q @ Vector((math.cos(math.tau * k / sides) * r, math.sin(math.tau * k / sides) * r, 0))) for k in range(sides)])
    for a, b in zip(rows, rows[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    return bm


def cut(bm, tool):
    """Takes one shape out of another."""
    objects = []
    for shape in (bm, tool):
        mesh = bpy.data.meshes.new("part")
        bmesh.ops.recalc_face_normals(shape, faces=shape.faces)
        shape.to_mesh(mesh)
        shape.free()
        o = bpy.data.objects.new("part", mesh)
        bpy.context.scene.collection.objects.link(o)
        objects.append(o)
    m = objects[0].modifiers.new("cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.solver = "EXACT"
    m.object = objects[1]
    done = objects[0].evaluated_get(bpy.context.evaluated_depsgraph_get())
    out = bmesh.new()
    out.from_mesh(done.to_mesh())
    for o in objects:
        bpy.data.objects.remove(o, do_unlink=True)
    return out


def finish(name, fine=0.32, most=2600):
    """Joins the parts, roughens and colours them, and writes the file."""
    corners, normals, colours, index = [], [], [], []
    for bm, *_ in parts:
        bmesh.ops.triangulate(bm, faces=bm.faces)
        # Long edges are split, because the colours live in the corners.
        for _ in range(3):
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
    for _ in range(28):
        z = dice.uniform(0.05, 1.0)
        a = dice.uniform(0, math.tau)
        ways.append(Vector((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)))
    for bm, colour, moss, chipped in parts:
        bm.normal_update()
        for v in bm.verts:
            v.co += v.normal * (noise.noise(v.co * 3.1) * chipped + noise.noise(v.co * 9.0) * chipped * 0.6)
        mesh = bpy.data.meshes.new("part")
        bm.to_mesh(mesh)
        mesh.set_sharp_from_angle(angle=math.radians(38))
        known = {}
        for tri in mesh.polygons:
            for l in tri.loop_indices:
                v = mesh.loops[l].vertex_index
                n = mesh.corner_normals[l].vector
                key = (v, round(n.x, 2), round(n.y, 2), round(n.z, 2))
                if key not in known:
                    p = mesh.vertices[v].co
                    known[key] = len(corners) // 3
                    # How much of the sky a corner sees, turned to its own side.
                    turn = Vector((0, 0, 1)).rotation_difference(n)
                    free = sum(shape.ray_cast(p + n * 0.02, turn @ w, 1.1)[0] is None for w in ways) / len(ways)
                    ground = min(1.0, 0.66 + p.z * 0.7)
                    light = (0.5 + 0.55 * free) * ground
                    grain = 1.0 + 0.16 * noise.noise(p * 2.3) + 0.1 * noise.noise(p * 7.0)
                    streak = 1.0 - 0.16 * max(0.0, noise.noise(Vector((p.x * 7.0, p.y * 7.0, p.z * 0.9)))) * (1.0 - abs(n.z))
                    green = moss * max(0.0, min(1.0, (n.z * 0.55 + max(0.0, 0.55 - p.z) + noise.noise(p * 1.9 + Vector((4, 1, 7))) * 0.9 - 0.42) * 2.2))
                    c = [min(1.0, (a * (1 - green * 0.8) + b * green * 0.8) * light * grain * streak) for a, b in zip(colour, MOSS)]
                    corners.extend((round(p.x, 4), round(p.z, 4), round(-p.y, 4)))
                    normals.extend((round(n.x, 3), round(n.z, 3), round(-n.y, 3)))
                    colours.extend(round(x, 3) for x in c)
                # Godot wants the other winding.
                index.append(known[key])
            index[-1], index[-2] = index[-2], index[-1]
        bpy.data.meshes.remove(mesh)
        bm.free()
    whole.free()
    count = len(index) // 3
    print("PROP %-18s %5d triangles, %5d corners" % (name, count, len(corners) // 3))
    if count < 20 or count > 9000:
        raise SystemExit("PROP FAILED: %s has %d triangles" % (name, count))
    with open(os.path.join(OUT, name + ".json"), "w") as f:
        json.dump({"v": corners, "n": normals, "c": colours, "i": index}, f, separators=(",", ":"))


def cross_outline(w, h, arm, at):
    a = arm / 2
    return [(-a, 0), (a, 0), (a, at - a), (w / 2, at - a), (w / 2, at + a), (a, at + a), (a, h), (-a, h), (-a, at + a), (-w / 2, at + a), (-w / 2, at - a), (-a, at - a)]


# --- the props -----------------------------------------------------------------


def headstone(name, w, h, spring, lean, broken=False):
    begin()
    add(box((w + 0.34, 0.62, 0.2), (0, 0, 0.1)))
    add(box((w + 0.16, 0.46, 0.14), (0, 0, 0.26)))
    body = slab(lancet(w, h, spring), 0.26, (0, 0, 0), 0.04)
    body = cut(body, slab(lancet(w * 0.72, h * 0.86 - 0.14, spring * 0.92), 0.1, (0, -0.14, 0.14), 0.0))
    if broken:
        body = cut(body, box((w, 1.0, 0.7), (w * 0.52, 0, h * 0.95), 0.0, 0.0, 0.7))
        add(box((0.34, 0.24, 0.2), (w * 0.62, -0.42, 0.1), 0.05, 0.5, 0.2))
    place(body, (0, 0, 0.3), 0.0, lean)
    add(body)
    sign = slab(cross_outline(w * 0.4, h * 0.42, 0.075, h * 0.28), 0.09, (0, 0, 0), 0.015)
    place(sign, (lean * h * 0.4, -0.1, 0.3 + h * 0.34), 0.0, lean)
    add(sign, PALE, 0.2)
    for z in (0.17, 0.26):
        line = box((w * 0.5, 0.05, 0.035), (0, 0, 0), 0.0)
        place(line, (lean * h * z, -0.1, 0.3 + h * z - 0.08), 0.0, lean)
        add(line, PALE, 0.2)
    finish(name)


def celtic(name):
    begin()
    add(box((1.0, 0.8, 0.22), (0, 0, 0.11)))
    add(box((0.74, 0.58, 0.2), (0, 0, 0.32)))
    add(slab(cross_outline(0.98, 1.75, 0.24, 1.28), 0.22, (0, 0, 0.4), 0.035))
    ring = slab([(math.cos(math.tau * i / 20) * 0.42, math.sin(math.tau * i / 20) * 0.42) for i in range(20)], 0.15, (0, 0, 1.68), 0.02)
    hole = slab([(math.cos(math.tau * i / 20) * 0.29, math.sin(math.tau * i / 20) * 0.29) for i in range(20)], 0.6, (0, 0, 1.68), 0.0)
    add(cut(ring, hole))
    add(slab([(0.1, 0), (0, 0.1), (-0.1, 0), (0, -0.1)], 0.3, (0, 0, 1.68), 0.02), PALE, 0.0)
    finish(name)


def mourner(name):
    """A hooded figure with folded wings on a pedestal."""
    begin()
    add(box((1.15, 1.15, 0.24), (0, 0, 0.12)))
    add(box((0.88, 0.88, 0.62), (0, 0, 0.5), 0.05))
    add(box((1.04, 1.04, 0.14), (0, 0, 0.87)))
    add(lathe([(0.0, 0.44), (0.12, 0.42), (0.5, 0.33), (0.9, 0.27), (1.15, 0.29), (1.34, 0.25), (1.44, 0.12)], 22, (0, 0, 0.93), 0.085, 7, 0.85), PALE, 0.5, 0.006)
    hood = lathe([(0.0, 0.15), (0.08, 0.21), (0.2, 0.225), (0.32, 0.17), (0.42, 0.05)], 14, (0, 0, 0))
    hood = cut(hood, lathe([(0.02, 0.06), (0.1, 0.13), (0.22, 0.12), (0.29, 0.03)], 10, (0, -0.2, 0)))
    place(hood, (0, -0.07, 2.3))
    add(hood, PALE, 0.4, 0.004)
    # Sleeves that meet in front, over a sword that points down.
    for side in (-1, 1):
        add(tube([(Vector((side * 0.27, 0.0, 2.16)), 0.1), (Vector((side * 0.33, -0.14, 1.93)), 0.115), (Vector((side * 0.2, -0.3, 1.82)), 0.1), (Vector((side * 0.03, -0.35, 1.88)), 0.055)], 7), PALE, 0.4, 0.004)
        feathers = [(0.02, 0.0), (0.16, 0.1), (0.32, 0.55), (0.42, 1.05), (0.36, 1.5), (0.2, 1.66), (0.06, 1.45), (0.0, 0.9)]
        for k in range(3):
            s = 1.0 - 0.17 * k
            wing = slab([(x * side * s, z * s) for x, z in (feathers if side > 0 else feathers[::-1])], 0.07, (0, 0, 0), 0.02)
            place(wing, (side * (0.1 + 0.03 * k), 0.26 - 0.055 * k, 1.12 + 0.26 * k), side * -0.35)
            add(wing, PALE, 0.35, 0.004)
    add(box((0.09, 0.035, 0.86), (0, -0.38, 1.4), 0.012), STONE, 0.0, 0.0)
    add(box((0.36, 0.07, 0.07), (0, -0.38, 1.84), 0.015), STONE, 0.0, 0.0)
    finish(name, 0.36)


def obelisk(name):
    begin()
    add(box((1.2, 1.2, 0.22), (0, 0, 0.11)))
    add(box((0.9, 0.9, 0.42), (0, 0, 0.42), 0.05))
    add(box((1.0, 1.0, 0.1), (0, 0, 0.67)))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.48, radius2=0.3, depth=1.9)
    bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.035, segments=1, affect="EDGES")
    place(bm, (0, 0, 1.66), math.pi / 4)
    add(bm)
    tip = bmesh.new()
    bmesh.ops.create_cone(tip, cap_ends=True, segments=4, radius1=0.33, radius2=0.01, depth=0.36)
    place(tip, (0, 0, 2.78), math.pi / 4)
    add(tip, PALE)
    add(slab(cross_outline(0.3, 0.52, 0.07, 0.35), 0.1, (0, -0.34, 1.25), 0.012), PALE, 0.1)
    finish(name)


def tomb(name):
    begin()
    add(box((2.5, 1.25, 0.2), (0, 0, 0.1)))
    add(box((2.1, 0.92, 0.72), (0, 0, 0.54), 0.05))
    for i in range(4):
        x = -0.75 + 0.5 * i
        for side in (-1, 1):
            add(slab(lancet(0.34, 0.54, 0.28, 4), 0.06, (x, side * 0.47, 0.26), 0.012), PALE, 0.4)
    add(box((2.4, 1.16, 0.16), (0, 0, 0.98), 0.05, 0.05))
    add(box((2.0, 0.76, 0.14), (0, 0, 1.11), 0.06, 0.05))
    add(slab(cross_outline(0.5, 1.5, 0.12, 1.05), 0.1, (0, 0, 0), 0.02), PALE, 0.3)
    # Laid flat on the lid: up becomes along, thick becomes up.
    m = Matrix.Translation((-0.75, 0, 1.2)) @ Matrix(((0, 0, 1, 0), (1, 0, 0, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    bmesh.ops.transform(parts[-1][0], matrix=m, verts=parts[-1][0].verts)
    finish(name, 0.6, 1200)


def picket(x, h, r=0.034):
    add(tube([(Vector((x, 0, 0.42)), r), (Vector((x, 0, h - 0.24)), r)], 5), IRON, 0.0, 0.0)
    add(tube([(Vector((x, 0, h - 0.26)), 0.02), (Vector((x, 0, h - 0.17)), 0.075), (Vector((x, 0, h + 0.05)), 0.004)], 4), IRON, 0.0, 0.0)


def fence(name, gone=(), pillar=True, sunk=0.0):
    """Four units wide like the walls: a low stone foot, iron spears, a pillar at one end."""
    begin()
    dice = random.Random(name)
    add(box((4.0, 0.42, 0.34), (0, 0, 0.17), 0.05))
    add(box((4.0, 0.3, 0.1), (0, 0, 0.39), 0.03))
    if pillar:
        add(box((0.62, 0.62, 1.85), (-2.0, 0, 0.92), 0.05))
        add(box((0.78, 0.78, 0.14), (-2.0, 0, 1.9), 0.035))
        cap = bmesh.new()
        bmesh.ops.create_cone(cap, cap_ends=True, segments=4, radius1=0.52, radius2=0.03, depth=0.42)
        place(cap, (-2.0, 0, 2.18), math.pi / 4)
        add(cap)
    kept = [i for i in range(9) if i not in gone]
    for i in kept:
        picket(-1.5 + 0.41 * i, (1.72 if i % 2 else 1.92) - (dice.uniform(0, 0.12) if gone else 0))
    for z in (0.62, 1.42):
        run = []
        for i in range(10):
            if i in kept:
                run.append(i)
            elif run:
                add(box((0.41 * len(run) + 0.12, 0.055, 0.06), (-1.5 + 0.41 * (run[0] + run[-1]) / 2, 0, z), 0.0), IRON, 0.0, 0.0)
                run = []
    if gone:
        for i in range(3):
            add(box((0.3, 0.26, 0.2), (dice.uniform(-0.4, 1.2), dice.uniform(-0.6, 0.6), 0.09), 0.05, dice.uniform(0, 3), 0.3))
    finish(name, 0.9, 900)


def ruin(name):
    """The last standing wall of a chapel with its pointed window."""
    begin()
    wall = slab([(-2.1, 0), (2.1, 0), (2.1, 2.2), (1.75, 2.35), (1.6, 3.1), (1.2, 3.25), (0.9, 4.05), (0.35, 4.2), (0, 4.75), (-0.5, 4.3), (-1.0, 4.1), (-1.25, 3.2), (-1.7, 3.0), (-1.8, 1.7), (-2.1, 1.5)], 0.5, (0, 0, 0), 0.06)
    wall = cut(wall, slab(lancet(1.7, 2.9, 1.5, 8), 2.0, (0, 0, 0.85), 0.0))
    add(wall)
    # A frame of three steps and the tracery that is left in the window.
    for i in range(2):
        outer = slab(lancet(2.05 - 0.2 * i, 3.1 - 0.12 * i, 1.52, 8), 0.66 - 0.2 * i, (0, 0, 0.8), 0.03)
        add(cut(outer, slab(lancet(1.72 - 0.2 * i, 2.9 - 0.12 * i, 1.5, 8), 2.0, (0, 0, 0.84), 0.0)), PALE, 0.5)
    add(box((0.13, 0.16, 1.75), (0, 0, 1.72), 0.03), PALE, 0.3)
    add(tube([(Vector((-0.02, 0, 2.5)), 0.07), (Vector((-0.3, 0, 2.85)), 0.065), (Vector((-0.66, 0, 2.62)), 0.06)], 6), PALE, 0.3)
    for x in (-1.95, 1.95):
        add(slab([(-0.3, 0), (0.3, 0), (0.3, 1.2), (0.2, 1.4), (0.2, 2.1), (0, 2.45), (-0.2, 2.1), (-0.2, 1.4), (-0.3, 1.2)], 1.0, (x, 0, 0), 0.05))
    dice = random.Random(3)
    for i in range(9):
        s = dice.uniform(0.22, 0.5)
        add(box((s, s * 0.8, s * 0.6), (dice.uniform(-2.3, 2.3), dice.choice((-1, 1)) * dice.uniform(0.6, 1.3), s * 0.25), 0.05, dice.uniform(0, 3), dice.uniform(-0.3, 0.3)))
    finish(name, 0.55, 1800)


def chapel(name):
    """Behind the title: a small mausoleum with a steep roof, a lit door and two spires."""
    begin()
    add(box((5.0, 4.4, 0.3), (0, 0, 0.15)))
    add(box((4.4, 3.8, 0.25), (0, 0, 0.42)))
    front = slab([(-1.9, 0), (1.9, 0), (1.9, 3.0), (0, 5.6), (-1.9, 3.0)], 3.2, (0, 0, 0.5), 0.06)
    front = cut(front, slab(lancet(1.5, 2.6, 1.3, 8), 1.0, (0, -1.7, 0.5), 0.0))
    add(front)
    for i in range(3):
        outer = slab(lancet(2.1 - 0.26 * i, 3.0 - 0.18 * i, 1.35, 8), 0.24, (0, -1.72 + 0.16 * i, 0.5), 0.03)
        add(cut(outer, slab(lancet(1.78 - 0.26 * i, 2.8 - 0.18 * i, 1.33, 8), 2.0, (0, -1.7, 0.44), 0.0)), PALE, 0.4)
    add(slab(lancet(1.4, 2.5, 1.3, 8), 0.05, (0, -1.2, 0.5), 0.0), (0.36, 0.2, 0.1), 0.0, 0.0)
    rose = slab([(math.cos(math.tau * i / 16) * 0.42, math.sin(math.tau * i / 16) * 0.42) for i in range(16)], 0.08, (0, -1.61, 4.05), 0.02)
    add(rose, PALE, 0.2)
    add(slab([(math.cos(math.tau * i / 12) * 0.28, math.sin(math.tau * i / 12) * 0.28) for i in range(12)], 0.1, (0, -1.63, 4.05), 0.0), GLASS, 0.0, 0.0)
    for side in (-1, 1):
        roof = slab([(-0.12, 0), (0.12, 0), (0.12, 3.5), (-0.12, 3.5)], 3.6, (0, 0, 0), 0.04)
        place(roof, (side * 2.15, 0, 3.2), 0.0, -side * 0.63)
        add(roof, (0.33, 0.35, 0.44), 0.7)
        add(box((0.7, 0.7, 4.0), (side * 2.0, -1.6, 2.3), 0.06))
        add(box((0.86, 0.86, 0.16), (side * 2.0, -1.6, 4.35), 0.04), PALE, 0.4)
        spire = bmesh.new()
        bmesh.ops.create_cone(spire, cap_ends=True, segments=8, radius1=0.46, radius2=0.02, depth=1.9)
        place(spire, (side * 2.0, -1.6, 5.35))
        add(spire, (0.33, 0.35, 0.44), 0.4)
    add(slab(cross_outline(0.6, 1.05, 0.12, 0.7), 0.12, (0, -1.5, 6.0), 0.02), IRON, 0.0, 0.0)
    finish(name, 0.7, 1800)


def tree(name, seed, height):
    """A bare tree that twists around itself. Branches split until they are thin."""
    begin()
    dice = random.Random(seed)

    def grow(p, way, r, long, depth):
        points = [(p.copy(), r)]
        n = 5 if depth == 0 else 4
        for i in range(n):
            bend = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-0.35, 0.6)))
            way = (way + bend * (0.3 + 0.13 * depth)).normalized()
            p = p + way * long / n
            points.append((p.copy(), r * (1 - 0.62 * (i + 1) / n)))
        add(tube(points, 7 if depth == 0 else (5 if depth == 1 else 3)), WOOD, 0.25 if depth == 0 else 0.0, 0.03 if depth == 0 else 0.0)
        if depth < 3:
            for i in range(3 if depth < 2 else 2):
                at = points[-1 - min(i, 2)]
                a = dice.uniform(0, math.tau)
                out = Vector((math.cos(a), math.sin(a), dice.uniform(0.25, 0.85))).normalized()
                grow(at[0], (way * 0.5 + out).normalized(), at[1] * 0.92, long * dice.uniform(0.55, 0.72), depth + 1)

    grow(Vector((0, 0, -0.1)), Vector((0.12, 0, 1)), 0.27, height * 0.5, 0)
    for i in range(5):
        a = math.tau * i / 5 + dice.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        add(tube([(Vector((0, 0, 0.5)) + d * 0.1, 0.13), (d * 0.38 + Vector((0, 0, 0.14)), 0.1), (d * 0.8 + Vector((0, 0, -0.04)), 0.03)], 5), WOOD, 0.6, 0.01)
    finish(name, 0.7, 900)


# --- halls, streets and caves ----------------------------------------------------


def turned(bm, angle, axis, at):
    bmesh.ops.transform(bm, matrix=Matrix.Translation(at) @ Matrix.Rotation(angle, 4, axis), verts=bm.verts)
    return bm


def rock(size, at, turn, flat=0.75):
    """A broken block: a ball cut flat from many sides."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=size)
    dice = random.Random("%.3f %.3f %.3f" % tuple(at))
    for _ in range(9):
        way = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-0.5, 1))).normalized()
        cut_ = bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=way * size * dice.uniform(0.5, 0.78), plane_no=way, clear_outer=True)
        rim = [e for e in cut_["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        if len(rim) > 2:
            bmesh.ops.contextual_create(bm, geom=rim)
    for v in bm.verts:
        v.co.x *= 1.25
        v.co.z *= flat
    place(bm, at, turn)
    return bm


def candle(x, y, z, h, r=0.055):
    add(lathe([(0, r * 1.5), (0.03, r * 1.15), (h, r), (h + 0.01, r * 0.4)], 7, (x, y, z)), WAX, 0.0, 0.0)
    add(lathe([(0, 0.012), (0.05, 0.036), (0.1, 0.024), (0.17, 0.002)], 5, (x, y, z + h)), FLAME, 0.0, 0.0)


def masonry(dice, gaps, high):
    """Single stones that stand out of a wall, on both sides."""
    for side in (-1, 1):
        for _ in range(7):
            x, z = dice.uniform(-1.7, 1.7), dice.uniform(0.6, high)
            if any(abs(x - g[0]) < g[1] + 0.32 and z < g[2] for g in gaps):
                continue
            add(box((dice.uniform(0.38, 0.62), 0.1, 0.26), (x, side * 0.36, round(z / 0.3) * 0.3), 0.03), STONE, 0.6)


def wall(name, kind):
    """Four units wide and high like the plain one, so it fits every border."""
    begin()
    dice = random.Random(name)
    top = [(2.02, 0), (2.02, 3.6), (-2.02, 3.6), (-2.02, 0)]
    if kind == "broken":
        top = [(2.02, 0), (2.02, 3.4), (1.5, 3.5), (1.25, 2.7), (0.7, 2.45), (0.45, 1.75), (-0.3, 1.6), (-0.6, 2.2), (-1.15, 2.35), (-1.35, 3.1), (-2.02, 3.3), (-2.02, 0)]
    elif kind == "cracked":
        top = [(2.02, 0), (2.02, 3.6), (0.75, 3.6), (0.4, 2.9), (0.05, 3.0), (-0.25, 3.6), (-2.02, 3.6), (-2.02, 0)]
    body = slab(top[::-1], 0.72, (0, 0, 0), 0.05)
    gaps = []
    if kind == "window":
        body = cut(body, slab(lancet(1.5, 2.6, 1.3, 7), 2.0, (0, 0, 0.75), 0.0))
        gaps = [(0, 0.9, 3.4)]
        frame = slab(lancet(1.78, 2.78, 1.32, 7), 0.86, (0, 0, 0.7), 0.03)
        add(cut(frame, slab(lancet(1.44, 2.56, 1.3, 7), 2.0, (0, 0, 0.76), 0.0)), PALE, 0.4)
        add(box((0.1, 0.14, 1.75), (0, 0, 1.6), 0.02), PALE, 0.3)
        for side in (-1, 1):
            add(tube([(Vector((0, 0, 2.35)), 0.055), (Vector((side * 0.3, 0, 2.72)), 0.05), (Vector((side * 0.6, 0, 2.45)), 0.05)], 5), PALE, 0.3)
    elif kind == "gate":
        body = cut(body, slab(lancet(2.2, 3.0, 1.5, 7), 2.0, (0, 0, 0.0), 0.0))
        gaps = [(0, 1.2, 3.4)]
        frame = slab(lancet(2.5, 3.2, 1.52, 7), 0.88, (0, 0, 0), 0.03)
        add(cut(frame, slab(lancet(2.14, 2.96, 1.5, 7), 2.0, (0, 0, -0.02), 0.0)), PALE, 0.3)
        for i in range(7):
            x = -0.9 + 0.3 * i
            add(tube([(Vector((x, 0, 0.0)), 0.045), (Vector((x, 0, 2.95 - abs(x) * 0.95)), 0.045)], 5), IRON, 0.0, 0.0)
        for z in (0.5, 1.3, 2.0):
            add(box((2.1 if z < 1.9 else 1.7, 0.08, 0.09), (0, 0, z), 0.0), IRON, 0.0, 0.0)
    elif kind in ("plain", "blind", "king"):
        for x in ((-0.9, 0.9) if kind != "king" else (0,)):
            w, h = (1.0, 2.3) if kind != "king" else (1.7, 2.7)
            gaps.append((x, w * 0.6, 3.2))
            for side in (-1, 1):
                body = cut(body, slab(lancet(w, h, h * 0.52, 6), 0.3, (x, side * 0.36, 0.7), 0.0))
                if kind == "blind":
                    add(slab(lancet(w * 0.62, h * 0.8, h * 0.44, 5), 0.06, (x, side * 0.24, 0.85), 0.0), (0.2, 0.2, 0.27), 0.0, 0.0)
                    add(box((0.07, 0.07, h * 0.76), (x, side * 0.28, 0.85 + h * 0.38), 0.0), PALE, 0.0, 0.0)
    add(body)
    if kind == "king":
        for side in (-1, 1):
            cloth = [(-0.52, 2.2), (0.52, 2.2), (0.52, 0.5), (0.26, 0.2), (0, 0.55), (-0.26, 0.2), (-0.52, 0.5)]
            add(slab(cloth[::-1], 0.05, (0, side * 0.31, 0.85), 0.0), WINE, 0.0, 0.03)
            add(box((1.3, 0.08, 0.08), (0, side * 0.34, 3.08), 0.02), GOLD, 0.0, 0.0)
            add(slab([(0.2, 0), (0, 0.34), (-0.2, 0), (0, -0.34)], 0.05, (0, side * 0.35, 2.2), 0.0), GOLD, 0.0, 0.0)
    masonry(dice, gaps, 2.0 if kind == "broken" else 2.9)
    add(box((4.06, 1.0, 0.36), (0, 0, 0.18), 0.05))
    add(box((4.04, 0.86, 0.14), (0, 0, 0.42), 0.04))
    if kind not in ("broken", "cracked"):
        add(box((4.06, 0.98, 0.18), (0, 0, 3.66), 0.05))
        add(box((4.04, 0.8, 0.2), (0, 0, 3.86), 0.05))
    # A buttress at one end. The next piece brings the other one.
    r = 0.34 if kind == "king" else 0.25
    add(lathe([(0, r * 1.5), (0.45, r * 1.5), (0.55, r), (3.2, r), (3.4, r * 1.6), (3.62, r * 1.6)], 8, (-2.0, -0.42, 0)))
    add(lathe([(0, r * 1.5), (0.45, r * 1.5), (0.55, r), (3.2, r), (3.4, r * 1.6), (3.62, r * 1.6)], 8, (-2.0, 0.42, 0)))
    if kind in ("broken", "cracked"):
        for _ in range(4):
            s = dice.uniform(0.22, 0.42)
            add(box((s, s * 0.8, s * 0.7), (dice.uniform(-0.9, 1.2), dice.choice((-1, 1)) * dice.uniform(0.65, 0.95), s * 0.28), 0.04, dice.uniform(0, 3), 0.3))
    finish(name, 0.95, 700)


def rail(name, posts):
    begin()
    add(box((4.02, 0.56, 0.2), (0, 0, 0.1), 0.04))
    add(box((4.02, 0.34, 0.12), (0, 0, 0.26), 0.03))
    for i in range(8):
        x = -1.75 + 0.5 * i
        add(lathe([(0.3, 0.09), (0.36, 0.13), (0.5, 0.07), (0.62, 0.12), (0.8, 0.08), (0.86, 0.12)], 6, (x, 0, 0)), PALE, 0.4)
    add(box((4.02, 0.4, 0.17), (0, 0, 0.94), 0.045))
    if posts:
        for x in (-2.0, 0.0):
            add(box((0.52, 0.6, 1.2), (x, 0, 0.6), 0.05))
            add(box((0.66, 0.74, 0.12), (x, 0, 1.22), 0.03))
            add(lathe([(1.28, 0.1), (1.34, 0.2), (1.5, 0.24), (1.64, 0.15), (1.74, 0.05), (1.86, 0.01)], 8, (x, 0, 0)), PALE, 0.3)
    finish(name, 0.9, 700)


def pillar(name, kind):
    begin()
    high = 4.4 if kind == "pier" else 4.0
    r = 0.3 if kind == "pier" else 0.42
    add(box((r * 3.4, r * 3.4, 0.24), (0, 0, 0.12)))
    add(lathe([(0.24, r * 1.6), (0.42, r * 1.55), (0.5, r * 1.15)], 8, (0, 0, 0)))
    add(lathe([(0.4, r), (high - 0.7, r)], 8, (0, 0, 0)))
    if kind != "pier":
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            add(lathe([(0.4, 0.15), (high - 0.7, 0.15)], 6, (math.cos(a) * r, math.sin(a) * r, 0)), PALE, 0.7)
        add(lathe([(1.9, r * 1.5), (1.95, r * 1.62), (2.07, r * 1.62), (2.12, r * 1.5)], 8, (0, 0, 0)), PALE, 0.3)
    add(lathe([(high - 0.75, r * 1.2), (high - 0.4, r * 1.75), (high - 0.28, r * 1.85), (high - 0.2, r * 1.7)], 8, (0, 0, 0)))
    add(box((r * 3.3, r * 3.3, 0.24), (0, 0, high - 0.12)))
    if kind == "rich":
        for side in (-1, 1):
            star = [(math.cos(math.tau * i / 16 + math.pi / 2) * (0.3 if i % 2 == 0 else 0.13), math.sin(math.tau * i / 16 + math.pi / 2) * (0.3 if i % 2 == 0 else 0.13)) for i in range(16)]
            add(slab(star, 0.08, (0, side * 0.72, 2.6), 0.0), GOLD, 0.0, 0.0)
            add(box((0.7, 0.16, 0.08), (0, side * 0.78, 1.3), 0.02), IRON, 0.0, 0.0)
            for x in (-0.26, 0, 0.26):
                candle(x, side * 0.8, 1.34, 0.22)
        for z in (0.95, 3.0):
            add(lathe([(z, r * 1.56), (z + 0.09, r * 1.56)], 8, (0, 0, 0)), GOLD, 0.0, 0.0)
    finish(name, 0.9, 700)


def stump(name):
    begin()
    add(box((0.86, 0.86, 0.18), (0, 0, 0.09)))
    add(lathe([(0.18, 0.4), (0.3, 0.38), (0.36, 0.28)], 10, (0, 0, 0)))
    shaft = lathe([(0.3, 0.29), (1.5, 0.26)], 14, (0, 0, 0), 0.05, 7)
    add(cut(shaft, box((1.4, 1.4, 0.7), (0.12, 0, 1.52), 0.0, 0.3, 0.45)))
    add(turned(lathe([(-0.2, 0.25), (0.2, 0.25)], 10, (0, 0, 0)), math.pi / 2, "Y", (0.55, -0.35, 0.22)))
    finish(name)


def rubble(name):
    """A bank of rock, eight units wide, with bones that stick out."""
    begin()
    dice = random.Random(name)
    for i in range(8):
        x = -3.6 + 7.2 * i / 7
        s = dice.uniform(1.2, 2.3)
        tone = dice.uniform(0.85, 1.1)
        add(rock(s, (x, dice.uniform(-0.35, 0.35), s * dice.uniform(0.2, 0.6)), dice.uniform(-0.5, 0.5), dice.uniform(0.9, 1.7)), tuple(c * tone for c in (0.55, 0.53, 0.54)), 0.4, 0.03)
    for i in range(9):
        s = dice.uniform(0.3, 0.7)
        add(rock(s, (dice.uniform(-3.7, 3.7), dice.choice((-1, 1)) * dice.uniform(1.1, 1.7), s * 0.35), dice.uniform(0, 3)), (0.55, 0.53, 0.54), 0.4, 0.02)
    for i in range(5):
        a = Vector((dice.uniform(-3, 3), dice.choice((-1, 1)) * dice.uniform(0.7, 1.0), dice.uniform(0.5, 1.3)))
        b = a + Vector((dice.uniform(-0.6, 0.6), 0.45 * (1 if a.y > 0 else -1), dice.uniform(-0.1, 0.5)))
        add(tube([(a, 0.08), (a.lerp(b, 0.5), 0.06), (b, 0.07), (b + (b - a) * 0.1, 0.11)], 5), BONE, 0.0, 0.0)
    finish(name, 1.2, 500)


def staves(rows, sides=12):
    """A barrel around the Z axis: [wood, hoop, hoop, hoop]. rows is (height, radius)."""
    h, r = rows
    wood = lathe([(0.0, r * 0.8), (h * 0.25, r * 0.95), (h * 0.5, r), (h * 0.75, r * 0.95), (h, r * 0.8), (h, r * 0.7), (h * 0.95, r * 0.69)], sides, (0, 0, 0), 0.018, sides // 2)
    hoops = [lathe([(z * h - 0.045 * h, k * r), (z * h + 0.045 * h, k2 * r)], sides, (0, 0, 0)) for z, k, k2 in ((0.12, 0.87, 0.92), (0.36, 1.0, 1.02), (0.64, 1.02, 1.0), (0.88, 0.92, 0.87))]
    return [wood] + hoops


def barrel(name, kind):
    begin()

    def one(h, r, m):
        for i, bm in enumerate(staves((h, r))):
            bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
            add(bm, IRON if i else TIMBER, 0.0 if i else 0.25, 0.0)

    lying = Matrix.Rotation(math.pi / 2, 4, "X")
    if kind == "one":
        one(1.95, 0.86, Matrix.Identity(4))
    elif kind == "keg":
        one(1.9, 0.8, Matrix.Translation((0, 0.95, 1.08)) @ lying)
        for y in (-0.55, 0.55):
            add(box((1.7, 0.2, 0.36), (0, y, 0.18), 0.03), TIMBER, 0.3)
            for x in (-0.7, 0.7):
                add(box((0.24, 0.2, 0.4), (x, y, 0.5), 0.03, 0, -x * 0.5), TIMBER, 0.2)
        add(tube([(Vector((0, -0.92, 0.72)), 0.06), (Vector((0, -1.12, 0.72)), 0.05)], 6), IRON, 0.0, 0.0)
        add(tube([(Vector((0, -1.06, 0.62)), 0.03), (Vector((0, -1.06, 0.86)), 0.03)], 5), IRON, 0.0, 0.0)
    else:
        for x, z in ((-0.47, 0.44), (0.47, 0.44), (0, 1.24)):
            one(1.1, 0.45, Matrix.Translation((x, 0.55, z)) @ lying)
    finish(name, 0.9, 700)


def crate(size, at, turn):
    bm = box((size * 0.94, size * 0.94, size * 0.94), (0, 0, size / 2), 0.0)
    place(bm, at, turn)
    add(bm, (0.5, 0.39, 0.31), 0.2, 0.0)
    t = size * 0.13
    e = size / 2 - t / 2
    bars = [((size, t, t), (0, y, z)) for y in (-e, e) for z in (t / 2, size - t / 2)]
    bars += [((t, size, t), (x, 0, z)) for x in (-e, e) for z in (t / 2, size - t / 2)]
    bars += [((t, t, size), (x, y, size / 2)) for x in (-e, e) for y in (-e, e)]
    for dims, spot in bars:
        bar = box(dims, spot, 0.0)
        place(bar, at, turn)
        add(bar, TIMBER, 0.3, 0.0)
    for side in (-1, 1):
        brace = box((size * 1.12, t * 0.7, t), (0, side * (size / 2 - t * 0.35), size / 2), 0.0, 0.0, 0.78)
        place(brace, at, turn)
        add(brace, TIMBER, 0.2, 0.0)


def crates(name):
    begin()
    crate(1.12, (-0.45, 0.1, 0), 0.1)
    crate(0.86, (0.58, -0.35, 0), -0.35)
    crate(0.8, (-0.35, 0.15, 1.12), 0.5)
    finish(name, 1.2, 300)


def bed(name):
    begin()
    for y, h in ((1.4, 1.15), (-1.4, 0.7)):
        for x in (-0.68, 0.68):
            add(box((0.15, 0.15, h), (x, y, h / 2), 0.02), TIMBER, 0.1)
        add(box((1.3, 0.08, h * 0.55), (0, y, h * 0.62), 0.02), TIMBER, 0.1)
    for x in (-0.68, 0.68):
        add(box((0.1, 2.8, 0.2), (x, 0, 0.36), 0.02), TIMBER, 0.1)
    add(box((1.26, 2.7, 0.24), (0, 0, 0.5), 0.07), CLOTH, 0.0, 0.05)
    add(box((0.95, 0.5, 0.18), (0.05, 1.0, 0.68), 0.07, 0.15), (0.74, 0.7, 0.64), 0.0, 0.04)
    sheet = box((1.4, 1.5, 0.14), (0.06, -0.55, 0.62), 0.05, 0.06, 0.05)
    add(sheet, (0.4, 0.42, 0.38), 0.0, 0.1)
    finish(name, 0.6)


def table(name):
    begin()
    for i in range(4):
        x = -0.75 + 0.5 * i
        if i == 2:
            continue
        add(box((0.46, 2.0 - 0.5 * (i % 2), 0.1), (x, 0.1 * i, 0.72 - 0.16 * i), 0.02, 0.04 * i, 0.22), TIMBER, 0.1)
    for x, y, h in ((-0.8, 0.7, 0.8), (-0.8, -0.7, 0.8), (0.7, 0.65, 0.4)):
        add(box((0.15, 0.15, h), (x, y, h / 2), 0.02), TIMBER, 0.2)
    add(box((0.15, 0.95, 0.13), (0.75, -0.5, 0.08), 0.02, 0.8), TIMBER, 0.2)
    add(box((0.44, 1.2, 0.09), (0.35, -0.75, 0.12), 0.02, 0.5, 0.08), TIMBER, 0.2)
    candle(-0.75, 0.25, 0.83, 0.2)
    finish(name, 0.6)


def pew(name):
    begin()
    for x in (-0.94, 0.94):
        side = [(-0.4, 0), (0.36, 0), (0.42, 1.05), (0.3, 1.2), (0.16, 1.05), (0.12, 0.62), (-0.36, 0.56)]
        bm = slab(side, 0.11, (0, 0, 0), 0.02)
        add(turned(bm, math.pi / 2, "Z", (x, 0, 0)), TIMBER, 0.2)
    add(box((1.84, 0.52, 0.08), (0, -0.08, 0.48), 0.02), TIMBER, 0.1)
    add(box((1.84, 0.07, 0.46), (0, 0.26, 0.82), 0.02), TIMBER, 0.1)
    add(box((1.84, 0.12, 0.08), (0, 0.27, 1.07), 0.02), TIMBER, 0.2)
    finish(name, 0.6)


def coffin(name):
    begin()

    def shape(k):
        return [(x * k, z * k) for x, z in ((-0.42, -1.5), (0.42, -1.5), (0.8, 0.62), (0.45, 1.5), (-0.45, 1.5), (-0.8, 0.62))]

    def flat(bm, z):
        return turned(bm, -math.pi / 2, "X", (0, 0, z))

    body = slab(shape(1.0), 0.66, (0, 0, 0), 0.03)
    body = cut(body, slab(shape(0.88), 0.6, (0, 0.2, 0), 0.0))
    add(flat(body, 0.36), TIMBER, 0.4)
    lid = flat(slab(shape(1.04), 0.12, (0, 0, 0), 0.03), 0.0)
    place(lid, (0.42, -0.12, 0.72), 0.16, 0.12)
    add(lid, TIMBER, 0.3)
    sign = flat(slab(cross_outline(0.5, 1.5, 0.12, 1.0), 0.07, (0, 0, -0.8), 0.0), 0.08)
    place(sign, (0.42, -0.12, 0.74), 0.16, 0.12)
    add(sign, IRON, 0.0, 0.0)
    finish(name, 0.5)


def candles(name):
    begin()
    add(box((1.05, 1.05, 0.18), (0, 0, 0.09)))
    add(box((0.76, 0.76, 0.6), (0, 0, 0.45), 0.05))
    for side in (-1, 1):
        add(slab(lancet(0.4, 0.46, 0.24, 4), 0.05, (0, side * 0.38, 0.2), 0.01), PALE, 0.3)
    add(box((0.94, 0.94, 0.12), (0, 0, 0.8), 0.03))
    dice = random.Random(5)
    for x, y in ((-0.28, -0.24), (0.05, -0.32), (0.3, -0.1), (-0.12, 0.05), (0.2, 0.25), (-0.3, 0.26)):
        candle(x, y, 0.86, dice.uniform(0.16, 0.6), 0.07)
    finish(name)


def candle_group(name):
    begin()
    add(lathe([(0, 0.26), (0.03, 0.28), (0.05, 0.2)], 9, (0.06, 0, 0)), WAX, 0.0, 0.03)
    for x, y, h in ((0.0, 0.0, 0.6), (0.17, -0.08, 0.38), (-0.03, -0.15, 0.24)):
        candle(x, y, 0.02, h, 0.075)
    finish(name)


def cage_light(x, y, z, k=1.0):
    """A lantern that hangs from z."""
    add(tube([(Vector((x, y, z + 0.3)), 0.015), (Vector((x, y, z)), 0.015)], 4), IRON, 0.0, 0.0)
    add(lathe([(-0.02, 0.02), (-0.16, 0.2 * k), (-0.2, 0.22 * k)][::-1], 6, (x, y, z)), IRON, 0.0, 0.0)
    add(lathe([(-0.52, 0.12 * k), (-0.2, 0.15 * k)], 6, (x, y, z)), FLAME, 0.0, 0.0)
    for i in range(6):
        a = math.tau * i / 6
        d = Vector((math.cos(a), math.sin(a), 0))
        add(tube([(Vector((x, y, z - 0.54)) + d * 0.15 * k, 0.016), (Vector((x, y, z - 0.18)) + d * 0.19 * k, 0.016)], 3), IRON, 0.0, 0.0)
    add(lathe([(-0.6, 0.1 * k), (-0.55, 0.19 * k), (-0.5, 0.17 * k)], 6, (x, y, z)), IRON, 0.0, 0.0)


def lamp(name):
    """A crooked post. The light hangs in front, where view.gd puts its glow."""
    begin()
    add(tube([(Vector((0, 0, -0.1)), 0.14), (Vector((0.05, 0, 1.2)), 0.1), (Vector((-0.02, 0.02, 2.4)), 0.09), (Vector((0, 0, 3.45)), 0.07)], 7), WOOD, 0.4, 0.02)
    add(tube([(Vector((0, 0.15, 3.2)), 0.06), (Vector((0, -0.6, 3.35)), 0.055), (Vector((0, -1.28, 3.28)), 0.04)], 5), WOOD, 0.2, 0.0)
    add(tube([(Vector((0, 0, 2.6)), 0.045), (Vector((0, -0.65, 3.3)), 0.04)], 5), WOOD, 0.2, 0.0)
    for i in range(4):
        a = math.tau * i / 4 + 0.4
        add(box((0.34, 0.26, 0.24), (math.cos(a) * 0.24, math.sin(a) * 0.24, 0.08), 0.05, a, 0.2))
    cage_light(0, -1.12, 3.1, 1.15)
    finish(name)


def lantern(name):
    begin()
    cage_light(0, 0, 0.62, 1.25)
    finish(name)


def brazier(name):
    begin()
    for i in range(3):
        a = math.tau * i / 3 + 0.5
        d = Vector((math.cos(a), math.sin(a), 0))
        add(tube([(d * 0.42, 0.045), (d * 0.13 + Vector((0, 0, 0.45)), 0.035), (d * 0.34 + Vector((0, 0, 0.82)), 0.04)], 5), IRON, 0.0, 0.0)
    add(lathe([(0.5, 0.12), (0.6, 0.32), (0.8, 0.42), (0.86, 0.46), (0.86, 0.38), (0.78, 0.34)], 10, (0, 0, 0)), IRON, 0.0, 0.0)
    dice = random.Random(8)
    for i in range(8):
        add(rock(0.11, (dice.uniform(-0.22, 0.22), dice.uniform(-0.22, 0.22), 0.83), i), (1.0, 0.45, 0.14) if i % 3 else (0.25, 0.16, 0.15), 0.0, 0.0)
    for x, y, h in ((0, 0, 0.42), (0.14, -0.08, 0.27), (-0.13, 0.05, 0.3)):
        add(lathe([(0, 0.06), (h * 0.3, 0.1), (h * 0.65, 0.05), (h, 0.004)], 6, (x, y, 0.85)), FLAME, 0.0, 0.0)
    finish(name, 0.4, 900)


def skull_at(at, k, turn=0.0):
    """A skull that looks to -Y."""
    head = bmesh.new()
    bmesh.ops.create_uvsphere(head, u_segments=14, v_segments=9, radius=0.42)
    for v in head.verts:
        v.co.y *= 1.12
        if v.co.z < -0.12 and v.co.y < 0:
            v.co.x *= 0.76
    for side in (-1, 1):
        hole = bmesh.new()
        bmesh.ops.create_icosphere(hole, subdivisions=1, radius=0.125, matrix=Matrix.Translation((side * 0.16, -0.41, -0.05)))
        head = cut(head, hole)
        eye = bmesh.new()
        bmesh.ops.create_icosphere(eye, subdivisions=1, radius=0.12, matrix=Matrix.Translation((side * 0.155, -0.31, -0.05)))
        parts_here.append((eye, (0.1, 0.08, 0.09)))
    parts_here.append((head, BONE))
    parts_here.append((slab([(-0.045, 0), (0.045, 0), (0, 0.12)], 0.05, (0, -0.42, -0.24), 0.0), (0.12, 0.09, 0.1)))
    parts_here.append((box((0.38, 0.34, 0.16), (0, -0.22, -0.4), 0.05), BONE))
    for i in range(5):
        parts_here.append((box((0.055, 0.03, 0.09), (-0.13 + 0.065 * i, -0.4, -0.35), 0.0), (0.95, 0.92, 0.82)))
    # It looks up a little, because the camera stands above it.
    m = Matrix.Translation(at) @ Matrix.Rotation(turn, 4, "Z") @ Matrix.Rotation(-0.6, 4, "X") @ Matrix.Scale(k, 4)
    for bm, colour in parts_here:
        bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
        add(bm, colour, 0.0, 0.0)
    parts_here.clear()


parts_here = []


def skull(name, lit=False):
    begin()
    skull_at((0, 0, 0.47), 1.0)
    if lit:
        for x, y, h in ((0, 0.05, 0.3), (0.16, -0.05, 0.16)):
            candle(x, y, 0.84, h, 0.075)
    finish(name, 0.5)


def skull_heap(name):
    begin()
    for x, y, z, k, a in ((-0.38, -0.1, 0.24, 0.52, 0.3), (0.1, -0.32, 0.24, 0.52, -0.2), (0.45, 0.08, 0.23, 0.5, -0.7), (-0.05, 0.3, 0.24, 0.5, 2.0), (0.03, -0.02, 0.6, 0.52, 0.1)):
        skull_at((x, y, z), k, a)
    finish(name, 0.6)


def skull_post(name):
    begin()
    add(tube([(Vector((0, 0, -0.1)), 0.1), (Vector((0.04, 0, 1.2)), 0.075), (Vector((0, 0, 2.5)), 0.055)], 6), WOOD, 0.4, 0.02)
    add(box((1.0, 0.09, 0.1), (0, -0.03, 1.9), 0.02, 0.0, 0.12), WOOD, 0.1)
    skull_at((0, -0.05, 2.62), 0.72)
    for x in (-0.4, 0.38):
        add(tube([(Vector((x, -0.05, 1.86)), 0.02), (Vector((x, -0.05, 1.3)), 0.02)], 3), CLOTH, 0.0, 0.0)
        add(tube([(Vector((x, -0.05, 1.32)), 0.06), (Vector((x, -0.05, 1.22)), 0.035), (Vector((x, -0.05, 0.92)), 0.035), (Vector((x, -0.05, 0.84)), 0.06)], 5), BONE, 0.0, 0.0)
    finish(name)


def ribs(name, big):
    """Half buried ribs along Y."""
    begin()
    k = 3.6 if big else 1.0
    rows = 5
    long = 1.0 if big else 0.8
    add(tube([(Vector((0, (-0.5 + i / 6) * long, 0.4 + 0.06 * math.sin(i * 0.9))) * k, 0.045 * k) for i in range(7)], 6), BONE, 0.2, 0.01 * k)
    for i in range(rows):
        y = (-0.42 + 0.84 * i / (rows - 1)) * long
        s = 1.0 - 0.13 * abs(i - 1.6)
        for side in (-1, 1):
            if big and i == 3 and side > 0:
                continue
            points = []
            for j in range(7):
                a = 1.45 - 2.1 * j / 6
                points.append((Vector((side * math.cos(a) * 0.42 * s, y - 0.03 * j, 0.06 + math.sin(a) * 0.36 * s)) * k, (0.036 - 0.0036 * j) * k))
            add(tube(points, 5), BONE, 0.15, 0.004 * k)
        add(rock(0.055 * k, Vector((0, y, 0.44)) * k, i), BONE, 0.0, 0.0)
    finish(name, 0.35 * k, 900)


def pumpkin(name, face):
    begin()
    k = 1.45 if face else 1.0
    skin = (0.62, 0.38, 0.2)
    body = lathe([(0.0, 0.2), (0.05, 0.36), (0.2, 0.48), (0.36, 0.48), (0.52, 0.36), (0.57, 0.2), (0.53, 0.06)], 28, (0, 0, 0), 0.075, 7)
    if face:
        # Dug out, with a light inside that shows through the cuts.
        for side in (-1, 1):
            body = cut(body, slab([(-0.09, 0), (0.09, 0), (side * 0.05, 0.13)], 0.3, (side * 0.17, -0.46, 0.32), 0.0))
        body = cut(body, slab([(-0.24, 0.12), (-0.12, 0.0), (-0.05, 0.05), (0.03, -0.01), (0.12, 0.0), (0.24, 0.12), (0.1, 0.08), (0.02, 0.1), (-0.08, 0.07)], 0.3, (0, -0.46, 0.14), 0.0))
        add(lathe([(0.05, 0.3), (0.28, 0.38), (0.5, 0.26)], 10, (0, 0, 0)), FLAME, 0.0, 0.0)
    add(body, skin, 0.15, 0.006)
    add(tube([(Vector((0, 0, 0.5)), 0.07), (Vector((0.02, 0, 0.66)), 0.045), (Vector((0.1, 0, 0.76)), 0.035)], 5), (0.36, 0.4, 0.26), 0.0, 0.0)
    for bm, *_ in parts:
        bmesh.ops.scale(bm, vec=(k, k, k), verts=bm.verts)
    finish(name, 0.5)


def weeping(name, seed, height, leaves):
    """A tree whose thin branches hang down, full of old leaves."""
    begin()
    dice = random.Random(seed)
    tips = []

    def grow(p, way, r, long, depth):
        points = [(p.copy(), r)]
        for i in range(4):
            way = (way + Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-0.2, 0.4))) * 0.32).normalized()
            p = p + way * long / 4
            points.append((p.copy(), r * (1 - 0.6 * (i + 1) / 4)))
        add(tube(points, 7 if depth == 0 else 4), WOOD, 0.3 if depth == 0 else 0.0, 0.03 if depth == 0 else 0.0)
        if depth == 2:
            tips.extend(q[0] for q in points[1:])
            return
        for i in range(4):
            a = math.tau * i / 4 + dice.uniform(-0.5, 0.5)
            out = Vector((math.cos(a), math.sin(a), dice.uniform(0.35, 0.8)))
            at = points[-1 - i % 2]
            grow(at[0], (way * 0.35 + out).normalized(), at[1] * 0.85, long * dice.uniform(0.55, 0.7), depth + 1)

    grow(Vector((0, 0, -0.1)), Vector((0.08, 0, 1)), 0.27, height * 0.52, 0)
    for tone in range(3):
        bm = bmesh.new()
        for p in tips[tone::3]:
            for _ in range(2):
                q = p + Vector((dice.uniform(-0.22, 0.22), dice.uniform(-0.22, 0.22), dice.uniform(-0.05, 0.22)))
                n = dice.randint(4, 8)
                drift = Vector((dice.uniform(-0.05, 0.05), dice.uniform(-0.05, 0.05), 0))
                for i in range(n):
                    a = dice.uniform(0, math.tau)
                    s = Vector((math.cos(a), math.sin(a), 0)) * dice.uniform(0.1, 0.17)
                    d = Vector((dice.uniform(-0.08, 0.08), dice.uniform(-0.08, 0.08), -dice.uniform(0.26, 0.36)))
                    c = q + Vector((dice.uniform(-0.07, 0.07), dice.uniform(-0.07, 0.07), 0))
                    v = [bm.verts.new(c), bm.verts.new(c + d * 0.5 + s), bm.verts.new(c + d), bm.verts.new(c + d * 0.5 - s)]
                    bm.faces.new(v)
                    q = q + drift + Vector((0, 0, -0.24))
                    if q.z < 0.7:
                        break
        add(bm, leaves[tone], 0.0, 0.0)
    for i in range(5):
        a = math.tau * i / 5 + dice.uniform(-0.3, 0.3)
        d = Vector((math.cos(a), math.sin(a), 0))
        add(tube([(Vector((0, 0, 0.5)) + d * 0.1, 0.13), (d * 0.38 + Vector((0, 0, 0.14)), 0.1), (d * 0.8 + Vector((0, 0, -0.04)), 0.03)], 5), WOOD, 0.6, 0.01)
    finish(name, 0.8, 900)


def gallows(name):
    begin()
    add(box((2.2, 1.9, 0.16), (0, 0, 0.5), 0.02), TIMBER, 0.4)
    for x in (-0.95, 0.95):
        for y in (-0.8, 0.8):
            add(box((0.18, 0.18, 0.5), (x, y, 0.25), 0.02), TIMBER, 0.5)
    add(box((0.26, 0.26, 4.2), (-0.85, 0, 2.4), 0.03), TIMBER, 0.3)
    add(box((2.3, 0.22, 0.24), (0.1, 0, 4.35), 0.03), TIMBER, 0.2)
    add(box((1.1, 0.15, 0.15), (-0.45, 0, 3.98), 0.02, 0.0, -0.78), TIMBER, 0.1)
    add(tube([(Vector((0.8, 0, 4.3)), 0.035), (Vector((0.8, 0, 3.1)), 0.035)], 5), CLOTH, 0.0, 0.0)
    ring = [(Vector((0.8 + math.sin(math.tau * i / 10) * 0.17, 0, 2.88 + math.cos(math.tau * i / 10) * 0.22)), 0.035) for i in range(11)]
    add(tube(ring, 5), CLOTH, 0.0, 0.0)
    finish(name, 0.8, 900)


def house(name):
    """A sick house: crooked timber, a steep roof, one window with light."""
    begin()
    plaster = (0.6, 0.56, 0.52)
    add(box((3.8, 3.0, 0.4), (0, 0, 0.2)))
    add(slab([(-1.7, 0), (1.7, 0), (1.75, 2.1), (0, 4.0), (-1.75, 2.1)], 2.6, (0, 0, 0.35), 0.03), plaster, 0.4)
    for side in (-1, 1):
        y = side * 1.32
        for x in (-1.66, -0.55, 0.55, 1.66):
            add(box((0.17, 0.12, 2.1), (x, y, 1.4), 0.02, 0, x * 0.012), TIMBER, 0.1)
        for z in (0.45, 2.42):
            add(box((3.6, 0.13, 0.18), (0, y, z), 0.02), TIMBER, 0.1)
        add(box((0.16, 0.12, 1.6), (0, y, 3.2), 0.02), TIMBER, 0.1)
        for x in (-1.1, 1.1):
            add(box((0.13, 0.1, 2.1), (x, y, 1.45), 0.02, 0, 0.5 if x > 0 else -0.5), TIMBER, 0.1)
    add(box((0.72, 0.1, 1.45), (0, -1.33, 1.1), 0.02), (0.3, 0.22, 0.2), 0.0)
    # The cross that marks the plague.
    for lean in (0.7, -0.7):
        add(box((0.7, 0.06, 0.1), (0, -1.4, 1.2), 0.0, 0.0, lean), WINE, 0.0, 0.0)
    add(box((0.62, 0.08, 0.6), (1.1, -1.37, 1.55), 0.0), GLASS, 0.0, 0.0)
    add(box((0.07, 0.12, 0.66), (1.1, -1.39, 1.55), 0.0), TIMBER, 0.0, 0.0)
    add(box((0.7, 0.12, 0.07), (1.1, -1.39, 1.55), 0.0), TIMBER, 0.0, 0.0)
    for side in (-1, 1):
        for i in range(5):
            row = slab([(-0.07, 0), (0.07, 0), (0.05, 0.66), (-0.05, 0.66)], 3.1, (0, 0, 0), 0.02)
            k = i / 5
            place(row, (side * (2.1 - 2.1 * k), 0, 2.15 + 2.27 * k), 0.0, -side * 0.68)
            add(row, (0.3, 0.29, 0.35), 0.6, 0.05)
    add(box((0.55, 0.55, 1.7), (-0.95, 0.5, 4.0), 0.04), STONE, 0.3)
    add(box((0.68, 0.68, 0.14), (-0.95, 0.5, 4.85), 0.03), STONE, 0.3)
    finish(name, 0.9, 700)


def cage(name):
    begin()
    add(box((1.9, 1.9, 0.16), (0, 0, 0.08)))
    for z, r in ((0.2, 0.82), (1.25, 0.82), (2.3, 0.82)):
        add(lathe([(z, r), (z + 0.07, r + 0.03), (z + 0.14, r)], 12, (0, 0, 0)) if z < 0.3 else tube([(Vector((math.cos(math.tau * i / 12) * r, math.sin(math.tau * i / 12) * r, z)), 0.045) for i in range(13)], 4), IRON, 0.0, 0.0)
    for i in range(12):
        a = math.tau * i / 12
        d = Vector((math.cos(a), math.sin(a), 0))
        add(tube([(d * 0.8 + Vector((0, 0, 0.2)), 0.035), (d * 0.8 + Vector((0, 0, 2.3)), 0.035), (d * 0.5 + Vector((0, 0, 2.85)), 0.035), (Vector((0, 0, 3.1)), 0.035)], 4), IRON, 0.0, 0.0)
    add(lathe([(3.05, 0.1), (3.2, 0.12), (3.35, 0.03)], 6, (0, 0, 0)), IRON, 0.0, 0.0)
    skull_at((0.15, -0.3, 0.5), 0.55, 0.4)
    add(tube([(Vector((-0.4, 0.1, 0.4)), 0.06), (Vector((0.1, 0.3, 0.4)), 0.05), (Vector((0.4, 0.25, 0.4)), 0.07)], 5), BONE, 0.0, 0.0)
    finish(name, 0.9, 700)


def anvil(name):
    begin()
    add(lathe([(0, 0.62), (0.1, 0.6), (0.62, 0.52)], 11, (0, 0, 0)), TIMBER, 0.0)
    add(lathe([(0.14, 0.63), (0.24, 0.62)], 11, (0, 0, 0)), IRON, 0.0, 0.0)
    add(box((0.75, 0.5, 0.14), (0, 0, 0.7), 0.03), IRON, 0.0, 0.0)
    add(box((0.4, 0.34, 0.24), (0, 0, 0.88), 0.05), IRON, 0.0, 0.0)
    add(box((1.0, 0.44, 0.26), (0.05, 0, 1.1), 0.03), IRON, 0.0, 0.0)
    add(turned(lathe([(0, 0.17), (0.3, 0.12), (0.5, 0.02)], 8, (0, 0, 0)), -math.pi / 2, "Y", (-0.42, 0, 1.12)), IRON, 0.0, 0.0)
    add(tube([(Vector((0.0, -0.1, 1.27)), 0.045), (Vector((0.7, 0.12, 1.33)), 0.04)], 5), TIMBER, 0.0, 0.0)
    add(box((0.2, 0.4, 0.2), (0.0, -0.1, 1.33), 0.03, 0.3), IRON, 0.0, 0.0)
    add(box((0.62, 0.07, 0.03), (0.15, -0.14, 1.25), 0.0, 0.4), (1.0, 0.5, 0.16), 0.0, 0.0)
    finish(name)


def sphere(name):
    """The rings of the stars around a small sun."""
    begin()
    add(box((1.05, 1.05, 0.2), (0, 0, 0.1)))
    add(lathe([(0.2, 0.42), (0.34, 0.36), (0.42, 0.2), (0.95, 0.15), (1.05, 0.24), (1.12, 0.12)], 8, (0, 0, 0)))
    for angle, axis, r in ((0.0, "X", 0.72), (math.pi / 2, "X", 0.7), (0.9, "Y", 0.66), (-1.1, "X", 0.6)):
        ring = tube([(Vector((math.cos(math.tau * i / 20) * r, math.sin(math.tau * i / 20) * r, 0)), 0.035) for i in range(21)], 4)
        add(turned(ring, angle, axis, (0, 0, 1.8)), GOLD, 0.0, 0.0)
    add(tube([(Vector((-0.4, 0.1, 1.05)), 0.02), (Vector((0.42, -0.1, 2.58)), 0.02)], 4), IRON, 0.0, 0.0)
    for r, spot in ((0.2, (0, 0, 1.8)), (0.08, (0.45, 0.2, 1.7)), (0.06, (-0.3, -0.3, 2.0))):
        ball = bmesh.new()
        bmesh.ops.create_icosphere(ball, subdivisions=2, radius=r)
        place(ball, spot)
        add(ball, FLAME if r > 0.1 else (0.6, 0.72, 0.95), 0.0, 0.0)
    finish(name)


def shrine(name):
    begin()
    add(box((1.1, 1.0, 0.2), (0, 0, 0.1)))
    body = box((0.84, 0.72, 1.4), (0, 0, 0.88), 0.05)
    add(cut(body, slab(lancet(0.52, 0.86, 0.46, 6), 0.7, (0, -0.4, 0.62), 0.0)))
    for side in (-1, 1):
        roof = slab([(-0.05, 0), (0.05, 0), (0.05, 0.86), (-0.05, 0.86)], 0.98, (0, 0, 0), 0.02)
        place(roof, (side * 0.6, 0, 1.46), 0.0, -side * 0.72)
        add(roof, (0.36, 0.37, 0.46), 0.6)
    add(slab([(-0.42, 0), (0.42, 0), (0, 0.5)], 0.7, (0, 0, 1.56), 0.0))
    add(slab(cross_outline(0.26, 0.42, 0.06, 0.27), 0.07, (0, 0, 2.1), 0.0), IRON, 0.0, 0.0)
    candle(0, -0.12, 0.62, 0.3, 0.07)
    candle(-0.16, -0.2, 0.62, 0.14, 0.05)
    finish(name)


def altar(name):
    begin()
    add(box((1.9, 1.3, 0.16), (0, 0, 0.08)))
    add(box((1.4, 0.8, 0.62), (0, 0, 0.45), 0.05))
    add(box((1.66, 1.0, 0.13), (0, 0, 0.82), 0.04), PALE, 0.4)
    cloth = [(-0.3, 0), (0.3, 0), (0.3, 0.5), (-0.3, 0.5)]
    add(slab(cloth, 0.04, (0, -0.52, 0.4), 0.0), WINE, 0.0, 0.01)
    add(box((0.6, 1.03, 0.03), (0, 0, 0.9), 0.0), WINE, 0.0, 0.0)
    for side in (-1, 1):
        add(box((0.26, 0.36, 0.05), (side * 0.13, -0.05, 0.95), 0.01, 0.0, side * 0.14), WAX, 0.0, 0.0)
        candle(side * 0.62, 0.1, 0.89, 0.4, 0.06)
        candle(side * 0.45, 0.24, 0.89, 0.24, 0.06)
    finish(name)


def chest(name):
    begin()
    add(box((1.6, 1.0, 0.66), (0, 0, 0.36), 0.03), TIMBER, 0.1)
    lid = slab([(-0.5, 0), (0.5, 0), (0.46, 0.22), (0.26, 0.4), (-0.26, 0.4), (-0.46, 0.22)], 1.6, (0, 0, 0), 0.02)
    add(turned(lid, math.pi / 2, "Z", (0, 0, 0.72)), TIMBER, 0.1)
    for x in (-0.62, 0.0, 0.62):
        add(box((0.14, 1.06, 0.7), (x, 0, 0.36), 0.02), GOLD, 0.0, 0.0)
        band = slab([(-0.53, 0), (0.53, 0), (0.49, 0.24), (0.27, 0.44), (-0.27, 0.44), (-0.49, 0.24)], 0.14, (0, 0, 0), 0.01)
        add(turned(band, math.pi / 2, "Z", (x, 0, 0.72)), GOLD, 0.0, 0.0)
    add(box((1.66, 1.05, 0.09), (0, 0, 0.7), 0.02), GOLD, 0.0, 0.0)
    add(box((0.3, 0.1, 0.34), (0, -0.55, 0.68), 0.03), GOLD, 0.0, 0.0)
    add(box((0.06, 0.04, 0.12), (0, -0.61, 0.66), 0.0), (0.1, 0.08, 0.09), 0.0, 0.0)
    finish(name, 0.7, 700)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    headstone("goth_stone_a", 0.92, 1.4, 0.75, 0.04)
    headstone("goth_stone_b", 0.84, 1.2, 0.72, -0.09, True)
    celtic("goth_cross")
    mourner("goth_mourner")
    obelisk("goth_obelisk")
    tomb("goth_tomb")
    fence("goth_fence")
    fence("goth_fence_plain", (), False)
    fence("goth_fence_broken", (4, 5, 6))
    ruin("goth_ruin")
    chapel("goth_chapel")
    tree("goth_tree_a", 11, 4.6)
    tree("goth_tree_b", 27, 3.6)
    for name, kind in (("goth_wall", "plain"), ("goth_wall_blind", "blind"), ("goth_wall_window", "window"), ("goth_wall_broken", "broken"), ("goth_wall_cracked", "cracked"), ("goth_wall_gate", "gate"), ("goth_wall_king", "king")):
        wall(name, kind)
    rail("goth_rail", False)
    rail("goth_rail_post", True)
    pillar("goth_pillar", "")
    pillar("goth_pillar_rich", "rich")
    pillar("goth_pier", "pier")
    stump("goth_stump")
    rubble("goth_rubble")
    barrel("goth_barrel", "one")
    barrel("goth_barrels", "stack")
    barrel("goth_keg", "keg")
    crates("goth_crates")
    bed("goth_bed")
    table("goth_table")
    pew("goth_pew")
    coffin("goth_coffin")
    candles("goth_candles")
    candle_group("goth_candle")
    lamp("goth_lamp")
    lantern("goth_lantern")
    brazier("goth_brazier")
    skull("goth_skull")
    skull("goth_skull_candle", True)
    skull_heap("goth_skulls")
    skull_post("goth_skull_post")
    ribs("goth_ribs", False)
    ribs("goth_ribs_big", True)
    pumpkin("goth_pumpkin", False)
    pumpkin("goth_pumpkin_face", True)
    weeping("goth_weep_a", 5, 5.4, [(0.72, 0.34, 0.16), (0.6, 0.25, 0.14), (0.8, 0.46, 0.2)])
    weeping("goth_weep_b", 9, 5.0, [(0.78, 0.6, 0.26), (0.66, 0.46, 0.2), (0.84, 0.7, 0.36)])
    gallows("goth_gallows")
    house("goth_house")
    cage("goth_cage")
    anvil("goth_anvil")
    sphere("goth_sphere")
    shrine("goth_shrine")
    altar("goth_altar")
    chest("goth_chest")
    print("PROPS DONE")
