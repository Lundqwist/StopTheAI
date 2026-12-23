extends Control
## Main menu: login state, highscore list, Play, Reset score, Quit.

const GAME_SCENE := "res://scenes/main.tscn"

## Where the score is saved. Must match the game's save path.
var save_path := "user://save.cfg"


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
	%Retry.pressed.connect(refresh_lounge)
	Lounge.login_changed.connect(_show_login)
	Lounge.scores_loaded.connect(_show_scores)
	_show_best()
	_show_login()
	_show_scores()
	refresh_lounge()


## Asks LunaLounge again who is logged in and what the list looks like.
func refresh_lounge() -> void:
	%ListStatus.text = "Loading the list..."
	Lounge.refresh_login()
	Lounge.load_scores()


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


func _exit_tree() -> void:
	Lounge.login_changed.disconnect(_show_login)
	Lounge.scores_loaded.disconnect(_show_scores)


func _show_best() -> void:
	var keeper := ScoreKeeper.new(save_path)
	keeper.load_saved()
	%Best.text = "Best %d" % keeper.best


func _show_login() -> void:
	%Login.text = LoungeApi.login_message(Lounge.state, Lounge.player_name)
	%Retry.visible = not Lounge.is_logged_in() and Lounge.state != "checking"


func _show_scores() -> void:
	for child in %Rows.get_children():
		child.queue_free()
	if Lounge.scores.is_empty():
		%ListStatus.text = "No scores yet. Be the first!" if Lounge.scores_ok else "Could not load the highscore list."
		return
	%ListStatus.text = ""
	var rank := 1
	for entry in Lounge.scores:
		for text in ["%d." % rank, LoungeApi.display_name(entry), str(entry["score"]), LoungeApi.rounds_text(entry)]:
			var label := Label.new()
			label.text = text
			%Rows.add_child(label)
		rank += 1
