class_name GameCamera
extends Camera3D
## The game's camera. In the build phase it looks straight down at the track (TOP) so cannons can be placed
## with the mouse. In a run it is a free camera (FREE): the mouse looks around, W/A/S/D fly, Q/E go down and up.

enum Mode { TOP, FREE }

const FOV := 50.0
## Seconds to fly between the two views.
const TRANSITION := 0.8
const SENSITIVITY := 0.0025
const MOVE_SPEED := 8.0
const FAST_FACTOR := 3.0
const PITCH_MIN := -1.4835  # -85 degrees
const PITCH_MAX := 0.5236  # +30 degrees
## How far outside the level the camera may fly, and how low and high.
const MARGIN := 15.0
const Y_MIN := 1.5
const Y_MAX := 30.0

var mode := Mode.TOP
## Where the camera sits in TOP mode: straight above the middle of the level, looking down.
var top_transform := Transform3D.IDENTITY
## True while a menu or dialog is open: the mouse is then free.
var ui_blocked := false
## True after Tab: the mouse is free even in FREE mode.
var mouse_free := false
var yaw := 0.0
var pitch := 0.0

var _limits := Rect2(-30.0, -30.0, 60.0, 60.0)
var _target := Transform3D.IDENTITY
var _tween: Tween


func _ready() -> void:
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = FOV


func _exit_tree() -> void:
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## How high above the ground the camera must be to see `area` (in x, z) and a metre around it in a window with
## this aspect ratio.
static func top_height(area: Rect2, aspect: float) -> float:
	return maxf(area.size.y + 2.0, area.size.x / maxf(aspect, 0.1)) / (2.0 * tan(deg_to_rad(FOV) * 0.5))


## Looks straight down at the middle of `area`, from high enough to see all of it. `area` is in x, z.
func frame_top(area: Rect2, aspect: float) -> void:
	var centre := area.get_center()
	top_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(centre.x, top_height(area, aspect), centre.y))
	_limits = area
	if mode == Mode.TOP:
		_go_to(top_transform, true)


## Flies to `start` and looks at `look_at_point`; from then on the player steers.
func enter_free(start: Vector3, look_at_point: Vector3) -> void:
	mode = Mode.FREE
	var dir := (look_at_point - start).normalized()
	yaw = atan2(-dir.x, -dir.z)
	pitch = clampf(asin(dir.y), PITCH_MIN, PITCH_MAX)
	_go_to(Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), start), false)
	apply_mouse()


## Flies back above the track.
func enter_top() -> void:
	mode = Mode.TOP
	mouse_free = false
	_go_to(top_transform, false)
	apply_mouse()


## True while the camera is flying between the two views.
func is_transitioning() -> bool:
	return _flying()


## Skips the flight: the camera is at its destination now.
func snap() -> void:
	_go_to(_target, true)


## Moves by `input` (x: right, y: up, z: forward, each -1 to 1) for `delta` seconds, inside the limits.
func fly(input: Vector3, delta: float, fast := false) -> void:
	var move := global_transform.basis.x * input.x + Vector3.UP * input.y - global_transform.basis.z * input.z
	if move.length() > 1.0:
		move = move.normalized()
	var pos := global_position + move * MOVE_SPEED * (FAST_FACTOR if fast else 1.0) * delta
	pos.x = clampf(pos.x, _limits.position.x - MARGIN, _limits.end.x + MARGIN)
	pos.z = clampf(pos.z, _limits.position.y - MARGIN, _limits.end.y + MARGIN)
	pos.y = clampf(pos.y, Y_MIN, Y_MAX)
	global_position = pos


## Turns the view by a mouse movement of `relative` pixels.
func look(relative: Vector2) -> void:
	yaw -= relative.x * SENSITIVITY
	pitch = clampf(pitch - relative.y * SENSITIVITY, PITCH_MIN, PITCH_MAX)
	global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw, 0.0)), global_position)
	_target = global_transform


## Whether the mouse should be captured by the game right now.
func wants_capture() -> bool:
	return mode == Mode.FREE and not ui_blocked and not mouse_free


## Captures or frees the real mouse to match `wants_capture`.
func apply_mouse() -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if wants_capture() else Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if mode != Mode.FREE:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB:
		mouse_free = not mouse_free
		apply_mouse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and wants_capture() and not _flying():
		look(event.relative)


func _process(delta: float) -> void:
	if mode != Mode.FREE or not wants_capture() or _flying():
		return
	var v := Vector3.ZERO
	v.x = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	v.z = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
	v.y = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
	if v != Vector3.ZERO:
		fly(v, delta, Input.is_physical_key_pressed(KEY_SHIFT))


func _flying() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


func _go_to(target: Transform3D, now: bool) -> void:
	_target = target
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if now or not is_inside_tree():
		global_transform = target
		return
	var from := global_transform
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_method(func(f: float): global_transform = from.interpolate_with(target, f), 0.0, 1.0, TRANSITION)
