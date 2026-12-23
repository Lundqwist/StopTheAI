class_name SprintMagic
extends Node3D
## The magic round the AI while it rolls or sprints: sparks that swirl up from its feet, a spinning rune
## ring and a glow. It follows its parent and fades in and out.

var active := false
var _level := 0.0
var _ring: MeshInstance3D
var _ring2: MeshInstance3D
var _sparks: CPUParticles3D
var _light: OmniLight3D


func _ready() -> void:
	_ring = _rune_ring(0.75, Color(0.4, 0.85, 1.0))
	_ring2 = _rune_ring(0.55, Color(0.8, 0.5, 1.0))
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.75, 1.0)
	_light.omni_range = 3.5
	_light.light_energy = 0.0
	add_child(_light)
	_sparks = CPUParticles3D.new()
	var spark := QuadMesh.new()
	spark.size = Vector2(0.12, 0.12)
	spark.material = Effects._glow(Color(0.6, 0.9, 1.0), true, true)
	_sparks.mesh = spark
	_sparks.amount = 70
	_sparks.lifetime = 0.7
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3(0, 1, 0)
	_sparks.emission_ring_radius = 0.6
	_sparks.emission_ring_inner_radius = 0.3
	_sparks.emission_ring_height = 0.2
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 25.0
	_sparks.initial_velocity_min = 1.0
	_sparks.initial_velocity_max = 2.4
	_sparks.gravity = Vector3.ZERO
	_sparks.tangential_accel_min = 4.0
	_sparks.tangential_accel_max = 8.0
	_sparks.local_coords = false
	_sparks.emitting = false
	_sparks.position = Vector3(0, -0.7, 0)
	add_child(_sparks)


func _rune_ring(radius: float, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = Detail.torus(radius - 0.025, radius, 96, 12)
	var mat := Effects._glow(color)
	mat.albedo_color = color
	m.material_override = mat
	add_child(m)
	return m


func _process(delta: float) -> void:
	_level = move_toward(_level, 1.0 if active else 0.0, delta * 6.0)
	var on := _level > 0.01
	_ring.visible = on
	_ring2.visible = on
	_ring.position = Vector3(0, -0.7 + 0.5 * _level, 0)
	_ring2.position = Vector3(0, -0.2 + 0.7 * _level, 0)
	_ring.rotation.y += delta * 7.0
	_ring2.rotation.y -= delta * 5.0
	_ring.scale = Vector3.ONE * (0.4 + 0.6 * _level)
	_ring2.scale = Vector3.ONE * (0.4 + 0.6 * _level)
	_light.light_energy = 1.8 * _level
	_sparks.emitting = active


## True while the magic is shown (rolling or sprinting).
func is_on() -> bool:
	return _level > 0.01
