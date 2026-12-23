extends RefCounted
## The runner must reach the far end of the platform and emit `crossed`.


func run(t) -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	var runner: AIRunner = main.get_node("AIRunner")
	var crossed := [false]
	runner.crossed.connect(func(): crossed[0] = true)
	# 18 m at 2.5 m/s = ~7.2 s; allow 10 s of physics at 60 fps.
	for i in 600:
		await t.physics_frame
		if crossed[0]:
			break
	t.check(crossed[0], "runner emits crossed within 10 s")
	t.check(runner.global_position.y > 0.0, "runner stays on the platform")
	main.queue_free()
	await t.physics_frame
