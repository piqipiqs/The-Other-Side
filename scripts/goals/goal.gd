class_name Goal
extends Area2D
## The finish flag of a level. When the PLAYER touches it, it emits "reached"
## exactly once -- the GameManager hears that and triggers victory. Floors
## and platforms also enter this area, but only the player counts.

## Emitted once, when the player first touches this goal.
signal reached

## True after this goal has been reached. It only fires once per level load;
## a restart creates a fresh goal, exactly like the checkpoints.
var is_reached := false


func _ready() -> void:
	# Let the GameManager (and tests) find every goal in the level.
	add_to_group("goals")
	# The player's body entering this area finishes the level.
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	# Only the player finishes the level -- not floors or platforms,
	# which this area also overlaps in the physics world.
	if not body.is_in_group("player"):
		return
	_trigger()


func _trigger() -> void:
	# Fire only once. After victory the goal stays silent until the level
	# is restarted (a fresh goal instance is created then).
	if is_reached:
		return
	is_reached = true
	SfxManager.play_sfx("finish")
	reached.emit()
