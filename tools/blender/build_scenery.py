"""The scenery models: boulders, grass, flowers, pipes, boilers, chimneys, towers, lamps, cogs and airships.

Built with the parts in steam_parts.py and exported by build_assets.py. Blender Z is up (Godot Y). Sizes are the
size the game uses at scale 1, so the game only scales them a little.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

import steam_parts as sp


def _bm():
    return bmesh.new()


def build_rock(out, export):
    """A lumpy unit boulder (radius 1), 9,000 triangles."""
    sp.start()
    m = sp.mats()
    rock = sp.material("Rock", (0.3, 0.29, 0.27), metallic=0.0, roughness=0.92)
    bm = _bm()
    made = sp.lathe(bm, sp.sphere_sections(1.0, 48), 96)
    for v in made:
        d = v.co.normalized()
        bump = 1.0 + 0.22 * noise.noise(d * 2.0) + 0.07 * noise.noise(d * 9.0) + 0.02 * noise.noise(d * 30.0)
        v.co = d * bump
    sp.finish_part("Rock", bm, rock)
    sp.report("rock")
    export(os.path.join(out, "rock.glb"))


def build_band(out, export):
    """A brass strap with a bolt and washer on top, for a unit boulder."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.torus(bm, (0, 0, 0.15), 1.0, 0.07, "Z", 96, 20, scale=(1.0, 1.0, 1.0))
    sp.torus(bm, (0, 0, 0.15), 1.0, 0.045, "Z", 96, 12)
    sp.lathe(bm, sp.rod(0.4, 0.07, 0.02, 8), 64, (0, 0, 0.83))
    # Hex bolt head.
    sp.lathe(bm, sp.rod(0.22, 0.2, 0.03, 6), 6, (0, 0, 0.9))
    sp.finish_part("Brass", bm, m["brass"])
    sp.report("band")
    export(os.path.join(out, "band.glb"))


def build_tuft(out, export):
    """A clump of curved, pointed blades of grass, 0.25 m high."""
    sp.start()
    green = sp.material("Grass", (0.9, 0.9, 0.9), metallic=0.0, roughness=0.8)
    rng = random.Random(3)
    bm = _bm()
    steps = 14
    for _ in range(15):
        yaw = rng.random() * math.tau
        out_v = Vector((math.cos(yaw), math.sin(yaw), 0))
        side = Vector((-out_v.y, out_v.x, 0))
        h = rng.uniform(0.12, 0.27)
        lean = rng.uniform(0.04, 0.17)
        half = rng.uniform(0.010, 0.019)
        root = out_v * rng.uniform(0.0, 0.05)
        rows = []
        for s in range(steps + 1):
            t = s / steps
            c = root + out_v * (lean * t * t) + Vector((0, 0, h * t))
            w = half * (1.0 - t * t)
            rows.append((bm.verts.new(c - side * w), bm.verts.new(c + side * w)))
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[0], a[1], b[1], b[0]))
    sp.finish_part("Tuft", bm, green)
    sp.report("tuft")
    export(os.path.join(out, "tuft.glb"))


def build_flower(out, export):
    """A flower 0.25 m high: Stem, Middle and white Petals (the game tints the petals)."""
    sp.start()
    leaf = sp.material("Stem", (0.25, 0.55, 0.2), roughness=0.7)
    yellow = sp.material("Middle", (1.0, 0.8, 0.2), roughness=0.5)
    white = sp.material("Petal", (1.0, 1.0, 1.0), roughness=0.5)
    bm = _bm()
    sp.lathe(bm, sp.rod(0.006, 0.2, 0.002, 6), 24, (0, 0, 0.0))
    sp.lathe(bm, sp.rod(0.02, 0.006, 0.002, 6), 32, (0.0, 0.03, 0.1), "X", (1.0, 3.0, 1.0))
    sp.lathe(bm, sp.rod(0.02, 0.006, 0.002, 6), 32, (0.0, -0.03, 0.07), "X", (1.0, 3.0, 1.0))
    sp.finish_part("Stem", bm, leaf)
    bm = _bm()
    sp.lathe(bm, sp.sphere_sections(0.022, 24), 48, (0, 0, 0.205), "Z", (1, 1, 0.9))
    sp.finish_part("Middle", bm, yellow)
    bm = _bm()
    for p in range(8):
        a = math.tau * p / 8
        verts = sp.lathe(bm, sp.sphere_sections(1.0, 12), 24, (0.04, 0, 0.2), "Z", (0.03, 0.014, 0.008))
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(a, 3, "Z"), verts=verts)
    sp.finish_part("Petals", bm, white)
    sp.report("flower")
    export(os.path.join(out, "flower.glb"))


