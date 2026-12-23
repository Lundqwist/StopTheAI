class_name AIRunner
extends CharacterBody3D
## The AI that walks along the track of the level, from its start to its end.

signal crossed
signal knocked_off
## Emitted when a ball hits the runner.
signal hit_received
## Emitted when the runner starts a roll.
signal rolled
## Emitted when the runner puts up a wall.
signal walled

const SPEED := 2.5
## Where on the track the runner starts and how far from the end it counts as across (level 1: x -9 and x 9).
const START_S := 1.0
const FINISH_GAP := 1.0
## The blue start pad ends here (progress 1.9, level 1: x -8.1). The runner cannot be hit while it stands on it.
const SAFE_S_MAX := 1.9
const GRAVITY := 20.0
const FALL_LIMIT_Y := -3.0
## How fast knockback fades, per second.
const KNOCK_DECAY := 3.0
## Slowing hits (the machine gun) add up to at most this much of the walking speed, and fade this much per second.
const SLOW_MAX := 0.7
const SLOW_FADE := 0.6
## A roll: how long it lasts, how fast it moves sideways. Nothing can hit the runner while it rolls.
const ROLL_TIME := 0.4
const ROLL_SPEED := 5.0
## A wall goes this far from the runner, toward where the balls come from.
const WALL_DISTANCE := 1.1
## How far ahead (metres along the track) it looks for barriers on its path.
const LOOKAHEAD := 3.0
## While knocked back harder than this the runner cannot steer.
const STUN_LIMIT := 0.5
const LATERAL_SPEED := 3.0
## Height of the runner's centre above the platform.
const STAND_HEIGHT := 0.85
## The runner turns to face along the track at this rate.
const TURN_RATE := 10.0
## Teleporting in: how long the AI takes to appear out of the portal at the start.
const APPEAR_TIME := 0.9
## Teleporting out: how long it takes to walk into the portal at the end and vanish.
const VANISH_TIME := 0.7
## A speed factor above this counts as a sprint.
const SPRINT_MIN := 1.05

## The track the runner walks.
var track: TrackDef = Levels.track(0)
## Set to false to make the runner walk straight (used by tests that are not about the AI).
var brain_enabled := true
## While true the runner stands still (waiting for the player to place cannons on a new level).
var hold := false
var brain := AIBrain.new(randi())
var _done := false
var _knock := Vector3.ZERO
var _slow := 0.0
var _roll_left := 0.0
var _roll_cd := 0.0
var _roll_dir := 1.0
var _wall_cd := 0.0
var _stun_left := 0.0
var _model: Node3D
var _progress := START_S
var _anim: AnimationPlayer
var _sprinting := false
var _appear_left := 0.0
var _vanish_left := 0.0
var _vanish_from := Vector3.ZERO
var _magic: SprintMagic


func _ready() -> void:
	add_to_group("ai_runner")
	_anim = find_child("AnimationPlayer", true, false) as AnimationPlayer
	_model = get_node_or_null("Model") as Node3D
	_magic = SprintMagic.new()
	_magic.name = "SprintMagic"
	add_child(_magic)
	if _anim != null and not _anim.get_animation_list().is_empty():
		var anim_name := _anim.get_animation_list()[0]
		_anim.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		_anim.play(anim_name)


## True while the runner is still crossing (not knocked off and not across).
func is_active() -> bool:
	return not _done


## True during a roll: nothing can hit the runner.
func is_rolling() -> bool:
	return _roll_left > 0.0


## True while the runner runs faster than normal (through a dangerous stretch).
func is_sprinting() -> bool:
	return _sprinting


## True while it is appearing out of the start portal.
func is_appearing() -> bool:
	return _appear_left > 0.0


## True while it walks into the end portal.
func is_vanishing() -> bool:
	return _vanish_left > 0.0


## Seconds until the next roll is possible.
func roll_cooldown_left() -> float:
	return _roll_cd


## Starts a roll sideways (`dir` -1 or 1 in the track's z) if the cooldown allows. Returns whether it started.
func roll(dir: float) -> bool:
	if _done or is_rolling() or _roll_cd > 0.0 or is_stunned():
		return false
	_roll_left = ROLL_TIME
	_roll_cd = brain.roll_cooldown
	_roll_dir = signf(dir) if dir != 0.0 else 1.0
	if is_inside_tree():
		Effects.burst(get_parent(), global_position - Vector3(0, 0.6, 0), Color(0.8, 0.75, 0.6), 10, 2.0)
	rolled.emit()
	return true


## Seconds until the next wall is possible.
func wall_cooldown_left() -> float:
	return _wall_cd


