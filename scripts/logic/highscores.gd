class_name Highscores
extends RefCounted
## The local top 10 list: one entry per finished run, best first, kept in a file.

const MAX_ENTRIES := 10

var path: String
## Each entry: {score, rounds, difficulty, date}.
var entries: Array = []


func _init(file := "user://highscores.cfg") -> void:
	path = file


## Adds a finished run. Returns its place on the list (1 is the best), or 0 when it did not make it.
## A score of 0 or less never goes on the list. Among equal scores the older one stays ahead.
func add(score: int, rounds: int, difficulty := 1, date := "") -> int:
	if score <= 0:
		return 0
	var entry := {"score": score, "rounds": rounds, "difficulty": Difficulty.clamped(difficulty), "date": date}
	var place := entries.size()
	for i in entries.size():
		if score > int(entries[i]["score"]):
			place = i
			break
	if place >= MAX_ENTRIES:
		return 0
	entries.insert(place, entry)
	entries.resize(mini(entries.size(), MAX_ENTRIES))
	return place + 1


func save() -> Error:
	if path.is_empty():
		return OK
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"entries": entries}))
	return OK


## Reads the list. A missing or broken file gives an empty list.
func load_saved() -> Error:
	entries = []
	if path.is_empty() or not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return ERR_PARSE_ERROR
	var data = json.data
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("entries")) != TYPE_ARRAY:
		return ERR_PARSE_ERROR
	for raw in data["entries"]:
		if typeof(raw) != TYPE_DICTIONARY or not raw.has("score"):
			continue
		entries.append({"score": int(raw["score"]), "rounds": int(raw.get("rounds", 0)),
				"difficulty": Difficulty.clamped(int(raw.get("difficulty", 1))), "date": str(raw.get("date", ""))})
	entries.sort_custom(func(a, b): return a["score"] > b["score"])
	entries.resize(mini(entries.size(), MAX_ENTRIES))
	return OK


## "N rounds", plus ", difficulty D" when above 1.
static func rounds_text(entry: Dictionary) -> String:
	var text := "%d rounds" % int(entry.get("rounds", 0))
	var difficulty := int(entry.get("difficulty", 1))
	if difficulty > 1:
		text += ", difficulty %d" % difficulty
	return text


## The line under the result about the list.
static func note(place: int) -> String:
	if place > 0:
		return "Your score is on the highscore list, place %d." % place
	return "Your score did not make the highscore list."
