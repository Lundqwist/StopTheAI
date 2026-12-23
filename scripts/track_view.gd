class_name TrackView
extends StaticBody3D
## The platform of a level, built from its TrackDef: a thick slab with collision, edge strips, the
## start and finish pads, and the two strips beside it where cannons may be placed.

const THICKNESS := 0.5
const RAIL_WIDTH := 0.15
const PAD_FROM := 0.1
const PAD_LENGTH := 1.8
const SEAM_EVERY := 2.0
const SEAM_WIDTH := 0.06
## Overlays sit this far above the surface so they do not flicker.
const LIFT := 0.01
## Size of the squares the cannon strips are drawn with.
const ZONE_CELL := 0.25

const STEEL := Color(0.3, 0.29, 0.29)
const STEEL_SIDE := Color(0.17, 0.16, 0.16)
const RAIL := Color(0.78, 0.55, 0.16)
const SEAM := Color(0.5, 0.36, 0.14)
const RIVET := Color(0.9, 0.7, 0.3)
## Distance between the brass rivets along the edges.
const RIVET_EVERY := 0.6
const START_PAD := Color(0.2, 0.45, 0.85)
const FINISH_PAD := Color(0.2, 0.75, 0.35)
const BARRIER := Color(0.36, 0.33, 0.31)

## The area the cannon strips cover (x and z of the world).
var zone_bounds := Rect2()
## The grass, flowers and boulders of the cannon areas, and the pipes that hold everything up.
var decor: ZoneDecor
var supports: Supports

var _track: TrackDef


## Builds (or rebuilds) the platform for `track`.
func build(track: TrackDef) -> void:
	_track = track
	for child in get_children():
		remove_child(child)
		child.queue_free()
	var count := track.point_count()
	var s_at := PackedFloat32Array()
	var centre := PackedVector3Array()
	var normal := PackedVector3Array()
	var half := PackedFloat32Array()
	for i in count:
		var s := track.length() * i / (count - 1)
		s_at.append(s)
		centre.append(track.sample(i))
		normal.append(_smooth_normal(track, s))
		half.append(track.sample_half_width(i))

	var slab := _Mesh.new(STEEL)
	var sides := _Mesh.new(STEEL_SIDE)
	var rails := _Mesh.new(RAIL)
	var seams := _Mesh.new(SEAM)
	var start := _Mesh.new(START_PAD)
	var finish := _Mesh.new(FINISH_PAD)
	var solid := PackedVector3Array()

	for i in count - 1:
		var l0 := centre[i] + normal[i] * half[i]
		var l1 := centre[i + 1] + normal[i + 1] * half[i + 1]
		var r0 := centre[i] - normal[i] * half[i]
		var r1 := centre[i + 1] - normal[i + 1] * half[i + 1]
		var down := Vector3(0, -THICKNESS, 0)
		slab.quad(l0, l1, r1, r0, Vector3.UP)
		solid.append_array(_Mesh.quad_tris(l0, l1, r1, r0, Vector3.UP))
		solid.append_array(_Mesh.quad_tris(l0 + down, l1 + down, r1 + down, r0 + down, Vector3.DOWN))
		var left_out := (normal[i] + normal[i + 1]).normalized()
		sides.quad(l0, l1, l1 + down, l0 + down, left_out)
		solid.append_array(_Mesh.quad_tris(l0, l1, l1 + down, l0 + down, left_out))
		sides.quad(r0, r1, r1 + down, r0 + down, -left_out)
		solid.append_array(_Mesh.quad_tris(r0, r1, r1 + down, r0 + down, -left_out))
		# Yellow edge strips.
		var lift := Vector3(0, LIFT, 0)
		rails.quad(l0 + lift, l1 + lift, l1 - normal[i + 1] * RAIL_WIDTH + lift, l0 - normal[i] * RAIL_WIDTH + lift, Vector3.UP)
		rails.quad(r0 + lift, r1 + lift, r1 + normal[i + 1] * RAIL_WIDTH + lift, r0 + normal[i] * RAIL_WIDTH + lift, Vector3.UP)

	# The ends of the slab.
	var end_down := Vector3(0, -THICKNESS, 0)
	var first_l := centre[0] + normal[0] * half[0]
	var first_r := centre[0] - normal[0] * half[0]
	solid.append_array(_Mesh.quad_tris(first_r, first_l, first_l + end_down, first_r + end_down, -track.tangent_at(0.0)))
	var last := count - 1
	var last_l := centre[last] + normal[last] * half[last]
	var last_r := centre[last] - normal[last] * half[last]
	solid.append_array(_Mesh.quad_tris(last_l, last_r, last_r + end_down, last_l + end_down, track.tangent_at(track.length())))

	var cells := _zone_cells(track)
	_pad(start, track, PAD_FROM, PAD_FROM + PAD_LENGTH)
	_pad(finish, track, track.length() - PAD_FROM - PAD_LENGTH, track.length() - PAD_FROM)
	var s := SEAM_EVERY
	while s < track.length() - 0.01:
		_seam(seams, track, s)
		s += SEAM_EVERY

	for part: _Mesh in [slab, sides, rails, seams, start, finish]:
		if not part.is_empty():
			var mi := MeshInstance3D.new()
			mi.mesh = part.commit()
			add_child(mi)
	_barriers(track)
	_rivets(track)
	decor = ZoneDecor.new()
	decor.name = "ZoneDecor"
	add_child(decor)
	decor.build(cells, ZONE_CELL, hash(track.length()))
	supports = Supports.new()
	supports.name = "Supports"
	add_child(supports)
	supports.build(track, cells, ZONE_CELL)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(solid)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)


