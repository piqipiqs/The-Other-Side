extends Node
## TEMPORARY Phase 6B-3A test: boots the real GameManager + DimensionManager
## stack with a small test level (ground + checkpoint + one spike of each
## kind), then checks that spikes follow the dimension, kill the player,
## respawn safely, never block switching, and freeze while paused.
## Positions are read as local scene positions, and respawn data as world
## (global) positions, so the test level's root may sit anywhere.

var player: CharacterBody2D
var manager: DimensionManager
var purple_a: Spike
var purple_b: Spike
var blue_spike: Spike
var always_spike: Spike
var checkpoint: Checkpoint
## World position of the test level's root. Respawn data is global, so the
## expected values are "local scene position + level_origin".
var level_origin := Vector2.ZERO
var respawn_count := 0
var rejected := false
var dimensions_seen: Array = []
var checks := 0
var failures := 0


func _ready() -> void:
	# The GameManager (this node's parent) loads the level inside its own
	# _ready, which runs AFTER this driver's _ready -- so wait one physics
	# frame before looking for the player and the spikes.
	await get_tree().physics_frame
	_refresh_refs()
	manager.shift_rejected.connect(func(): rejected = true)
	manager.dimension_changed.connect(func(dim): dimensions_seen.append(dim))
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


func wait_for_respawn(count_before: int, cap := 120) -> void:
	## Wait until one more respawn happened (a kill takes a tick or two).
	var t := 0
	while respawn_count == count_before and t < cap:
		await get_tree().physics_frame
		t += 1


func drop_player_at(x: float) -> void:
	## Teleport the player high above the ground at x and wait for landing.
	player.position = Vector2(x, -40)
	player.velocity = Vector2.ZERO
	await wait_ticks(2)
	await wait_for_floor()


func shift_dimension() -> void:
	## Press Q once (the manager polls the input on its own physics tick),
	## then wait out the transition flash so the next shift is accepted.
	rejected = false
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	await wait_ticks(20)  # transition_time = 0.25 s ~= 15 physics ticks


func _refresh_refs() -> void:
	## Fresh lookups (needed again after a level restart).
	player = get_tree().get_first_node_in_group("player")
	manager = get_parent().get_node("DimensionManager")
	level_origin = (player.get_parent() as Node2D).global_position
	# The player instance is replaced on restart; keep counting its respawns.
	if not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)
	for h in get_tree().get_nodes_in_group("hazards"):
		match h.name:
			"PurpleSpikeA":
				purple_a = h
			"PurpleSpikeB":
				purple_b = h
			"BlueSpike":
				blue_spike = h
			"AlwaysSpike":
				always_spike = h
	checkpoint = get_tree().get_first_node_in_group("checkpoints")


func _on_player_respawned() -> void:
	respawn_count += 1


