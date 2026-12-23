class_name TrackDef
extends RefCounted
## A track as a centre line the runner follows. Built from a level definition:
##   {"name": String, "points": [Vector2(x, z), ...], "half_widths": [float, ...]}
## The corners are smoothed and the line is resampled so that points are at most STEP metres apart.
## `s` is the distance along the line from the start; `offset` is the sideways distance from the line
## (positive to the left of the walking direction; +Z on a track that runs along +X).
## Pure logic, no scene needed.

const STEP := 0.5
const SMOOTH_PASSES := 3

var level_name := ""

var _points := PackedVector2Array()
var _half_widths := PackedFloat32Array()
var _step := STEP
var _length := 0.0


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
