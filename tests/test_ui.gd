extends RefCounted
## HUD, pause and main menu.

const TMP := "user://test_menu.cfg"


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	main.round_pause = 0.5
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	var main := await _make_main(t)
	var hud: Hud = main.get_node("Hud")
	var runner: AIRunner = main.get_node("AIRunner")
	var placer: CannonPlacer = main.get_node("CannonPlacer")

	t.check(hud.get_node("%Score").text == "Score 0", "HUD starts at score 0")
	t.check(hud.get_node("%Cannons").text == "Cannons 0 / 4", "HUD shows cannons 0 / 4")
	t.check(not hud.get_node("%Banner").visible, "no banner before the first round ends")

	placer.place_at(Vector3(-6, 0, 3.5))
	t.check(hud.get_node("%Cannons").text == "Cannons 1 / 4", "HUD counts a placed cannon")
	placer.remove_near(Vector3(-6, 0, 3.5))
	t.check(hud.get_node("%Cannons").text == "Cannons 0 / 4", "HUD counts a removed cannon")

	# Round result banner and score.
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	for i in 5:
		await t.physics_frame
	t.check(hud.get_node("%Banner").visible and "-50" in hud.get_node("%Banner").text, "banner shows the crossing")
	t.check(hud.get_node("%Score").text == "Score -50", "HUD shows the new score")
	t.check(hud.get_node("%Round").text == "Round 2 / 10", "HUD shows the next round")
	for i in 240:
		await t.physics_frame
		if not hud.get_node("%Banner").visible:
			break
	t.check(not hud.get_node("%Banner").visible, "banner goes away when the next round starts")

	# AI skill bar follows the brain.
	runner.brain.record_hit(runner.global_position)
	main._refresh_hud()
	t.check(hud.get_node("%Skill").value > 0.0, "skill bar rises with skill")

	# Pause.
	t.check(not main.pause_menu.visible and not t.paused, "not paused at first")
	main.toggle_pause()
	t.check(t.paused and main.pause_menu.visible, "toggle pauses and shows the overlay")
	main.toggle_pause()
	t.check(not t.paused and not main.pause_menu.visible, "toggle again resumes")
	t.paused = false
	main.queue_free()
	await t.physics_frame

	# Main menu: reset score clears the saved score.
	var keeper := ScoreKeeper.new(TMP)
	keeper.add_knockoff()
	keeper.add_knockoff()
	keeper.save()
	FakeLounge.install('{"error":"not_logged_in"}')
	var menu: Control = load("res://scenes/menu.tscn").instantiate()
	menu.save_path = TMP
	t.root.add_child(menu)
	await t.physics_frame
	t.check(menu.get_node("%Best").text == "Best 200", "menu shows the best score")
	menu.reset_score()
	t.check(menu.get_node("%Best").text == "Best 0", "reset score clears the best score")
	var again := ScoreKeeper.new(TMP)
	again.load_saved()
	t.check(again.best == 0, "reset score is saved")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	menu.queue_free()
	await t.physics_frame
