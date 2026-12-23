extends RefCounted
## The AI's wall: it is put up when a volley is coming, stops balls, lets the AI through, fades, and needs a cooldown.

const AI := Vector3(0, 0.85, 0)


func _volley(z: float, speed: float) -> Array:
	var list := []
	for i in 6:
		list.append({"id": 200 + i, "pos": Vector3(-0.875 + 0.35 * i, 0.85, z), "vel": Vector3(0, 0, -speed)})
	return list


func _scene(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	# The brain: a wall for a volley that is not on top of it yet, not for a lone ball.
	var b := AIBrain.new(1)
	b.decide(AI, _volley(6.0, 12.0))
	t.check(b.wants_wall() and b.last_ball_dir.y > 0.9, "a volley half a second away makes it want a wall, toward the balls (%s)" % str(b.last_ball_dir))
	b.decide(AI, _volley(2.5, 12.0))
	t.check(not b.wants_wall(), "too late once the volley is nearly there (a roll then)")
	b.decide(AI, _volley(30.0, 12.0))
	t.check(not b.wants_wall(), "not while the volley is still far away")
	b.decide(AI, [{"id": 1, "pos": Vector3(3.0, 0.85, 6.0), "vel": Vector3(0, 0, -12)}])
	t.check(not b.wants_wall(), "not for a single ball it can step away from")
	var easy := AIBrain.new(1)
	var hard := AIBrain.new(1)
	easy.set_difficulty(1)
	hard.set_difficulty(10)
	t.check(is_equal_approx(easy.wall_cooldown, 8.0) and is_equal_approx(hard.wall_cooldown, 5.0), "the cooldown is 8 s at difficulty 1 and 5 s at 10")

	# The wall itself.
	var main := await _scene(t)
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.brain.wall_cooldown = 1.0
	runner.place_at_progress(6.0)
	var walled := [0]
	runner.walled.connect(func(): walled[0] += 1)
	var wall := runner.place_wall(Vector2(0, 1))
	t.check(wall != null and walled[0] == 1 and wall.is_in_group("walls"), "a wall is put up")
	t.check(wall.global_position.distance_to(runner.global_position) < 1.5 and wall.global_position.z > runner.global_position.z + 0.8, "toward the balls, close to the runner")
	t.check(runner.place_wall(Vector2(0, 1)) == null and runner.wall_cooldown_left() > 0.0, "not a second one before the cooldown")
	t.check(wall.collision_layer == Wall.LAYER and runner.collision_mask & Wall.LAYER == 0, "balls see the wall, the runner does not")

	# A ball sent at the runner stops at the wall; the runner is not hit and is not blocked by the wall.
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	var from := runner.global_position + Vector3(0, 0, 3.0)
	ball.global_position = from
	ball.linear_velocity = Vector3(0, 0, -12)
	var hits := [0]
	ball.hit_ai.connect(func(_r): hits[0] += 1)
	for i in 20:
		await t.physics_frame
	t.check(not is_instance_valid(ball) or ball.is_queued_for_deletion(), "the ball is gone")
	t.check(hits[0] == 0 and runner.brain.hits == 0, "and it did not reach the runner")
	runner.global_position = wall.global_position
	await t.physics_frame
	t.check(runner.global_position.distance_to(wall.global_position) < 0.5, "the runner can walk through the wall")

	# It fades away, then the cooldown ends.
	for i in int((Wall.LIFETIME + 0.5) * 60.0):
		await t.physics_frame
	t.check(not is_instance_valid(wall) or wall.is_queued_for_deletion(), "the wall is gone after its lifetime")
	t.check(runner.wall_cooldown_left() == 0.0 and runner.place_wall(Vector2(1, 0)) != null, "after the cooldown it can put up another")
	runner.reset()
	await t.physics_frame
	t.check(main.get_tree().get_nodes_in_group("walls").is_empty() and runner.wall_cooldown_left() == 0.0, "a new round clears walls and starts ready")
	main.queue_free()
	await t.physics_frame

	# In the game: a volley from one side makes it put up a wall and it is not hit.
	main = await _scene(t)
	runner = main.get_node("AIRunner")
	runner.place_at_progress(6.0)
	walled = [0]
	runner.walled.connect(func(): walled[0] += 1)
	var here := runner.global_position
	for i in 6:
		var vb: Ball = load("res://scenes/ball.tscn").instantiate()
		main.add_child(vb)
		vb.global_position = Vector3(here.x - 0.875 + 0.35 * i, here.y, here.z + 6.0)
		vb.linear_velocity = Vector3(0, 0, -12)
	for i in 70:
		await t.physics_frame
	t.check(walled[0] >= 1, "in the game it puts up a wall against a volley (%d walls)" % walled[0])
	t.check(runner.brain.hits == 0, "and the volley does not hit it (%d hits)" % runner.brain.hits)
	main.queue_free()
	await t.physics_frame
