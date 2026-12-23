class_name Fire
extends Node3D
## Burning ground left by a mortar blast. While the AI stands in it, it walks slower. It burns out after a while.

const RADIUS := 1.6
const LIFETIME := 2.2
## How much of the walking speed the fire takes away.
const SLOW := 0.5
## The flames die down during the last part of the life.
const DIE_DOWN := 0.6

var age := 0.0

var _light: OmniLight3D
var _flames: CPUParticles3D
var _scorch: MeshInstance3D
var _scorch_mat: StandardMaterial3D


## A fire at `pos` (on the ground) under `parent`.
static func start(parent: Node, pos: Vector3) -> Fire:
	var fire := Fire.new()
	fire.name = "Fire"
	parent.add_child(fire)
	fire.global_position = pos
	return fire


func _ready() -> void:
	add_to_group("fires")
	# A dark scorch mark on the ground.
	_scorch = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = 0.01
	disc.radial_segments = 64
	disc.rings = 1
	_scorch_mat = StandardMaterial3D.new()
	_scorch_mat.albedo_color = Color(0.05, 0.03, 0.02, 0.75)
	_scorch_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_scorch_mat.roughness = 1.0
	disc.material = _scorch_mat
	_scorch.mesh = disc
	_scorch.position = Vector3(0, 0.03, 0)
	add_child(_scorch)
	# Flames.
	_flames = CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Effects.blob()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	_flames.mesh = quad
	_flames.amount = 40
	_flames.lifetime = 0.8
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = RADIUS * 0.75
	_flames.direction = Vector3.UP
	_flames.spread = 15.0
	_flames.initial_velocity_min = 0.8
	_flames.initial_velocity_max = 2.0
	_flames.gravity = Vector3(0, 1.0, 0)
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.85, 0.35, 0.9))
	grad.set_color(1, Color(0.8, 0.15, 0.02, 0.0))
	_flames.color_ramp = grad
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(1, 0.3))
	_flames.scale_amount_curve = shrink
	add_child(_flames)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = 5.0
	_light.position = Vector3(0, 0.8, 0)
	add_child(_light)
	_flames.emitting = true


## Whether `pos` is inside the burning ground (on the ground plane).
func covers(pos: Vector3) -> bool:
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length() <= RADIUS


func _process(delta: float) -> void:
	age += delta
	if age >= LIFETIME:
		queue_free()
		return
	var left := clampf((LIFETIME - age) / DIE_DOWN, 0.0, 1.0)
	_light.light_energy = (2.5 + sin(age * 37.0) * 0.6 + sin(age * 23.0) * 0.4) * left
	_scorch_mat.albedo_color.a = 0.75 * left
	if left < 1.0:
		_flames.emitting = false
