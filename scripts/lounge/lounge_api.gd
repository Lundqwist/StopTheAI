class_name LoungeApi
extends RefCounted
## What the game says to LunaLounge and how it reads the answers. Pure logic, no network.

const GAME_SLUG := "stop-the-ai"
const DEFAULT_SERVER := "https://lounge.lundqwist.se"
const LIST_SIZE := 10

const LOGGED_IN := "logged_in"
const NOT_LOGGED_IN := "not_logged_in"
const UNREACHABLE := "unreachable"
const NO_HELPER := "no_helper"
const HELPER_ERROR := "helper_error"


## Reads what lounge-whoami prints. Returns {state, name, token}; name and token only when logged in.
static func parse_whoami(text: String) -> Dictionary:
	if text.strip_edges().is_empty():
		return {"state": NO_HELPER}
	for line in text.strip_edges().split("\n"):
		var parsed = _parse(line.strip_edges())
		if not parsed is Dictionary:
			continue
		if parsed.has("error"):
			match str(parsed["error"]):
				"not_logged_in":
					return {"state": NOT_LOGGED_IN}
				"unreachable":
					return {"state": UNREACHABLE}
				_:
					return {"state": HELPER_ERROR}
		if parsed.get("name") is String and parsed.get("token") is String \
				and not parsed["name"].is_empty() and not parsed["token"].is_empty():
			return {"state": LOGGED_IN, "name": parsed["name"], "token": parsed["token"]}
	return {"state": HELPER_ERROR}


static func scores_url(server: String, limit: int = LIST_SIZE) -> String:
	return "%s/v1/games/%s/scores?limit=%d" % [server.trim_suffix("/"), GAME_SLUG, limit]


static func submit_url(server: String) -> String:
	return "%s/v1/games/%s/scores" % [server.trim_suffix("/"), GAME_SLUG]


static func submit_body(score: int, rounds: int, difficulty := 1) -> String:
	return JSON.stringify({"score": score, "rounds": rounds, "difficulty": difficulty})


## The list from the server as an Array of {name, score, rounds, pirate, difficulty}. Null when the answer is not a list.
static func parse_scores(text: String):
	var parsed = _parse(text)
	if not parsed is Dictionary or not parsed.get("entries") is Array:
		return null
	var list := []
	for e in parsed["entries"]:
		if not e is Dictionary or not e.get("name") is String or not e.get("score") is float \
				or not e.get("rounds") is float:
			return null
		list.append({
			"name": e["name"], "score": int(e["score"]), "rounds": int(e["rounds"]),
			"pirate": e.get("pirate") == true,
			"difficulty": int(e["difficulty"]) if e.get("difficulty") is float else 1,
		})
	return list


## The rounds as the list shows them, with the difficulty when it is above 1 (like the lounge does).
static func rounds_text(entry: Dictionary) -> String:
	var text := "%d rounds" % entry["rounds"]
	if int(entry.get("difficulty", 1)) > 1:
		text += ", difficulty %d" % entry["difficulty"]
	return text


## The name as the list shows it: pirates get the lounge's own mark.
static func display_name(entry: Dictionary) -> String:
	return entry["name"] + ("  [PIRATE]" if entry["pirate"] else "")


## Turns the answer to a submitted score into "" (saved) or an error word.
static func submit_error(status: int) -> String:
	match status:
		204, 200:
			return ""
		401:
			return NOT_LOGGED_IN
		400:
			return "invalid_score"
		404:
			return "unknown_game"
		0:
			return UNREACHABLE
		_:
			return "server_error"


## One sentence for the player about what happened to the submitted score.
static func submit_message(error: String) -> String:
	match error:
		"":
			return "Your score is on the highscore list."
		NOT_LOGGED_IN:
			return "You are not logged in to LunaLounge, so the score was not saved."
		UNREACHABLE:
			return "LunaLounge could not be reached, so the score was not saved."
		"unknown_game":
			return "This game is not registered on the LunaLounge server yet, so the score was not saved."
		_:
			return "The score could not be saved (%s)." % error


## One sentence for the main menu about the login.
static func login_message(state: String, player_name: String) -> String:
	match state:
		LOGGED_IN:
			return "Logged in as %s" % player_name
		NOT_LOGGED_IN:
			return "Not logged in. Log in with LunaLounge, then press Retry. You can still play, but scores are not saved."
		UNREACHABLE:
			return "LunaLounge could not be reached. Scores are not saved."
		NO_HELPER:
			return "LunaLounge helper (lounge-whoami.exe) not found. You can still play, but scores are not saved."
		HELPER_ERROR:
			return "LunaLounge helper gave an unexpected answer. Scores are not saved."
		_:
			return "Checking LunaLounge..."


## JSON.parse_string without the error message the engine prints for text that is not JSON.
static func _parse(text: String):
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	return json.data
