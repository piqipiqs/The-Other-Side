extends Spike
## Level 2 spike: keeps the base Spike collision/dimension behavior but draws
## the provided pixel-art texture for ALWAYS / BLUE_ONLY / PURPLE_ONLY hazards.

@export var always_texture: Texture2D
@export var blue_texture: Texture2D
@export var purple_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()
	_sync_texture()
	_sync_sprite()


func set_active_dimension(active_dimension: DimensionPlatform.Dimension) -> void:
	super.set_active_dimension(active_dimension)
	_sync_texture()
	_sync_sprite()


func _sync_texture() -> void:
	if sprite == null:
		return
	match kind:
		Spike.Kind.ALWAYS:
			sprite.texture = always_texture
		Spike.Kind.BLUE_ONLY:
			sprite.texture = blue_texture
		Spike.Kind.PURPLE_ONLY:
			sprite.texture = purple_texture
	sprite.texture_filter = TEXTURE_FILTER_NEAREST


func _sync_sprite() -> void:
	if sprite != null:
		sprite.visible = is_active()
