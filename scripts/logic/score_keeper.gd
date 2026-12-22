class_name ScoreKeeper
extends RefCounted
## Keeps the score and round count, and saves them to a file.

const KNOCKOFF_POINTS := 100
const CROSSED_POINTS := -50

var score := 0
## Rounds finished so far.
var round := 0
## Highest score reached.
var best := 0
var path: String


func _init(save_path: String = "user://save.cfg") -> void:
	path = save_path


func add_knockoff() -> void:
	_finish_round(KNOCKOFF_POINTS)


func add_ai_crossed() -> void:
	_finish_round(CROSSED_POINTS)


func reset() -> void:
	score = 0
	round = 0
	best = 0


## Saves to `path`. Does nothing if the path is empty.
func save() -> Error:
	if path.is_empty():
		return OK
	var cfg := ConfigFile.new()
	cfg.set_value("score", "score", score)
	cfg.set_value("score", "round", round)
	cfg.set_value("score", "best", best)
	return cfg.save(path)


## Loads from `path`. A missing or broken file keeps the current values.
func load_saved() -> Error:
	if path.is_empty():
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	score = int(cfg.get_value("score", "score", 0))
	round = int(cfg.get_value("score", "round", 0))
	best = int(cfg.get_value("score", "best", 0))
	return OK


func _finish_round(points: int) -> void:
	score += points
	round += 1
	best = maxi(best, score)
