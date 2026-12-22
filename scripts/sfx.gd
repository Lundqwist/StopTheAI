class_name Sfx
extends RefCounted
## Plays a sound effect from assets/sounds once.

static var _cache := {}


static func play(node: Node, sound: String, volume_db := 0.0) -> void:
	if not _cache.has(sound):
		_cache[sound] = load("res://assets/sounds/%s.wav" % sound)
	var player := AudioStreamPlayer.new()
	player.stream = _cache[sound]
	player.volume_db = volume_db
	player.finished.connect(player.queue_free)
	node.get_tree().root.add_child(player)
	player.play()
