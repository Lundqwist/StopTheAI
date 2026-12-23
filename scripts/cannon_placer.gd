class_name CannonPlacer
extends Node3D
## Lets the player place cannons with the left mouse button and remove them with the right one.

signal cannons_changed

const CANNON_SCENE := preload("res://scenes/cannon.tscn")
const CANNON_Y := 0.6
const REMOVE_RADIUS := 0.9
const GROUND := Plane(Vector3.UP, 0.0)

## The track the cannons are placed beside, and how many may be placed.
var track: TrackDef = Levels.track(0)
var max_cannons := PlacementRules.MAX_CANNONS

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
	_ghost.visible = pos != null
	if pos == null:
		return
	pos.y = CANNON_Y
	_ghost.global_position = pos
	var ok := PlacementRules.can_place(pos, positions(), max_cannons, track)
	_ghost_mat.albedo_color = Color(0.2, 1.0, 0.3, 0.5) if ok else Color(1.0, 0.2, 0.2, 0.5)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	var pos = _mouse_ground()
	if pos == null:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		place_at(pos)
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		remove_near(pos)


func positions() -> Array:
	var list := []
	for c in get_tree().get_nodes_in_group("cannons"):
		list.append(c.global_position)
	return list


## Places a cannon if the rules allow it. Returns the cannon, or null.
func place_at(pos: Vector3) -> Cannon:
	pos.y = CANNON_Y
	if not PlacementRules.can_place(pos, positions(), max_cannons, track):
		return null
	var cannon: Cannon = CANNON_SCENE.instantiate()
	get_parent().add_child(cannon)
	cannon.global_position = pos
	Sfx.play(self, "place")
	cannons_changed.emit()
	return cannon


## Removes every cannon, for a new level.
func clear_all() -> void:
	for c in get_tree().get_nodes_in_group("cannons"):
		c.remove_from_group("cannons")
		c.queue_free()
	cannons_changed.emit()


## Removes the cannon closest to `pos` if one is within reach. Returns true if one was removed.
func remove_near(pos: Vector3) -> bool:
	var best: Node3D = null
	var best_dist := REMOVE_RADIUS
	for c in get_tree().get_nodes_in_group("cannons"):
		var d := Vector2(c.global_position.x - pos.x, c.global_position.z - pos.z).length()
		if d <= best_dist:
			best = c
			best_dist = d
	if best == null:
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
