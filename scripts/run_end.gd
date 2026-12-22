class_name RunEnd
extends CanvasLayer
## Shown after every 10 rounds: go on for 10 more, or finish the run. Finishing shows the result.

## `more` is true for "10 more rounds" and false for "Done".
signal answered(more: bool)
signal menu_requested


func _ready() -> void:
	%More.pressed.connect(func(): answered.emit(true))
	%Done.pressed.connect(func(): answered.emit(false))
	%Menu.pressed.connect(func(): menu_requested.emit())


func show_question(score: int, rounds: int) -> void:
	%Title.text = "%d rounds done" % rounds
	%Info.text = "Score %d\nPlay %d more rounds, or are you done?" % [score, ScoreKeeper.ROUNDS_PER_BATCH]
	%More.text = "%d more rounds" % ScoreKeeper.ROUNDS_PER_BATCH
	%More.visible = true
	%Done.visible = true
	%Menu.visible = false
	visible = true


func show_result(score: int, rounds: int) -> void:
	%Title.text = "Run finished"
	%Info.text = "Score %d after %d rounds" % [score, rounds]
	%More.visible = false
	%Done.visible = false
	%Menu.visible = true
	visible = true
