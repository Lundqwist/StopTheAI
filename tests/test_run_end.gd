extends RefCounted
## After every 10 rounds the game asks: 10 more rounds, or done.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	return main


func _finish_round_by_crossing(t, main: Node3D) -> void:
	var runner: AIRunner = main.get_node("AIRunner")
	runner.global_position.x = AIRunner.FINISH_X - 0.05
	for i in 5:
		await t.physics_frame


func run(t) -> void:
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
