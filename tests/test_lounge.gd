extends RefCounted
## Talking to LunaLounge: reading the helper's answer, the list, submitting a score.

const LOGGED_IN_REPLY := '{"name":"Luna","token":"secret-token"}\n'


func run(t) -> void:
	_api(t)
	await _client(t)


func _api(t) -> void:
	var ok := LoungeApi.parse_whoami(LOGGED_IN_REPLY)
	t.check(ok["state"] == "logged_in" and ok["name"] == "Luna" and ok["token"] == "secret-token", "whoami: logged in")
	t.check(LoungeApi.parse_whoami("some noise\n" + LOGGED_IN_REPLY)["state"] == "logged_in", "whoami: ignores other lines")
	t.check(LoungeApi.parse_whoami('{"error":"not_logged_in"}')["state"] == "not_logged_in", "whoami: not logged in")
	t.check(LoungeApi.parse_whoami('{"error":"unreachable"}')["state"] == "unreachable", "whoami: unreachable")
	t.check(LoungeApi.parse_whoami('{"error":"bad_arguments"}')["state"] == "helper_error", "whoami: bad arguments")
	t.check(LoungeApi.parse_whoami("")["state"] == "no_helper", "whoami: nothing printed means no helper")
	t.check(LoungeApi.parse_whoami("not json")["state"] == "helper_error", "whoami: garbage")
	t.check(LoungeApi.parse_whoami('{"name":"Luna"}')["state"] == "helper_error", "whoami: name without token")
	t.check(LoungeApi.parse_whoami('{"name":"","token":"x"}')["state"] == "helper_error", "whoami: empty name")

	t.check(LoungeApi.scores_url("https://x.test/", 5) == "https://x.test/v1/games/stop-the-ai/scores?limit=5", "scores url")
	t.check(LoungeApi.submit_url("https://x.test") == "https://x.test/v1/games/stop-the-ai/scores", "submit url")
	var body = JSON.parse_string(LoungeApi.submit_body(420, 10))
	t.check(body["score"] == 420.0 and body["rounds"] == 10.0 and body["difficulty"] == 1.0 and body.size() == 3, "submit body has score, rounds and difficulty 1")
	var hard = JSON.parse_string(LoungeApi.submit_body(2100, 10, 7))
	t.check(hard["difficulty"] == 7.0, "submit body carries the chosen difficulty")

	var list = LoungeApi.parse_scores('{"entries":[{"name":"Luna","score":800,"rounds":30,"achievedAtUtc":"2026-12-22T10:00:00Z","pirate":false},'
			+ '{"name":"Max","score":500,"rounds":20,"achievedAtUtc":"2026-12-22T11:00:00Z","pirate":true}]}')
	t.check(list != null and list.size() == 2, "scores: two entries")
	t.check(list[0]["name"] == "Luna" and list[0]["score"] == 800 and list[0]["rounds"] == 30 and not list[0]["pirate"], "scores: first entry")
	t.check(list[1]["pirate"], "scores: pirate flag")
	t.check(LoungeApi.display_name(list[0]) == "Luna", "a player who owns the game has no mark")
	t.check(LoungeApi.display_name(list[1]) == "Max  [PIRATE]", "a pirate gets the pirate text")
	var empty = LoungeApi.parse_scores('{"entries":[]}')
	t.check(empty != null and empty.is_empty(), "scores: an empty list is a list")
	t.check(LoungeApi.parse_scores("nonsense") == null, "scores: garbage is refused")
	t.check(LoungeApi.parse_scores('{"entries":[{"name":"A","score":"x","rounds":1}]}') == null, "scores: wrong types are refused")
	t.check(LoungeApi.parse_scores('{"something":1}') == null, "scores: no entries is refused")

	t.check(LoungeApi.submit_error(204) == "", "204 means saved")
	t.check(LoungeApi.submit_error(401) == "not_logged_in", "401 means not logged in")
	t.check(LoungeApi.submit_error(400) == "invalid_score", "400 means invalid score")
	t.check(LoungeApi.submit_error(404) == "unknown_game", "404 means unknown game")
	t.check(LoungeApi.submit_error(0) == "unreachable", "0 means unreachable")
	t.check(LoungeApi.submit_error(500) == "server_error", "500 means server error")
	for state in ["logged_in", "not_logged_in", "unreachable", "no_helper", "helper_error", "unknown"]:
		t.check(not LoungeApi.login_message(state, "Luna").is_empty(), "login message for " + state)
	t.check("Luna" in LoungeApi.login_message("logged_in", "Luna"), "login message names the player")


