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
		ball.free()

	var cannon := _load("res://assets/models/cannon.glb")
	t.check(cannon != null, "cannon.glb imports")
	if cannon:
		var box := _aabb(cannon)
		# The barrel must point toward -Z (the way look_at turns the cannon).
		t.check(box.position.z < -0.9 and box.end.z < 0.4, "cannon barrel points toward -Z")
		cannon.free()

	var runner := _load("res://assets/models/runner.glb")
	t.check(runner != null, "runner.glb imports")
	if runner:
		var box := _aabb(runner)
		t.check(absf(box.size.y - 1.6) < 0.2, "runner is about 1.6 m tall")
		t.check(box.size.z < 0.95, "runner fits next to the 0.6 m collision capsule")
		var anim := runner.find_child("AnimationPlayer", true, false) as AnimationPlayer
		t.check(anim != null and anim.get_animation_list().size() >= 1, "runner has a walk animation")
		runner.free()
