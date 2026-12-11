extends "res://scripts/platforms/dimension_platform.gd"
## DimensionPlatform with pixel-art textures. Collision/dimension logic is
## unchanged; the placeholder polygon is hidden and the matching sprite is
## shown only while this platform is solid.

@export var blue_texture: Texture2D
@export var purple_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()
	_apply_texture()
	_sync_visual()


func set_active_dimension(active_dimension: DimensionPlatform.Dimension) -> void:
	super.set_active_dimension(active_dimension)
	_sync_visual()


func _apply_texture() -> void:
	if sprite == null:
		return
	sprite.texture = blue_texture if dimension_type == DimensionPlatform.Dimension.BLUE else purple_texture
	sprite.texture_filter = TEXTURE_FILTER_NEAREST


func _sync_visual() -> void:
	if visual != null:
		visual.visible = false
	if sprite != null:
		sprite.visible = is_solid()
