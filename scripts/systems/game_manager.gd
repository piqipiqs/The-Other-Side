class_name GameManager
extends Node2D
## Game flow for THE OTHER SIDE: title menu, level progression, pausing and
## restarting. Movement lives in player.gd and dimension logic lives in
## DimensionManager -- this script only decides WHEN levels load or freeze.

## Level 01, started by the menu's Start button.
@export var level_scene: PackedScene
## Level 02, started by Continue (from the menu or after Level 01 victory).
@export var next_level_scene: PackedScene

## Emitted the moment victory triggers (the player reached the goal).
signal victory_triggered

var _level: Node
var _current_level_scene: PackedScene
var _current_level_index := -1  # 0 = Level 01, 1 = Level 02
var _paused := false
var _victory_active := false
var _menu_active := false

@onready var dimension_manager: DimensionManager = $DimensionManager
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var victory_screen: VictoryScreen = $VictoryScreen
@onready var main_menu: MainMenu = $MainMenu


func _ready() -> void:
	# ALWAYS so Escape (pause), R (restart) and the menus keep working while
	# the gameplay tree is frozen.
	process_mode = Node.PROCESS_MODE_ALWAYS
	pause_menu.resume_requested.connect(set_paused.bind(false))
	pause_menu.restart_requested.connect(restart_level)
	pause_menu.main_menu_requested.connect(show_main_menu)
	victory_screen.continue_requested.connect(continue_after_victory)
	main_menu.start_requested.connect(start_game)
	main_menu.continue_requested.connect(continue_from_menu)
	main_menu.quit_requested.connect(quit_game)
	show_main_menu()


func _physics_process(_delta: float) -> void:
	# Menus own the input while they are visible.
	if _menu_active or _victory_active:
		return
	if Input.is_action_just_pressed("pause"):
		set_paused(not _paused)
	elif Input.is_action_just_pressed("restart"):
		restart_level()


func show_main_menu() -> void:
	## Return to the title screen. No level runs behind it.
	_victory_active = false
	_paused = false
	_menu_active = true
	victory_screen.close()
	pause_menu.close()
	get_tree().paused = true
	_clear_level()
	main_menu.open()


func start_game() -> void:
	## Start a new run from Level 01.
	_enter_level(level_scene, 0)


func continue_from_menu() -> void:
	## Continue from the title screen at Level 02.
	_enter_level(next_level_scene, 1)


func quit_game() -> void:
	## Quit button on the title screen: close the application.
	get_tree().quit()


func continue_after_victory() -> void:
	## The Victory Screen's Continue button: advance to the next level.
	## After Level 02, go back to the title screen.
	if not _victory_active:
		return
	_victory_active = false
	victory_screen.close()
	get_tree().paused = false

	if _current_level_index == 0 and next_level_scene != null:
		_load_level(next_level_scene, 1)
	else:
		show_main_menu()


func set_paused(paused: bool) -> void:
	## Pause or resume the whole game. Ignored while a menu owns the state.
	if _menu_active or _victory_active:
		return
	_paused = paused
	get_tree().paused = paused
	if paused:
		pause_menu.open()
	else:
		pause_menu.close()


func trigger_victory() -> void:
	## A goal calls this (through its "reached" signal) when the player finishes.
	if _victory_active or _menu_active:
		return
	_victory_active = true
	_paused = false
	get_tree().paused = true
	pause_menu.close()
	victory_screen.open()
	victory_triggered.emit()


func restart_level() -> void:
	## Reload the current level from scratch. Managers and menus survive.
	if _menu_active or _victory_active:
		return
	set_paused(false)
	_load_level(_current_level_scene, _current_level_index)


func _enter_level(scene: PackedScene, index: int) -> void:
	## Leave the title screen and load one of the two levels.
	if scene == null:
		push_error("GameManager: level scene is not assigned.")
		return
	_menu_active = false
	_victory_active = false
	_paused = false
	main_menu.close()
	victory_screen.close()
	pause_menu.close()
	get_tree().paused = false
	_load_level(scene, index)


func _load_level(scene: PackedScene, index: int) -> void:
	## Instantiate a level and hand it to the DimensionManager.
	if scene == null:
		push_error("GameManager: no level scene to load.")
		return
	_clear_level()
	_current_level_scene = scene
	_current_level_index = index
	_level = scene.instantiate()
	# The whole level (player included) must freeze while the game is paused.
	# PAUSABLE would normally be the default, but this script's node is
	# ALWAYS, and children INHERIT their parent's process mode.
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_level)
	# Every goal in the fresh level reports to this manager when reached.
	for goal in get_tree().get_nodes_in_group("goals"):
		goal.reached.connect(trigger_victory)
	# The new player and platforms registered in their groups during
	# add_child(); start every level in BLUE.
	dimension_manager.reset_dimension()
	# Make sure the persistent BGM is audible after the level change.
	for bgm in get_tree().get_nodes_in_group("level_bgm"):
		if bgm is AudioStreamPlayer and not bgm.playing:
			bgm.play()


func _clear_level() -> void:
	if _level == null:
		return
	remove_child(_level)
	_level.queue_free()
	_level = null
