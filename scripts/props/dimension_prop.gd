class_name DimensionProp
extends Node2D
## Pure decoration with two looks: the normal world under "BlueVisual" and
## the post-apocalyptic world under "PurpleVisual" (for example a living
## tree that becomes a dead tree, or an intact building that becomes ruins).
## Only the look of the ACTIVE dimension is ever visible. Props have no
## collision and never affect gameplay in any way.
## The prop connects ITSELF to the DimensionManager's existing
## "dimension_changed" signal, so the manager does not need to know that
## props exist -- no push loops, no manager changes.
## To reuse it for another object: replace the placeholder polygons inside
## BlueVisual and PurpleVisual with the two looks, keeping the node names.

@onready var blue_visual: Node2D = $BlueVisual
@onready var purple_visual: Node2D = $PurpleVisual

var _manager: DimensionManager


func _ready() -> void:
	# Future systems can find every prop through this group.
	add_to_group("dimension_props")
	# Find the manager (it lives outside the level, as a sibling of it).
	_manager = _find_manager()
	if _manager != null:
		# Follow every dimension change from now on. The is_connected guard
		# makes a double connection impossible.
		if not _manager.dimension_changed.is_connected(_on_dimension_changed):
			_manager.dimension_changed.connect(_on_dimension_changed)
		# Start with the look of the dimension that is active RIGHT NOW.
		_show_dimension(_manager.current_dimension)
	# No manager (previewing the scene alone)? Keep the saved BLUE look.


func _find_manager() -> DimensionManager:
	## The DimensionManager sits outside the level scene, so search the whole
	## tree for it by name. Returns null when there is none -- the prop then
	## simply keeps its default BLUE look.
	return get_tree().root.find_child("DimensionManager", true, false) as DimensionManager


func _on_dimension_changed(new_dimension: DimensionPlatform.Dimension) -> void:
	_show_dimension(new_dimension)


func _show_dimension(dim: DimensionPlatform.Dimension) -> void:
	## Show exactly one look: never both at once, never neither.
	blue_visual.visible = dim == DimensionPlatform.Dimension.BLUE
	purple_visual.visible = dim == DimensionPlatform.Dimension.PURPLE
