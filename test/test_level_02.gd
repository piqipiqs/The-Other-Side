extends Node
## Level 02 ("The Divide") integration test for the four-zone layout.
##
## The test boots the real GameManager + DimensionManager stack and verifies:
##   - the scene loads, the player spawns in BLUE, and both checkpoints exist,
##   - every platform/wall/ground coordinate and dimension,
##   - the Zone 1 floor bypass, spike groups and two-wall phase,
##   - the Zone 2 tower route and the lower-path block,
##   - the Zone 3 entry route plus the two parallel risk/reward routes,
##   - the Zone 4 gauntlet over the cut G10 pit,
##   - dimension activation, spike kills, checkpoint respawn, pause/restart,
##   - a full scripted run from spawn to goal.
##
## All jumps use the real player physics. The level root is at (0,0), so local
## positions equal world positions.

const SPAWN := Vector2(24, -20)
const CHECKPOINT1_POS := Vector2(2120, -8)
const CHECKPOINT2_POS := Vector2(4920, -8)
const GOAL_POS := Vector2(6900, -8)
const PLAYER_HALF_HEIGHT := 7.0

const EXPECTED_GROUNDS := {
	"G1": [0.0, 220.0],
	"G2": [360.0, 160.0],
	"G3": [680.0, 220.0],
	"G4": [900.0, 1200.0],
	"G5": [2100.0, 1300.0],
	"G6": [3400.0, 120.0],
	"G8": [4800.0, 150.0],
	"G9": [4950.0, 150.0],
	"G10_Left": [5100.0, 580.0],
	"G11": [6780.0, 220.0],
}

var game: GameManager
var player: CharacterBody2D
var manager: DimensionManager
var level: Node2D
var goal: Goal
var checkpoint1: Checkpoint
var checkpoint2: Checkpoint
var spikes: Array[Spike] = []
var respawn_count := 0
var victory_count := 0
var checks := 0
var failures := 0

var expected_platforms := {}
var expected_walls := {}
var expected_spikes := {}


func _ready() -> void:
	_build_expected()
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


func wait_for_respawn(count_before: int, cap := 120) -> void:
	var t := 0
	while respawn_count == count_before and t < cap:
		await get_tree().physics_frame
		t += 1


func shift_dimension() -> void:
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	await wait_ticks(20)


func ensure_dimension(target: int) -> void:
	if manager.current_dimension != target:
		await shift_dimension()


func drop_player_at(x: float) -> void:
	player.position = Vector2(x, -40)
	player.velocity = Vector2.ZERO
	await wait_ticks(2)
	await wait_for_floor()


func _restart_level() -> void:
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	_refresh_refs()
	await wait_for_floor()
	await wait_ticks(2)


func _refresh_refs() -> void:
	game = get_parent() as GameManager
	player = get_tree().get_first_node_in_group("player")
	manager = game.get_node("DimensionManager") as DimensionManager
	level = player.get_parent() as Node2D
	goal = level.get_node("Goal") as Goal
	checkpoint1 = level.get_node("Checkpoint1") as Checkpoint
	checkpoint2 = level.get_node("Checkpoint2") as Checkpoint
	spikes.clear()
	for node in get_tree().get_nodes_in_group("hazards"):
		spikes.append(node as Spike)
	if not player.respawned.is_connected(_on_player_respawned):
		player.respawned.connect(_on_player_respawned)


func _on_player_respawned() -> void:
	respawn_count += 1


func _add_platform(name: String, x: float, y: float, dim: int, scale := 1.0) -> void:
	expected_platforms[name] = [Vector2(x, y), dim, scale]


func _add_wall(name: String, x: float, y: float, w: float, h: float, dim: int) -> void:
	expected_platforms[name] = [Vector2(x, y), dim, 1.0]
	expected_walls[name] = [Vector2(x, y), Vector2(w, h), dim]


func _add_spike(name: String, x: float, y: float, kind: int) -> void:
	expected_spikes[name] = [Vector2(x, y), kind]


