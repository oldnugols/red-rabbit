extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var settings_path := "user://settings.cfg"
	var had_settings := FileAccess.file_exists(settings_path)
	var settings_backup := FileAccess.get_file_as_string(settings_path) if had_settings else ""
	var failed := false
	failed = not await _check_scene("res://scenes/main_menu.tscn", "MAIN_MENU_READY") or failed
	failed = not await _check_scene("res://scenes/village.tscn", "VILLAGE_READY") or failed
	failed = not await _check_scene("res://scenes/dungeon.tscn", "DUNGEON_READY") or failed
	failed = not await _check_scene("res://scenes/ui/game_over.tscn", "GAME_OVER_READY") or failed
	failed = not await _check_scene("res://scenes/ui/settings_menu.tscn", "") or failed
	failed = not _check_game_manager() or failed
	failed = not _check_input_map() or failed
	failed = not await _check_camera_relative_move("res://scenes/village.tscn") or failed
	failed = not await _check_camera_relative_move("res://scenes/dungeon.tscn") or failed
	failed = not await _check_orbit_camera("res://scenes/village.tscn") or failed
	failed = not await _check_orbit_camera("res://scenes/dungeon.tscn") or failed
	failed = not _check_mouse_sensitivity_setting() or failed
	failed = not await _check_pause_releases_cursor() or failed
	failed = not await _check_enemy_combat_feedback() or failed
	_restore_settings(settings_path, had_settings, settings_backup)
	quit(1 if failed else 0)


func _restore_settings(path: String, had_file: bool, backup: String) -> void:
	if had_file:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(backup)
			file.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var gm := root.get_node_or_null("GameManager")
	if gm and gm.has_method("load_settings"):
		gm.load_settings()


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
		ok = ok and camera.has_method("get_yaw")
		ok = ok and scene.get_node_or_null("Player/DebugNose") != null
		ok = ok and scene.get_node_or_null("Player/DebugDirs/InputArrow") != null
		ok = ok and scene.get_node_or_null("Hud/ControlsLabel") != null
		ok = ok and scene.get_node_or_null("PauseMenu") != null
		ok = ok and scene.get_node_or_null("PauseMenu/Panel/Center/VBox/SettingsButton") != null
		ok = ok and scene.get_node_or_null("PauseMenu/SettingsMenu/Panel/Center/VBox/MouseSensitivitySlider") != null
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
		ok = ok and scene.get_node_or_null("Center/VBox/SettingsButton") != null
		ok = ok and scene.get_node_or_null("SettingsMenu/Panel/Center/VBox/MouseSensitivitySlider") != null
	elif path.ends_with("game_over.tscn"):
		ok = scene.get_node_or_null("Center/VBox/RestartButton") != null
		ok = ok and scene.get_node_or_null("Center/VBox/MenuButton") != null
	elif path.ends_with("settings_menu.tscn"):
		ok = scene.get_node_or_null("Panel/Center/VBox/MouseSensitivitySlider") != null
		ok = ok and scene.get_node_or_null("Panel/Center/VBox/BackButton") != null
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


func _check_orbit_camera(path: String) -> bool:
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
	if player == null or camera == null or not camera.has_method("get_yaw"):
		printerr("FAIL orbit camera nodes ", path)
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
	for _i in 40:
		await physics_frame
	Input.action_release("move_left")
	await process_frame
	var yaw_delta := absf(wrapf(camera.get_yaw() - start_yaw, -PI, PI))
	var ok := true
	if yaw_delta > deg_to_rad(3.0):
		printerr("FAIL camera yawed by itself while strafing ", path, " delta=", yaw_delta)
		ok = false
	var input_arrow := player.get_node_or_null("DebugDirs/InputArrow") as Node3D
	if input_arrow == null or absf(input_arrow.position.y - 0.08) > 0.02:
		printerr("FAIL movement ray is not at foot height ", path, " y=", input_arrow.position.y if input_arrow else -1.0)
		ok = false
	var yaw_before_manual: float = camera.get_yaw()
	Input.action_press("camera_left")
	for _i in 8:
		await process_frame
	Input.action_release("camera_left")
	if absf(wrapf(camera.get_yaw() - yaw_before_manual, -PI, PI)) < deg_to_rad(2.0):
		printerr("FAIL Q did not rotate camera ", path)
		ok = false
	if ok:
		print("PASS orbit camera ", path)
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


