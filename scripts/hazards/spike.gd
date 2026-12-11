class_name Spike
extends Area2D
## A hazard that kills the player instantly on touch (no health system).
## Spikes belong to a dimension: PURPLE_ONLY spikes exist only while the
## world is PURPLE, BLUE_ONLY only while it is BLUE, and ALWAYS spikes
## exist in both. The DimensionManager discovers spikes via the "hazards"
## group and calls set_active_dimension() on them, exactly like platforms.
## Spikes are NEVER part of the trap check: switching onto a spike position
## is allowed (the spike then simply kills the player).

## The three kinds of hazard (pick in the Inspector).
enum Kind { PURPLE_ONLY, BLUE_ONLY, ALWAYS }

## Which dimension(s) this spike exists in.
@export var kind: Kind = Kind.PURPLE_ONLY

# Placeholder colors, one per kind, so one scene serves all kinds.
const PURPLE_COLOR := Color(0.65, 0.35, 0.9)
const BLUE_COLOR := Color(0.3, 0.55, 0.95)
const ALWAYS_COLOR := Color(0.9, 0.3, 0.3)

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Polygon2D = $Visual


func _ready() -> void:
	# Let the Dimension Manager find every hazard in the level.
	add_to_group("hazards")
	# Tint the placeholder to match this spike's kind.
	match kind:
		Kind.PURPLE_ONLY:
			visual.color = PURPLE_COLOR
		Kind.BLUE_ONLY:
			visual.color = BLUE_COLOR
		Kind.ALWAYS:
			visual.color = ALWAYS_COLOR
	# Start inactive in BLUE until the Dimension Manager takes over.
	set_active_dimension(DimensionPlatform.Dimension.BLUE)


func _physics_process(_delta: float) -> void:
	## Poll for the player every physics tick. Polling (instead of the
	## body_entered signal) means the spike also kills a player who is
	## ALREADY inside the area when the spike turns active (dimension
	## switch onto a spike position). This node lives inside the level, so
	## the polling freezes automatically while the game is paused.
	if not is_active():
		return
	for body in get_overlapping_bodies():
		if body.is_in_group("player"):
			body.respawn()


func set_active_dimension(active_dimension: DimensionPlatform.Dimension) -> void:
	## The Dimension Manager calls this whenever the world switches
	## dimensions. The spike exists (visible + deadly) only in its own
	## dimension(s). Visual state and collision state stay in sync.
	var is_on := kind == Kind.ALWAYS or _matches(active_dimension)
	collision_shape.disabled = not is_on  # Collision state...
	visual.visible = is_on                # ...and visual state stay in sync.


func is_active() -> bool:
	## True while this spike is visible and deadly.
	return not collision_shape.disabled


func _matches(active_dimension: DimensionPlatform.Dimension) -> bool:
	# True when the active dimension is the one this spike lives in.
	if kind == Kind.PURPLE_ONLY:
		return active_dimension == DimensionPlatform.Dimension.PURPLE
	return active_dimension == DimensionPlatform.Dimension.BLUE