def build_pipe(out, export):
    """A copper pipe body, radius 1 and 3 m long along Z, with welded seams. Stacked and scaled by the game."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.lathe(bm, [[(1.0, -1.5), (1.0, 1.5)]], 192)
    sp.torus(bm, (0, 0, -1.5), 1.0, 0.035, "Z", 192, 12)
    sp.torus(bm, (0, 0, 0.0), 1.0, 0.03, "Z", 192, 12)
    sp.torus(bm, (0, 0, 1.5), 1.0, 0.035, "Z", 192, 12)
    sp.finish_part("Pipe", bm, m["copper"])
    sp.report("pipe")
    export(os.path.join(out, "pipe.glb"))


def build_collar(out, export):
    """A bolted brass collar to go round a pipe of radius 1: ring 0.3 m high, outer radius 1.25."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.lathe(bm, [[(1.25, -0.15), (1.25, 0.15)], [(1.25, 0.15), (1.0, 0.15)], [(1.0, -0.15), (1.25, -0.15)],
                  [(1.0, 0.15), (1.0, -0.15)]], 128)
    sp.rivet_ring(bm, (0, 0, 0.15), 1.125, 28, 0.05, "Z", 0.0, 12, 6)
    sp.rivet_ring(bm, (0, 0, -0.15), 1.125, 28, 0.05, "Z", 0.0, 12, 6)
    sp.torus(bm, (0, 0, 0), 1.25, 0.03, "Z", 128, 8)
    sp.finish_part("Collar", bm, m["brass"], smooth=True)
    sp.report("collar")
    export(os.path.join(out, "collar.glb"))


def build_flange(out, export):
    """A foot plate of radius 1, 0.4 m high, with 20 bolts."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.lathe(bm, sp.rod(1.0, 0.4, 0.04, 12), 192, (0, 0, -0.2))
    sp.rivet_ring(bm, (0, 0, 0.2), 0.82, 20, 0.05, "Z", 0.0, 12, 6)
    sp.torus(bm, (0, 0, 0.2), 0.55, 0.04, "Z", 160, 16)
    sp.finish_part("Flange", bm, m["iron"])
    sp.report("flange")
    export(os.path.join(out, "flange.glb"))


def build_cog(out, export):
    """A brass cog of radius 1, 0.2 m thick, its axle along Z (Godot Y): teeth, rim, spokes, hub and rivets."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.gear(bm, (0, 0, 0), "Z", 28, 1.0, 0.86, 0.2)
    sp.finish_part("Teeth", bm, m["brass"], smooth=False)
    bm = _bm()
    sp.torus(bm, (0, 0, 0.0), 0.8, 0.05, "Z", 160, 20, scale=(1, 1, 1.4))
    for k in range(6):
        a = math.tau * k / 6
        sp.block(bm, (math.cos(a) * 0.4, math.sin(a) * 0.4, 0), (0.8, 0.1, 0.1), 0.0)
    sp.lathe(bm, sp.rod(0.18, 0.28, 0.04, 10), 128, (0, 0, -0.14))
    sp.rivet_ring(bm, (0, 0, 0.1), 0.93, 28, 0.025, "Z", 0.0, 16, 8)
    sp.finish_part("Rim", bm, m["steel"], bevel=(0.01, 3))
    sp.report("cog")
    export(os.path.join(out, "cog.glb"))


