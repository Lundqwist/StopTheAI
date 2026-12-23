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
		{
			# A straight with a slalom: walls on the path from alternating sides, and short walls beside it.
			"name": "Gatehouse",
			"points": [Vector2(-12, 0), Vector2(12, 0)],
			"half_widths": [2.0, 2.0],
			"barriers": [
				{"s": 6.0, "length": 1.0, "from": 0.1, "to": 1.9},
				{"s": 12.0, "length": 1.0, "from": -1.9, "to": -0.1},
				{"s": 18.0, "length": 1.0, "from": 0.1, "to": 1.9},
				{"s": 8.5, "length": 3.0, "from": 2.7, "to": 3.1},
				{"s": 14.5, "length": 3.0, "from": -3.1, "to": -2.7},
			],
		},
		{
			# An S-bend with pillars in the way.
			"name": "Pipeworks",
			"points": _sine_points(-12, 12, 3.0, 24.0),
			"half_widths": _same(25, 2.2),
			"barriers": [
				{"s": 13.0, "length": 1.4, "from": -0.4, "to": 0.4},
				{"s": 21.0, "length": 1.0, "from": 0.4, "to": 1.4},
				{"s": 6.0, "length": 4.0, "from": 2.8, "to": 3.2},
				{"s": 16.0, "length": 4.0, "from": -3.2, "to": -2.8},
			],
		},
		{
			# Wide and open, with blocks to weave between.
			"name": "Boiler Yard",
			"points": [Vector2(-12, -1), Vector2(-4, -1), Vector2(4, 1), Vector2(12, 1)],
			"half_widths": _same(4, 3.0),
			"barriers": [
				{"s": 6.0, "length": 1.6, "from": -2.6, "to": -0.8},
				{"s": 10.0, "length": 1.6, "from": 0.8, "to": 2.6},
				{"s": 14.0, "length": 1.6, "from": -2.6, "to": -0.8},
				{"s": 18.0, "length": 1.6, "from": 0.8, "to": 2.6},
				{"s": 4.0, "length": 3.0, "from": 3.6, "to": 4.0},
				{"s": 12.0, "length": 3.0, "from": -4.0, "to": -3.6},
				{"s": 19.0, "length": 3.0, "from": 3.6, "to": 4.0},
			],
		},
		{
			# A U-turn: the two legs are 8 m apart with a wall between them.
			"name": "Hairpin",
			"points": [Vector2(-9, -4), Vector2(5, -4), Vector2(5, 4), Vector2(-9, 4)],
			"half_widths": _same(4, 1.8),
			"barriers": [
				{"s": 2.5, "length": 8.5, "from": 3.9, "to": 4.3},
				{"s": 9.0, "length": 1.0, "from": 0.1, "to": 1.5},
				{"s": 25.0, "length": 1.0, "from": -1.5, "to": -0.1},
			],
		},
		{
			# Very narrow, with long walls beside it.
			"name": "Narrows",
			"points": [Vector2(-12, 0), Vector2(-4, -2), Vector2(4, 2), Vector2(12, 0)],
			"half_widths": _same(4, 1.0),
			"barriers": [
				{"s": 4.0, "length": 8.0, "from": 1.6, "to": 2.0},
				{"s": 12.0, "length": 8.0, "from": -2.0, "to": -1.6},
			],
		},
		{
			# The zig-zag with walls on the path and on the outside of the corners.
			"name": "Foundry Gauntlet",
			"points": [Vector2(-14, -3), Vector2(-7, 3), Vector2(0, -3), Vector2(7, 3), Vector2(14, -3)],
			"half_widths": _same(5, 2.0),
			"barriers": [
				{"s": 4.5, "length": 1.0, "from": 0.1, "to": 1.9},
				{"s": 12.5, "length": 1.0, "from": -1.9, "to": -0.1},
				{"s": 20.5, "length": 1.0, "from": 0.1, "to": 1.9},
				{"s": 27.0, "length": 1.0, "from": -1.9, "to": -0.1},
				{"s": 7.0, "length": 3.0, "from": 2.6, "to": 3.0},
				{"s": 15.0, "length": 3.0, "from": -3.0, "to": -2.6},
				{"s": 23.0, "length": 3.0, "from": 2.6, "to": 3.0},
			],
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
