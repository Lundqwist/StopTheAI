extends RefCounted
## Cannons wait a random time between shots, never shorter than their cooldown.


func run(t) -> void:
	for kind in ["normal", "gun", "mortar"]:
		var main: Node3D = load("res://scenes/main.tscn").instantiate()
		main.save_path = ""
		main.highscores_path = ""
		main.skip_build_phase = true
		t.root.add_child(main)
		var cannon: Cannon = load("res://scenes/cannon.tscn").instantiate()
		cannon.kind = kind
		main.add_child(cannon)
		cannon.global_position = Vector3(0, 0.6, 9)
		await t.physics_frame
		var base: float = Cannon.KINDS[kind].cooldown
		var waits := []
		for i in 30:
			cannon._cooldown_left = 0.0
			cannon.fire_at(Vector3(0, 0.85, 0))
			waits.append(cannon.wait_left_for_test())
		var low: float = waits.min()
		var high: float = waits.max()
		t.check(low >= base and high <= base * Cannon.DELAY_JITTER + 0.0001, "%s: waits stay between the cooldown and %.1fx" % [kind, Cannon.DELAY_JITTER])
		t.check(high - low > base * 0.1, "%s: the waits differ from shot to shot" % kind)
		main.queue_free()
		await t.physics_frame
