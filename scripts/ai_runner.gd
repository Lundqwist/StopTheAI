class_name AIRunner
extends CharacterBody3D
## The AI that crosses the platform from -X to +X.

signal crossed

const SPEED := 2.5
const FINISH_X := 9.0
const GRAVITY := 20.0

var _done := false


func _physics_process(delta: float) -> void:
	if _done:
		return
	velocity.x = SPEED
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if global_position.x >= FINISH_X:
		_done = true
		velocity = Vector3.ZERO
		crossed.emit()
