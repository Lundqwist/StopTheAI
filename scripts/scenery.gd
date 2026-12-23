class_name Scenery
extends Node3D
## Steampunk buildings and machines standing round the platform: boilers, chimneys with steam, gear towers, pipe runs and
## lamp posts. They are only for looking at: no collision, and they keep outside the area where cannons may be placed.

const GROUND_Y := -9.0
const PROP_COUNT := 16
## How far beyond the cannon area the props start (metres), and how much further they may be.
const MARGIN := 3.0
const SPREAD := 9.0
const MAX_LIGHTS := 6
const KINDS := ["boiler", "chimney", "gears", "pipes", "lamp"]

const IRON := Color(0.16, 0.15, 0.15)
const BRASS := Color(0.78, 0.55, 0.16)
const COPPER := Color(0.65, 0.33, 0.18)

## What was placed, as {kind, pos: Vector3 (on the ground)}, so tests can look at it.
var placed: Array[Dictionary] = []

var _mats := {}


## Rebuilds the scenery for a level. `zone_bounds` is the cannon area (x and z); the same seed gives the same layout.
func build(track: TrackDef, zone_bounds: Rect2, seed_value: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	placed.clear()
	var rect := zone_bounds if zone_bounds.has_area() else track.bounds()
	rect = rect.merge(track.bounds()).grow(MARGIN)
	var centre := rect.get_center()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + 17
	_ground(rect)
	var lights := 0
	for i in PROP_COUNT:
		var kind: String = KINDS[i % KINDS.size()]
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var p := centre
		while rect.has_point(p):
			p += dir * 0.5
		p += dir * rng.randf() * SPREAD
		if kind == "lamp":
			# Lamps stand at the edge of the area, tall enough to light the deck.
			p = centre + dir * (centre.distance_to(p) - SPREAD * 0.5)
			while rect.has_point(p):
				p += dir * 0.5
			if lights >= MAX_LIGHTS:
				kind = "pipes"
		var pos := Vector3(p.x, GROUND_Y, p.y)
		var node := Node3D.new()
		node.name = "%s%d" % [kind, i]
		add_child(node)
		node.position = pos
		node.rotation.y = rng.randf() * TAU
		match kind:
			"boiler":
				_boiler(node, rng)
			"chimney":
				_chimney(node, rng)
			"gears":
				_gear_tower(node, rng)
			"pipes":
				_pipe_run(node, rng)
			"lamp":
				_lamp(node)
				lights += 1
		placed.append({"kind": kind, "pos": pos})


## A dark ground far below the platform, so that the view from above is not just sky.
func _ground(rect: Rect2) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(400, 400)
	plane.material = _mat(Color(0.1, 0.085, 0.08), 0.2, 0.9)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	mi.position = Vector3(rect.get_center().x, GROUND_Y - 0.05, rect.get_center().y)
	add_child(mi)


func _mat(color: Color, metallic := 0.8, rough := 0.45) -> StandardMaterial3D:
	var key := "%s%s%s" % [color, metallic, rough]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.metallic = metallic
		m.roughness = rough
		_mats[key] = m
	return _mats[key]


func _add(parent: Node3D, mesh: Mesh, color: Color, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mesh.material = _mat(color)
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _cyl(radius: float, height: float, sides := 24) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c


func _sphere(radius: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius * 2.0
	s.radial_segments = 24
	s.rings = 12
	return s


## A big copper boiler tank on a brick-dark base, with bands, rivets and a pressure dome.
func _boiler(n: Node3D, rng: RandomNumberGenerator) -> void:
	var r := rng.randf_range(2.0, 3.0)
	var h := rng.randf_range(7.0, 11.0)
	_add(n, _cyl(r * 1.15, 1.2), IRON, Vector3(0, 0.6, 0))
	_add(n, _cyl(r, h), COPPER, Vector3(0, 1.2 + h * 0.5, 0))
	_add(n, _sphere(r), COPPER, Vector3(0, 1.2 + h, 0))
	for k in 4:
		_add(n, _cyl(r * 1.04, 0.25), BRASS, Vector3(0, 1.2 + h * (k + 0.5) / 4.0, 0))
	_add(n, _cyl(0.25, 1.6), BRASS, Vector3(0, 1.2 + h + r + 0.6, 0))


## A tall brick-and-iron chimney that puffs steam.
func _chimney(n: Node3D, rng: RandomNumberGenerator) -> void:
	var h := rng.randf_range(12.0, 18.0)
	var cone := CylinderMesh.new()
	cone.bottom_radius = 1.5
	cone.top_radius = 0.9
	cone.height = h
	cone.radial_segments = 24
	_add(n, cone, Color(0.3, 0.2, 0.16), Vector3(0, h * 0.5, 0))
	for k in 3:
		_add(n, _cyl(1.5 - 0.2 * k, 0.3), BRASS, Vector3(0, h * (k + 1.0) / 4.0, 0))
	_add(n, _cyl(1.05, 0.5), IRON, Vector3(0, h, 0))
	n.add_child(_steam(Vector3(0, h + 0.4, 0)))


## A stack of cogs on a shaft that slowly turn.
func _gear_tower(n: Node3D, rng: RandomNumberGenerator) -> void:
	var levels := rng.randi_range(3, 5)
	_add(n, _cyl(0.4, levels * 3.0 + 1.0), IRON, Vector3(0, (levels * 3.0 + 1.0) * 0.5, 0))
	for k in levels:
		var gear := _gear(rng.randf_range(1.6, 2.6), 0.5)
		gear.position = Vector3(0, 2.0 + k * 3.0, 0)
		gear.set_meta("spin", (1.0 if k % 2 == 0 else -1.0) * rng.randf_range(0.2, 0.5))
		n.add_child(gear)
		gear.add_to_group("scenery_gears")


func _gear(radius: float, thick: float) -> MeshInstance3D:
	var teeth := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector2Array()
	for i in teeth * 4:
		var a := TAU * i / (teeth * 4)
		var r := radius if i % 4 in [1, 2] else radius * 0.82
		pts.append(Vector2(cos(a), sin(a)) * r)
	var count := pts.size()
	for i in count:
		var j := (i + 1) % count
		var a0 := Vector3(pts[i].x, thick * 0.5, pts[i].y)
		var a1 := Vector3(pts[j].x, thick * 0.5, pts[j].y)
		var b0 := Vector3(pts[i].x, -thick * 0.5, pts[i].y)
		var b1 := Vector3(pts[j].x, -thick * 0.5, pts[j].y)
		var out := Vector3(pts[i].x + pts[j].x, 0, pts[i].y + pts[j].y).normalized()
		for v in [a0, a1, b1, a0, b1, b0]:
			st.set_normal(out)
			st.add_vertex(v)
		for v in [Vector3(0, thick * 0.5, 0), a1, a0]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
		for v in [Vector3(0, -thick * 0.5, 0), b0, b1]:
			st.set_normal(Vector3.DOWN)
			st.add_vertex(v)
	var mesh := st.commit()
	var mat := _mat(BRASS, 0.9, 0.35).duplicate() as StandardMaterial3D
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	return mi


## Two fat pipes that run along the ground and up in an elbow.
func _pipe_run(n: Node3D, rng: RandomNumberGenerator) -> void:
	var length := rng.randf_range(8.0, 14.0)
	var rise := rng.randf_range(5.0, 9.0)
	for k in 2:
		var off := k * 1.4
		_add(n, _cyl(0.55, length), COPPER, Vector3(0, 0.55 + 0.0, off), Vector3(0, 0, PI / 2))
		_add(n, _sphere(0.62), COPPER, Vector3(length * 0.5, 0.55, off))
		_add(n, _cyl(0.55, rise), COPPER, Vector3(length * 0.5, 0.55 + rise * 0.5, off))
		for j in 4:
			_add(n, _cyl(0.62, 0.25), BRASS, Vector3(-length * 0.5 + length * (j + 0.5) / 4.0, 0.55, off), Vector3(0, 0, PI / 2))


## A lamp post tall enough to light the deck, with one warm light.
func _lamp(n: Node3D) -> void:
	var h := -GROUND_Y + 2.0
	_add(n, _cyl(0.18, h), IRON, Vector3(0, h * 0.5, 0))
	_add(n, _cyl(0.4, 0.3), BRASS, Vector3(0, 0.15, 0))
	var bulb := _add(n, _sphere(0.35), Color(1.0, 0.75, 0.35), Vector3(0, h + 0.2, 0))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(1.0, 0.75, 0.35)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.65, 0.25)
	glow.emission_energy_multiplier = 3.0
	bulb.mesh.material = glow
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 2.0
	light.omni_range = 10.0
	light.position = Vector3(0, h + 0.2, 0)
	n.add_child(light)


func _steam(pos: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = Effects.blob()
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	p.mesh = quad
	p.position = pos
	p.amount = 12
	p.lifetime = 4.0
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 2.5
	p.gravity = Vector3(0.6, 0.3, 0)
	var grad := Gradient.new()
	grad.set_color(0, Color(0.9, 0.85, 0.8, 0.5))
	grad.set_color(1, Color(0.7, 0.65, 0.6, 0.0))
	p.color_ramp = grad
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.4))
	grow.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = grow
	p.emitting = true
	return p


func _process(delta: float) -> void:
	for gear: Node3D in get_tree().get_nodes_in_group("scenery_gears"):
		gear.rotation.y += float(gear.get_meta("spin", 0.0)) * delta
