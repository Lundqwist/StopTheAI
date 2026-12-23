class_name TrackDef
extends RefCounted
## A track as a centre line the runner follows. Built from a level definition:
##   {"name": String, "points": [Vector2(x, z), ...], "half_widths": [float, ...], "barriers": [...]}
## "barriers" is optional: wall sections, each {"s": distance along the track, "length": along it,
## "from": float, "to": float (sideways offsets, positive to the left of the walking direction), "height": float}.
## One inside the half width is a wall on the path; one outside it is a wall beside the path.
## The corners are smoothed and the line is resampled so that points are at most STEP metres apart.
## `s` is the distance along the line from the start; `offset` is the sideways distance from the line
## (positive to the left of the walking direction; +Z on a track that runs along +X).
## Pure logic, no scene needed.

const STEP := 0.5
const SMOOTH_PASSES := 3
## Barriers are cut into pieces of at most this length so they follow bends.
const PIECE_STEP := 0.5
const BARRIER_HEIGHT := 1.2
## The runner keeps its middle this far from the edge of the track, and this far (its half width) from a barrier.
const EDGE_SAFE := 0.5
const RUNNER_RADIUS := 0.3

var level_name := ""
## The barrier definitions as given.
var barriers: Array = []

var _points := PackedVector2Array()
var _half_widths := PackedFloat32Array()
var _step := STEP
var _length := 0.0
var _pieces: Array = []


func _init(definition: Dictionary) -> void:
	level_name = definition.get("name", "")
	var pts: Array = definition.get("points", [])
	var widths: Array = definition.get("half_widths", [])
	assert(pts.size() >= 2 and pts.size() == widths.size(), "a track needs 2 or more points, each with a half width")
	for i in SMOOTH_PASSES:
		var smoothed := _smooth(pts, widths)
		pts = smoothed[0]
		widths = smoothed[1]
	_resample(pts, widths)
	barriers = definition.get("barriers", [])
	_build_pieces()


## Chaikin corner cutting with the end points kept. Returns [points, widths].
static func _smooth(pts: Array, widths: Array) -> Array:
	var out_p: Array = [pts[0]]
	var out_w: Array = [widths[0]]
	for i in pts.size() - 1:
		out_p.append(pts[i] * 0.75 + pts[i + 1] * 0.25)
		out_p.append(pts[i] * 0.25 + pts[i + 1] * 0.75)
		out_w.append(widths[i] * 0.75 + widths[i + 1] * 0.25)
		out_w.append(widths[i] * 0.25 + widths[i + 1] * 0.75)
	out_p.append(pts[pts.size() - 1])
	out_w.append(widths[widths.size() - 1])
	return [out_p, out_w]


func _resample(pts: Array, widths: Array) -> void:
	var cumulative := [0.0]
	for i in pts.size() - 1:
		cumulative.append(cumulative[i] + (pts[i + 1] - pts[i]).length())
	var total: float = cumulative[cumulative.size() - 1]
	var count := maxi(int(ceil(total / STEP)), 1)
	_step = total / count
	_length = total
	_points.resize(count + 1)
	_half_widths.resize(count + 1)
	var seg := 0
	for k in count + 1:
		var s := _step * k
		while seg < pts.size() - 2 and cumulative[seg + 1] < s:
			seg += 1
		var span: float = cumulative[seg + 1] - cumulative[seg]
		var f := 0.0 if span < 0.000001 else clampf((s - cumulative[seg]) / span, 0.0, 1.0)
		_points[k] = pts[seg].lerp(pts[seg + 1], f)
		_half_widths[k] = lerpf(widths[seg], widths[seg + 1], f)


func length() -> float:
	return _length


