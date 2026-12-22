class_name AIRunner
extends CharacterBody3D
## The AI that crosses the platform from -X to +X.

signal crossed
signal knocked_off

const SPEED := 2.5
const FINISH_X := 9.0
const GRAVITY := 20.0
const FALL_LIMIT_Y := -3.0
## How fast knockback fades, per second.
const KNOCK_DECAY := 3.0

var _done := false
var _knock := Vector3.ZERO
var _start: Transform3D


func _ready() -> void:
	_start = global_transform
	add_to_group("ai_runner")


## True while the runner is still crossing (not knocked off and not across).
func is_active() -> bool:
	return not _done


## Puts the runner back at the start for a new round.
func reset() -> void:
	global_transform = _start
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_done = false


## Called by a ball. `impulse` is a velocity that fades over time.
func hit(impulse: Vector3) -> void:
	if _done:
		return
	_knock += Vector3(impulse.x, 0.0, impulse.z)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * _knock.length() * delta)
	velocity.x = SPEED + _knock.x
	velocity.z = _knock.z
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.y < FALL_LIMIT_Y:
		_finish()
		knocked_off.emit()
	elif global_position.x >= FINISH_X:
		_finish()
		crossed.emit()


func _finish() -> void:
	_done = true
	velocity = Vector3.ZERO
