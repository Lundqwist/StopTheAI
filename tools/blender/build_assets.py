"""Builds the game models and exports them as .glb files for Godot.

Run with:  blender --background --python tools/blender/build_assets.py -- --out assets/models

Models are built in Godot's layout so they drop straight into the scenes:
Blender (x, y, z) becomes Godot (x, z, -y) on export. So Blender +X is Godot +X (the direction the
runner walks), Blender +Z is up, and Blender +Y is Godot -Z (the way the cannon barrel points).
Every model is centred on its own origin, like the collision shapes in the scenes.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import steam_parts as sp


# ---------------------------------------------------------------- helpers

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, metallic=0.0, roughness=0.5, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 2.0
    m.diffuse_color = (*color, 1.0)
    return m


def _finish(name, bm, mat, location, parent=None):
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    bpy.context.scene.collection.objects.link(obj)
    if parent is not None:
        obj.parent = parent
    return obj


def box(name, size, center, mat, offset=(0, 0, 0), parent=None):
    """Box of `size` whose mesh is shifted by `offset` from the object origin at `center`."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(offset), verts=bm.verts)
    obj = _finish(name, bm, mat, center, parent)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return obj


def sphere(name, radius, center, mat, scale=(1, 1, 1), offset=(0, 0, 0), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=radius)
    bmesh.ops.scale(bm, vec=Vector(scale), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(offset), verts=bm.verts)
    return _finish(name, bm, mat, center, parent)


def cylinder(name, radius, depth, center, mat, axis="Z", offset=(0, 0, 0), parent=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=32,
                          radius1=radius, radius2=radius, depth=depth)
    if axis == "Y":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "X"), verts=bm.verts)
    elif axis == "X":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(90), 3, "Y"), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(offset), verts=bm.verts)
    return _finish(name, bm, mat, center, parent)


def export(path, animations=False):
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_animations=animations,
        export_animation_mode="ACTIVE_ACTIONS",
        export_cameras=False,
        export_lights=False,
    )
    print("exported", path)


# ---------------------------------------------------------------- models

def build_platform(out):
    reset_scene()
    steel = material("PlatformSteel", (0.55, 0.58, 0.65), metallic=0.3, roughness=0.55)
    seam = material("PlatformSeam", (0.32, 0.34, 0.40), metallic=0.3, roughness=0.6)
    trim = material("EdgeTrim", (0.95, 0.75, 0.10), roughness=0.4)
    start = material("StartPad", (0.20, 0.45, 0.85), roughness=0.5)
    finish = material("FinishPad", (0.20, 0.75, 0.35), roughness=0.5)

    top = 0.25
    box("Deck", (20.0, 4.0, 0.5), (0, 0, 0), steel)
    # Panel seams every 2 m.
    for i in range(1, 10):
        x = -10.0 + 2.0 * i
        box("Seam%d" % i, (0.05, 3.7, 0.006), (x, 0, top + 0.003), seam)
    # Yellow edge trim along both long edges, slightly raised.
    for side, y in (("L", 1.94), ("R", -1.94)):
        box("Trim" + side, (20.0, 0.12, 0.05), (0, y, top + 0.025), trim)
    # Start and finish pads.
    box("StartPad", (1.8, 3.6, 0.008), (-9.0, 0, top + 0.004), start)
    box("FinishPad", (1.8, 3.6, 0.008), (9.0, 0, top + 0.004), finish)
    export(os.path.join(out, "platform.glb"))


def new_bm():
    return bmesh.new()


def build_ball(out):
    """Riveted iron ball, a brass band round the middle and a glowing seam across it. 0.3 m wide."""
    sp.start()
    m = sp.mats()
    r = 0.14
    bm = new_bm()
    sp.lathe(bm, sp.sphere_sections(r, 64), 128)
    sp.finish_part("Iron", bm, m["iron"])
    bm = new_bm()
    sp.torus(bm, (0, 0, 0), r, 0.010, "Z", 128, 24)
    sp.torus(bm, (0, 0, 0), r, 0.008, "Z", 128, 24)
    sp.rivet_ring(bm, (0, 0, 0), r, 24, 0.0075, "Z", 0.027, 16, 8)
    sp.rivet_ring(bm, (0, 0, 0), r, 24, 0.0075, "Z", -0.027, 16, 8)
    sp.finish_part("Band", bm, m["brass"])
    bm = new_bm()
    sp.torus(bm, (0, 0, 0), r, 0.006, "X", 128, 24)
    sp.finish_part("Seam", bm, m["glow"])
    sp.report("ball")
    export(os.path.join(out, "ball.glb"))


