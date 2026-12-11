extends Node
## TEMPORARY Phase 6B-3B test: boots the real GameManager + DimensionManager
## stack (reusing the spike test level as a safe playground), then adds
## DimensionProps at runtime -- the same _ready flow as scene-placed props,
## because the level is always added after the manager already exists.
## Checks that props follow the dimension through shifts, respawns and level
## reloads, and that they never touch the player.

var player: CharacterBody2D
var manager: DimensionManager
var level: Node2D
var respawn_count := 0
var checks := 0
var failures := 0

const PROP_SCENE := preload("res://scenes/props/dimension_prop.tscn")


func _ready() -> void:
	# The GameManager (this node's parent) loads the level inside its own
	# _ready, which runs AFTER this driver's _ready -- so wait one physics
	# frame before looking for the player and the level.
	await get_tree().physics_frame
	_refresh_refs()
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


func shift_dimension() -> void:
	## Press Q once (the manager polls the input on its own physics tick),
	## then wait out the transition flash so the next shift is accepted.
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	await wait_ticks(20)  # transition_time = 0.25 s ~= 15 physics ticks


func _refresh_refs() -> void:
	## Fresh lookups (needed again after a level restart).
	player = get_tree().get_first_node_in_group("player")
	manager = get_parent().get_node("DimensionManager")
	level = player.get_parent() as Node2D
	# The player instance is replaced on restart; keep counting its respawns.
	if not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)


func _on_player_respawned() -> void:
	respawn_count += 1


func _add_prop(x: float) -> DimensionProp:
	## Instance a prop into the current level at x (standing on the ground)
	## and return it.
	var prop := PROP_SCENE.instantiate() as DimensionProp
	prop.position = Vector2(x, 0)
	level.add_child(prop)
	return prop


func _connection_count(prop: DimensionProp) -> int:
	## How many "dimension_changed" connections point at this prop
	## (exactly 1 is the correct answer).
	var count := 0
	for c in manager.dimension_changed.get_connections():
		if c["callable"].get_object() == prop:
			count += 1
	return count


func _not_both_visible(prop: DimensionProp) -> bool:
	## Requirement: the two looks are never visible at the same time.
	return not (prop.blue_visual.visible and prop.purple_visual.visible)


func _not_both_hidden(prop: DimensionProp) -> bool:
	## Requirement: the two looks are never hidden at the same time.
	return prop.blue_visual.visible or prop.purple_visual.visible


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1 + 2 + 6 + 7: initial look while the world is BLUE.
	# ------------------------------------------------------------------
	print("TEST: initial look in BLUE")
	await wait_ticks(2)
	await wait_for_floor()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: the world starts in BLUE")
	var prop := _add_prop(450)
	check(prop.blue_visual.visible, "the BLUE visual is visible while the world is BLUE")
	check(not prop.purple_visual.visible, "the PURPLE visual is hidden while the world is BLUE")
	check(_not_both_visible(prop), "never both visuals visible at once (BLUE)")
	check(_not_both_hidden(prop), "never both visuals hidden at once (BLUE)")

	# ------------------------------------------------------------------
	# TEST 3 + 6 + 7: switching to PURPLE swaps the look.
	# ------------------------------------------------------------------
	print("TEST: switching to PURPLE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: switched to PURPLE")
	check(prop.purple_visual.visible, "the PURPLE visual is visible after switching to PURPLE")
	check(not prop.blue_visual.visible, "the BLUE visual is hidden after switching to PURPLE")
	check(_not_both_visible(prop), "never both visuals visible at once (PURPLE)")
	check(_not_both_hidden(prop), "never both visuals hidden at once (PURPLE)")

	# ------------------------------------------------------------------
	# TEST 4 + 6 + 7: switching back to BLUE restores the look.
	# ------------------------------------------------------------------
	print("TEST: switching back to BLUE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: switched back to BLUE")
	check(prop.blue_visual.visible, "the BLUE visual is visible after switching back")
	check(not prop.purple_visual.visible, "the PURPLE visual is hidden after switching back")
	check(_not_both_visible(prop), "never both visuals visible at once (back in BLUE)")
	check(_not_both_hidden(prop), "never both visuals hidden at once (back in BLUE)")

	# ------------------------------------------------------------------
	# TEST 5: a respawn resets the dimension -- and the props follow.
	# ------------------------------------------------------------------
	print("TEST: respawn resets the look to BLUE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: PURPLE")
	check(prop.purple_visual.visible, "setup: the prop shows the PURPLE look")
	var kills_before := respawn_count
	player.position = Vector2(200, -7)  # stand inside the active purple spike
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "setup: the player died and respawned")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: the dimension reset to BLUE")
	check(prop.blue_visual.visible and not prop.purple_visual.visible, "the prop shows the BLUE look again after the respawn reset")
	check(_not_both_visible(prop) and _not_both_hidden(prop), "exactly one visual is visible after the reset")
	await wait_for_floor()

	# ------------------------------------------------------------------
	# No duplicate signal connections (integration requirement).
	# ------------------------------------------------------------------
	print("TEST: signal connections")
	check(_connection_count(prop) == 1, "the prop is connected to dimension_changed exactly once")

	# ------------------------------------------------------------------
	# TEST 8: props still work after the level is reloaded (R).
	# ------------------------------------------------------------------
	print("TEST: props after a level reload")
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	_refresh_refs()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: the reload reset the world to BLUE")
	var fresh_prop := _add_prop(450)
	check(fresh_prop.blue_visual.visible and not fresh_prop.purple_visual.visible, "a fresh prop starts with the look of the active dimension")
	check(_connection_count(fresh_prop) == 1, "the fresh prop connects exactly once after the reload")
	await shift_dimension()
	check(fresh_prop.purple_visual.visible and not fresh_prop.blue_visual.visible, "the fresh prop follows dimension changes after the reload")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: back to BLUE")

	# ------------------------------------------------------------------
	# TEST 9: props are pure decoration -- no collision, no displacement.
	# ------------------------------------------------------------------
	print("TEST: props do not affect the player")
	await wait_for_floor()
	check(player.is_on_floor(), "setup: the player stands on the ground")
	var stand_x := player.position.x
	var stand_y := player.position.y
	var blocking_prop := _add_prop(stand_x)  # right on top of the player
	await wait_ticks(5)
	check(player.is_on_floor() and player.position.x == stand_x and abs(player.position.y - stand_y) < 0.01, "a prop overlapping the player changes nothing", "(%.1f, %.1f)" % [player.position.x, player.position.y])
	Input.action_press("move_right")
	await wait_ticks(15)
	Input.action_release("move_right")
	check(player.position.x > stand_x + 15.0 and player.is_on_floor(), "the player walks straight through a prop", "x=%.1f" % player.position.x)
	check(_connection_count(blocking_prop) == 1, "the blocking prop is still connected exactly once")
