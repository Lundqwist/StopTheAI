extends RefCounted
## Where cannons may be placed.


func run(t) -> void:
	t.check(PlacementRules.can_place(Vector3(0, 0.6, 4), []), "near zone is allowed")
	t.check(PlacementRules.can_place(Vector3(0, 0.6, -4), []), "far zone is allowed")
	t.check(not PlacementRules.can_place(Vector3(0, 0.6, 0), []), "not on the platform")
	t.check(not PlacementRules.can_place(Vector3(0, 0.6, 2.0), []), "not on the platform edge")
	t.check(not PlacementRules.can_place(Vector3(0, 0.6, 7), []), "not beyond the zone")
	t.check(not PlacementRules.can_place(Vector3(10.5, 0.6, 4), []), "not beyond the platform ends")
	t.check(not PlacementRules.can_place(Vector3(0.5, 0.6, 4), [Vector3(0, 0.6, 4)]), "not on top of another cannon")
	t.check(PlacementRules.can_place(Vector3(2, 0.6, 4), [Vector3(0, 0.6, 4)]), "enough spacing is allowed")
	var four := [Vector3(-6, 0.6, 4), Vector3(-2, 0.6, 4), Vector3(2, 0.6, 4), Vector3(6, 0.6, 4)]
	t.check(not PlacementRules.can_place(Vector3(0, 0.6, -4), four), "limit of %d cannons" % PlacementRules.MAX_CANNONS)

	# More cannons than the start number when the limit is raised.
	var five := four + [Vector3(0, 0.6, -4)]
	t.check(not PlacementRules.can_place(Vector3(4, 0.6, -4), five), "a fifth cannon is refused with the start limit")
	t.check(PlacementRules.can_place(Vector3(4, 0.6, -4), five, 6), "a fifth cannon is allowed when the limit is higher")

	# Zones follow the track on the curved levels.
	for level in [1, 2, 3]:
		var track := Levels.track(level)
		var name := Levels.level_name(level)
		var s := track.length() * 0.5
		var edge := track.half_width_at(s)
		var beside := track.point_at(s) + track.normal_at(s) * (edge + 1.5)
		var beside_other := track.point_at(s) - track.normal_at(s) * (edge + 1.5)
		t.check(PlacementRules.can_place(beside, [], 4, track), "%s: beside the track on one side is allowed" % name)
		t.check(PlacementRules.can_place(beside_other, [], 4, track), "%s: beside the track on the other side is allowed" % name)
		t.check(not PlacementRules.can_place(track.point_at(s), [], 4, track), "%s: not on the track" % name)
		t.check(not PlacementRules.can_place(track.point_at(s) + track.normal_at(s) * (edge + 7.0), [], 4, track),
			"%s: not far from the track" % name)
		t.check(not PlacementRules.can_place(track.point_at(0.2) + track.normal_at(0.2) * (edge + 1.5), [], 4, track),
			"%s: not at the very start" % name)