## Puts up a wall toward `source` (x, z in the track's frame: which way the balls come from) if the cooldown
## allows. Returns the wall, or null.
func place_wall(source: Vector2) -> Wall:
	if _done or is_stunned() or _wall_cd > 0.0 or source == Vector2.ZERO or not is_inside_tree():
		return null
	var s := progress()
	var dir := (track.tangent_at(s) * source.x + track.normal_at(s) * source.y)
	dir.y = 0.0
	dir = dir.normalized()
	var wall := Wall.new()
	get_parent().add_child(wall)
	var spot := global_position + dir * WALL_DISTANCE
	spot.y = Wall.HEIGHT * 0.5
	wall.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), spot)
	_wall_cd = brain.wall_cooldown
	walled.emit()
	return wall


## True while the runner stands on the blue start pad, where nothing can hit it.
func is_safe() -> bool:
	return progress() < SAFE_S_MAX


## How far along the track the runner is, in metres.
func progress() -> float:
	var flat := Vector3(global_position.x, 0.0, global_position.z)
	var found := track.project(flat, _progress)
	# A runner moved far from where it was (a test or a restart) is looked up on the whole track.
	if track.point_at(found.x).distance_to(flat) > track.half_width_at(found.x) + 1.0:
		found = track.project(flat)
	_progress = found.x
	return _progress


## Changes to another level's track and puts the runner at its start. `level_id` keeps the AI's danger map apart.
func set_track(new_track: TrackDef, level_id := 0) -> void:
	track = new_track
	brain.use_level(level_id, track.length())
	reset()


## Puts the runner at progress `s` on the track, facing along it.
func place_at_progress(s: float) -> void:
	_progress = clampf(s, 0.0, track.length())
	global_transform = Transform3D(_facing(_progress), track.point_at(_progress) + Vector3(0, STAND_HEIGHT, 0))
	velocity = Vector3.ZERO


## Puts the runner back at the start for a new round.
func reset() -> void:
	place_at_progress(START_S)
	_knock = Vector3.ZERO
	_slow = 0.0
	_roll_left = 0.0
	_roll_cd = 0.0
	_wall_cd = 0.0
	_stun_left = 0.0
	_sprinting = false
	_vanish_left = 0.0
	_appear_left = 0.0
	if _model != null:
		_model.scale = Vector3.ONE
	if is_inside_tree():
		for old in get_tree().get_nodes_in_group("spawn_portals"):
			old.free()
		_materialize()
	for old in get_tree().get_nodes_in_group("walls") if is_inside_tree() else []:
		old.queue_free()
	_tumble()
	_done = false
	if _anim != null:
		_anim.play()


## Stunned: it cannot walk, dodge, roll or put up a wall for a moment.
func is_stunned() -> bool:
	return _stun_left > 0.0


## Stuns it for `seconds` (not on the safe pad, and not while it rolls).
func stun(seconds: float) -> void:
	if _done or is_safe() or is_rolling():
		return
	_stun_left = maxf(_stun_left, seconds)


## Called by a ball. `impulse` is a velocity that fades over time.
## `slow` takes that much of the walking speed away; hits add up (to SLOW_MAX) and fade.
func hit(impulse: Vector3, ball_id: int = -1, weight := 1.0, slow := 0.0) -> void:
	if _done or is_safe() or is_rolling():
		return
	brain.record_hit(_local(global_position, progress()), ball_id, weight)
	hit_received.emit()
	_knock += Vector3(impulse.x, 0.0, impulse.z)
	_slow = minf(_slow + slow, SLOW_MAX)


func _process(delta: float) -> void:
	if _appear_left > 0.0:
		_appear_left = maxf(_appear_left - delta, 0.0)
		var k := 1.0 - _appear_left / APPEAR_TIME
		if _model != null:
			# It grows out of the portal, a little late so the portal opens first.
			var g := smoothstep(0.25, 1.0, k)
			_model.scale = Vector3.ONE * maxf(g, 0.001)
	if _vanish_left > 0.0:
		_vanish_left = maxf(_vanish_left - delta, 0.0)
		var k := 1.0 - _vanish_left / VANISH_TIME
		global_position = _vanish_from.lerp(_vanish_to(), smoothstep(0.0, 1.0, k))
		if _model != null:
			_model.scale = Vector3.ONE * maxf(1.0 - smoothstep(0.35, 1.0, k), 0.001)
		if _vanish_left <= 0.0:
			Effects.burst(get_parent(), _vanish_to(), Color(0.75, 0.8, 1.0), 30, 3.5)
	if _magic != null:
		_magic.active = not _done and (is_rolling() or _sprinting)


## The spot in the end portal the runner walks to.
func _vanish_to() -> Vector3:
	return track.point_at(track.length()) + Vector3(0, STAND_HEIGHT, 0)


## Opens a portal at the runner's feet and starts it growing out of it.
func _materialize() -> void:
	var feet := global_position - Vector3(0, STAND_HEIGHT, 0)
	var portal := Portal.create(get_parent(), feet, track.tangent_at(progress()), APPEAR_TIME + 0.2, "spawn_portals")
	portal.flash()
	_appear_left = APPEAR_TIME
	if _model != null:
		_model.scale = Vector3.ONE * 0.001


