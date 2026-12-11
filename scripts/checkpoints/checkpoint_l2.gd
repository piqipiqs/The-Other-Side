extends Checkpoint
## Level 2 checkpoint: keeps the base Checkpoint behavior but draws the
## provided active/inactive pixel-art textures instead of the placeholder flag.

@export var inactive_texture: Texture2D
@export var active_texture: Texture2D

@onready var sprite: Sprite2D = $Sprite2D


func _ready() -> void:
	super._ready()
	_sync_texture()


func activate() -> void:
	super.activate()
	_sync_texture()


func deactivate() -> void:
	super.deactivate()
	_sync_texture()


func _sync_texture() -> void:
	if sprite == null:
		return
	sprite.texture = active_texture if is_active else inactive_texture
	sprite.texture_filter = TEXTURE_FILTER_NEAREST
