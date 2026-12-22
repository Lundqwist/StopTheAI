class_name PlacementRules
extends RefCounted
## Where the player may place cannons. Pure logic, no scene needed.

const MAX_CANNONS := 4
## Build zones are strips beside the platform, in front of (+Z) and behind (-Z) it.
const ZONE_Z_MIN := 2.5
const ZONE_Z_MAX := 6.0
const ZONE_X_LIMIT := 9.5
## Smallest distance between two cannons.
const MIN_SPACING := 1.2


static func in_zone(pos: Vector3) -> bool:
	var z := absf(pos.z)
	return z >= ZONE_Z_MIN and z <= ZONE_Z_MAX and absf(pos.x) <= ZONE_X_LIMIT


## `existing` holds the positions of the cannons already placed.
static func can_place(pos: Vector3, existing: Array) -> bool:
	if existing.size() >= MAX_CANNONS or not in_zone(pos):
		return false
	for other: Vector3 in existing:
		if Vector2(pos.x, pos.z).distance_to(Vector2(other.x, other.z)) < MIN_SPACING:
			return false
	return true
