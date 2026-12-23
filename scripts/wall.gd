class_name Wall
extends StaticBody3D
## A wall the AI puts up to stop balls. Balls stop at it; the AI itself walks through it. It fades away after a while.

## Layer 2 is only for walls: balls look for it, the runner does not.
const LAYER := 2
const WIDTH := 2.4
const HEIGHT := 1.2
const THICKNESS := 0.25
const LIFETIME := 3.5

var _age := 0.0
var _mesh: Node3D


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	add_to_group("walls")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, HEIGHT, THICKNESS)
	shape.shape = box
	add_child(shape)
	_mesh = load("res://assets/models/wall.glb").instantiate()
	add_child(_mesh)
	# The glass pane is see-through.
	for mi: MeshInstance3D in _mesh.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i) as StandardMaterial3D
			if base != null and base.resource_name == "WallPane":
				var mat := base.duplicate() as StandardMaterial3D
				mat.albedo_color = Color(0.3, 0.7, 1.0, 0.45)
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.set_surface_override_material(i, mat)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	# It grows in quickly and shrinks away at the end.
	var grow := minf(_age / 0.15, 1.0)
	var fade := minf((LIFETIME - _age) / 0.4, 1.0)
	_mesh.scale = Vector3.ONE * minf(grow, fade)
