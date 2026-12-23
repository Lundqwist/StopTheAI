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
## Smallest distance between two cannons.
const MIN_SPACING := 1.2


## True when `pos` is in a build zone of `track` (level 1 when null): its nearest point on the track is
## ZONE_NEAR to ZONE_FAR outside the edge, and not within END_MARGIN of either end.
static func in_zone(pos: Vector3, track: TrackDef = null) -> bool:
	if track == null:
		track = Levels.track(0)
	var p := track.project(pos)
	var edge := track.half_width_at(p.x)
	var away := absf(p.y)
	return away >= edge + ZONE_NEAR and away <= edge + ZONE_FAR \
		and p.x >= END_MARGIN and p.x <= track.length() - END_MARGIN


## `existing` holds the positions of the cannons already placed.
static func can_place(pos: Vector3, existing: Array, max_cannons: int = MAX_CANNONS, track: TrackDef = null) -> bool:
	if existing.size() >= max_cannons or not in_zone(pos, track):
		return false
	for other: Vector3 in existing:
		if Vector2(pos.x, pos.z).distance_to(Vector2(other.x, other.z)) < MIN_SPACING:
			return false
	return true
