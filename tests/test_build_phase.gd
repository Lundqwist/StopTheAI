extends RefCounted
## Before a run the player places and moves cannons, then presses Start; during the run they are locked.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	var main := await _make_main(t)
	var runner: AIRunner = main.get_node("AIRunner")
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	var hud: Hud = main.get_node("Hud")
	var start: Button = hud.get_node("%Start")

	# A new game begins in the build phase.
	t.check(main.building and runner.hold and not placer.locked, "a game starts in the build phase")
	t.check(start.visible and "drag" in hud.get_node("%Hint").text, "the Start button and the build hint show")
	t.check("Level 1" in hud.get_node("%Banner").text, "the banner names the level")
	var before := runner.global_position
	for i in 40:
		await t.physics_frame
	t.check(runner.global_position.distance_to(before) < 0.01, "the AI waits on the pad")

	# Place, pick up and move cannons.
	var a := placer.place_at(Vector3(0, 0.6, 4))
	var b := placer.place_at(Vector3(4, 0.6, 4))
	t.check(a != null and b != null, "cannons can be placed in the build phase")
	t.check(placer.cannon_near(Vector3(0.3, 0.6, 4.2)) == a, "a cannon can be picked up by clicking near it")
	t.check(placer.cannon_near(Vector3(-6, 0.6, 4)) == null, "nothing to pick up away from the cannons")
	t.check(placer.move_cannon(a, Vector3(-4, 0.6, -4)) and a.global_position.is_equal_approx(Vector3(-4, 0.6, -4.0)), "a cannon can be moved to another spot")
	t.check(not placer.move_cannon(a, Vector3(0, 0.6, 0)) and a.global_position.is_equal_approx(Vector3(-4, 0.6, -4.0)), "not onto the track: it stays where it was")
	t.check(not placer.move_cannon(a, Vector3(4.5, 0.6, 4)) and a.global_position.is_equal_approx(Vector3(-4, 0.6, -4.0)), "not on top of another cannon")
	t.check(placer.move_cannon(a, Vector3(-3.5, 0.6, -4)), "a small move beside its own old spot is fine")

	# Start: the run begins and the cannons are locked.
	start.pressed.emit()
	t.check(not main.building and placer.locked and not runner.hold and not start.visible, "Start begins the run")
	t.check(placer.place_at(Vector3(-8, 0.6, 4)) == null, "no new cannons during the run")
	t.check(not placer.remove_near(Vector3(4, 0.6, 4)) and placer.positions().size() == 2, "no removing during the run")
	t.check(not placer.move_cannon(b, Vector3(6, 0.6, 4)) and b.global_position.is_equal_approx(Vector3(4, 0.6, 4)), "no moving during the run")
	var x0 := runner.global_position.x
	for i in 30:
		await t.physics_frame
	t.check(runner.global_position.x > x0 + 0.5, "the AI walks")

	# Knocked off in the middle of a batch: straight on to the next round, no build phase.
	runner.global_position.y = -4.0
	for i in 40:
		await t.physics_frame
	t.check(not main.building and runner.is_active(), "a knock-off goes straight to the next round")
	t.check(placer.positions().size() == 2, "the cannons stay")

	# Crossing: next level, cannons gone, build phase again with one more cannon.
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	for i in 40:
		await t.physics_frame
	t.check(main.level_index == 1 and main.building and runner.hold, "after a fail the next level starts in the build phase")
	t.check(not placer.locked and placer.positions().is_empty() and placer.max_cannons == 5, "empty and unlocked, with 5 cannons")
	t.check(start.visible and "Level 2" in hud.get_node("%Banner").text, "Start and the level name show again")

	# Spacebar and the button both start; a second press changes nothing.
	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.pressed = true
	main._unhandled_input(space)
	t.check(not main.building and not runner.hold, "Space starts the run")
	main.queue_free()
	await t.physics_frame

	# After ten rounds and "10 more", the cannons stay and can be moved before the next ten.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	placer = main.get_node("CannonPlacer")
	main.get_node("Hud").get_node("%Start").pressed.emit()
	main.score.round = 9
	main.score.score = 0
	t.check(placer.locked, "locked during the run")
	runner.global_position.y = -4.0
	for i in 40:
		await t.physics_frame
	var dialog: RunEnd = main.get_node("RunEnd")
	t.check(dialog.visible, "the question comes after ten rounds")
	dialog.answered.emit(true)
	for i in 10:
		await t.physics_frame
	t.check(main.building and runner.hold and not placer.locked and main.level_index == 0, "10 more rounds start with a build phase on the same level")
	t.paused = false
	main.queue_free()
	await t.physics_frame