func _in_sync(spike: Spike) -> bool:
	## True while a spike's visual state and its collision state agree.
	return spike.visual.visible == spike.is_active() and spike.collision_shape.disabled == not spike.is_active()


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# Hazard states in BLUE (PURPLE_ONLY off, BLUE_ONLY on, ALWAYS on,
	# and visual/collision sync for every spike).
	# ------------------------------------------------------------------
	print("TEST: hazard states in BLUE")
	await wait_ticks(2)
	await wait_for_floor()
	check(player.is_on_floor(), "player spawns and lands safely, away from every hazard")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: the world starts in BLUE")
	check(not purple_a.is_active(), "PURPLE_ONLY spike is inactive in BLUE")
	check(blue_spike.is_active(), "BLUE_ONLY spike is active in BLUE")
	check(always_spike.is_active(), "ALWAYS spike is active in BLUE")
	check(_in_sync(purple_a) and _in_sync(purple_b) and _in_sync(blue_spike) and _in_sync(always_spike), "visual and collision state agree for every spike in BLUE")

	# ------------------------------------------------------------------
	# Hazard states in PURPLE (PURPLE_ONLY on, BLUE_ONLY off, ALWAYS on,
	# and visual/collision sync again).
	# ------------------------------------------------------------------
	print("TEST: hazard states in PURPLE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: switched to PURPLE")
	check(purple_a.is_active() and purple_b.is_active(), "PURPLE_ONLY spikes are active in PURPLE")
	check(not blue_spike.is_active(), "BLUE_ONLY spike is inactive in PURPLE")
	check(always_spike.is_active(), "ALWAYS spike stays active in PURPLE")
	check(_in_sync(purple_a) and _in_sync(purple_b) and _in_sync(blue_spike) and _in_sync(always_spike), "visual and collision state agree for every spike in PURPLE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: back to BLUE")

	# ------------------------------------------------------------------
	# Touching an active spike kills and respawns at the level spawn.
	# ------------------------------------------------------------------
	print("TEST: spike kills on touch")
	await shift_dimension()  # PURPLE: the purple spikes are deadly now
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE")
	var kills_before := respawn_count
	player.position = Vector2(200, -40)  # drop onto the purple spike pair
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "touching an active spike kills the player")
	check(player.position.x == 24.0 and player.position.y > -20.5, "respawn returns the player to the level spawn", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	check(player.get_respawn_position() == Vector2(24, -20) + level_origin, "the respawn point is still the level spawn", str(player.get_respawn_position()))
	check(player.velocity.y < 60.0, "respawn clears the velocity", "vy=%.2f" % player.velocity.y)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "respawn resets the dimension to BLUE")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# Two overlapping spikes kill exactly once (no double respawn).
	# ------------------------------------------------------------------
	print("TEST: no double respawn")
	await shift_dimension()  # PURPLE again (the last kill reset the world to BLUE)
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE")
	kills_before = respawn_count
	player.position = Vector2(200, -40)  # both purple spikes sit at x = 200
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "two overlapping spikes respawn the player only once", "respawns=%d" % respawn_count)
	await wait_for_floor()

	# ------------------------------------------------------------------
	# Bodies that are not the player are ignored.
	# ------------------------------------------------------------------
	print("TEST: non-player bodies are ignored")
	await shift_dimension()  # PURPLE: spikes active
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE")
	kills_before = respawn_count
	var safe_x := player.position.x
	var box := StaticBody2D.new()
	var box_shape := CollisionShape2D.new()
	var box_rect := RectangleShape2D.new()
	box_rect.size = Vector2(8, 14)
	box_shape.shape = box_rect
	box.add_child(box_shape)
	player.get_parent().add_child(box)
	box.position = Vector2(200, -5)  # inside the active purple spike area
	await wait_ticks(4)
	check(respawn_count == kills_before and player.position.x == safe_x, "a static body inside the spike does not kill anyone")
	box.queue_free()
	await shift_dimension()  # back to BLUE (spikes harmless again)

	# ------------------------------------------------------------------
	# Switching onto a spike position is allowed, and a spike kills a
	# player who is already inside when it activates.
	# ------------------------------------------------------------------
	print("TEST: switching onto a spike position")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: BLUE")
	kills_before = respawn_count
	player.position = Vector2(200, -7)  # stand INSIDE the inactive purple spike
	player.velocity = Vector2.ZERO
	await wait_ticks(2)
	check(respawn_count == kills_before, "an inactive spike is harmless while the player stands inside it", "respawns=%d" % respawn_count)
	dimensions_seen.clear()
	await shift_dimension()  # the spikes appear exactly where the player stands
	check(not rejected, "dimension switching is never rejected because of a spike")
	check(dimensions_seen.has(DimensionPlatform.Dimension.PURPLE), "the switch onto the spike position succeeded")
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "a spike kills a player who is already inside when it activates")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "dimension resets to BLUE after the kill")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# Spikes do nothing while the game is paused.
	# ------------------------------------------------------------------
	print("TEST: spikes freeze while the game is paused")
	await shift_dimension()  # PURPLE: the purple spikes are active
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE")
	kills_before = respawn_count
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused, "setup: the game is paused")
	player.position = Vector2(200, -7)  # teleport INTO the active spike while paused
	player.velocity = Vector2.ZERO
	await wait_ticks(6)
	check(respawn_count == kills_before and player.position.x == 200.0, "the spike does not kill while the game is paused", "respawns=%d" % respawn_count)
	Input.action_press("pause")  # unpause on a later tick
	await wait_ticks(3)
	Input.action_release("pause")
	check(not get_tree().paused, "setup: unpaused again")
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "the spike kills as soon as the game unpauses")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# After touching the checkpoint, spikes respawn there.
	# ------------------------------------------------------------------
	print("TEST: spike respawn uses the checkpoint")
	await drop_player_at(120)  # touch the checkpoint (dimension is BLUE here)
	check(checkpoint.is_active, "setup: the checkpoint is active")
	kills_before = respawn_count
	await shift_dimension()  # PURPLE
	player.position = Vector2(200, -40)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "the player died on the spike")
	check(player.position.x == 120.0 and player.position.y > -8.5 and player.position.y < 0.0, "respawn returns the player to the checkpoint", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "dimension resets to BLUE after the checkpoint respawn")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# Everything still works after restarting the level (R).
	# ------------------------------------------------------------------
	print("TEST: restart with R")
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	_refresh_refs()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "restart resets the dimension to BLUE")
	check(not purple_a.is_active() and not checkpoint.is_active, "restart rediscovered fresh spikes and cleared the checkpoint")
	check(player.get_respawn_position() == Vector2(24, -20) + level_origin, "restart restores the original spawn", str(player.get_respawn_position()))
	await wait_for_floor()
	check(player.is_on_floor() and player.position.x == 24.0, "player is at the level spawn after restart", "x=%.1f" % player.position.x)
	# A spike still kills after the restart.
	kills_before = respawn_count
	await shift_dimension()  # PURPLE
	check(purple_a.is_active(), "PURPLE spike is active again after the restart")
	player.position = Vector2(200, -40)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "spikes still kill after a level restart")
	check(player.position.x == 24.0, "respawn after restart uses the level spawn (checkpoint cleared)", "x=%.1f" % player.position.x)
