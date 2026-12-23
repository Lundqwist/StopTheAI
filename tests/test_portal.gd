extends RefCounted
## The magic: a portal the AI appears from at the start, a portal it walks into at the end, and the sprint aura.


func run(t) -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = true
	main.round_pause = 100.0
	t.root.add_child(main)
	await t.physics_frame
	var runner: AIRunner = main.get_node("AIRunner")

	# Start: a portal opens at the runner and it grows out of it.
	t.check(main.get_tree().get_nodes_in_group("spawn_portals").size() == 1, "a portal opens where the AI appears")
	t.check(runner.is_appearing(), "the AI is appearing")
	var model: Node3D = runner.get_node("Model")
	t.check(model.scale.x < 0.5, "it starts out tiny")
	for i in 80:
		await t.physics_frame
	t.check(not runner.is_appearing() and is_equal_approx(model.scale.x, 1.0), "it is full size when it has appeared")
	for i in 40:
		await t.physics_frame
	t.check(main.get_tree().get_nodes_in_group("spawn_portals").is_empty(), "the start portal closes again")
	runner.reset()
	runner.reset()
	t.check(main.get_tree().get_nodes_in_group("spawn_portals").size() == 1, "restarting does not pile up portals")

	# End: one portal stands at the end of the track, and a new level moves it.
	var ends := main.get_tree().get_nodes_in_group("end_portal")
	t.check(ends.size() == 1, "there is one portal at the end of the track")
	var end_pos: Vector3 = main.track.point_at(main.track.length())
	t.check(absf(ends[0].global_position.x - end_pos.x) < 0.01 and absf(ends[0].global_position.z - end_pos.z) < 0.01, "it stands at the end of the track")
	main.load_level(3)
	t.check(main.get_tree().get_nodes_in_group("end_portal").size() == 1, "a new level has just one end portal")
	main.load_level(0)

	# Walking in: when across, the AI walks into the portal and vanishes.
	runner.brain_enabled = false
	runner.place_at_progress(main.track.length() - AIRunner.FINISH_GAP - 0.2)
	var crossed := [false]
	runner.crossed.connect(func(): crossed[0] = true)
	for i in 120:
		await t.physics_frame
		if crossed[0]:
			break
	t.check(crossed[0], "it gets across")
	t.check(runner.is_vanishing(), "it walks into the portal")
	for i in 80:
		await t.physics_frame
	t.check(not runner.is_vanishing() and model.scale.x < 0.01, "it has vanished into the portal")
	runner.reset()
	await t.physics_frame
	t.check(model.scale.x < 1.0 and runner.is_appearing(), "the next round it appears again")
	for i in 80:
		await t.physics_frame

	# Sprint magic: shows while it rolls and while it sprints, not otherwise.
	var magic: SprintMagic = runner.get_node("SprintMagic")
	runner.brain_enabled = true
	runner.hold = true
	await t.physics_frame
	await t.physics_frame
	t.check(not magic.is_on(), "no aura while walking")
	runner.hold = false
	runner.roll(1.0)
	for i in 10:
		await t.physics_frame
	t.check(runner.is_rolling() and magic.is_on(), "aura while rolling")
	for i in 60:
		await t.physics_frame
	t.check(not runner.is_rolling() and not magic.is_on(), "aura gone after the roll")
	runner.hold = true
	runner._sprinting = true
	await t.process_frame
	await t.process_frame
	t.check(magic.active, "aura while sprinting")
	main.queue_free()
	await t.physics_frame
