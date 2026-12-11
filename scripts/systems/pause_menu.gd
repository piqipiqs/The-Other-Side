class_name PauseMenu
extends CanvasLayer
## The pause overlay. The GameManager opens and closes it; the buttons here
## only EMIT requests -- all game-flow decisions live in GameManager.

signal resume_requested
signal restart_requested
signal main_menu_requested

@onready var resume_button: Button = %ResumeButton
@onready var restart_button: Button = %RestartButton
@onready var main_menu_button: Button = %MainMenuButton


func _ready() -> void:
	# WHEN_PAUSED: this menu (and its buttons) only run while the game is
	# paused, which is the only time it is on screen.
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	visible = false


func open() -> void:
	## Show the menu (the GameManager calls this when pausing).
	visible = true


func close() -> void:
	## Hide the menu (the GameManager calls this when resuming).
	visible = false


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_restart_pressed() -> void:
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	main_menu_requested.emit()
