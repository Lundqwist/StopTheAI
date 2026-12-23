extends RefCounted
## The scenery stands outside the cannon area, has no collision and not too many lights; the sky is set up.


func _count(node: Node, type: String) -> int:
	return node.find_children("*", type, true, false).size()


func run(t) -> void:
	for index in [0, 4, 9]:
		var track := Levels.track(index)
		var view := TrackView.new()
		view.build(track)
		var scenery := Scenery.new()
		scenery.build(track, view.zone_bounds, index)
		var label := "level %d" % (index + 1)
		t.check(scenery.placed.size() == Scenery.PROP_COUNT, label + ": all props are placed")
		var rect := view.zone_bounds.merge(track.bounds())
		var outside := true
		for p in scenery.placed:
			if rect.has_point(Vector2(p.pos.x, p.pos.z)):
				outside = false
		t.check(outside, label + ": no prop stands inside the cannon area")
		t.check(_count(scenery, "CollisionObject3D") == 0 and _count(scenery, "CollisionShape3D") == 0, label + ": scenery has no collision")
		t.check(_count(scenery, "Light3D") <= Scenery.MAX_LIGHTS, label + ": scenery has at most %d lights" % Scenery.MAX_LIGHTS)
		t.check(_count(scenery, "MeshInstance3D") > 40, label + ": scenery has a lot to look at")
		var again := Scenery.new()
		again.build(track, view.zone_bounds, index)
		t.check(again.placed == scenery.placed, label + ": the same level gives the same scenery")
		var other := Scenery.new()
		other.build(track, view.zone_bounds, index + 1)
		t.check(other.placed != scenery.placed, label + ": another level gives other scenery")
		t.check(view.find_child("Rivets", false, false) != null, label + ": the deck has rivets")
		t.check(scenery.backdrop_count >= 20, label + ": there is a backdrop of domes, stacks, cogs and airships")
		t.check(view.decor != null and view.decor.boulders > 10 and view.decor.tufts > 20 and view.decor.flowers > 5, label + ": the cannon areas have boulders, grass tufts and flowers")
		t.check(view.decor.find_child("Grass", false, false) != null and view.decor.find_child("Bands", false, false) != null, label + ": grass slab and brass straps exist")
		t.check(view.supports != null and view.supports.standpipes >= 4, label + ": pipes hold the platform up")
		t.check(_count(view.decor, "CollisionShape3D") == 0 and _count(view.supports, "CollisionShape3D") == 0, label + ": decor and pipes have no collision")
		view.free()
		scenery.free()
		again.free()
		other.free()

	# Everything built in code is finely cut.
	var budgets := {"rock": 8000, "band": 8000, "tuft": 400, "flower": 8000, "pipe": 12000, "collar": 9000, "flange": 15000, "cog": 18000,
		"boiler": 200000, "chimney": 60000, "tower": 70000, "pipes": 150000, "lamp": 40000, "airship": 60000}
	for model: String in budgets:
		var n := Models.triangles(model)
		t.check(n >= budgets[model], "Blender model %s has %d triangles (at least %d)" % [model, n, budgets[model]])
	t.check(Models.mesh("flower", "Petals") != null and Models.mesh("flower", "Stem") != null and Models.mesh("rock", "Rock") != null, "model parts can be found by name")
	t.check(Detail.triangles(Detail.rounded_box(Vector3(2, 1, 1), 0.07)) >= 10000, "a barrier is a finely cut rounded box")
	t.check(Detail.triangles(Detail.cylinder(1.0, 1.0)) >= 2000, "a pipe has at least 2000 triangles")
	t.check(Detail.triangles(Detail.ball(1.0)) >= 8000, "a ball has at least 8000 triangles")
	var box := Detail.rounded_box(Vector3(2, 1, 1), 0.07)
	t.check(box.get_aabb().size.is_equal_approx(Vector3(2, 1, 1)), "the rounded box keeps its size")
	var view2 := TrackView.new()
	view2.build(Levels.track(5))
	var total := 0
	for m in view2.find_children("*", "MeshInstance3D", true, false):
		total += Detail.triangles((m as MeshInstance3D).mesh)
	t.check(total > 300000, "a level's platform and pipes have over 300000 triangles (%d)" % total)
	view2.free()

	var env := Environment.new()
	var sun := DirectionalLight3D.new()
	Atmosphere.apply(env, sun)
	t.check(env.background_mode == Environment.BG_SKY and env.sky != null, "the sky is set up")
	t.check(env.fog_enabled and env.glow_enabled, "fog and glow are on")
	t.check(sun.shadow_enabled and sun.light_color.r > sun.light_color.b, "the sun is warm and casts shadows")
	sun.free()

	# The game uses it all.
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	main.save_path = ""
	main.skip_build_phase = true
	t.root.add_child(main)
	await t.physics_frame
	t.check(main.scenery != null and main.scenery.placed.size() == Scenery.PROP_COUNT, "the game builds scenery for the level")
	main.queue_free()
	await t.physics_frame
