extends RefCounted
## The mortar: shells that explode, and an AI that sees them coming.


func _make_main(t, skip := true) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = skip
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	return main


func _shell(main: Node3D, at: Vector3, vel := Vector3.ZERO) -> Shell:
	var shell: Shell = load("res://scenes/shell.tscn").instantiate()
	main.add_child(shell)
	shell.global_position = at
	shell.linear_velocity = vel
	return shell


func run(t) -> void:
	var mortar: Dictionary = Cannon.KINDS["mortar"]
	t.check(mortar.cooldown > Cannon.KINDS["normal"].cooldown * 2.0, "the mortar is slow")
	t.check(PlacementRules.special_limit("mortar", 1) == 0 and PlacementRules.special_limit("mortar", 2) == 1, "the mortar comes with level 3")

	# A shell lands where it was said to and explodes there.
	var main := await _make_main(t)
	var runner: AIRunner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.hold = true
	var origin := Vector3(0, 0.9, 5)
	var target := Vector3(0.5, 0.0, -1.0)
	var g := Vector3(0, -9.8, 0)
	var shell := _shell(main, origin, Cannon.aim_velocity_in_time(origin, target, Cannon.SHELL_TIME, g))
	var land := shell.landing()
	t.check(land.pos.distance_to(target) < 0.05 and absf(land.time - Cannon.SHELL_TIME) < 0.02, "a shell's landing is predicted (%s in %.2f s)" % [land.pos, land.time])
	var blasts := []
	shell.tree_exited.connect(func(): blasts.append(true))
	for i in 140:
		await t.physics_frame
		if not blasts.is_empty():
			break
	t.check(not blasts.is_empty(), "the shell explodes when it comes down")
	main.queue_free()
	await t.physics_frame

	# The blast throws the AI away from the centre inside the radius, and leaves it alone outside.
	for case in [["inside", 1.0, true], ["outside", 3.6, false]]:
		main = await _make_main(t)
		runner = main.get_node("AIRunner")
		runner.brain_enabled = false
		runner.place_at_progress(10.0)
		var hits := [0]
		runner.hit_received.connect(func(): hits[0] += 1)
		var centre := runner.global_position + Vector3(-case[1], -0.5, 0)
		var s := _shell(main, centre)
		s.explode()
		# Counted at once: the main blast hits inside explode(). The bomblets go off later, at a random
		# angle, and may hit the AI a second time.
		t.check((hits[0] == 1) == case[2], "a blast %s %.1f m away %s the AI" % [case[0], case[1], "hits" if case[2] else "misses"])
		var learned: int = runner.brain.hits
		await t.physics_frame
		if case[2]:
			for i in 10:
				await t.physics_frame
			t.check(runner.global_position.x > centre.x + 1.0 and learned == 1, "it is thrown away from the centre, and learns from it")
		main.queue_free()
		await t.physics_frame

	# Nothing happens on the blue pad.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	var pad_hits := [0]
	runner.hit_received.connect(func(): pad_hits[0] += 1)
	_shell(main, runner.global_position + Vector3(0.3, -0.5, 0)).explode()
	await t.physics_frame
	t.check(pad_hits[0] == 0, "a blast on the start pad does nothing")
	main.queue_free()
	await t.physics_frame

	# A blast near the edge knocks the AI off.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.place_at_progress(10.0)
	runner.global_position += Vector3(0, 0, 1.6)
	var fell := [false]
	runner.knocked_off.connect(func(): fell[0] = true)
	_shell(main, runner.global_position + Vector3(0, -0.5, -0.8)).explode()
	for i in 90:
		await t.physics_frame
		if fell[0]:
			break
	t.check(fell[0], "a blast beside the edge throws the AI off the platform")
	main.queue_free()
	await t.physics_frame

	# The mortar: placed from level 3, aims ahead of the AI, one shell per cooldown.
	main = await _make_main(t)
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	t.check(not placer.select_kind("mortar"), "no mortar on level 1")
	main.load_level(2)
	t.check(placer.select_kind("mortar"), "the mortar is available on level 3")
	var tr := Levels.track(2)
	var cannon := placer.place_at(tr.point_at(8.0) + tr.normal_at(8.0) * 3.5)
	t.check(cannon != null and cannon.kind == "mortar" and cannon.get_node("Model").scale.x > 1.0, "a mortar is placed, bigger than the others")
	var ahead := cannon.mortar_target(Vector3(2, 0.85, 0), Vector3(2.5, 0, 0))
	cannon.scatter = 0.0
	ahead = cannon.mortar_target(Vector3(2, 0.85, 0), Vector3(2.5, 0, 0))
	t.check(ahead.is_equal_approx(Vector3(2 + 2.5 * Cannon.SHELL_TIME, 0, 0)), "it aims where the AI will be when the shell lands")
	cannon.scatter = mortar.scatter
	var worst := 0.0
	for i in 30:
		worst = maxf(worst, cannon.mortar_target(Vector3(2, 0.85, 0), Vector3.ZERO).distance_to(Vector3(2, 0, 0)))
	t.check(worst > 0.05 and worst <= mortar.scatter + 0.001, "and misses by a little (%.2f m at most)" % worst)
	main.get_node("AIRunner").hold = true
	var first := cannon.fire_at(Vector3(0, 0, 0))
	var second := cannon.fire_at(Vector3(0, 0, 0))
	t.check(first is Shell and second == null, "one shell per cooldown")
	main.queue_free()
	await t.physics_frame

	# The AI sees a shell coming and steps out of the blast.
	var b := AIBrain.new(1)
	b.reaction_time = 1.0
	var me := Vector3(0, 0.85, 0)
	var landing := Vector3(b.run_speed * 0.6, 0.85, 0)
	var blast := {"id": 7, "blast": true, "pos": landing, "vel": Vector3.ZERO, "t": 0.6, "radius": Shell.RADIUS}
	t.check(b._clearance(me, 1.0, 0.0, [], 1.0, [blast]) < AIBrain.HIT_DISTANCE, "walking on would be caught in the blast")
	var d := b.decide(me, [blast])
	t.check(b._clearance(me, d.x, d.y, [], 1.2, [blast]) >= AIBrain.HIT_DISTANCE, "the AI picks a move that gets it out of the blast")
	t.check(d.x != 1.0 or absf(d.y) > 0.01, "and so it changes speed or steps aside")
	# A blast far away or too far off in time is ignored.
	var far := {"id": 8, "blast": true, "pos": Vector3(6, 0.85, 3), "vel": Vector3.ZERO, "t": 0.6, "radius": Shell.RADIUS}
	var calm := b.decide(me, [far])
	t.check(calm.x == 1.0 and calm.y == 0.0, "a blast far from its path is ignored")
	var late := {"id": 9, "blast": true, "pos": landing, "vel": Vector3.ZERO, "t": 3.0, "radius": Shell.RADIUS}
	t.check(b.decide(me, [late]).x == 1.0, "a shell that lands much later is not dodged yet")

	# The runner reports a shell in flight to its brain as a blast, and really gets away from it.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.place_at_progress(10.0)
	var o := runner.global_position + Vector3(0, 0.0, 4.0)
	var aim := runner.global_position + Vector3(runner.SPEED * Cannon.SHELL_TIME, -0.85, 0)
	var shell2 := _shell(main, o + Vector3(0, 0.9, 0), Cannon.aim_velocity_in_time(o + Vector3(0, 0.9, 0), aim, Cannon.SHELL_TIME, Vector3(0, -9.8, 0)))
	var report := runner._visible_balls(runner.progress())
	t.check(report.size() == 1 and report[0].blast and absf(report[0].t - Cannon.SHELL_TIME) < 0.05, "the runner gives the brain the shell as a blast")
	var thrown := [0]
	runner.hit_received.connect(func(): thrown[0] += 1)
	runner.brain.reaction_time = 1.4
	for i in 150:
		await t.physics_frame
	t.check(thrown[0] == 0, "the AI walked out of the blast of a shell aimed right at it")
	main.queue_free()
	await t.physics_frame

	# HUD: the third button opens on level 3, key 3 chooses it.
	main = await _make_main(t, false)
	var hud: Hud = main.get_node("Hud")
	var tools: HBoxContainer = hud.get_node("%Tools")
	var mortar_button: Button = tools.get_child(2)
	t.check(mortar_button.disabled and "level 3" in mortar_button.text, "the mortar button is locked and says level 3")
	main.load_level(2)
	main._enter_build()
	t.check(not mortar_button.disabled and "0/1" in mortar_button.text, "it opens on level 3")
	var key := InputEventKey.new()
	key.keycode = KEY_3
	key.pressed = true
	main._unhandled_input(key)
	t.check(main.get_node("CannonPlacer").selected_kind == "mortar", "key 3 chooses the mortar")
	main.queue_free()
	await t.physics_frame

	# The blast stuns, leaves fire that slows, breaks into bomblets, and a marker shows where it lands.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.place_at_progress(10.0)
	var centre2 := runner.global_position + Vector3(-1.0, -0.5, 0)
	_shell(main, centre2).explode()
	await t.physics_frame
	t.check(runner.is_stunned(), "the big blast stuns the AI")
	t.check(main.find_children("Fire", "", false, false).size() == 1, "the blast leaves a fire")
	var fire: Fire = main.find_child("Fire", false, false)
	t.check(fire.covers(centre2) and not fire.covers(centre2 + Vector3(Fire.RADIUS + 0.2, 0, 0)), "the fire covers its circle")
	# Bomblets: three more blasts follow the big one.
	await t.root.get_tree().create_timer(0.6).timeout
	var effects: int = t.root.get_tree().get_nodes_in_group("explosions").size()
	t.check(effects >= 1 + Shell.BOMBLETS, "three bomblets follow the big blast (%d explosions)" % effects)
	var stunned_at := runner.global_position
	for i in 12:
		await t.physics_frame
	t.check(runner.is_stunned() or runner.global_position.distance_to(stunned_at) < 2.5, "a stunned AI does not run off")
	# Stun wears off.
	for i in 40:
		await t.physics_frame
	t.check(not runner.is_stunned(), "the stun wears off")
	main.queue_free()
	await t.physics_frame

	# Fire slows the AI while it stands in it, and burns out.
	main = await _make_main(t)
	runner = main.get_node("AIRunner")
	runner.brain_enabled = false
	runner.place_at_progress(8.0)
	var fire_start := runner.global_position
	for i in 30:
		await t.physics_frame
	var free_run := runner.global_position.distance_to(fire_start)
	runner.place_at_progress(8.0)
	var patch := Fire.start(main, Vector3(runner.global_position.x + 1.0, 0.0, runner.global_position.z))
	fire_start = runner.global_position
	for i in 30:
		await t.physics_frame
	var burning_run := runner.global_position.distance_to(fire_start)
	t.check(burning_run < free_run * 0.85, "fire slows the AI (%.2f m against %.2f m)" % [burning_run, free_run])
	patch.age = Fire.LIFETIME
	await t.physics_frame
	await t.physics_frame
	t.check(not is_instance_valid(patch) or patch.is_queued_for_deletion(), "the fire burns out")
	main.queue_free()
	await t.physics_frame

	# The marker shows where the shell lands and goes away with it.
	main = await _make_main(t)
	var lobbed := _shell(main, Vector3(0, 0.9, 5), Cannon.aim_velocity_in_time(Vector3(0, 0.9, 5), Vector3(1.0, 0.0, 0.0), 0.9, Vector3(0, -9.8, 0)))
	lobbed.show_marker()
	var marker: Node3D = main.find_child("Marker", false, false)
	t.check(marker != null and absf(marker.global_position.x - 1.0) < 0.1 and absf(marker.global_position.z) < 0.1, "a marker shows where the shell lands")
	lobbed.explode()
	await t.physics_frame
	await t.physics_frame
	t.check(not is_instance_valid(marker) or marker.is_queued_for_deletion(), "and goes away when the shell does")
	main.queue_free()
	await t.physics_frame
