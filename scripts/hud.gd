class_name Hud
extends CanvasLayer
## Score, round, AI skill and cannon count, plus the round result banner.


## The player pressed Start (or Space or Enter) in the build phase.
signal start_pressed

const HINT_RUN := "Left click: place cannon     Right click: remove cannon     Esc: pause"
const HINT_BUILD := "Left click: place a cannon or drag one to move it     Right click: remove     Space: start the run"


func _ready() -> void:
	%Start.pressed.connect(func(): start_pressed.emit())


## The build phase: the AI waits, the player places and moves cannons, then presses Start.
func show_build(active: bool, level_text := "") -> void:
	%Start.visible = active
	%Hint.text = HINT_BUILD if active else HINT_RUN
	if active:
		show_banner(level_text)
	else:
		hide_banner()


func show_state(score: ScoreKeeper, skill: float, cannons: int, max_cannons: int) -> void:
	%Score.text = "Score %d" % score.score
	%Best.text = "Best %d" % score.best
	%Round.text = "Round %d / %d" % [score.round + 1, score.batch_end()]
	%Skill.value = skill * 100.0
	%Cannons.text = "Cannons %d / %d" % [cannons, max_cannons]


## "Level 2: S-bend".
func show_level(index: int, level_name: String) -> void:
	%Level.text = "Level %d: %s" % [index + 1, level_name]


func show_banner(text: String) -> void:
	%Banner.text = text
	%Banner.visible = true


func hide_banner() -> void:
	%Banner.visible = false
