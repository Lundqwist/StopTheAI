"""Renders the app logo (the cannon on a brass plate) from the game's models.

Run from the repo root:
    blender --background --python tools/blender/render_logo.py
Writes assets/ui/icon.png and the package logos in packaging/Assets.
"""
import math
import os

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def add_model(name, location, turn):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "models", name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    holder = bpy.data.objects.new(name + "_holder", None)
    scene.collection.objects.link(holder)
    for obj in new:
        if obj.parent is None:
            obj.parent = holder
    holder.location = location
    holder.rotation_euler = (0, 0, math.radians(turn))
    return new


def bounds(objects):
    bpy.context.view_layer.update()
    points = [o.matrix_world @ Vector(c) for o in objects if o.type == "MESH" for c in o.bound_box]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    return low, high


def material(name, colour, metallic, roughness):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    node = mat.node_tree.nodes["Principled BSDF"]
    node.inputs["Base Color"].default_value = (*colour, 1)
    node.inputs["Metallic"].default_value = metallic
    node.inputs["Roughness"].default_value = roughness
    return mat


objects = add_model("cannon", (0, 0, 0), 0)
low, high = bounds(objects)
centre = (low + high) / 2
size = max(high - low)

# Round plate behind the cannon: dark blue face with a brass rim.
view = Vector((1.0, -1.25, 0.75)).normalized()
rotation = view.to_track_quat("Z", "Y")
back = centre - view * size * 0.9
bpy.ops.mesh.primitive_cylinder_add(vertices=256, radius=size * 0.78, depth=size * 0.06, location=back)
plate = bpy.context.object
plate.rotation_euler = rotation.to_euler()
plate.data.materials.append(material("plate", (0.015, 0.03, 0.08), 0.2, 0.55))
bpy.ops.mesh.primitive_torus_add(major_segments=256, minor_segments=64, major_radius=size * 0.78,
                                 minor_radius=size * 0.055, location=back + view * size * 0.03)
rim = bpy.context.object
rim.rotation_euler = rotation.to_euler()
rim.data.materials.append(material("brass", (0.55, 0.32, 0.08), 1.0, 0.28))

camera_data = bpy.data.cameras.new("camera")
camera_data.type = "ORTHO"
camera_data.ortho_scale = size * 1.72
camera = bpy.data.objects.new("camera", camera_data)
scene.collection.objects.link(camera)
camera.location = centre + view * size * 6
camera.rotation_euler = rotation.to_euler()
scene.camera = camera

for name, energy, colour, direction in (
        ("key", 4.0, (1.0, 0.9, 0.75), (0.4, -1.0, 1.2)),
        ("fill", 1.5, (0.6, 0.7, 1.0), (1.0, 0.2, 0.3)),
        ("rim", 3.0, (1.0, 0.6, 0.3), (-1.0, 0.3, 0.8))):
    light_data = bpy.data.lights.new(name, "SUN")
    light_data.energy = energy
    light_data.color = colour
    light = bpy.data.objects.new(name, light_data)
    scene.collection.objects.link(light)
    light.rotation_euler = Vector(direction).normalized().to_track_quat("Z", "Y").to_euler()

world = bpy.data.worlds.new("world")
scene.world = world
world.use_nodes = True
background = world.node_tree.nodes["Background"]
background.inputs["Color"].default_value = (0.18, 0.16, 0.2, 1)
background.inputs["Strength"].default_value = 1.0

scene.render.engine = "CYCLES"
scene.cycles.samples = 128
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"

for path, pixels in (
        ("assets/ui/icon.png", 512),
        ("packaging/Assets/Square150x150Logo.png", 150),
        ("packaging/Assets/Square44x44Logo.png", 44),
        ("packaging/Assets/StoreLogo.png", 50)):
    scene.render.resolution_x = pixels
    scene.render.resolution_y = pixels
    scene.render.filepath = os.path.join(ROOT, *path.split("/"))
    bpy.ops.render.render(write_still=True)
