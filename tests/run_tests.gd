extends SceneTree
## Runs every tests/test_*.gd. Each test script defines run(t) and calls t.check(cond, msg).
## Usage: godot --headless --path . --script res://tests/run_tests.gd

var failures := 0
var checks := 0


func check(cond: bool, msg: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	# Tests must not read or write the player's own settings.
	Difficulty.path = ""
	var dir := DirAccess.open("res://tests")
	var files: Array[String] = []
	for f in dir.get_files():
		if f.begins_with("test_") and f.ends_with(".gd"):
			files.append(f)
	files.sort()
	for f in files:
		print("Running ", f)
		var script: GDScript = load("res://tests/" + f)
		await script.new().run(self)
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
