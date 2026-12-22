extends Node3D
## Root of the game scene. Round loop and scoring are added in later stages.

@onready var runner: AIRunner = $AIRunner


func _ready() -> void:
	runner.crossed.connect(_on_runner_crossed)


func _on_runner_crossed() -> void:
	print("AI crossed the platform")
