extends RefCounted
## The Blender models import, have the size the physics shapes expect, and the runner has a walk cycle.


func _aabb(node: Node) -> AABB:
	var box := AABB()
	var first := true
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		var local := mi.get_aabb()
		var xf := Transform3D.IDENTITY
		var n: Node = mi
		while n != node:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var b := xf * local
		box = b if first else box.merge(b)
		first = false
	return box


func _tris(node: Node) -> int:
	var n := 0
	for m in node.find_children("*", "MeshInstance3D", true, false):
		var mesh := (m as MeshInstance3D).mesh
		if mesh != null:
			n += mesh.get_faces().size() / 3
	return n


func _budget(t, node: Node, label: String, lo: int, hi: int) -> void:
	var n := _tris(node)
	t.check(n >= lo and n <= hi, "%s has %d triangles (want %d to %d)" % [label, n, lo, hi])


func _load(path: String) -> Node:
	var scene := load(path) as PackedScene
	return scene.instantiate() if scene != null else null


func run(t) -> void:
	var platform := _load("res://assets/models/platform.glb")
	t.check(platform != null, "platform.glb imports")
	if platform:
		var s := _aabb(platform).size
		t.check(absf(s.x - 20.0) < 0.05 and absf(s.z - 4.0) < 0.05, "platform is 20 x 4 m")
		t.check(s.y >= 0.5 and s.y < 0.6, "platform is about 0.5 m thick")
		platform.free()

	var ball := _load("res://assets/models/ball.glb")
	t.check(ball != null, "ball.glb imports")
	if ball:
		var s := _aabb(ball).size
		t.check(absf(s.x - 0.3) < 0.01 and absf(s.y - 0.3) < 0.01, "ball is 0.3 m wide")
		_budget(t, ball, "ball", 15000, 60000)
		ball.free()

	var cannon := _load("res://assets/models/cannon.glb")
	t.check(cannon != null, "cannon.glb imports")
	if cannon:
		var box := _aabb(cannon)
		# The barrel must point toward -Z (the way look_at turns the cannon).
		t.check(box.position.z < -0.9 and box.end.z < 0.4, "cannon barrel points toward -Z")
		t.check(box.size.x < 0.9 and box.size.x > 0.5, "cannon is about 0.7 m wide")
		_budget(t, cannon, "cannon", 80000, 250000)
		var body_found := false
		for mi in cannon.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh
			for i in mesh.get_surface_count():
				if mesh.surface_get_material(i).resource_name == "CannonBody":
					body_found = true
		t.check(body_found, "cannon has a CannonBody material the game can tint")
		cannon.free()

	var runner := _load("res://assets/models/runner.glb")
	t.check(runner != null, "runner.glb imports")
	if runner:
		var box := _aabb(runner)
		t.check(absf(box.size.y - 1.6) < 0.2, "runner is about 1.6 m tall")
		t.check(box.size.z < 0.95, "runner fits next to the 0.6 m collision capsule")
		var anim := runner.find_child("AnimationPlayer", true, false) as AnimationPlayer
		t.check(anim != null and anim.get_animation_list().size() >= 1, "runner has a walk animation")
		_budget(t, runner, "runner", 100000, 350000)
		for limb in ["ArmL", "ArmR", "LegL", "LegR"]:
			t.check(runner.find_child(limb, true, false) != null, "runner has " + limb)
		runner.free()

	var shell := _load("res://assets/models/shell.glb")
	t.check(shell != null, "shell.glb imports")
	if shell:
		var s := _aabb(shell).size
		t.check(s.x > 0.45 and s.x < 0.6, "shell is about 0.54 m wide")
		_budget(t, shell, "shell", 15000, 60000)
		shell.free()

	var wall := _load("res://assets/models/wall.glb")
	t.check(wall != null, "wall.glb imports")
	if wall:
		var s := _aabb(wall).size
		t.check(absf(s.x - 2.4) < 0.05 and absf(s.y - 1.2) < 0.05 and s.z < 0.3, "wall is 2.4 x 1.2 m and thin")
		_budget(t, wall, "wall", 10000, 60000)
		wall.free()
