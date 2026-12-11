extends CharacterBody2D
## The player. Run with A / D (or arrows), jump with Space.
## Falling into a pit or touching a spike respawns the player and emits
## "respawned" so other systems (like the DimensionManager) reset too.

## Emitted after teleporting back to the spawn point.
signal respawned

# --- Tunable values (change them in the Inspector) ---
@export var move_speed := 100.0     # Horizontal speed (pixels/second).
@export var jump_velocity := -250.0 # Jump strength (negative = upward).
@export var gravity := 700.0        # Downward pull (pixels/second squared).
@export var fall_limit := 400.0     # Falling below this world Y returns the player to spawn.

## Where the player respawns, in world (global) coordinates: the level spawn,
## or the latest checkpoint. World coordinates mean the level scene can sit
## anywhere and respawning still lands in the right spot.
var _spawn_position: Vector2

## Physics frame of the last respawn. Two spikes can kill the player in the
## same tick, so respawn() ignores extra calls within one physics frame.
var _last_respawn_frame := -1


func _ready() -> void:
	# Let the Dimension Manager find the player.
	add_to_group("player")
	# Remember the spawn as a WORLD position (checkpoints also send world
	# positions, so respawn logic never mixes the two coordinate kinds).
	_spawn_position = global_position


func set_checkpoint(new_position: Vector2) -> void:
	## A checkpoint calls this when the player touches it -- from now on the
	## player respawns at that checkpoint instead of the level spawn.
	## "new_position" must be a world (global) position.
	_spawn_position = new_position


func get_respawn_position() -> Vector2:
	## The current respawn point in world (global) coordinates.
	return _spawn_position


func respawn() -> void:
	## Teleport back to the spawn point (or the latest checkpoint) and start
	## fresh. The pit check below and the spikes both use this one function;
	## other systems listen to "respawned" (the dimension resets to BLUE).
	## Two spikes can kill the player in the same physics tick -- the frame
	## check makes sure only the first respawn counts.
	var frame := Engine.get_physics_frames()
	if frame == _last_respawn_frame:
		return  # already respawned in this physics tick
	_last_respawn_frame = frame
	global_position = _spawn_position
	velocity = Vector2.ZERO
	SfxManager.play_sfx("death")
	respawned.emit()


func _physics_process(delta: float) -> void:
	# 0. Fell into a pit? The same respawn the spikes use.
	#    The pit check uses world (global) coordinates, like the respawn.
	if global_position.y > fall_limit:
		respawn()

	# 1. Gravity: only pull down while the player is in the air.
	if not is_on_floor():
		velocity.y += gravity * delta

	# 2. Horizontal movement: Input.get_axis returns -1 (left) or 1 (right).
	var direction := Input.get_axis("move_left", "move_right")
	velocity.x = direction * move_speed

	# 3. Jumping: only allowed while standing on the ground.
	#    This check is what prevents unlimited mid-air jumps.
	if is_on_floor() and Input.is_action_just_pressed("jump"):
		velocity.y = jump_velocity
		SfxManager.play_sfx("jump")

	# 4. Move the body and slide along walls/floors/ceilings.
	move_and_slide()