## Brass rivets along both rails, drawn as one MultiMesh.
func _rivets(track: TrackDef) -> void:
	var spots: Array[Vector3] = []
	var s := RIVET_EVERY * 0.5
	while s < track.length():
		var n := _smooth_normal(track, s)
		var edge := track.half_width_at(s) - RAIL_WIDTH * 0.5
		for side in [1.0, -1.0]:
			spots.append(track.point_at(s) + n * edge * side + Vector3(0, LIFT * 2.0, 0))
		s += RIVET_EVERY
	var mesh := SphereMesh.new()
	mesh.radius = 0.045
	mesh.height = 0.06
	mesh.radial_segments = 32
	mesh.rings = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = RIVET
	mat.metallic = 0.9
	mat.roughness = 0.3
	mesh.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "Rivets"
	mmi.multimesh = mm
	add_child(mmi)


## The wall sections of the level: one body with a box (mesh and collision) for every piece.
func _barriers(track: TrackDef) -> void:
	var pieces := track.barrier_pieces()
	if pieces.is_empty():
		return
	var body := StaticBody3D.new()
	body.name = "Barriers"
	body.add_to_group("barriers")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BARRIER
	mat.metallic = 0.5
	mat.roughness = 0.5
	for p: Dictionary in pieces:
		var size := Vector3(p.hl * 2.0, p.height, p.hw * 2.0)
		var basis := Basis(Vector3.UP, atan2(-p.ax.y, p.ax.x))
		var origin := Vector3(p.c.x, p.height * 0.5, p.c.y)
		var mesh := MeshInstance3D.new()
		var box := Detail.rounded_box(size, 0.07)
		box.surface_set_material(0, mat)
		mesh.mesh = box
		mesh.transform = Transform3D(basis, origin)
		body.add_child(mesh)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		shape.transform = Transform3D(basis, origin)
		body.add_child(shape)
	add_child(body)


## The cannon strips: every small square where PlacementRules allows a cannon, so that what is drawn is exactly
## what can be used (also on the inside of a bend, where a strip drawn along the line would fold over itself).
func _zone_cells(track: TrackDef) -> Dictionary:
	var cells := {}
	var area := track.bounds().grow(PlacementRules.ZONE_FAR + 0.5)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	var x := snappedf(area.position.x, ZONE_CELL)
	while x < area.end.x:
		var z := snappedf(area.position.y, ZONE_CELL)
		while z < area.end.y:
			if PlacementRules.in_zone(Vector3(x + ZONE_CELL * 0.5, 0.0, z + ZONE_CELL * 0.5), track):
				cells[Vector2i(roundi(x / ZONE_CELL), roundi(z / ZONE_CELL))] = true
				lo = lo.min(Vector2(x, z))
				hi = hi.max(Vector2(x + ZONE_CELL, z + ZONE_CELL))
			z += ZONE_CELL
		x += ZONE_CELL
	zone_bounds = Rect2(lo, hi - lo) if lo.x < INF else Rect2()
	return cells


## A coloured patch across the full width of the track between progress `from` and `to`.
func _pad(part: _Mesh, track: TrackDef, from: float, to: float) -> void:
	var steps := maxi(int(ceil((to - from) / TrackDef.STEP)), 1)
	var lift := Vector3(0, LIFT * 2.0, 0)
	for k in steps:
		var s0 := lerpf(from, to, float(k) / steps)
		var s1 := lerpf(from, to, float(k + 1) / steps)
		var n0 := _smooth_normal(track, s0)
		var n1 := _smooth_normal(track, s1)
		var w0 := track.half_width_at(s0) - 0.2
		var w1 := track.half_width_at(s1) - 0.2
		part.quad(track.point_at(s0) + n0 * w0 + lift, track.point_at(s1) + n1 * w1 + lift,
			track.point_at(s1) - n1 * w1 + lift, track.point_at(s0) - n0 * w0 + lift, Vector3.UP)


func _seam(part: _Mesh, track: TrackDef, s: float) -> void:
	var n := _smooth_normal(track, s)
	var t := track.tangent_at(s)
	var c := track.point_at(s) + Vector3(0, LIFT * 1.5, 0)
	var w := track.half_width_at(s) - RAIL_WIDTH
	part.quad(c + n * w - t * SEAM_WIDTH * 0.5, c + n * w + t * SEAM_WIDTH * 0.5,
		c - n * w + t * SEAM_WIDTH * 0.5, c - n * w - t * SEAM_WIDTH * 0.5, Vector3.UP)


## The normal at `s`, averaged over a corner so that edges join without gaps.
static func _smooth_normal(track: TrackDef, s: float) -> Vector3:
	var a := track.normal_at(maxf(s - 0.01, 0.0))
	var b := track.normal_at(minf(s + 0.01, track.length()))
	var sum := a + b
	return sum.normalized() if sum.length() > 0.001 else a


## Collects triangles of one colour into a mesh.
class _Mesh:
	var _st := SurfaceTool.new()
	var _color: Color
	var _used := false

	func _init(color: Color) -> void:
		_color = color
		_st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func is_empty() -> bool:
		return not _used

	## The corners a, b, c, d go round the face; `normal` is the way it faces.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> void:
		_used = true
		for v in quad_tris(a, b, c, d, normal):
			_st.set_normal(normal)
			_st.add_vertex(v)

	## Two triangles for a quad, wound so that the front faces `normal` (Godot: clockwise is front).
	static func quad_tris(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3) -> PackedVector3Array:
		var facing := (b - a).cross(c - a).dot(normal)
		if facing > 0.0:
			return PackedVector3Array([a, c, b, a, d, c])
		return PackedVector3Array([a, b, c, a, c, d])

	func commit() -> ArrayMesh:
		var mesh := _st.commit()
		var mat := StandardMaterial3D.new()
		mat.albedo_color = _color
		mat.roughness = 0.6
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, mat)
		return mesh
