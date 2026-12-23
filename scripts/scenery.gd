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

## What was placed, as {kind, pos: Vector3 (on the ground)}, so tests can look at it.
var placed: Array[Dictionary] = []
## How many backdrop pieces (far away domes, stacks, cogs and airships) there are.
var backdrop_count := 0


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
	_backdrop(centre, rng)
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
	plane.size = Vector2(1200, 1200)
	plane.material = _material(Color(0.1, 0.085, 0.08), 0.2, 0.9)
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = plane
	mi.position = Vector3(rect.get_center().x, GROUND_Y - 0.05, rect.get_center().y)
	add_child(mi)


## The far horizon: a ring of huge domes, smoke stacks and half-sunk cogs, and airships drifting round the platform.
func _backdrop(centre: Vector2, rng: RandomNumberGenerator) -> void:
	backdrop_count = 0
	var holder := Node3D.new()
	holder.name = "Backdrop"
	add_child(holder)
	var count := 18
	for i in count:
		var angle := TAU * i / count + rng.randf_range(-0.1, 0.1)
		var dist := rng.randf_range(110.0, 150.0)
		var node := Node3D.new()
		node.position = Vector3(centre.x + cos(angle) * dist, GROUND_Y, centre.y + sin(angle) * dist)
		holder.add_child(node)
		match i % 3:
			0:
				_boiler(node, rng, rng.randf_range(3.5, 5.0))
			1:
				_chimney(node, rng, rng.randf_range(3.0, 4.5))
			2:
				# A giant cog standing on its edge, half sunk in the ground.
				var pivot := Node3D.new()
				pivot.rotation = Vector3(PI / 2, 0, angle)
				pivot.position = Vector3(0, rng.randf_range(10.0, 18.0), 0)
				node.add_child(pivot)
				var cog := _prop(pivot, "cog", rng.randf_range(14.0, 24.0))
				cog.set_meta("spin", rng.randf_range(0.03, 0.08) * (1.0 if i % 2 == 0 else -1.0))
				cog.add_to_group("scenery_gears")
		backdrop_count += 1
	# Airships circle the platform high up.
	for i in 5:
		var orbit := Node3D.new()
		orbit.position = Vector3(centre.x, 0, centre.y)
		orbit.rotation.y = rng.randf() * TAU
		orbit.set_meta("speed", rng.randf_range(0.015, 0.035) * (1.0 if i % 2 == 0 else -1.0))
		orbit.add_to_group("scenery_orbits")
		holder.add_child(orbit)
		var ship := _prop(orbit, "airship", rng.randf_range(0.9, 1.5))
		ship.position = Vector3(rng.randf_range(55.0, 95.0), rng.randf_range(22.0, 45.0), 0)
		ship.rotation.y = PI / 2
		backdrop_count += 1


func _prop(parent: Node3D, model: String, k: float) -> Node3D:
	var m := Models.scene(model)
	m.scale = Vector3.ONE * k
	parent.add_child(m)
	return m


func _boiler(n: Node3D, rng: RandomNumberGenerator, k := 0.0) -> void:
	_prop(n, "boiler", k if k > 0.0 else rng.randf_range(0.8, 1.2))


## A tall brick chimney that puffs steam.
func _chimney(n: Node3D, rng: RandomNumberGenerator, k := 0.0) -> void:
	k = k if k > 0.0 else rng.randf_range(0.8, 1.2)
	_prop(n, "chimney", k)
	n.add_child(_steam(Vector3(0, 15.4 * k, 0), k))


## A tower with cogs on every platform that slowly turn.
func _gear_tower(n: Node3D, rng: RandomNumberGenerator) -> void:
	var levels := rng.randi_range(3, 5)
	_prop(n, "tower", 1.0)
	for k in levels:
		var cog := _prop(n, "cog", rng.randf_range(1.6, 2.6))
		cog.position = Vector3(0, 2.0 + k * 3.0, 0)
		cog.set_meta("spin", (1.0 if k % 2 == 0 else -1.0) * rng.randf_range(0.2, 0.5))
		cog.add_to_group("scenery_gears")


func _pipe_run(n: Node3D, rng: RandomNumberGenerator) -> void:
	_prop(n, "pipes", rng.randf_range(0.8, 1.3))


## A lamp post tall enough to light the deck, with one warm light.
func _lamp(n: Node3D) -> void:
	_prop(n, "lamp", 1.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.7, 0.35)
	light.light_energy = 2.0
	light.omni_range = 10.0
	light.position = Vector3(0, 11.2, 0)
	n.add_child(light)


func _steam(pos: Vector3, k := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 2.2) * k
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
	p.initial_velocity_min = 1.5 * k
	p.initial_velocity_max = 2.5 * k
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


func _material(color: Color, metallic := 0.0, rough := 0.9) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


func _process(delta: float) -> void:
	for orbit: Node3D in get_tree().get_nodes_in_group("scenery_orbits"):
		orbit.rotation.y += float(orbit.get_meta("speed", 0.0)) * delta
	for gear: Node3D in get_tree().get_nodes_in_group("scenery_gears"):
		gear.rotation.y += float(gear.get_meta("spin", 0.0)) * delta
