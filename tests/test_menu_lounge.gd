extends RefCounted
## The main menu shows who is logged in and the highscore list.

const LIST := '{"entries":[{"name":"Luna","score":800,"rounds":30,"pirate":false},{"name":"Max","score":500,"rounds":20,"pirate":true}]}'


func _open_menu(t) -> Control:
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	menu.save_path = ""
	t.root.add_child(menu)
	await t.physics_frame
	await t.physics_frame
	return menu


func _texts(menu: Control) -> Array:
	var list := []
	for child in menu.get_node("%Rows").get_children():
		if not child.is_queued_for_deletion():
			list.append((child as Label).text)
	return list


func run(t) -> void:
	# Logged in, with a list.
	var fake := FakeLounge.install('{"name":"Luna","token":"tok"}')
	fake.scores_body = LIST
	var menu := await _open_menu(t)
	t.check(menu.get_node("%Login").text == "Logged in as Luna", "menu: shows who is logged in")
	t.check(not menu.get_node("%Retry").visible, "menu: no Retry when logged in")
	var texts := _texts(menu)
	t.check(texts.size() == 8, "menu: two rows of four")
	t.check(texts.slice(0, 4) == ["1.", "Luna", "800", "30 rounds"], "menu: the first place")
	t.check(texts.slice(4, 8) == ["2.", "Max  [PIRATE]", "500", "20 rounds"], "menu: a pirate is marked")
	t.check(menu.get_node("%ListStatus").text == "", "menu: no status line when the list is there")
	menu.queue_free()
	await t.physics_frame

	# Not logged in: can retry; the list still shows.
	fake = FakeLounge.install('{"error":"not_logged_in"}')
	fake.scores_body = LIST
	menu = await _open_menu(t)
	t.check("Not logged in" in menu.get_node("%Login").text and "can still play" in menu.get_node("%Login").text, "menu: says how to log in and that play still works")
	t.check(menu.get_node("%Retry").visible, "menu: Retry is shown")
	t.check(_texts(menu).size() == 8, "menu: the list shows without a login")
	fake.whoami_reply = '{"name":"Luna","token":"tok"}'
	menu.get_node("%Retry").pressed.emit()
	await t.physics_frame
	t.check(menu.get_node("%Login").text == "Logged in as Luna" and not menu.get_node("%Retry").visible, "menu: Retry picks up a new login")
	menu.queue_free()
	await t.physics_frame

	# Offline: no list, a message.
	fake = FakeLounge.install('{"error":"unreachable"}')
	fake.scores_status = 0
	menu = await _open_menu(t)
	t.check(menu.get_node("%ListStatus").text == "Could not load the highscore list.", "menu: offline list message")
	t.check(_texts(menu).is_empty(), "menu: no rows when offline")
	t.check("could not be reached" in menu.get_node("%Login").text, "menu: says LunaLounge could not be reached")
	menu.queue_free()
	await t.physics_frame

	# An empty list.
	fake = FakeLounge.install('{"error":"not_logged_in"}')
	menu = await _open_menu(t)
	t.check(menu.get_node("%ListStatus").text == "No scores yet. Be the first!", "menu: empty list message")
	menu.queue_free()
	await t.physics_frame

	# No helper installed.
	FakeLounge.install()
	Lounge.whoami_path = ""
	menu = await _open_menu(t)
	t.check("lounge-whoami.exe" in menu.get_node("%Login").text, "menu: says the helper is missing")
	menu.queue_free()
	await t.physics_frame
