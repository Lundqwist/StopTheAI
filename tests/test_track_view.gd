extends RefCounted
## The platform built from the level data, and the camera and cannon limit that follow it.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	var main := await _make_main(t)
	var view: TrackView = main.get_node("TrackView")
	var shapes := view.find_children("*", "CollisionShape3D", false, false)
	t.check(shapes.size() == 1 and shapes[0].shape is ConcavePolygonShape3D, "the track has one collision shape")
	t.check(view.find_children("*", "MeshInstance3D", false, false).size() >= 5, "the track has its meshes")
	t.check(main.get_node_or_null("Platform") == null and main.get_node_or_null("ZoneNear") == null,
		"the hand-made platform is gone")

	# The runner stands on it and walks along it.
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	for i in 60:
		await t.physics_frame
	t.check(runner.global_position.y > 0.5 and runner.global_position.x > -9.0, "the runner stands on the platform and walks")

	# The camera looks at the middle of level 1 and shows all of it.
	var cam: GameCamera = main.get_node("Camera")
	t.check(absf(cam.global_position.x) < 0.01 and absf(cam.global_position.z) < 0.01, "the camera is centred on level 1")
	# Level 1 plus its strips is 25 m wide and 13 m deep: the camera is high enough to see all of it, looking straight down.
	var window: Vector2 = t.root.get_visible_rect().size
	var seen_y := 2.0 * cam.global_position.y * tan(deg_to_rad(cam.fov) * 0.5)
	var seen_x := seen_y * window.x / window.y
	t.check(seen_y >= 13.0 + 1.9 and seen_x >= 25.0 - 0.01, "the camera sees all of level 1 (%.1f x %.1f m)" % [seen_x, seen_y])
	t.check((-cam.global_transform.basis.z).dot(Vector3.DOWN) > 0.999, "and looks straight down")

	# The cannon limit and clearing.
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	t.check(placer.max_cannons == PlacementRules.MAX_CANNONS, "the placer starts with the start limit")
	t.check(placer.place_at(Vector3(0, 0.6, 4)) != null and placer.place_at(Vector3(3, 0.6, 4)) != null, "cannons can be placed")
	placer.max_cannons = 3
	t.check(placer.place_at(Vector3(-3, 0.6, 4)) != null and placer.place_at(Vector3(-6, 0.6, 4)) == null, "the limit can be raised or lowered")
	placer.clear_all()
	await t.physics_frame
	t.check(placer.positions().is_empty(), "clear_all removes every cannon")
	main.queue_free()
	await t.physics_frame

	# A track view can be built for any level and has collision.
	for level in Levels.count():
		var v := TrackView.new()
		t.root.add_child(v)
		v.build(Levels.track(level))
		t.check(v.get_child_count() >= 6, "%s: the track view builds" % Levels.level_name(level))
		v.queue_free()
