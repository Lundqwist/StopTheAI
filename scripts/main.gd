extends Node3D
## Root of the game scene. Round loop and scoring are added in later stages.

@onready var runner: AIRunner = $AIRunner


func _ready() -> void:
	runner.crossed.connect(func(): print("AI crossed the platform"))
	runner.knocked_off.connect(func(): print("AI knocked off"))
