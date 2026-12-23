class_name Shell
extends RigidBody3D
## A mortar shell: flies a high arc and explodes where it lands. The blast throws the AI away from the
## centre if it is within RADIUS. Nothing happens to an AI on the blue start pad.

## How far the blast reaches (metres, flat on the ground) and how hard it throws the AI at the centre.
const RADIUS := 1.5
const IMPULSE := 13.0
## The shell gives up after this many seconds (it fell off the world).
const LIFETIME := 5.0
const FALL_LIMIT_Y := -3.0

var _spent := false


func _ready() -> void:
	add_to_group("shells")
	Effects.trail(self, Color(1.0, 0.4, 0.1), 0.34, 16)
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


## Blows up at the shell's place.
func explode() -> void:
	if _spent:
		return
	_spent = true
	var at := global_position
	Effects.burst(get_parent(), at, Color(1.0, 0.55, 0.1), 40, 6.0)
	Effects.burst(get_parent(), at, Color(1.0, 0.9, 0.5), 14, 3.0)
	Sfx.play(self, "hit")
	var scene := get_tree().current_scene
	if scene != null and scene.has_method("shake"):
		scene.shake(0.5)
	var runner := get_tree().get_first_node_in_group("ai_runner") as AIRunner
	if runner != null and runner.is_active():
		var away := Vector3(runner.global_position.x - at.x, 0.0, runner.global_position.z - at.z)
		var d := away.length()
		if d <= RADIUS:
			var dir := away.normalized() if d > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
			runner.hit(dir * IMPULSE * (1.0 - 0.4 * d / RADIUS), get_instance_id())
	queue_free()


func _expire() -> void:
	if not _spent and is_inside_tree():
		_spent = true
		queue_free()
