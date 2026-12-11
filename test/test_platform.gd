extends Node
## TEMPORARY automated test driver for Phase 3 dimension platforms.
## Checks visual/collision sync, and uses the Phase 2 player to prove
## platforms really become solid / non-solid when the dimension switches.

const BLUE := DimensionPlatform.Dimension.BLUE
const PURPLE := DimensionPlatform.Dimension.PURPLE

var blue: DimensionPlatform
var purple: DimensionPlatform
var player: CharacterBody2D
var checks := 0
var failures := 0


func _ready() -> void:
	var root := get_parent()
	blue = root.get_node("BluePlatform")
	purple = root.get_node("PurplePlatform")
	player = root.get_node("Player")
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


func wait_until_landed(cap := 180) -> int:
	var frames := 0
	while not player.is_on_floor() and frames < cap:
		await get_tree().physics_frame
		frames += 1
	return frames


func check_sync(tag: String) -> void:
	# Invariant: a platform is visible exactly while it is solid.
	check(blue.visual.visible == blue.is_solid(), tag + ": blue visual/collision in sync")
	check(purple.visual.visible == purple.is_solid(), tag + ": purple visual/collision in sync")


func _run_tests() -> void:
	# ------------------------------------------------------------------
	# TEST 1: initial state -- BLUE dimension active by default.
	# ------------------------------------------------------------------
	print("TEST: initial state (BLUE dimension)")
	await wait_ticks(2)
	check(blue.is_solid(), "blue platform starts solid")
	check(blue.visual.visible, "blue platform starts visible")
	check(not purple.is_solid(), "purple platform starts non-solid")
	check(not purple.visual.visible, "purple platform starts hidden")
	check(blue.visual.color == DimensionPlatform.BLUE_COLOR, "blue platform tinted blue")
	check(purple.visual.color == DimensionPlatform.PURPLE_COLOR, "purple platform tinted purple")
	check_sync("initial")

	# ------------------------------------------------------------------
	# TEST 2: player lands and rests on the BLUE platform.
	# ------------------------------------------------------------------
	print("TEST: player rests on blue platform")
	var frames := await wait_until_landed()
	check(player.is_on_floor(), "player lands on blue platform", "%d ticks" % frames)
	check(abs(player.position.y - (-11.0)) < 0.5, "player rests exactly on blue surface", "y=%.2f expected -11.00" % player.position.y)
	check(player.velocity.y == 0.0, "player stands still on blue platform", "vy=%.2f" % player.velocity.y)

	# ------------------------------------------------------------------
	# TEST 3: switch to PURPLE -- blue vanishes, player falls THROUGH it.
	# ------------------------------------------------------------------
	print("TEST: switch to PURPLE dimension")
	blue.set_active_dimension(PURPLE)
	purple.set_active_dimension(PURPLE)
	await wait_ticks(2)
	check(not blue.is_solid(), "blue platform collision removed")
	check(not blue.visual.visible, "blue platform hidden")
	check(purple.is_solid(), "purple platform collision enabled")
	check(purple.visual.visible, "purple platform shown")
	check_sync("purple-active")
	check(not player.is_on_floor(), "standing player falls through removed blue platform")
	check(player.velocity.y > 0.0, "player is falling (gravity applies)", "vy=%.2f" % player.velocity.y)

	frames = await wait_until_landed()
	check(player.is_on_floor(), "player falls onto purple platform below", "%d ticks" % frames)
	check(abs(player.position.y - 29.0) < 0.5, "player rests exactly on purple surface", "y=%.2f expected 29.00" % player.position.y)
	check(player.velocity.y == 0.0, "player stands still on purple platform", "vy=%.2f" % player.velocity.y)

	# ------------------------------------------------------------------
	# TEST 4: switch back to BLUE -- player falls through the purple one.
	# ------------------------------------------------------------------
	print("TEST: switch back to BLUE dimension")
	blue.set_active_dimension(BLUE)
	purple.set_active_dimension(BLUE)
	await wait_ticks(2)
	check(blue.is_solid(), "blue platform collision restored")
	check(blue.visual.visible, "blue platform visible again")
	check(not purple.is_solid(), "purple platform collision removed")
	check(not purple.visual.visible, "purple platform hidden again")
	check_sync("blue-active")
	check(not player.is_on_floor(), "standing player falls through removed purple platform")

	frames = await wait_until_landed()
	check(player.is_on_floor(), "player falls down to the safety floor", "%d ticks" % frames)
	check(abs(player.position.y - 53.0) < 0.5, "player rests on safety floor", "y=%.2f expected 53.00 (floor top at y=60)" % player.position.y)

	# ------------------------------------------------------------------
	# TEST 5: re-enabled collision still works after switching twice.
	# ------------------------------------------------------------------
	print("TEST: re-enabled blue platform still solid")
	player.position = Vector2(0, -40)
	# Let physics re-evaluate at the new position first (the is_on_floor()
	# flag is stale until the next move_and_slide runs; teleporting a
	# standing player mid-simulation is a test-only situation).
	await wait_ticks(3)
	check(not player.is_on_floor(), "teleported player is airborne again", "on_floor=%s" % player.is_on_floor())
	frames = await wait_until_landed()
	check(player.is_on_floor(), "player lands on blue platform again", "%d ticks" % frames)
	check(abs(player.position.y - (-11.0)) < 0.5, "player rests on re-enabled blue surface", "y=%.2f expected -11.00" % player.position.y)
