extends RefCounted
## Track data: the centre line of each level, tested without any scene.


func run(t) -> void:
	var straight := Levels.track(0)
	t.check(absf(straight.length() - 20.0) < 0.001, "level 1 is 20 m long")
	t.check(straight.point_at(0.0).is_equal_approx(Vector3(-10, 0, 0)), "level 1 starts at x -10")
	t.check(straight.point_at(20.0).is_equal_approx(Vector3(10, 0, 0)), "level 1 ends at x 10")
	t.check(straight.normal_at(5.0).is_equal_approx(Vector3(0, 0, 1)), "the normal is +Z on a track along +X")
	t.check(absf(straight.half_width_at(7.0) - 2.0) < 0.001, "level 1 is 4 m wide")
	var pr := straight.project(Vector3(-4, 0.85, 1.5))
	t.check(absf(pr.x - 6.0) < 0.001 and absf(pr.y - 1.5) < 0.001, "project gives progress and offset on level 1")
	var lp := straight.local_point(Vector3(-4, 0.85, 1.5), 6.0)
	t.check(lp.is_equal_approx(Vector3(6.0, 0.85, 1.5)), "local_point on level 1 is progress, height, offset")

	t.check(Levels.count() == 10, "there are 10 levels")
	for i in Levels.count():
		_check_level(t, i)

	# Going along a level and projecting back gives the same progress with no offset.
	for i in Levels.count():
		var track := Levels.track(i)
		var worst := 0.0
		for k in 41:
			var s := track.length() * k / 40.0
			var back := track.project(track.point_at(s))
			worst = maxf(worst, maxf(absf(back.x - s), absf(back.y)))
		t.check(worst < 0.05, "%s: projecting a point on the line gives its progress back" % Levels.level_name(i))

	# The frame round trip: a world point at progress s, turned into the local frame and checked
	# against the offset projection says.
	var sbend := Levels.track(1)
	var s := 9.0
	var world := sbend.point_at(s) + sbend.normal_at(s) * 0.8 + Vector3(0, 0.85, 0)
	var local := sbend.local_point(world, s)
	t.check(absf(local.z - 0.8) < 0.001 and absf(local.x - s) < 0.001 and absf(local.y - 0.85) < 0.001,
		"local_point puts a point beside the line at its offset")
	var dir := sbend.local_dir(sbend.tangent_at(s) * 3.0 + Vector3(0, 1, 0), s)
	t.check(dir.is_equal_approx(Vector3(3, 1, 0)), "local_dir turns the walking direction into +x")

	# The S-bend really bends, and the first and last point stay where they were defined.
	t.check(sbend.length() > 22.0, "the S-bend is longer than the straight line between its ends")
	t.check(sbend.point_at(0.0).is_equal_approx(Vector3(-11, 0, 0)), "the S-bend starts where defined")
	t.check(sbend.bounds().size.y > 7.0, "the S-bend is wide sideways")


func _check_level(t, i: int) -> void:
	var track := Levels.track(i)
	var label := Levels.level_name(i)
	t.check(is_finite(track.length()) and track.length() > 5.0, "%s: has a sensible length" % label)
	var ok_widths := true
	var ok_spacing := true
	for k in track.point_count():
		if not track.sample_half_width(k) > 0.0:
			ok_widths = false
		if k > 0 and track.sample(k).distance_to(track.sample(k - 1)) > TrackDef.STEP + 0.001:
			ok_spacing = false
	t.check(ok_widths, "%s: every half width is above 0" % label)
	t.check(ok_spacing, "%s: points are at most 0.5 m apart" % label)

	# The track never runs into itself: points more than 6 m apart along the track stay clear of each other.
	var closest := INF
	var wanted := INF
	for a in range(0, track.point_count(), 2):
		for b in range(a + 1, track.point_count(), 2):
			if (b - a) * TrackDef.STEP <= 6.0:
				continue
			var gap := track.sample(a).distance_to(track.sample(b))
			var need := track.sample_half_width(a) + track.sample_half_width(b) + 1.0
			if gap - need < closest - wanted:
				closest = gap
				wanted = need
	t.check(closest >= wanted, "%s: the track keeps its distance from itself" % label)
