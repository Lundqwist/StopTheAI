class_name Models
extends RefCounted
## Loads the models that Blender built (assets/models/*.glb).


## A new copy of the model's scene.
static func scene(model: String) -> Node3D:
	return (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D


## The mesh of one named part of a model (the Blender object name), for MultiMeshes. Null if it is not there.
static func mesh(model: String, part: String) -> Mesh:
	var root := scene(model)
	var found: Mesh = null
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.name == part:
			found = mi.mesh
	root.free()
	return found


## Number of triangles in a whole model.
static func triangles(model: String) -> int:
	var root := scene(model)
	var n := 0
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		n += mi.mesh.get_faces().size() / 3
	root.free()
	return n
