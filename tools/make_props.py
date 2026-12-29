"""Builds the gothic props of the graveyard with Blender as a Python module (pip install bpy).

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
    finish(name)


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
    finish(name, 0.5)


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
    print("PROPS DONE")
