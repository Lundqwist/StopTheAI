extends RefCounted
## A ball that hits the runner knocks it off the platform.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	# Aim velocity reaches the target.
	var g := Vector3(0, -9.8 * 0.3, 0)
	var v := Cannon.aim_velocity(Vector3(0, 0.6, 9), Vector3(2, 0.85, 0), 14.0, g)
	var time := Vector3(2, 0.25, -9).length() / 14.0
	var end := Vector3(0, 0.6, 9) + v * time + 0.5 * g * time * time
	t.check(end.distance_to(Vector3(2, 0.85, 0)) < 0.01, "aim_velocity lands on target")

	# A ball on the runner's path knocks it off.
	var main := await _make_main(t)
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	var knocked := [false]
	runner.knocked_off.connect(func(): knocked[0] = true)
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	# The runner moves 0.5 m in the ~0.2 s the ball needs to cross 3 m.
	ball.global_position = Vector3(runner.global_position.x + 0.5, 0.85, 3.0)
	ball.linear_velocity = Vector3(0, 0, -14)
	for i in 300:
		await t.physics_frame
		if knocked[0]:
			break
	t.check(knocked[0], "ball hit makes the runner fall off")
	main.queue_free()
	await t.physics_frame

	# Cooldown: second shot straight after the first is refused.
	main = await _make_main(t)
	var cannon: Cannon = load("res://scenes/cannon.tscn").instantiate()
	main.add_child(cannon)
	cannon.global_position = Vector3(0, 0.6, 9)
	t.check(cannon.fire_at(Vector3(0, 0.85, 0)) != null, "first shot fires")
	t.check(cannon.fire_at(Vector3(0, 0.85, 0)) == null, "second shot is on cooldown")
	main.queue_free()
	await t.physics_frame