func _build_expected() -> void:
	# Platforms
	var plats := [
		# Area 1
		["A1", 250, -28, 0, 1], ["A2", 330, -56, 1, 1], ["A3", 410, -84, 0, 1],
		["A4", 490, -112, 1, 1], ["A5", 570, -40, 0, 2],
		# Area 2 Left
		["L1", 1000, -28, 0, 1], ["L2", 1070, -60, 1, 1], ["L3", 1140, -92, 0, 1],
		["L4", 1210, -124, 1, 1], ["L5", 1280, -156, 0, 2], ["L6", 1330, -150, 0, 4],
		["L7", 1430, -148, 0, 1],
		# Area 2 Right
		["R1", 1900, -28, 0, 1], ["R2", 1830, -60, 1, 1], ["R3", 1760, -92, 0, 1],
		["R4", 1690, -124, 1, 1], ["R5", 1620, -156, 0, 2], ["R6", 1550, -150, 0, 4],
		["R7", 1480, -148, 0, 1],
		# Area 3 Upper
		["U1", 2160, -148, 0, 1], ["U2", 2210, -120, 1, 1], ["U3", 2260, -92, 0, 1],
		["U4", 2310, -64, 1, 1], ["U5", 2360, -36, 0, 1], ["U6", 2440, -60, 1, 2],
		["U7", 2520, -88, 0, 1], ["U8", 2600, -60, 1, 2], ["U9", 2680, -88, 0, 1],
		["U10", 2760, -56, 1, 2], ["U11", 2840, -84, 0, 1], ["U12", 2920, -48, 1, 3],
		["U13", 3000, -76, 0, 1], ["U14", 3080, -44, 1, 2], ["U15", 3160, -72, 0, 1],
		# Area 4 Lower
		["LR1", 3500, -28, 0, 4], ["LR2", 3620, -68, 1, 3], ["LR3", 3750, -28, 0, 2],
		["LR4", 3880, -64, 1, 4], ["LR5", 4000, -36, 0, 3], ["LR6", 4140, -72, 1, 2],
		["LR7", 4260, -28, 0, 4], ["LR8", 4400, -64, 1, 3], ["LR9", 4530, -40, 0, 2],
		["LR10", 4660, -68, 1, 4], ["LR11", 4800, -28, 0, 3],
		# Area 4 Upper
		["UL1", 3380, -28, 0, 1], ["UL2", 3420, -56, 1, 1], ["UL3", 3460, -84, 0, 1],
		["UL4", 3500, -112, 1, 1], ["UL5", 3550, -140, 0, 1],
		["UR1", 3610, -148, 1, 1], ["UR2", 3690, -112, 0, 1], ["UR3", 3770, -112, 1, 1],
		["UR4", 3850, -140, 0, 1], ["UR5", 3930, -140, 1, 1], ["UR6", 4010, -112, 0, 1],
		["UR7", 4090, -112, 1, 1], ["UR8", 4170, -140, 0, 1], ["UR9", 4250, -140, 1, 1],
		["UR10", 4330, -112, 0, 1], ["UR11", 4410, -112, 1, 1], ["UR12", 4490, -140, 0, 1],
		["UR13", 4570, -140, 1, 1], ["UR14", 4650, -112, 0, 1], ["UR15", 4730, -140, 1, 1],
		["UR16", 4810, -112, 0, 1],
		# Area 5 Arch
		["V1", 5140, -28, 0, 1], ["V2", 5200, -56, 1, 1], ["V3", 5260, -84, 0, 1],
		["V4", 5320, -112, 1, 1], ["V5", 5380, -140, 0, 1], ["V6", 5440, -112, 1, 1],
		["V7", 5500, -84, 0, 1], ["V8", 5560, -56, 1, 1], ["V9", 5620, -28, 0, 1],
		# Area 5 Gauntlet
		["V10", 5720, -64, 0, 4], ["V11", 5860, -92, 1, 4], ["V12", 6000, -64, 0, 3],
		["V13", 6140, -48, 1, 4], ["V14", 6280, -80, 0, 3], ["V15", 6420, -112, 1, 4],
		["V16", 6560, -80, 0, 2], ["V17", 6700, -48, 1, 3], ["V18", 6840, -80, 0, 4],
	]
	for p in plats:
		_add_platform(p[0], p[1], p[2], p[3], p[4])

	# Walls (unchanged)
	_add_wall("W1_Blue", 780, -70, 10, 140, 0)
	_add_wall("W1_Purple", 860, -70, 10, 140, 1)
	_add_wall("TowerBlock_Blue", 1500, -68, 10, 136, 0)
	_add_wall("TowerBlock_Purple", 1500, -68, 10, 136, 1)
	_add_wall("W3_Blue_Hang", 3900, -172, 10, 56, 0)
	_add_wall("W3_Purple_Hang", 4140, -172, 10, 56, 1)
	_add_wall("W5_Blue_1", 6040, -98, 10, 60, 0)
	_add_wall("W5_Purple_1", 6430, -146, 10, 60, 1)
	_add_wall("W5_Blue_2", 6820, -114, 10, 60, 0)

	# Spikes
	var spks := [
		# Area 1
		["P1_1_1", 120, 0, 2], ["P1_1_2", 134, 0, 2], ["P1_1_3", 148, 0, 2],
		["P1_2_1", 470, 0, 2], ["P1_2_2", 484, 0, 2],
		["P1_3_1", 720, 0, 0],
		# Area 2
		["L3_Spike", 1140, -88, 0], ["R3_Spike", 1760, -84, 1],
		["TowerTop_Spike", 1500, -144, 2],
		# Area 3
		["P3_1_1", 2250, 0, 0], ["P3_1_2", 2264, 0, 0], ["P3_1_3", 2278, 0, 0],
		["P3_2_1", 2450, 0, 0], ["P3_2_2", 2464, 0, 0],
		["P3_3_1", 2650, 0, 2],
		["P3_4_1", 2850, 0, 0], ["P3_4_2", 2864, 0, 0], ["P3_4_3", 2878, 0, 0],
		["P3_5_1", 3050, 0, 1], ["P3_5_2", 3064, 0, 1],
		["P3_6_1", 3200, 0, 0],
		["P3_7_1", 3320, 0, 1],
		# Area 4 Lower
		["LR2_Spike", 3688, -68, 0], ["LR3_Spike", 3818, -28, 1],
		["LR4_Spike", 3948, -64, 0], ["LR5_Spike", 4078, -36, 2],
		["LR6_Spike", 4208, -72, 0], ["LR7_Spike", 4338, -28, 1],
		["LR8_Spike", 4468, -64, 0], ["LR9_Spike", 4598, -40, 2],
		["LR10_Spike", 4728, -68, 0],
		# Area 4 Upper
		["UR4_Spike", 3850, -140, 0], ["UR9_Spike", 4250, -140, 1],
		["UR14_Spike", 4650, -112, 0],
		# Area 5
		["V11_Spike", 5920, -92, 0], ["V14_Spike", 6330, -80, 1],
		["V17_Spike", 6760, -48, 0],
		["P5_1_1", 5050, 0, 2], ["P5_1_2", 5064, 0, 2],
		["P5_2_1", 5250, 0, 0],
		["P5_3_1", 5450, 0, 2], ["P5_3_2", 5464, 0, 2], ["P5_3_3", 5478, 0, 2],
		["P5_4_1", 5600, 0, 1], ["P5_4_2", 5614, 0, 1],
		["P5_5_1", 6800, 0, 0],
		["P5_6_1", 6900, 0, 2], ["P5_6_2", 6914, 0, 2],
	]
	for s in spks:
		_add_spike(s[0], s[1], s[2], s[3])



func _spikes_match(dimension: int) -> bool:
	for spike in spikes:
		var expected := spike.kind == Spike.Kind.ALWAYS
		if dimension == DimensionPlatform.Dimension.BLUE:
			expected = expected or spike.kind == Spike.Kind.BLUE_ONLY
		else:
			expected = expected or spike.kind == Spike.Kind.PURPLE_ONLY
		if spike.is_active() != expected:
			return false
	return true


func _all_spikes_in_sync() -> bool:
	for spike in spikes:
		if spike.visual.visible != spike.is_active():
			return false
		if spike.collision_shape.disabled == spike.is_active():
			return false
	return true


func _has_no_physics(node: Node) -> bool:
	for child in node.get_children():
		if child is CollisionObject2D or child is CollisionShape2D:
			return false
		if not _has_no_physics(child):
			return false
	return true


func _wall_matches(wall: DimensionPlatform, solid: bool) -> bool:
	return (
		wall != null
		and wall.is_solid() == solid
		and wall.visual.visible == solid
		and bool(wall.call("is_outline_visible")) == not solid
	)


