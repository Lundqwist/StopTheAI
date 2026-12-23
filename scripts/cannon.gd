class_name Cannon
extends Node3D
## A cannon placed by the player. It turns toward the AI and fires on its own.

const BALL_SCENE := preload("res://scenes/ball.tscn")
const BALL_SPEED := 14.0
const COOLDOWN := 1.5
const RANGE := 13.0
## Height of the AI's centre, which the shots aim at.
const TARGET_HEIGHT := 0.85

var _cooldown_left := 0.0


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
	if global_position.distance_to(runner_pos) > RANGE:
		return
	var aim := lead_point(global_position, runner_pos, Vector3(runner.velocity.x, 0.0, runner.velocity.z), BALL_SPEED)
	if not aim.is_equal_approx(global_position):
		look_at(Vector3(aim.x, global_position.y, aim.z), Vector3.UP)
	fire_at(aim)


## Fires a ball at `target`. Returns the ball, or null while the cannon is cooling down.
func fire_at(target: Vector3) -> Ball:
	if _cooldown_left > 0.0:
		return null
	_cooldown_left = COOLDOWN
	var ball: Ball = BALL_SCENE.instantiate()
	get_parent().add_child(ball)
	ball.global_position = global_position
	var g: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector") \
		* float(ProjectSettings.get_setting("physics/3d/default_gravity")) * ball.gravity_scale
	ball.linear_velocity = aim_velocity(global_position, target, BALL_SPEED, g)
	Effects.burst(get_parent(), global_position + ball.linear_velocity.normalized() * 0.9, Color(1.0, 0.8, 0.3), 8, 2.0)
	Sfx.play(self, "shoot", -8.0)
	return ball
