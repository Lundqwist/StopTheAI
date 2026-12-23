class_name AIBrain
extends RefCounted
## The learning part of the AI runner. No scene needed: it is given positions and returns decisions.
##
## What it learns:
##  - Danger map: where along the platform it gets hit. It sprints through those places.
##  - Ball prediction: it follows every ball in flight (gravity included) and, when one would pass
##    closer than its margin, tries each speed and sideways step, simulates a moment ahead and takes
##    the move that stays furthest from all the balls.
##  - Shot lead: how far ahead of the runner the shots land on average.
##  - Reaction: every hit makes it dodge earlier and by a wider margin; every dodge relaxes it a bit.

const BIN_COUNT := 10
const X_MIN := -10.0
const X_MAX := 10.0
const EDGE_Z := 1.5

const MARGIN_START := 0.5
const MARGIN_CAP := 1.5
const REACTION_START := 0.5
const REACTION_CAP := 1.4
const MARGIN_STEP := 0.15
const REACTION_STEP := 0.1
const DODGE_RELAX := 0.99
const DANGER_DECAY := 0.95
const LEAD_RATE := 0.2
const SPRINT_FACTOR := 1.3
const SPEED_OPTIONS := [0.0, 0.4, 0.7, 1.0, 1.3, 1.6, 2.0, 2.5]
## How far sideways (z) it may step to dodge, from where it stands.
const SIDE_OPTIONS := [-2.0, -1.4, -0.9, -0.5, -0.2, 0.0, 0.2, 0.5, 0.9, 1.4, 2.0]
## Dodging is planned in steps of this many seconds, at most this far ahead.
const STEP_TIME := 0.05
const MAX_HORIZON := 1.2
## It looks a little past the reaction time when it compares moves.
const HORIZON_EXTRA := 0.2
const CLEARANCE_CAP := 1.5
## The runner steers sideways like AIRunner does.
const STEER_GAIN := 6.0
const STEER_SPEED := 3.0
## Height range in which a ball would touch the runner.
const HIT_Y_MIN := -0.1
const HIT_Y_MAX := 1.8
## How close the middle of a ball must come to the middle of the runner to touch it (0.3 body + 0.15 ball).
const HIT_DISTANCE := 0.45
## The roll: it tries it when a hit is under this many seconds away and no normal move avoids it.
const ROLL_TRIGGER_TIME := 0.3
## Seconds between rolls at difficulty 1, and at difficulty 10.
const ROLL_COOLDOWN_EASY := 4.5
const ROLL_COOLDOWN_HARD := 2.5
## The wall: it puts one up when a ball arrives in this window (seconds) and its best dodge cannot keep the safe margin.
const WALL_TIME_MIN := 0.3
const WALL_TIME_MAX := 1.0
## This many balls about to arrive at once count as a volley even if it could dodge them.
const WALL_VOLLEY := 3
const WALL_COOLDOWN_EASY := 8.0
const WALL_COOLDOWN_HARD := 5.0

var run_speed := 2.5
var gravity_y := -9.8 * 0.3

## The stretch of the track the danger map covers, in the track's own frame (x runs from -length/2 to length/2).
var span_min := X_MIN
var span_max := X_MAX
## How far from the middle line it may go; the runner sets it from the track width.
var edge_z := EDGE_Z:
	set(value):
		edge_z = value
		edge_lo = -value
		edge_hi = value
## The sideways range it may dodge in (the runner sets it from the gap between barriers).
var edge_lo := -EDGE_Z
var edge_hi := EDGE_Z

## What it relaxes back to after dodges; higher difficulty raises this (see set_difficulty).
var margin_floor := MARGIN_START
var reaction_floor := REACTION_START
## How much more a hit teaches than normal.
var learn_rate := 1.0
## Seconds the runner must wait between rolls.
var roll_cooldown := ROLL_COOLDOWN_EASY
## From the last `decide`: the clearance of the best move it found and when the nearest threat arrives.
var last_clearance := INF
var last_threat_time := INF
## Seconds the runner must wait between walls.
var wall_cooldown := WALL_COOLDOWN_EASY
## The nearest incoming ball: when it arrives and which way (x, z in the track's frame) its source lies.
var last_ball_time := INF
var last_ball_dir := Vector2.ZERO
var last_ball_count := 0

var dodge_margin := MARGIN_START
var reaction_time := REACTION_START
var danger := PackedFloat32Array()
var lead_bias := 0.0
var shots_seen := 0
var dodges := 0
var hits := 0

var _danger_by_level := {}
var _level := 0
var _rng := RandomNumberGenerator.new()
var _seen := {}
var _threats := {}


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value
	danger.resize(BIN_COUNT)
	danger.fill(0.0)


## Turns its starting skill up for a difficulty (1 to 10): up to 90% of the way to the caps for margin and reaction
## time, and hits teach up to three times as much. Difficulty 1 is the plain start.
func set_difficulty(level: int) -> void:
	var boost := Difficulty.boost(level)
	margin_floor = MARGIN_START + 0.9 * boost * (MARGIN_CAP - MARGIN_START)
	reaction_floor = REACTION_START + 0.9 * boost * (REACTION_CAP - REACTION_START)
	learn_rate = 1.0 + 2.0 * boost
	roll_cooldown = lerpf(ROLL_COOLDOWN_EASY, ROLL_COOLDOWN_HARD, boost)
	wall_cooldown = lerpf(WALL_COOLDOWN_EASY, WALL_COOLDOWN_HARD, boost)
	dodge_margin = margin_floor
	reaction_time = reaction_floor


