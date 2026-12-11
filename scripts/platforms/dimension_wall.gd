extends DimensionPlatform
## A dimension wall: solid and filled in its own dimension, and a dashed
## outline with no collision in the other dimension.
##
## The wall is a DimensionPlatform, so the existing DimensionManager finds it
## through the "dimension_platforms" group and calls set_active_dimension().
## The solid fill is the inherited Visual polygon; the dashed outline is drawn
## by this script only while the wall is inactive.

const SOLID_BLUE := Color(0.2, 0.3, 0.45, 1.0)
const SOLID_PURPLE := Color(0.3, 0.2, 0.4, 1.0)
const OUTLINE_BLUE := Color(0.55, 0.8, 1.0, 0.95)
const OUTLINE_PURPLE := Color(0.8, 0.6, 1.0, 0.95)

## Wall size in pixels. The collision shape and both visuals use this size.
@export var wall_size := Vector2(10, 80)
@export var dash_length := 4.0
@export var dash_gap := 3.0
@export var outline_width := 1.0

var _active := true


func _ready() -> void:
	# Build the collision shape and the solid fill from the same size, so the
	# outline always matches the real collision rectangle exactly.
	var shape := RectangleShape2D.new()
	shape.size = wall_size
	collision_shape.shape = shape
	var half := wall_size * 0.5
	visual.polygon = PackedVector2Array([
		Vector2(-half.x, -half.y),
		Vector2(half.x, -half.y),
		Vector2(half.x, half.y),
		Vector2(-half.x, half.y),
	])
	# Let DimensionPlatform register the wall and apply the starting BLUE state.
	super._ready()
	# Keep the wall visually distinct from the 32x8 platforms.
	visual.color = SOLID_BLUE if dimension_type == DimensionPlatform.Dimension.BLUE else SOLID_PURPLE


func set_active_dimension(active_dimension: DimensionPlatform.Dimension) -> void:
	# Reuse the existing collision/visibility toggle, then redraw the outline.
	super.set_active_dimension(active_dimension)
	_active = is_solid()
	queue_redraw()


func is_outline_visible() -> bool:
	## True while the wall is inactive and drawn as a dashed outline.
	return not _active


func _draw() -> void:
	if _active:
		return
	var color := OUTLINE_BLUE if dimension_type == DimensionPlatform.Dimension.BLUE else OUTLINE_PURPLE
	var half := wall_size * 0.5
	var top_left := Vector2(-half.x, -half.y)
	var top_right := Vector2(half.x, -half.y)
	var bottom_right := Vector2(half.x, half.y)
	var bottom_left := Vector2(-half.x, half.y)
	_draw_dashed(top_left, top_right, color)
	_draw_dashed(top_right, bottom_right, color)
	_draw_dashed(bottom_right, bottom_left, color)
	_draw_dashed(bottom_left, top_left, color)


func _draw_dashed(from: Vector2, to: Vector2, color: Color) -> void:
	var length := from.distance_to(to)
	if length <= 0.0 or dash_length <= 0.0:
		return
	var direction := (to - from) / length
	var step := dash_length + maxf(dash_gap, 0.0)
	var offset := 0.0
	while offset < length:
		var dash_end := minf(offset + dash_length, length)
		draw_line(from + direction * offset, from + direction * dash_end, color, outline_width)
		offset += step
