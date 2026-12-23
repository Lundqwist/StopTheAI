class_name Levels
extends RefCounted
## The levels of the game. To add one, add a dictionary to `_definitions()`:
##   {"name": String, "points": [Vector2(x, z), ...], "half_widths": [float, ...]}
## The runner starts at the first point and finishes at the last one. See TrackDef.

static var _tracks := {}


static func count() -> int:
	return _definitions().size()


## The track of level `index` (0 is the first level).
static func track(index: int) -> TrackDef:
	var i := clampi(index, 0, count() - 1)
	if not _tracks.has(i):
		_tracks[i] = TrackDef.new(_definitions()[i])
	return _tracks[i]


static func level_name(index: int) -> String:
	return track(index).level_name


static func _definitions() -> Array:
	return [
		{
			"name": "Straight",
			"points": [Vector2(-10, 0), Vector2(10, 0)],
			"half_widths": [2.0, 2.0],
		},
		{
			"name": "S-bend",
			"points": _sine_points(-11, 11, 3.5, 22.0),
			"half_widths": _same(23, 2.0),
		},
		{
			"name": "Zig-zag",
			"points": [Vector2(-13, -3), Vector2(-6.5, 3), Vector2(0, -3), Vector2(6.5, 3), Vector2(13, -3)],
			"half_widths": _same(5, 1.75),
		},
		{
			"name": "Bridge",
			"points": [Vector2(-12, -3), Vector2(-4, -3), Vector2(4, 3), Vector2(12, 3)],
			"half_widths": [2.0, 1.0, 1.0, 2.0],
		},
	]


## One sine wave of z along x, a point every metre.
static func _sine_points(x_from: int, x_to: int, amplitude: float, wavelength: float) -> Array:
	var out := []
	for x in range(x_from, x_to + 1):
		out.append(Vector2(x, amplitude * sin(TAU * x / wavelength)))
	return out


static func _same(n: int, value: float) -> Array:
	var out := []
	out.resize(n)
	out.fill(value)
	return out
