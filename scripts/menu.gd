extends Control
## Main menu: difficulty, highscore list, Play, Reset score, Quit.

const GAME_SCENE := "res://scenes/main.tscn"

## Where the score is saved. Must match the game's save path.
var save_path := "user://save.cfg"
## Where the highscore list is kept.
var highscores_path := "user://highscores.cfg"


func _ready() -> void:
	Difficulty.load_saved()
	%Difficulty.min_value = Difficulty.MIN
	%Difficulty.max_value = Difficulty.MAX
	%Difficulty.step = 1
	%Difficulty.value = Difficulty.level
	%Difficulty.value_changed.connect(_on_difficulty_changed)
	_show_difficulty()
	%Play.pressed.connect(play)
	%Reset.pressed.connect(reset_score)
	%Quit.pressed.connect(func(): get_tree().quit())
	_show_best()
	_show_scores()


func _on_difficulty_changed(value: float) -> void:
	Difficulty.level = Difficulty.clamped(int(value))
	Difficulty.save()
	_show_difficulty()


func _show_difficulty() -> void:
	%DifficultyLabel.text = Difficulty.label(Difficulty.level)


func play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)


## Clears the saved best score.
func reset_score() -> void:
	var keeper := ScoreKeeper.new(save_path)
	keeper.reset()
	keeper.save()
	_show_best()


func _show_best() -> void:
	var keeper := ScoreKeeper.new(save_path)
	keeper.load_saved()
	%Best.text = "Best %d" % keeper.best


func _show_scores() -> void:
	for child in %Rows.get_children():
		child.queue_free()
	var list := Highscores.new(highscores_path)
	list.load_saved()
	if list.entries.is_empty():
		%ListStatus.text = "No scores yet. Be the first!"
		return
	%ListStatus.text = ""
	var rank := 1
	for entry in list.entries:
		for text in ["%d." % rank, str(entry["date"]), str(entry["score"]), Highscores.rounds_text(entry)]:
			var label := Label.new()
			label.text = text
			%Rows.add_child(label)
		rank += 1
