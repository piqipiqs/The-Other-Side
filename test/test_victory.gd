extends Node
## TEMPORARY Phase 6B-2 test: boots the real GameManager + DimensionManager
## stack with Level 01 (which has a Goal at the end), then checks victory:
## goal triggering, the victory screen, input blocking while victory is
## active, and Continue clearing the state safely.

var game: GameManager
var player: CharacterBody2D
var manager: DimensionManager
var menu: PauseMenu
var victory: VictoryScreen
var goal: Goal
var victory_count := 0
var checks := 0
var failures := 0


func _ready() -> void:
	# The GameManager (this node's parent) loads the level inside its own
	# _ready, which runs AFTER this driver's _ready -- so wait one physics
	# frame before looking for the player and the goal.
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
	while player.is_on_floor() == false and t < cap:
		await get_tree().physics_frame
		t += 1


func wait_for_goal(cap := 120) -> void:
	var t := 0
	while goal != null and not goal.is_reached and t < cap:
		await get_tree().physics_frame
		t += 1


func _refresh_refs() -> void:
	## Fresh lookups (the level loads after this driver enters the tree).
	game = get_parent() as GameManager
	player = get_tree().get_first_node_in_group("player")
	manager = game.get_node("DimensionManager") as DimensionManager
	menu = game.get_node("PauseMenu") as PauseMenu
	victory = game.get_node("VictoryScreen") as VictoryScreen
	goal = get_tree().get_first_node_in_group("goals") as Goal


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: startup -- Level 01 has a goal, and nothing is triggered.
	# ------------------------------------------------------------------
	print("TEST: startup")
	await wait_ticks(2)
	await wait_for_floor()
	check(player != null and player.is_on_floor(), "player spawns and lands on the start ground")
	check(goal != null and not goal.is_reached, "level 1 has an unreached goal at the end")
	check(not victory.visible, "victory screen starts hidden")
	check(not get_tree().paused, "game starts unpaused")
	check(victory_count == 0, "no victory triggered at startup")

	# ------------------------------------------------------------------
	# TEST 2: non-player bodies entering the goal do NOT trigger victory.
	# ------------------------------------------------------------------
	print("TEST: non-player bodies cannot trigger victory")
	var box := StaticBody2D.new()
	var box_shape := CollisionShape2D.new()
	var box_rect := RectangleShape2D.new()
	box_rect.size = Vector2(8, 14)
	box_shape.shape = box_rect
	box.add_child(box_shape)
	box.position = Vector2(940, -10)  # right inside the goal's detection area
	player.get_parent().add_child(box)
	await wait_ticks(3)
	check(not goal.is_reached and victory_count == 0 and not victory.visible, "a static body inside the goal does not trigger victory")
	box.queue_free()

	# ------------------------------------------------------------------
	# TEST 3: the player entering the goal triggers victory.
	# ------------------------------------------------------------------
	print("TEST: player reaches the goal")
	player.position = Vector2(940, -40)  # drop onto the goal from above
	player.velocity = Vector2.ZERO
	await wait_for_goal()
	check(goal.is_reached, "the goal is reached when the player enters it")
	check(victory_count == 1, "victory triggered exactly once")
	check(get_tree().paused, "victory pauses the game")
	check(victory.visible, "the victory screen is shown")
	check(not menu.visible, "the pause menu did not open on victory")

	# ------------------------------------------------------------------
	# TEST 4: gameplay is frozen -- no movement during victory.
	# ------------------------------------------------------------------
	print("TEST: player cannot move during victory")
	var x_before := player.position.x
	Input.action_press("move_right")
	await wait_ticks(6)
	Input.action_release("move_right")
	check(player.velocity.x == 0.0 and player.position.x == x_before, "player cannot move while victory is active", "vx=%.1f, dx=%.1f" % [player.velocity.x, player.position.x - x_before])

	# ------------------------------------------------------------------
	# TEST 5: no dimension switching during victory.
	# ------------------------------------------------------------------
	print("TEST: player cannot switch dimensions during victory")
	Input.action_press("dimension_shift")
	await wait_ticks(3)
	Input.action_release("dimension_shift")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "dimension stays BLUE while victory is active")

	# ------------------------------------------------------------------
	# TEST 6: Escape cannot resume gameplay during victory.
	# ------------------------------------------------------------------
	print("TEST: Escape cannot resume during victory")
	Input.action_press("pause")
	await wait_ticks(3)
	Input.action_release("pause")
	check(get_tree().paused, "Escape does not unpause during victory")
	check(victory.visible, "the victory screen stays up after Escape")
	check(not menu.visible, "the pause menu stays hidden after Escape")

	# ------------------------------------------------------------------
	# TEST 7: R cannot restart the level during victory.
	# ------------------------------------------------------------------
	print("TEST: R cannot restart during victory")
	var player_id := player.get_instance_id()
	Input.action_press("restart")
	await wait_ticks(4)
	Input.action_release("restart")
	player = get_tree().get_first_node_in_group("player")
	check(player != null and player.get_instance_id() == player_id, "R does not reload the level during victory")
	check(get_tree().paused and victory.visible, "victory state untouched by R")

	# ------------------------------------------------------------------
	# TEST 8: the victory UI stays interactive while the game is paused.
	# ------------------------------------------------------------------
	print("TEST: victory screen interactive while paused")
	check(victory.can_process(), "the victory screen runs while the game is paused")
	check((victory.get_node("%ContinueButton") as Button).can_process(), "the Continue button runs while the game is paused")

	# ------------------------------------------------------------------
	# TEST 9: Continue clears the victory state safely.
	# ------------------------------------------------------------------
	print("TEST: Continue exits the victory state")
	(victory.get_node("%ContinueButton") as Button).pressed.emit()
	await wait_ticks(2)
	check(not get_tree().paused, "Continue unpauses the game")
	check(not victory.visible, "the victory screen hides on Continue")
	check(victory_count == 1, "Continue does not re-trigger victory")
	await wait_for_floor()
	var x_resumed := player.position.x
	Input.action_press("move_right")
	await wait_ticks(6)
	Input.action_release("move_right")
	check(player.velocity.x == 100.0 and player.position.x > x_resumed + 1.0, "player moves again after Continue", "x=%.1f" % player.position.x)
	await wait_ticks(3)

	# ------------------------------------------------------------------
	# TEST 10: the goal cannot trigger victory a second time.
	# ------------------------------------------------------------------
	print("TEST: goal fires only once")
	player.position = Vector2(940, -40)  # re-enter the goal area
	player.velocity = Vector2.ZERO
	await wait_for_floor()
	check(player.is_on_floor(), "player safely re-enters the goal area and lands", "x=%.1f" % player.position.x)
	check(victory_count == 1 and not victory.visible and not get_tree().paused, "re-entering the goal does not trigger victory again")
