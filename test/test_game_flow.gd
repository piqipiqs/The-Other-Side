extends Node
## TEMPORARY Phase 6A end-to-end test: boots the real main scene, then checks
## game flow -- respawn, restart (R), pause (Escape) and the pause menu buttons.

var player: CharacterBody2D
var manager: DimensionManager
var menu: PauseMenu
var blue: DimensionPlatform
var purple: DimensionPlatform
var checks := 0
var failures := 0


func _ready() -> void:
	player = get_tree().get_first_node_in_group("player")
	manager = get_parent().get_node("Main/DimensionManager")
	menu = get_parent().get_node("Main/PauseMenu")
	for p in get_tree().get_nodes_in_group("dimension_platforms"):
		if p.dimension_type == DimensionPlatform.Dimension.BLUE:
			blue = p
		else:
			purple = p
	await _run_tests()
	print("")
	print("RESULT: %d/%d checks passed" % [checks - failures, checks])
	get_tree().quit(1 if failures > 0 else 0)


func check(condition: bool, label: String, detail := "") -> void:
	checks += 1
	var suffix := "" if detail.is_empty() else "   [%s]" % detail
	if condition:
		print("PASS  " + label + suffix)
	else:
		failures += 1
		print("FAIL  " + label + suffix)


func wait_ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func wait_for_floor(cap := 120) -> void:
	var t := 0
	while not player.is_on_floor() and t < cap:
		await get_tree().physics_frame
		t += 1


func _refresh_platforms() -> void:
	## Grab fresh platform references (the old ones die with a level restart).
	blue = null
	purple = null
	for p in get_tree().get_nodes_in_group("dimension_platforms"):
		if p.dimension_type == DimensionPlatform.Dimension.BLUE:
			blue = p
		else:
			purple = p


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: the game starts correctly with the new game-flow layer.
	# ------------------------------------------------------------------
	print("TEST: startup")
	await wait_ticks(2)
	await wait_for_floor()
	check(player != null and player.is_on_floor(), "player spawns and lands on the start ground")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "game starts in Dimension A (BLUE)")
	check(menu != null and not menu.visible, "pause menu exists and starts hidden")
	check(not get_tree().paused, "game starts unpaused")
	check(blue.is_solid() and not purple.is_solid(), "platforms match BLUE at startup")

	# ------------------------------------------------------------------
	# TEST 2: respawn restores position, velocity and dimension.
	# ------------------------------------------------------------------
	print("TEST: respawn after falling")
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: switched to PURPLE")
	check(not blue.is_solid() and purple.is_solid(), "setup: platforms flipped")
	player.position = Vector2(24, 500)  # deep below fall_limit (400)
	await wait_ticks(2)
	check(player.position.x == 24.0, "respawn restores the spawn position", "x=%.1f" % player.position.x)
	check(player.position.y > -20.5 and player.position.y < 0.0, "player teleports back to spawn height", "y=%.2f" % player.position.y)
	check(player.velocity.y < 60.0, "respawn clears the falling speed", "vy=%.2f" % player.velocity.y)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "respawn resets the dimension to BLUE")
	check(blue.is_solid() and not purple.is_solid(), "platforms match BLUE after respawn")
	await wait_for_floor()
	check(player.is_on_floor() and abs(player.position.y + 7.0) < 0.5, "player stands safely after respawn", "(%.1f, %.1f)" % [player.position.x, player.position.y])

	# ------------------------------------------------------------------
	# TEST 3: R reloads the level without restarting the application.
	# ------------------------------------------------------------------
	print("TEST: restart with R")
	player.position = Vector2(640, -7)
	player.velocity = Vector2.ZERO
	await wait_ticks(2)
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE and far from spawn")
	var old_player_id := player.get_instance_id()
	var manager_id := manager.get_instance_id()
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	player = get_tree().get_first_node_in_group("player")
	check(player != null and player.get_instance_id() != old_player_id, "restart loads a fresh player instance")
	check(instance_from_id(manager_id) == manager, "the game keeps running (no app restart)")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "restart resets the dimension to BLUE")
	await wait_for_floor()
	check(player.is_on_floor() and player.position.x == 24.0 and abs(player.position.y + 7.0) < 0.5, "player is back at the level spawn", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	_refresh_platforms()
	check(blue.is_solid() and not purple.is_solid(), "fresh platforms match BLUE after restart")
	Input.action_press("move_right")
	await wait_ticks(6)
	Input.action_release("move_right")
	check(player.velocity.x == 100.0, "player can move after restart")
	await wait_ticks(3)  # come to a stop before the pause test

	# ------------------------------------------------------------------
	# TEST 4: Escape pauses and resumes; gameplay freezes while paused.
	# ------------------------------------------------------------------
	print("TEST: pause with Escape")
	var x_before := player.position.x
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused, "Escape pauses the game")
	check(menu.visible, "pause menu is shown while paused")
	Input.action_press("move_right")
	await wait_ticks(6)
	check(player.velocity.x == 0.0 and player.position.x == x_before, "player cannot move while paused", "vx=%.1f, x=%.1f" % [player.velocity.x, player.position.x])
	Input.action_release("move_right")
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "player cannot switch dimensions while paused")
	check(blue.is_solid() and not purple.is_solid(), "platforms unchanged while paused")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(not get_tree().paused, "Escape resumes the game")
	check(not menu.visible, "pause menu hides on resume")
	var x_resumed := player.position.x
	Input.action_press("move_right")
	await wait_ticks(6)
	Input.action_release("move_right")
	check(player.velocity.x == 100.0 and player.position.x > x_resumed + 1.0, "player moves again after resume", "x=%.1f" % player.position.x)
	await wait_ticks(3)

	# ------------------------------------------------------------------
	# TEST 5: the pause menu buttons work while the game is paused.
	# ------------------------------------------------------------------
	print("TEST: pause menu buttons")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused, "setup: paused")
	(menu.get_node("%ResumeButton") as Button).pressed.emit()
	await wait_ticks(2)
	check(not get_tree().paused, "Resume button unpauses the game")
	check(not menu.visible, "menu hides after Resume")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused, "setup: paused again")
	var id_before := player.get_instance_id()
	(menu.get_node("%RestartButton") as Button).pressed.emit()
	await wait_ticks(4)
	check(not get_tree().paused, "Restart Level button unpauses the game")
	player = get_tree().get_first_node_in_group("player")
	check(player.get_instance_id() != id_before, "Restart Level button reloads the level")
	await wait_for_floor()
	check(player.is_on_floor() and player.position.x == 24.0, "player back at spawn after menu restart", "x=%.1f" % player.position.x)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "dimension is BLUE after menu restart")
