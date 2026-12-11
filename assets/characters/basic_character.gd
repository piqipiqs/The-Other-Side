extends CharacterBody2D
## Basic 2D movement for a standalone character.
## Uses the project's existing actions: move_left / move_right / jump.
## Also exposes the minimal hooks the level systems expect from a player.

signal respawned

@export var move_speed := 230.0
@export var jump_velocity := -750.0
@export var gravity := 2600.0
@export var fall_limit := 400.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var _spawn_position: Vector2
var _last_respawn_frame := -1
var _facing_left := false


func _ready() -> void:
	# Let DimensionManager, spikes and goals find this character.
	add_to_group("player")
	_spawn_position = global_position


func set_checkpoint(new_position: Vector2) -> void:
	## A checkpoint calls this with a world (global) position. From now on,
	## respawn() returns here instead of the original level spawn.
	_spawn_position = new_position


func get_respawn_position() -> Vector2:
	## Current respawn point in world (global) coordinates.
	return _spawn_position


func respawn() -> void:
	## Teleport back to spawn and tell DimensionManager to reset to BLUE.
	var frame := Engine.get_physics_frames()
	if frame == _last_respawn_frame:
		return
	_last_respawn_frame = frame
	global_position = _spawn_position
	velocity = Vector2.ZERO
	SfxManager.play_sfx("death")
	respawned.emit()


func _physics_process(delta: float) -> void:
	if global_position.y > fall_limit:
		respawn()

	# Gravity only while airborne.
	if not is_on_floor():
		velocity.y += gravity * delta

	# Horizontal movement (-1 = left, +1 = right).
	var direction := Input.get_axis("move_left", "move_right")
	velocity.x = direction * move_speed
	if direction < 0.0:
		_facing_left = true
	elif direction > 0.0:
		_facing_left = false

	# Jump only when standing on a surface.
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		SfxManager.play_sfx("jump")

	_update_animation(direction)
	move_and_slide()


func _update_animation(direction: float) -> void:
	if not is_on_floor():
		_play("jump_left" if _facing_left else "jump")
	elif direction < 0.0:
		_play("walk_left")
	elif direction > 0.0:
		_play("walk")
	else:
		_play("idle_left" if _facing_left else "idle")


func _play(animation: StringName) -> void:
	if sprite != null and sprite.animation != animation:
		sprite.play(animation)
