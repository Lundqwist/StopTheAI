class_name Cannon
extends Node3D
## A cannon placed by the player. It turns toward the AI and fires on its own.

const BALL_SCENE := preload("res://scenes/ball.tscn")
const SHELL_SCENE := preload("res://scenes/shell.tscn")
## How long a mortar shell flies, in seconds. The mortar aims where the AI will be by then.
const SHELL_TIME := 0.9
const BALL_SPEED := 14.0
const COOLDOWN := 1.5
const RANGE := 13.0
## Height of the AI's centre, which the shots aim at.
const TARGET_HEIGHT := 0.85
## How far the wheels are below the cannon's origin (at scale 1).
const MODEL_DROP := 0.3

## The kinds of cannon, in the order the player sees them, and what makes each one different.
## cooldown: seconds between shots. speed: ball speed. range: how far it sees. spread: aim error in radians.
## knock: how hard a ball pushes compared with a normal one. weight: how much a hit teaches the AI.
## slow: how much of the AI's walking speed one hit takes away (hits add up and fade).
## scatter: how far (metres) a mortar shell may land from where it was aimed. scale and tint: how it looks.
const KINDS := {
	"normal": {"label": "Cannon", "cooldown": COOLDOWN, "speed": BALL_SPEED, "range": RANGE, "spread": 0.0,
		"knock": 1.0, "slow": 0.0, "weight": 1.0, "scatter": 0.0, "scale": 1.0, "tint": Color(1, 1, 1)},
	"gun": {"label": "Machine gun", "cooldown": 0.2, "speed": 16.0, "range": 11.0, "spread": 0.09,
		"knock": 0.0, "slow": 0.24, "weight": 0.2, "scatter": 0.0, "scale": 0.8, "tint": Color(0.95, 0.6, 0.2)},
	"mortar": {"label": "Mortar", "cooldown": 3.5, "speed": 0.0, "range": 14.0, "spread": 0.0,
		"knock": 1.0, "slow": 0.0, "weight": 1.0, "scatter": 0.5, "scale": 1.15, "tint": Color(0.4, 0.55, 0.35)},
}

## Which kind this is. Set before the cannon is added to the scene.
var kind := "normal"
var cooldown := COOLDOWN
var ball_speed := BALL_SPEED
var sight := RANGE
var spread := 0.0
var knock := 1.0
var slow := 0.0
var weight := 1.0
var scatter := 0.0

## After a shot the wait is the cooldown times a random factor from 1 to this.
const DELAY_JITTER := 1.6

var _cooldown_left := 0.0


func _ready() -> void:
	var s: Dictionary = KINDS.get(kind, KINDS["normal"])
	cooldown = s.cooldown
	ball_speed = s.speed
	sight = s.range
	spread = s.spread
	knock = s.knock
	slow = s.slow
	weight = s.weight
	scatter = s.scatter
	$Model.scale = Vector3.ONE * s.scale
	# The wheels reach 0.3 m below the middle of the model; lower or raise it so they rest on the ground.
	$Model.position.y = MODEL_DROP * (s.scale - 1.0)
	if s.tint != Color(1, 1, 1):
		# Only the brass body takes the colour; the iron, copper and glowing parts keep theirs.
		for mesh: MeshInstance3D in $Model.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.get_surface_override_material_count():
				var base := mesh.mesh.surface_get_material(i) as StandardMaterial3D
				if base != null and base.resource_name == "CannonBody":
					var mat := base.duplicate() as StandardMaterial3D
					mat.albedo_color = s.tint
					mesh.set_surface_override_material(i, mat)


## Velocity that makes a ball with gravity `g` (a vector) fly from `origin` to `target` at `speed`.
static func aim_velocity(origin: Vector3, target: Vector3, speed: float, g: Vector3) -> Vector3:
	var to_target := target - origin
	var t := maxf(to_target.length() / speed, 0.01)
	return to_target / t - 0.5 * g * t


