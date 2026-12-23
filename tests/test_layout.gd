extends RefCounted
## No text sits on top of other text, and every panel stays on screen: HUD, run-end, pause menu and main menu,
## at 1280x720 and 1024x600, with the longest strings.

const SIZES := [Vector2i(1280, 720), Vector2i(1024, 600)]
const LONG_BANNER := "The AI crossed!  -2500   Next: Level 10: Foundry Gauntlet, and one more cannon"


## Every visible control that shows text (labels with text, buttons, progress bars) under `node`.
func _text_controls(node: Node, out: Array = []) -> Array:
	if node is CanvasItem and not (node as CanvasItem).visible:
		return out
	if node is Label and (node as Label).text != "":
		out.append(node)
	elif node is Button or node is ProgressBar:
		out.append(node)
	for child in node.get_children():
		_text_controls(child, out)
	return out


func _check_layout(t, what: String, root: Node, size: Vector2i) -> void:
	var controls := _text_controls(root)
	t.check(controls.size() > 0, "%s: has text to check" % what)
	var screen := Rect2(Vector2.ZERO, Vector2(size))
	for c: Control in controls:
		var r := c.get_global_rect()
		t.check(screen.encloses(r), "%s at %dx%d: '%s' stays on screen %s" % [what, size.x, size.y, _name(c), str(r)])
	for i in controls.size():
		for j in range(i + 1, controls.size()):
			var a: Control = controls[i]
			var b: Control = controls[j]
			if a.get_global_rect().intersects(b.get_global_rect()):
				t.check(false, "%s at %dx%d: '%s' overlaps '%s'" % [what, size.x, size.y, _name(a), _name(b)])
	t.check(true, "%s at %dx%d checked (%d texts)" % [what, size.x, size.y, controls.size()])


func _name(c: Control) -> String:
	return c.get("text") if c.get("text") != null and str(c.get("text")) != "" else str(c.name)


func _settle(t) -> void:
	for i in 4:
		await t.process_frame


func run(t) -> void:
	var original_size: Vector2i = t.root.size
	var tool_info := {}
	for kind: String in Cannon.KINDS:
		tool_info[kind] = {"count": 14, "limit": 14, "unlock_level": 3}
	var locked := {}
	for kind: String in Cannon.KINDS:
		locked[kind] = {"count": 0, "limit": 0, "unlock_level": 2}

	for size: Vector2i in SIZES:
		t.root.size = size
		await _settle(t)
		t.check(t.root.size == size, "the test window is %dx%d" % [size.x, size.y])

		# The HUD in the build phase and in a run, with the longest strings.
		var hud: Hud = load("res://scenes/hud.tscn").instantiate()
		t.root.add_child(hud)
		var keeper := ScoreKeeper.new("")
		keeper.score = -12500
		keeper.best = 123456
		keeper.round = 18
		hud.show_state(keeper, 1.0, 14, 14)
		hud.show_level(9, "Foundry Gauntlet")
		hud.show_tools(tool_info, "gun")
		hud.show_build(true, LONG_BANNER)
		await _settle(t)
		_check_layout(t, "HUD build phase", hud, size)
		hud.show_tools(locked, "normal")
		await _settle(t)
		_check_layout(t, "HUD build phase (locked tools)", hud, size)
		hud.show_build(false)
		hud.show_banner(LONG_BANNER)
		await _settle(t)
		_check_layout(t, "HUD run with a banner", hud, size)
		hud.hide_banner()
		await _settle(t)
		_check_layout(t, "HUD run", hud, size)
		for i in Levels.count():
			hud.show_level(i, Levels.track(i).level_name)
			await t.process_frame
			await t.process_frame
			_check_layout(t, "HUD level %d" % (i + 1), hud, size)
		hud.queue_free()
		await t.process_frame

		# The run-end dialog, both screens.
		var end: RunEnd = load("res://scenes/run_end.tscn").instantiate()
		t.root.add_child(end)
		end.show_question(-12500, 20)
		await _settle(t)
		_check_layout(t, "run end question", end, size)
		end.show_result(-12500, 20, Highscores.note(10) + " " + Highscores.note(0))
		await _settle(t)
		_check_layout(t, "run end result", end, size)
		end.queue_free()
		await t.process_frame

		# The pause menu.
		var pause: Node = load("res://scenes/pause_menu.tscn").instantiate()
		t.root.add_child(pause)
		pause.visible = true
		await _settle(t)
		_check_layout(t, "pause menu", pause, size)
		pause.queue_free()
		await t.process_frame

		# The main menu with a full list.
		var file := "user://test_layout_hs.cfg"
		var list := Highscores.new(file)
		for i in 10:
			list.add(100000 - i * 1000, 20 + i, 10, "2026-12-23")
		list.save()
		var menu: Control = load("res://scenes/menu.tscn").instantiate()
		menu.save_path = ""
		menu.highscores_path = file
		t.root.add_child(menu)
		await _settle(t)
		_check_layout(t, "main menu", menu, size)
		menu.queue_free()
		await t.process_frame
		DirAccess.remove_absolute(file)

	t.root.size = original_size
	await _settle(t)
	# No text floats in the 3D world where it could cover other text.
	var main: Node = load("res://scenes/main.tscn").instantiate()
	t.check(main.find_children("*", "Label3D", true, false).is_empty(), "the game scene has no 3D text")
	main.free()