## Moves to another level: the danger map is kept per level, what it learned about margin and reaction time
## stays. `length` is the track length; positions are then given in the track's own frame.
func use_level(id: int, length: float) -> void:
	_danger_by_level[_level] = danger
	_level = id
	danger = _danger_by_level.get(id, PackedFloat32Array())
	if danger.size() != BIN_COUNT:
		danger = PackedFloat32Array()
		danger.resize(BIN_COUNT)
		danger.fill(0.0)
	span_min = -length * 0.5
	span_max = length * 0.5
	_seen.clear()
	_threats.clear()


## `balls` is an Array of {id: int, pos: Vector3, vel: Vector3}. A mortar shell comes as a blast instead:
## {id, blast: true, pos: where it lands, vel: zero, t: seconds until it lands, radius: how far the blast reaches}.
## Returns Vector2(speed factor, target z).
func decide(ai_pos: Vector3, balls: Array) -> Vector2:
	last_clearance = INF
	last_threat_time = INF
	last_ball_time = INF
	last_ball_dir = Vector2.ZERO
	last_ball_count = 0
	var present := {}
	var threats := []
	var live := []
	var live_blasts := []
	var base := SPRINT_FACTOR if danger[_bin(ai_pos.x)] >= 0.5 else 1.0
	var horizon := minf(reaction_time, MAX_HORIZON)
	for b: Dictionary in balls:
		var id: int = b.get("id", -1)
		present[id] = true
		if b.get("blast", false):
			live_blasts.append(b)
			if _clearance(ai_pos, base, ai_pos.z, [], horizon, [b]) < dodge_margin:
				threats.append(b)
			continue
		var imp = _impact(b.pos, b.vel, ai_pos)
		if id >= 0 and not _seen.has(id):
			_seen[id] = true
			record_shot(b.vel, b.pos, ai_pos, Vector3(run_speed * base, 0, 0))
		if imp == null:
			# Already past the runner: a ball it was dodging has missed.
			if _threats.has(id):
				_threats.erase(id)
				record_dodge()
			continue
		live.append(b)
		if imp.t <= WALL_TIME_MAX:
			last_ball_count += 1
		# A threat comes closer than the margin if the runner just keeps walking.
		if _clearance(ai_pos, base, ai_pos.z, [b], horizon) < dodge_margin:
			threats.append(b)
	# Threat balls that disappeared before reaching the runner count as dodged too.
	for id in _threats.keys():
		if not present.has(id):
			_threats.erase(id)
			record_dodge()
	if threats.is_empty():
		return Vector2(base, 0.0)

	for th: Dictionary in threats:
		_threats[th.get("id", -1)] = true
		if th.get("blast", false):
			last_threat_time = minf(last_threat_time, float(th.t))
		else:
			var when = _impact(th.pos, th.vel, ai_pos)
			if when != null:
				last_threat_time = minf(last_threat_time, float(when.t))
				var away := Vector2(-th.vel.x, -th.vel.z)
				if float(when.t) < last_ball_time and away.length() > 0.001:
					last_ball_time = float(when.t)
					last_ball_dir = away.normalized()
	# Try every move against every ball in flight and keep the one that stays furthest from all of them.
	var best := Vector2(base, ai_pos.z)
	var best_score := -INF
	for f: float in SPEED_OPTIONS:
		for dz: float in SIDE_OPTIONS:
			var zt := clampf(ai_pos.z + dz, edge_lo, edge_hi)
			var clear := _clearance(ai_pos, f, zt, live, horizon + HORIZON_EXTRA, live_blasts)
			var score := minf(clear, CLEARANCE_CAP) - 0.04 * absf(f - base) - 0.02 * absf(zt - ai_pos.z) \
				+ 0.02 * signf(lead_bias) * (base - f) + _rng.randf() * 0.001
			if score > best_score:
				best_score = score
				best = Vector2(f, zt)
				last_clearance = clear
	return best


## True when the last `decide` found no move that avoids a hit that is about to land: time to roll.
func wants_roll() -> bool:
	return last_threat_time <= ROLL_TRIGGER_TIME and last_clearance < HIT_DISTANCE


## True when a ball is on its way and either the best dodge cannot keep its safe margin or a volley of balls arrives
## together: time for a wall.
func wants_wall() -> bool:
	return last_ball_time >= WALL_TIME_MIN and last_ball_time <= WALL_TIME_MAX \
		and (last_clearance < dodge_margin or last_ball_count >= WALL_VOLLEY) and last_ball_dir != Vector2.ZERO


## Which way to roll (-1 or 1 in z): toward the middle of the track, or of `middle` (the walkable gap).
func roll_side(z: float, middle := 0.0) -> float:
	if absf(z - middle) > 0.3:
		return -signf(z - middle)
	return 1.0 if _rng.randf() < 0.5 else -1.0


