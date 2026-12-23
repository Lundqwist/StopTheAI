extends Node3D
## Root of the game scene. Runs the rounds: the AI crosses or is knocked off, the score changes,
## then the AI starts again. Esc pauses.

signal score_changed
## The player chose Done after a batch of rounds.
signal run_finished(score: int, rounds: int)

const MENU_SCENE := "res://scenes/menu.tscn"

## Seconds to wait after a round before the AI starts again.
var round_pause := 2.0
## Where the score is saved. Empty means do not save.
var save_path := "user://save.cfg"
## Where the highscore list is kept; empty in tests.
var highscores_path := "user://highscores.cfg"
var score: ScoreKeeper

## The level being played (0 is the first) and its track.
var level_index := 0
var track: TrackDef
## The difficulty chosen in the menu (1 to 10); it was read when the game started.
var difficulty := Difficulty.level
## The highest level reached in this run (0 is level 1); it unlocks the special cannons and never goes down.
var reached_level := 0
## Cannons earned in this run: one for every time the AI got across.
var extra_cannons := 0
## Tests (and nothing else) set this before the scene starts: no build phase, the run is on at once.
var skip_build_phase := false
## True while the player places and moves cannons before a run; the AI waits on the pad.
var building := false

## The buildings and machines round the platform.
var scenery: Scenery

var _trauma := 0.0
## The level to go to after the round in progress, or -1.
var _next_level := -1

@onready var runner: AIRunner = $AIRunner
@onready var track_view: TrackView = $TrackView
@onready var placer: CannonPlacer = $CannonPlacer
@onready var hud: Hud = $Hud
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var run_end: RunEnd = $RunEnd
@onready var cam: GameCamera = $Camera


func _ready() -> void:
	get_viewport().size_changed.connect(_frame_camera)
	Atmosphere.apply($Environment.environment, $Sun)
	scenery = Scenery.new()
	scenery.name = "Scenery"
	add_child(scenery)
	score = ScoreKeeper.new(save_path)
	score.load_saved()
	score.difficulty = difficulty
	runner.brain.set_difficulty(difficulty)
	runner.crossed.connect(_on_crossed)
	runner.knocked_off.connect(_on_knocked_off)
	placer.cannons_changed.connect(_refresh_hud)
	runner.hit_received.connect(shake.bind(0.5))
	run_end.menu_requested.connect(_go_to_menu)
	pause_menu.resume_requested.connect(toggle_pause)
	pause_menu.main_menu_requested.connect(_go_to_menu)
	pause_menu.quit_requested.connect(func(): get_tree().quit())
	hud.start_pressed.connect(start_run)
	hud.kind_chosen.connect(placer.select_kind)
	placer.kind_changed.connect(_refresh_hud)
	load_level(0)
	_enter_build()


## The build phase: the AI waits on the pad, cannons can be placed, moved and removed, Start begins the run.
func _enter_build() -> void:
	runner.reset()
	if skip_build_phase:
		start_run()
		return
	building = true
	placer.locked = false
	runner.hold = true
	cam.ui_blocked = false
	cam.enter_top()
	hud.show_build(true, "Level %d: %s" % [level_index + 1, track.level_name])


## Ends the build phase: the cannons are locked and the AI starts walking.
func start_run() -> void:
	building = false
	placer.locked = not skip_build_phase
	runner.hold = false
	hud.show_build(false)
	runner.reset()
	if not skip_build_phase:
		# Fly behind the start pad and look down the track; from here the player steers.
		var start := track.point_at(AIRunner.START_S)
		var along := track.tangent_at(AIRunner.START_S)
		cam.enter_free(start - along * 6.0 + Vector3(0.0, 5.0, 0.0), start + along * 5.0)


## How many cannons the player may place now: the start number plus one for every time the AI got across.
func max_cannons() -> int:
	return PlacementRules.MAX_CANNONS + extra_cannons


## Switches to a level: builds its track, clears the cannons, puts the AI at the start and frames the camera.
func load_level(index: int) -> void:
	level_index = clampi(index, 0, Levels.count() - 1)
	track = Levels.track(level_index)
	track_view.build(track)
	scenery.build(track, track_view.zone_bounds, level_index)
	placer.track = track
	placer.max_cannons = max_cannons()
	reached_level = maxi(reached_level, level_index)
	for kind: String in Cannon.KINDS:
		if kind != "normal":
			placer.special_limits[kind] = PlacementRules.special_limit(kind, reached_level)
	placer.clear_all()
	runner.set_track(track, level_index)
	_frame_camera()
	_refresh_hud()