func _client(t) -> void:
	# Logged in.
	var fake := FakeLounge.install(LOGGED_IN_REPLY)
	await Lounge.refresh_login()
	t.check(Lounge.is_logged_in() and Lounge.player_name == "Luna", "client: logged in as Luna")
	t.check(fake.calls_to("whoami").size() == 1 and fake.calls[0][1] == "fake-helper" and fake.calls[0][2] == "https://lounge.test",
			"client: runs the helper with the server")
	t.check(not "secret-token" in LoungeApi.login_message(Lounge.state, Lounge.player_name), "the token is never shown")

	# Not logged in, unreachable, no helper.
	FakeLounge.install('{"error":"not_logged_in"}')
	await Lounge.refresh_login()
	t.check(Lounge.state == "not_logged_in" and not Lounge.is_logged_in() and Lounge.player_name == "", "client: not logged in")
	FakeLounge.install('{"error":"unreachable"}')
	await Lounge.refresh_login()
	t.check(Lounge.state == "unreachable", "client: unreachable")
	fake = FakeLounge.install(LOGGED_IN_REPLY)
	Lounge.whoami_path = ""
	await Lounge.refresh_login()
	t.check(Lounge.state == "no_helper" and fake.calls.is_empty(), "client: no helper path means no helper and no call")

	# The list.
	fake = FakeLounge.install()
	fake.scores_body = '{"entries":[{"name":"Luna","score":800,"rounds":30,"pirate":false}]}'
	await Lounge.load_scores()
	t.check(Lounge.scores_ok and Lounge.scores.size() == 1 and Lounge.scores[0]["score"] == 800, "client: list loaded")
	t.check(fake.calls[0][0] == "GET" and fake.calls[0][1] == "https://lounge.test/v1/games/stop-the-ai/scores?limit=10", "client: asks for the top 10")
	fake.scores_status = 500
	await Lounge.load_scores()
	t.check(not Lounge.scores_ok and Lounge.scores.is_empty(), "client: a failed load gives no list")
	fake.scores_status = 200
	fake.scores_body = "garbage"
	await Lounge.load_scores()
	t.check(not Lounge.scores_ok, "client: a garbled list is a failed load")

	# Submitting.
	fake = FakeLounge.install('{"error":"not_logged_in"}')
	await Lounge.refresh_login()
	t.check(await Lounge.submit_score(100, 10) == "not_logged_in", "submit: not logged in")
	t.check(fake.calls_to("POST").is_empty(), "submit: nothing is sent when not logged in")

	fake = FakeLounge.install(LOGGED_IN_REPLY)
	await Lounge.refresh_login()
	t.check(await Lounge.submit_score(420, 10) == "", "submit: saved")
	var post: Array = fake.calls_to("POST")[0]
	t.check(post[1] == "https://lounge.test/v1/games/stop-the-ai/scores", "submit: posts to the game's list")
	t.check("Authorization: Bearer secret-token" in post[2], "submit: sends the token as a bearer token")
	var sent = JSON.parse_string(post[3])
	t.check(sent["score"] == 420.0 and sent["rounds"] == 10.0, "submit: sends score and rounds")
	fake.submit_status = 404
	t.check(await Lounge.submit_score(1, 1) == "unknown_game", "submit: unknown game")
	fake.submit_status = 400
	t.check(await Lounge.submit_score(1, 1) == "invalid_score", "submit: invalid score")
	fake.submit_status = 0
	t.check(await Lounge.submit_score(1, 1) == "unreachable", "submit: unreachable")
	fake.submit_status = 401
	t.check(await Lounge.submit_score(1, 1) == "not_logged_in" and not Lounge.is_logged_in(), "submit: an ended login is noticed")