def build_boiler(out, export):
    """A copper boiler tank, 2.5 m radius and 12.7 m high with the stack, on an iron plinth."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.lathe(bm, sp.rod(2.9, 1.2, 0.15, 10), 192)
    sp.finish_part("Plinth", bm, m["iron"])
    bm = _bm()
    dome = sp.arc(0.0, 10.2, 2.5, 0.0, math.pi / 2, 56)
    sp.lathe(bm, [[(0.0, 1.2), (2.5, 1.2)], [(2.5, 1.2), (2.5, 10.2)], dome], 192)
    sp.finish_part("Tank", bm, m["copper"])
    bm = _bm()
    for k in range(4):
        z = 1.2 + 9.0 * (k + 0.5) / 4
        sp.torus(bm, (0, 0, z), 2.5, 0.13, "Z", 192, 24)
        sp.rivet_ring(bm, (0, 0, z + 0.32), 2.5, 56, 0.06, "Z", 0.0, 16, 8)
        sp.rivet_ring(bm, (0, 0, z - 0.32), 2.5, 56, 0.06, "Z", 0.0, 16, 8)
    sp.lathe(bm, sp.rod(0.26, 1.6, 0.05, 10), 96, (0, 0, 12.6))
    sp.lathe(bm, sp.rod(0.4, 0.2, 0.05, 10), 96, (0, 0, 14.15))
    # Gauge with a glowing face on the -Y side.
    sp.torus(bm, (0, -2.5, 6.0), 0.5, 0.07, "Y", 96, 20)
    sp.finish_part("Brass", bm, m["brass"])
    bm = _bm()
    sp.lathe(bm, sp.rod(0.46, 0.05, 0.0, 4), 96, (0, -2.53, 6.0), "Y")
    sp.finish_part("Gauge", bm, m["cyan"])
    bm = _bm()
    sp.tube(bm, [(2.4, 0.0, 9.0), (3.3, 0.0, 9.0), (3.3, 0.0, 1.2), (3.3, 0.0, 0.0)], 0.22, 60, 48)
    sp.finish_part("Pipe", bm, m["copper"])
    sp.report("boiler")
    export(os.path.join(out, "boiler.glb"))


def build_chimney(out, export):
    """A tall tapering brick chimney, 15 m, with brass bands and an iron cap."""
    sp.start()
    m = sp.mats()
    brick = sp.material("Brick", (0.32, 0.18, 0.13), metallic=0.0, roughness=0.9)
    bm = _bm()
    sp.lathe(bm, [[(0.0, 0.0), (1.7, 0.0)], [(1.7, 0.0), (0.95, 15.0)], [(0.95, 15.0), (0.0, 15.0)]], 192)
    sp.finish_part("Brick", bm, brick)
    bm = _bm()
    for k in (1, 2, 3):
        z = 15.0 * k / 4
        r = 1.7 - 0.75 * z / 15.0
        sp.torus(bm, (0, 0, z), r + 0.02, 0.12, "Z", 160, 24)
        sp.rivet_ring(bm, (0, 0, z + 0.25), r + 0.04, 40, 0.05, "Z", 0.0, 16, 8)
    sp.finish_part("Brass", bm, m["brass"])
    bm = _bm()
    sp.lathe(bm, sp.rod(1.1, 0.5, 0.1, 10), 160, (0, 0, 15.0))
    sp.lathe(bm, sp.rod(1.8, 0.8, 0.1, 10), 160, (0, 0, -0.0))
    sp.finish_part("Iron", bm, m["iron"])
    sp.report("chimney")
    export(os.path.join(out, "chimney.glb"))


def build_tower(out, export):
    """The iron shaft of a gear tower, 16 m, with brass platforms every 3 m. The game puts cogs on it."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    sp.lathe(bm, sp.rod(0.4, 16.0, 0.08, 10), 128)
    sp.lathe(bm, sp.rod(1.2, 0.6, 0.1, 10), 128)
    sp.finish_part("Shaft", bm, m["iron"])
    bm = _bm()
    for k in range(5):
        z = 2.0 + 3.0 * k
        sp.lathe(bm, sp.rod(0.7, 0.2, 0.05, 8), 128, (0, 0, z - 0.35))
        sp.lathe(bm, sp.rod(0.7, 0.2, 0.05, 8), 128, (0, 0, z + 0.15))
        sp.rivet_ring(bm, (0, 0, z + 0.35), 0.55, 16, 0.05, "Z", 0.0, 16, 8)
    sp.finish_part("Collars", bm, m["brass"])
    sp.report("tower")
    export(os.path.join(out, "tower.glb"))


def build_pipes(out, export):
    """A pipe run: two fat pipes 11 m long that turn up in an elbow and rise 7 m (x from -5.5 to 5.5)."""
    sp.start()
    m = sp.mats()
    bm = _bm()
    bb = _bm()
    for k in range(2):
        y = 1.4 * k
        sp.lathe(bm, sp.rod(0.55, 11.0, 0.02, 4), 128, (-5.5, y, 0.55), "X")
        sp.ball_at(bm, (5.5, y, 0.55), 0.62, 96, 48)
        sp.lathe(bm, sp.rod(0.55, 7.0, 0.02, 4), 128, (5.5, y, 0.55))
        for j in range(4):
            sp.torus(bb, (-5.5 + 11.0 * (j + 0.5) / 4, y, 0.55), 0.62, 0.1, "X", 128, 24)
            sp.rivet_ring(bb, (-5.5 + 11.0 * (j + 0.5) / 4 + 0.18, y, 0.55), 0.62, 32, 0.05, "X", 0.0, 16, 8)
        sp.torus(bb, (5.5, y, 4.0), 0.62, 0.1, "Z", 128, 24)
        sp.torus(bb, (5.5, y, 7.0), 0.62, 0.1, "Z", 128, 24)
    sp.finish_part("Pipes", bm, m["copper"])
    sp.finish_part("Collars", bb, m["brass"])
    sp.report("pipes")
    export(os.path.join(out, "pipes.glb"))


