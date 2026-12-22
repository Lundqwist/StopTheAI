extends Node3D
## Root of the game scene. Runs the rounds: the AI crosses or is knocked off, the score changes,
## then the AI starts again.

signal score_changed

## Seconds to wait after a round before the AI starts again.
var round_pause := 2.0
## Where the score is saved. Empty means do not save.
var save_path := "user://save.cfg"
var score: ScoreKeeper

@onready var runner: AIRunner = $AIRunner

var _label: Label


func _ready() -> void:
	# Top-down view: the camera looks straight down, +X is right and -Z is up on the screen.
	$Camera.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, 14, 0))
	$Sun.rotation_degrees = Vector3(-70, 0, 0)
	score = ScoreKeeper.new(save_path)
	score.load_saved()
	runner.crossed.connect(_on_crossed)
	runner.knocked_off.connect(_on_knocked_off)
	_label = Label.new()
	_label.position = Vector2(16, 12)
	var layer := CanvasLayer.new()
	layer.add_child(_label)
	add_child(layer)
	_update_label()


func _on_crossed() -> void:
	score.add_ai_crossed()
	runner.brain.end_round(true)
	_end_round("The AI crossed!")


func _on_knocked_off() -> void:
	score.add_knockoff()
	runner.brain.end_round(false)
	_end_round("Knocked off!")


func _end_round(message: String) -> void:
	score.save()
	score_changed.emit()
	_update_label(message)
	await get_tree().create_timer(round_pause).timeout
	for ball in get_tree().get_nodes_in_group("balls"):
		ball.queue_free()
	runner.reset()
	_update_label()


func _update_label(message := "") -> void:
	_label.text = "Score %d   Best %d   Round %d   AI skill %d%%   %s" % [score.score, score.best, score.round + 1, int(runner.brain.skill() * 100), message]
