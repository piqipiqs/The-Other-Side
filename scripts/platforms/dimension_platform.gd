class_name DimensionPlatform
extends StaticBody2D
## A platform that is only solid in one dimension of the world.
## BLUE platforms are solid in the BLUE dimension, PURPLE platforms in PURPLE.
## The Dimension Manager discovers platforms via the "dimension_platforms" group
## and calls set_active_dimension() on them.

## The two dimensions of the world.
enum Dimension { BLUE, PURPLE }

## Which dimension this platform belongs to (pick in the Inspector).
@export var dimension_type: Dimension = Dimension.BLUE

# Placeholder colors, one per dimension, so both types reuse this single scene.
const BLUE_COLOR := Color(0.3, 0.55, 0.95)
const PURPLE_COLOR := Color(0.65, 0.35, 0.9)

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var visual: Polygon2D = $Visual


func _ready() -> void:
	# Let the Dimension Manager find every platform in the level.
	add_to_group("dimension_platforms")
	# Tint the placeholder to match this platform's dimension.
	match dimension_type:
		Dimension.BLUE:
			visual.color = BLUE_COLOR
		Dimension.PURPLE:
			visual.color = PURPLE_COLOR
	# Start in the BLUE dimension until the Dimension Manager takes over.
	set_active_dimension(Dimension.BLUE)


func set_active_dimension(active_dimension: Dimension) -> void:
	## The Dimension Manager calls this whenever the world switches dimensions.
	## The platform is solid and visible only when its own dimension is active.
	var is_active := dimension_type == active_dimension
	collision_shape.disabled = not is_active  # Collision state...
	visual.visible = is_active                # ...and visual state stay in sync.


func is_solid() -> bool:
	## True while this platform is solid.
	return not collision_shape.disabled
