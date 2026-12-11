class_name VictoryScreen
extends CanvasLayer
## The victory overlay. The GameManager opens and closes it; the Continue
## button here only EMITS a request -- all game-flow decisions live in
## GameManager, exactly like the pause menu.

signal continue_requested

@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	# WHEN_PAUSED: this screen (and its button) only runs while the game is
	# paused, which is the only time it is on screen. Victory pauses the
	# game, so the button stays clickable while gameplay is frozen.
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	continue_button.pressed.connect(_on_continue_pressed)
	visible = false


func open() -> void:
	## Show the screen (the GameManager calls this when victory triggers).
	visible = true


func close() -> void:
	## Hide the screen (the GameManager calls this on Continue).
	visible = false


func _on_continue_pressed() -> void:
	continue_requested.emit()
