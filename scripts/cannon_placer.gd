class_name CannonPlacer
extends Node3D
## Lets the player place cannons with the left mouse button and remove them with the right one.

signal cannons_changed
## The kind of cannon the next click places has changed.
signal kind_changed

const CANNON_SCENE := preload("res://scenes/cannon.tscn")
const CANNON_Y := 0.3
const REMOVE_RADIUS := 0.9
const GROUND := Plane(Vector3.UP, 0.0)

## While true nothing can be placed, moved or removed (the run is on).
var locked := false

## The track the cannons are placed beside, and how many may be placed.
var track: TrackDef = Levels.track(0)
## How many normal cannons may be placed, and how many of each special kind (0 while not unlocked).
var max_cannons := PlacementRules.MAX_CANNONS
var special_limits := {}
## The kind a click places.
var selected_kind := "normal"

## A cannon picked up with the mouse, and where it came from.
var _dragged: Cannon
var _drag_from := Vector3.ZERO
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D


func _ready() -> void:
	_ghost = MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.7, 0.4, 0.7)
	_ghost.mesh = mesh
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost.material_override = _ghost_mat
	_ghost.visible = false
	add_child(_ghost)


func _process(_delta: float) -> void:
	var pos = _mouse_ground()
	_ghost.visible = pos != null and not locked
	if pos == null or locked:
		return
	pos.y = CANNON_Y
	if _dragged != null:
		# The picked-up cannon follows the mouse; the ghost shows whether it may be dropped here.
		_dragged.global_position = pos
	_ghost.global_position = pos
	var ok := _can_place(pos, _dragged, _dragged.kind if _dragged != null else selected_kind)
	_ghost_mat.albedo_color = Color(0.2, 1.0, 0.3, 0.5) if ok else Color(1.0, 0.2, 0.2, 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if locked or not (event is InputEventMouseButton):
		return
	var pos = _mouse_ground()
	if event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and _dragged != null:
		var dropped := _dragged
		_dragged = null
		var target: Vector3 = pos if pos != null else _drag_from
		if not move_cannon(dropped, target):
			dropped.global_position = _drag_from
		return
	if not event.pressed or pos == null:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		var held := cannon_near(pos)
		if held != null:
			_dragged = held
			_drag_from = held.global_position
		else:
			place_at(pos)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		remove_near(pos)


## How many cannons of a kind are placed, and how many may be.
func count_of(kind: String) -> int:
	var n := 0
	for c in get_tree().get_nodes_in_group("cannons"):
		if c.kind == kind:
			n += 1
	return n


func limit_of(kind: String) -> int:
	return max_cannons if kind == "normal" else int(special_limits.get(kind, 0))


## Chooses what a click places. Returns false for a kind that is not available (yet).
func select_kind(kind: String) -> bool:
	if not Cannon.KINDS.has(kind) or limit_of(kind) <= 0:
		return false
	selected_kind = kind
	kind_changed.emit()
	return true


## The rules for a spot: the kind's own limit (not counting `ignore`, a cannon being moved), and the zone,
## spacing and track rules that all kinds share.
func _can_place(pos: Vector3, ignore: Node3D, kind: String) -> bool:
	var others := 0
	for c in get_tree().get_nodes_in_group("cannons"):
		if c != ignore and c.kind == kind:
			others += 1
	return others < limit_of(kind) and PlacementRules.can_place(pos, positions(ignore), 1000, track)


## The positions of the cannons placed, leaving out `ignore`.
func positions(ignore: Node3D = null) -> Array:
	var list := []
	for c in get_tree().get_nodes_in_group("cannons"):
		if c != ignore:
			list.append(c.global_position)
	return list


## The cannon closest to `pos` if one is within reach, else null.
func cannon_near(pos: Vector3) -> Cannon:
	var best: Cannon = null
	var best_dist := REMOVE_RADIUS
	for c in get_tree().get_nodes_in_group("cannons"):
		var d := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
		if d <= best_dist:
			best = c
			best_dist = d
	return best


## Moves a placed cannon to `pos` if the rules allow it there (counting the others, not itself).
func move_cannon(cannon: Cannon, pos: Vector3) -> bool:
	pos.y = CANNON_Y
	if locked or not _can_place(pos, cannon, cannon.kind):
		return false
	cannon.global_position = pos
	Sfx.play(self, "place")
	cannons_changed.emit()
	return true


## Places a cannon of `kind` (the selected one when empty) if the rules allow it. Returns the cannon, or null.
func place_at(pos: Vector3, kind := "") -> Cannon:
	pos.y = CANNON_Y
	if kind.is_empty():
		kind = selected_kind
	if locked or not _can_place(pos, null, kind):
		return null
	var cannon: Cannon = CANNON_SCENE.instantiate()
	cannon.kind = kind
	get_parent().add_child(cannon)
	cannon.global_position = pos
	Sfx.play(self, "place")
	cannons_changed.emit()
	return cannon


## Removes every cannon, for a new level.
func clear_all() -> void:
	_dragged = null
	if limit_of(selected_kind) <= 0:
		selected_kind = "normal"
	for c in get_tree().get_nodes_in_group("cannons"):
		c.remove_from_group("cannons")
		c.queue_free()
	cannons_changed.emit()


## Removes the cannon closest to `pos` if one is within reach. Returns true if one was removed.
func remove_near(pos: Vector3) -> bool:
	var best := cannon_near(pos)
	if locked or best == null:
		return false
	best.remove_from_group("cannons")
	best.queue_free()
	Sfx.play(self, "place", -6.0)
	cannons_changed.emit()
	return true


func _mouse_ground():
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d()
	if camera == null:
		return null
	var mouse := viewport.get_mouse_position()
	return GROUND.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