## A ball was fired. Learns how far ahead of the runner shots land.
func record_shot(ball_vel: Vector3, ball_pos: Vector3, ai_pos: Vector3, _ai_vel: Vector3) -> void:
	var imp = _impact(ball_pos, ball_vel, ai_pos)
	if imp == null:
		return
	shots_seen += 1
	lead_bias = lerpf(lead_bias, imp.x - ai_pos.x, LEAD_RATE)


## `weight` is how much this hit teaches: 1 for a normal ball, less for the small shots of a machine gun.
func record_hit(ai_pos: Vector3, ball_id: int = -1, weight := 1.0) -> void:
	hits += 1
	danger[_bin(ai_pos.x)] += weight
	dodge_margin = minf(dodge_margin + MARGIN_STEP * weight * learn_rate, MARGIN_CAP)
	reaction_time = minf(reaction_time + REACTION_STEP * weight * learn_rate, REACTION_CAP)
	_threats.erase(ball_id)


func record_dodge() -> void:
	dodges += 1
	dodge_margin = maxf(dodge_margin * DODGE_RELAX, margin_floor)
	reaction_time = maxf(reaction_time * DODGE_RELAX, reaction_floor)


## Called when a round is over.
func end_round(_ai_won: bool) -> void:
	for i in BIN_COUNT:
		danger[i] *= DANGER_DECAY
	_seen.clear()
	_threats.clear()


## 0 (never hit) to 1 (maximum caution).
func skill() -> float:
	var m := (dodge_margin - MARGIN_START) / (MARGIN_CAP - MARGIN_START)
	var r := (reaction_time - REACTION_START) / (REACTION_CAP - REACTION_START)
	return clampf(0.5 * m + 0.5 * r, 0.0, 1.0)


func to_dict() -> Dictionary:
	return {
		"dodge_margin": dodge_margin, "reaction_time": reaction_time, "danger": Array(danger),
		"lead_bias": lead_bias, "hits": hits, "dodges": dodges, "shots_seen": shots_seen,
	}


func _bin(x: float) -> int:
	var f := (x - span_min) / (span_max - span_min)
	return clampi(int(floor(f * BIN_COUNT)), 0, BIN_COUNT - 1)


## When and where a ball reaches the runner's z plane. Null if it is moving away from it.
func _impact(pos: Vector3, vel: Vector3, ai_pos: Vector3):
	if absf(vel.z) < 0.001:
		return null
	var t := (ai_pos.z - pos.z) / vel.z
	if t <= 0.0:
		return null
	return {
		"t": t,
		"x": pos.x + vel.x * t,
		"y": pos.y + vel.y * t + 0.5 * gravity_y * t * t,
	}


## The closest any of `balls` comes to the runner within `horizon` seconds if the runner walks at
## `factor` times its normal speed and steers toward `target_z` the way AIRunner does. Balls fly on
## a parabola; one only counts while it is at a height where it would touch the runner.
## `blasts` (see decide) count at the moment they go off: how far the runner is from the middle of the blast,
## less the part of the radius it would be hurt in, so that the same margin works for both.
func _clearance(ai_pos: Vector3, factor: float, target_z: float, balls: Array, horizon: float,
		blasts: Array = []) -> float:
	var best := INF
	var rx := ai_pos.x
	var rz := ai_pos.z
	var steps := maxi(int(ceil(horizon / STEP_TIME)), 1)
	for i in steps:
		var t0 := i * STEP_TIME
		var t1 := t0 + STEP_TIME
		var vz := clampf((target_z - rz) * STEER_GAIN, -STEER_SPEED, STEER_SPEED)
		var rx1 := rx + run_speed * factor * STEP_TIME
		var rz1 := rz + vz * STEP_TIME
		for b: Dictionary in balls:
			var p0 := _ball_at(b, t0)
			var p1 := _ball_at(b, t1)
			if (p0.y + p1.y) * 0.5 < HIT_Y_MIN or (p0.y + p1.y) * 0.5 > HIT_Y_MAX:
				continue
			# Closest point of the straight piece of relative movement to the runner.
			var a := Vector2(p0.x - rx, p0.z - rz)
			var d := Vector2(p1.x - rx1, p1.z - rz1) - a
			var len2 := d.length_squared()
			var s := 0.0 if len2 < 0.000001 else clampf(-a.dot(d) / len2, 0.0, 1.0)
			best = minf(best, (a + d * s).length())
		for blast: Dictionary in blasts:
			var when: float = blast.t
			if when >= t0 and when < t1:
				var f := (when - t0) / STEP_TIME
				var here := Vector2(lerpf(rx, rx1, f), lerpf(rz, rz1, f))
				var spot := Vector2(blast.pos.x, blast.pos.z)
				best = minf(best, here.distance_to(spot) - (float(blast.radius) - HIT_DISTANCE))
		rx = rx1
		rz = rz1
	return best


func _ball_at(b: Dictionary, t: float) -> Vector3:
	return b.pos + b.vel * t + Vector3(0.0, 0.5 * gravity_y * t * t, 0.0)
