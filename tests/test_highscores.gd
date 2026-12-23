extends RefCounted
## The local highscore list and the main menu showing it.


func run(t) -> void:
	var list := Highscores.new("")
	t.check(list.add(0, 10) == 0 and list.add(-50, 10) == 0 and list.entries.is_empty(), "a score of 0 or less is not listed")
	t.check(list.add(500, 10, 1, "2026-12-01") == 1, "the first score takes place 1")
	t.check(list.add(900, 20, 3) == 1 and list.entries[1]["score"] == 500, "a better score goes first")
	t.check(list.add(500, 10) == 3, "an equal score goes behind the older one")
	t.check(list.add(700, 10, 99) == 2 and list.entries[1]["difficulty"] == 10, "difficulty is kept within 1 to 10")
	for i in 20:
		list.add(1000 + i, 10)
	t.check(list.entries.size() == Highscores.MAX_ENTRIES, "the list holds only the top 10")
	t.check(list.add(5, 10) == 0, "a score too low for a full list is not added")
	t.check(list.entries[0]["score"] == 1019 and list.entries[9]["score"] == 1010, "best first, lowest dropped")

	t.check(Highscores.rounds_text({"rounds": 10, "difficulty": 1}) == "10 rounds", "row: no difficulty at 1")
	t.check(Highscores.rounds_text({"rounds": 20, "difficulty": 5}) == "20 rounds, difficulty 5", "row: difficulty above 1")
	t.check("place 3" in Highscores.note(3) and "did not make" in Highscores.note(0), "notes for on and off the list")

	# Saved and read back; a broken file gives an empty list.
	var file := "user://test_hs_%d.cfg" % Time.get_ticks_usec()
	var saved := Highscores.new(file)
	saved.add(800, 30, 6, "2026-12-23")
	saved.add(300, 10)
	t.check(saved.save() == OK, "the list can be saved")
	var back := Highscores.new(file)
	t.check(back.load_saved() == OK and back.entries == saved.entries, "and is read back the same")
	var broken := FileAccess.open(file, FileAccess.WRITE)
	broken.store_string("not json")
	broken.close()
	t.check(back.load_saved() != OK and back.entries.is_empty(), "a broken file gives an empty list")
	DirAccess.remove_absolute(file)
	t.check(Highscores.new(file).load_saved() != OK, "a missing file is not an error for the game")

	# The menu shows the list, or says it is empty.
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	menu.save_path = ""
	menu.highscores_path = file
	t.root.add_child(menu)
	await t.physics_frame
	t.check(menu.get_node("%ListStatus").text == "No scores yet. Be the first!", "menu: empty list message")
	menu.queue_free()
	await t.physics_frame
	saved.save()
	menu = load("res://scenes/menu.tscn").instantiate()
	menu.save_path = ""
	menu.highscores_path = file
	t.root.add_child(menu)
	await t.physics_frame
	var texts := []
	for child in menu.get_node("%Rows").get_children():
		texts.append((child as Label).text)
	t.check(texts == ["1.", "2026-12-23", "800", "30 rounds, difficulty 6", "2.", "", "300", "10 rounds"], "menu: rows show place, date, score and rounds")
	t.check(menu.get_node("%ListStatus").text == "", "menu: no status line when there are scores")
	menu.queue_free()
	await t.physics_frame
	DirAccess.remove_absolute(file)
