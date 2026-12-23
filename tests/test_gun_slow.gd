extends RefCounted
## Machine gun hits only slow the runner: they add up, fade, never push, and are capped.


func _runner(t) -> Array:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.place_at_progress(5.0)
	return [main, runner]


## Metres walked along the track in `frames` physics frames.
func _walk(t, runner: AIRunner, frames: int) -> float:
	var from := runner.progress()
	for i in frames:
		await t.physics_frame
	return runner.progress() - from


func run(t) -> void:
	var gun: Dictionary = Cannon.KINDS["gun"]
	var made := await _runner(t)
	var main: Node3D = made[0]
	var runner: AIRunner = made[1]

	var free := await _walk(t, runner, 30)
	t.check(free > 0.5, "a free runner walks (%.2f m in 30 frames)" % free)

	# One gun hit: no push sideways or back, a little slower.
	runner.place_at_progress(5.0)
	var before := runner.global_position
	runner.hit(Vector3.ZERO, 1, gun.weight, gun.slow)
	var one := await _walk(t, runner, 30)
	t.check(one < free and one > free * 0.6, "one hit slows a little (%.2f vs %.2f)" % [one, free])
	t.check(absf(runner.global_position.z - before.z) < 0.05, "and does not push it sideways")

	# Many hits: strongly slowed, but never stopped.
	runner.place_at_progress(5.0)
	for i in 8:
		runner.hit(Vector3.ZERO, 10 + i, gun.weight, gun.slow)
	var many := await _walk(t, runner, 30)
	t.check(many < free * 0.5 and many > 0.0, "many hits slow it a lot but not to a stop (%.2f vs %.2f)" % [many, free])

	# A steady stream, one hit every 0.2 s like the gun fires: the slow builds up and holds.
	runner.place_at_progress(5.0)
	for i in 10:
		runner.hit(Vector3.ZERO, 200 + i, gun.weight, gun.slow)
		await _walk(t, runner, 12)
	var stream := await _walk(t, runner, 6)
	t.check(stream < free * 0.2 * 0.5, "a steady stream keeps it crawling (%.2f vs %.2f)" % [stream, free * 0.2])

	# The slow fades.
	for i in 120:
		await t.physics_frame
	runner.place_at_progress(5.0)
	var after := await _walk(t, runner, 30)
	t.check(after > free * 0.95, "the slow is gone after a while (%.2f vs %.2f)" % [after, free])

	# A gun ball that hits does the same through the ball itself.
	runner.place_at_progress(5.0)
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	ball.knock_scale = gun.knock
	ball.hit_weight = gun.weight
	ball.slow = gun.slow
	ball.global_position = runner.global_position + Vector3(0, 0.2, 0.2)
	ball.linear_velocity = Vector3(0, 0, -16)
	var hits := [0]
	ball.hit_ai.connect(func(_r): hits[0] += 1)
	for i in 10:
		await t.physics_frame
	t.check(hits[0] == 1, "a gun ball hits the runner")
	t.check(runner.global_position.z > -0.5 and runner.global_position.z < 0.5, "and leaves it on the track")

	# Normal hits still push, and do not slow.
	runner.place_at_progress(5.0)
	for i in 120:
		await t.physics_frame
	runner.place_at_progress(5.0)
	runner.hit(Vector3(0, 0, -6), 99)
	await t.physics_frame
	await t.physics_frame
	t.check(runner.global_position.z < -0.01, "a normal hit still pushes the runner")

	# The AI does not dodge bullets that only slow it, so they land; it still dodges normal balls.
	for b in main.get_tree().get_nodes_in_group("balls"):
		b.free()
	var slow_ball: Ball = load("res://scenes/ball.tscn").instantiate()
	slow_ball.knock_scale = 0.0
	slow_ball.slow = 0.35
	main.add_child(slow_ball)
	slow_ball.global_position = Vector3(0, 0.5, 8)
	var plain_ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(plain_ball)
	plain_ball.global_position = Vector3(1, 0.5, 8)
	var seen: Array = runner._visible_balls(runner.progress())
	t.check(seen.size() == 1 and seen[0]["id"] == plain_ball.get_instance_id(), "the AI only watches balls that push")
	main.queue_free()
	await t.physics_frame
