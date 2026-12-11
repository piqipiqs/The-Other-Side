extends Node
## Focused physics probe for the scaled Level 02.
## Checks: ground jump height, platform landing, triple-spike clearance,
## and that TowerBlock_Purple cannot be jumped over while PURPLE is solid.

var player: CharacterBody2D
var manager: Node
var level: Node2D
var failures := 0


func _ready() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var game := get_parent()
	player = get_tree().get_first_node_in_group("player") as CharacterBody2D
	manager = game.get_node_or_null("DimensionManager")
	level = game.get("_level") as Node2D

	if player == null or manager == null or level == null:
		print("FAIL: missing player/manager/level")
		get_tree().quit(1)
		return

	print("=== PHYSICS PROBE ===")
	print("player physics: speed=%s jump=%s gravity=%s" % [player.move_speed, player.jump_velocity, player.gravity])

	await _probe_ground_jump()
	await _probe_platform_landing()
	await _probe_triple_spike()
	await _probe_tower_wall()

	if failures == 0:
		print("PROBE PASS")
	else:
		print("PROBE FAIL: %d" % failures)
	get_tree().quit(1 if failures > 0 else 0)


func wait_ticks(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame


func place(x: float, y: float) -> void:
	player.position = Vector2(x, y)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	for _i in 30:
		if player.is_on_floor():
			break
		await get_tree().physics_frame


func jump_track(move_action: String, max_ticks: int) -> Dictionary:
	var start := player.position
	var min_y := start.y
	Input.action_press("jump")
	await wait_ticks(2)
	Input.action_release("jump")
	if move_action != "":
		Input.action_press(move_action)
	var left_ground := false
	var ticks := 0
	for _i in max_ticks:
		await get_tree().physics_frame
		ticks += 1
		min_y = min(min_y, player.position.y)
		if not left_ground and not player.is_on_floor():
			left_ground = true
		elif left_ground and player.is_on_floor():
			break
	if move_action != "":
		Input.action_release(move_action)
	return {
		"start": start,
		"min_y": min_y,
		"height": start.y - min_y,
		"end": player.position,
		"ticks": ticks,
	}


func report(label: String, ok: bool, detail: String) -> void:
	print("%s: %s | %s" % ["PASS" if ok else "FAIL", label, detail])
	if not ok:
		failures += 1


func _probe_ground_jump() -> void:
	await place(200.0, -9.0)
	var r := await jump_track("", 140)
	report("ground jump height", r.height >= 105.0, "height=%.1f end=%s" % [r.height, str(r.end)])


func _probe_platform_landing() -> void:
	await place(420.0, -9.0)
	var r := await jump_track("move_right", 180)
	var landed: Vector2 = r.end
	var ok: bool = player.is_on_floor() and abs(landed.y - (-75.0)) < 2.0 and landed.x >= 460.0 and landed.x <= 545.0
	report("ground -> A1 platform", ok, "landed=%s ticks=%d" % [str(landed), int(r.ticks)])


func _probe_triple_spike() -> void:
	await place(10850.0, -9.0)
	var spawn_before: Vector2 = player.get_respawn_position()
	var r := await jump_track("move_right", 220)
	var end: Vector2 = r.end
	var moved_well: bool = end.x >= 10980.0
	var not_respawned: bool = player.get_respawn_position() == spawn_before and end.y < 100.0
	report("triple spike jump", moved_well and not_respawned, "end=%s min_y=%.1f spawn=%s" % [str(end), r.min_y, str(player.get_respawn_position())])


func _probe_tower_wall() -> void:
	manager.current_dimension = DimensionPlatform.Dimension.PURPLE
	manager._apply_dimension(DimensionPlatform.Dimension.PURPLE)
	await wait_ticks(3)
	# R6 is the PURPLE platform immediately right of TowerBlock_Purple.
	await place(3040.0, -313.0)
	var wall_top := -442.0
	var player_bottom_offset := 9.0
	var r := await jump_track("move_left", 220)
	var apex_bottom: float = r.min_y + player_bottom_offset
	var crossed: bool = r.end.x < 2990.0
	report("TowerBlock_Purple not jumpable", not crossed and apex_bottom > wall_top, "apex_bottom=%.1f wall_top=%.1f end=%s" % [apex_bottom, wall_top, str(r.end)])
