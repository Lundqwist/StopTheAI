class_name Ball
extends RigidBody3D
## A ball shot by the player. Knocks the AI runner when it touches it.

signal hit_ai(runner: AIRunner)

const LIFETIME := 4.0
## How much of the ball's velocity is passed to the runner as knockback.
const KNOCK_FACTOR := 0.8

## How hard this ball pushes compared with a normal one, and how much a hit teaches the AI.
var knock_scale := 1.0
var hit_weight := 1.0
## How much of the runner's speed this hit takes away for a while.
var slow := 0.0

var _spent := false


func _ready() -> void:
	add_to_group("balls")
	Effects.trail(self, Color(1.0, 0.55, 0.15), 0.16, 10)
	collision_mask |= Wall.LAYER
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	get_tree().create_timer(LIFETIME).timeout.connect(queue_free)


func _on_body_entered(body: Node) -> void:
	if _spent:
		return
	if body is Wall or body.is_in_group("barriers"):
		_spent = true
		Effects.explosion(get_parent(), global_position, Color(0.4, 0.75, 1.0), 0.4)
		queue_free()
		return
	if not body is AIRunner:
		return
	_spent = true
	var runner := body as AIRunner
	if runner.is_safe() or runner.is_rolling():
		queue_free()
		return
	runner.hit(linear_velocity * KNOCK_FACTOR * knock_scale, get_instance_id(), hit_weight, slow)
	if slow > 0.0:
		# Machine-gun bullets hit often: a small burst is enough.
		Effects.burst(get_parent(), global_position, Color(1.0, 0.55, 0.15), 20, 4.0)
	else:
		Effects.explosion(get_parent(), global_position, Color(1.0, 0.55, 0.15), 0.6)
	Sfx.play(self, "hit")
	hit_ai.emit(runner)
	queue_free()
