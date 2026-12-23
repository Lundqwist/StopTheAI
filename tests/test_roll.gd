extends RefCounted
## The AI's roll: it uses it when a hit cannot be avoided, nothing hurts it while it rolls, and it needs a cooldown.

const AI := Vector3(0, 0.85, 0)


func _wall_of_balls() -> Array:
	# Seven balls side by side, all about to arrive: no step or speed gets the AI clear in 0.3 s.
	var list := []
	for i in 11:
		list.append({"id": 100 + i, "pos": Vector3(-1.75 + 0.35 * i, 0.85, 2.5), "vel": Vector3(0, 0, -10)})
	return list


func run(t) -> void:
	# The brain: roll only for a hit that cannot be avoided and is about to land.
	var b := AIBrain.new(1)
	b.decide(AI, _wall_of_balls())
	t.check(b.wants_roll(), "an unavoidable volley about to land makes it want to roll")
	b.decide(AI, [{"id": 1, "pos": Vector3(0, 0.85, 8.0), "vel": Vector3(0, 0, -10)}])
	t.check(not b.wants_roll(), "a single ball that is still far away does not")
	b.decide(AI, [{"id": 2, "pos": Vector3(0, 0.85, 3.0), "vel": Vector3(0, 0, -10)}])
	t.check(not b.wants_roll(), "a single ball it can step away from does not")
	b.decide(AI, [{"id": 3, "pos": Vector3(0, 0.85, 3.0), "vel": Vector3(0, 0, 10)}])
	t.check(not b.wants_roll(), "no ball coming means no roll")
	t.check(b.roll_side(1.2) == -1.0 and b.roll_side(-1.2) == 1.0, "it rolls toward the middle of the track")
	var easy := AIBrain.new(1)
	var hard := AIBrain.new(1)
	easy.set_difficulty(1)
	hard.set_difficulty(10)
	t.check(is_equal_approx(easy.roll_cooldown, 4.5) and is_equal_approx(hard.roll_cooldown, 2.5), "the cooldown is 4.5 s at difficulty 1 and 2.5 s at 10")

	# The runner: a roll moves it sideways, nothing hurts it, and it needs the cooldown.
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.brain.roll_cooldown = 1.0
	runner.place_at_progress(5.0)
	var rolled := [0]
	runner.rolled.connect(func(): rolled[0] += 1)
	var z0 := runner.global_position.z
	t.check(runner.roll(1.0) and runner.is_rolling() and rolled[0] == 1, "a roll starts")
	t.check(not runner.roll(1.0), "not a second one while rolling")
	runner.hit(Vector3(0, 0, -8), 1)
	t.check(runner.brain.hits == 0, "a hit during the roll does nothing")
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	ball.global_position = runner.global_position + Vector3(0, 0, 0.3)
	ball.linear_velocity = Vector3(0, 0, -10)
	for i in 8:
		await t.physics_frame
	t.check(runner.brain.hits == 0 and runner.is_active(), "a ball that reaches it during the roll passes harmlessly")
	for i in 20:
		await t.physics_frame
	t.check(not runner.is_rolling(), "the roll ends after a moment")
	t.check(absf(runner.global_position.z - z0) > 1.0 and absf(runner.global_position.z) < runner.track.half_width_at(runner.progress()), "it moved sideways and stayed on the track")
	t.check(not runner.roll(-1.0) and runner.roll_cooldown_left() > 0.0, "the cooldown holds after a roll")
	for i in 70:
		await t.physics_frame
	t.check(runner.roll_cooldown_left() == 0.0 and runner.roll(-1.0), "after the cooldown it can roll again")
	for i in 60:
		await t.physics_frame
	runner.hit(Vector3(0, 0, -8), 2)
	t.check(runner.brain.hits == 1, "once the roll is over it can be hit again")

	# A new round starts with the roll ready.
	runner.roll(1.0)
	runner.reset()
	t.check(not runner.is_rolling() and runner.roll_cooldown_left() == 0.0, "a new round starts with the roll ready")

	# Rolling at the edge does not take it off the track.
	runner.place_at_progress(5.0)
	runner.global_position.z = runner.track.half_width_at(5.0) - 0.6
	runner.roll(1.0)
	for i in 40:
		await t.physics_frame
	t.check(runner.is_active() and runner.global_position.y > 0.0, "a roll toward the edge stops at the edge")
	main.queue_free()
	await t.physics_frame

	# In the game: a volley it cannot step away from makes it roll once and it is not hit by it.
	main = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	runner = main.get_node("AIRunner")
	runner.place_at_progress(6.0)
	rolled = [0]
	runner.rolled.connect(func(): rolled[0] += 1)
	var here := runner.global_position
	for i in 11:
		var vb: Ball = load("res://scenes/ball.tscn").instantiate()
		main.add_child(vb)
		vb.global_position = Vector3(here.x - 1.75 + 0.35 * i, here.y, 3.0)
		vb.linear_velocity = Vector3(0, 0, -12)
	for i in 50:
		await t.physics_frame
	t.check(rolled[0] == 1, "in the game it rolls when a volley cannot be dodged (%d rolls)" % rolled[0])
	main.queue_free()
	await t.physics_frame