## Cuts every barrier into small boxes along the line. A piece: {c: centre (x, z), ax: unit vector along the
## track, ay: unit vector across it, hl: half length, hw: half width, height}.
func _build_pieces() -> void:
	_pieces = []
	for b: Dictionary in barriers:
		var s0 := clampf(float(b.s), 0.0, _length)
		var s1 := clampf(float(b.s) + float(b.length), 0.0, _length)
		var count := maxi(int(ceil((s1 - s0) / PIECE_STEP)), 1)
		var across := (float(b.get("from", 0.0)) + float(b.get("to", 0.0))) * 0.5
		var half_width := absf(float(b.get("to", 0.0)) - float(b.get("from", 0.0))) * 0.5
		for k in count:
			var a := lerpf(s0, s1, float(k) / count)
			var c := lerpf(s0, s1, float(k + 1) / count)
			var mid := (a + c) * 0.5
			var t := tangent_at(mid)
			var n := normal_at(mid)
			var along := Vector2(t.x, t.z)
			var centre := point_at(mid) + n * across
			_pieces.append({"c": Vector2(centre.x, centre.z), "ax": along, "ay": Vector2(-along.y, along.x),
				"hl": (c - a) * 0.5 + 0.03, "hw": half_width, "height": float(b.get("height", BARRIER_HEIGHT))})


func barrier_pieces() -> Array:
	return _pieces


## How far (x, z) `pos` is from the nearest barrier: 0 inside one, INF when the level has none.
func barrier_distance(pos: Vector2) -> float:
	var best := INF
	for p: Dictionary in _pieces:
		var d: Vector2 = pos - p.c
		var out := Vector2(maxf(absf(d.dot(p.ax)) - p.hl, 0.0), maxf(absf(d.dot(p.ay)) - p.hw, 0.0)).length()
		best = minf(best, out)
	return best


## True when a shot from `a` to `b` (world positions) would hit a barrier: the line crosses its footprint and the
## barrier is taller than the lower end of the line.
func barrier_blocks(a: Vector3, b: Vector3) -> bool:
	var low := minf(a.y, b.y)
	for p: Dictionary in _pieces:
		if p.height <= low:
			continue
		var da: Vector2 = Vector2(a.x, a.z) - p.c
		var db: Vector2 = Vector2(b.x, b.z) - p.c
		var pa := Vector2(da.dot(p.ax), da.dot(p.ay))
		var pb := Vector2(db.dot(p.ax), db.dot(p.ay))
		if _segment_hits_box(pa, pb, Vector2(p.hl, p.hw)):
			return true
	return false


## Segment against a box centred on the origin (slab method).
static func _segment_hits_box(a: Vector2, b: Vector2, half: Vector2) -> bool:
	var t0 := 0.0
	var t1 := 1.0
	var d := b - a
	for axis in 2:
		if absf(d[axis]) < 0.000001:
			if absf(a[axis]) > half[axis]:
				return false
		else:
			var u := (-half[axis] - a[axis]) / d[axis]
			var v := (half[axis] - a[axis]) / d[axis]
			t0 = maxf(t0, minf(u, v))
			t1 = minf(t1, maxf(u, v))
			if t0 > t1:
				return false
	return true


## The widest stretch of sideways offsets (Vector2(low, high), positive to the left) the runner's middle can
## walk in between progress `s` and `s + ahead`, keeping off the edge and clear of barriers on the path.
## With no way through it gives Vector2(0, 0).
func free_band(s: float, ahead := 0.0) -> Vector2:
	var narrow := INF
	var steps := maxi(int(ceil(ahead / PIECE_STEP)), 1)
	for k in steps + 1:
		narrow = minf(narrow, half_width_at(minf(s + ahead * float(k) / steps, _length)))
	var lo := -(narrow - EDGE_SAFE)
	var hi := narrow - EDGE_SAFE
	if hi < lo:
		return Vector2.ZERO
	var blocked: Array = []
	for b: Dictionary in barriers:
		if float(b.s) - RUNNER_RADIUS <= s + ahead and float(b.s) + float(b.length) + RUNNER_RADIUS >= s:
			blocked.append(Vector2(float(b.get("from", 0.0)) - RUNNER_RADIUS, float(b.get("to", 0.0)) + RUNNER_RADIUS))
	blocked.sort_custom(func(x: Vector2, y: Vector2): return x.x < y.x)
	var best := Vector2.ZERO
	var best_width := 0.0
	var cursor := lo
	for gap: Vector2 in blocked:
		if gap.x > cursor and minf(gap.x, hi) - cursor > best_width:
			best = Vector2(cursor, minf(gap.x, hi))
			best_width = best.y - best.x
		cursor = maxf(cursor, gap.y)
	if hi > cursor and hi - cursor > best_width:
		best = Vector2(cursor, hi)
		best_width = hi - cursor
	return best


