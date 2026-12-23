class_name Supports
extends Node3D
## Big steampunk pipes that hold the platform and the grass areas up from the ground far below: a copper spine under the
## track with thick standpipes, and a standpipe under every patch of grass. Only for looking at: no collision.

const GROUND_Y := Scenery.GROUND_Y
const SPINE_Y := -1.3
const SPINE_STEP := 3.0
const STAND_EVERY := 2
const PATCH := 3.0
const MIN_PATCH_CELLS := 6

const COPPER := Color(0.62, 0.32, 0.17)
const IRON := Color(0.2, 0.19, 0.19)
const BRASS := Color(0.8, 0.58, 0.18)

var standpipes := 0

var _mats := {}


## `cells` are the grass squares (Vector2i) of side `size`.
func build(track: TrackDef, cells: Dictionary, size: float) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	standpipes = 0
	var points: Array[Vector3] = []
	var s := 0.0
	while s < track.length():
		points.append(track.point_at(s) + Vector3(0, SPINE_Y, 0))
		s += SPINE_STEP
	points.append(track.point_at(track.length()) + Vector3(0, SPINE_Y, 0))
	for i in points.size():
		_ball(points[i], 0.42, COPPER)
		if i > 0:
			_pipe(points[i - 1], points[i], 0.3, COPPER)
		# Short tie from the spine up to the deck.
		_pipe(points[i], points[i] + Vector3(0, -SPINE_Y - 0.5, 0), 0.16, IRON)
		if i % STAND_EVERY == 0:
			_standpipe(points[i], 0.5, i)
	# Under the grass: one standpipe in each patch that has enough grass.
	var buckets := {}
	for c: Vector2i in cells:
		var key := Vector2i(floori(c.x * size / PATCH), floori(c.y * size / PATCH))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(c)
	var keys := buckets.keys()
	keys.sort()
	var n := 0
	for key: Vector2i in keys:
		var list: Array = buckets[key]
		if list.size() < MIN_PATCH_CELLS:
			continue
		var sum := Vector2.ZERO
		for c: Vector2i in list:
			sum += Vector2(c)
		var mean := sum / list.size()
		var best: Vector2i = list[0]
		for c: Vector2i in list:
			if Vector2(c).distance_to(mean) < Vector2(best).distance_to(mean):
				best = c
		var top := Vector3((best.x + 0.5) * size, -ZoneDecor.THICKNESS, (best.y + 0.5) * size)
		_standpipe(top, 0.4, n + 1)
		# A wide brass flange where the pipe meets the grass.
		_cylinder(top + Vector3(0, -0.08, 0), 0.75, 0.16, BRASS)
		n += 1


func _material(color: Color) -> StandardMaterial3D:
	if not _mats.has(color):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = 0.85
		m.roughness = 0.4
		_mats[color] = m
	return _mats[color]


func _add(mesh: Mesh, color: Color, xf: Transform3D) -> void:
	mesh.material = _material(color)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = xf
	add_child(mi)


func _cylinder(pos: Vector3, radius: float, height: float, color: Color) -> void:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 24
	c.rings = 1
	_add(c, color, Transform3D(Basis.IDENTITY, pos))


func _ball(pos: Vector3, radius: float, color: Color) -> void:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 20
	s.rings = 10
	_add(s, color, Transform3D(Basis.IDENTITY, pos))


## A pipe from `a` to `b`.
func _pipe(a: Vector3, b: Vector3, radius: float, color: Color) -> void:
	var length := a.distance_to(b)
	if length < 0.01:
		return
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = length
	c.radial_segments = 24
	c.rings = 1
	var up := (b - a).normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var basis := Basis(side.cross(up).normalized(), up, side)
	_add(c, color, Transform3D(basis, (a + b) * 0.5))


## A thick vertical pipe from `top` down to the ground, with brass collars and a flange at the foot.
func _standpipe(top: Vector3, radius: float, index: int) -> void:
	var bottom := Vector3(top.x, GROUND_Y, top.z)
	_pipe(top, bottom, radius, COPPER if index % 2 == 0 else IRON)
	var y := top.y - 1.6
	while y > GROUND_Y + 1.0:
		_cylinder(Vector3(top.x, y, top.z), radius * 1.25, 0.3, BRASS)
		y -= 2.6
	_cylinder(Vector3(top.x, GROUND_Y + 0.2, top.z), radius * 2.2, 0.4, IRON)
	standpipes += 1
