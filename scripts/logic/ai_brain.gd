class_name AIBrain
extends RefCounted
## The learning part of the AI runner. No scene needed: it is given positions and returns decisions.
##
## What it learns:
##  - Danger map: where along the platform it gets hit. It sprints through those places.
##  - Ball prediction: it extrapolates each ball to its own z plane and changes speed (and steps
##    sideways) when a ball would hit it.
##  - Shot lead: how far ahead of the runner the shots land on average.
##  - Reaction: every hit makes it dodge earlier and by a wider margin; every dodge relaxes it a bit.

const BIN_COUNT := 10
const X_MIN := -10.0
const X_MAX := 10.0
const EDGE_Z := 1.5

const MARGIN_START := 0.5
const MARGIN_CAP := 1.5
const REACTION_START := 0.4
const REACTION_CAP := 1.2
const MARGIN_STEP := 0.15
const REACTION_STEP := 0.1
const DODGE_RELAX := 0.98
const DANGER_DECAY := 0.9
const LEAD_RATE := 0.2
const SPRINT_FACTOR := 1.3
const SPEED_OPTIONS := [0.0, 0.5, 1.0, 1.5]
## Height range in which a ball would touch the runner.
const HIT_Y_MIN := -0.1
const HIT_Y_MAX := 1.8

var run_speed := 2.5
var gravity_y := -9.8 * 0.3

var dodge_margin := MARGIN_START
var reaction_time := REACTION_START
var danger := PackedFloat32Array()
var lead_bias := 0.0
var shots_seen := 0
var dodges := 0
var hits := 0

var _rng := RandomNumberGenerator.new()
var _seen := {}
var _threats := {}


func _init(seed_value: int = 0) -> void:
	_rng.seed = seed_value
	danger.resize(BIN_COUNT)
	danger.fill(0.0)


## `balls` is an Array of {id: int, pos: Vector3, vel: Vector3}.
## Returns Vector2(speed factor, target z).
func decide(ai_pos: Vector3, balls: Array) -> Vector2:
	var present := {}
	var threats := []
	var base := SPRINT_FACTOR if danger[_bin(ai_pos.x)] >= 0.5 else 1.0
	for b: Dictionary in balls:
		var id: int = b.get("id", -1)
		present[id] = true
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
		if imp.y < HIT_Y_MIN or imp.y > HIT_Y_MAX or imp.t > reaction_time:
			continue
		if _miss(imp, ai_pos, base) < dodge_margin:
			threats.append({"id": id, "imp": imp, "vel": b.vel})
	# Threat balls that disappeared before reaching the runner count as dodged too.
	for id in _threats.keys():
		if not present.has(id):
			_threats.erase(id)
			record_dodge()
	if threats.is_empty():
		return Vector2(base, 0.0)

	var best_f := base
	var best_score := -INF
	for f: float in SPEED_OPTIONS:
		var worst := INF
		for th in threats:
			worst = minf(worst, _miss(th.imp, ai_pos, f))
		var score := worst - 0.05 * absf(f - base) + 0.02 * signf(lead_bias) * (base - f) + _rng.randf() * 0.001
		if score > best_score:
			best_score = score
			best_f = f
	var urgent = threats[0]
	for th in threats:
		_threats[th.id] = true
		if th.imp.t < urgent.imp.t:
			urgent = th
	var shift := signf(urgent.vel.z) * dodge_margin
	return Vector2(best_f, clampf(ai_pos.z + shift, -EDGE_Z, EDGE_Z))


## A ball was fired. Learns how far ahead of the runner shots land.
func record_shot(ball_vel: Vector3, ball_pos: Vector3, ai_pos: Vector3, _ai_vel: Vector3) -> void:
	var imp = _impact(ball_pos, ball_vel, ai_pos)
	if imp == null:
		return
	shots_seen += 1
	lead_bias = lerpf(lead_bias, imp.x - ai_pos.x, LEAD_RATE)


func record_hit(ai_pos: Vector3, ball_id: int = -1) -> void:
	hits += 1
	danger[_bin(ai_pos.x)] += 1.0
	dodge_margin = minf(dodge_margin + MARGIN_STEP, MARGIN_CAP)
	reaction_time = minf(reaction_time + REACTION_STEP, REACTION_CAP)
	_threats.erase(ball_id)


func record_dodge() -> void:
	dodges += 1
	dodge_margin = maxf(dodge_margin * DODGE_RELAX, MARGIN_START)
	reaction_time = maxf(reaction_time * DODGE_RELAX, REACTION_START)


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
	var f := (x - X_MIN) / (X_MAX - X_MIN)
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


## Distance in x between the ball and the runner when the ball arrives, if the runner moves at
## `factor` times its normal speed.
func _miss(imp: Dictionary, ai_pos: Vector3, factor: float) -> float:
	return absf(imp.x - (ai_pos.x + run_speed * factor * imp.t))
