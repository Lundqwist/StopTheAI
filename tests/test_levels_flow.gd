extends RefCounted
## Going through the levels: the AI crossing moves on and gives a cannon, a knock-off repeats the level.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.round_pause = 0.2
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	return main


func _cross(t, main: Node3D, frames := 90) -> void:
	var runner: AIRunner = main.get_node("AIRunner")
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	runner.brain_enabled = false
	for i in frames:
		await t.physics_frame
	# After ten rounds the game asks whether to go on: say yes.
	if main.get_tree().paused:
		main.get_node("RunEnd").get_node("%More").pressed.emit()
		for i in 30:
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

	# Across level 2 to 10: every crossing is a fail with one more cannon, and after the last level it is level 1 again.
	for level in range(2, Levels.count()):
		await _cross(t, main)
		t.check(main.level_index == level and main.max_cannons() == 4 + level, "level %d after fail %d" % [level + 1, level])
	await _cross(t, main)
	t.check(main.level_index == 0 and main.max_cannons() == 4 + Levels.count(), "after the last level it starts again at level 1")
	main.queue_free()
	await t.physics_frame

	# A new game starts over.
	main = await _make_main(t)
	t.check(main.level_index == 0 and main.max_cannons() == 4, "a new run starts at level 1 with 4 cannons again")
	main.queue_free()
	await t.physics_frame
