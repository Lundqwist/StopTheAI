class_name LoungeClient
extends Node
## The game's link to LunaLounge (an autoload called Lounge). The player logs in with LunaLounge, not here:
## the helper lounge-whoami.exe tells the game who is logged in, and the game then talks to the server.
## The session token stays in memory.

signal login_changed
signal scores_loaded

var server := LoungeApi.DEFAULT_SERVER
## Path of lounge-whoami.exe; empty when it cannot be found.
var whoami_path := ""
## Something with whoami(path, server) and http(method, url, headers, body); a fake in tests.
var transport

var state := "unknown"
var player_name := ""
## The list from the server: {name, score, rounds, pirate}.
var scores: Array = []
## False until a list has been loaded, and when the last load failed.
var scores_ok := false

var _token := ""


func _ready() -> void:
	# The game is paused while the result screen waits for the score to be saved, and a paused
	# HTTPRequest never finishes. Everything under this node keeps running.
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not OS.get_environment("LUNALOUNGE_SERVER").is_empty():
		server = OS.get_environment("LUNALOUNGE_SERVER")
	whoami_path = _find_whoami()
	var real := LoungeTransport.new()
	add_child(real)
	transport = real


func is_logged_in() -> bool:
	return state == LoungeApi.LOGGED_IN


## Asks the helper who is logged in.
func refresh_login() -> void:
	state = "checking"
	player_name = ""
	_token = ""
	login_changed.emit()
	var text: String = ""
	if not whoami_path.is_empty():
		text = await transport.whoami(whoami_path, server)
	var who := LoungeApi.parse_whoami(text)
	state = who["state"]
	player_name = who.get("name", "")
	_token = who.get("token", "")
	login_changed.emit()


func load_scores() -> void:
	var reply: Dictionary = await transport.http("GET", LoungeApi.scores_url(server), PackedStringArray(), "")
	var list = LoungeApi.parse_scores(reply["body"]) if reply["status"] == 200 else null
	scores_ok = list != null
	scores = list if scores_ok else []
	scores_loaded.emit()


## Adds a finished run to the list. Returns "" when it was saved, otherwise an error word.
func submit_score(score: int, rounds: int, difficulty := 1) -> String:
	if not is_logged_in():
		return LoungeApi.NOT_LOGGED_IN
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + _token])
	var reply: Dictionary = await transport.http("POST", LoungeApi.submit_url(server), headers,
			LoungeApi.submit_body(score, rounds, difficulty))
	var error := LoungeApi.submit_error(reply["status"])
	if error == LoungeApi.NOT_LOGGED_IN:
		state = LoungeApi.NOT_LOGGED_IN
		_token = ""
		login_changed.emit()
	return error


func _find_whoami() -> String:
	var from_env := OS.get_environment("LUNALOUNGE_WHOAMI")
	if not from_env.is_empty():
		return from_env
	var beside_game := OS.get_executable_path().get_base_dir().path_join("lounge-whoami.exe")
	return beside_game if FileAccess.file_exists(beside_game) else ""
