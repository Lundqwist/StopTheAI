class_name Difficulty
extends RefCounted
## The difficulty the player chose before playing: 1 (as the game always was) to 10. Higher difficulty
## makes the AI smarter from the start and multiplies the points, both for knocking it off and for losing to it.
## Pure logic apart from remembering the choice in a settings file.

const MIN := 1
const MAX := 10
## The points multiplier at MAX.
const MAX_MULTIPLIER := 5.0

## The choice, kept for the next time the game starts. Set `path` to "" to not touch the disk (tests do).
static var level := MIN
static var path := "user://settings.cfg"


static func clamped(value: int) -> int:
	return clampi(value, MIN, MAX)


## x1.0 at level 1 to x5.0 at level 10, in equal steps.
static func multiplier(value: int) -> float:
	return 1.0 + (clamped(value) - MIN) * (MAX_MULTIPLIER - 1.0) / (MAX - MIN)


## `base` points at a difficulty, rounded.
static func points(base: int, value: int) -> int:
	return roundi(base * multiplier(value))


## 0 at level 1 to 1 at level 10: how far the AI's starting skill is turned up.
static func boost(value: int) -> float:
	return float(clamped(value) - MIN) / (MAX - MIN)


static func label(value: int) -> String:
	return "Difficulty %d - points x%.1f" % [clamped(value), multiplier(value)]


static func save() -> Error:
	if path.is_empty():
		return OK
	var cfg := ConfigFile.new()
	cfg.set_value("game", "difficulty", level)
	return cfg.save(path)


## Loads the saved choice into `level`. A missing or broken file leaves it as it is.
static func load_saved() -> Error:
	if path.is_empty():
		return ERR_FILE_NOT_FOUND
	var cfg := ConfigFile.new()
	var err := cfg.load(path)
	if err != OK:
		return err
	level = clamped(int(cfg.get_value("game", "difficulty", MIN)))
	return OK
