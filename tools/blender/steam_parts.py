"""Building blocks for the detailed steampunk models (used by build_assets.py).

Parts are built into a bmesh and turned into one object per material with finish_part(). Revolved parts are made
of "sections": lists of (radius, height) points. Every section has its own vertices, so the edge between two
sections is a hard edge and each section is shaded smooth.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

TAU = 2.0 * math.pi
# Scales the number of segments everywhere; the triangle budgets in tests/test_assets.gd are for 1.0.
QUALITY = 1.0
# Triangles made since start(); printed by report() so a model can be checked against its budget.
TRIANGLES = [0]


def seg(n):
    return max(int(n * QUALITY), 6)


def start():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    TRIANGLES[0] = 0


def report(name):
    print("TRIANGLES %s %d" % (name, TRIANGLES[0]))


def material(name, color, metallic=0.0, roughness=0.5, emission=None, strength=3.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    m.diffuse_color = (*color, 1.0)
    return m


BRASS = (0.80, 0.55, 0.16)
COPPER = (0.72, 0.36, 0.19)
IRON = (0.10, 0.10, 0.11)
STEEL = (0.45, 0.47, 0.50)
VERDIGRIS = (0.25, 0.55, 0.45)


def mats():
    """The materials every model shares. 'brass' is called CannonBody: the game tints that one for other cannons."""
    return {
        "brass": material("CannonBody", BRASS, metallic=0.95, roughness=0.28),
        "copper": material("Copper", COPPER, metallic=0.95, roughness=0.32),
        "iron": material("DarkIron", IRON, metallic=0.85, roughness=0.5),
        "steel": material("Steel", STEEL, metallic=0.9, roughness=0.35),
        "glow": material("Glow", (1.0, 0.5, 0.1), emission=(1.0, 0.45, 0.08)),
        "cyan": material("Lens", (0.1, 0.85, 1.0), emission=(0.1, 0.85, 1.0)),
        "wood": material("Wood", (0.30, 0.17, 0.08), metallic=0.0, roughness=0.7),
        "green": material("Verdigris", VERDIGRIS, metallic=0.7, roughness=0.5),
    }


def _place(bm, verts, center, axis, scale, rot_x=0.0):
    if scale != (1, 1, 1):
        bmesh.ops.scale(bm, vec=Vector(scale), verts=verts)
    if axis == "Y":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(-math.pi / 2, 3, "X"), verts=verts)
    elif axis == "X":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"), verts=verts)
    if rot_x:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(rot_x, 3, "X"), verts=verts)
    bmesh.ops.translate(bm, vec=Vector(center), verts=verts)


def lathe(bm, sections, segments=96, center=(0, 0, 0), axis="Z", scale=(1, 1, 1), closed=False):
    """Revolves sections about the axis. A profile goes from the bottom, up the outside, to the top, so that the
    faces point outward. A radius of 0 is a pole. `closed` joins the last point of a section to its first."""
    segments = seg(segments)
    made = []
    for pts in sections:
        rings = []
        for r, h in pts:
            if r < 1e-7:
                rings.append([bm.verts.new((0.0, 0.0, h))])
            else:
                rings.append([bm.verts.new((r * math.cos(TAU * k / segments), r * math.sin(TAU * k / segments), h))
                              for k in range(segments)])
        made += [v for ring in rings for v in ring]
        pairs = list(zip(rings, rings[1:]))
        if closed:
            pairs.append((rings[-1], rings[0]))
        for a, b in pairs:
            for k in range(segments):
                k2 = (k + 1) % segments
                if len(a) == 1:
                    bm.faces.new((a[0], b[k2], b[k]))
                elif len(b) == 1:
                    bm.faces.new((a[k], a[k2], b[0]))
                else:
                    bm.faces.new((a[k], a[k2], b[k2], b[k]))
    _place(bm, made, center, axis, scale)
    return made


def arc(cx, cz, radius, a0, a1, n):
    """Points (r, h) on an arc around (cx, cz) from angle a0 to a1 (radians; 0 points outward, pi/2 up)."""
    return [(cx + radius * math.cos(a0 + (a1 - a0) * i / n), cz + radius * math.sin(a0 + (a1 - a0) * i / n))
            for i in range(n + 1)]


def sphere_sections(radius, rings=64):
    return [[(max(radius * math.sin(math.pi * i / rings), 0.0), -radius * math.cos(math.pi * i / rings))
             for i in range(rings + 1)]]


def rod(radius, length, round_r=0.0, n=8):
    """Sections of a cylinder from z = 0 to `length`, flat ends and rounded edges (`round_r`)."""
    r = min(round_r, radius * 0.9, length * 0.45)
    if r <= 0:
        return [[(0.0, 0.0), (radius, 0.0)], [(radius, 0.0), (radius, length)], [(radius, length), (0.0, length)]]
    bottom = [(0.0, 0.0), (radius - r, 0.0)] + arc(radius - r, r, r, -math.pi / 2, 0.0, n)[1:]
    side = [(radius, r), (radius, length - r)]
    top = arc(radius - r, length - r, r, 0.0, math.pi / 2, n)[:-1] + [(radius - r, length), (0.0, length)]
    return [bottom, side, top]


def torus(bm, center, major, minor, axis="Z", major_seg=64, minor_seg=24, scale=(1, 1, 1)):
    prof = [(major + minor * math.cos(TAU * i / seg(minor_seg)), minor * math.sin(TAU * i / seg(minor_seg)))
            for i in range(seg(minor_seg))]
    return lathe(bm, [prof], major_seg, center, axis, scale, closed=True)


def ball_at(bm, center, radius, u=12, v=6, scale=(1, 1, 1)):
    sec = [[(max(radius * math.sin(math.pi * i / v), 0.0), -radius * math.cos(math.pi * i / v)) for i in range(v + 1)]]
    return lathe(bm, sec, u, center, "Z", scale)


def rivet_ring(bm, center, radius, count, size, axis="Z", offset_h=0.0, u=12, v=6):
    """Rivets around a circle of `radius` about the given axis."""
    for k in range(seg(count)):
        a = TAU * k / seg(count)
        local = Vector((radius * math.cos(a), radius * math.sin(a), offset_h))
        if axis == "Y":
            local = Matrix.Rotation(-math.pi / 2, 3, "X") @ local
        elif axis == "X":
            local = Matrix.Rotation(math.pi / 2, 3, "Y") @ local
        ball_at(bm, Vector(center) + local, size, u, v)


def rivet_line(bm, start, end, count, size, u=12, v=6):
    a, b = Vector(start), Vector(end)
    for k in range(seg(count)):
        ball_at(bm, a.lerp(b, k / max(seg(count) - 1, 1)), size, u, v)


def block(bm, center, size, rot_x=0.0):
    ret = bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=ret["verts"])
    _place(bm, ret["verts"], center, "Z", (1, 1, 1), rot_x)
    return ret["verts"]


def gear(bm, center, axis, teeth, r_out, r_in, thick):
    """A toothed wheel (flat shaded) centred on `center`, its axle along `axis`."""
    teeth = seg(teeth)
    n = teeth * 4
    pts = []
    for i in range(n):
        a = TAU * i / n
        r = r_out if i % 4 in (1, 2) else r_in
        pts.append((r * math.cos(a), r * math.sin(a)))
    bottom = [bm.verts.new((x, y, -thick / 2)) for x, y in pts]
    top = [bm.verts.new((x, y, thick / 2)) for x, y in pts]
    bm.faces.new(list(reversed(bottom)))
    bm.faces.new(top)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bottom[i], bottom[j], top[j], top[i]))
    _place(bm, bottom + top, center, axis, (1, 1, 1))


def tube(bm, points, radius, rings_per_m=80, sides=24):
    """A pipe along the polyline `points`, corners rounded off, with flat ends."""
    path = []
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        n = max(int((b - a).length * rings_per_m * QUALITY), 2)
        for i in range(n):
            path.append(a.lerp(b, i / n))
    path.append(Vector(points[-1]))
    for _ in range(8):
        path = [path[0]] + [(path[i - 1] + path[i] * 2 + path[i + 1]) / 4 for i in range(1, len(path) - 1)] + [path[-1]]
    sides = seg(sides)
    rings = []
    for i, p in enumerate(path):
        t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        up = Vector((0, 0, 1)) if abs(t.z) < 0.9 else Vector((1, 0, 0))
        n1 = t.cross(up).normalized()
        n2 = t.cross(n1).normalized()
        rings.append([bm.verts.new(p + (n1 * math.cos(TAU * k / sides) + n2 * math.sin(TAU * k / sides)) * radius)
                      for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            k2 = (k + 1) % sides
            bm.faces.new((a[k], a[k2], b[k2], b[k]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def finish_part(name, bm, mat, location=(0, 0, 0), parent=None, bevel=None, smooth=True):
    """Turns the bmesh into an object. `bevel` = (width, segments) adds a bevel modifier, applied on export."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    count = sum(len(p.vertices) - 2 for p in mesh.polygons)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = smooth
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    if bevel:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel[0]
        mod.segments = bevel[1]
        mod.limit_method = "ANGLE"
        mod.harden_normals = True
        ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        count = sum(len(p.vertices) - 2 for p in ev.to_mesh().polygons)
    TRIANGLES[0] += count
    return obj


def empty(name, location=(0, 0, 0), parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj
