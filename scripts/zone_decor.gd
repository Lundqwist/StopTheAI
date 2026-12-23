class_name ZoneDecor
extends Node3D
## The cannon areas as grass: a thick green slab with tufts of tall grass and flowers, edged with boulders that are held
## together by brass straps and bolts. Only for looking at: there is no collision.

const THICKNESS := 0.5
const GRASS := [Color(0.24, 0.55, 0.2), Color(0.3, 0.63, 0.22), Color(0.21, 0.48, 0.18)]
const EARTH := Color(0.3, 0.2, 0.12)
const FLOWERS := [Color(1.0, 0.95, 0.85), Color(1.0, 0.85, 0.2), Color(0.95, 0.4, 0.55), Color(0.9, 0.2, 0.2), Color(0.7, 0.5, 0.95)]
const BRASS := Color(0.8, 0.58, 0.18)
## Chance, per cell, of a tuft of grass, a tall tuft and a flower.
const TUFT_CHANCE := 0.32
const TALL_CHANCE := 0.06
const FLOWER_CHANCE := 0.08

var tufts := 0
var flowers := 0
var boulders := 0


## `cells` holds the grass squares as Vector2i (square x and z index); `size` is the side of a square in metres.
func build(cells: Dictionary, size: float, seed_value: int) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	tufts = 0
	flowers = 0
	boulders = 0
	if cells.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 104729 + 5
	_slab(cells, size, rng)
	var tuft_spots: Array[Transform3D] = []
	var tuft_colors: Array[Color] = []
	var stem_spots: Array[Transform3D] = []
	var head_spots: Array[Transform3D] = []
	var head_colors: Array[Color] = []
	var rock_spots: Array[Transform3D] = []
	var rock_colors: Array[Color] = []
	var strap_spots: Array[Transform3D] = []
	var bolt_spots: Array[Transform3D] = []
	var washer_spots: Array[Transform3D] = []
	for c: Vector2i in cells:
		var x0 := c.x * size
		var z0 := c.y * size
		if rng.randf() < TUFT_CHANCE:
			var tall := rng.randf() < TALL_CHANCE / TUFT_CHANCE
			var k := rng.randf_range(1.5, 2.0) if tall else rng.randf_range(0.6, 1.0)
			var basis := Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3(k, k, k))
			tuft_spots.append(Transform3D(basis, Vector3(x0 + rng.randf() * size, 0.11 * k, z0 + rng.randf() * size)))
			tuft_colors.append(GRASS[rng.randi() % GRASS.size()].darkened(rng.randf() * 0.15))
		if rng.randf() < FLOWER_CHANCE:
			var p := Vector3(x0 + rng.randf() * size, 0.0, z0 + rng.randf() * size)
			var h := rng.randf_range(0.18, 0.3)
			stem_spots.append(Transform3D(Basis.IDENTITY.scaled(Vector3(1, h / 0.2, 1)), p + Vector3(0, h * 0.5, 0)))
			head_spots.append(Transform3D(Basis.IDENTITY, p + Vector3(0, h, 0)))
			head_colors.append(FLOWERS[rng.randi() % FLOWERS.size()])
		# Boulders sit along every free side of an edge cell.
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if cells.has(c + d) or rng.randf() > 0.7:
				continue
			var mid := Vector2(x0 + size * 0.5, z0 + size * 0.5) + Vector2(d) * size * 0.5
			var along := Vector2(d.y, d.x) * rng.randf_range(-0.1, 0.1)
			var r := rng.randf_range(0.18, 0.34)
			var ry := r * rng.randf_range(0.7, 0.95)
			var pos := Vector3(mid.x + along.x, 0.0, mid.y + along.y)
			var yaw := rng.randf() * TAU
			var rock_basis := Basis.from_euler(Vector3(0, yaw, 0)).scaled(Vector3(r * rng.randf_range(0.9, 1.3), ry, r))
			rock_spots.append(Transform3D(rock_basis, pos))
			var g := rng.randf_range(0.7, 1.1)
			rock_colors.append(Color(0.3, 0.29, 0.27) * g)
			boulders += 1
			if rng.randf() < 0.6:
				# A brass band round the rock, with a bolt and washer on top.
				strap_spots.append(Transform3D(rock_basis, pos + Vector3(0, ry * 0.15, 0)))
				bolt_spots.append(Transform3D(Basis.IDENTITY, pos + Vector3(0, ry * 0.95, 0)))
				washer_spots.append(Transform3D(Basis.IDENTITY, pos + Vector3(0, ry * 0.9, 0)))
	tufts = tuft_spots.size()
	flowers = head_spots.size()
	_multi("Tufts", _cone(), tuft_spots, tuft_colors, Color(1, 1, 1))
	_multi("Stems", _stick(0.008, 0.2), stem_spots, [], Color(0.2, 0.5, 0.18))
	_multi("Flowers", _blob(0.045), head_spots, head_colors, Color(1, 1, 1))
	_multi("Boulders", _rock(), rock_spots, rock_colors, Color(1, 1, 1), 0.0, 0.9)
	_multi("Straps", _ring(), strap_spots, [], BRASS, 0.9, 0.3)
	_multi("Bolts", _stick(0.06, 0.05, 6), bolt_spots, [], BRASS, 0.9, 0.3)
	_multi("Washers", _stick(0.11, 0.02, 12), washer_spots, [], BRASS, 0.9, 0.3)


