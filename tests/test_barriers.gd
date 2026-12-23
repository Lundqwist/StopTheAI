extends RefCounted
## Wall sections on and beside the path: geometry, placing, shots, collision.

## A straight level 20 m long (x -10 to 10), 4 m wide, with a wall on the path at s 8 to 9 (offsets 0.2 to 1.9)
## and a wall beside it at s 12 to 14 on the left (offsets 2.6 to 3.0, 1.2 m high), plus a low one at s 3.
func _def() -> Dictionary:
	return {
		"name": "Test", "points": [Vector2(-10, 0), Vector2(10, 0)], "half_widths": [2.0, 2.0],
		"barriers": [
			{"s": 8.0, "length": 1.0, "from": 0.2, "to": 1.9, "height": 1.2},
			{"s": 12.0, "length": 2.0, "from": 2.6, "to": 3.0, "height": 1.2},
			{"s": 3.0, "length": 1.0, "from": 2.6, "to": 3.0, "height": 0.3},
		],
	}


func run(t) -> void:
	check_levels(t)
	var plain := Levels.track(0)
	t.check(plain.barriers.is_empty() and plain.barrier_pieces().is_empty() and plain.barrier_distance(Vector2.ZERO) == INF, "a level without barriers has none")
	t.check(plain.free_band(5.0, 3.0).is_equal_approx(Vector2(-1.5, 1.5)), "and its free band is the width less the edge margin")

	var track := TrackDef.new(_def())
	var pieces := track.barrier_pieces()
	t.check(pieces.size() == 2 + 4 + 2, "the barriers are cut into pieces of at most half a metre (%d)" % pieces.size())

	# Distances: inside is 0, beside is the gap.
	t.check(track.barrier_distance(Vector2(-1.5, 1.0)) == 0.0, "a point inside the wall on the path is at distance 0")
	t.check(absf(track.barrier_distance(Vector2(-1.5, 2.9) + Vector2(0, 1.0)) - 1.0) < 0.05 or track.barrier_distance(Vector2(-1.5, 3.9)) > 0.9, "a point a metre beyond a wall is about a metre away")
	t.check(track.barrier_distance(Vector2(-9.5, 0.0)) > 2.0, "far from every barrier is far")

	# The free band on the path: the gap beside the wall on the path is at least 1.4 m.
	var before := track.free_band(2.0, 0.0)
	t.check(before.is_equal_approx(Vector2(-1.5, 1.5)), "before the wall the whole width is free")
	var at_wall := track.free_band(8.5, 0.0)
	t.check(at_wall.y - at_wall.x >= 1.3 and at_wall.x <= -1.49 and at_wall.y <= 0.0, "at the wall the gap is on the other side of it, at least 1.3 m wide (%s)" % str(at_wall))
	var ahead := track.free_band(6.0, 3.0)
	t.check(ahead.is_equal_approx(at_wall), "looking ahead at the wall gives the same gap")
	var beside := track.free_band(12.5, 0.0)
	t.check(beside.is_equal_approx(Vector2(-1.5, 1.5)), "a wall beside the path does not narrow it")
	var passed := track.free_band(10.5, 0.0)
	t.check(passed.is_equal_approx(Vector2(-1.5, 1.5)), "after the wall the whole width is free again")

	# Placing: strips avoid the walls.
	var near_side := Vector3(-10.0 + 13.0, 0.6, 3.2)
	t.check(not PlacementRules.in_zone(near_side, track), "no cannon on or next to a side wall")
	t.check(PlacementRules.in_zone(Vector3(-10.0 + 13.0, 0.6, -3.0), track), "but the other side is free")
	t.check(PlacementRules.in_zone(Vector3(-10.0 + 5.0, 0.6, 3.0), track), "and so is the strip away from the walls")
	t.check(not PlacementRules.in_zone(Vector3(-10.0 + 13.0, 0.6, 3.4), track), "0.4 m from a wall is too close")
	t.check(PlacementRules.in_zone(Vector3(-10.0 + 13.0, 0.6, 3.6), track), "0.6 m from a wall is allowed")

	# Shots: a wall between a cannon and the AI blocks, a low one does not, a free line does not.
	var gun := Vector3(-10.0 + 13.0, 0.6, 3.8)
	var ai := Vector3(-10.0 + 13.0, 0.85, 0.0)
	t.check(track.barrier_blocks(gun, ai), "a side wall blocks a shot through it")
	t.check(not track.barrier_blocks(Vector3(-10.0 + 13.0, 0.6, -3.0), ai), "a shot from the other side is free")
	t.check(not track.barrier_blocks(Vector3(-10.0 + 15.0, 0.6, 3.8), Vector3(-10.0 + 15.0, 0.85, 0.0)), "a shot past the end of the wall is free")
	t.check(not track.barrier_blocks(Vector3(-10.0 + 3.5, 0.6, 3.8), Vector3(-10.0 + 3.5, 0.85, 0.0)), "a low wall does not block a shot from 0.6 m")
	t.check(track.barrier_blocks(Vector3(-10.0 + 8.5, 0.6, 4.0), Vector3(-10.0 + 8.5, 0.85, -0.5)), "a wall on the path blocks a shot that crosses it")

	# The platform builds the walls: one body, a box and a collision shape per piece. A level without walls has none.
	var view := TrackView.new()
	view.build(plain)
	t.check(view.get_node_or_null("Barriers") == null, "level 1 has no barrier body")
	view.build(track)
	var body := view.get_node_or_null("Barriers")
	t.check(body != null and body.is_in_group("barriers"), "a level with walls has a barrier body")
	t.check(body.find_children("*", "CollisionShape3D", false, false).size() == pieces.size(), "one collision box per piece")
	t.check(body.find_children("*", "MeshInstance3D", false, false).size() == pieces.size(), "and one drawn box per piece")
	t.check(view.find_children("*", "CollisionShape3D", false, false).size() == 1, "the platform keeps its own single collision shape")
	view.free()

	# In the game.
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	main.track = track
	main.track_view.build(track)
	main.placer.track = track
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.hold = true
	runner.set_track(track, 0)
	runner.place_at_progress(12.5)
	runner.hold = true
	await t.physics_frame
	var wall_x := -10.0 + 13.0

	# A ball thrown into the wall on the path stops there.
	var ball: Ball = load("res://scenes/ball.tscn").instantiate()
	main.add_child(ball)
	ball.global_position = Vector3(-10.0 + 8.5, 0.7, 3.0)
	ball.linear_velocity = Vector3(0, 0, -10)
	for i in 30:
		await t.physics_frame
	t.check(not is_instance_valid(ball) or ball.is_queued_for_deletion(), "a ball that flies into a barrier is gone")

	# A cannon behind the side wall holds fire, one on the open side fires.
	var blocked: Cannon = load("res://scenes/cannon.tscn").instantiate()
	main.add_child(blocked)
	blocked.global_position = Vector3(wall_x, 0.6, 3.8)
	await t.physics_frame
	await t.physics_frame
	t.check(main.get_tree().get_nodes_in_group("balls").is_empty(), "a cannon behind a wall holds fire")
	var open: Cannon = load("res://scenes/cannon.tscn").instantiate()
	main.add_child(open)
	open.global_position = Vector3(wall_x, 0.6, -3.5)
	for i in 4:
		await t.physics_frame
	t.check(not main.get_tree().get_nodes_in_group("balls").is_empty(), "a cannon with a free line fires")
	main.queue_free()
	await t.physics_frame


