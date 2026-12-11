extends Node
## DEBUG TEST for the real main scene.
## Opens scenes/main/main.tscn unchanged and verifies the actual game flow:
## title menu -> Level 01 -> dimension shift -> pause -> restart -> victory.
## It calls the game-flow methods directly instead of simulating input, so a
## failing assertion points at the scene/script, not at the input driver.

var main: Node
var checks := 0
var failures := 0


func _ready() -> void:
	# The title menu starts the tree paused; the driver must still run.
	process_mode = Node.PROCESS_MODE_ALWAYS
	main = get_parent().get_node("Main")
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


func wait_frames(n := 2) -> void:
	for i in n:
		await get_tree().process_frame


func wait_physics(n := 3) -> void:
	for i in n:
		await get_tree().physics_frame


func platforms() -> Dictionary:
	var blue: DimensionPlatform = null
	var purple: DimensionPlatform = null
	for p in get_tree().get_nodes_in_group("dimension_platforms"):
		if p.dimension_type == DimensionPlatform.Dimension.BLUE:
			blue = p
		else:
			purple = p
	return {"blue": blue, "purple": purple}


func reset_to_menu() -> void:
	main.show_main_menu()
	await wait_frames(3)


func _run_tests() -> void:
	# ------------------------------------------------------------------
	print("TEST: title screen (real main.tscn startup)")
	await wait_frames(3)
	var main_menu = main.get("main_menu")
	var pause_menu = main.get("pause_menu")
	check(main_menu != null and main_menu.visible, "menu utama tampil saat game dibuka")
	check(get_tree().paused, "game dimulai dalam keadaan pause di menu utama")
	check(main.get("_level") == null, "belum ada level yang dimuat di menu utama")
	check(get_tree().get_first_node_in_group("player") == null, "tidak ada player aktif di menu utama")

	# ------------------------------------------------------------------
	print("TEST: Start Game -> Level 01")
	main.start_game()
	await wait_physics(5)
	var player = get_tree().get_first_node_in_group("player")
	var manager = main.get("dimension_manager")
	var pair := platforms()
	var blue: DimensionPlatform = pair["blue"]
	var purple: DimensionPlatform = pair["purple"]
	check(main.get("_level") != null, "tombol Start memuat Level 01")
	check(not get_tree().paused, "game berjalan setelah Start ditekan")
	check(main_menu != null and not main_menu.visible, "menu utama hilang setelah Start")
	check(player != null, "player Level 01 muncul di group player")
	check(manager != null and manager.current_dimension == DimensionPlatform.Dimension.BLUE, "dimensi awal BLUE")
	check(blue != null and blue.is_solid() and purple != null and not purple.is_solid(), "platform BLUE solid, PURPLE tidak")

	# ------------------------------------------------------------------
	print("TEST: dimension shift lewat manager")
	manager.request_shift()
	await wait_physics(4)
	check(manager.current_dimension == DimensionPlatform.Dimension.PURPLE, "shift mengubah dimensi ke PURPLE", "dim=%s" % str(manager.current_dimension))
	check(not blue.is_solid() and purple.is_solid(), "platform mengikuti dimensi PURPLE")

	# ------------------------------------------------------------------
	print("TEST: pause menu")
	main.set_paused(true)
	await wait_frames(3)
	check(get_tree().paused, "GameManager menjeda game")
	check(pause_menu != null and pause_menu.visible, "pause menu tampil saat jeda")
	main.set_paused(false)
	await wait_frames(3)
	check(not get_tree().paused, "game berjalan lagi setelah resume")
	check(pause_menu != null and not pause_menu.visible, "pause menu hilang setelah resume")

	# ------------------------------------------------------------------
	print("TEST: restart level")
	manager.reset_dimension()
	var old_id := player.get_instance_id()
	main.restart_level()
	await wait_physics(5)
	player = get_tree().get_first_node_in_group("player")
	pair = platforms()
	blue = pair["blue"]
	purple = pair["purple"]
	check(player != null and player.get_instance_id() != old_id, "restart memuat instance player baru")
	check(manager.current_dimension == DimensionPlatform.Dimension.BLUE, "restart mengembalikan dimensi BLUE")
	check(blue != null and blue.is_solid() and purple != null and not purple.is_solid(), "platform kembali ke konfigurasi BLUE")

	# ------------------------------------------------------------------
	print("TEST: victory screen")
	main.trigger_victory()
	await wait_frames(3)
	var victory_screen = main.get("victory_screen")
	check(get_tree().paused, "kemenangan menjeda game")
	check(victory_screen != null and victory_screen.visible, "layar victory tampil")
	await reset_to_menu()
	check(main_menu != null and main_menu.visible, "kembali ke menu utama setelah victory")
	check(main.get("_level") == null, "level dibersihkan saat kembali ke menu utama")
