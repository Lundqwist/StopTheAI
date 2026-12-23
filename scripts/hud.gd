class_name Hud
extends CanvasLayer
## Score, round, AI skill and cannon count, plus the round result banner.


## The player pressed Start (or Space or Enter) in the build phase.
signal start_pressed
## The player chose a kind of cannon to place.
signal kind_chosen(kind: String)

var _tool_buttons := {}

const HINT_RUN := "Mouse: look     W A S D: move     Q / E: down / up     Shift: fast     Tab: free the mouse     Esc: pause"
const HINT_BUILD := "Left click: place a cannon or drag one to move it     Right click: remove     Space: start the run"


func _ready() -> void:
	%Start.pressed.connect(func(): start_pressed.emit())
	for kind: String in Cannon.KINDS:
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(func(): kind_chosen.emit(kind))
		%Tools.add_child(button)
		_tool_buttons[kind] = button


## One button per kind of cannon: what it is, how many are placed of how many allowed, which is chosen.
## `info` maps kind -> {count, limit, unlock_level}.
func show_tools(info: Dictionary, selected: String) -> void:
	var number := 1
	for kind: String in Cannon.KINDS:
		var button: Button = _tool_buttons[kind]
		var d: Dictionary = info.get(kind, {})
		var label: String = Cannon.KINDS[kind].label
		if int(d.get("limit", 0)) > 0:
			button.text = "%d  %s %d/%d" % [number, label, d.count, d.limit]
			button.disabled = false
		else:
			button.text = "%d  %s (level %d)" % [number, label, int(d.get("unlock_level", 0)) + 1]
			button.disabled = true
		button.set_pressed_no_signal(kind == selected)
		number += 1


## The build phase: the AI waits, the player places and moves cannons, then presses Start.
func show_build(active: bool, level_text := "") -> void:
	%Start.visible = active
	%StartPanel.visible = active
	%Tools.visible = active
	%ToolsPanel.visible = active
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
	%BannerPanel.visible = true


func hide_banner() -> void:
	%Banner.visible = false
	%BannerPanel.visible = false
