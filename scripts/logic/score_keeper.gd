class_name ScoreKeeper
extends RefCounted
## Keeps the score and round count of the current run, and the best score, which is saved to a file.

const KNOCKOFF_POINTS := 100
const CROSSED_POINTS := -50
## A run asks whether to go on after this many rounds.
const ROUNDS_PER_BATCH := 10

## The difficulty of this run (see Difficulty): it multiplies both kinds of points.
var difficulty := Difficulty.MIN
var score := 0
## Rounds finished so far.
var round := 0
## Highest score reached.
var best := 0
var path: String


func _init(save_path: String = "user://save.cfg") -> void:
	path = save_path


func add_knockoff() -> void:
	_finish_round(knockoff_points())


func add_ai_crossed() -> void:
	_finish_round(crossed_points())


## The points for knocking the AI off, and the penalty (negative) when it gets across, at this difficulty.
func knockoff_points() -> int:
	return Difficulty.points(KNOCKOFF_POINTS, difficulty)


func crossed_points() -> int:
	return Difficulty.points(CROSSED_POINTS, difficulty)


## True when the rounds played so far fill a batch of 10 (10, 20, ...).
func batch_done() -> bool:
	return round > 0 and round % ROUNDS_PER_BATCH == 0


## The round number the current batch ends with (10 while playing rounds 1 to 10, then 20, ...).
func batch_end() -> int:
	return (round / ROUNDS_PER_BATCH + 1) * ROUNDS_PER_BATCH


func reset() -> void:
	score = 0
	round = 0
	best = 0


## Saves the best score to `path`. Does nothing if the path is empty.
func save() -> Error:
	if path.is_empty():
		return OK
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	return cfg.save(path)


## Loads the best score from `path`. A run always starts at 0, so the run score is not loaded.
## A missing or broken file keeps the current values.
func load_saved() -> Error:
	if path.is_empty():
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	best = int(cfg.get_value("score", "best", 0))
	return OK


func _finish_round(points: int) -> void:
	score += points
	round += 1
	best = maxi(best, score)