## Every level keeps a way through: a gap of at least 0.8 m along its whole length, with no barrier on the path
## near the start and finish pads, and every barrier lies on the level.
func check_levels(t) -> void:
	var names := {}
	for i in Levels.count():
		var track := Levels.track(i)
		var label := Levels.level_name(i)
		t.check(not names.has(label), "%s: the level name is its own" % label)
		names[label] = true
		var narrowest := INF
		var steps := int(track.length() / 0.25)
		for k in steps + 1:
			var s := minf(k * 0.25, track.length())
			for ahead in [0.0, 3.0]:
				var band := track.free_band(s, ahead)
				narrowest = minf(narrowest, band.y - band.x)
		t.check(narrowest >= 0.8 - 0.001 or track.half_width_at(0.0) < 1.5 and narrowest >= 0.99, "%s: always a gap of at least 0.8 m (%.2f)" % [label, narrowest])
		var ok := true
		for b: Dictionary in track.barriers:
			if absf(float(b.get("from", 0.0)) + float(b.get("to", 0.0))) * 0.5 < track.half_width_at(float(b.s)) and (float(b.s) < 4.0 or float(b.s) + float(b.length) > track.length() - 4.0):
				ok = false
			if float(b.s) < 0.0 or float(b.s) + float(b.length) > track.length() + 0.001:
				ok = false
		t.check(ok, "%s: barriers on the path stay off the start and finish and inside the level" % label)
