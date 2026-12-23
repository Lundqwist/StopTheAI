extends RefCounted
## After every 10 rounds the game asks: 10 more rounds, or done.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	return main


func _finish_round_by_crossing(t, main: Node3D) -> void:
	var runner: AIRunner = main.get_node("AIRunner")
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	for i in 5:
		await t.physics_frame


func run(t) -> void:
	await run_main(t)
	await run_submit(t)


func run_main(t) -> void:
	var main := await _make_main(t)
	var runner: AIRunner = main.get_node("AIRunner")
	var dialog: RunEnd = main.get_node("RunEnd")
	var finished := []
	main.run_finished.connect(func(score, rounds): finished.append([score, rounds]))

	t.check(main.score.score == 0 and main.score.round == 0, "a run starts at 0")
	t.check(not dialog.visible, "no question before round 10")

	# Round 9 passes without a question.
	main.score.round = 8
	await _finish_round_by_crossing(t, main)
	for i in 30:
		await t.physics_frame
	t.check(main.score.round == 9 and not dialog.visible and not t.paused, "no question after 9 rounds")
	t.check(runner.is_active(), "runner is running again after round 9")

	# Round 10 asks.
	await _finish_round_by_crossing(t, main)
	for i in 30:
		await t.physics_frame
	t.check(main.score.round == 10, "ten rounds played")
	t.check(dialog.visible and t.paused, "question shown and game paused after round 10")
	t.check(dialog.get_node("%Title").text == "10 rounds done", "title names the rounds")
	t.check(not runner.is_active(), "runner waits for the answer")

	# 10 more.
	dialog.get_node("%More").pressed.emit()
	await t.physics_frame
	t.check(not dialog.visible and not t.paused, "10 more closes the question and resumes")
	for i in 10:
		await t.physics_frame
	t.check(runner.is_active() and runner.global_position.x < 0.0, "runner starts round 11 from the start")
	t.check(main.get_node("Hud").get_node("%Round").text == "Round 11 / 20", "HUD counts on to 20")

	# Round 20 asks again; Done finishes the run.
	main.score.round = 19
	main.score.score = 345
	await _finish_round_by_crossing(t, main)
	for i in 30:
		await t.physics_frame
	t.check(dialog.visible and t.paused, "question again after round 20")
	dialog.get_node("%Done").pressed.emit()
	await t.physics_frame
	t.check(finished == [[295, 20]], "run_finished gives score and rounds")
	t.check(dialog.visible and dialog.get_node("%Menu").visible and not dialog.get_node("%More").visible, "result screen with a main menu button")
	t.check("295" in dialog.get_node("%Info").text and "20" in dialog.get_node("%Info").text, "result shows score and rounds")
	t.paused = false
	main.queue_free()
	await t.physics_frame


func _finish_a_run(t, file: String) -> Node3D:
	var main := await _make_main(t)
	main.highscores_path = file
	main.score.round = 9
	main.score.score = 450
	await _finish_round_by_crossing(t, main)
	for i in 30:
		await t.physics_frame
	main.get_node("RunEnd").get_node("%Done").pressed.emit()
	for i in 5:
		await t.physics_frame
	return main


func run_submit(t) -> void:
	# A finished run goes on the local list, with its score, rounds and difficulty.
	var file := "user://test_scores_%d.cfg" % Time.get_ticks_usec()
	Difficulty.level = 4
	var main := await _finish_a_run(t, file)
	var dialog: RunEnd = main.get_node("RunEnd")
	var list := Highscores.new(file)
	list.load_saved()
	t.check(list.entries.size() == 1, "Done saves the run on the list once")
	t.check(list.entries[0]["score"] == main.score.score and main.score.score > 0 and list.entries[0]["rounds"] == 10 and list.entries[0]["difficulty"] == 4, "the run's score, rounds and difficulty are saved")
	t.check(dialog.get_node("%Note").text == "Your score is on the highscore list, place 1.", "the player is told the place")
	t.paused = false
	main.queue_free()
	await t.physics_frame

	# A second, lower run goes below the first.
	main = await _finish_a_run(t, file)
	main.queue_free()
	await t.physics_frame
	list.load_saved()
	t.check(list.entries.size() == 2, "a second run is added")
	Difficulty.level = 1
	t.paused = false
	DirAccess.remove_absolute(file)
