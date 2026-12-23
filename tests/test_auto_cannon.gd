extends RefCounted
## Placed cannons shoot at the AI on their own, and the placer enforces the rules.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	# Lead point: a target moving away at the same speed as the ball is never caught up with a
	# finite distance, so use a slower target and check the ball and target meet.
	var origin := Vector3(0, 0.6, 4)
	var target := Vector3(-9, 0.85, 0)
	var vel := Vector3(2.5, 0, 0)
	var p := Cannon.lead_point(origin, target, vel, 14.0)
	var tt := origin.distance_to(p) / 14.0
	t.check((target + vel * tt).distance_to(p) < 0.05, "lead point meets the moving target")

	var main := await _make_main(t)
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false

	t.check(placer.place_at(Vector3(0, 0, 0)) == null, "placer refuses the platform")
	var cannon := placer.place_at(Vector3(-6, 0, 3.5))
	t.check(cannon != null, "placer accepts a spot in the zone")
	t.check(placer.place_at(Vector3(-6.2, 0, 3.5)) == null, "placer refuses an overlapping cannon")
	for x in [-2.0, 2.0, 6.0]:
		placer.place_at(Vector3(x, 0, 3.5))
	t.check(placer.positions().size() == 4, "four cannons placed")
	t.check(placer.place_at(Vector3(0, 0, -4)) == null, "placer refuses a fifth cannon")
	t.check(placer.remove_near(Vector3(-2.2, 0, 3.4)), "right click removes a cannon")
	await t.physics_frame
	t.check(placer.positions().size() == 3, "three cannons left")
	t.check(not placer.remove_near(Vector3(0, 0, -5)), "nothing to remove far from cannons")

	# The cannons shoot the runner off the platform on their own.
	var knocked := [false]
	runner.knocked_off.connect(func(): knocked[0] = true)
	for i in 900:
		await t.physics_frame
		if knocked[0]:
			break
	t.check(knocked[0], "auto-firing cannons knock the runner off")
	main.queue_free()
	await t.physics_frame