func _process(delta: float) -> void:
	_trauma = maxf(_trauma - 1.5 * delta, 0.0)
	var amount := _trauma * _trauma * 0.5
	$Camera.h_offset = randf_range(-1.0, 1.0) * amount
	$Camera.v_offset = randf_range(-1.0, 1.0) * amount


## Top-down view for the build phase: the camera looks straight down, +X is right and -Z is up on the screen. It is
## centred on the track and high enough that the track and the cannon strips beside it fit in the window.
func _frame_camera() -> void:
	if track == null:
		return
	var area := track.bounds().grow_individual(0.5, PlacementRules.ZONE_FAR, 0.5, PlacementRules.ZONE_FAR)
	if track_view.zone_bounds.has_area():
		area = area.merge(track_view.zone_bounds.grow(0.5))
	var window := get_viewport().get_visible_rect().size
	var aspect := maxf(window.x, 1.0) / maxf(window.y, 1.0)
	cam.frame_top(area, aspect)


## Shakes the camera. `amount` is 0 to 1 and fades out in a moment.
func shake(amount: float) -> void:
	_trauma = minf(_trauma + amount, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if building and not get_tree().paused and event is InputEventKey and event.pressed \
			and event.keycode >= KEY_1 and event.keycode < KEY_1 + Cannon.KINDS.size():
		placer.select_kind(Cannon.KINDS.keys()[event.keycode - KEY_1])
		get_viewport().set_input_as_handled()
		return
	if building and not get_tree().paused and (event.is_action_pressed("ui_accept") \
			or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE)):
		start_run()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		toggle_pause()
		get_viewport().set_input_as_handled()


func toggle_pause() -> void:
	get_tree().paused = not get_tree().paused
	pause_menu.visible = get_tree().paused
	cam.ui_blocked = get_tree().paused or run_end.visible
	cam.apply_mouse()


func _go_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_crossed() -> void:
	score.add_ai_crossed()
	Sfx.play(self, "cross")
	runner.brain.end_round(true)
	# The player failed: one more cannon for the rest of the run, and the next level.
	extra_cannons += 1
	placer.max_cannons = max_cannons()
	_next_level = (level_index + 1) % Levels.count()
	_end_round("The AI crossed!  %d   Next: %s, and one more cannon" % [score.crossed_points(), Levels.level_name(_next_level)])


func _on_knocked_off() -> void:
	score.add_knockoff()
	Sfx.play(self, "fall")
	Effects.explosion(self, runner.global_position + Vector3(0, 0.5, 0), Color(0.6, 0.85, 1.0), 1.0)
	shake(0.8)
	runner.brain.end_round(false)
	_end_round("Knocked off!  +%d" % score.knockoff_points())


func _end_round(message: String) -> void:
	score.save()
	score_changed.emit()
	hud.show_banner(message)
	_refresh_hud()
	await get_tree().create_timer(round_pause).timeout
	for ball in get_tree().get_nodes_in_group("balls"):
		ball.queue_free()
	hud.hide_banner()
	var batch_done := score.batch_done()
	if batch_done and not await _ask_to_continue():
		return
	if _next_level >= 0:
		var next := _next_level
		_next_level = -1
		load_level(next)
		_enter_build()
	elif batch_done:
		# Ten more rounds: the cannons stay and can be moved first.
		_enter_build()
	else:
		runner.reset()
	_refresh_hud()


## Asks whether to play 10 more rounds. The game is paused while the question is open.
## Returns true to go on; false when the run is finished (the result stays on screen).
func _ask_to_continue() -> bool:
	run_end.show_question(score.score, score.round)
	get_tree().paused = true
	cam.ui_blocked = true
	cam.apply_mouse()
	var more: bool = await run_end.answered
	if more:
		run_end.visible = false
		get_tree().paused = false
		return true
	run_finished.emit(score.score, score.round)
	var final_score := score.score
	var final_rounds := score.round
	var list := Highscores.new(highscores_path)
	list.load_saved()
	var place := list.add(final_score, final_rounds, difficulty, Time.get_date_string_from_system())
	list.save()
	run_end.show_result(final_score, final_rounds, Highscores.note(place))
	return false


func _refresh_hud() -> void:
	hud.show_state(score, runner.brain.skill(), placer.count_of("normal"), placer.max_cannons)
	var info := {}
	for kind: String in Cannon.KINDS:
		info[kind] = {"count": placer.count_of(kind), "limit": placer.limit_of(kind),
			"unlock_level": PlacementRules.SPECIAL_UNLOCK_LEVEL.get(kind, 0)}
	hud.show_tools(info, placer.selected_kind)
	hud.show_level(level_index, track.level_name)
