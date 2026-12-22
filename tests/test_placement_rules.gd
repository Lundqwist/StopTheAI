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
