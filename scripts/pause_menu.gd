class_name PauseMenu
extends CanvasLayer
## Overlay shown while the game is paused.

signal resume_requested
signal main_menu_requested
signal quit_requested


func _ready() -> void:
	%Resume.pressed.connect(func(): resume_requested.emit())
	%MainMenu.pressed.connect(func(): main_menu_requested.emit())
	%Quit.pressed.connect(func(): quit_requested.emit())


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		resume_requested.emit()
		get_viewport().set_input_as_handled()
