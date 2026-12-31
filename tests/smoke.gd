extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := false
	failed = not await _check_scene("res://scenes/main_menu.tscn", "MAIN_MENU_READY") or failed
	failed = not await _check_scene("res://scenes/village.tscn", "VILLAGE_READY") or failed
	failed = not await _check_scene("res://scenes/dungeon.tscn", "DUNGEON_READY") or failed
	failed = not await _check_scene("res://scenes/ui/game_over.tscn", "GAME_OVER_READY") or failed
	failed = not _check_game_manager() or failed
	failed = not await _check_camera_relative_move("res://scenes/village.tscn") or failed
	failed = not await _check_camera_relative_move("res://scenes/dungeon.tscn") or failed
	quit(1 if failed else 0)


func _check_scene(path: String, marker: String) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		printerr("FAIL load ", path)
		return false
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var ok := true
	if path.ends_with("village.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("CameraRig") != null
		ok = ok and scene.get_node_or_null("NpcBuilder") != null and scene.get_node_or_null("NpcDungeon") != null
		ok = ok and scene.get_node_or_null("NpcElder") != null
		ok = ok and scene.get_node_or_null("Forge") != null and scene.get_node_or_null("Infirmary") != null
		var guide := scene.get_node_or_null("NpcDungeon")
		ok = ok and guide != null and str(guide.prompt_text()).contains("старейшины")
		var camera := scene.get_node_or_null("CameraRig")
		ok = ok and camera != null and camera.is_in_group("camera_rig")
		ok = ok and camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		ok = ok and scene.get_node_or_null("Player/DebugNose") != null
	elif path.ends_with("dungeon.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("Enemy") != null
		ok = ok and scene.get_node_or_null("EnemyBrute") != null
		ok = ok and scene.get_node_or_null("LootChest") != null and scene.get_node_or_null("MimicChest") != null
		ok = ok and scene.get_node_or_null("NpcExit") != null
		var dungeon_camera := scene.get_node_or_null("CameraRig")
		ok = ok and dungeon_camera != null and dungeon_camera.is_in_group("camera_rig")
		ok = ok and dungeon_camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
	elif path.ends_with("main_menu.tscn"):
		ok = scene.get_node_or_null("Center/VBox/NewGameButton") != null
	elif path.ends_with("game_over.tscn"):
		ok = scene.get_node_or_null("Center/VBox/RestartButton") != null
		ok = ok and scene.get_node_or_null("Center/VBox/MenuButton") != null
	if not ok:
		printerr("FAIL nodes ", path)
	else:
		print("PASS ", path, " ", marker)
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _check_camera_relative_move(path: String) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		printerr("FAIL load ", path)
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await process_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var camera := scene.get_node_or_null("CameraRig") as Node3D
	if player == null or camera == null or not camera.has_method("get_flat_forward"):
		printerr("FAIL camera move nodes ", path)
		scene.queue_free()
		await process_frame
		return false
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	await process_frame
	var ok := true
	if not await _assert_move_along(player, camera, "move_forward", camera.get_flat_forward(), path, "W"):
		ok = false
	if not await _assert_move_along(player, camera, "move_left", -camera.get_flat_right(), path, "A"):
		ok = false
	camera.set("_yaw", deg_to_rad(110.0))
	if camera.has_method("_apply_rig"):
		camera._apply_rig()
	await process_frame
	await physics_frame
	if not await _assert_move_along(player, camera, "move_forward", camera.get_flat_forward(), path, "W-rotated"):
		ok = false
	if not await _assert_move_along(player, camera, "move_right", camera.get_flat_right(), path, "D-rotated"):
		ok = false
	if ok:
		print("PASS camera-relative move ", path)
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _assert_move_along(player: CharacterBody3D, _camera: Node3D, action: String, expected: Vector3, path: String, label: String) -> bool:
	var start := player.global_position
	Input.action_press(action)
	for _i in 12:
		await physics_frame
	Input.action_release(action)
	for _i in 2:
		await physics_frame
	var moved := player.global_position - start
	moved.y = 0.0
	if moved.length() < 0.2:
		printerr("FAIL ", label, " no movement ", path)
		return false
	var dir := moved.normalized()
	var want := Vector3(expected.x, 0.0, expected.z).normalized()
	if dir.dot(want) < 0.92:
		printerr("FAIL ", label, " dir=", dir, " expected=", want, " ", path)
		return false
	return true


func _check_game_manager() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager autoload")
		return false
	gm._reset_run()
	var ok: bool = gm.coins == 0 and not gm.has_class()
	gm.choose_class("warrior")
	ok = ok and gm.has_class() and gm.class_id == "warrior"
	ok = ok and gm.player_damage == 2
	gm.add_coins(30)
	ok = ok and gm.try_buy_forge()
	ok = ok and gm.forge_built and gm.player_damage == 3
	ok = ok and gm.try_buy_infirmary()
	ok = ok and gm.infirmary_built and gm.player_max_health == 8
	if not ok:
		printerr("FAIL GameManager class/loot/buildings")
		return false
	print("PASS GameManager class/loot/buildings")
	return true
