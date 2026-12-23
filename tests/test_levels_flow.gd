extends RefCounted
## Going through the levels: the AI crossing moves on and gives a cannon, a knock-off repeats the level.


func _make_main(t, wait := 0.0) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.round_pause = 0.2
	main.level_wait = wait
	t.root.add_child(main)
	await t.physics_frame
	return main


func _cross(t, main: Node3D, frames := 90) -> void:
	var runner: AIRunner = main.get_node("AIRunner")
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	runner.brain_enabled = false
	for i in frames:
		await t.physics_frame


func run(t) -> void:
	var main := await _make_main(t)
	var hud: Hud = main.get_node("Hud")
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	t.check(main.level_index == 0 and main.max_cannons() == 4 and placer.max_cannons == 4, "a new game starts on level 1 with 4 cannons")
	t.check(hud.get_node("%Level").text == "Level 1: Straight", "the HUD shows the level")

	# The AI gets across: next level, one more cannon, the old cannons are gone.
	placer.place_at(Vector3(0, 0.6, 4))
	placer.place_at(Vector3(3, 0.6, 4))
	await _cross(t, main)
	t.check(main.level_index == 1, "crossing moves on to level 2")
	t.check(main.max_cannons() == 5 and placer.max_cannons == 5, "and gives one more cannon")
	await t.physics_frame
	t.check(placer.positions().is_empty(), "the cannons are cleared on a new level")
	t.check(hud.get_node("%Cannons").text == "Cannons 0 / 5", "the HUD shows the new maximum")
	t.check(hud.get_node("%Level").text == "Level 2: S-bend", "the HUD shows level 2")
	t.check(main.get_node("AIRunner").track == Levels.track(1), "the AI walks the new track")

	# Knocked off: same level, no extra cannon.
	var runner: AIRunner = main.get_node("AIRunner")
	runner.global_position.y = -4.0
	for i in 60:
		await t.physics_frame
	t.check(main.level_index == 1 and main.max_cannons() == 5, "being knocked off repeats the level")

	# Across level 2, 3 and 4: back to level 1 with 8 cannons.
	await _cross(t, main)
	t.check(main.level_index == 2 and main.max_cannons() == 6, "level 3 after the second fail")
	await _cross(t, main)
	t.check(main.level_index == 3 and main.max_cannons() == 7, "level 4 after the third fail")
	await _cross(t, main)
	t.check(main.level_index == 0 and main.max_cannons() == 8, "after the last level it starts again at level 1")
	main.queue_free()
	await t.physics_frame

	# A new game starts over.
	main = await _make_main(t)
	t.check(main.level_index == 0 and main.max_cannons() == 4, "a new run starts at level 1 with 4 cannons again")
	main.queue_free()
	await t.physics_frame

	# On a new level the AI waits for the player to place cannons.
	main = await _make_main(t, 2.0)
	runner = main.get_node("AIRunner")
	await _cross(t, main, 30)
	t.check(main.level_index == 1 and runner.hold, "the AI is held while the player places cannons")
	var banner: Label = main.get_node("Hud").get_node("%Banner")
	t.check(banner.visible and "S-bend" in banner.text, "a banner names the new level")
	var before := runner.global_position
	for i in 20:
		await t.physics_frame
	t.check(runner.global_position.distance_to(before) < 0.01, "the held AI does not move")
	for i in 150:
		await t.physics_frame
	t.check(not runner.hold, "the AI is released after the wait")
	main.queue_free()
	await t.physics_frame
