extends Node
## Level 01 redesign test: boots the real GameManager + DimensionManager with
## Level 01 (the underground laboratory) and verifies:
##   - the three connected areas (Experiment Chamber, Research Corridor,
##     Observation Room), their grounds, platforms and decoration,
##   - the BLUE/PURPLE platform and prop states,
##   - the dimension wall: solid in BLUE, dashed outline and passable in PURPLE,
##   - every jump of the main route with REAL physics (run + jump + the
##     required dimension shift), so the route is proven reachable,
##   - no checkpoints or spikes exist in Level 01,
##   - the goal still ends the level and victory still works,
##   - pause and restart still work,
##   - a full scripted run from the spawn to the goal triggers victory.
## The level root sits at (0,0), so local scene positions equal world ones.

const SPAWN := Vector2(24, -20)
const GOAL_POS := Vector2(940, -8)
const PLATFORM_HALF_WIDTH := 16.0
const PLAYER_HALF_HEIGHT := 7.0

## name -> [left x, right x] of the ground top (top surface is y=0).
const EXPECTED_GROUNDS := {
	"G1": Vector2(0, 260),
	"G2": Vector2(340, 440),
	"G3": Vector2(620, 704),
	"G4": Vector2(704, 760),
	"G5": Vector2(900, 1000),
}

## name -> [node position, dimension_type]  (surface top = node y - 4)
const EXPECTED_PLATFORMS := {
	"A1": [Vector2(300, -28), 0],
	"B1": [Vector2(480, -28), 0],
	"P1": [Vector2(535, -56), 1],
	"B2": [Vector2(570, -28), 0],
	"O1": [Vector2(800, -28), 0],
	"O2": [Vector2(850, -56), 1],
}

var root: Node
var game: GameManager
var player: CharacterBody2D
var manager: DimensionManager
var level: Node2D
var goal: Goal
var wall: DimensionPlatform
var victory: VictoryScreen
var menu: PauseMenu
var respawn_count := 0
var victory_count := 0
var checks := 0
var failures := 0


func _ready() -> void:
	# The GameManager loads the level inside its own _ready. Wait one physics
	# frame so the player and the level contents exist before looking them up.
	await get_tree().physics_frame
	_refresh_refs()
	game.victory_triggered.connect(func(): victory_count += 1)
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


func wait_for_goal(cap := 180) -> void:
	var t := 0
	while goal != null and not goal.is_reached and t < cap:
		await get_tree().physics_frame
		t += 1


func wait_for_respawn(count_before: int, cap := 120) -> void:
	var t := 0
	while respawn_count == count_before and t < cap:
		await get_tree().physics_frame
		t += 1


func shift_dimension() -> void:
	## Press Q once, then wait out the transition flash (0.25 s) so the next
	## shift is accepted.
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	await wait_ticks(20)


func ensure_dimension(target: int) -> void:
	## Make sure the world is in the requested dimension before a segment.
	if manager.current_dimension != target:
		await shift_dimension()


func _refresh_refs() -> void:
	## Fresh lookups (needed again after a level restart).
	root = get_parent()
	game = root.get_node("Main") as GameManager
	player = get_tree().get_first_node_in_group("player")
	manager = game.get_node("DimensionManager") as DimensionManager
	level = player.get_parent() as Node2D
	wall = level.get_node_or_null("DimensionWall") as DimensionPlatform
	goal = get_tree().get_first_node_in_group("goals") as Goal
	victory = game.get_node("VictoryScreen") as VictoryScreen
	menu = game.get_node("PauseMenu") as PauseMenu
	if not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)


func _on_player_respawned() -> void:
	respawn_count += 1


func _has_no_physics(node: Node) -> bool:
	## True when the subtree contains no collision object/shape at all.
	for child in node.get_children():
		if child is CollisionObject2D or child is CollisionShape2D:
			return false
		if not _has_no_physics(child):
			return false
	return true


func _props_show(dimension: int) -> bool:
	## True when every prop shows exactly the look of the given dimension.
	for node in get_tree().get_nodes_in_group("dimension_props"):
		var prop := node as DimensionProp
		if dimension == DimensionPlatform.Dimension.BLUE:
			if not prop.blue_visual.visible or prop.purple_visual.visible:
				return false
		else:
			if not prop.purple_visual.visible or prop.blue_visual.visible:
				return false
	return true