func _physics_process(delta: float) -> void:
	if _done or hold:
		return
	var s := progress()
	var along := track.tangent_at(s)
	var side := track.normal_at(s)
	_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * _knock.length() * delta)
	_slow = maxf(_slow - SLOW_FADE * delta, 0.0)
	_roll_cd = maxf(_roll_cd - delta, 0.0)
	_wall_cd = maxf(_wall_cd - delta, 0.0)
	_stun_left = maxf(_stun_left - delta, 0.0)
	_roll_left = maxf(_roll_left - delta, 0.0)
	var factor := 1.0
	var lateral := 0.0
	_sprinting = false
	# The gap it can walk through ahead: the track less its edges and any barrier on the path.
	var band := track.free_band(s, LOOKAHEAD)
	var z_now := _local(global_position, s).z
	if brain_enabled and _knock.length() < STUN_LIMIT and not is_stunned():
		brain.edge_z = maxf(track.half_width_at(s) - 0.5, 0.5)
		brain.edge_lo = band.x
		brain.edge_hi = band.y
		var here := _local(global_position, s)
		var d := brain.decide(here, _visible_balls(s))
		factor = d.x
		_sprinting = factor > SPRINT_MIN
		lateral = clampf((clampf(d.y, band.x, band.y) - here.z) * 6.0, -LATERAL_SPEED, LATERAL_SPEED)
		if not is_rolling() and brain.wants_roll():
			roll(brain.roll_side(here.z, (band.x + band.y) * 0.5))
		elif _wall_cd <= 0.0 and brain.wants_wall():
			place_wall(brain.last_ball_dir)
	elif not brain_enabled and not track.barriers.is_empty():
		# No brain: it keeps its line but goes round barriers.
		lateral = clampf((clampf(z_now, band.x, band.y) - z_now) * 6.0, -LATERAL_SPEED, LATERAL_SPEED)
	if is_rolling():
		var at_edge := (_roll_dir > 0.0 and z_now >= band.y - 0.05) or (_roll_dir < 0.0 and z_now <= band.x + 0.05)
		factor = 1.0
		lateral = 0.0 if at_edge else _roll_dir * ROLL_SPEED
	_tumble()
	factor *= 1.0 - _slow
	if is_stunned():
		factor = 0.0
		lateral = 0.0
	elif not is_safe():
		for fire: Fire in get_tree().get_nodes_in_group("fires"):
			if fire.covers(global_position):
				factor *= 1.0 - Fire.SLOW
				break
	if _anim != null:
		_anim.speed_scale = factor
	var fall := velocity.y - GRAVITY * delta
	velocity = along * SPEED * factor + side * lateral + Vector3(_knock.x, 0.0, _knock.z)
	velocity.y = fall
	rotation.y = lerp_angle(rotation.y, atan2(-along.z, along.x), minf(1.0, TURN_RATE * delta))
	move_and_slide()
	if global_position.y < FALL_LIMIT_Y:
		_finish()
		knocked_off.emit()
	elif progress() >= track.length() - FINISH_GAP:
		_finish()
		_vanish()
		crossed.emit()


## Turns the model over during a roll and back upright after it.
func _tumble() -> void:
	if _model != null:
		_model.rotation.x = TAU * _roll_dir * (1.0 - _roll_left / ROLL_TIME) if is_rolling() else 0.0


## Having got across, it walks into the portal at the end of the track and teleports away.
func _vanish() -> void:
	_vanish_from = global_position
	_vanish_left = VANISH_TIME
	_appear_left = 0.0
	_sprinting = false
	for portal: Portal in get_tree().get_nodes_in_group("end_portal"):
		portal.flash()


func _finish() -> void:
	_done = true
	if _anim != null:
		_anim.pause()
	velocity = Vector3.ZERO


## A world position in the track's frame at progress `s`, with x centred on the middle of the track so that
## level 1 gives the same numbers as the world did before levels.
func _local(world: Vector3, s: float) -> Vector3:
	var p := track.local_point(world, s)
	p.x -= track.length() * 0.5
	return p


func _facing(s: float) -> Basis:
	var t := track.tangent_at(s)
	return Basis(Vector3.UP, atan2(-t.z, t.x))


func _visible_balls(s: float) -> Array:
	var list := []
	for b: Ball in get_tree().get_nodes_in_group("balls"):
		# Bullets that only slow it down are not worth dodging.
		if b.knock_scale <= 0.0:
			continue
		var pos := _local(b.global_position, s)
		list.append({"id": b.get_instance_id(), "pos": pos, "vel": track.local_dir(b.linear_velocity, s)})
	# A mortar shell is a blast that will happen at a known place and time.
	for shell: Shell in get_tree().get_nodes_in_group("shells"):
		var land := shell.landing()
		var spot := _local(land.pos + Vector3(0, STAND_HEIGHT, 0), s)
		list.append({"id": shell.get_instance_id(), "blast": true, "pos": spot, "vel": Vector3.ZERO,
			"t": land.time, "radius": Shell.REACH})
	return list