def build_lamp(out, export):
    """A lamp post, 11 m, with a glass bulb in a brass cage at the top (bulb centre at z = 11.2)."""
    sp.start()
    m = sp.mats()
    glow = sp.material("Bulb", (1.0, 0.75, 0.35), emission=(1.0, 0.65, 0.25), strength=3.0)
    bm = _bm()
    sp.lathe(bm, sp.rod(0.18, 11.0, 0.03, 8), 128)
    sp.lathe(bm, sp.rod(0.5, 0.35, 0.08, 10), 128)
    sp.finish_part("Post", bm, m["iron"])
    bm = _bm()
    for z in (1.5, 4.0, 7.0, 10.0):
        sp.torus(bm, (0, 0, z), 0.2, 0.06, "Z", 96, 20)
    sp.lathe(bm, sp.rod(0.45, 0.12, 0.03, 8), 96, (0, 0, 10.75))
    sp.lathe(bm, [[(0.0, 11.75), (0.5, 11.75)], [(0.5, 11.75), (0.0, 12.2)]], 96)
    for k in range(8):
        a = math.tau * k / 8
        sp.lathe(bm, sp.rod(0.03, 1.0, 0.01, 4), 24, (math.cos(a) * 0.36, math.sin(a) * 0.36, 10.8))
    sp.finish_part("Cage", bm, m["brass"])
    bm = _bm()
    sp.lathe(bm, sp.sphere_sections(0.32, 48), 96, (0, 0, 11.2))
    sp.finish_part("Bulb", bm, glow)
    sp.report("lamp")
    export(os.path.join(out, "lamp.glb"))


def build_airship(out, export):
    """A brass airship, long axis X, 18 m long: fabric balloon with ribs and bands, gondola, fins and a propeller."""
    sp.start()
    m = sp.mats()
    fabric = sp.material("Fabric", (0.82, 0.72, 0.52), metallic=0.1, roughness=0.6)
    bm = _bm()
    sp.lathe(bm, sp.sphere_sections(1.0, 64), 160, (0, 0, 0), "X", (3.4, 3.4, 9.0))
    sp.finish_part("Balloon", bm, fabric)
    bm = _bm()
    for k in range(10):
        x = -7.2 + k * 1.6
        f = math.sqrt(max(1.0 - (x / 9.0) ** 2, 0.01))
        sp.torus(bm, (x, 0, 0), 3.4 * f + 0.03, 0.09 if k % 3 == 0 else 0.05, "X", 128, 16)
    sp.finish_part("Bands", bm, m["brass"])
    bm = _bm()
    sp.block(bm, (0, 0, -4.6), (4.5, 1.6, 1.3))
    for sx in (-1.4, 1.4):
        for sy in (-0.5, 0.5):
            sp.lathe(bm, sp.rod(0.06, 1.5, 0.01, 4), 24, (sx, sy, -4.0))
    sp.finish_part("Gondola", bm, m["wood"], bevel=(0.1, 6))
    bm = _bm()
    sp.block(bm, (-8.4, 0, 0), (2.2, 0.2, 3.6))
    sp.block(bm, (-8.4, 0, 0), (2.2, 3.6, 0.2))
    sp.finish_part("Fins", bm, m["copper"], bevel=(0.03, 4))
    bm = _bm()
    sp.lathe(bm, sp.rod(0.12, 0.4, 0.03, 6), 48, (-2.6, 1.2, -4.6), "Y")
    for k in range(3):
        sp.block(bm, (-2.6, 1.3, -4.6), (0.1, 0.06, 2.4), math.tau * k / 3)
    sp.finish_part("Propeller", bm, m["steel"])
    sp.report("airship")
    export(os.path.join(out, "airship.glb"))


def build_all(out, export):
    for fn in (build_rock, build_band, build_tuft, build_flower, build_pipe, build_collar, build_flange, build_cog,
               build_boiler, build_chimney, build_tower, build_pipes, build_lamp, build_airship):
        fn(out, export)
