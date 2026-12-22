class_name PlayerCannon
extends Node3D
## The player's cannon at the side of the platform. Aim with the mouse, fire with the left button.

const BALL_SCENE := preload("res://scenes/ball.tscn")
const BALL_SPEED := 14.0
const COOLDOWN := 0.5
## The runner moves in the plane z = 0, so the mouse ray is cast onto that plane.
const TARGET_PLANE := Plane(Vector3.BACK, 0.0)

var _cooldown_left := 0.0


## Velocity that makes a ball with gravity `g` (a vector) fly from `origin` to `target` at `speed`.
static func aim_velocity(origin: Vector3, target: Vector3, speed: float, g: Vector3) -> Vector3:
	var to_target := target - origin
	var t := maxf(to_target.length() / speed, 0.01)
	return to_target / t - 0.5 * g * t


func _process(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	var aim = _mouse_target()
	if aim != null:
		look_at(aim, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var aim = _mouse_target()
		if aim != null:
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
	return ball


func _mouse_target():
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d()
	if camera == null:
		return null
	var mouse := viewport.get_mouse_position()
	return TARGET_PLANE.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
