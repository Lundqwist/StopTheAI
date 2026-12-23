extends RefCounted
## The camera: top-down for placing cannons, a free mouse-look camera in the run.


func _main(t, skip: bool) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.highscores_path = ""
	main.skip_build_phase = skip
	t.root.add_child(main)
	await t.physics_frame
	await t.physics_frame
	return main


func run(t) -> void:
	# The height that fits an area, in a wide and a narrow window.
	var area := Rect2(-12.5, -6.5, 25.0, 13.0)
	for aspect in [1.78, 1.0, 0.6]:
		var h := GameCamera.top_height(area, aspect)
		var seen_y := 2.0 * h * tan(deg_to_rad(GameCamera.FOV) * 0.5)
		t.check(seen_y >= area.size.y + 2.0 - 0.001 and seen_y * aspect >= area.size.x - 0.001, "the top view fits the area at aspect %.2f" % aspect)

	# The game starts in the build phase with the camera above the track and the mouse free.
	var main := await _main(t, false)
	var cam: GameCamera = main.get_node("Camera")
	var runner: AIRunner = main.get_node("AIRunner")
	cam.snap()
	t.check(cam.mode == GameCamera.Mode.TOP and not cam.wants_capture(), "build phase: top view, mouse free")
	t.check(cam.global_transform.origin.is_equal_approx(cam.top_transform.origin), "the camera sits at the top transform")
	t.check(cam.projection == Camera3D.PROJECTION_PERSPECTIVE, "the camera is a perspective camera")
	# A ray through the middle of the screen hits the ground at the middle of the level, so the mouse placing works.
	var centre: Vector2 = main.get_viewport().get_visible_rect().size * 0.5
	var hit = CannonPlacer.GROUND.intersects_ray(cam.project_ray_origin(centre), cam.project_ray_normal(centre))
	t.check(hit != null and absf(hit.x - cam.top_transform.origin.x) < 0.05 and absf(hit.z - cam.top_transform.origin.z) < 0.05, "the screen centre points at the middle of the level")
	var spot := Vector3(0, 0.6, 4)
	t.check(main.get_node("CannonPlacer").place_at(spot) != null, "a cannon can be placed from the top view")

	# Start: the camera flies behind the start pad and looks down the track; the mouse is captured.
	main.start_run()
	t.check(cam.mode == GameCamera.Mode.FOLLOW and cam.wants_capture(), "run: the camera follows the AI with a captured mouse")
	t.check(cam.is_transitioning(), "it flies there, it does not jump")
	cam.snap()
	t.check(not cam.is_transitioning(), "snap ends the flight")
	var to_runner := (runner.global_position - cam.global_position).normalized()
	t.check(cam.global_position.y > 2.0 and (-cam.global_transform.basis.z).dot(to_runner) > 0.5, "it is above and behind the runner, looking at it")
	t.check(absf(cam.global_position.distance_to(runner.global_position + Vector3(0, GameCamera.FOLLOW_FOCUS, 0)) - GameCamera.FOLLOW_DISTANCE) < 0.05, "it keeps its distance from the runner")
	# It follows: when the AI moves, the camera moves with it.
	var pos_before := cam.global_position
	runner.global_position += Vector3(4, 0, 0)
	for i in 120:
		await t.process_frame
	t.check(cam.global_position.distance_to(pos_before) > 3.0, "when the AI walks on, the camera follows")
	t.check(cam.global_position.distance_to(runner.global_position + Vector3(0, GameCamera.FOLLOW_FOCUS, 0)) < GameCamera.FOLLOW_DISTANCE + 0.5, "and stays near it")
	# The mouse swings the view round the AI, it does not leave it.
	var pos0 := cam.global_position
	cam.look(Vector2(200.0, 0.0))
	t.check(cam.global_position.distance_to(pos0) > 1.0, "the mouse swings the camera round the AI")
	t.check(absf(cam.global_position.distance_to(cam._focus) - GameCamera.FOLLOW_DISTANCE) < 0.1, "at the same distance")
	# F switches to the free camera, F again back to following.
	var f := InputEventKey.new()
	f.keycode = KEY_F
	f.pressed = true
	cam._unhandled_input(f)
	t.check(cam.mode == GameCamera.Mode.FREE, "F gives a free camera")
	cam.snap()

	# Looking: the mouse turns the view, pitch is limited.
	var yaw0 := cam.yaw
	cam.look(Vector2(100.0, 0.0))
	t.check(is_equal_approx(cam.yaw, yaw0 - 100.0 * GameCamera.SENSITIVITY), "moving the mouse right turns the view right")
	cam.look(Vector2(0.0, -100000.0))
	t.check(is_equal_approx(cam.pitch, GameCamera.PITCH_MAX), "looking up stops at +30 degrees")
	cam.look(Vector2(0.0, 100000.0))
	t.check(is_equal_approx(cam.pitch, GameCamera.PITCH_MIN), "looking down stops at -85 degrees")
	cam.look(Vector2(0.0, -100000.0))
	cam.look(Vector2(0.0, 5.0))

	# Flying: along the view, up and down, fast, and never out of bounds.
	cam.look(Vector2(0.0, 0.0))
	var before := cam.global_position
	cam.fly(Vector3(0, 0, 1), 0.1)
	var moved := cam.global_position - before
	t.check(moved.dot(-cam.global_transform.basis.z) > 0.0 and absf(moved.length() - GameCamera.MOVE_SPEED * 0.1) < 0.01, "W flies forward along the view")
	before = cam.global_position
	cam.fly(Vector3(0, 0, 1), 0.1, true)
	t.check(absf((cam.global_position - before).length() - GameCamera.MOVE_SPEED * GameCamera.FAST_FACTOR * 0.1) < 0.05, "Shift is three times as fast")
	before = cam.global_position
	cam.fly(Vector3(1, 0, 0), 0.1)
	t.check((cam.global_position - before).dot(cam.global_transform.basis.x) > 0.0, "D flies right")
	before = cam.global_position
	cam.fly(Vector3(0, 1, 0), 0.1)
	t.check(cam.global_position.y > before.y, "E flies up")
	for i in 400:
		cam.fly(Vector3(1, -1, -1), 0.5, true)
	var p := cam.global_position
	var bounds: Rect2 = main.track.bounds()
	t.check(p.y >= GameCamera.Y_MIN - 0.001 and p.x >= bounds.position.x - 30.0 and p.z >= bounds.position.y - 30.0, "it cannot be flown through the ground or far away (%s)" % str(p))
	for i in 400:
		cam.fly(Vector3(-1, 1, 1), 0.5, true)
	p = cam.global_position
	t.check(p.y <= GameCamera.Y_MAX + 0.001 and p.x <= bounds.end.x + 30.0 and p.z <= bounds.end.y + 30.0, "nor too high or far the other way (%s)" % str(p))

	# Tab frees and captures the mouse.
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	cam._unhandled_input(tab)
	t.check(cam.mouse_free and not cam.wants_capture(), "Tab frees the mouse")
	cam._unhandled_input(tab)
	t.check(not cam.mouse_free and cam.wants_capture(), "and Tab again captures it")

	# The pause menu frees the mouse and resuming takes it back.
	main.toggle_pause()
	t.check(t.paused and not cam.wants_capture(), "pause: the mouse is free")
	main.toggle_pause()
	t.check(not t.paused and cam.wants_capture(), "resume: the mouse is captured again")

	cam._unhandled_input(f)
	t.check(cam.mode == GameCamera.Mode.FOLLOW, "F again follows the AI")

	# Back to building: top view, mouse free.
	main._enter_build()
	t.check(cam.mode == GameCamera.Mode.TOP and not cam.wants_capture(), "the next build phase is top-down with a free mouse")
	cam.snap()
	t.check(cam.global_transform.origin.is_equal_approx(cam.top_transform.origin), "and the camera is back above the track")
	main.queue_free()
	await t.physics_frame

	# Tests that skip the build phase keep the top view.
	main = await _main(t, true)
	cam = main.get_node("Camera")
	t.check(cam.mode == GameCamera.Mode.TOP and not cam.is_transitioning(), "with the build phase skipped the camera stays on top")
	main.queue_free()
	await t.physics_frame
