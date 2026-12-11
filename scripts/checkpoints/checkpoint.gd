class_name Checkpoint
extends Area2D
## A respawn flag. The most recently touched checkpoint becomes the player's
## respawn position; any previously activated one deactivates. Checkpoints
## reset automatically when the level is restarted (they die with the level).

## Emitted when this checkpoint becomes the player's respawn point.
signal activated

# Placeholder colors for the flag (no final art yet).
const INACTIVE_COLOR := Color(0.45, 0.45, 0.5)
const ACTIVE_COLOR := Color(0.3, 0.85, 0.4)

## True while this checkpoint is the player's respawn point.
var is_active := false

@onready var flag: Polygon2D = $Flag


func _ready() -> void:
	# Let tests (and future systems) find every checkpoint in the level.
	add_to_group("checkpoints")
	# The player's body entering this area triggers the checkpoint.
	body_entered.connect(_on_body_entered)
	flag.color = INACTIVE_COLOR


func _on_body_entered(body: Node2D) -> void:
	# Only the player triggers checkpoints -- not floors or platforms,
	# which this area also overlaps in the physics world.
	if not body.is_in_group("player"):
		return
	activate()


func activate() -> void:
	## Make this checkpoint the player's respawn point.
	if is_active:
		return  # Already the respawn point; touching it again changes nothing.
	is_active = true
	flag.color = ACTIVE_COLOR
	# Only one checkpoint may be the respawn point at a time.
	for other in get_tree().get_nodes_in_group("checkpoints"):
		if other != self:
			other.deactivate()
	# Tell the player to respawn here from now on. global_position is a
	# world position -- exactly the kind the player expects to receive.
	var player := get_tree().get_first_node_in_group("player")
	if player != null:
		player.set_checkpoint(global_position)
	SfxManager.play_sfx("checkpoint")
	activated.emit()


func deactivate() -> void:
	## Another checkpoint just became the respawn point.
	is_active = false
	flag.color = INACTIVE_COLOR
