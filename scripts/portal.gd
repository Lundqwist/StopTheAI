class_name Portal
extends Node3D
## A magic portal: an upright brass-and-glow ring with a swirling disc, sparkles and a light.
## The AI teleports in through one at the start and walks into one at the end of each track.

const RADIUS := 1.25
const OPEN_TIME := 0.35
const CLOSE_TIME := 0.35

const SWIRL := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 color_a : source_color = vec4(0.4, 0.2, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.3, 0.9, 1.0, 1.0);
uniform float boost = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float spiral = sin(a * 3.0 - r * 11.0 + TIME * 4.0) * 0.5 + 0.5;
	float fine = sin(a * 7.0 + r * 19.0 - TIME * 6.0) * 0.5 + 0.5;
	float edge = smoothstep(1.0, 0.82, r);
	float core = 0.35 + 0.65 * smoothstep(0.0, 0.7, r);
	vec3 c = mix(color_a.rgb, color_b.rgb, spiral);
	ALBEDO = c * (0.5 + 0.9 * spiral + 0.4 * fine) * core * boost;
	ALPHA = edge * (0.3 + 0.5 * spiral + 0.2 * fine);
}
"""

## Seconds the portal stays open; negative means it stays for good.
var life := -1.0
var _age := 0.0
var _open := 0.0
var _closing := false
var _flash := 0.0
var _swirl: MeshInstance3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _mat: ShaderMaterial
var _sparks: CPUParticles3D


## Makes a portal standing on the ground at `ground`, facing along `forward`. `life` below zero keeps it open.
static func create(parent: Node, ground: Vector3, forward: Vector3, open_for := -1.0, group := "portals") -> Portal:
	var p := Portal.new()
	p.life = open_for
	p.add_to_group("portals")
	if group != "portals":
		p.add_to_group(group)
	parent.add_child(p)
	var f := Vector3(forward.x, 0.0, forward.z)
	f = f.normalized() if f.length() > 0.001 else Vector3.FORWARD
	p.global_transform = Transform3D(Basis.looking_at(f, Vector3.UP), ground + Vector3(0, RADIUS + 0.1, 0))
	return p


func _ready() -> void:
	# The portal looks along its own -Z; the disc stands in the XY plane.
	_ring = MeshInstance3D.new()
	_ring.mesh = Detail.torus(RADIUS - 0.09, RADIUS)
	_ring.rotation.x = PI * 0.5
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.75, 0.52, 0.2)
	brass.metallic = 1.0
	brass.roughness = 0.3
	brass.emission_enabled = true
	brass.emission = Color(0.5, 0.3, 1.0)
	brass.emission_energy_multiplier = 0.6
	_ring.material_override = brass
	add_child(_ring)

	# Rivets round the ring.
	for i in 16:
		var a := TAU * i / 16.0
		var rivet := MeshInstance3D.new()
		rivet.mesh = Detail.ball(0.07, 24, 12)
		rivet.material_override = brass
		rivet.position = Vector3(cos(a), sin(a), 0.0) * (RADIUS + 0.02)
		add_child(rivet)

	_swirl = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
	_swirl.mesh = quad
	_mat = ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = SWIRL
	_mat.shader = shader
	_swirl.material_override = _mat
	add_child(_swirl)

	_light = OmniLight3D.new()
	_light.light_color = Color(0.55, 0.45, 1.0)
	_light.omni_range = 5.0
	add_child(_light)

	_sparks = CPUParticles3D.new()
	var spark := QuadMesh.new()
	spark.size = Vector2(0.14, 0.14)
	spark.material = Effects._glow(Color(0.7, 0.8, 1.0), true, true)
	_sparks.mesh = spark
	_sparks.amount = 60
	_sparks.lifetime = 1.0
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3(0, 0, 1)
	_sparks.emission_ring_radius = RADIUS
	_sparks.emission_ring_inner_radius = RADIUS * 0.8
	_sparks.emission_ring_height = 0.1
	_sparks.direction = Vector3(0, 1, 0)
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 0.2
	_sparks.initial_velocity_max = 0.9
	_sparks.gravity = Vector3.ZERO
	_sparks.local_coords = false
	add_child(_sparks)
	_apply()


## A burst of light and sparks, for the moment something goes through.
func flash() -> void:
	_flash = 1.0
	Effects.burst(get_parent(), global_position, Color(0.75, 0.8, 1.0), 40, 4.0)


## How open it is: 0 closed, 1 fully open.
func openness() -> float:
	return _open


func close() -> void:
	_closing = true


func _process(delta: float) -> void:
	_age += delta
	if life >= 0.0 and _age >= life:
		_closing = true
	if _closing:
		_open = maxf(_open - delta / CLOSE_TIME, 0.0)
		if _open <= 0.0:
			queue_free()
			return
	else:
		_open = minf(_open + delta / OPEN_TIME, 1.0)
	_flash = maxf(_flash - delta * 2.5, 0.0)
	_apply()


func _apply() -> void:
	var e := _open * _open * (3.0 - 2.0 * _open)
	scale = Vector3(e, e, e) if e > 0.001 else Vector3(0.001, 0.001, 0.001)
	if _mat != null:
		_mat.set_shader_parameter("boost", 1.0 + _flash * 2.0)
	if _light != null:
		_light.light_energy = (1.5 + _flash * 6.0) * e
	if _sparks != null:
		_sparks.emitting = e > 0.05