func _check_mouse_sensitivity_setting() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager autoload")
		return false
	var path: String = gm.SETTINGS_PATH
	var had_file := FileAccess.file_exists(path)
	var backup := FileAccess.get_file_as_string(path) if had_file else ""
	var previous: float = gm.mouse_sensitivity
	var probe := 1.7 if not is_equal_approx(previous, 1.7) else 2.2
	gm.set_mouse_sensitivity(probe)
	gm.mouse_sensitivity = gm.MOUSE_SENSITIVITY_DEFAULT
	gm.load_settings()
	var ok: bool = is_equal_approx(gm.mouse_sensitivity, probe)
	ok = ok and is_equal_approx(gm.MOUSE_SENSITIVITY_MIN, 0.2)
	ok = ok and is_equal_approx(gm.MOUSE_SENSITIVITY_MAX, 3.0)
	gm.set_mouse_sensitivity(0.0)
	ok = ok and is_equal_approx(gm.mouse_sensitivity, 0.2)
	gm.set_mouse_sensitivity(9.0)
	ok = ok and is_equal_approx(gm.mouse_sensitivity, 3.0)
	if had_file:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(backup)
			file.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	gm.mouse_sensitivity = previous
	gm.load_settings()
	if not ok:
		printerr("FAIL mouse sensitivity was not saved")
		return false
	print("PASS mouse sensitivity setting")
	return true


func _check_pause_releases_cursor() -> bool:
	var packed := load("res://scenes/village.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load village for pause cursor")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	var camera := scene.get_node_or_null("CameraRig")
	var headless := DisplayServer.get_name() == "headless"
	if camera == null or camera.process_mode != Node.PROCESS_MODE_ALWAYS:
		printerr("FAIL camera must keep processing while paused")
		scene.queue_free()
		await process_frame
		return false
	if not headless and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		printerr("FAIL gameplay did not capture mouse, mode=", Input.mouse_mode)
		scene.queue_free()
		await process_frame
		return false
	var pause_menu := scene.get_node_or_null("PauseMenu")
	if pause_menu == null or not pause_menu.has_method("_open"):
		printerr("FAIL pause menu missing")
		scene.queue_free()
		await process_frame
		return false
	pause_menu._open()
	await process_frame
	await process_frame
	var ok := Input.mouse_mode == Input.MOUSE_MODE_VISIBLE and paused
	if not ok:
		printerr("FAIL Esc pause did not free cursor, mode=", Input.mouse_mode, " paused=", paused)
	pause_menu._resume_game()
	await process_frame
	await process_frame
	if paused:
		printerr("FAIL resume left the game paused")
		ok = false
	elif not headless and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		printerr("FAIL resume did not capture mouse, mode=", Input.mouse_mode)
		ok = false
	if ok:
		print("PASS pause releases cursor")
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _check_enemy_combat_feedback() -> bool:
	var packed := load("res://entities/enemy/enemy.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load enemy scene")
		return false
	var host := Node3D.new()
	root.add_child(host)
	var first := packed.instantiate() as Node3D
	var second := packed.instantiate() as Node3D
	host.add_child(first)
	host.add_child(second)
	await process_frame
	var mesh_a := first.get_node("Mesh") as MeshInstance3D
	var mesh_b := second.get_node("Mesh") as MeshInstance3D
	var mat_a := mesh_a.get_active_material(0)
	var mat_b := mesh_b.get_active_material(0)
	var ok := mat_a != null and mat_b != null and mat_a != mat_b
	if not ok:
		printerr("FAIL enemy materials are still shared")
	var hidden := first.get_node_or_null("HealthDisplay") as Node3D
	ok = ok and hidden != null and not hidden.visible
	if hidden != null and hidden.visible:
		printerr("FAIL enemy health is visible before first hit")
	first.receive_hit(1)
	var std_a := mat_a as StandardMaterial3D
	var std_b := mat_b as StandardMaterial3D
	ok = ok and std_a != null and std_a.emission_enabled
	ok = ok and std_b != null and not std_b.emission_enabled
	if std_a == null or not std_a.emission_enabled:
		printerr("FAIL hit enemy did not flash")
	if std_b != null and std_b.emission_enabled:
		printerr("FAIL hitting one enemy highlighted another")
	await process_frame
	var shown := first.get_node_or_null("HealthDisplay") as Node3D
	var label := first.get_node_or_null("HealthDisplay/HealthLabel") as Label3D
	ok = ok and shown != null and shown.visible
	ok = ok and label != null and label.text == "2 / 3"
	if shown == null or not shown.visible or label == null or label.text != "2 / 3":
		printerr("FAIL enemy health did not appear after first hit")
	var other_display := second.get_node_or_null("HealthDisplay") as Node3D
	ok = ok and other_display != null and not other_display.visible
	ok = ok and std_b != null and not std_b.emission_enabled
	if std_b != null and std_b.emission_enabled:
		printerr("FAIL hitting one enemy highlighted another")
	var damage_label := host.get_node_or_null("DamageNumber") as Label3D
	ok = ok and damage_label != null and damage_label.text == "1"
	if damage_label == null or damage_label.text != "1":
		printerr("FAIL damage number missing")
	first.queue_free()
	await process_frame
	await process_frame
	ok = ok and std_b != null and not std_b.emission_enabled
	if std_b != null and std_b.emission_enabled:
		printerr("FAIL highlight stuck after enemy died")
	if ok:
		print("PASS enemy combat feedback")
	else:
		printerr("FAIL enemy combat feedback")
	host.queue_free()
	await process_frame
	return ok