def build_shell(out):
    """The mortar shell: a spiked iron sea mine with brass bands and a burning fuse. About 0.54 m wide."""
    sp.start()
    m = sp.mats()
    r = 0.245
    bm = new_bm()
    sp.lathe(bm, sp.sphere_sections(r, 64), 128)
    sp.finish_part("Iron", bm, m["iron"])
    bm = new_bm()
    sp.torus(bm, (0, 0, 0), r, 0.02, "Z", 128, 24)
    sp.torus(bm, (0, 0, 0), r, 0.016, "X", 128, 24)
    sp.torus(bm, (0, 0, 0), r, 0.016, "Y", 128, 24)
    sp.lathe(bm, sp.rod(0.05, 0.1, 0.012, 12), 48, (0, 0, r - 0.01))
    sp.finish_part("Brass", bm, m["brass"])
    bm = new_bm()
    for k in range(12):
        a = sp.TAU * k / 12
        for h in (-0.12, 0.0, 0.12):
            c = math.sqrt(max(r * r - h * h, 0.0))
            p = Vector((c * math.cos(a + 0.5 * (h != 0)), c * math.sin(a + 0.5 * (h != 0)), h))
            sp.ball_at(bm, p * 1.0, 0.018, 16, 8)
    sp.finish_part("Studs", bm, m["steel"])
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.012, 0.1, 0.004, 8), 32, (0, 0, r + 0.08))
    sp.ball_at(bm, (0, 0, r + 0.19), 0.03, 40, 20)
    sp.finish_part("Fuse", bm, m["glow"])
    sp.report("shell")
    export(os.path.join(out, "shell.glb"))


def build_cannon(out):
    """Brass field gun: barrel along Blender +Y (Godot -Z), muzzle at y = 1.07, copper boiler, wheels, gears and pipes."""
    sp.start()
    m = sp.mats()
    bm = new_bm()
    # Barrel: tapered tube with a flared muzzle.
    barrel = [[(0.0, -0.05), (0.12, -0.05)],
              [(0.12, -0.05), (0.125, 0.4), (0.115, 0.7), (0.12, 0.95), (0.16, 1.0), (0.16, 1.06), (0.10, 1.06)]]
    sp.lathe(bm, [[(0.0, -0.18)] + sp.arc(0.0, -0.04, 0.14, -math.pi / 2, 0.0, 24)[1:]], 128, (0, 0, 0.1), "Y")
    sp.lathe(bm, barrel, 160, (0, 0, 0.1), "Y")
    for y in (0.15, 0.45, 0.78, 0.98):
        sp.torus(bm, (0, y, 0.1), 0.125 if y < 0.9 else 0.16, 0.022, "Y", 160, 40)
    sp.rivet_ring(bm, (0, 0.98, 0.1), 0.165, 24, 0.012, "Y", 0.0, 24, 12)
    sp.finish_part("Barrel", bm, m["brass"])
    bm = new_bm()
    sp.lathe(bm, [[(0.0, 1.075), (0.095, 1.075)], [(0.095, 1.075), (0.0, 1.075)]], 96, (0, 0, 0.1), "Y")
    sp.finish_part("Muzzle", bm, m["glow"])
    # Carriage, wheels, axle.
    bm = new_bm()
    sp.block(bm, (0, 0.0, -0.1), (0.5, 0.62, 0.2))
    sp.rivet_line(bm, (-0.22, 0.31, -0.02), (0.22, 0.31, -0.02), 12, 0.014, 24, 12)
    sp.rivet_line(bm, (-0.22, -0.31, -0.02), (0.22, -0.31, -0.02), 12, 0.014, 24, 12)
    sp.finish_part("Carriage", bm, m["iron"], bevel=(0.025, 6))
    bm = new_bm()
    for sx in (-1, 1):
        x = 0.31 * sx
        sp.torus(bm, (x, 0, -0.05), 0.2, 0.035, "X", 160, 40)
        sp.lathe(bm, sp.rod(0.07, 0.12, 0.02, 14), 96, (x - 0.06 + (0.0 if sx > 0 else 0.0), 0, -0.05), "X")
        for k in range(8):
            sp.block(bm, (x, 0, -0.05), (0.03, 0.4, 0.03), math.pi * k / 8)
        sp.rivet_ring(bm, (x + 0.02 * sx, 0, -0.05), 0.2, 16, 0.014, "X", 0.0, 24, 12)
    sp.lathe(bm, sp.rod(0.03, 0.62, 0.008, 8), 64, (-0.31, 0, -0.05), "X")
    sp.finish_part("Wheels", bm, m["copper"], bevel=(0.004, 2))
    # Boiler on top, with chimney, gauge and gears.
    bm = new_bm()
    boiler = sp.rod(0.14, 0.52, 0.06, 20)
    sp.lathe(bm, boiler, 160, (0, -0.2, 0.37), "Y")
    for y in (-0.1, 0.1, 0.28):
        sp.torus(bm, (0, y, 0.37), 0.145, 0.018, "Y", 160, 32)
    sp.lathe(bm, sp.rod(0.035, 0.2, 0.01, 10), 96, (0.0, 0.12, 0.49))
    sp.lathe(bm, sp.rod(0.05, 0.03, 0.01, 10), 96, (0.0, 0.12, 0.69))
    sp.rivet_ring(bm, (0, 0.28, 0.37), 0.14, 20, 0.011, "Y", 0.0, 24, 12)
    sp.finish_part("Boiler", bm, m["copper"])
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.06, 0.04, 0.01, 10), 96, (0.0, -0.05, 0.51))
    sp.torus(bm, (0, -0.05, 0.53), 0.055, 0.011, "Z", 96, 24)
    sp.finish_part("Gauge", bm, m["brass"])
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.05, 0.005, 0.0, 4), 64, (0.0, -0.05, 0.535))
    sp.finish_part("GaugeLens", bm, m["cyan"])
    bm = new_bm()
    for sx in (-1, 1):
        sp.gear(bm, (0.2 * sx, -0.18, 0.12), "X", 24, 0.12, 0.095, 0.035)
        sp.gear(bm, (0.2 * sx, 0.04, 0.25), "X", 14, 0.07, 0.055, 0.035)
        sp.lathe(bm, sp.rod(0.02, 0.06, 0.005, 8), 48, (0.2 * sx - 0.03, -0.18, 0.12), "X")
    sp.finish_part("Gears", bm, m["steel"], smooth=False)
    # Pipes from the boiler down to the barrel.
    bm = new_bm()
    sp.tube(bm, [(0.1, -0.1, 0.42), (0.2, -0.05, 0.38), (0.2, 0.3, 0.3), (0.12, 0.45, 0.2)], 0.022, 120, 40)
    sp.tube(bm, [(-0.1, -0.1, 0.42), (-0.2, -0.05, 0.38), (-0.2, 0.3, 0.3), (-0.12, 0.45, 0.2)], 0.022, 120, 40)
    sp.finish_part("Pipes", bm, m["steel"])
    sp.report("cannon")
    export(os.path.join(out, "cannon.glb"))


