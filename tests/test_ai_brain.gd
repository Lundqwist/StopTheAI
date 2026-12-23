extends RefCounted
## The learning brain, tested without any scene.

const AI := Vector3(0, 0.85, 0)


## A ball fired from z = 3.5 straight toward the runner's z plane, landing at x `land_x`.
func _ball(land_x: float, speed := 14.0, id := 1) -> Dictionary:
	var t := 3.5 / speed
	var gy := -9.8 * 0.3
	# Vertical velocity so that the ball is at height 0.85 on arrival.
	var vy := -0.5 * gy * t
	return {"id": id, "pos": Vector3(land_x, 0.85, 3.5), "vel": Vector3(0, vy, -speed)}


func run(t) -> void:
	# A ball that would hit the runner: it changes speed and steps sideways by at least the margin.
	var b := AIBrain.new(1)
	var hit_x := AI.x + b.run_speed * (3.5 / 14.0)
	var d := b.decide(AI, [_ball(hit_x)])
	t.check(d.x != 1.0, "threat changes the speed factor")
	t.check(absf(d.y - AI.z) >= b.dodge_margin - 0.0001, "threat makes it step sideways by the margin")

	# That speed change really makes the ball miss.
	var arrive := 3.5 / 14.0
	var new_x := AI.x + b.run_speed * d.x * arrive
	t.check(absf(new_x - hit_x) >= b.dodge_margin, "chosen speed gives a miss of at least the margin")

	# A ball that clearly misses: no reaction.
	b = AIBrain.new(1)
	d = b.decide(AI, [_ball(6.0)])
	t.check(d.x == 1.0 and d.y == 0.0, "a clear miss causes no dodge")

	# A ball that arrives later than the reaction time: no reaction yet.
	b = AIBrain.new(1)
	var slow := _ball(AI.x + b.run_speed * (3.5 / 3.0), 3.0)
	d = b.decide(AI, [slow])
	t.check(d.x == 1.0 and d.y == 0.0, "a late ball causes no dodge yet")

	# A ball flying over the runner's head is ignored.
	b = AIBrain.new(1)
	var high := _ball(hit_x)
	high.pos.y = 5.0
	d = b.decide(AI, [high])
	t.check(d.x == 1.0, "a ball that passes high is ignored")

	# It plans against every ball in flight: a move that dodges one ball must not run into the other.
	b = AIBrain.new(1)
	var arrive2 := 3.5 / 14.0
	var ball_a := _ball(AI.x + b.run_speed * arrive2, 14.0, 1)
	# A second ball from the other side, aimed where speeding up would put the runner.
	var ball_b := _ball(AI.x + b.run_speed * 1.3 * arrive2, 14.0, 2)
	ball_b.pos.z = -3.5
	ball_b.vel.z = 14.0
	var two := [ball_a, ball_b]
	t.check(b._clearance(AI, 1.0, AI.z, two, 0.6) < 0.45, "walking on would be hit by a ball")
	d = b.decide(AI, two)
	t.check(b._clearance(AI, d.x, d.y, two, 0.6) > 0.45, "the chosen move stays clear of both balls")

	# A volley that covers every place the runner can be cannot be dodged: it is not unbeatable magic.
	b = AIBrain.new(1)
	var volley := []
	for i in 14:
		volley.append(_ball(-2.0 + 0.4 * i, 14.0, i + 10))
	d = b.decide(AI, volley)
	t.check(b._clearance(AI, d.x, d.y, volley, 0.6) < 0.45, "a volley that covers everything still hits")

	# Hits make it more careful, within caps.
	b = AIBrain.new(1)
	b.record_hit(Vector3(-3, 0.85, 0))
	t.check(is_equal_approx(b.dodge_margin, AIBrain.MARGIN_START + AIBrain.MARGIN_STEP), "hit raises dodge margin")
	t.check(is_equal_approx(b.reaction_time, AIBrain.REACTION_START + AIBrain.REACTION_STEP), "hit raises reaction time")
	var s0 := b.skill()
	for i in 30:
		b.record_hit(Vector3(-3, 0.85, 0))
	t.check(b.dodge_margin <= AIBrain.MARGIN_CAP and b.reaction_time <= AIBrain.REACTION_CAP, "margins stay within caps")
	t.check(b.skill() > s0 and b.skill() <= 1.0, "skill rises with hits and stays at most 1")
	t.check(AIBrain.new(1).skill() == 0.0, "a fresh brain has skill 0")

	# Dodges relax it, but never below the start values.
	b = AIBrain.new(1)
	b.record_hit(AI)
	var m := b.dodge_margin
	b.record_dodge()
	t.check(b.dodge_margin < m, "a dodge relaxes the margin")
	for i in 200:
		b.record_dodge()
	t.check(b.dodge_margin >= AIBrain.MARGIN_START and b.reaction_time >= AIBrain.REACTION_START, "relaxing stops at the start values")

	# Danger map: bin 3 covers x -4..-2.
	b = AIBrain.new(1)
	for i in 3:
		b.record_hit(Vector3(-3, 0.85, 0))
	b.record_hit(Vector3(5, 0.85, 0))
	var peak := 0
	for i in AIBrain.BIN_COUNT:
		if b.danger[i] > b.danger[peak]:
			peak = i
	t.check(peak == 3, "danger peaks where it was hit")
	b.end_round(false)
	t.check(absf(b.danger[3] - 3.0 * AIBrain.DANGER_DECAY) < 0.001, "danger decays each round")

	# It sprints through a dangerous place.
	d = b.decide(Vector3(-3, 0.85, 0), [])
	t.check(is_equal_approx(d.x, AIBrain.SPRINT_FACTOR), "sprints through a hot bin")
	d = b.decide(Vector3(8, 0.85, 0), [])
	t.check(d.x == 1.0, "normal speed elsewhere")

	# Lead bias moves toward a constant lead.
	b = AIBrain.new(1)
	for i in 10:
		b.record_shot(Vector3(0, 0, -14), Vector3(0.8, 0.85, 3.5), AI, Vector3.ZERO)
	t.check(absf(b.lead_bias - 0.8 * (1.0 - pow(1.0 - AIBrain.LEAD_RATE, 10))) < 0.01, "lead bias follows the shots")
	t.check(b.shots_seen == 10, "shots are counted")

	# New balls are learned from automatically, and passing a threat counts as a dodge.
	b = AIBrain.new(1)
	b.decide(AI, [_ball(hit_x)])
	t.check(b.shots_seen == 1, "decide records a new ball once")
	b.decide(AI, [_ball(hit_x)])
	t.check(b.shots_seen == 1, "the same ball is not recorded twice")
	b.decide(AI, [])
	t.check(b.dodges == 1, "a threat that disappears counts as dodged")

	# Same seed, same decisions.
	var a := AIBrain.new(42)
	var c := AIBrain.new(42)
	var same := true
	for i in 20:
		var ball := _ball(AI.x + 0.2 * i)
		same = same and a.decide(AI, [ball]) == c.decide(AI, [ball])
	t.check(same, "same seed gives the same decisions")

	# The sideways step stays inside the edge.
	b = AIBrain.new(1)
	for i in 10:
		b.record_hit(AI)
	var edge_ok := true
	for z in [-1.5, -1.0, 0.0, 1.0, 1.5]:
		for sign in [-1.0, 1.0]:
			var pos := Vector3(0, 0.85, z)
			var ball := {"id": 9, "pos": Vector3(0.4, 0.85, z - sign * 3.5), "vel": Vector3(0, 1.0, sign * 14.0)}
			var r := b.decide(pos, [ball])
			edge_ok = edge_ok and absf(r.y) <= AIBrain.EDGE_Z + 0.0001
	t.check(edge_ok, "target z stays inside the platform edge")
