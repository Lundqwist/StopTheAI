extends Control
## Main menu: Play, Reset score, Quit.

const GAME_SCENE := "res://scenes/main.tscn"

## Where the score is saved. Must match the game's save path.
var save_path := "user://save.cfg"


func _ready() -> void:
	%Play.pressed.connect(play)
	%Reset.pressed.connect(reset_score)
	%Quit.pressed.connect(func(): get_tree().quit())
	_show_best()


func play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


## Clears the saved score, best score and round count.
func reset_score() -> void:
	var keeper := ScoreKeeper.new(save_path)
	keeper.reset()
	keeper.save()
	_show_best()


func _show_best() -> void:
	var keeper := ScoreKeeper.new(save_path)
	keeper.load_saved()
	%Best.text = "Best %d" % keeper.best
