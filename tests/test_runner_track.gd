extends RefCounted
## The runner and its brain follow the track of every level.


func _make_main(t) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	main.round_pause = 0.2
	t.root.add_child(main)
	await t.physics_frame
	return main


## Walks the runner from the start and returns how it ended: "crossed", "fell" or "timeout", with the
## furthest it got from the middle line.
func _walk(t, main: Node3D, runner: AIRunner, max_frames: int) -> Array:
	var result := ["timeout", 0.0]
	var done := [false]
	runner.crossed.connect(func():
		result[0] = "crossed"
		done[0] = true)
	runner.knocked_off.connect(func():
		result[0] = "fell"
		done[0] = true)
	for i in max_frames:
		await t.physics_frame
		if done[0]:
			break
		result[1] = maxf(result[1], absf(runner.track.project(runner.global_position).y))
	return result


func run(t) -> void:
	# Every level can be walked from start to finish, with the AI off and on, and the runner stays on the track.
	for level in Levels.count():
		for brain_on in [false, true]:
			var main := await _make_main(t)
			main.load_level(level)
			var runner: AIRunner = main.get_node("AIRunner")
			runner.brain_enabled = brain_on
			var label := "%s (AI %s)" % [Levels.level_name(level), "on" if brain_on else "off"]
			t.check(runner.is_safe() and runner.progress() < AIRunner.START_S + 0.1, "%s: the runner starts on the pad" % label)
			var frames := int((main.track.length() / AIRunner.SPEED + 5.0) * 60.0)
			var res := await _walk(t, main, runner, frames)
			t.check(res[0] == "crossed", "%s: the runner gets across (%s)" % [label, res[0]])
			t.check(res[1] < main.track.half_width_at(main.track.length() * 0.5), "%s: it stays on the track (%.2f m off the line)" % [label, res[1]])
			main.queue_free()
			await t.physics_frame

	# It turns to face along the track.
	var main := await _make_main(t)
	main.load_level(1)
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.place_at_progress(10.0)
	for i in 30:
		await t.physics_frame
	var along := runner.track.tangent_at(runner.progress())
	var facing := runner.global_basis.x
	t.check(facing.dot(along) > 0.9, "the runner faces along the S-bend (%.2f)" % facing.dot(along))
	main.queue_free()
	await t.physics_frame

	# Step off the edge on the bridge and it falls.
	main = await _make_main(t)
	main.load_level(3)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	var mid: float = main.track.length() * 0.5
	var spot: Vector3 = main.track.point_at(mid) + main.track.normal_at(mid) * (main.track.half_width_at(mid) + 0.4)
	runner.global_position = spot + Vector3(0, 0.85, 0)
	var fell := [false]
	runner.knocked_off.connect(func(): fell[0] = true)
	for i in 120:
		await t.physics_frame
		if fell[0]:
			break
	t.check(fell[0], "a runner beside the edge of the bridge falls")
	main.queue_free()
	await t.physics_frame

	# The safe pad follows the track on the S-bend; the finish too.
	main = await _make_main(t)
	main.load_level(1)
	runner = main.get_node("AIRunner")
	runner.place_at_progress(1.0)
	t.check(runner.is_safe(), "the S-bend start pad is safe")
	runner.place_at_progress(3.0)
	t.check(not runner.is_safe(), "past the pad is not safe")
	runner.brain_enabled = false
	runner.place_at_progress(main.track.length() - AIRunner.FINISH_GAP - 0.05)
	var crossed := [false]
	runner.crossed.connect(func(): crossed[0] = true)
	for i in 30:
		await t.physics_frame
	t.check(crossed[0], "reaching the end of the S-bend counts as across")
	main.queue_free()
	await t.physics_frame

	# Projecting with a hint on the S-bend never picks the other lobe, and a teleport still finds its place.
	var sbend := Levels.track(1)
	var ok := true
	for k in 28:
		var s := sbend.length() * k / 27.0
		var p := sbend.project(sbend.point_at(s), maxf(s - 0.3, 0.0))
		if absf(p.x - s) > 0.1:
			ok = false
	t.check(ok, "projecting with a hint gives the right progress along the S-bend")
	main = await _make_main(t)
	main.load_level(1)
	runner = main.get_node("AIRunner")
	runner.global_position = main.track.point_at(20.0) + Vector3(0, 0.85, 0)
	t.check(absf(runner.progress() - 20.0) < 0.2, "a runner moved far away is found on the whole track")
	main.queue_free()
	await t.physics_frame

	# The brain keeps margin and reaction time between levels but has its own danger map for each.
	var b := AIBrain.new(1)
	b.record_hit(Vector3(-3, 0.85, 0))
	var margin := b.dodge_margin
	var peak_before := b.danger[3]
	b.use_level(1, 30.0)
	t.check(b.danger[3] == 0.0 and absf(b.span_max - 15.0) < 0.001, "a new level starts with an empty danger map over its own length")
	t.check(b.dodge_margin == margin, "the margin carries over to the next level")
	b.use_level(0, 20.0)
	t.check(b.danger[3] == peak_before, "the first level's danger map is back when going back to it")
