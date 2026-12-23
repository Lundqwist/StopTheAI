class_name PlacementRules
extends RefCounted
## Where the player may place cannons. Pure logic, no scene needed.

## How many cannons a run starts with.
const MAX_CANNONS := 4
## Build zones are strips beside the track: this far outside its edge, up to this far.
const ZONE_NEAR := 0.5
const ZONE_FAR := 4.0
## Keep this far from both ends of the track.
const END_MARGIN := 0.5
## The first level (0 is level 1) on which a special kind of cannon is given, one of each for the rest of the run.
const SPECIAL_UNLOCK_LEVEL := {"gun": 1, "mortar": 2}
## Smallest distance between two cannons.
const MIN_SPACING := 1.2
## Cannons keep this far from a barrier.
const BARRIER_CLEAR := 0.5


## True when `pos` is in a build zone of `track` (level 1 when null): its nearest point on the track is
## ZONE_NEAR to ZONE_FAR outside the edge, not within END_MARGIN of either end and not within BARRIER_CLEAR of a barrier.
static func in_zone(pos: Vector3, track: TrackDef = null) -> bool:
	if track == null:
		track = Levels.track(0)
	var p := track.project(pos)
	var edge := track.half_width_at(p.x)
	var away := absf(p.y)
	return away >= edge + ZONE_NEAR and away <= edge + ZONE_FAR \
		and p.x >= END_MARGIN and p.x <= track.length() - END_MARGIN \
		and track.barrier_distance(Vector2(pos.x, pos.z)) >= BARRIER_CLEAR


## How many cannons of a special kind the player gets once `reached_level` is the highest level reached.
static func special_limit(kind: String, reached_level: int) -> int:
	return 1 if SPECIAL_UNLOCK_LEVEL.has(kind) and reached_level >= SPECIAL_UNLOCK_LEVEL[kind] else 0


## `existing` holds the positions of the cannons already placed.
static func can_place(pos: Vector3, existing: Array, max_cannons: int = MAX_CANNONS, track: TrackDef = null) -> bool:
	if existing.size() >= max_cannons or not in_zone(pos, track):
		return false
	for other: Vector3 in existing:
		if Vector2(pos.x, pos.z).distance_to(Vector2(other.x, other.z)) < MIN_SPACING:
			return false
	return true
