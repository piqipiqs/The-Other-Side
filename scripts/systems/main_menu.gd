class_name MainMenu
extends CanvasLayer
## Title screen for THE OTHER SIDE.
## The menu only EMITS requests; GameManager decides which level to load.

signal start_requested
signal continue_requested
signal quit_requested

@onready var start_button: Button = %StartButton
@onready var continue_button: Button = %ContinueButton
@onready var quit_button: Button = %QuitButton


func _ready() -> void:
	# The game starts paused while this menu is up, so the buttons must still
	# receive input.
	process_mode = Node.PROCESS_MODE_ALWAYS
	start_button.pressed.connect(_on_start_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	visible = false


func open() -> void:
	visible = true


func close() -> void:
	visible = false


func _on_start_pressed() -> void:
	start_requested.emit()


func _on_continue_pressed() -> void:
	continue_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()
