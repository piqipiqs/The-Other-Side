extends Node
## TEMPORARY Phase 6B-1 test: boots the real GameManager + DimensionManager
## stack with a small test level (ground + two checkpoints), then checks
## checkpoint activation, respawn position, and restart resetting.
## Respawn positions are verified in world (global) coordinates, so the test
## level's root node may sit anywhere in the world.

var player: CharacterBody2D
var manager: DimensionManager
var cp1: Checkpoint
var cp2: Checkpoint
## World position of the test level's root. Respawn data is global, so the
## expected values are "local scene position + level_origin".
var level_origin := Vector2.ZERO
var activated_count := 0
var checks := 0
var failures := 0


func _ready() -> void:
	# The GameManager (this node's parent) loads the level inside its own
	# _ready, which runs AFTER this driver's _ready -- so wait one physics
	# frame before looking for the player and the checkpoints.
	await get_tree().physics_frame
	_refresh_refs()
	cp1.activated.connect(func(): activated_count += 1)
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


func drop_player_at(x: float) -> void:
	## Teleport the player high above the ground at x and wait for landing.
	## The two ticks matter: is_on_floor() only updates inside move_and_slide(),
	## so right after a teleport it still reports the PREVIOUS floor state.
	player.position = Vector2(x, -40)
	await wait_ticks(2)
	await wait_for_floor()


func _refresh_refs() -> void:
	## Fresh lookups (needed again after a level restart).
	player = get_tree().get_first_node_in_group("player")
	manager = get_parent().get_node("DimensionManager")
	level_origin = (player.get_parent() as Node2D).global_position
	for c in get_tree().get_nodes_in_group("checkpoints"):
		if c.name == "Checkpoint1":
			cp1 = c
		elif c.name == "Checkpoint2":
			cp2 = c


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: boot -- original spawn, no checkpoint active.
	# ------------------------------------------------------------------
	print("TEST: startup")
	await wait_ticks(2)
	await wait_for_floor()
	check(player.is_on_floor(), "player spawns and lands on the ground")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "starts in Dimension A (BLUE)")
	check(not cp1.is_active and not cp2.is_active, "checkpoints start inactive")
	check(player.get_respawn_position() == Vector2(24, -20) + level_origin, "respawn position starts as the level spawn", str(player.get_respawn_position()))

	# ------------------------------------------------------------------
	# TEST 2: respawn WITHOUT a checkpoint (original spawn, velocity, BLUE).
	# ------------------------------------------------------------------
	print("TEST: respawn without a checkpoint")
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: switched to PURPLE")
	player.position = Vector2(24, 500)  # deep below fall_limit (400)
	await wait_ticks(2)
	check(player.position.x == 24.0 and player.position.y > -20.5, "respawn at the level spawn", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	check(player.velocity.y < 60.0, "respawn clears velocity", "vy=%.2f" % player.velocity.y)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "respawn restores BLUE")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# TEST 3: touching a checkpoint activates it.
	# ------------------------------------------------------------------
	print("TEST: activating a checkpoint")
	await drop_player_at(96)  # drop onto checkpoint 1 from above
	check(cp1.is_active, "checkpoint 1 is active after touching it")
	check(cp1.flag.color == Checkpoint.ACTIVE_COLOR, "active checkpoint shows the visual indication")
	check(player.get_respawn_position() == Vector2(96, -8) + level_origin, "checkpoint position saved as the respawn position", str(player.get_respawn_position()))
	check(activated_count == 1, "checkpoint emitted its activation signal")
	check(not cp2.is_active, "checkpoint 2 is untouched")

	# ------------------------------------------------------------------
	# TEST 4: respawn now uses the activated checkpoint.
	# ------------------------------------------------------------------
	print("TEST: respawn at the checkpoint")
	player.position = Vector2(24, 500)  # pit, far away from the checkpoint
	await wait_ticks(2)
	check(player.position.x == 96.0 and player.position.y > -8.5 and player.position.y < 0.0, "respawn at the activated checkpoint", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	check(player.velocity.y < 60.0, "checkpoint respawn clears velocity", "vy=%.2f" % player.velocity.y)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "checkpoint respawn restores BLUE")
	await wait_for_floor()
	check(player.is_on_floor() and player.position.x == 96.0, "player stands safely at the checkpoint")

	# ------------------------------------------------------------------
	# TEST 5: a second checkpoint replaces the first.
	# ------------------------------------------------------------------
	print("TEST: second checkpoint replaces the first")
	await drop_player_at(200)  # drop onto checkpoint 2
	check(cp2.is_active and not cp1.is_active, "checkpoint 2 active, checkpoint 1 deactivated")
	check(cp1.flag.color == Checkpoint.INACTIVE_COLOR, "deactivated checkpoint loses the visual indication")
	check(player.get_respawn_position() == Vector2(200, -8) + level_origin, "respawn position moved to checkpoint 2", str(player.get_respawn_position()))
	player.position = Vector2(24, 500)
	await wait_ticks(2)
	check(player.position.x == 200.0, "respawn uses the most recent checkpoint", "x=%.1f" % player.position.x)
	await wait_for_floor()

	# ------------------------------------------------------------------
	# TEST 6: re-touching an earlier checkpoint makes it the latest again.
	# ------------------------------------------------------------------
	print("TEST: re-touching an earlier checkpoint")
	await drop_player_at(96)
	check(cp1.is_active and not cp2.is_active, "checkpoint 1 is the respawn point again")
	check(player.get_respawn_position() == Vector2(96, -8) + level_origin, "respawn position back at checkpoint 1", str(player.get_respawn_position()))

	# ------------------------------------------------------------------
	# TEST 7: R restarts from the ORIGINAL spawn and clears checkpoints.
	# ------------------------------------------------------------------
	print("TEST: restart with R")
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	_refresh_refs()
	check(not cp1.is_active and not cp2.is_active, "restart clears checkpoint state")
	check(player.get_respawn_position() == Vector2(24, -20) + level_origin, "restart restores the original spawn", str(player.get_respawn_position()))
	await wait_for_floor()
	check(player.is_on_floor() and player.position.x == 24.0, "player is at the level spawn after restart", "x=%.1f" % player.position.x)
	# Dying after a restart still uses the original spawn (no checkpoint state).
	player.position = Vector2(24, 500)
	await wait_ticks(2)
	check(player.position.x == 24.0 and player.position.y > -20.5, "death after restart respawns at the original spawn", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	await wait_for_floor()
