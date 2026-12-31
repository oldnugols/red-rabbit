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
	failed = not _check_input_map() or failed
	failed = not await _check_camera_relative_move("res://scenes/village.tscn") or failed
	failed = not await _check_camera_relative_move("res://scenes/dungeon.tscn") or failed
	failed = not await _check_auto_camera("res://scenes/village.tscn") or failed
	failed = not await _check_auto_camera("res://scenes/dungeon.tscn") or failed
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
		var elder := scene.get_node_or_null("NpcElder")
		ok = ok and elder != null and str(elder.prompt_text()).begins_with("F —")
		var builder := scene.get_node_or_null("NpcBuilder")
		ok = ok and builder != null and str(builder.prompt_text()).begins_with("F —")
		var camera := scene.get_node_or_null("CameraRig")
		ok = ok and camera != null and camera.is_in_group("camera_rig")
		ok = ok and camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		ok = ok and camera.has_method("get_yaw") and camera.has_method("get_manual_rotate_serial")
		ok = ok and scene.get_node_or_null("Player/DebugNose") != null
		ok = ok and scene.get_node_or_null("Hud/ControlsLabel") != null
		ok = ok and scene.get_node_or_null("PauseMenu") != null
	elif path.ends_with("dungeon.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("Enemy") != null
		ok = ok and scene.get_node_or_null("EnemyBrute") != null
		ok = ok and scene.get_node_or_null("LootChest") != null and scene.get_node_or_null("MimicChest") != null
		ok = ok and scene.get_node_or_null("NpcExit") != null
		var exit_npc := scene.get_node_or_null("NpcExit")
		ok = ok and exit_npc != null and str(exit_npc.prompt_text()).begins_with("F —")
		var chest := scene.get_node_or_null("LootChest")
		ok = ok and chest != null and str(chest.prompt_text()).begins_with("F —")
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


func _check_input_map() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager autoload for input")
		return false
	gm._ensure_input_map()
	var ok := _action_has_key("camera_left", KEY_Q)
	ok = ok and _action_has_key("camera_right", KEY_E)
	ok = ok and not _action_has_key("camera_right", KEY_R)
	ok = ok and _action_has_key("interact", KEY_F)
	ok = ok and not _action_has_key("interact", KEY_E)
	ok = ok and _action_has_mouse("attack", MOUSE_BUTTON_LEFT)
	ok = ok and not _action_has_key("attack", KEY_F)
	if not ok:
		printerr("FAIL input map remap Q/E camera, F interact, LMB attack")
		return false
	print("PASS input map Q/E camera, F interact, LMB attack")
	return true


func _action_has_key(action: String, keycode: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey and (event as InputEventKey).physical_keycode == keycode:
			return true
	return false


func _action_has_mouse(action: String, button: MouseButton) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == button:
			return true
	return false


func _check_auto_camera(path: String) -> bool:
	var packed := load(path) as PackedScene
	if packed == null:
		printerr("FAIL load ", path)
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.set_auto_camera_enabled(true)
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await process_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var camera := scene.get_node_or_null("CameraRig") as Node3D
	if player == null or camera == null or not camera.has_method("get_yaw"):
		printerr("FAIL auto camera nodes ", path)
		scene.queue_free()
		await process_frame
		return false
	for enemy in get_nodes_in_group("enemies"):
		enemy.queue_free()
	await process_frame
	player.global_position = Vector3(0.0, 0.1, 0.0)
	camera.set("_yaw", deg_to_rad(45.0))
	if camera.has_method("_apply_rig"):
		camera._apply_rig()
	var start_yaw: float = camera.get_yaw()
	Input.action_press("move_left")
	var first_dir := Vector3.ZERO
	for i in 90:
		await physics_frame
		if i == 10:
			first_dir = Vector3(player.velocity.x, 0.0, player.velocity.z)
	Input.action_release("move_left")
	for _i in 4:
		await physics_frame
	var moved := Vector3(player.velocity.x, 0.0, player.velocity.z)
	var end_pos := player.global_position
	var yaw_delta := absf(wrapf(camera.get_yaw() - start_yaw, -PI, PI))
	var ok := true
	if yaw_delta < deg_to_rad(12.0):
		printerr("FAIL auto camera did not yaw while strafing ", path, " delta=", yaw_delta)
		ok = false
	if first_dir.length() > 0.2:
		var travel := end_pos - Vector3(0.0, 0.1, 0.0)
		travel.y = 0.0
		if travel.length() > 0.4 and travel.normalized().dot(first_dir.normalized()) < 0.82:
			printerr("FAIL holding A circled ", path, " travel=", travel, " first=", first_dir)
			ok = false
	# Manual Q should pause auto-rotation.
	if gm:
		gm.set_auto_camera_enabled(true)
	camera.set("_manual_pause_left", 0.0)
	camera.set("_move_time", 1.0)
	var yaw_before_manual: float = camera.get_yaw()
	Input.action_press("camera_left")
	for _i in 8:
		await process_frame
	Input.action_release("camera_left")
	var yaw_after_manual: float = camera.get_yaw()
	if absf(wrapf(yaw_after_manual - yaw_before_manual, -PI, PI)) < deg_to_rad(2.0):
		printerr("FAIL Q did not rotate camera ", path)
		ok = false
	player.rotation.y = camera.get_yaw() + PI + 0.8
	Input.action_press("move_forward")
	var yaw_during_pause: float = camera.get_yaw()
	for _i in 20:
		await physics_frame
		player.rotation.y = yaw_during_pause + PI + 0.8
	Input.action_release("move_forward")
	if absf(wrapf(camera.get_yaw() - yaw_during_pause, -PI, PI)) > deg_to_rad(3.0):
		printerr("FAIL auto camera fought manual pause ", path)
		ok = false
	if gm:
		gm.set_auto_camera_enabled(false)
	camera.set("_manual_pause_left", 0.0)
	var yaw_disabled: float = camera.get_yaw()
	player.rotation.y = yaw_disabled + 0.9
	Input.action_press("move_forward")
	for _i in 40:
		await physics_frame
		player.rotation.y = yaw_disabled + 0.9
	Input.action_release("move_forward")
	if absf(wrapf(camera.get_yaw() - yaw_disabled, -PI, PI)) > deg_to_rad(2.0):
		printerr("FAIL auto camera moved while disabled ", path)
		ok = false
	if gm:
		gm.set_auto_camera_enabled(true)
	if ok:
		print("PASS auto camera ", path)
	scene.queue_free()
	await process_frame
	paused = false
	return ok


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
