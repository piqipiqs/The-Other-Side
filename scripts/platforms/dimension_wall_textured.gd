extends "res://scripts/platforms/dimension_wall.gd"
## DimensionWall with pixel-art textures. The collision rectangle still comes
## from wall_size; the sprite is stretched to match it. The dashed outline for
## the inactive dimension is inherited from DimensionWall.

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
	var tex_size := sprite.texture.get_size()
	if tex_size.x > 0.0 and tex_size.y > 0.0:
		sprite.scale = Vector2(wall_size.x / tex_size.x, wall_size.y / tex_size.y)


func _sync_visual() -> void:
	if visual != null:
		visual.visible = false
	if sprite != null:
		sprite.visible = is_solid()
