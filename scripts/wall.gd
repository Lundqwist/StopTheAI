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
var _mesh: MeshInstance3D


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	add_to_group("walls")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, HEIGHT, THICKNESS)
	shape.shape = box
	add_child(shape)
	_mesh = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.7, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.5, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	_mesh.mesh = mesh
	add_child(_mesh)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFETIME:
		queue_free()
		return
	# It grows in quickly and shrinks away at the end.
	var grow := minf(_age / 0.15, 1.0)
	var fade := minf((LIFETIME - _age) / 0.4, 1.0)
	_mesh.scale = Vector3.ONE * minf(grow, fade)