## Number of sample points (one more than the number of pieces).
func point_count() -> int:
	return _points.size()


## The i-th sample point as a world position (y = 0).
func sample(i: int) -> Vector3:
	var p := _points[clampi(i, 0, _points.size() - 1)]
	return Vector3(p.x, 0.0, p.y)


func sample_half_width(i: int) -> float:
	return _half_widths[clampi(i, 0, _half_widths.size() - 1)]


func point_at(s: float) -> Vector3:
	var i := _index(s)
	var p := _points[i].lerp(_points[i + 1], _frac(s))
	return Vector3(p.x, 0.0, p.y)


## Unit vector along the track at `s`.
func tangent_at(s: float) -> Vector3:
	var i := _index(s)
	var d := _points[i + 1] - _points[i]
	if d.length_squared() < 0.000001:
		return Vector3.RIGHT
	d = d.normalized()
	return Vector3(d.x, 0.0, d.y)


## Unit vector to the left of the walking direction.
func normal_at(s: float) -> Vector3:
	var t := tangent_at(s)
	return Vector3(-t.z, 0.0, t.x)


func half_width_at(s: float) -> float:
	var i := _index(s)
	return lerpf(_half_widths[i], _half_widths[i + 1], _frac(s))


## Where a world position is on the track: Vector2(s, offset) for the nearest piece. With `s_hint` (0 or
## more) only the pieces within `window` metres of it are searched, so on a bend that doubles back a position
## is never taken for the other part of the track.
func project(pos: Vector3, s_hint := -1.0, window := 4.0) -> Vector2:
	var p := Vector2(pos.x, pos.z)
	var best_d := INF
	var best := Vector2.ZERO
	var first := 0
	var last := _points.size() - 2
	if s_hint >= 0.0:
		first = clampi(int(floor((s_hint - window) / _step)), 0, last)
		last = clampi(int(ceil((s_hint + window) / _step)), first, last)
	for i in range(first, last + 1):
		var a := _points[i]
		var d := _points[i + 1] - a
		var len2 := d.length_squared()
		var t := 0.0 if len2 < 0.000001 else clampf((p - a).dot(d) / len2, 0.0, 1.0)
		var closest := a + d * t
		var dist := p.distance_squared_to(closest)
		if dist < best_d:
			best_d = dist
			var dir := d.normalized() if len2 >= 0.000001 else Vector2.RIGHT
			best = Vector2((i + t) * _step, (p - closest).dot(Vector2(-dir.y, dir.x)))
	return best


## A world position in the track's own frame at `s`: x along the track, y height, z sideways.
func local_point(world: Vector3, s: float) -> Vector3:
	var rel := world - point_at(s)
	rel.y = 0.0
	return Vector3(s + rel.dot(tangent_at(s)), world.y, rel.dot(normal_at(s)))


## A direction or velocity in the track's own frame at `s`.
func local_dir(v: Vector3, s: float) -> Vector3:
	var flat := Vector3(v.x, 0.0, v.z)
	return Vector3(flat.dot(tangent_at(s)), v.y, flat.dot(normal_at(s)))


## The area the track covers (centre line grown by the widest half width), x and z of the world.
func bounds() -> Rect2:
	var lo := _points[0]
	var hi := _points[0]
	var widest := 0.0
	for i in _points.size():
		lo = lo.min(_points[i])
		hi = hi.max(_points[i])
		widest = maxf(widest, _half_widths[i])
	return Rect2(lo - Vector2(widest, widest), hi - lo + Vector2(widest, widest) * 2.0)


## Index of the piece `s` is on.
func _index(s: float) -> int:
	return clampi(int(floor(clampf(s, 0.0, _length) / _step)), 0, _points.size() - 2)


## How far along its piece `s` is (0 to 1).
func _frac(s: float) -> float:
	return clampf(clampf(s, 0.0, _length) / _step - _index(s), 0.0, 1.0)