func _run_segment(label: String, from_x: float, from_top: float, target_left: float, target_right: float, target_top: float, shift_at_x := -1.0, walk_off := false, start_dim := -1, direction := 1) -> void:
	if start_dim >= 0:
		await ensure_dimension(start_dim)
	player.position = Vector2(from_x, from_top - PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	await wait_for_floor(30)
	var move_action := "move_right" if direction > 0 else "move_left"
	Input.action_press(move_action)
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
		if shift_at_x > 0.0 and not shifted:
			var reached := player.position.x >= shift_at_x if direction > 0 else player.position.x <= shift_at_x
			if reached:
				shifted = true
				Input.action_press("dimension_shift")
				await wait_ticks(3)
				Input.action_release("dimension_shift")
		if not left_ground and not player.is_on_floor():
			left_ground = true
		elif left_ground and player.is_on_floor():
			break
	Input.action_release(move_action)
	var landed := player.position
	var on_target: bool = (
		player.is_on_floor()
		and landed.x >= target_left - 4.0
		and landed.x <= target_right + 4.0
		and abs(landed.y - (target_top - PLAYER_HALF_HEIGHT)) < 1.0
	)
	check(on_target, label, "landed (%.1f, %.1f) after %d ticks" % [landed.x, landed.y, t])
	if shifted:
		await wait_ticks(20)


func _run_segment_multi(label: String, from_x: float, from_top: float, target_left: float, target_right: float, target_top: float, shifts: Array, walk_off := false, start_dim := -1, direction := 1) -> void:
	if start_dim >= 0:
		await ensure_dimension(start_dim)
	player.position = Vector2(from_x, from_top - PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	await wait_for_floor(30)
	var move_action := "move_right" if direction > 0 else "move_left"
	Input.action_press(move_action)
	if not walk_off:
		Input.action_press("jump")
		await wait_ticks(2)
		Input.action_release("jump")
	var next_shift := 0
	var left_ground := false
	var t := 0
	while t < 240:
		await get_tree().physics_frame
		t += 1
		if next_shift < shifts.size():
			var threshold: float = shifts[next_shift]
			var reached := player.position.x >= threshold if direction > 0 else player.position.x <= threshold
			if reached:
				Input.action_press("dimension_shift")
				await wait_ticks(3)
				Input.action_release("dimension_shift")
				next_shift += 1
		if not left_ground and not player.is_on_floor():
			left_ground = true
		elif left_ground and player.is_on_floor():
			break
	Input.action_release(move_action)
	var landed := player.position
	var on_target: bool = (
		player.is_on_floor()
		and landed.x >= target_left - 4.0
		and landed.x <= target_right + 4.0
		and abs(landed.y - (target_top - PLAYER_HALF_HEIGHT)) < 1.0
	)
	check(on_target, label, "landed (%.1f, %.1f) after %d ticks, shifts %d/%d" % [landed.x, landed.y, t, next_shift, shifts.size()])
	if next_shift > 0:
		await wait_ticks(20)


func _run_wall_check(label: String, start_x: float, start_dim: int, block_x: float, pass_x: float) -> void:
	await ensure_dimension(start_dim)
	player.position = Vector2(start_x, -PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	Input.action_press("move_right")
	await wait_ticks(30)
	Input.action_release("move_right")
	var blocked := player.position.x
	check(blocked < block_x, "%s blocks in its own dimension" % label, "x=%.1f" % blocked)
	await shift_dimension()
	Input.action_press("move_right")
	await wait_ticks(30)
	Input.action_release("move_right")
	var passed := player.position.x
	check(passed > pass_x, "%s is passable after the shift" % label, "x=%.1f" % passed)


func _run_barrier_check(label: String, start_x: float, start_dim: int, block_x: float) -> void:
	await ensure_dimension(start_dim)
	player.position = Vector2(start_x, -PLAYER_HALF_HEIGHT)
	player.velocity = Vector2.ZERO
	await wait_ticks(3)
	Input.action_press("move_right")
	await wait_ticks(40)
	Input.action_release("move_right")
	var first := player.position.x
	check(first < block_x, "%s blocks in its own dimension" % label, "x=%.1f" % first)
	Input.action_press("move_left")
	await wait_ticks(6)
	Input.action_release("move_left")
	await shift_dimension()
	check(manager.current_dimension != start_dim, "%s: the player can still shift away from the barrier" % label)
	Input.action_press("move_right")
	await wait_ticks(40)
	Input.action_release("move_right")
	var second := player.position.x
	check(second < block_x, "%s blocks in BOTH dimensions" % label, "x=%.1f" % second)


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: scene, spawn, camera, checkpoints, goal.
	# ------------------------------------------------------------------
	print("TEST: level 02 loads")
	await wait_ticks(2)
	check(level != null and level.name == "Level02", "level 02 scene is loaded", str(level.name if level != null else "<null>"))
	check(player != null, "the level has a player")
	check(player.position.x == SPAWN.x, "player spawns at the start x", "x=%.1f" % player.position.x)
	check(player.get_respawn_position() == SPAWN, "the level spawn point is (24, -20)", str(player.get_respawn_position()))
	await wait_for_floor()
	check(player.is_on_floor(), "player lands on the start ground", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "the level starts in BLUE")
	var camera := player.get_node_or_null("Camera2D") as Camera2D
	check(camera != null, "the level has a camera")
	if camera != null:
		check(
			camera.limit_left == -16 and camera.limit_top == -220 and camera.limit_right == 7016 and camera.limit_bottom == 90,
			"the camera is limited to the level bounds",
			"left=%d top=%d right=%d bottom=%d" % [camera.limit_left, camera.limit_top, camera.limit_right, camera.limit_bottom]
		)
	check(checkpoint1 != null and checkpoint1.position == CHECKPOINT1_POS, "Checkpoint 1 sits at (2120, -8)", str(checkpoint1.position if checkpoint1 != null else "<null>"))
	check(checkpoint2 != null and checkpoint2.position == CHECKPOINT2_POS, "Checkpoint 2 sits at (4920, -8)", str(checkpoint2.position if checkpoint2 != null else "<null>"))
	check(goal != null and goal.position == GOAL_POS, "the goal sits at (6900, -8)", str(goal.position if goal != null else "<null>"))
	check(get_tree().get_nodes_in_group("checkpoints").size() == 2, "the level has exactly two checkpoints")
	check(get_tree().get_nodes_in_group("goals").size() == 1, "the level has exactly one goal")

	# ------------------------------------------------------------------
	# TEST 2: platform/wall layout.
	# ------------------------------------------------------------------
	print("TEST: platform layout")
	var platforms := get_tree().get_nodes_in_group("dimension_platforms")
	check(platforms.size() == expected_platforms.size(), "level 02 has %d dimension platforms" % expected_platforms.size(), "found %d" % platforms.size())
	for platform in platforms:
		var expected: Array = expected_platforms.get(platform.name, [])
		if expected.is_empty():
			check(false, "platform %s is unexpected" % platform.name, str(platform.position))
			continue
		var expected_scale: float = expected[2]
		var ok: bool = (
			platform.position == expected[0]
			and int(platform.dimension_type) == int(expected[1])
			and is_equal_approx(platform.scale.x, expected_scale)
			and is_equal_approx(platform.scale.y, 1.0)
		)
		check(ok, "platform %s sits at %s as dimension %s scale x%s" % [platform.name, expected[0], expected[1], expected_scale], "%s / type %d / scale %s" % [platform.position, platform.dimension_type, platform.scale])

	for platform in platforms:
		var expected: Array = expected_platforms.get(platform.name, [])
		if expected.is_empty():
			continue
		var should: bool = int(expected[1]) == DimensionPlatform.Dimension.BLUE
		check(platform.is_solid() == should, "platform %s is %s in BLUE" % [platform.name, "solid" if should else "ghost"], str(platform.is_solid()))

	# ------------------------------------------------------------------
	# TEST 3: grounds, tower slabs, bounds, visual structure.
	# ------------------------------------------------------------------
	print("TEST: ground sections")
	for name in EXPECTED_GROUNDS:
		var node := level.get_node_or_null(name) as StaticBody2D
		var expected: Array = EXPECTED_GROUNDS[name]
		check(node != null, "ground %s exists" % name)
		if node == null:
			continue
		var shape := node.get_node("CollisionShape2D") as CollisionShape2D
		var rect := shape.shape as RectangleShape2D
		check(
			is_equal_approx(node.position.x, expected[0] + expected[1] * 0.5) and is_equal_approx(node.position.y, 30.0),
			"ground %s is centered at (%.1f, 30)" % [name, expected[0] + expected[1] * 0.5],
			str(node.position)
		)
		check(
			is_equal_approx(rect.size.x, expected[1]) and is_equal_approx(rect.size.y, 60.0),
			"ground %s is %s wide and 60 tall" % [name, expected[1]],
			str(rect.size)
		)
	check(level.get_node_or_null("G7") == null, "the old G7 ground is gone (Area 4 pit)")
	check(level.get_node_or_null("G10") == null, "the old G10 ground is gone (Zone 4 pit)")
	check(level.get_node_or_null("G10_Left") != null, "the shortened G10_Left approach exists")

	print("TEST: tower top and exit slabs")
	var tower_top := level.get_node_or_null("TowerTop") as StaticBody2D
	var tower_exit := level.get_node_or_null("TowerExit") as StaticBody2D
	check(tower_top != null and tower_top.position == Vector2(1470, -140), "the tower top slab is at (1470, -140)", str(tower_top.position if tower_top != null else "<null>"))
	check(tower_exit != null and tower_exit.position == Vector2(1912, -132), "the tower exit corridor is at (1912, -132)", str(tower_exit.position if tower_exit != null else "<null>"))
	if tower_top != null:
		var top_rect := (tower_top.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		check(is_equal_approx(top_rect.size.x, 428.0) and is_equal_approx(top_rect.size.y, 8.0), "the tower top slab is 428 x 8", str(top_rect.size))
	if tower_exit != null:
		var exit_rect := (tower_exit.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		check(is_equal_approx(exit_rect.size.x, 376.0) and is_equal_approx(exit_rect.size.y, 8.0), "the tower exit corridor is 376 x 8", str(exit_rect.size))

	var structure := level.get_node_or_null("Structure")
	check(structure != null and _has_no_physics(structure), "structural walls and ceiling are visual only (no collision)")

	print("TEST: level bounds")
	var all_inside := true
	var all_below_ceiling := true
	for platform in platforms:
		if platform.position.x < 0.0 or platform.position.x > 7000.0:
			all_inside = false
		if platform.position.y - 4.0 < -200.0:
			all_below_ceiling = false
	for wall_name in expected_walls:
		var wall_data: Array = expected_walls[wall_name]
		var wall_pos: Vector2 = wall_data[0]
		var wall_size: Vector2 = wall_data[1]
		if wall_pos.x < 0.0 or wall_pos.x > 7000.0:
			all_inside = false
		if wall_pos.y - wall_size.y * 0.5 < -200.0:
			all_below_ceiling = false
		if wall_pos.y + wall_size.y * 0.5 > 0.0:
			all_inside = false
	check(all_inside, "every platform and wall is inside the 0..7000 level bounds")
	check(all_below_ceiling, "no platform or wall crosses the ceiling at y=-200")

	# ------------------------------------------------------------------
	# TEST 4: dimension walls.
	# ------------------------------------------------------------------
	print("TEST: dimension walls")
	for wall_name in expected_walls:
		var wall := level.get_node_or_null(wall_name) as DimensionPlatform
		var expected: Array = expected_walls[wall_name]
		check(wall != null, "wall %s exists" % wall_name)
		if wall == null:
			continue
		check(wall.position == expected[0], "wall %s sits at %s" % [wall_name, expected[0]], str(wall.position))
		check(int(wall.dimension_type) == int(expected[2]), "wall %s belongs to dimension %d" % [wall_name, expected[2]], str(wall.dimension_type))
		var wall_rect := (wall.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		check(wall_rect.size == expected[1], "wall %s is %s" % [wall_name, expected[1]], str(wall_rect.size))
		check(_wall_matches(wall, int(expected[2]) == DimensionPlatform.Dimension.BLUE), "wall %s starts solid only in its own dimension" % wall_name)
	check(_wall_matches(level.get_node_or_null("W1_Blue") as DimensionPlatform, true), "W1_Blue is solid in BLUE")
	check(_wall_matches(level.get_node_or_null("W1_Purple") as DimensionPlatform, false), "W1_Purple is an outline in BLUE")
	check(_wall_matches(level.get_node_or_null("TowerBlock_Blue") as DimensionPlatform, true), "TowerBlock_Blue is solid in BLUE")
	check(_wall_matches(level.get_node_or_null("TowerBlock_Purple") as DimensionPlatform, false), "TowerBlock_Purple is an outline in BLUE")
	check(_wall_matches(level.get_node_or_null("W3_Blue_Hang") as DimensionPlatform, true), "W3_Blue_Hang is solid in BLUE")
	check(_wall_matches(level.get_node_or_null("W3_Purple_Hang") as DimensionPlatform, false), "W3_Purple_Hang is an outline in BLUE")
	check(_wall_matches(level.get_node_or_null("W5_Blue_1") as DimensionPlatform, true), "W5_Blue_1 is solid in BLUE")
	check(_wall_matches(level.get_node_or_null("W5_Purple_1") as DimensionPlatform, false), "W5_Purple_1 is an outline in BLUE")
	check(_wall_matches(level.get_node_or_null("W5_Blue_2") as DimensionPlatform, true), "W5_Blue_2 is solid in BLUE")

	# ------------------------------------------------------------------
	# TEST 5: spikes.
	# ------------------------------------------------------------------
	print("TEST: spikes")
	check(spikes.size() == expected_spikes.size(), "level 02 has %d spikes" % expected_spikes.size(), "found %d" % spikes.size())
	var purple := 0
	var blue := 0
	var always := 0
	for spike in spikes:
		match spike.kind:
			Spike.Kind.PURPLE_ONLY:
				purple += 1
			Spike.Kind.BLUE_ONLY:
				blue += 1
			Spike.Kind.ALWAYS:
				always += 1
	check(purple == 22 and blue == 10 and always == 16, "spikes are 22 PURPLE + 10 BLUE + 16 ALWAYS", "P%d B%d A%d" % [purple, blue, always])
	check(_spikes_match(DimensionPlatform.Dimension.BLUE), "in BLUE only BLUE_ONLY and ALWAYS spikes are active")
	check(_all_spikes_in_sync(), "spike visuals match their collision state in BLUE")
	for spike_name in expected_spikes:
		var spike := level.get_node_or_null(spike_name) as Spike
		var expected: Array = expected_spikes[spike_name]
		check(spike != null, "spike %s exists" % spike_name)
		if spike == null:
			continue
		check(spike.position == expected[0], "spike %s sits at %s" % [spike_name, expected[0]], str(spike.position))
		check(int(spike.kind) == int(expected[1]), "spike %s has kind %d" % [spike_name, expected[1]], str(spike.kind))

	# ------------------------------------------------------------------
	# TEST 6: five areas and both routes.
	# ------------------------------------------------------------------
	print("TEST: five areas and two routes")
	var area_spans := [[0.0, 900.0], [900.0, 2100.0], [2100.0, 3370.0], [3370.0, 4900.0], [4900.0, 7000.0]]
	var area_platform_counts := [7, 16, 15, 34, 21]
	var area_grounds := [["G1", "G2", "G3"], ["G4"], ["G5"], ["G6", "G8"], ["G9", "G10_Left", "G11"]]
	for i in 5:
		var span: Array = area_spans[i]
		var count := 0
		for platform in platforms:
			var in_span: bool = platform.position.x >= span[0] and platform.position.x < span[1]
			if i == 4:
				in_span = platform.position.x >= span[0] and platform.position.x <= span[1]
			if in_span:
				count += 1
		check(count == area_platform_counts[i], "area %d has %d platforms" % [i + 1, area_platform_counts[i]], "found %d" % count)
		var ground_ok := true
		for ground_name in area_grounds[i]:
			ground_ok = ground_ok and level.get_node_or_null(ground_name) != null
		check(ground_ok, "area %d has its floor sections" % (i + 1), str(area_grounds[i]))

	check(level.get_node_or_null("L1") != null and level.get_node_or_null("L5") != null and level.get_node_or_null("R1") != null and level.get_node_or_null("R5") != null, "area 2 has left and right climbing routes")
	check(level.get_node_or_null("TowerTop") != null and level.get_node_or_null("TowerExit") != null, "area 2 routes meet on the tower top and exit corridor")
	check(level.get_node_or_null("U1") != null and level.get_node_or_null("U12") != null and level.get_node_or_null("G5") != null, "area 3 has an upper platform route and a lower floor route")
	check(level.get_node_or_null("LR1") != null and level.get_node_or_null("LR11") != null, "area 4 has the lower wide-platform route")
	check(level.get_node_or_null("UL1") != null and level.get_node_or_null("UR1") != null and level.get_node_or_null("UR16") != null, "area 4 has the upper small-platform route")
	check(level.get_node_or_null("V1") != null and level.get_node_or_null("V18") != null and level.get_node_or_null("G10_Left") != null, "area 5 has the arch and the gauntlet over the pit")
	check(checkpoint2.position.x > 4800.0 and checkpoint2.position.x < 4950.0, "Checkpoint 2 is on the rejoin platform", str(checkpoint2.position))
	check(checkpoint2.position.x > 4900.0, "Checkpoint 2 is after the Area 4 boundary", str(checkpoint2.position.x))
	check(checkpoint1.position.x > 2100.0 and checkpoint1.position.x < 2200.0, "Checkpoint 1 is after the tower exit", str(checkpoint1.position))

	# ------------------------------------------------------------------
	# TEST 7: PURPLE state flips platforms and spikes.
	# ------------------------------------------------------------------
	print("TEST: PURPLE state")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "shifting turns the world PURPLE")
	for platform in platforms:
		var expected: Array = expected_platforms.get(platform.name, [])
		if expected.is_empty():
			continue
		var should: bool = int(expected[1]) == DimensionPlatform.Dimension.PURPLE
		check(platform.is_solid() == should, "platform %s is %s in PURPLE" % [platform.name, "solid" if should else "ghost"], str(platform.is_solid()))
	for wall_name in expected_walls:
		var wall := level.get_node_or_null(wall_name) as DimensionPlatform
		var expected: Array = expected_walls[wall_name]
		check(_wall_matches(wall, int(expected[2]) == DimensionPlatform.Dimension.PURPLE), "wall %s follows the PURPLE state" % wall_name)
	check(_spikes_match(DimensionPlatform.Dimension.PURPLE), "in PURPLE the PURPLE and ALWAYS spikes are active")
	check(_all_spikes_in_sync(), "spike visuals match their collision state in PURPLE")
	await shift_dimension()
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "shifting again returns to BLUE")

	# ------------------------------------------------------------------
	# TEST 8: Zone 1 route and wall-phase.
	# ------------------------------------------------------------------
	print("TEST: zone 1 route")
	await _run_segment("zone 1: G1 -> A1", 190.0, 0.0, 234.0, 266.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: A1 -> A2 (shift PURPLE)", 250.0, -32.0, 314.0, 346.0, -60.0, 290.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: A2 -> A3 (shift BLUE)", 330.0, -60.0, 394.0, 426.0, -88.0, 370.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 1: A3 -> A4 (shift PURPLE)", 410.0, -88.0, 474.0, 506.0, -116.0, 450.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: A4 -> A5 (shift BLUE)", 490.0, -116.0, 538.0, 602.0, -44.0, 530.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 1: A5 -> G3 (jump)", 595.0, -44.0, 680.0, 900.0, 0.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: jump G1 spike group", 90.0, 0.0, 0.0, 220.0, 0.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: jump G2 spike group", 430.0, 0.0, 360.0, 520.0, 0.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 1: jump G3 spike", 690.0, 0.0, 680.0, 900.0, 0.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_wall_check("W1_Blue", 740.0, DimensionPlatform.Dimension.BLUE, 775.0, 790.0)
	await _run_wall_check("W1_Purple", 820.0, DimensionPlatform.Dimension.PURPLE, 855.0, 870.0)

	# ------------------------------------------------------------------
	# TEST 9: Zone 2 left/right tower routes and the lower block.
	# ------------------------------------------------------------------
	print("TEST: zone 2 left route")
	await _run_segment("zone 2L: G4 -> L1", 950.0, 0.0, 984.0, 1016.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2L: L1 -> L2 (shift PURPLE)", 1000.0, -32.0, 1054.0, 1086.0, -64.0, 1038.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2L: L2 -> L3 (shift BLUE)", 1070.0, -64.0, 1124.0, 1156.0, -96.0, 1108.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 2L: L3 -> L4 (shift PURPLE)", 1140.0, -96.0, 1194.0, 1226.0, -128.0, 1178.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2L: L4 -> L5 (shift BLUE)", 1210.0, -128.0, 1264.0, 1296.0, -160.0, 1248.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 2L: L5 -> L6 (no shift)", 1305.0, -160.0, 1266.0, 1394.0, -154.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2L: L6 -> L7 (no shift)", 1360.0, -154.0, 1414.0, 1446.0, -152.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2L: L7 -> tower top (walk)", 1430.0, -152.0, 1256.0, 1684.0, -144.0, -1.0, true, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 2: tower top -> tower exit", 1680.0, -144.0, 1724.0, 2100.0, -136.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)

	print("TEST: zone 2 right route")
	await _run_segment("zone 2R: G4 -> R1 (leftwards)", 1950.0, 0.0, 1884.0, 1916.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, -1)
	await _run_segment("zone 2R: R1 -> R2 (leftwards, shift PURPLE)", 1900.0, -32.0, 1814.0, 1846.0, -64.0, 1862.0, false, DimensionPlatform.Dimension.BLUE, -1)
	await _run_segment("zone 2R: R2 -> R3 (leftwards, shift BLUE)", 1830.0, -64.0, 1744.0, 1776.0, -96.0, 1798.0, false, DimensionPlatform.Dimension.PURPLE, -1)
	await _run_segment("zone 2R: R3 -> R4 (leftwards, shift PURPLE)", 1760.0, -96.0, 1674.0, 1706.0, -128.0, 1720.0, false, DimensionPlatform.Dimension.BLUE, -1)
	await _run_segment("zone 2R: R4 -> R5 (leftwards, shift BLUE)", 1690.0, -128.0, 1588.0, 1652.0, -160.0, 1650.0, false, DimensionPlatform.Dimension.PURPLE, -1)
	await _run_segment("zone 2R: R5 -> R6 (leftwards, no shift)", 1620.0, -160.0, 1486.0, 1614.0, -154.0, -1.0, false, DimensionPlatform.Dimension.BLUE, -1)
	await _run_segment("zone 2R: R6 -> R7 (leftwards, no shift)", 1550.0, -154.0, 1464.0, 1496.0, -152.0, -1.0, false, DimensionPlatform.Dimension.BLUE, -1)
	pass  # R7 -> tower top -> tower exit: walk right (manual verification needed)
	await _run_segment("zone 2: tower top -> tower exit", 1680.0, -144.0, 1724.0, 2100.0, -136.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_barrier_check("TowerBlock", 1470.0, DimensionPlatform.Dimension.BLUE, 1495.0)
	await _run_segment("zone 2: tower exit -> G5 / Checkpoint 1", 2080.0, -136.0, 2100.0, 3400.0, 0.0, -1.0, true, DimensionPlatform.Dimension.BLUE, 1)

	# ------------------------------------------------------------------
	# TEST 10: Zone 3 entry (tower drop, U route, P3 floor route).
	# ------------------------------------------------------------------
	print("TEST: zone 3 upper entry route")
	await _run_segment("zone 3U: tower exit -> U1 (jump)", 2090.0, -136.0, 2144.0, 2176.0, -152.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U1 -> U2 (drop, shift PURPLE)", 2160.0, -152.0, 2194.0, 2226.0, -124.0, 2184.0, true, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U2 -> U3 (drop, shift BLUE)", 2210.0, -124.0, 2244.0, 2276.0, -96.0, 2234.0, true, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U3 -> U4 (drop, shift PURPLE)", 2260.0, -96.0, 2294.0, 2326.0, -68.0, 2284.0, true, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U4 -> U5 (drop, shift BLUE)", 2310.0, -68.0, 2344.0, 2376.0, -40.0, 2334.0, true, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U5 -> U6 (shift PURPLE)", 2360.0, -40.0, 2408.0, 2472.0, -64.0, 2384.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U6 -> U7 (shift BLUE)", 2440.0, -64.0, 2504.0, 2536.0, -92.0, 2470.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U7 -> U8 (shift PURPLE)", 2520.0, -92.0, 2568.0, 2632.0, -64.0, 2550.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U8 -> U9 (shift BLUE)", 2600.0, -64.0, 2664.0, 2696.0, -92.0, 2630.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U9 -> U10 (shift PURPLE)", 2680.0, -92.0, 2728.0, 2792.0, -60.0, 2710.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U10 -> U11 (shift BLUE)", 2760.0, -60.0, 2824.0, 2856.0, -88.0, 2790.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U11 -> U12 (shift PURPLE)", 2840.0, -88.0, 2872.0, 2968.0, -52.0, 2860.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U12 -> U13 (shift BLUE)", 2920.0, -52.0, 2984.0, 3016.0, -80.0, 2950.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U13 -> U14 (shift PURPLE)", 3000.0, -80.0, 3048.0, 3112.0, -48.0, 3030.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3U: U14 -> U15 (shift BLUE)", 3080.0, -48.0, 3144.0, 3176.0, -76.0, 3110.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3U: U15 -> G5 (walk off)", 3160.0, -76.0, 2100.0, 3400.0, 0.0, -1.0, true, DimensionPlatform.Dimension.BLUE, 1)

	print("TEST: zone 3 lower P3 route")
	for s in [2250.0, 2450.0, 2650.0, 2850.0, 3050.0, 3200.0]:
		await _run_segment("zone 3L: jump P3 spikes at %d" % int(s), s - 20.0, 0.0, 2100.0, 3400.0, 0.0, -1.0, false, DimensionPlatform.Dimension.PURPLE, 1)

	# ------------------------------------------------------------------
	# TEST 11: Zone 3 lower risk/reward route.
	# ------------------------------------------------------------------
	print("TEST: zone 3 lower wide-platform route")
	await _run_segment("zone 3 lower: G6 -> LR1", 3410.0, 0.0, 3436.0, 3564.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR1 -> LR2 (shift PURPLE)", 3500.0, -32.0, 3572.0, 3668.0, -72.0, 3540.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR2 -> LR3 (spike, shift BLUE)", 3620.0, -72.0, 3718.0, 3782.0, -32.0, 3670.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 lower: LR3 -> LR4 (spike, shift PURPLE)", 3750.0, -32.0, 3816.0, 3944.0, -68.0, 3808.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR4 -> LR5 (spike, shift BLUE)", 3880.0, -68.0, 3968.0, 4032.0, -40.0, 3938.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 lower: LR5 -> LR6 (spike, shift PURPLE)", 4000.0, -40.0, 4108.0, 4172.0, -76.0, 4068.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR6 -> LR7 (spike, shift BLUE)", 4140.0, -76.0, 4196.0, 4324.0, -32.0, 4198.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 lower: LR7 -> LR8 (spike, shift PURPLE)", 4260.0, -32.0, 4368.0, 4432.0, -68.0, 4328.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR8 -> LR9 (spike, shift BLUE)", 4400.0, -68.0, 4498.0, 4562.0, -44.0, 4458.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 lower: LR9 -> LR10 (shift PURPLE)", 4530.0, -44.0, 4596.0, 4724.0, -72.0, 4600.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 lower: LR10 -> LR11 (shift BLUE)", 4660.0, -72.0, 4768.0, 4832.0, -32.0, 4710.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 lower: LR11 -> G8 / Checkpoint 2 (walk off)", 4800.0, -32.0, 4800.0, 4950.0, 0.0, -1.0, true, DimensionPlatform.Dimension.BLUE, 1)

	# ------------------------------------------------------------------
	# TEST 12: Zone 3 upper small-platform route, hanging walls and spikes.
	# ------------------------------------------------------------------
	print("TEST: zone 3 upper small-platform route")
	await _run_segment("zone 3 upper: G5 -> UL1", 3335.0, 0.0, 3364.0, 3396.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UL1 -> UL2 (shift PURPLE)", 3375.0, -32.0, 3404.0, 3436.0, -60.0, 3390.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UL2 -> UL3 (shift BLUE)", 3415.0, -60.0, 3444.0, 3476.0, -88.0, 3430.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UL3 -> UL4 (shift PURPLE)", 3455.0, -88.0, 3484.0, 3516.0, -116.0, 3470.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UL4 -> UR1 (shift BLUE)", 3495.0, -116.0, 3534.0, 3566.0, -152.0, 3510.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR1 -> UR2 (shift PURPLE)", 3550.0, -152.0, 3594.0, 3626.0, -152.0, 3565.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR2 -> UR3 (shift BLUE)", 3620.0, -152.0, 3674.0, 3706.0, -116.0, 3630.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR3 -> UR4 (spike, shift PURPLE)", 3700.0, -116.0, 3754.0, 3786.0, -116.0, 3710.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR4 -> UR5 (spike, shift BLUE)", 3764.0, -116.0, 3834.0, 3866.0, -116.0, 3790.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR5 -> UR6 (BLUE hanging wall, shift PURPLE)", 3860.0, -116.0, 3914.0, 3946.0, -144.0, 3880.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR6 -> UR7 (shift BLUE)", 3940.0, -144.0, 3994.0, 4026.0, -144.0, 3950.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR7 -> UR8 (shift PURPLE)", 4020.0, -144.0, 4074.0, 4106.0, -144.0, 4030.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR8 -> UR9 (PURPLE hanging wall, shift BLUE)", 4100.0, -144.0, 4154.0, 4186.0, -116.0, 4120.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR9 -> UR10 (spike, shift PURPLE)", 4166.0, -116.0, 4234.0, 4266.0, -116.0, 4190.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR10 -> UR11 (shift BLUE)", 4260.0, -116.0, 4314.0, 4346.0, -116.0, 4270.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR11 -> UR12 (shift PURPLE)", 4340.0, -116.0, 4394.0, 4426.0, -144.0, 4350.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR12 -> UR13 (shift BLUE)", 4420.0, -144.0, 4474.0, 4506.0, -144.0, 4430.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR13 -> UR14 (spike, shift PURPLE)", 4500.0, -144.0, 4554.0, 4586.0, -144.0, 4510.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR14 -> UR15 (spike, shift BLUE)", 4560.0, -144.0, 4634.0, 4666.0, -116.0, 4570.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 3 upper: UR15 -> UR16", 4660.0, -116.0, 4714.0, 4746.0, -116.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 3 upper: UR16 -> LR11 (drop)", 4730.0, -116.0, 4736.0, 4864.0, -32.0, -1.0, true, DimensionPlatform.Dimension.BLUE, 1)

	# ------------------------------------------------------------------
	# TEST 13: Zone 4 arch (V1..V9) and gauntlet (V10..V18).
	# ------------------------------------------------------------------
	print("TEST: zone 4 arch")
	await _run_segment("zone 4: G9 -> V1", 5080.0, 0.0, 5124.0, 5156.0, -32.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V1 -> V2 (shift PURPLE)", 5140.0, -32.0, 5184.0, 5216.0, -60.0, 5164.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V2 -> V3 (shift BLUE)", 5200.0, -60.0, 5244.0, 5276.0, -88.0, 5224.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V3 -> V4 (shift PURPLE)", 5260.0, -88.0, 5304.0, 5336.0, -116.0, 5284.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V4 -> V5 (shift BLUE)", 5320.0, -116.0, 5364.0, 5396.0, -144.0, 5344.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V5 -> V6 (drop, shift PURPLE)", 5380.0, -144.0, 5424.0, 5456.0, -116.0, 5404.0, true, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V6 -> V7 (drop, shift BLUE)", 5440.0, -116.0, 5484.0, 5516.0, -88.0, 5464.0, true, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V7 -> V8 (drop, shift PURPLE)", 5500.0, -88.0, 5544.0, 5576.0, -60.0, 5524.0, true, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V8 -> V9 (drop, shift BLUE)", 5560.0, -60.0, 5604.0, 5636.0, -32.0, 5584.0, true, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V9 -> V10", 5620.0, -32.0, 5656.0, 5784.0, -68.0, -1.0, false, DimensionPlatform.Dimension.BLUE, 1)

	print("TEST: zone 4 gauntlet")
	await _run_segment("zone 4: V10 -> V11 (spike, shift PURPLE)", 5770.0, -68.0, 5786.0, 5914.0, -96.0, 5780.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V11 -> V12 (spike, shift BLUE)", 5890.0, -96.0, 5916.0, 6044.0, -68.0, 5910.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V12 -> V13 (W5_Blue_1, shift PURPLE)", 6000.0, -68.0, 6046.0, 6174.0, -52.0, 6010.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V13 -> V14 (shift BLUE)", 6160.0, -52.0, 6176.0, 6304.0, -84.0, 6170.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V14 -> V15 (spike, shift PURPLE)", 6280.0, -84.0, 6306.0, 6434.0, -116.0, 6295.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V15 -> V16 (W5_Purple_1, shift BLUE)", 6390.0, -116.0, 6436.0, 6564.0, -84.0, 6400.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V16 -> V17 (shift PURPLE)", 6550.0, -84.0, 6566.0, 6694.0, -52.0, 6560.0, false, DimensionPlatform.Dimension.BLUE, 1)
	await _run_segment("zone 4: V17 -> V18 (spike, shift BLUE)", 6660.0, -52.0, 6696.0, 6824.0, -84.0, 6685.0, false, DimensionPlatform.Dimension.PURPLE, 1)
	await _run_segment("zone 4: V18 -> G11 (W5_Blue_2, shift PURPLE)", 6770.0, -84.0, 6780.0, 7000.0, 0.0, 6790.0, false, DimensionPlatform.Dimension.BLUE, 1)

	# ------------------------------------------------------------------
	# TEST 14: spike kills and dimension rules.
	# ------------------------------------------------------------------
	print("TEST: spike kills")
	await _restart_level()
	await ensure_dimension(DimensionPlatform.Dimension.PURPLE)
	var kills_before := respawn_count
	player.position = Vector2(2250, -7)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "a PURPLE spike kills the player in PURPLE")
	check(player.position.x == SPAWN.x and player.position.y > SPAWN.y - 0.5, "the player respawns at the level spawn before a checkpoint", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "respawn resets the dimension to BLUE")
	check(_wall_matches(level.get_node_or_null("W5_Blue_1") as DimensionPlatform, true), "respawn restores W5_Blue_1 to solid BLUE")
	check(_wall_matches(level.get_node_or_null("W5_Purple_1") as DimensionPlatform, false), "respawn restores W5_Purple_1 to a BLUE outline")
	await wait_ticks(20)
	await wait_for_floor()

	await ensure_dimension(DimensionPlatform.Dimension.BLUE)
	kills_before = respawn_count
	player.position = Vector2(120, -7)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "an ALWAYS spike kills the player in BLUE")
	check(player.position.x == SPAWN.x, "the player respawns at the spawn again", str(player.position))
	await wait_ticks(20)
	await wait_for_floor()

	await ensure_dimension(DimensionPlatform.Dimension.BLUE)
	kills_before = respawn_count
	player.position = Vector2(3320, -7)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "a BLUE_ONLY spike kills the player in BLUE")
	check(player.position.x == SPAWN.x, "the player respawns at the spawn after the BLUE spike", str(player.position))
	await wait_ticks(20)
	await wait_for_floor()

	await ensure_dimension(DimensionPlatform.Dimension.PURPLE)
	kills_before = respawn_count
	player.position = Vector2(3320, -7)
	player.velocity = Vector2.ZERO
	await wait_ticks(20)
	check(respawn_count == kills_before, "a BLUE_ONLY spike is inactive in PURPLE")
	check(player.position.x == 3320.0, "the player stands safely on the BLUE_ONLY spike in PURPLE", str(player.position))

	# ------------------------------------------------------------------
	# TEST 15: checkpoint activation and respawn.
	# ------------------------------------------------------------------
	print("TEST: checkpoint respawn")
	await _restart_level()
	await drop_player_at(CHECKPOINT1_POS.x)
	check(checkpoint1.is_active, "Checkpoint 1 activates when the player touches it")
	check(player.get_respawn_position() == CHECKPOINT1_POS, "Checkpoint 1 becomes the respawn point", str(player.get_respawn_position()))
	await ensure_dimension(DimensionPlatform.Dimension.PURPLE)
	kills_before = respawn_count
	player.position = Vector2(2250, -7)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "the spike kills the player after Checkpoint 1")
	check(player.position.x == CHECKPOINT1_POS.x and player.position.y > CHECKPOINT1_POS.y - 0.5, "the player respawns at Checkpoint 1", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "Checkpoint 1 respawn resets the dimension to BLUE")
	await wait_ticks(20)
	await wait_for_floor()

	await drop_player_at(CHECKPOINT2_POS.x)
	check(checkpoint2.is_active, "Checkpoint 2 activates when the player touches it")
	check(player.get_respawn_position() == CHECKPOINT2_POS, "Checkpoint 2 becomes the respawn point", str(player.get_respawn_position()))
	await ensure_dimension(DimensionPlatform.Dimension.PURPLE)
	kills_before = respawn_count
	player.position = Vector2(2250, -7)
	player.velocity = Vector2.ZERO
	await wait_for_respawn(kills_before)
	check(respawn_count == kills_before + 1, "the spike kills the player after Checkpoint 2")
	check(player.position.x == CHECKPOINT2_POS.x and player.position.y > CHECKPOINT2_POS.y - 0.5, "the player respawns at Checkpoint 2", str(player.position))
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "Checkpoint 2 respawn resets the dimension to BLUE")
	await wait_ticks(20)
	await wait_for_floor()

	# ------------------------------------------------------------------
	# TEST 16: pause and restart.
	# ------------------------------------------------------------------
	print("TEST: pause and restart")
	var pause_menu := game.get_node("PauseMenu") as PauseMenu
	Input.action_press("pause")
	await wait_ticks(2)
	Input.action_release("pause")
	check(get_tree().paused, "Escape pauses the game")
	check(pause_menu.visible, "the pause menu is visible")
	Input.action_press("pause")
	await wait_ticks(2)
	Input.action_release("pause")
	check(not get_tree().paused, "Escape resumes the game")
	check(not pause_menu.visible, "the pause menu is hidden after resuming")
	await _restart_level()
	check(player.position.x == SPAWN.x, "restart puts the player back at the spawn", "x=%.1f" % player.position.x)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "restart resets the dimension to BLUE")
	check(not checkpoint1.is_active, "restart resets Checkpoint 1")
	check(not checkpoint2.is_active, "restart resets Checkpoint 2")
	check(not goal.is_reached, "restart clears the goal")
	check(_wall_matches(level.get_node_or_null("W5_Blue_1") as DimensionPlatform, true), "restart restores the BLUE wall")
	check(_wall_matches(level.get_node_or_null("W5_Purple_1") as DimensionPlatform, false), "restart restores the PURPLE wall outline")

	# ------------------------------------------------------------------
	# TEST 17: full scripted run from the spawn to the goal.
	# ------------------------------------------------------------------
	print("TEST: full run")
	await _run_full_level()


func _run_full_level() -> void:
	await _restart_level()
	check(player.position.x == SPAWN.x, "full run starts at the spawn", "x=%.1f" % player.position.x)
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "full run starts in BLUE")
	var actions := [
		# Zone 1
		[100.0, "jump"], [210.0, "jump"], [290.0, "jump"], [440.0, "jump"], [500.0, "jump"],
		[615.0, "jump"], [700.0, "jump"], [750.0, "shift"], [830.0, "shift"],
		# Zone 2 left tower
		[950.0, "jump"], [1000.0, "jump"], [1024.0, "shift"], [1060.0, "jump"], [1084.0, "shift"],
		[1120.0, "jump"], [1144.0, "shift"], [1180.0, "jump"], [1204.0, "shift"], [1240.0, "jump"],
		[1670.0, "jump"],
		# Zone 3 ground entry and fork
		[3280.0, "jump"], [3410.0, "jump"],
		# Zone 3 lower route
		[3520.0, "jump"], [3560.0, "shift"], [3650.0, "jump"], [3678.0, "shift"],
		[3780.0, "jump"], [3808.0, "shift"], [3910.0, "jump"], [3938.0, "shift"],
		[4040.0, "jump"], [4068.0, "shift"], [4170.0, "jump"], [4198.0, "shift"],
		[4300.0, "jump"], [4328.0, "shift"], [4430.0, "jump"], [4458.0, "shift"],
		[4560.0, "jump"], [4600.0, "shift"], [4690.0, "jump"], [4730.0, "shift"],
		# Zone 4 arch
		[5080.0, "jump"], [5140.0, "jump"], [5164.0, "shift"], [5200.0, "jump"], [5224.0, "shift"],
		[5260.0, "jump"], [5284.0, "shift"], [5320.0, "jump"], [5344.0, "shift"],
		[5404.0, "shift"], [5464.0, "shift"], [5524.0, "shift"], [5584.0, "shift"],
		[5620.0, "jump"],
		# Zone 4 gauntlet
		[5770.0, "jump"], [5786.0, "shift"], [5890.0, "jump"], [5910.0, "shift"],
		[6000.0, "jump"], [6010.0, "shift"], [6160.0, "jump"], [6170.0, "shift"],
		[6280.0, "jump"], [6295.0, "shift"], [6390.0, "jump"], [6400.0, "shift"],
		[6550.0, "jump"], [6560.0, "shift"], [6660.0, "jump"], [6685.0, "shift"],
		[6770.0, "jump"], [6790.0, "shift"],
	]
	Input.action_press("move_right")
	var next := 0
	var t := 0
	while next < actions.size() and t < 4000 and victory_count == 0:
		await get_tree().physics_frame
		t += 1
		if next >= actions.size():
			break
		var action: Array = actions[next]
		var reached: bool = player.position.x >= action[0]
		if action[1] == "jump":
			if reached and player.is_on_floor():
				Input.action_press("jump")
				await wait_ticks(2)
				Input.action_release("jump")
				next += 1
		else:
			if reached:
				var dim_before := manager.current_dimension
				Input.action_press("dimension_shift")
				await wait_ticks(3)
				Input.action_release("dimension_shift")
				next += 1
	var extra := 0
	while victory_count == 0 and extra < 300:
		await get_tree().physics_frame
		extra += 1
	Input.action_release("move_right")
	check(victory_count >= 1, "the full run reaches the goal and triggers victory", "x=%.1f t=%d" % [player.position.x, t])
	check(goal.is_reached, "the goal is marked reached")
	check(player.position.x > 6800.0, "the player finishes in Area 5", "x=%.1f" % player.position.x)
	check(get_tree().paused, "victory pauses the game")
	var victory_screen := game.get_node("VictoryScreen") as VictoryScreen
	check(victory_screen.visible, "the victory screen is visible")
