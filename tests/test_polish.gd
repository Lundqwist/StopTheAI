extends RefCounted
## Sounds, particle bursts, camera shake and the export preset.


func run(t) -> void:
	for s in ["shoot", "hit", "fall", "cross", "place"]:
		var stream := load("res://assets/sounds/%s.wav" % s) as AudioStreamWAV
		t.check(stream != null and stream.get_length() > 0.05, "sound %s loads and is not empty" % s)

	var holder := Node3D.new()
	t.root.add_child(holder)
	var p := Effects.burst(holder, Vector3(1, 2, 3), Color.ORANGE, 12)
	t.check(p.one_shot and p.emitting and p.amount == 12, "burst is a one-shot emitter")
	t.check(p.global_position.is_equal_approx(Vector3(1, 2, 3)), "burst appears at the given point")
	holder.queue_free()

	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	main.shake(1.0)
	await t.process_frame
	await t.process_frame
	var cam: Camera3D = main.get_node("Camera")
	t.check(absf(cam.h_offset) > 0.0 or absf(cam.v_offset) > 0.0, "shake moves the camera")
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.hit(Vector3(0, 0, -5))
	t.check(main._trauma > 0.0, "a hit shakes the camera")
	# The shake fades out and the camera returns to the middle.
	for i in 150:
		await t.process_frame
	t.check(cam.h_offset == 0.0 and cam.v_offset == 0.0, "camera is steady again after the shake")

	# Firing a cannon and a hit spawn effects.
	var cannon: Cannon = load("res://scenes/cannon.tscn").instantiate()
	main.add_child(cannon)
	cannon.global_position = Vector3(0, 0.6, 9)
	var before := main.find_children("*", "CPUParticles3D", false, false).size()
	cannon.fire_at(Vector3(0, 0.85, 0))
	var after := main.find_children("*", "CPUParticles3D", false, false).size()
	t.check(after == before + 1, "firing makes a muzzle flash")
	main.queue_free()
	await t.physics_frame

	var cfg := ConfigFile.new()
	t.check(cfg.load("res://export_presets.cfg") == OK, "export_presets.cfg loads")
	t.check(cfg.get_value("preset.0", "platform", "") == "Windows Desktop", "preset is for Windows Desktop")
	t.check(cfg.get_value("preset.0", "export_path", "") == "build/StopTheAI.exe", "export path is build/StopTheAI.exe")
