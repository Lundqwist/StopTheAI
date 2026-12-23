extends RefCounted
## The runner uses its brain: it dodges a ball that would hit it, and learns when it is hit.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	return main


func _shoot(main: Node3D, runner: AIRunner) -> void:
	# Out on the platform: the blue start pad is safe.
	runner.global_position.x = -3.0
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	ball.global_position = Vector3(runner.global_position.x + 0.55, 0.85, 3.0)
	ball.linear_velocity = Vector3(0, 0.3, -14)


func run(t) -> void:
	# With the brain on, the runner dodges a ball aimed at it.
	var main := await _make_main(t)
	var runner: AIRunner = main.get_node("AIRunner")
	var knocked := [false]
	runner.knocked_off.connect(func(): knocked[0] = true)
	_shoot(main, runner)
	for i in 120:
		await t.physics_frame
	t.check(not knocked[0], "runner with a brain dodges the ball")
	t.check(runner.brain.hits == 0, "the dodged ball did not hit")
	t.check(runner.brain.dodges >= 1, "the dodge was recorded")
	main.queue_free()
	await t.physics_frame

	# A direct hit teaches the brain.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	_shoot(main, runner)
	for i in 30:
		await t.physics_frame
	t.check(runner.brain.hits == 1, "the hit is recorded")
	t.check(runner.brain.skill() > 0.0, "skill rises after a hit")
	main.queue_free()
	await t.physics_frame