def _limb(name, joint, root, parts, m):
    """An animated limb: an Empty at the joint with its parts hanging below it."""
    emp = sp.empty(name, joint, root)
    for pname, bm, mat in parts:
        sp.finish_part(name + pname, bm, mat, parent=emp)
    return emp


def build_runner(out):
    """The runner: a copper clockwork automaton, 1.6 m tall, walking toward Blender +X."""
    sp.start()
    m = sp.mats()
    root = sp.empty("Runner")
    # Torso.
    bm = new_bm()
    sp.lathe(bm, sp.sphere_sections(0.5, 96), 192, (0, 0, 0.05), "Z", (0.52, 0.6, 0.9))
    sp.finish_part("Torso", bm, m["copper"], parent=root)
    bm = new_bm()
    sp.torus(bm, (0, 0, -0.18), 0.5, 0.035, "Z", 192, 32, scale=(0.53, 0.59, 1.0))
    sp.torus(bm, (0, 0, 0.3), 0.46, 0.03, "Z", 192, 32, scale=(0.5, 0.58, 1.0))
    sp.finish_part("Belts", bm, m["brass"], parent=root)
    bm = new_bm()
    for k in range(14):
        a = sp.TAU * k / 14
        sp.ball_at(bm, (0.26 * math.cos(a) * 0.98, 0.3 * math.sin(a) * 0.98, 0.3 - 0.03), 0.012, 16, 8)
        sp.ball_at(bm, (0.265 * math.cos(a) * 0.98, 0.295 * math.sin(a) * 0.98, -0.18 - 0.03), 0.012, 16, 8)
    sp.finish_part("Rivets", bm, m["brass"], parent=root)
    # Chest gear and glowing core.
    bm = new_bm()
    sp.gear(bm, (0.255, 0, 0.1), "X", 20, 0.12, 0.095, 0.04)
    sp.finish_part("ChestGear", bm, m["steel"], parent=root, smooth=False)
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.05, 0.02, 0.006, 10), 96, (0.27, 0, 0.1), "X")
    sp.finish_part("Core", bm, m["glow"], parent=root)
    # Head with a visor and an antenna.
    bm = new_bm()
    sp.lathe(bm, sp.sphere_sections(0.2, 96), 192, (0.02, 0, 0.55))
    sp.torus(bm, (0.02, 0, 0.55), 0.2, 0.014, "Z", 160, 24)
    sp.torus(bm, (0.02, 0, 0.55), 0.2, 0.014, "Y", 160, 24)
    sp.lathe(bm, sp.rod(0.015, 0.14, 0.004, 8), 48, (-0.02, 0, 0.74))
    sp.finish_part("Head", bm, m["brass"], parent=root)
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.075, 0.06, 0.02, 12), 128, (0.16, 0, 0.57), "X", (1, 2.0, 0.9))
    sp.finish_part("Visor", bm, m["cyan"], parent=root)
    bm = new_bm()
    sp.ball_at(bm, (-0.02, 0, 0.9), 0.035, 64, 32)
    sp.finish_part("AntennaTip", bm, m["glow"], parent=root)
    # Top-down readability: a glowing stripe over the head.
    bm = new_bm()
    sp.block(bm, (0.0, 0, 0.745), (0.06, 0.3, 0.025))
    sp.finish_part("HeadStripe", bm, m["glow"], parent=root, bevel=(0.008, 3))
    # Backpack boiler with chimneys and pipes.
    bm = new_bm()
    sp.lathe(bm, sp.rod(0.13, 0.55, 0.05, 16), 160, (-0.3, 0, -0.2))
    for z in (-0.1, 0.1, 0.3):
        sp.torus(bm, (-0.3, 0, z), 0.135, 0.016, "Z", 160, 32)
    for y in (-0.06, 0.06):
        sp.lathe(bm, sp.rod(0.03, 0.22, 0.008, 8), 64, (-0.3, y, 0.35))
        sp.lathe(bm, sp.rod(0.045, 0.03, 0.01, 8), 64, (-0.3, y, 0.57))
    sp.tube(bm, [(-0.22, 0.1, 0.25), (-0.1, 0.3, 0.4), (0.0, 0.38, 0.38)], 0.025, 120, 40)
    sp.tube(bm, [(-0.22, -0.1, 0.25), (-0.1, -0.3, 0.4), (0.0, -0.38, 0.38)], 0.025, 120, 40)
    sp.finish_part("Backpack", bm, m["copper"], parent=root)
    bm = new_bm()
    sp.gear(bm, (-0.3, 0.16, 0.1), "Y", 18, 0.11, 0.085, 0.03)
    sp.gear(bm, (-0.3, -0.16, 0.1), "Y", 18, 0.11, 0.085, 0.03)
    sp.finish_part("BackGears", bm, m["steel"], parent=root, smooth=False)
    # Shoulder gears (wide, but inside 0.95 m of depth).
    bm = new_bm()
    sp.gear(bm, (0, 0.43, 0.3), "Y", 18, 0.11, 0.085, 0.03)
    sp.gear(bm, (0, -0.43, 0.3), "Y", 18, 0.11, 0.085, 0.03)
    sp.finish_part("ShoulderGears", bm, m["steel"], parent=root, smooth=False)
    bm = new_bm()
    sp.ball_at(bm, (0, 0.36, 0.3), 0.09, 96, 48)
    sp.ball_at(bm, (0, -0.36, 0.3), 0.09, 96, 48)
    sp.finish_part("Shoulders", bm, m["brass"], parent=root)

    limbs = []
    for side, y in (("L", 0.36), ("R", -0.36)):
        emp = sp.empty("Arm" + side, (0, y, 0.3), root)
        bm = new_bm()
        sp.lathe(bm, sp.rod(0.05, 0.25, 0.015, 12), 96, (0, 0, -0.27))
        sp.ball_at(bm, (0, 0, -0.27), 0.055, 64, 32)
        sp.lathe(bm, sp.rod(0.045, 0.2, 0.015, 12), 96, (0, 0, -0.5))
        sp.torus(bm, (0, 0, -0.5), 0.05, 0.012, "Z", 96, 20)
        sp.finish_part("Arm" + side + "Brass", bm, m["brass"], parent=emp)
        bm = new_bm()
        sp.ball_at(bm, (0, 0, -0.55), 0.07, 96, 48)
        sp.finish_part("Hand" + side, bm, m["iron"], parent=emp)
        limbs.append(emp)
    for side, y in (("L", 0.13), ("R", -0.13)):
        emp = sp.empty("Leg" + side, (0, y, -0.3), root)
        bm = new_bm()
        sp.lathe(bm, sp.rod(0.075, 0.25, 0.02, 12), 112, (0, 0, -0.25))
        sp.ball_at(bm, (0, 0, -0.26), 0.08, 96, 48)
        sp.lathe(bm, sp.rod(0.06, 0.2, 0.02, 12), 112, (0, 0, -0.46))
        sp.torus(bm, (0, 0, -0.3), 0.08, 0.014, "Z", 96, 20)
        sp.finish_part("Leg" + side + "Copper", bm, m["copper"], parent=emp)
        bm = new_bm()
        sp.block(bm, (0.06, 0, -0.47), (0.3, 0.17, 0.06))
        sp.finish_part("Foot" + side, bm, m["iron"], parent=emp, bevel=(0.02, 8))
        sp.gear(bm := new_bm(), (0, 0.075 * (1 if side == "L" else -1), -0.26), "Y", 12, 0.05, 0.04, 0.02)
        sp.finish_part("KneeGear" + side, bm, m["steel"], parent=emp, smooth=False)
        limbs.append(emp)

    swing = {"ArmL": 1, "ArmR": -1, "LegL": -1, "LegR": 1}
    for obj in limbs:
        a = 0.6 * swing[obj.name]
        action = bpy.data.actions.new("walk-loop")
        obj.animation_data_create()
        obj.animation_data.action = action
        for frame, angle in ((1, a), (13, -a), (25, a)):
            obj.rotation_euler = (0, angle, 0)
            obj.keyframe_insert(data_path="rotation_euler", index=1, frame=frame)
    bpy.context.scene.frame_start = 1
    bpy.context.scene.frame_end = 25
    bpy.context.scene.render.fps = 24
    sp.report("runner")
    export(os.path.join(out, "runner.glb"), animations=True)


