class_name Shell
extends RigidBody3D
## A mortar shell: flies a high arc and explodes where it lands. The blast throws the AI away from the
## centre if it is within RADIUS. Nothing happens to an AI on the blue start pad.

## How far the blast reaches (metres, flat on the ground) and how hard it throws the AI at the centre.
const RADIUS := 2.4
const IMPULSE := 16.0
## The shell gives up after this many seconds (it fell off the world).
const LIFETIME := 5.0
const FALL_LIMIT_Y := -3.0

## Three small bomblets go off round the big blast, one after the other.
const BOMBLETS := 3
const BOMBLET_DISTANCE := 1.8
const BOMBLET_RADIUS := 1.3
const BOMBLET_IMPULSE := 9.0
const BOMBLET_DELAY := 0.12
## The big blast stuns the AI for this long (seconds).
const STUN_TIME := 0.4
## How far from the landing spot any of it reaches; the AI keeps away from this.
const REACH := BOMBLET_DISTANCE + BOMBLET_RADIUS

var _spent := false
var _marker: MeshInstance3D


func _ready() -> void:
	add_to_group("shells")
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(LIFETIME).timeout.connect(_expire)


func _physics_process(_delta: float) -> void:
	if global_position.y < FALL_LIMIT_Y:
		_expire()


## Where and when the shell will reach the ground: {"pos": Vector3, "time": float} (time in seconds from now).
func landing() -> Dictionary:
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * gravity_scale
	var v := linear_velocity
	var t := (v.y + sqrt(maxf(v.y * v.y + 2.0 * g * global_position.y, 0.0))) / g
	return {"pos": Vector3(global_position.x + v.x * t, 0.0, global_position.z + v.z * t), "time": t}


func _on_body_entered(body: Node) -> void:
	# Other shots in the air do not set it off; the platform and the AI do.
	if _spent or body is Ball or body is Shell:
		return
	explode()


## Blows up at the shell's place: a big blast that stuns, burning ground, and three small bomblets round it.
func explode() -> void:
	if _spent:
		return
	_spent = true
	var at := global_position
	var parent := get_parent()
	var tree := get_tree()
	var id := get_instance_id()
	detonate(tree, parent, at, RADIUS, IMPULSE, 2.2, id, true)
	Fire.start(parent, Vector3(at.x, 0.0, at.z))
	var spin := randf() * TAU
	for i in BOMBLETS:
		var a := spin + TAU * i / BOMBLETS
		var spot := at + Vector3(cos(a), 0.0, sin(a)) * BOMBLET_DISTANCE
		tree.create_timer(BOMBLET_DELAY * (i + 1)).timeout.connect(
			Shell.detonate.bind(tree, parent, spot, BOMBLET_RADIUS, BOMBLET_IMPULSE, 0.9, id, false))
	Sfx.play(self, "hit")
	queue_free()


## One blast at `at`: it throws the AI away from the centre if it is within `radius`, and stuns it if `stun`.
static func detonate(tree, parent, at: Vector3, radius: float, impulse: float, size: float, id: int, stun: bool) -> void:
	if not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	Effects.explosion(parent, at, Color(1.0, 0.55, 0.1), size)
	var runner := tree.get_first_node_in_group("ai_runner") as AIRunner
	if runner != null and runner.is_active():
		var away := Vector3(runner.global_position.x - at.x, 0.0, runner.global_position.z - at.z)
		var d := away.length()
		if d <= radius:
			var dir := away.normalized() if d > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			runner.hit(dir * impulse * (1.0 - 0.4 * d / radius), id)
			if stun:
				runner.stun(STUN_TIME)


## Shows a red ring on the ground where this shell will land. It goes away when the shell does.
func show_marker() -> void:
	var land := landing()
	_marker = MeshInstance3D.new()
	_marker.name = "Marker"
	var ring := TorusMesh.new()
	ring.inner_radius = RADIUS - 0.1
	ring.outer_radius = RADIUS
	ring.rings = 64
	ring.ring_segments = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.15, 0.1, 0.8)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring.material = mat
	_marker.mesh = ring
	_marker.scale = Vector3(1, 0.2, 1)
	get_parent().add_child(_marker)
	_marker.global_position = Vector3(land.pos.x, 0.05, land.pos.z)
	var tween := _marker.create_tween().set_loops()
	tween.tween_property(_marker, "scale", Vector3(0.85, 0.2, 0.85), 0.25)
	tween.tween_property(_marker, "scale", Vector3(1.0, 0.2, 1.0), 0.25)


func _exit_tree() -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()


func _expire() -> void:
	if not _spent and is_inside_tree():
		_spent = true
		queue_free()
