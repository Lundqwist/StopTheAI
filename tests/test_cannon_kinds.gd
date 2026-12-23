extends RefCounted
## The machine gun: how it differs from a normal cannon, how it is unlocked, placed and shown.


func _make_main(t, skip := true) -> Node3D:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = skip
	main.round_pause = 0.1
	t.root.add_child(main)
	await t.physics_frame
	return main


func run(t) -> void:
	# The settings: the gun fires much faster, with less push and less teaching per hit.
	var normal: Dictionary = Cannon.KINDS["normal"]
	var gun: Dictionary = Cannon.KINDS["gun"]
	t.check(gun.cooldown < normal.cooldown * 0.2, "the machine gun fires far faster")
	t.check(gun.knock == 0.0 and gun.slow > 0.0 and normal.slow == 0.0 and gun.weight < normal.weight and gun.range < normal.range, "the gun only slows: no push, less learning, shorter range")
	t.check(Cannon.KINDS.keys()[0] == "normal", "normal is the first kind")

	# Unlock rules.
	t.check(PlacementRules.special_limit("gun", 0) == 0 and PlacementRules.special_limit("gun", 1) == 1, "the machine gun comes with level 2")
	t.check(PlacementRules.special_limit("gun", 3) == 1, "and stays one")
	t.check(PlacementRules.special_limit("normal", 3) == 0, "the normal cannon has its own limit")

	var main := await _make_main(t)
	var placer: CannonPlacer = main.get_node("CannonPlacer")
	var hud: Hud = main.get_node("Hud")

	# Level 1: no machine gun yet.
	t.check(placer.limit_of("gun") == 0 and not placer.select_kind("gun"), "no machine gun on level 1")
	t.check(placer.place_at(Vector3(0, 0.6, 4), "gun") == null, "it cannot be placed on level 1")

	# Reaching level 2 gives one, and it keeps its kind.
	main.load_level(1)
	var spot := Levels.track(1).point_at(5.0) + Levels.track(1).normal_at(5.0) * 3.5
	t.check(placer.limit_of("gun") == 1 and placer.select_kind("gun"), "level 2 gives one machine gun")
	var g := placer.place_at(spot)
	t.check(g != null and g.kind == "gun", "a click places the selected kind")
	t.check(placer.count_of("gun") == 1 and placer.count_of("normal") == 0, "it counts apart from the normal cannons")
	var spot2 := Levels.track(1).point_at(12.0) + Levels.track(1).normal_at(12.0) * 3.5
	t.check(placer.place_at(spot2) == null, "only one machine gun")
	t.check(placer.place_at(spot2, "normal") != null and placer.count_of("normal") == 1, "normal cannons are placed as before")
	var spot3 := Levels.track(1).point_at(18.0) + Levels.track(1).normal_at(18.0) * 3.5
	t.check(placer.move_cannon(g, spot3) and g.kind == "gun", "moving a machine gun keeps its kind and its limit")

	# The kind is applied in the scene: tint, size and the settings.
	await t.physics_frame
	t.check(is_equal_approx(g.fire_cooldown_for_test(), gun.cooldown), "the placed machine gun uses the gun settings")
	t.check(g.get_node("Model").scale.x < 1.0, "and looks smaller")

	# The unlock stays after going back to level 1; a level change clears the cannons but not the unlock.
	main.load_level(0)
	t.check(placer.limit_of("gun") == 1 and placer.positions().is_empty(), "going back to level 1 keeps the machine gun unlocked")
	t.check(main.reached_level == 1, "the highest level reached is kept")

	# Fire rate and spread.
	var cannon := placer.place_at(Vector3(0, 0.6, 4), "gun")
	t.check(cannon == null or cannon.kind == "gun", "a gun can be placed again after the change")
	if cannon == null:
		placer.select_kind("gun")
		cannon = placer.place_at(Vector3(0, 0.6, 4), "gun")
	main.get_node("AIRunner").hold = true
	var shots := 0
	var angles := []
	for i in 20:
		var ball: Ball = cannon.fire_at(Vector3(0, 0.85, 0))
		if ball != null:
			shots += 1
			angles.append(ball.linear_velocity.angle_to(Cannon.aim_velocity(cannon.global_position, Vector3(0, 0.85, 0), 16.0, Vector3(0, -2.94, 0))))
			t.check(is_equal_approx(ball.knock_scale, gun.knock) and is_equal_approx(ball.hit_weight, gun.weight) and is_equal_approx(ball.slow, gun.slow), "gun balls carry the gun's push, weight and slow")
		await t.physics_frame
		await t.physics_frame
		await t.physics_frame
		await t.physics_frame
	# The fire delay is random (up to 1.6 times the cooldown), so five shots are likely but four are possible.
	t.check(shots >= 4, "the machine gun fires many shots in a short time (%d in 80 frames)" % shots)
	var worst := 0.0
	for a in angles:
		worst = maxf(worst, a)
	t.check(worst > 0.001 and worst <= gun.spread + 0.01, "its shots are a little off (max %.3f rad)" % worst)

	# A weak hit teaches the AI less and pushes less.
	var b1 := AIBrain.new(1)
	var b2 := AIBrain.new(1)
	b1.record_hit(Vector3(0, 0.85, 0))
	b2.record_hit(Vector3(0, 0.85, 0), -1, 0.2)
	t.check(b2.dodge_margin - AIBrain.MARGIN_START < (b1.dodge_margin - AIBrain.MARGIN_START) * 0.3, "a weak hit raises the margin less")
	t.check(b2.danger[5] < b1.danger[5], "and fills the danger map less")
	main.queue_free()
	await t.physics_frame

	# The build phase shows one button per kind and keys choose.
	main = await _make_main(t, false)
	placer = main.get_node("CannonPlacer")
	hud = main.get_node("Hud")
	var tools: HBoxContainer = hud.get_node("%Tools")
	t.check(tools.visible and tools.get_child_count() == Cannon.KINDS.size(), "the build phase has a button for every kind")
	var gun_button: Button = tools.get_child(1)
	t.check(gun_button.disabled and "level 2" in gun_button.text, "the machine gun button is locked on level 1 and says when it comes")
	t.check(not tools.get_child(0).disabled and tools.get_child(0).button_pressed, "the normal cannon is chosen at first")
	main.load_level(1)
	main._enter_build()
	t.check(not gun_button.disabled and "0/1" in gun_button.text, "the machine gun button opens on level 2 and shows 0/1")
	var key := InputEventKey.new()
	key.keycode = KEY_2
	key.pressed = true
	main._unhandled_input(key)
	t.check(placer.selected_kind == "gun" and gun_button.button_pressed, "key 2 chooses the machine gun")
	gun_button.pressed.emit()
	t.check(placer.selected_kind == "gun", "pressing the button chooses it too")
	main.get_node("Hud").get_node("%Start").pressed.emit()
	t.check(not tools.visible, "the buttons are hidden during the run")
	main.queue_free()
	await t.physics_frame
