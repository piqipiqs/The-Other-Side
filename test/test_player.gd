extends Node
## TEMPORARY automated test driver for Phase 2 player movement.
## Simulates key presses and inspects physics state per tick, prints PASS/FAIL, then quits.
##
## Engine timing note (Godot 4.4): Input.action_press() stamps the action for the
## NEXT physics tick, so just_pressed fires one tick after the press. To observe a
## reaction we press, then wait 2 ticks (the tick where it fires + the tick that ran).

const GRAVITY := 700.0
const TICK := 1.0 / 60.0

var player: CharacterBody2D
var checks := 0
var failures := 0


func _ready() -> void:
	player = get_parent().get_node("Player")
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


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST: gravity pulls the player down and accelerates the fall.
	# ------------------------------------------------------------------
	print("TEST: gravity / falling")
	await wait_ticks(2)
	var vy_1 := player.velocity.y
	await wait_ticks(1)
	var vy_2 := player.velocity.y
	check(vy_1 > 0.0, "gravity gives downward velocity", "vy=%.2f" % vy_1)
	check(vy_2 > vy_1, "gravity accelerates the fall each tick", "%.2f -> %.2f" % [vy_1, vy_2])
	check(abs(vy_2 - 2.0 * GRAVITY * TICK) < 0.05, "gravity magnitude matches 700 px/s^2", "vy=%.2f expected=%.2f" % [vy_2, 2.0 * GRAVITY * TICK])

	var frames := 0
	while not player.is_on_floor() and frames < 180:
		await get_tree().physics_frame
		frames += 1
	check(player.is_on_floor(), "player falls and lands on the floor", "%d ticks" % frames)

	# ------------------------------------------------------------------
	# TEST: lands correctly and stands still.
	# ------------------------------------------------------------------
	await wait_ticks(3)
	check(player.is_on_floor(), "player stays on the floor while standing")
	check(player.velocity.y == 0.0, "velocity.y is 0 while standing", "vy=%.2f" % player.velocity.y)
	check(player.velocity.x == 0.0, "velocity.x is 0 with no input", "vx=%.2f" % player.velocity.x)

	# ------------------------------------------------------------------
	# TEST: horizontal movement.
	# ------------------------------------------------------------------
	print("TEST: horizontal movement")
	var x0 := player.position.x
	Input.action_press("move_right")
	await wait_ticks(1)
	check(player.velocity.x == 100.0, "move_right sets velocity.x to 100", "vx=%.2f" % player.velocity.x)
	await wait_ticks(15)
	var x1 := player.position.x
	Input.action_release("move_right")
	await wait_ticks(1)
	check(player.velocity.x == 0.0, "velocity.x returns to 0 when released", "vx=%.2f" % player.velocity.x)
	check(abs((x1 - x0) - 16.0 * 100.0 * TICK) < 0.1, "player travels right at 100 px/s", "dx=%.2f px in 16 ticks (expected 26.67)" % (x1 - x0))

	Input.action_press("move_left")
	await wait_ticks(1)
	check(player.velocity.x == -100.0, "move_left sets velocity.x to -100", "vx=%.2f" % player.velocity.x)
	await wait_ticks(15)
	var x2 := player.position.x
	Input.action_release("move_left")
	await wait_ticks(1)
	check(abs((x2 - x1) + 16.0 * 100.0 * TICK) < 0.1, "player travels left at 100 px/s", "dx=%.2f px in 16 ticks (expected -26.67)" % (x2 - x1))
	check(player.velocity.x == 0.0, "velocity.x is 0 after releasing left", "vx=%.2f" % player.velocity.x)

	# ------------------------------------------------------------------
	# TEST: jumping (only from the floor).
	# ------------------------------------------------------------------
	print("TEST: jumping")
	Input.action_press("jump")
	await wait_ticks(2) # tick where just_pressed fires + the tick that ran
	Input.action_release("jump")
	check(abs(player.velocity.y - (-250.0)) < 0.01, "jump sets velocity.y to -250", "vy=%.2f" % player.velocity.y)
	check(not player.is_on_floor(), "player leaves the ground")

	# ------------------------------------------------------------------
	# TEST: no infinite jumping -- a second press mid-air does nothing.
	# ------------------------------------------------------------------
	print("TEST: no infinite jumping")
	await wait_ticks(3)
	var vy_before := player.velocity.y
	Input.action_press("jump")
	await wait_ticks(2) # just_pressed fires mid-air here, but the player must ignore it
	Input.action_release("jump")
	var vy_after := player.velocity.y
	check(not player.is_on_floor(), "player is still airborne", "on_floor=%s" % player.is_on_floor())
	check(abs(vy_after - (vy_before + 2.0 * GRAVITY * TICK)) < 0.05, "mid-air jump press only applies gravity", "vy %.2f -> %.2f (gravity only: %.2f)" % [vy_before, vy_after, vy_before + 2.0 * GRAVITY * TICK])
	check(not is_equal_approx(vy_after, -250.0), "mid-air jump does not reset velocity.y to -250", "vy=%.2f" % vy_after)

	# Hold jump through the landing: it must NOT auto-rejump on touchdown.
	Input.action_press("jump")
	frames = 0
	while not player.is_on_floor() and frames < 180:
		await get_tree().physics_frame
		frames += 1
	check(player.is_on_floor(), "player lands after the jump", "%d ticks" % frames)
	await wait_ticks(2)
	check(player.velocity.y == 0.0, "holding jump does not re-jump on landing", "vy=%.2f" % player.velocity.y)
	check(player.is_on_floor(), "player rests on the floor afterwards")
	Input.action_release("jump")