def build_wall(out):
    """The AI's shield wall, 2.4 x 1.2 x 0.25 m: a brass frame round a glass pane, gears in the corners."""
    sp.start()
    m = sp.mats()
    pane = sp.material("WallPane", (0.3, 0.7, 1.0), metallic=0.0, roughness=0.1, emission=(0.2, 0.55, 1.0), strength=1.0)
    pane.node_tree.nodes["Principled BSDF"].inputs["Alpha"].default_value = 0.35
    bm = new_bm()
    sp.block(bm, (0, 0, 0.55), (2.4, 0.2, 0.1))
    sp.block(bm, (0, 0, -0.55), (2.4, 0.2, 0.1))
    sp.block(bm, (1.15, 0, 0), (0.1, 0.2, 1.0))
    sp.block(bm, (-1.15, 0, 0), (0.1, 0.2, 1.0))
    for sx in (-1, 1):
        sp.rivet_line(bm, (sx * 1.15, -0.105, -0.45), (sx * 1.15, -0.105, 0.45), 14, 0.015, 16, 8)
        sp.rivet_line(bm, (sx * 1.15, 0.105, -0.45), (sx * 1.15, 0.105, 0.45), 14, 0.015, 16, 8)
    for sz in (-1, 1):
        sp.rivet_line(bm, (-1.0, -0.105, sz * 0.55), (1.0, -0.105, sz * 0.55), 20, 0.015, 16, 8)
        sp.rivet_line(bm, (-1.0, 0.105, sz * 0.55), (1.0, 0.105, sz * 0.55), 20, 0.015, 16, 8)
    sp.finish_part("Frame", bm, m["brass"], bevel=(0.02, 8))
    bm = new_bm()
    for x in (-0.8, -0.4, 0.0, 0.4, 0.8):
        sp.lathe(bm, sp.rod(0.025, 1.0, 0.008, 8), 64, (x, 0, -0.5))
    for z in (-0.25, 0.25):
        sp.lathe(bm, sp.rod(0.02, 2.2, 0.006, 8), 64, (-1.1, 0, z), "X")
    sp.finish_part("Lattice", bm, m["iron"])
    bm = new_bm()
    for sx in (-1, 1):
        for sz in (-1, 1):
            sp.gear(bm, (sx * 1.0, 0.1, sz * 0.4), "Y", 16, 0.13, 0.1, 0.05)
    sp.finish_part("Gears", bm, m["steel"], smooth=False)
    bm = new_bm()
    sp.block(bm, (0, 0, 0), (2.1, 0.05, 0.95))
    sp.finish_part("WallPane", bm, pane)
    sp.report("wall")
    export(os.path.join(out, "wall.glb"))


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = "assets/models"
    if "--out" in argv:
        out = argv[argv.index("--out") + 1]
    os.makedirs(out, exist_ok=True)
    build_platform(out)
    build_ball(out)
    build_shell(out)
    build_cannon(out)
    build_runner(out)
    build_wall(out)
    import build_scenery
    build_scenery.build_all(out, export)


main()
