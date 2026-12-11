class_name DimensionManager
extends Node
## Owns the world dimension and the dimension_shift input (Q).
## Dimension logic lives here, completely separate from player movement.
## It finds the player, platforms and hazards (spikes) through their groups
## when it enters the tree, and again whenever reset_dimension() runs
## (level reload / respawn).

signal dimension_changed(new_dimension: DimensionPlatform.Dimension)
signal shift_rejected()

@export var transition_time := 0.25  # Total seconds of the flash animation.
@export var flash_strength := 0.55   # Peak opacity of the flash (0..1).

var current_dimension: DimensionPlatform.Dimension = DimensionPlatform.Dimension.BLUE

var _player: CharacterBody2D
var _platforms: Array[DimensionPlatform] = []
var _hazards: Array[Spike] = []
var _flash: ColorRect
var _flash_tween: Tween
var _switching := false


func _ready() -> void:
	# Freeze while the game is paused. This is normally the default, but the
	# GameManager runs with PROCESS_MODE_ALWAYS and its children would
	# otherwise inherit that and ignore pausing.
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_player = get_tree().get_first_node_in_group("player")
	for node in get_tree().get_nodes_in_group("dimension_platforms"):
		_platforms.append(node)
	for node in get_tree().get_nodes_in_group("hazards"):
		_hazards.append(node)
	_connect_player()
	_apply_dimension(current_dimension)
	_make_flash()


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("dimension_shift"):
		request_shift()


func request_shift() -> void:
	## Swap BLUE <-> PURPLE, unless a flash is still playing or the
	## new platforms would trap the player.
	if _switching:
		return
	var target: DimensionPlatform.Dimension
	if current_dimension == DimensionPlatform.Dimension.BLUE:
		target = DimensionPlatform.Dimension.PURPLE
	else:
		target = DimensionPlatform.Dimension.BLUE

	if _would_trap_player(target):
		shift_rejected.emit()
		return

	current_dimension = target
	_apply_dimension(target)
	SfxManager.play_sfx("dimension_shift")
	dimension_changed.emit(target)
	_play_flash(target)


func reset_dimension() -> void:
	## Put the world back to BLUE and rediscover the player and platforms.
	## The GameManager calls this after (re)loading a level, and the player
	## triggers it after a respawn -- every fresh attempt starts in BLUE.
	_stop_flash()
	_player = get_tree().get_first_node_in_group("player")
	_connect_player()
	_platforms.clear()
	for node in get_tree().get_nodes_in_group("dimension_platforms"):
		_platforms.append(node)
	_hazards.clear()
	for node in get_tree().get_nodes_in_group("hazards"):
		_hazards.append(node)
	current_dimension = DimensionPlatform.Dimension.BLUE
	_apply_dimension(DimensionPlatform.Dimension.BLUE)
	dimension_changed.emit(DimensionPlatform.Dimension.BLUE)


func _connect_player() -> void:
	## Listen for respawn so the dimension resets together with the player.
	if _player == null:
		return
	if not _player.respawned.is_connected(_on_player_respawned):
		_player.respawned.connect(_on_player_respawned)


func _on_player_respawned() -> void:
	reset_dimension()


func _apply_dimension(dim: DimensionPlatform.Dimension) -> void:
	for platform in _platforms:
		platform.set_active_dimension(dim)
	# Hazards follow the dimension too, but they are NEVER part of the trap
	# check: switching onto a spike position is allowed -- the spike may
	# kill the player afterwards, but the switch itself is never rejected.
	for hazard in _hazards:
		hazard.set_active_dimension(dim)


func _would_trap_player(target: DimensionPlatform.Dimension) -> bool:
	## True if any platform that would turn solid overlaps the player.
	## The player's own collision is never touched.
	if _player == null:
		return false
	# Node itself has no world, so ask the player for its world.
	var space := _player.get_world_2d().direct_space_state
	for platform in _platforms:
		if platform.dimension_type != target:
			continue
		var query := PhysicsShapeQueryParameters2D.new()
		query.shape = platform.collision_shape.shape
		query.transform = platform.collision_shape.global_transform
		query.collision_mask = _player.collision_layer
		query.collide_with_bodies = true
		query.collide_with_areas = false
		for hit in space.intersect_shape(query, 8):
			if hit.collider == _player:
				print("TRAP ", platform.name, " player=", _player.global_position)
				return true
	return false


func _make_flash() -> void:
	## Full-screen tint that flashes on each dimension change.
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_flash = ColorRect.new()
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.modulate.a = 0.0
	layer.add_child(_flash)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)


func _play_flash(target: DimensionPlatform.Dimension) -> void:
	_flash.color = DimensionPlatform.BLUE_COLOR if target == DimensionPlatform.Dimension.BLUE else DimensionPlatform.PURPLE_COLOR
	_switching = true
	_flash_tween = create_tween()
	_flash_tween.tween_property(_flash, "modulate:a", flash_strength, transition_time * 0.3)
	_flash_tween.tween_property(_flash, "modulate:a", 0.0, transition_time * 0.7)
	_flash_tween.tween_callback(_end_flash)


func _end_flash() -> void:
	_switching = false


func _stop_flash() -> void:
	## Kill a flash that is still playing (used when the world resets).
	if _flash_tween != null and _flash_tween.is_valid():
		_flash_tween.kill()
	_switching = false
	if _flash != null:
		_flash.modulate.a = 0.0