func _platforms_match(dimension: int) -> bool:
	## True when exactly the platforms of the given dimension are solid.
	for node in get_tree().get_nodes_in_group("dimension_platforms"):
		var platform := node as DimensionPlatform
		var should_be_solid := platform.dimension_type == dimension
		if platform.is_solid() != should_be_solid:
			return false
	return true


func _run_segment(label: String, from_x: float, from_top: float, target_left: float, target_right: float, target_top: float, shift_at_x := -1.0, walk_off := false, start_dim := -1) -> void:
	## Verify ONE jump (or one walk-off drop) with real physics: stand at
	## from_x on the from_top surface, run right, jump, optionally shift
	## dimensions at shift_at_x, then check where the player lands.
	if start_dim >= 0:
		await ensure_dimension(start_dim)
	player.position = Vector2(from_x, from_top - PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	Input.action_press("move_right")
	if not walk_off:
		Input.action_press("jump")
		await wait_ticks(2)
		Input.action_release("jump")
	var shifted := false
	var left_ground := false
	var t := 0
	while t < 240:
		await get_tree().physics_frame
		t += 1
		if shift_at_x > 0.0 and not shifted and player.position.x >= shift_at_x:
			shifted = true
			Input.action_press("dimension_shift")
			await wait_ticks(3)
			Input.action_release("dimension_shift")
		if not left_ground and not player.is_on_floor():
			left_ground = true
		elif left_ground and player.is_on_floor():
			break
	Input.action_release("move_right")
	var landed := player.position
	var on_target: bool = (
		player.is_on_floor()
		and landed.x >= target_left - 4.0
		and landed.x <= target_right + 4.0
		and abs(landed.y - (target_top - PLAYER_HALF_HEIGHT)) < 1.0
	)
	check(on_target, label, "landed (%.1f, %.1f) after %d ticks" % [landed.x, landed.y, t])
	if shifted:
		await wait_ticks(20)  # let the transition flash finish


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: the level loads, the player spawns safely in BLUE.
	# ------------------------------------------------------------------
	print("TEST: level 01 loads")
	await wait_ticks(2)
	check(level != null and level.name == "Level01", "level 01 scene is loaded", str(level.name if level != null else "<null>"))
	check(player != null, "the level has a player")
	check(player.position.x == SPAWN.x, "player spawns at the start x", "x=%.1f" % player.position.x)
	check(player.get_respawn_position() == SPAWN, "the level spawn point is (24, -20)", str(player.get_respawn_position()))
	await wait_for_floor()
	check(player.is_on_floor() and abs(player.position.y - (0.0 - PLAYER_HALF_HEIGHT)) < 1.0, "player lands on the experiment chamber floor", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "the level starts in BLUE")
	check(player.get_node_or_null("Camera2D") is Camera2D, "the level has a camera")
	var camera := player.get_node("Camera2D") as Camera2D
	check(camera.limit_left == -16.0 and camera.limit_right == 1016.0, "the camera is limited to the level bounds", "left=%.0f right=%.0f" % [camera.limit_left, camera.limit_right])
	check(camera.limit_top == -126.0 and camera.limit_bottom == 90.0, "the camera keeps the laboratory ceiling and floor in view", "top=%.0f bottom=%.0f" % [camera.limit_top, camera.limit_bottom])
	check(goal != null and goal.position == GOAL_POS, "the goal sits at the end of the observation room (940, -8)", str(goal.position if goal != null else "<null>"))
	check(get_tree().get_nodes_in_group("checkpoints").is_empty(), "level 01 has no checkpoints")
	check(get_tree().get_nodes_in_group("hazards").is_empty(), "level 01 has no spikes")

	# ------------------------------------------------------------------
	# TEST 2: ground sections, platform layout and the BLUE state.
	# ------------------------------------------------------------------
	print("TEST: ground and platform layout")
	var ground_count := 0
	for ground_name in EXPECTED_GROUNDS:
		var node := level.find_child(ground_name, false, false)
		if node is StaticBody2D:
			ground_count += 1
			var shape := (node.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
			var left: float = node.position.x - shape.size.x * 0.5
			var right: float = left + shape.size.x
			var span: Vector2 = EXPECTED_GROUNDS[ground_name]
			check(abs(left - span.x) < 0.5 and abs(right - span.y) < 0.5, "ground %s spans %.0f..%.0f" % [ground_name, span.x, span.y], "left=%.1f right=%.1f" % [left, right])
			check(abs(shape.size.y - 60.0) < 0.5 and node.position.y == 30.0, "ground %s is 60 tall (top at y=0)" % ground_name)
		else:
			check(false, "ground %s exists" % ground_name, "not found")
	check(ground_count == 5, "level 01 has 5 ground sections", "found %d" % ground_count)

	var platforms := get_tree().get_nodes_in_group("dimension_platforms")
	var platform_nodes: Array[Node] = []
	for node in platforms:
		if node.name != "DimensionWall":
			platform_nodes.append(node)
	check(platform_nodes.size() == 6, "level 01 has 6 dimension platforms", "found %d" % platform_nodes.size())
	for node in platform_nodes:
		var platform := node as DimensionPlatform
		var expected: Array = EXPECTED_PLATFORMS.get(platform.name, [])
		var ok: bool = (
			not expected.is_empty()
			and platform.position == expected[0]
			and int(platform.dimension_type) == int(expected[1])
		)
		check(ok, "platform %s sits at %s as dimension %s" % [platform.name, expected[0] if not expected.is_empty() else "?", expected[1] if not expected.is_empty() else "?"], str(platform.position) + " / type " + str(platform.dimension_type))
	check(wall != null, "level 01 has a dimension wall")
	check(wall != null and wall.position == Vector2(415, -40) and int(wall.dimension_type) == 0, "the dimension wall sits at (415, -40) as BLUE")
	check(wall != null and wall.is_solid() and wall.visual.visible and not wall.is_outline_visible(), "the dimension wall is solid and filled in BLUE")
	check(_platforms_match(DimensionPlatform.Dimension.BLUE), "in BLUE exactly the BLUE dimension objects are solid")
	var sync_ok := true
	for node in platforms:
		var platform := node as DimensionPlatform
		sync_ok = sync_ok and platform.visual.visible == platform.is_solid()
	check(sync_ok, "dimension object visuals and collision agree in BLUE")

	# ------------------------------------------------------------------
	# TEST 3: the three connected areas each contain ground + platforms.
	# ------------------------------------------------------------------
	print("TEST: three laboratory areas")
	var areas := {
		"experiment chamber": Vector2(0, 320),
		"research corridor": Vector2(320, 704),
		"observation room": Vector2(704, 1000),
	}
	check(areas.size() == 3, "level 01 is split into three areas")
	for area_name in areas:
		var span: Vector2 = areas[area_name]
		var has_ground := false
		var has_platform := false
		for node in level.get_children():
			if node is DimensionPlatform:
				has_platform = has_platform or (node.position.x >= span.x and node.position.x < span.y)
			elif node is StaticBody2D and node.position.y == 30.0:
				var shape := (node.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
				var left: float = node.position.x - shape.size.x * 0.5
				has_ground = has_ground or (left >= span.x and left < span.y)
		check(has_ground and has_platform, "%s has ground and platforms" % area_name)

	# ------------------------------------------------------------------
	# TEST 4: the PURPLE state of platforms and props.
	# ------------------------------------------------------------------
	print("TEST: PURPLE state")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "setup: switched to PURPLE")
	check(_platforms_match(DimensionPlatform.Dimension.PURPLE), "in PURPLE exactly the PURPLE platforms are solid")
	check(_props_show(DimensionPlatform.Dimension.PURPLE), "every laboratory prop shows its damaged PURPLE look")
	check(wall != null and not wall.is_solid() and not wall.visual.visible and wall.is_outline_visible(), "the BLUE wall becomes a dashed outline in PURPLE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "setup: back to BLUE")
	check(_platforms_match(DimensionPlatform.Dimension.BLUE), "in BLUE exactly the BLUE platforms are solid")
	check(_props_show(DimensionPlatform.Dimension.BLUE), "every laboratory prop shows its intact BLUE look")
	check(wall != null and wall.is_solid() and wall.visual.visible and not wall.is_outline_visible(), "the BLUE wall returns solid in BLUE")

	# ------------------------------------------------------------------
	# TEST 4B: the dimension wall blocks in BLUE and opens in PURPLE.
	# ------------------------------------------------------------------
	print("TEST: dimension wall puzzle")
	await ensure_dimension(DimensionPlatform.Dimension.BLUE)
	player.position = Vector2(395, -PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	Input.action_press("move_right")
	await wait_ticks(30)
	Input.action_release("move_right")
	check(player.position.x < 410.0, "in BLUE the wall blocks the player", "x=%.1f" % player.position.x)

	await shift_dimension()
	check(not wall.is_solid() and not wall.visual.visible and wall.is_outline_visible(), "in PURPLE the wall has no collision and shows its outline")
	Input.action_press("move_right")
	await wait_ticks(14)
	Input.action_release("move_right")
	check(player.position.x > 420.0, "the player can walk through the wall in PURPLE", "x=%.1f" % player.position.x)

	await shift_dimension()
	check(wall.is_solid() and wall.visual.visible and not wall.is_outline_visible(), "back in BLUE the wall is solid again")

	# Respawning must restore the wall to its BLUE state.
	await ensure_dimension(DimensionPlatform.Dimension.PURPLE)
	check(wall.is_outline_visible(), "setup: the wall is an outline before respawn")
	player.respawn()
	await wait_ticks(3)
	await wait_for_floor()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "respawn resets the world to BLUE")
	check(wall.is_solid() and wall.visual.visible and not wall.is_outline_visible(), "the wall is solid again after respawn")

	# ------------------------------------------------------------------
	# TEST 5: every jump of the main route, verified with real physics.
	# ------------------------------------------------------------------
	print("TEST: area 1 reachability (experiment chamber)")
	await _run_segment("area 1: G1 -> A1 (BLUE jump)", 246.0, 0.0, 284.0, 316.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE)
	await _run_segment("area 1: A1 -> G2 (walk off)", 312.0, -32.0, 340.0, 440.0, 0.0, -1.0, true)

	print("TEST: area 2 reachability (research corridor)")
	await _run_segment("area 2: G2 -> B1 (BLUE jump)", 430.0, 0.0, 464.0, 496.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE)
	await _run_segment("area 2: B1 -> P1 (mid-air shift)", 470.0, -32.0, 519.0, 551.0, -60.0, 500.0, false, DimensionPlatform.Dimension.BLUE)
	await _run_segment("area 2: P1 -> B2 (shift + drop)", 540.0, -60.0, 554.0, 586.0, -32.0, 548.0, true, DimensionPlatform.Dimension.PURPLE)
	await _run_segment("area 2: B2 -> G3 (jump down)", 576.0, -32.0, 620.0, 704.0, 0.0, -1.0, false, DimensionPlatform.Dimension.BLUE)

	print("TEST: area 3 reachability (observation room)")
	await _run_segment("area 3: G4 -> O1 (BLUE jump)", 746.0, 0.0, 784.0, 816.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE)
	await _run_segment("area 3: O1 -> O2 (mid-air shift)", 790.0, -32.0, 834.0, 866.0, -60.0, 820.0, false, DimensionPlatform.Dimension.BLUE)
	await _run_segment("area 3: O2 -> G5 (walk off)", 860.0, -60.0, 900.0, 1000.0, 0.0, -1.0, true, DimensionPlatform.Dimension.PURPLE)

	# ------------------------------------------------------------------
	# TEST 6: the laboratory props are decoration only.
	# ------------------------------------------------------------------
	print("TEST: laboratory props")
	var props := get_tree().get_nodes_in_group("dimension_props")
	check(props.size() == 6, "level 01 has 6 BLUE/PURPLE laboratory props", "found %d" % props.size())
	var no_collision := true
	for node in props:
		no_collision = no_collision and _has_no_physics(node)
	check(no_collision, "every laboratory prop is decoration only (no collision)")
	await ensure_dimension(DimensionPlatform.Dimension.BLUE)
	player.position = Vector2(100, -PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	Input.action_press("move_right")
	await wait_ticks(50)
	Input.action_release("move_right")
	check(player.position.x > 175.0, "the player walks straight through the experiment machine", "x=%.1f" % player.position.x)

	# ------------------------------------------------------------------
	# TEST 7: the goal still ends the level and victory still works.
	# ------------------------------------------------------------------
	print("TEST: goal and victory")
	player.position = Vector2(GOAL_POS.x, -40.0)
	player.velocity = Vector2.ZERO
	await wait_for_goal()
	check(goal.is_reached, "the goal is reached when the player enters it")
	check(victory_count == 1, "victory triggered exactly once")
	check(get_tree().paused, "victory pauses the game")
	check(victory.visible, "the victory screen is shown")
	check(not menu.visible, "the pause menu did not open on victory")

	# Continue clears the victory state safely.
	(victory.get_node("%ContinueButton") as Button).pressed.emit()
	await wait_ticks(2)
	check(not get_tree().paused, "Continue unpauses the game")
	check(not victory.visible, "the victory screen hides on Continue")
	check(victory_count == 1, "Continue does not re-trigger victory")

	# ------------------------------------------------------------------
	# TEST 8: pause and restart still work with the new layout.
	# ------------------------------------------------------------------
	print("TEST: pause and restart")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused and menu.visible, "Escape pauses the game and opens the pause menu")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(not get_tree().paused and not menu.visible, "Escape resumes the game and closes the pause menu")
	var old_player_id := player.get_instance_id()
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	_refresh_refs()
	check(player.get_instance_id() != old_player_id, "R reloads the level with a fresh player")
	await wait_for_floor()
	check(player.position.x == SPAWN.x and abs(player.position.y - (0.0 - PLAYER_HALF_HEIGHT)) < 0.5, "the fresh player is back at the level spawn", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "restart resets the dimension to BLUE")
	check(wall != null and wall.is_solid() and wall.visual.visible and not wall.is_outline_visible(), "the fresh level has the wall solid in BLUE")
	check(not goal.is_reached, "restart creates a fresh, unreached goal")

	# ------------------------------------------------------------------
	# TEST 9: a full scripted run from the spawn to the goal.
	# ------------------------------------------------------------------
	print("TEST: full run to the goal")
	victory_count = 0
	await _run_full_level()
	check(goal.is_reached, "the goal is reached by playing the level end to end")
	check(victory_count == 1, "reaching the goal triggers victory exactly once")
	check(get_tree().paused, "victory pauses the game after the full run")
	check(victory.visible, "the victory screen is shown after the full run")
	check(player.position.x > 900.0, "the player finished the level on the observation room floor", "x=%.1f" % player.position.x)


func _run_full_level() -> void:
	## Drive the whole level with scripted inputs: hold right, jump when
	## grounded at the listed x, shift dimensions at the listed x (usually
	## mid-air). Thresholds are the takeoff points computed from the jump
	## envelope, so every jump lands with room.
	await wait_for_floor()
	check(player.position.x == SPAWN.x and manager.current_dimension == DimensionPlatform.Dimension.BLUE, "the full run starts clean at the spawn in BLUE")
	var actions := [
		[243.0, "jump"],
		[398.0, "shift"],
		[428.0, "shift"],
		[430.0, "jump"],
		[470.0, "jump"], [500.0, "shift"],
		[540.0, "shift"],
		[580.0, "jump"],
		[746.0, "jump"],
		[790.0, "jump"], [820.0, "shift"],
	]
	var next := 0
	var t := 0
	Input.action_press("move_right")
	while next < actions.size() and t < 4000 and victory_count == 0:
		await get_tree().physics_frame
		t += 1
		var threshold: float = actions[next][0]
		var action: String = actions[next][1]
		if player.position.x < threshold:
			continue
		if action == "jump" and not player.is_on_floor():
			continue
		var input_name := "dimension_shift" if action == "shift" else "jump"
		Input.action_press(input_name)
		await wait_ticks(2)
		Input.action_release(input_name)
		next += 1
	# Keep running right until the goal is reached (or the run times out).
	var t2 := 0
	while victory_count == 0 and t2 < 900:
		await get_tree().physics_frame
		t2 += 1
	Input.action_release("move_right")
