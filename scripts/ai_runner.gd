class_name AIRunner
extends CharacterBody3D
## The AI that crosses the platform from -X to +X.

signal crossed
signal knocked_off
## Emitted when a ball hits the runner.
signal hit_received

const SPEED := 2.5
const FINISH_X := 9.0
## The blue start pad covers x from -9.9 to -8.1. The runner cannot be hit while it stands on it.
const SAFE_X_MAX := -8.1
const GRAVITY := 20.0
const FALL_LIMIT_Y := -3.0
## How fast knockback fades, per second.
const KNOCK_DECAY := 3.0
## While knocked back harder than this the runner cannot steer.
const STUN_LIMIT := 0.5
const LATERAL_SPEED := 3.0

## Set to false to make the runner walk straight (used by tests that are not about the AI).
var brain_enabled := true
var brain := AIBrain.new(randi())
var _done := false
var _knock := Vector3.ZERO
var _start: Transform3D
var _anim: AnimationPlayer


func _ready() -> void:
	_start = global_transform
	add_to_group("ai_runner")
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim != null and not _anim.get_animation_list().is_empty():
		var anim_name := _anim.get_animation_list()[0]
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		_anim.play(anim_name)


## True while the runner is still crossing (not knocked off and not across).
func is_active() -> bool:
	return not _done


## True while the runner stands on the blue start pad, where nothing can hit it.
func is_safe() -> bool:
	return global_position.x < SAFE_X_MAX


## Puts the runner back at the start for a new round.
func reset() -> void:
	global_transform = _start
	velocity = Vector3.ZERO
	_knock = Vector3.ZERO
	_done = false
	if _anim != null:
		_anim.play()


## Called by a ball. `impulse` is a velocity that fades over time.
func hit(impulse: Vector3, ball_id: int = -1) -> void:
	if _done or is_safe():
		return
	brain.record_hit(global_position, ball_id)
	hit_received.emit()
	_knock += Vector3(impulse.x, 0.0, impulse.z)


func _physics_process(delta: float) -> void:
	if _done:
		return
	_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * _knock.length() * delta)
	var factor := 1.0
	var lateral := 0.0
	if brain_enabled and _knock.length() < STUN_LIMIT:
		var d := brain.decide(global_position, _visible_balls())
		factor = d.x
		lateral = clampf((d.y - global_position.z) * 6.0, -LATERAL_SPEED, LATERAL_SPEED)
	if _anim != null:
		_anim.speed_scale = factor
	velocity.x = SPEED * factor + _knock.x
	velocity.z = lateral + _knock.z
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
	if _anim != null:
		_anim.pause()
	velocity = Vector3.ZERO


func _visible_balls() -> Array:
	var list := []
	for b: Ball in get_tree().get_nodes_in_group("balls"):
		list.append({"id": b.get_instance_id(), "pos": b.global_position, "vel": b.linear_velocity})
	return list
