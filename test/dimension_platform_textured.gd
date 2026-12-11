extends "res://scripts/platforms/dimension_platform.gd"
## Test-only variant that draws a pixel-art texture over the placeholder polygon.
## It keeps the base DimensionPlatform collision/dimension behavior untouched.

@export var blue_texture: Texture2D
@export var purple_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()
	_update_texture()


func set_active_dimension(active_dimension: DimensionPlatform.Dimension) -> void:
	super.set_active_dimension(active_dimension)
	if sprite != null:
		sprite.visible = is_solid()


func _update_texture() -> void:
	if sprite == null:
		return
	sprite.texture = blue_texture if dimension_type == DimensionPlatform.Dimension.BLUE else purple_texture
