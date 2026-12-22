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


def build_ball(out):
    reset_scene()
    orange = material("BallOrange", (1.0, 0.40, 0.10), roughness=0.25)
    sphere("Ball", 0.15, (0, 0, 0), orange)
    export(os.path.join(out, "ball.glb"))


def build_cannon(out):
    reset_scene()
    body = material("CannonBody", (0.30, 0.70, 0.90), metallic=0.4, roughness=0.4)
    steel = material("CannonSteel", (0.18, 0.20, 0.25), metallic=0.8, roughness=0.35)
    glow = material("CannonMuzzle", (0.9, 0.3, 0.1), emission=(1.0, 0.35, 0.1))
    # Base 0.7 x 0.7 x 0.4, centred on the origin.
    box("Base", (0.7, 0.7, 0.4), (0, 0, 0), body)
    cylinder("Turret", 0.26, 0.12, (0, 0, 0.26), steel)
    # The barrel points along Blender +Y (Godot -Z), centre 0.6 m ahead, 0.9 m long.
    cylinder("Barrel", 0.12, 0.9, (0, 0.6, 0.1), steel, axis="Y")
    cylinder("Muzzle", 0.14, 0.08, (0, 1.04, 0.1), glow, axis="Y")
    export(os.path.join(out, "cannon.glb"))


def build_runner(out):
    reset_scene()
    shell = material("RobotShell", (0.92, 0.93, 0.96), metallic=0.5, roughness=0.3)
    dark = material("RobotDark", (0.15, 0.16, 0.20), metallic=0.7, roughness=0.4)
    accent = material("RobotAccent", (0.95, 0.35, 0.10), roughness=0.4)
    visor = material("RobotVisor", (0.1, 0.9, 1.0), emission=(0.1, 0.9, 1.0))

    root = bpy.data.objects.new("Runner", None)
    bpy.context.scene.collection.objects.link(root)

    # Faces Blender +X (Godot +X). Total height 1.6 m: feet at z = -0.8, head top at +0.75.
    sphere("Torso", 0.5, (0, 0, 0.05), shell, scale=(0.52, 0.60, 0.90), parent=root)
    cylinder("Belt", 0.27, 0.07, (0, 0, -0.18), accent, parent=root)
    sphere("Head", 0.2, (0.02, 0, 0.55), shell, parent=root)
    box("Visor", (0.1, 0.3, 0.09), (0.17, 0, 0.57), visor, parent=root)
    cylinder("Antenna", 0.015, 0.16, (-0.02, 0, 0.78), dark, parent=root)
    sphere("AntennaTip", 0.035, (-0.02, 0, 0.87), accent, parent=root)
    # Top-down readability: an orange stripe across the head and shoulders.
    box("HeadStripe", (0.06, 0.34, 0.03), (0.0, 0, 0.745), accent, parent=root)
    box("Shoulders", (0.22, 0.78, 0.1), (0, 0, 0.3), dark, parent=root)

    limbs = []
    # Arms hang from the shoulders, legs from the hips. Origin at the joint so they swing there.
    for side, y in (("L", 0.38), ("R", -0.38)):
        limbs.append(box("Arm" + side, (0.1, 0.1, 0.5), (0, y, 0.3), dark, offset=(0, 0, -0.22), parent=root))
    for side, y in (("L", 0.13), ("R", -0.13)):
        limbs.append(box("Leg" + side, (0.15, 0.15, 0.5), (0, y, -0.3), dark, offset=(0, 0, -0.25), parent=root))

    # Walk cycle: legs and arms swing in opposite directions, 24 frames, loops.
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
    export(os.path.join(out, "runner.glb"), animations=True)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = "assets/models"
    if "--out" in argv:
        out = argv[argv.index("--out") + 1]
    os.makedirs(out, exist_ok=True)
    build_platform(out)
    build_ball(out)
    build_cannon(out)
    build_runner(out)


main()