func _multi(label: String, mesh: Mesh, spots: Array[Transform3D], colors: Array[Color], base: Color, metal := 0.0, rough := 0.8) -> void:
	if spots.is_empty():
		return
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base
	mat.metallic = metal
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if not colors.is_empty():
		mat.vertex_color_use_as_albedo = true
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = label
	mmi.multimesh = mm
	add_child(mmi)


func _cone() -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = 0.045
	m.height = 0.22
	m.radial_segments = 5
	m.rings = 1
	return m


func _stick(radius: float, height: float, sides := 5) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	return m


func _blob(radius: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 8
	m.rings = 4
	return m


func _rock() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 1.0
	m.height = 2.0
	m.radial_segments = 10
	m.rings = 6
	return m


## A flat ring of radius 1 (scaled to the rock it goes round).
func _ring() -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = 0.92
	m.outer_radius = 1.08
	m.rings = 16
	m.ring_segments = 6
	return m


## The grass slab: green top, earth sides and underside, one square at a time.
func _slab(cells: Dictionary, size: float, rng: RandomNumberGenerator) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var t := THICKNESS
	for c: Vector2i in cells:
		var x0 := c.x * size
		var x1 := x0 + size
		var z0 := c.y * size
		var z1 := z0 + size
		_quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1), Vector3.UP, GRASS[rng.randi() % GRASS.size()])
		_quad(st, Vector3(x0, -t, z0), Vector3(x1, -t, z0), Vector3(x1, -t, z1), Vector3(x0, -t, z1), Vector3.DOWN, EARTH)
		if not cells.has(c + Vector2i(1, 0)):
			_quad(st, Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x1, -t, z1), Vector3(x1, -t, z0), Vector3.RIGHT, EARTH)
		if not cells.has(c + Vector2i(-1, 0)):
			_quad(st, Vector3(x0, 0, z0), Vector3(x0, 0, z1), Vector3(x0, -t, z1), Vector3(x0, -t, z0), Vector3.LEFT, EARTH)
		if not cells.has(c + Vector2i(0, 1)):
			_quad(st, Vector3(x0, 0, z1), Vector3(x1, 0, z1), Vector3(x1, -t, z1), Vector3(x0, -t, z1), Vector3.BACK, EARTH)
		if not cells.has(c + Vector2i(0, -1)):
			_quad(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, -t, z0), Vector3(x0, -t, z0), Vector3.FORWARD, EARTH)
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "Grass"
	mi.mesh = mesh
	add_child(mi)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	var order := [a, c, b, a, d, c] if (b - a).cross(c - a).dot(normal) > 0.0 else [a, b, c, a, c, d]
	for v: Vector3 in order:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(v)
