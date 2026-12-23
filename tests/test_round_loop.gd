extends RefCounted
## After each round the score changes and the runner starts again.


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
	var runner: AIRunner = main.get_node("AIRunner")
	var start_x := runner.global_position.x

	# The AI reaches the end: -50.
	runner.place_at_progress(runner.track.length() - AIRunner.FINISH_GAP - 0.05)
	for i in 5:
		await t.physics_frame
	t.check(main.score.score == -50 and main.score.round == 1, "crossing is scored")
	t.check(runner.global_position.x > 8.0, "runner waits at the end during the pause")
	# Poll until the reset happens; the runner must then be at the start.
	for i in 240:
		await t.physics_frame
		if runner.global_position.x < 0.0:
			break
	t.check(runner.global_position.x < start_x + 0.5, "runner is back at the start")

	# The AI falls: +100 and the runner moves again. (The crossing moved the game to level 2; let it settle.)
	for i in 10:
		await t.physics_frame
	runner.global_position.y = -4.0
	for i in 5:
		await t.physics_frame
	t.check(main.score.score == 50 and main.score.round == 2, "knock-off is scored")
	for i in 30:
		await t.physics_frame
	var x_before := runner.global_position.x
	for i in 30:
		await t.physics_frame
	t.check(runner.global_position.x > x_before, "runner moves again after the pause")
	main.queue_free()
	await t.physics_frame
