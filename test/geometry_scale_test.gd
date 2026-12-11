extends Node
## Lightweight, non-quitting probe for the 2x geometry experiment.
## Geometry sizes are already doubled in geometry_scale_test.tscn.

const FACTOR := 2.0


func _ready() -> void:
	await get_tree().physics_frame
	var main := get_parent().get_node_or_null("Main") as GameManager
	var level: Node2D = null
	if main != null:
		level = main.get("_level") as Node2D

	print("=== GEOMETRY SCALE PROBE ===")
	print("factor: %sx" % str(FACTOR))

	if level != null:
		var g1 := level.get_node_or_null("G1") as StaticBody2D
		if g1 != null:
			print("G1 scale: %s" % str(g1.scale))
			var shape := g1.get_node_or_null("CollisionShape2D") as CollisionShape2D
			if shape != null and shape.shape is RectangleShape2D:
				print("G1 shape: %s" % str((shape.shape as RectangleShape2D).size))
		var p1 := level.get_node_or_null("P1") as Node2D
		if p1 != null:
			print("P1 scale: %s" % str(p1.scale))
		var s1 := level.get_node_or_null("S1") as Node2D
		if s1 != null:
			print("S1 scale: %s" % str(s1.scale))

	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	if player != null:
		var shape := player.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if shape != null and shape.shape is RectangleShape2D:
			print("player collision: %s" % str((shape.shape as RectangleShape2D).size))
		var camera := player.get_node_or_null("Camera2D") as Camera2D
		if camera != null:
			print("camera zoom: %s" % str(camera.zoom))

	print("=== END PROBE (level keeps running) ===")