## Where to aim so a ball meets a target moving at `target_vel`.
static func lead_point(origin: Vector3, target: Vector3, target_vel: Vector3, speed: float) -> Vector3:
	var point := target
	for i in 3:
		var t := origin.distance_to(point) / speed
		point = target + target_vel * t
	return point


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var runner := get_tree().get_first_node_in_group("ai_runner") as AIRunner
	if runner == null or not runner.is_active() or runner.is_safe():
		return
	var runner_pos := Vector3(runner.global_position.x, TARGET_HEIGHT, runner.global_position.z)
	if global_position.distance_to(runner_pos) > sight:
		return
	# A wall between the cannon and the AI: no shot (the mortar's shells fly over it).
	if kind != "mortar" and runner.track.barrier_blocks(global_position, runner_pos):
		return
	var aim: Vector3
	if kind == "mortar":
		aim = mortar_target(runner.global_position, Vector3(runner.velocity.x, 0.0, runner.velocity.z))
	else:
		aim = lead_point(global_position, runner_pos, Vector3(runner.velocity.x, 0.0, runner.velocity.z), ball_speed)
	if not aim.is_equal_approx(global_position):
		look_at(Vector3(aim.x, global_position.y, aim.z), Vector3.UP)
	fire_at(aim)


## Where a mortar aims: the ground where the AI will be when the shell lands, give or take `scatter`.
func mortar_target(runner_pos: Vector3, runner_vel: Vector3) -> Vector3:
	var spot := Vector3(runner_pos.x, 0.0, runner_pos.z) + runner_vel * SHELL_TIME
	if scatter > 0.0:
		var angle := randf() * TAU
		spot += Vector3(cos(angle), 0.0, sin(angle)) * scatter * sqrt(randf())
	return spot


## The time between shots this cannon uses (for tests).
func wait_left_for_test() -> float:
	return _cooldown_left


func fire_cooldown_for_test() -> float:
	return cooldown


## Lobs a shell that lands at `target` after SHELL_TIME seconds.
func _lob(target: Vector3) -> Shell:
	var shell: Shell = SHELL_SCENE.instantiate()
	get_parent().add_child(shell)
	shell.global_position = global_position + Vector3(0, 0.3, 0)
	var g: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector") \
		* float(ProjectSettings.get_setting("physics/3d/default_gravity")) * shell.gravity_scale
	shell.linear_velocity = aim_velocity_in_time(shell.global_position, target, SHELL_TIME, g)
	Effects.burst(get_parent(), global_position + Vector3(0, 0.3, 0), Color(0.9, 0.9, 0.8), 14, 2.5)
	Sfx.play(self, "shoot", 0.0)
	shell.show_marker()
	return shell


## Velocity that makes something with gravity `g` fly from `origin` to `target` in `seconds`.
static func aim_velocity_in_time(origin: Vector3, target: Vector3, seconds: float, g: Vector3) -> Vector3:
	return (target - origin) / seconds - 0.5 * g * seconds


## Fires a ball at `target` (a shell that lands there, for the mortar). Returns it, or null while the cannon
## is cooling down.
func fire_at(target: Vector3) -> RigidBody3D:
	if _cooldown_left > 0.0:
		return null
	_cooldown_left = cooldown * randf_range(1.0, DELAY_JITTER)
	if kind == "mortar":
		return _lob(target)
	var ball: Ball = BALL_SCENE.instantiate()
	get_parent().add_child(ball)
	ball.global_position = global_position
	var g: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector") \
		* float(ProjectSettings.get_setting("physics/3d/default_gravity")) * ball.gravity_scale
	ball.linear_velocity = aim_velocity(global_position, target, ball_speed, g)
	if spread > 0.0:
		ball.linear_velocity = ball.linear_velocity.rotated(Vector3.UP, randf_range(-spread, spread))
	ball.knock_scale = knock
	ball.slow = slow
	ball.hit_weight = weight
	var rapid := cooldown < 0.5
	Effects.burst(get_parent(), global_position + ball.linear_velocity.normalized() * 0.9, Color(1.0, 0.8, 0.3),
		3 if rapid else 8, 2.0)
	Sfx.play(self, "shoot", -16.0 if rapid else -8.0)
	return ball
