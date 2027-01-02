extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var settings_path := "user://settings.cfg"
	var had_settings := FileAccess.file_exists(settings_path)
	var settings_backup := FileAccess.get_file_as_string(settings_path) if had_settings else ""
	var save_backup := _backup_save_files()
	var failed := false
	failed = not await _check_scene("res://scenes/main_menu.tscn", "MAIN_MENU_READY") or failed
	failed = not await _check_scene("res://scenes/village.tscn", "VILLAGE_READY") or failed
	failed = not await _check_scene("res://scenes/dungeon.tscn", "DUNGEON_READY") or failed
	failed = not await _check_scene("res://scenes/perception_range.tscn", "PERCEPTION_READY") or failed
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
	failed = not await _check_attack_faces_camera() or failed
	failed = not await _check_lock_assist() or failed
	failed = not await _check_lock_release_rules() or failed
	failed = not _check_balance_data() or failed
	failed = not await _check_crystals_and_parts() or failed
	failed = not await _check_attack_phases() or failed
	failed = not await _check_roll_and_hitstop() or failed
	failed = not await _check_enemy_windup() or failed
	failed = not await _check_save_and_class_reset() or failed
	failed = not await _check_review_fixes() or failed
	failed = not await _check_return_stone() or failed
	failed = not await _check_classes_v1() or failed
	failed = not await _check_perception() or failed
	_restore_settings(settings_path, had_settings, settings_backup)
	_restore_save_files(save_backup)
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
		ok = ok and elder != null and str(elder.prompt_text()).begins_with("E —")
		var builder := scene.get_node_or_null("NpcBuilder")
		ok = ok and builder != null and str(builder.prompt_text()).begins_with("E —")
		var camera := scene.get_node_or_null("CameraRig")
		ok = ok and camera != null and camera.is_in_group("camera_rig")
		ok = ok and camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		ok = ok and camera.has_method("get_yaw")
		ok = ok and scene.get_node_or_null("Player/DebugNose") != null
		ok = ok and scene.get_node_or_null("Player/DebugDirs/InputArrow") != null
		ok = ok and scene.get_node_or_null("Player/Hitbox/DebugHitShape") != null
		ok = ok and scene.get_node_or_null("Hud/ControlsLabel") != null
		ok = ok and scene.get_node_or_null("Hud/HealthBar") != null
		ok = ok and scene.get_node_or_null("Hud/CoinsLabel") != null
		ok = ok and scene.get_node_or_null("Hud/PartsLabel") != null
		var coins_label := scene.get_node_or_null("Hud/CoinsLabel") as Label
		ok = ok and coins_label != null and coins_label.text.begins_with("Кристаллы:")
		ok = ok and scene.get_node_or_null("Hud/SkillBar") != null
		ok = ok and scene.get_node_or_null("Hud/RollBar") != null
		ok = ok and scene.get_node_or_null("CheatMenu/Panel/Scroll/VBox/ResetClassButton") != null
		var controls := scene.get_node_or_null("Hud/ControlsLabel") as Label
		ok = ok and controls != null and controls.text.contains("Shift")
		ok = ok and scene.get_node_or_null("PauseMenu") != null
		ok = ok and scene.get_node_or_null("PauseMenu/Panel/Center/VBox/SettingsButton") != null
		ok = ok and scene.get_node_or_null("PauseMenu/SettingsMenu/Panel/Center/VBox/MouseSensitivitySlider") != null
		ok = ok and scene.get_node_or_null("CheatMenu/Panel/Scroll/VBox/LockAssistButton") != null
	elif path.ends_with("dungeon.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("Enemy") != null
		ok = ok and scene.get_node_or_null("Player/Hitbox/DebugHitShape") != null
		ok = ok and scene.get_node_or_null("Enemy/Hurtbox/DebugHitShape") != null
		ok = ok and scene.get_node_or_null("EnemyBrute") != null
		ok = ok and scene.get_node_or_null("LootChest") != null and scene.get_node_or_null("MimicChest") != null
		ok = ok and scene.get_node_or_null("ExitDoor") != null
		var exit_door := scene.get_node_or_null("ExitDoor") as Node3D
		ok = ok and exit_door != null and str(exit_door.prompt_text()).contains("запечатана")
		ok = ok and exit_door != null and absf(exit_door.position.z - 7.5) < 0.05
		var door_label := scene.get_node_or_null("ExitDoor/Label3D") as Label3D
		ok = ok and door_label != null and door_label.font_size <= 20
		var notice := scene.get_node_or_null("Hud/NoticeLabel") as Label
		ok = ok and notice != null and notice.anchor_top >= 0.99
		ok = ok and scene.get_node_or_null("ClearChoice") == null
		var chest := scene.get_node_or_null("LootChest")
		ok = ok and chest != null and str(chest.prompt_text()).begins_with("E —")
		var chest_label := scene.get_node_or_null("LootChest/Label3D") as Label3D
		ok = ok and chest_label != null and chest_label.font_size <= 24
		var dungeon_camera := scene.get_node_or_null("CameraRig")
		ok = ok and dungeon_camera != null and dungeon_camera.is_in_group("camera_rig")
		ok = ok and dungeon_camera.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF
		ok = ok and scene.get_node_or_null("CheatMenu/Panel/Scroll/VBox/LockAssistButton") != null
		ok = ok and scene.get_node_or_null("Hud/HealthBar") != null
		ok = ok and scene.get_node_or_null("Hud/RollBar") != null
		ok = ok and scene.get_node_or_null("Hud/CoinsLabel") != null
		ok = ok and scene.get_node_or_null("Hud/PartsLabel") != null
		ok = ok and scene.get_node_or_null("Hud/StoneLabel") != null
		var dungeon_coins := scene.get_node_or_null("Hud/CoinsLabel") as Label
		ok = ok and dungeon_coins != null and dungeon_coins.text.begins_with("Кристаллы:")
		var stone_label := scene.get_node_or_null("Hud/StoneLabel") as Label
		ok = ok and stone_label != null and stone_label.visible and stone_label.text.contains("Камень возврата")
	elif path.ends_with("main_menu.tscn"):
		ok = scene.get_node_or_null("Center/VBox/ContinueButton") != null
		ok = ok and scene.get_node_or_null("Center/VBox/NewGameButton") != null
		ok = ok and scene.get_node_or_null("Center/VBox/SettingsButton") != null
		ok = ok and scene.get_node_or_null("NewGameConfirm") != null
		var continue_button := scene.get_node_or_null("Center/VBox/ContinueButton") as Button
		ok = ok and continue_button != null and continue_button.disabled == not gm_has_save()
		ok = ok and scene.get_node_or_null("SettingsMenu/Panel/Center/VBox/MouseSensitivitySlider") != null
	elif path.ends_with("game_over.tscn"):
		ok = scene.get_node_or_null("Center/VBox/RestartButton") != null
		ok = ok and scene.get_node_or_null("Center/VBox/Title") != null
		ok = ok and scene.get_node_or_null("Center/VBox/Stats") != null
		var restart := scene.get_node_or_null("Center/VBox/RestartButton") as Button
		ok = ok and restart != null and restart.text == "Начать заново"
		ok = ok and scene.get_node_or_null("Center/VBox/MenuButton") == null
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
	await _dismiss_clear_choice()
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
	var ok := not _action_has_key("camera_left", KEY_Q)
	ok = ok and not _action_has_key("camera_right", KEY_E)
	ok = ok and not _action_has_key("camera_right", KEY_R)
	ok = ok and _action_has_key("interact", KEY_E)
	ok = ok and not _action_has_key("interact", KEY_F)
	ok = ok and _action_has_mouse("attack", MOUSE_BUTTON_LEFT)
	ok = ok and not _action_has_key("attack", KEY_F)
	ok = ok and _action_has_key("lock_on", KEY_TAB)
	ok = ok and not _action_has_mouse("lock_on", MOUSE_BUTTON_MIDDLE)
	ok = ok and _action_has_key("roll", KEY_SHIFT)
	ok = ok and _action_has_key("sneak", KEY_CTRL)
	ok = ok and _action_has_key("return_stone", KEY_H)
	if not ok:
		printerr("FAIL input map mouse camera, E interact, LMB attack")
		return false
	print("PASS input map mouse camera, E interact, LMB attack")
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
	await _dismiss_clear_choice()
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
	if camera.has_method("apply_mouse_look"):
		camera.apply_mouse_look(Vector2(80.0, 0.0))
	if absf(wrapf(camera.get_yaw() - yaw_before_manual, -PI, PI)) < deg_to_rad(2.0):
		printerr("FAIL mouse did not rotate camera ", path)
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
	var ok: bool = gm.crystals == 0 and not gm.has_class()
	gm.choose_class("warrior")
	ok = ok and gm.has_class() and gm.class_id == "warrior"
	ok = ok and gm.player_damage == 20
	gm.add_crystals(30)
	ok = ok and gm.try_buy_forge()
	ok = ok and gm.forge_built and gm.player_damage == 30
	ok = ok and gm.try_buy_infirmary()
	ok = ok and gm.infirmary_built and is_equal_approx(gm.player_max_health, 90.0)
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
	ok = ok and label != null and label.text == "29 / 30"
	if shown == null or not shown.visible or label == null or label.text != "29 / 30":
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


func _check_attack_faces_camera() -> bool:
	var packed := load("res://scenes/village.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load village for attack facing")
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
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var camera := scene.get_node_or_null("CameraRig") as Node3D
	if player == null or camera == null or not camera.has_method("get_flat_forward"):
		printerr("FAIL attack facing nodes")
		scene.queue_free()
		await process_frame
		return false
	camera.set("_yaw", deg_to_rad(40.0))
	if camera.has_method("_apply_rig"):
		camera._apply_rig()
	await process_frame
	await physics_frame
	var camera_forward: Vector3 = camera.get_flat_forward()
	player.rotation.y = atan2(-camera_forward.x, -camera_forward.z) + deg_to_rad(90.0)
	var side_forward := -player.global_transform.basis.z
	side_forward.y = 0.0
	if side_forward.normalized().dot(camera_forward) > 0.35:
		printerr("FAIL setup did not turn player sideways")
		scene.queue_free()
		await process_frame
		return false
	Input.action_press("attack")
	await physics_frame
	Input.action_release("attack")
	await physics_frame
	var face := -player.global_transform.basis.z
	face.y = 0.0
	face = face.normalized()
	var ok := face.dot(camera_forward) > 0.95
	if not ok:
		printerr("FAIL attack did not face camera, face=", face, " camera=", camera_forward)
	for _i in 40:
		await physics_frame
		if player.has_method("get_attack_phase") and str(player.get_attack_phase()) == "none":
			break
	Input.action_press("move_left")
	await physics_frame
	player.rotation.y = atan2(-camera_forward.x, -camera_forward.z) + deg_to_rad(90.0)
	Input.action_press("attack")
	await physics_frame
	var move_face := -player.global_transform.basis.z
	Input.action_release("attack")
	Input.action_release("move_left")
	await physics_frame
	move_face.y = 0.0
	move_face = move_face.normalized()
	var left_dir: Vector3 = -camera.get_flat_right()
	ok = ok and move_face.dot(left_dir) > 0.9
	if move_face.dot(left_dir) <= 0.9:
		printerr("FAIL attack while strafing did not face movement, face=", move_face, " left=", left_dir)
	if ok:
		print("PASS attack faces camera or move direction")
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _check_lock_assist() -> bool:
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for lock assist")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.player_damage = 1
		gm.set_lock_assist_enabled(true)
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var camera := scene.get_node_or_null("CameraRig") as Node3D
	var enemy := scene.get_node_or_null("Enemy") as Node3D
	var other_enemy := scene.get_node_or_null("EnemyBrute") as Node3D
	if player == null or camera == null or enemy == null or other_enemy == null:
		printerr("FAIL lock assist nodes")
		scene.queue_free()
		await process_frame
		return false
	for node in get_nodes_in_group("enemies"):
		if node != enemy and node != other_enemy:
			node.queue_free()
	await process_frame
	other_enemy.global_position = enemy.global_position + Vector3(3.2, 0.0, 0.0)
	player.global_position = enemy.global_position + Vector3(0.0, 0.0, 2.2)
	camera.set("_yaw", 0.0)
	if camera.has_method("_apply_rig"):
		camera._apply_rig()
	await process_frame
	await physics_frame
	var to_enemy := enemy.global_position - player.global_position
	to_enemy.y = 0.0
	to_enemy = to_enemy.normalized()
	player.rotation.y = atan2(-to_enemy.x, -to_enemy.z) + deg_to_rad(90.0)
	Input.action_press("move_left")
	await physics_frame
	await _tap_action("attack")
	var soft_face := -player.global_transform.basis.z
	soft_face.y = 0.0
	soft_face = soft_face.normalized()
	to_enemy = enemy.global_position - player.global_position
	to_enemy.y = 0.0
	to_enemy = to_enemy.normalized()
	var ok := soft_face.dot(to_enemy) > 0.85
	if not ok:
		printerr("FAIL soft lock attack did not face enemy, face=", soft_face, " enemy=", to_enemy)
	Input.action_release("move_left")
	for _i in 24:
		await physics_frame
	await _tap_action("lock_on")
	var locked := player.get_hard_lock_target() as Node3D
	ok = ok and locked != null
	if locked == null:
		printerr("FAIL hard lock did not capture enemy")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	Input.parse_input_event(wheel)
	await process_frame
	await process_frame
	var switched := player.get_hard_lock_target() as Node3D
	ok = ok and switched != null and switched != locked
	if switched == null or switched == locked:
		printerr("FAIL mouse wheel did not switch lock target")
	for _i in 20:
		await process_frame
		await physics_frame
	if switched != null and is_instance_valid(switched):
		var camera_forward: Vector3 = camera.get_flat_forward()
		var to_locked := switched.global_position - player.global_position
		to_locked.y = 0.0
		to_locked = to_locked.normalized()
		ok = ok and camera_forward.dot(to_locked) > 0.7
		if camera_forward.dot(to_locked) <= 0.7:
			printerr("FAIL hard lock camera did not face target, cam=", camera_forward, " target=", to_locked)
	if gm:
		gm.set_lock_assist_enabled(false)
	await physics_frame
	ok = ok and player.get_hard_lock_target() == null
	if enemy != null and is_instance_valid(enemy):
		to_enemy = enemy.global_position - player.global_position
		to_enemy.y = 0.0
		to_enemy = to_enemy.normalized()
		player.rotation.y = atan2(-to_enemy.x, -to_enemy.z) + deg_to_rad(90.0)
	Input.action_press("move_left")
	await physics_frame
	await _tap_action("attack")
	var free_face := -player.global_transform.basis.z
	free_face.y = 0.0
	free_face = free_face.normalized()
	var left_dir: Vector3 = -camera.get_flat_right()
	Input.action_release("move_left")
	ok = ok and free_face.dot(left_dir) > 0.75
	if free_face.dot(left_dir) <= 0.75:
		printerr("FAIL disabled lock assist still aimed at enemy, face=", free_face, " left=", left_dir)
	if gm:
		gm.set_lock_assist_enabled(true)
	if ok:
		print("PASS lock assist soft and hard lock")
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _check_lock_release_rules() -> bool:
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for lock release")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.player_damage = 1
		gm.set_lock_assist_enabled(true)
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var enemy := scene.get_node_or_null("Enemy") as Node3D
	var other := scene.get_node_or_null("EnemyBrute") as Node3D
	if player == null or enemy == null or other == null:
		printerr("FAIL lock release nodes")
		scene.queue_free()
		await process_frame
		return false
	for node in get_nodes_in_group("enemies"):
		if node != enemy and node != other:
			node.queue_free()
	await process_frame
	player.global_position = Vector3(0.0, 0.1, 0.0)
	enemy.global_position = Vector3(0.0, 0.1, -2.4)
	other.global_position = Vector3(2.6, 0.1, -2.0)
	await physics_frame
	await _tap_action("lock_on")
	var locked := player.get_hard_lock_target() as Node3D
	var ok := locked == enemy or locked == other
	if not ok:
		printerr("FAIL lock release setup did not capture a target")
	if locked != null and locked.has_method("kill_now"):
		locked.kill_now()
	await physics_frame
	await physics_frame
	var retargeted := player.get_hard_lock_target() as Node3D
	ok = ok and retargeted != null and retargeted != locked
	if retargeted == null or retargeted == locked:
		printerr("FAIL lock did not move to nearby enemy after death")
	if retargeted != null and is_instance_valid(retargeted):
		retargeted.global_position = player.global_position + Vector3(0.0, 0.0, -15.6)
		await physics_frame
		await physics_frame
		ok = ok and player.get_hard_lock_target() == null
		if player.get_hard_lock_target() != null:
			printerr("FAIL lock stayed on target farther than 15 m")
	player.global_position = Vector3(0.0, 0.1, 1.5)
	var survivor := enemy if enemy != null and is_instance_valid(enemy) else other
	if survivor != null and is_instance_valid(survivor):
		survivor.global_position = Vector3(0.0, 0.1, -1.2)
		await physics_frame
		await _tap_action("lock_on")
		ok = ok and player.get_hard_lock_target() == survivor
		var wall := StaticBody3D.new()
		wall.collision_layer = 1
		wall.collision_mask = 0
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.4, 2.4, 0.4)
		shape.shape = box
		wall.add_child(shape)
		scene.add_child(wall)
		wall.global_position = Vector3(0.0, 1.2, 0.15)
		var hidden_for := 0.0
		var hidden_frames := 0
		while hidden_for <= 1.15 and player.get_hard_lock_target() != null and hidden_frames < 180:
			await physics_frame
			hidden_for += player.get_physics_process_delta_time()
			hidden_frames += 1
		ok = ok and player.get_hard_lock_target() == null
		if player.get_hard_lock_target() != null:
			printerr("FAIL lock stayed after target hid behind a wall")
		wall.queue_free()
	if ok:
		print("PASS lock release rules")
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func gm_has_save() -> bool:
	var gm := root.get_node_or_null("GameManager")
	return gm != null and gm.has_method("has_save") and bool(gm.has_save())


func _backup_save_files() -> Dictionary:
	var backup := {}
	for path in ["user://save.json", "user://save.json.bak", "user://save.json.tmp"]:
		backup[path] = FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else null
	return backup


func _restore_save_files(backup: Dictionary) -> void:
	for path in backup.keys():
		var value: Variant = backup[path]
		if value == null:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		else:
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file:
				file.store_string(str(value))
				file.close()


func _check_balance_data() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager for balance data")
		return false
	gm.load_balance()
	gm._reset_run()
	var player_data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/player.json"))
	var buildings: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings.json"))
	var enemies: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var rewards: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/rewards.json"))
	var equipment: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/equipment.json"))
	var ok := player_data is Dictionary and buildings is Dictionary and enemies is Dictionary and rewards is Dictionary and equipment is Dictionary
	if ok:
		ok = gm.default_health == int(player_data["health"])
		ok = ok and gm.forge_cost == int(buildings["forge"]["cost"])
		ok = ok and gm.chest_reward == int(rewards["chest"])
		ok = ok and int(gm.enemy_stats("chaser").get("health", 0)) == int(enemies["chaser"]["health"])
		ok = ok and gm.default_damage == int(player_data["damage"])
		ok = ok and gm.default_health == 50 and gm.default_damage == 10
		ok = ok and gm.forge_damage_bonus == 10 and gm.infirmary_health_bonus == 20
		ok = ok and int(gm.enemy_stats("chaser").get("health", 0)) == 30
		ok = ok and int(gm.enemy_stats("chaser").get("damage", 0)) == 10
		ok = ok and int(gm.enemy_stats("brute").get("health", 0)) == 80
		ok = ok and int(gm.enemy_stats("brute").get("damage", 0)) == 20
		ok = ok and int(gm.enemy_stats("mimic").get("health", 0)) == 50
		ok = ok and int(gm.enemy_stats("mimic").get("damage", 0)) == 20
		ok = ok and int(gm._classes["warrior"]["health"]) == 70
		ok = ok and int(equipment["weapons"]["sword"]["damage"]) == 20
		ok = ok and int(gm._classes["shield"]["health"]) == 100
		ok = ok and int(equipment["weapons"]["crossbow"]["damage"]) == 20
		ok = ok and float(equipment["weapons"]["sword"]["speed"]) == 5.2
		ok = ok and float(equipment["weapons"]["crossbow"]["range"]) == 19.2
		ok = ok and not gm._classes["warrior"].has("damage") and not gm._classes["archer"].has("bolt_speed")
		ok = ok and int(gm.enemy_stats("chaser").get("crystals", 0)) == 3
		ok = ok and int(gm.enemy_stats("brute").get("crystals", 0)) == 6
		ok = ok and int(gm.enemy_stats("mimic").get("crystals", 0)) == 8
		ok = ok and str(gm.enemy_stats("chaser").get("part_name", "")) == "часть преследователя"
		ok = ok and str(gm.enemy_stats("brute").get("part_name", "")) == "часть громилы"
		ok = ok and str(gm.enemy_stats("mimic").get("part_name", "")) == "часть мимика"
	if not ok:
		printerr("FAIL balance data is not read from data/")
		return false
	print("PASS balance data")
	return true


func _check_crystals_and_parts() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager for crystals")
		return false
	gm.clear_save_file()
	gm._reset_run()
	var old_save := {
		"version": 1,
		"coins": 11,
		"forge_built": false,
		"infirmary_built": false,
		"class_id": "warrior",
	}
	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	if file == null:
		printerr("FAIL write old coin save")
		return false
	file.store_string(JSON.stringify(old_save))
	file.close()
	var ok: bool = gm.load_game()
	ok = ok and gm.crystals == 11 and gm.class_id == "warrior"
	if gm.crystals != 11:
		printerr("FAIL old coin save did not load as crystals")

	gm._reset_run()
	gm.progress_loaded = true
	gm.ui_busy = false
	gm.is_dead = false
	gm.god_mode = true
	gm.heal_player_full()
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for crystals")
		return false
	paused = false
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var enemy := scene.get_node_or_null("Enemy")
	var player := scene.get_node_or_null("Player") as Node3D
	if enemy == null or player == null or not enemy.has_method("kill_now"):
		printerr("FAIL dungeon nodes for crystal drop")
		scene.queue_free()
		await process_frame
		return false
	enemy.kill_now()
	await process_frame
	await physics_frame
	var crystal := scene.get_node_or_null("CoinPickup") as Node3D
	var part := scene.get_node_or_null("PartPickup") as Node3D
	ok = ok and crystal != null and part != null
	if crystal == null or part == null:
		printerr("FAIL enemy did not drop crystal and part")
	else:
		var crystal_pos: Vector3 = crystal.global_position
		var part_pos: Vector3 = part.global_position
		player.global_position = crystal_pos
		for _i in 8:
			await physics_frame
		if is_instance_valid(part):
			player.global_position = part_pos
			for _j in 8:
				await physics_frame
		ok = ok and gm.crystals == 3
		ok = ok and gm.part_count("chaser") == 1
		ok = ok and gm.parts_summary().contains("часть преследователя")
		if gm.crystals != 3 or gm.part_count("chaser") != 1:
			printerr("FAIL pickup did not add crystals or parts, crystals=", gm.crystals, " parts=", gm.part_count("chaser"))
	var hud_coins := scene.get_node_or_null("Hud/CoinsLabel") as Label
	var hud_parts := scene.get_node_or_null("Hud/PartsLabel") as Label
	ok = ok and hud_coins != null and hud_coins.text == "Кристаллы: 3"
	ok = ok and hud_parts != null and hud_parts.text.contains("часть преследователя")
	if hud_coins == null or hud_coins.text != "Кристаллы: 3":
		printerr("FAIL HUD did not show crystals")
	scene.queue_free()
	await process_frame
	paused = false
	gm.god_mode = false
	gm.progress_loaded = false
	gm._reset_run()
	gm.clear_save_file()
	if not ok:
		printerr("FAIL crystals and parts")
		return false
	print("PASS crystals and parts")
	return true


func _check_attack_phases() -> bool:
	var packed := load("res://scenes/village.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load village for attack phases")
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
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	if player == null or not player.has_method("get_attack_phase"):
		printerr("FAIL attack phase nodes")
		scene.queue_free()
		await process_frame
		return false
	await _tap_action("attack")
	var mesh := player.get_node_or_null("Mesh") as MeshInstance3D
	for _i in 4:
		await process_frame
		if mesh != null and mesh.scale.y < 0.95:
			break
	var ok := str(player.get_attack_phase()) == "windup" or str(player.get_attack_phase()) == "active"
	ok = ok and player.scale == Vector3.ONE
	ok = ok and mesh != null and mesh.scale.y < 0.95
	if str(player.get_attack_phase()) == "windup":
		ok = ok and not bool(player.is_hitbox_active())
	if not ok:
		printerr("FAIL attack windup phase, phase=", player.get_attack_phase(), " body=", player.scale, " mesh=", mesh.scale if mesh else Vector3.ZERO)
	var saw_active := false
	var start := player.global_position
	Input.action_press("move_forward")
	for _i in 24:
		await physics_frame
		if str(player.get_attack_phase()) == "active":
			saw_active = true
			ok = ok and bool(player.is_hitbox_active())
			break
	Input.action_release("move_forward")
	ok = ok and saw_active
	if not saw_active:
		printerr("FAIL attack never entered active phase")
	var queued := false
	for _i in 24:
		await physics_frame
		if str(player.get_attack_phase()) == "recovery":
			await _tap_action("attack")
			queued = true
			break
	ok = ok and queued
	var saw_second := false
	for _i in 30:
		await physics_frame
		if queued and str(player.get_attack_phase()) == "windup":
			saw_second = true
			break
	ok = ok and saw_second
	if not queued or not saw_second:
		printerr("FAIL recovery click was not queued into the next attack")
	var moved := player.global_position.distance_to(start)
	ok = ok and moved < 1.6
	if moved >= 1.6:
		printerr("FAIL attack did not slow movement, moved=", moved)
	if ok:
		print("PASS attack phases and queue")
	scene.queue_free()
	await process_frame
	paused = false
	if gm:
		gm._restore_hitstop()
	return ok


func _check_roll_and_hitstop() -> bool:
	var packed := load("res://scenes/village.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load village for roll")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.god_mode = false
		gm.heal_player_full()
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var camera := scene.get_node_or_null("CameraRig")
	if player == null or gm == null:
		printerr("FAIL roll nodes")
		scene.queue_free()
		await process_frame
		return false
	var health_before: float = gm.player_health
	await _tap_action("roll")
	for _i in 4:
		await physics_frame
	player.receive_hit(1)
	var ok: bool = is_equal_approx(gm.player_health, health_before)
	if not ok:
		printerr("FAIL roll did not grant invulnerability")
	for _i in 24:
		await physics_frame
	gm.request_hitstop(0.06)
	ok = ok and Engine.time_scale < 0.2
	if camera and camera.has_method("add_trauma"):
		camera.add_trauma(0.4)
		ok = ok and float(camera.get_trauma()) > 0.0
	var waited := 0.0
	while waited < 0.12 and Engine.time_scale < 0.99:
		await process_frame
		waited += 0.02
	# Hit-stop ends on real time inside GameManager.
	for _i in 8:
		await process_frame
	ok = ok and is_equal_approx(Engine.time_scale, 1.0)
	if not is_equal_approx(Engine.time_scale, 1.0):
		printerr("FAIL hitstop did not restore time scale, scale=", Engine.time_scale)
	if ok:
		print("PASS roll invulnerability and hitstop")
	scene.queue_free()
	await process_frame
	paused = false
	gm._restore_hitstop()
	return ok


func _check_enemy_windup() -> bool:
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for enemy windup")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.god_mode = false
		gm.heal_player_full()
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as Node3D
	var enemy := scene.get_node_or_null("Enemy") as Node3D
	if player == null or enemy == null or gm == null:
		printerr("FAIL enemy windup nodes")
		scene.queue_free()
		await process_frame
		return false
	for node in get_nodes_in_group("enemies"):
		if node != enemy:
			node.queue_free()
	await process_frame
	player.global_position = Vector3(0.0, 0.1, 0.0)
	enemy.global_position = Vector3(0.0, 0.1, -1.0)
	var health_before: float = gm.player_health
	await physics_frame
	await physics_frame
	var ok: bool = is_equal_approx(gm.player_health, health_before)
	if not ok:
		printerr("FAIL enemy hit before windup finished")
	var hit := false
	for _i in 40:
		await physics_frame
		if gm.player_health < health_before:
			hit = true
			break
	ok = ok and hit
	if not hit:
		printerr("FAIL enemy windup never dealt damage")
	if ok:
		print("PASS enemy attack windup")
	scene.queue_free()
	await process_frame
	paused = false
	gm._restore_hitstop()
	gm.heal_player_full()
	return ok


func _check_save_and_class_reset() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager for save")
		return false
	gm.clear_save_file()
	gm._reset_run()
	gm.choose_class("rogue")
	gm.add_crystals(20)
	gm.add_part("chaser")
	gm.forge_built = true
	gm.save_game()
	gm._reset_run()
	var ok: bool = gm.load_game()
	ok = ok and gm.class_id == "rogue" and gm.crystals == 20 and gm.forge_built
	ok = ok and gm.part_count("chaser") == 1
	gm.witch_curse_test = false
	gm.player_health = 1
	gm.damage_player(1.0, "enemy", "Преследователь")
	await process_frame
	await process_frame
	var death_screen := root.get_node_or_null("GameOver")
	ok = ok and death_screen != null and not gm.has_save()
	ok = ok and str(gm.death_stats.get("phrase", "")) == "Подземелье забрало тебя"
	ok = ok and str(gm.death_stats.get("killer", "")) == "Преследователь"
	ok = ok and str(gm.death_stats.get("class_title", "")) == "Ловкач"
	if death_screen == null or gm.has_save():
		printerr("FAIL death did not wipe the save before the death screen")
	if death_screen != null:
		var title := death_screen.get_node_or_null("Center/VBox/Title") as Label
		ok = ok and title != null and title.text == "Подземелье забрало тебя"
		var restart := death_screen.get_node_or_null("Center/VBox/RestartButton") as Button
		if restart:
			restart.pressed.emit()
		await process_frame
		await process_frame
	var death_menu := root.get_node_or_null("MainMenu")
	ok = ok and death_menu != null
	if death_menu == null:
		printerr("FAIL death screen did not return to the main menu")
	if death_menu:
		death_menu.queue_free()
		await process_frame
	if root.get_node_or_null("GameOver"):
		root.get_node_or_null("GameOver").queue_free()
		await process_frame
	paused = false
	gm.is_dead = false
	gm.ui_busy = false
	gm.choose_class("rogue")
	gm.add_crystals(20)
	gm.forge_built = true
	gm.save_game()
	gm.set_witch_curse_test(true)
	gm.crystals = 3
	gm.coins = 3
	gm.player_health = 1
	gm.damage_player(1.0, "enemy", "Громила")
	await process_frame
	await process_frame
	var curse_screen := root.get_node_or_null("GameOver")
	ok = ok and curse_screen != null and gm.has_save()
	if curse_screen != null:
		var curse_title := curse_screen.get_node_or_null("Center/VBox/Title") as Label
		ok = ok and curse_title != null and curse_title.text == "Ведьма не отпускает тебя…"
	var curse_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - curse_started < 2200 and root.get_node_or_null("Village") == null:
		await process_frame
	ok = ok and gm.class_id == "rogue" and gm.crystals == 20 and gm.forge_built and gm.has_save()
	if gm.class_id != "rogue" or gm.crystals != 20 or not gm.forge_built:
		printerr("FAIL test curse did not roll back to the last save")
	gm.set_witch_curse_test(false)
	var cursed_village := root.get_node_or_null("Village")
	if cursed_village:
		cursed_village.queue_free()
		await process_frame
	if root.get_node_or_null("GameOver"):
		root.get_node_or_null("GameOver").queue_free()
		await process_frame
	paused = false
	gm.start_new_game()
	await process_frame
	await process_frame
	ok = ok and not gm.has_class() and gm.crystals == 0 and not gm.forge_built
	var new_game_save: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	ok = ok and new_game_save is Dictionary and str(new_game_save.get("class_id", "x")) == ""
	if gm.has_class():
		printerr("FAIL new game kept the class")
	gm.reset_class()
	ok = ok and not gm.has_class()
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	ok = ok and saved is Dictionary and str(saved.get("class_id", "x")) == ""
	var started_village := root.get_node_or_null("Village")
	if started_village:
		started_village.queue_free()
		await process_frame
	paused = false
	gm.is_dead = false
	gm.ui_busy = false
	for _i in 4:
		await process_frame
		var game_over := root.get_node_or_null("GameOver")
		if game_over:
			game_over.queue_free()
			await process_frame
			break
	paused = false
	gm.is_dead = false
	gm.ui_busy = false
	if not ok:
		printerr("FAIL save, death reset, or class reset")
		return false
	print("PASS save and class reset")
	return true


func _check_review_fixes() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager for review fixes")
		return false
	gm.clear_save_file()
	gm._reset_run()
	gm.progress_loaded = false
	gm.choose_class("warrior")
	gm.add_crystals(9)
	gm.save_game()
	var before := FileAccess.get_file_as_string("user://save.json")
	gm._reset_run()
	gm.progress_loaded = false
	gm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var after := FileAccess.get_file_as_string("user://save.json")
	var ok := before == after and before.contains("warrior")
	if not ok:
		printerr("FAIL closing the menu overwrote the save")
	gm.progress_loaded = true
	gm.crystals = 4
	gm.coins = 4
	gm.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	var saved_close: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	ok = ok and saved_close is Dictionary and int(saved_close.get("crystals", -1)) == 4
	if not (saved_close is Dictionary and int(saved_close.get("crystals", -1)) == 4):
		printerr("FAIL closing a loaded level did not save progress")
	gm.progress_loaded = false

	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for review fixes")
		return false
	paused = false
	gm.ui_busy = false
	gm.is_dead = false
	gm.god_mode = true
	gm.player_damage = 1
	gm.heal_player_full()
	var lock_was: bool = gm.lock_assist_enabled
	gm.set_lock_assist_enabled(false)
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var leftover_over := root.get_node_or_null("GameOver")
	if leftover_over:
		leftover_over.queue_free()
		await process_frame
	paused = false
	gm.is_dead = false
	gm.ui_busy = false
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var enemy := scene.get_node_or_null("Enemy") as Node3D
	var chest := scene.get_node_or_null("LootChest") as Node3D
	var camera := scene.get_node_or_null("CameraRig")
	if player == null or enemy == null or chest == null:
		printerr("FAIL review fix nodes")
		scene.queue_free()
		await process_frame
		gm.set_lock_assist_enabled(lock_was)
		return false
	for node in get_nodes_in_group("enemies"):
		if node != enemy:
			node.queue_free()
	await process_frame
	player.global_position = Vector3(8.0, 0.1, 8.0)
	enemy.receive_hit(1)
	await process_frame
	for _i in 24:
		await process_frame
		await physics_frame
	var mesh := enemy.get_node_or_null("Mesh") as MeshInstance3D
	ok = ok and mesh != null and mesh.scale.is_equal_approx(Vector3.ONE) and absf(mesh.rotation.x) < 0.05
	if mesh == null or not mesh.scale.is_equal_approx(Vector3.ONE) or absf(mesh.rotation.x) >= 0.05:
		printerr("FAIL enemy pose did not restore after hit, scale=", mesh.scale if mesh else Vector3.ZERO, " rot=", mesh.rotation.x if mesh else -1.0)

	gm._restore_hitstop()
	if camera and camera.has_method("get_trauma"):
		camera.set("_trauma", 0.0)
	enemy.global_position = Vector3(8.0, 0.1, -8.0)
	player.global_position = chest.global_position + Vector3(0.0, 0.1, 1.15)
	player.rotation.y = 0.0
	if camera:
		camera.set("_yaw", 0.0)
		if camera.has_method("_apply_rig"):
			camera._apply_rig()
	await physics_frame
	await _tap_action("attack")
	var chest_hit := false
	var hitbox := player.get_node_or_null("Hitbox") as Area3D
	var chest_hurt := chest.get_node_or_null("Hurtbox") as Area3D
	for _i in 20:
		await physics_frame
		if hitbox and chest_hurt and hitbox.monitoring and hitbox.overlaps_area(chest_hurt):
			chest_hit = true
			break
	ok = ok and chest_hit
	if not chest_hit:
		printerr("FAIL chest attack did not reach the chest")
	ok = ok and is_equal_approx(Engine.time_scale, 1.0) and not gm.hitstop_active
	if camera and camera.has_method("get_trauma"):
		ok = ok and float(camera.get_trauma()) <= 0.001
	if not is_equal_approx(Engine.time_scale, 1.0) or gm.hitstop_active:
		printerr("FAIL chest hit started hitstop")
	if camera and camera.has_method("get_trauma") and float(camera.get_trauma()) > 0.001:
		printerr("FAIL chest hit shook the camera")

	gm._restore_hitstop()
	if camera and camera.has_method("get_trauma"):
		camera.set("_trauma", 0.0)
	player.global_position = Vector3(8.0, 0.1, 8.0)
	enemy.global_position = Vector3(0.0, 0.1, -2.0)
	await physics_frame
	var health := enemy.get_node_or_null("Health")
	var health_before := int(health.get("current")) if health else -1
	var shot := (load("res://entities/player/projectile.tscn") as PackedScene).instantiate() as Area3D
	scene.add_child(shot)
	var shot_from := enemy.global_position + Vector3(0.0, 0.75, 1.8)
	var shot_to := enemy.global_position + Vector3(0.0, 0.75, 0.0)
	shot.global_position = shot_from
	if shot.has_method("setup"):
		shot.setup(shot_to - shot_from, 20)
	var arrow_hit := false
	for _i in 20:
		await physics_frame
		if health and int(health.get("current")) < health_before:
			arrow_hit = true
			break
	ok = ok and arrow_hit
	if not arrow_hit:
		printerr("FAIL arrow did not hit the enemy, health=", health.get("current") if health else -1)
	ok = ok and gm.hitstop_active
	if not gm.hitstop_active:
		printerr("FAIL arrow hit did not start hitstop")
	if camera and camera.has_method("get_trauma"):
		ok = ok and float(camera.get_trauma()) > 0.0
		if float(camera.get_trauma()) <= 0.0:
			printerr("FAIL arrow hit did not shake the camera")
	gm._restore_hitstop()
	gm.set_lock_assist_enabled(lock_was)
	gm.god_mode = false
	if ok:
		print("PASS review fixes")
	scene.queue_free()
	await process_frame
	paused = false
	return ok


func _reveal_and_kill_mimic(scene: Node) -> void:
	var mimic_chest := scene.get_node_or_null("MimicChest")
	if mimic_chest != null and mimic_chest.has_method("receive_hit"):
		mimic_chest.receive_hit(1)
	await process_frame
	await process_frame
	for enemy in get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()
	await process_frame
	await process_frame
	await process_frame


func _dismiss_clear_choice() -> void:
	var gm := root.get_node_or_null("GameManager")
	for _i in 4:
		await process_frame
		var choice := root.get_node_or_null("Dungeon/ClearChoice")
		if choice:
			choice.queue_free()
			await process_frame
			break
	if gm:
		gm.ui_busy = false
		gm.set_notice("")


func _free_named(node_name: String) -> void:
	var node := root.get_node_or_null(node_name)
	if node:
		node.queue_free()
		await process_frame


func _check_return_stone() -> bool:
	var gm := root.get_node_or_null("GameManager")
	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if gm == null or packed == null:
		printerr("FAIL return stone setup")
		return false
	paused = false
	gm.ui_busy = false
	gm.is_dead = false
	gm.god_mode = true
	gm.heal_player_full()
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var ok: bool = gm.has_return_stone
	if not ok:
		printerr("FAIL dungeon entry did not grant the return stone")
	var player := scene.get_node_or_null("Player") as Node3D
	if player == null:
		printerr("FAIL return stone player missing")
		scene.queue_free()
		await process_frame
		return false

	Input.action_press("return_stone")
	var hold_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - hold_started < 900:
		await physics_frame
	ok = ok and gm.has_return_stone and gm.return_stone_hold > 0.2 and gm.return_stone_hold < 2.5
	ok = ok and root.get_node_or_null("Dungeon") != null
	if gm.return_stone_hold <= 0.2 or gm.return_stone_hold >= 2.5:
		printerr("FAIL short hold did not charge the stone, hold=", gm.return_stone_hold)
	Input.action_release("return_stone")
	await physics_frame
	await physics_frame
	ok = ok and gm.return_stone_hold <= 0.001
	if gm.return_stone_hold > 0.001:
		printerr("FAIL releasing H did not cancel the stone hold")

	gm.god_mode = false
	gm.heal_player_full()
	Input.action_press("return_stone")
	var interrupt_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - interrupt_started < 400:
		await physics_frame
	gm.damage_player(10)
	await physics_frame
	ok = ok and gm.return_stone_hold <= 0.001 and root.get_node_or_null("Dungeon") != null
	if gm.return_stone_hold > 0.001:
		printerr("FAIL damage did not interrupt the stone hold")
	var stay_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - stay_started < 2600:
		await physics_frame
	ok = ok and root.get_node_or_null("Dungeon") != null and gm.has_return_stone
	if root.get_node_or_null("Dungeon") == null:
		printerr("FAIL interrupted hold still returned home")
	Input.action_release("return_stone")
	await physics_frame

	gm.god_mode = true
	Input.action_press("return_stone")
	var full_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - full_started < 2800 and root.get_node_or_null("Village") == null:
		await physics_frame
	Input.action_release("return_stone")
	await process_frame
	await process_frame
	ok = ok and not gm.has_return_stone and root.get_node_or_null("Village") != null
	if gm.has_return_stone or root.get_node_or_null("Village") == null:
		printerr("FAIL full stone hold did not return home and take the stone")
	await _free_named("Village")
	await _free_named("Dungeon")

	scene = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	ok = ok and gm.has_return_stone
	if not gm.has_return_stone:
		printerr("FAIL next dungeon entry did not grant the stone again")
	var exit_door := scene.get_node_or_null("ExitDoor")
	if exit_door != null and exit_door.has_method("interact"):
		exit_door.interact(scene.get_node_or_null("Player"))
	await process_frame
	await process_frame
	ok = ok and gm.has_return_stone and root.get_node_or_null("Dungeon") != null and root.get_node_or_null("Village") == null
	ok = ok and scene.get_node_or_null("ClearChoice") == null and not gm.ui_busy
	if root.get_node_or_null("Village") != null or scene.get_node_or_null("ClearChoice") != null:
		printerr("FAIL sealed exit opened a window or left the dungeon")
	await _free_named("Dungeon")

	scene = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	for enemy in get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()
	await process_frame
	await process_frame
	await process_frame
	exit_door = scene.get_node_or_null("ExitDoor")
	ok = ok and exit_door != null and exit_door.has_method("is_open") and not bool(exit_door.is_open())
	if exit_door == null or not exit_door.has_method("is_open") or bool(exit_door.is_open()):
		printerr("FAIL closed mimic still counted as a cleared room")
	await _reveal_and_kill_mimic(scene)
	await process_frame
	await physics_frame
	var clear_player := scene.get_node_or_null("Player") as Node3D
	if clear_player:
		clear_player.global_position = Vector3(0.0, 0.1, 0.0)
	await process_frame
	await physics_frame
	exit_door = scene.get_node_or_null("ExitDoor")
	var choice := scene.get_node_or_null("ClearChoice")
	ok = ok and choice == null and not gm.ui_busy
	ok = ok and exit_door != null and exit_door.has_method("is_open") and bool(exit_door.is_open())
	var notice_label := scene.get_node_or_null("Hud/NoticeLabel") as Label
	var prompt_label := scene.get_node_or_null("Hud/PromptLabel") as Label
	ok = ok and notice_label != null and notice_label.text == "Дверь выхода открыта"
	ok = ok and prompt_label != null and prompt_label.text != "Дверь выхода открыта"
	if notice_label == null or notice_label.text != "Дверь выхода открыта":
		printerr("FAIL clear notice missing, text=", notice_label.text if notice_label else "")
	if prompt_label != null and prompt_label.text == "Дверь выхода открыта":
		printerr("FAIL door-open notice duplicated on the prompt label")
	if choice != null or gm.ui_busy:
		printerr("FAIL clear opened a choice window before the door")
	if exit_door == null or not exit_door.has_method("is_open") or not bool(exit_door.is_open()):
		printerr("FAIL clear did not open the exit door")
	if scene.has_method("spawn_enemy"):
		scene.spawn_enemy(Vector3(2.0, 0.1, 0.0))
	await process_frame
	await process_frame
	exit_door = scene.get_node_or_null("ExitDoor")
	ok = ok and exit_door != null and exit_door.has_method("is_open") and not bool(exit_door.is_open())
	if exit_door == null or not exit_door.has_method("is_open") or bool(exit_door.is_open()):
		printerr("FAIL spawned enemy left the exit door open")
	for enemy in get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()
	await process_frame
	await process_frame
	await process_frame
	exit_door = scene.get_node_or_null("ExitDoor")
	ok = ok and exit_door != null and exit_door.has_method("is_open") and bool(exit_door.is_open())
	if exit_door == null or not exit_door.has_method("is_open") or not bool(exit_door.is_open()):
		printerr("FAIL exit door did not reopen after the spawned enemy died")
	if exit_door != null and exit_door.has_method("interact"):
		exit_door.interact(scene.get_node_or_null("Player"))
	await process_frame
	choice = scene.get_node_or_null("ClearChoice")
	ok = ok and choice != null and gm.ui_busy
	if choice == null:
		printerr("FAIL door interact did not offer a choice")
	else:
		var deeper := choice.get_node_or_null("Panel/Center/VBox/DeeperButton") as Button
		if deeper:
			deeper.pressed.emit()
		await process_frame
		var title := choice.get_node_or_null("Panel/Center/VBox/Title") as Label
		ok = ok and title != null and title.text == "уровень 2 в разработке"
		if title == null or title.text != "уровень 2 в разработке":
			printerr("FAIL deeper choice did not show the level 2 stub")
		var village_button := choice.get_node_or_null("Panel/Center/VBox/VillageButton") as Button
		if village_button:
			village_button.pressed.emit()
		await process_frame
		await process_frame
		ok = ok and root.get_node_or_null("Village") != null
		if root.get_node_or_null("Village") == null:
			printerr("FAIL deeper stub did not return to the village")
	await _free_named("Village")
	await _free_named("Dungeon")

	scene = packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	for enemy in get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()
	await process_frame
	await process_frame
	await _reveal_and_kill_mimic(scene)
	exit_door = scene.get_node_or_null("ExitDoor")
	if exit_door != null and exit_door.has_method("interact"):
		exit_door.interact(scene.get_node_or_null("Player"))
	await process_frame
	choice = scene.get_node_or_null("ClearChoice")
	ok = ok and choice != null
	if choice != null:
		var up := choice.get_node_or_null("Panel/Center/VBox/UpButton") as Button
		ok = ok and up != null and not up.disabled
		if up:
			up.pressed.emit()
		await process_frame
		await process_frame
	ok = ok and not gm.has_return_stone and root.get_node_or_null("Village") != null
	if gm.has_return_stone or root.get_node_or_null("Village") == null:
		printerr("FAIL inserting the return stone did not go up")
	await _free_named("Village")
	await _free_named("Dungeon")
	gm.god_mode = false
	gm.ui_busy = false
	paused = false
	if not ok:
		printerr("FAIL return stone")
		return false
	print("PASS return stone")
	return true


func _check_classes_v1() -> bool:
	var gm := root.get_node_or_null("GameManager")
	if gm == null:
		printerr("FAIL GameManager for classes v1")
		return false
	paused = false
	gm.ui_busy = false
	gm.is_dead = false
	gm.god_mode = false
	gm._reset_run()
	gm.heal_player_full()
	var ok := true

	gm.cheat_set_class("shield")
	ok = ok and is_equal_approx(gm.armor_damage_taken, 0.55)
	ok = ok and gm.player_max_health == 100.0
	gm.damage_player(10.0)
	ok = ok and is_equal_approx(gm.player_health, 94.5)
	if not is_equal_approx(gm.player_health, 94.5):
		printerr("FAIL heavy armor did not keep fractional damage, hp=", gm.player_health)
	gm.heal_player_full()
	gm.damage_player(1.0)
	ok = ok and is_equal_approx(gm.player_health, 99.0)
	if not is_equal_approx(gm.player_health, 99.0):
		printerr("FAIL armor did not keep the minimum 1 HP hit, hp=", gm.player_health)
	gm.set_blocking(true)
	gm.heal_player_full()
	gm.damage_player(10.0)
	ok = ok and is_equal_approx(gm.player_health, 100.0)
	if not is_equal_approx(gm.player_health, 100.0):
		printerr("FAIL shield block did not zero the hit")
	gm.set_blocking(false)

	gm.cheat_set_class("warrior")
	ok = ok and is_equal_approx(gm.armor_damage_taken, 0.75)
	ok = ok and gm.skill_damage() == 40
	if gm.skill_damage() != 40:
		printerr("FAIL warrior skill damage is not double, skill=", gm.skill_damage())
	gm.damage_player(10.0)
	ok = ok and is_equal_approx(gm.player_health, 62.5)
	if not is_equal_approx(gm.player_health, 62.5):
		printerr("FAIL light armor did not take 75 percent, hp=", gm.player_health)

	gm.cheat_set_class("rogue")
	ok = ok and is_equal_approx(gm.armor_damage_taken, 1.0)
	gm.damage_player(10.0)
	ok = ok and is_equal_approx(gm.player_health, 40.0)
	if not is_equal_approx(gm.player_health, 40.0):
		printerr("FAIL rogue armor should pass full damage, hp=", gm.player_health)

	gm.cheat_set_class("archer")
	ok = ok and is_equal_approx(gm.armor_damage_taken, 1.0)
	ok = ok and str(gm.skill_name) == "Сокрытие"
	gm.damage_player(10.0)
	ok = ok and is_equal_approx(gm.player_health, 40.0)

	var village_packed := load("res://scenes/village.tscn") as PackedScene
	if village_packed == null:
		printerr("FAIL load village for classes v1")
		return false
	gm.cheat_set_class("rogue")
	gm.god_mode = true
	var village := village_packed.instantiate()
	root.add_child(village)
	await process_frame
	await physics_frame
	var village_player := village.get_node_or_null("Player") as CharacterBody3D
	if village_player == null:
		printerr("FAIL village player for rogue dash")
		village.queue_free()
		await process_frame
		return false
	village_player.global_position = Vector3(0.0, 0.1, 0.0)
	village_player.rotation.y = 0.0
	await physics_frame
	var dash_start := village_player.global_position
	await _tap_action("skill")
	var saw_ghost := false
	var dash_until := Time.get_ticks_msec()
	while Time.get_ticks_msec() - dash_until < 280:
		await physics_frame
		for child in village.get_children():
			if child.name == "PhaseGhost":
				saw_ghost = true
	var dash_moved := village_player.global_position.distance_to(dash_start)
	ok = ok and saw_ghost
	if not saw_ghost:
		printerr("FAIL rogue dash did not leave phase afterimages")
	var roll_cool := Time.get_ticks_msec()
	while Time.get_ticks_msec() - roll_cool < 50:
		await physics_frame
	village_player.global_position = Vector3(0.0, 0.1, 0.0)
	village_player.rotation.y = 0.0
	await physics_frame
	var roll_start := village_player.global_position
	await _tap_action("roll")
	for _roll_wait in 4:
		await physics_frame
	var roll_until := Time.get_ticks_msec()
	while Time.get_ticks_msec() - roll_until < 320:
		await physics_frame
	var roll_moved := village_player.global_position.distance_to(roll_start)
	ok = ok and dash_moved > roll_moved + 0.4
	if dash_moved <= roll_moved + 0.4:
		printerr("FAIL rogue dash was not longer than roll, dash=", dash_moved, " roll=", roll_moved)
	village.queue_free()
	await process_frame

	var packed := load("res://scenes/dungeon.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load dungeon for classes v1")
		return false
	gm.ui_busy = false
	gm.god_mode = true
	gm.heal_player_full()
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as CharacterBody3D
	var enemy := scene.get_node_or_null("Enemy") as Node3D
	var brute := scene.get_node_or_null("EnemyBrute") as Node3D
	if player == null or enemy == null or brute == null:
		printerr("FAIL classes v1 dungeon nodes")
		scene.queue_free()
		await process_frame
		return false
	for node in get_nodes_in_group("enemies"):
		if node != enemy and node != brute:
			node.set_physics_process(false)
			node.global_position = Vector3(40.0, 0.1, 40.0)
	brute.set_physics_process(false)
	brute.global_position = Vector3(-20.0, 0.1, -20.0)
	enemy.set_physics_process(true)
	var health := enemy.get_node_or_null("Health")
	if health:
		health.set("max_health", 200)
		health.set("current", 200)
	gm._restore_hitstop()

	gm.cheat_set_class("shield")
	player.global_position = Vector3(0.0, 0.1, 0.0)
	player.rotation.y = 0.0
	enemy.global_position = Vector3(0.0, 0.1, -2.0)
	await physics_frame
	var shield_start := enemy.global_position
	enemy.receive_hit(gm.player_damage)
	ok = ok and enemy.has_method("is_stunned") and bool(enemy.is_stunned())
	if not enemy.has_method("is_stunned") or not bool(enemy.is_stunned()):
		printerr("FAIL shield hit did not stun the enemy")
	gm._restore_hitstop()
	for _i in 12:
		await physics_frame
	var shield_knock := enemy.global_position.distance_to(shield_start)
	enemy.set_physics_process(true)
	gm.cheat_set_class("warrior")
	enemy.global_position = Vector3(0.0, 0.1, -2.0)
	await physics_frame
	var warrior_start := enemy.global_position
	enemy.receive_hit(gm.player_damage)
	gm._restore_hitstop()
	for _i in 12:
		await physics_frame
	var warrior_knock := enemy.global_position.distance_to(warrior_start)
	ok = ok and shield_knock > warrior_knock + 0.15
	if shield_knock <= warrior_knock + 0.15:
		printerr("FAIL shield knockback was not stronger, shield=", shield_knock, " warrior=", warrior_knock)

	enemy.set_physics_process(true)
	gm.cheat_set_class("rogue")
	if health:
		health.set("max_health", 200)
		health.set("current", 200)
	enemy.global_position = Vector3(0.0, 0.1, -2.0)
	enemy.receive_hit(gm.player_damage)
	ok = ok and enemy.has_method("bleed_stacks") and int(enemy.bleed_stacks()) == 1
	gm._restore_hitstop()
	var bleed_before := int(health.get("current")) if health else -1
	var bleed_started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - bleed_started < 1100:
		await physics_frame
	var bleed_after := int(health.get("current")) if health else -1
	ok = ok and bleed_after <= bleed_before - 10
	if bleed_after > bleed_before - 10:
		printerr("FAIL rogue bleed did not tick, before=", bleed_before, " after=", bleed_after)
	enemy.receive_hit(gm.player_damage)
	enemy.receive_hit(gm.player_damage)
	ok = ok and int(enemy.bleed_stacks()) == 3
	if int(enemy.bleed_stacks()) != 3:
		printerr("FAIL rogue bleed stacks did not reach 3, stacks=", enemy.bleed_stacks())

	gm.cheat_set_class("warrior")
	if health:
		health.set("current", 200)
	player.global_position = Vector3(0.0, 0.1, 0.0)
	player.rotation.y = 0.0
	enemy.global_position = Vector3(0.0, 0.1, -1.05)
	await physics_frame
	await _tap_action("skill")
	var skill_hit := false
	for _i in 24:
		await physics_frame
		if health and int(health.get("current")) <= 160:
			skill_hit = true
			break
	ok = ok and skill_hit
	if not skill_hit:
		printerr("FAIL warrior skill did not deal double damage, hp=", health.get("current") if health else -1)
	gm._restore_hitstop()
	for _i in 16:
		await physics_frame

	gm.cheat_set_class("archer")
	player.global_position = Vector3(0.0, 0.1, 2.0)
	player.rotation.y = 0.0
	enemy.global_position = Vector3(0.0, 0.1, -1.5)
	if health:
		health.set("current", 200)
	await physics_frame
	await _tap_action("attack")
	var saw_bolt := false
	var hitbox_on := false
	for _i in 20:
		await physics_frame
		if player.has_method("is_hitbox_active") and bool(player.is_hitbox_active()):
			hitbox_on = true
		for child in scene.get_children():
			if child.name == "Projectile" or child.get_script() == load("res://entities/player/projectile.gd"):
				saw_bolt = true
	ok = ok and saw_bolt and not hitbox_on
	if not saw_bolt:
		printerr("FAIL archer LMB did not fire a bolt")
	if hitbox_on:
		printerr("FAIL archer LMB enabled the melee hitbox")
	await physics_frame
	var projectiles_before_skill := 0
	for child in scene.get_children():
		if child.get_script() == load("res://entities/player/projectile.gd"):
			projectiles_before_skill += 1
	var skill_cool := Time.get_ticks_msec()
	while Time.get_ticks_msec() - skill_cool < 50:
		await physics_frame
	if player.get("_skill_left") != null:
		player.set("_skill_left", 0.0)
	await _tap_action("skill")
	await physics_frame
	var projectiles_after_skill := 0
	for child in scene.get_children():
		if child.get_script() == load("res://entities/player/projectile.gd"):
			projectiles_after_skill += 1
	ok = ok and projectiles_after_skill <= projectiles_before_skill and gm.concealed
	if projectiles_after_skill > projectiles_before_skill:
		printerr("FAIL archer skill still fired a bolt")
	if not gm.concealed:
		printerr("FAIL archer skill did not start concealment")

	gm._restore_hitstop()
	player.global_position = Vector3(0.0, 0.1, 4.0)
	enemy.global_position = Vector3(0.0, 0.1, 0.0)
	enemy.set_physics_process(true)
	for _i in 16:
		await physics_frame
	ok = ok and enemy.has_method("can_see_player") and not bool(enemy.can_see_player(player))
	if not enemy.has_method("can_see_player") or bool(enemy.can_see_player(player)):
		printerr("FAIL can_see_player was true during concealment")
	ok = ok and str(enemy.perception_state()) != "chase"
	if str(enemy.perception_state()) == "chase":
		printerr("FAIL concealment did not break the chase, state=", enemy.perception_state())
	player.set("_skill_left", 0.0)
	await _tap_action("attack")
	await physics_frame
	ok = ok and not gm.concealed
	if gm.concealed:
		printerr("FAIL attack did not end concealment")

	enemy.set_physics_process(false)
	enemy.defense = 15
	if health:
		health.set("current", 200)
	player.global_position = Vector3(8.0, 0.1, 8.0)
	enemy.global_position = Vector3(0.0, 0.1, -2.0)
	await physics_frame
	var pierce_before := int(health.get("current")) if health else -1
	var shot := (load("res://entities/player/projectile.tscn") as PackedScene).instantiate() as Area3D
	scene.add_child(shot)
	var shot_from := enemy.global_position + Vector3(0.0, 0.75, 1.8)
	var shot_to := enemy.global_position + Vector3(0.0, 0.75, 0.0)
	shot.global_position = shot_from
	if shot.has_method("setup"):
		shot.setup(shot_to - shot_from, 20, 16.0, 1.2, true)
	var pierce_hit := false
	for _i in 24:
		await physics_frame
		if health and int(health.get("current")) <= pierce_before - 20:
			pierce_hit = true
			break
	ok = ok and pierce_hit
	if not pierce_hit:
		printerr("FAIL piercing bolt did not ignore defense, hp=", health.get("current") if health else -1)
	gm._restore_hitstop()

	enemy.defense = 0
	enemy.set_physics_process(true)
	if health:
		health.set("current", 200)
	player.global_position = Vector3(0.0, 0.1, 0.4)
	player.rotation.y = 0.0
	enemy.global_position = Vector3(0.0, 0.1, -0.7)
	await physics_frame
	for _i in 12:
		await physics_frame
	var push_start := enemy.global_position
	await _tap_action("attack")
	var pushed := false
	for _i in 20:
		await physics_frame
		if enemy.global_position.distance_to(push_start) > 0.2:
			pushed = true
			break
	ok = ok and pushed
	if not pushed:
		printerr("FAIL point-blank bolt did not push the enemy")
	gm._restore_hitstop()

	gm.reset_class()
	ok = ok and not gm.has_class()
	if gm.has_class():
		printerr("FAIL class reset stopped working")
	gm.god_mode = false
	gm.ui_busy = false
	scene.queue_free()
	await process_frame
	await _free_named("Village")
	await _free_named("Dungeon")
	paused = false
	if not ok:
		printerr("FAIL classes v1")
		return false
	print("PASS classes v1")
	return true


func _tap_action(action: String) -> void:
	var press := InputEventAction.new()
	press.action = action
	press.pressed = true
	press.strength = 1.0
	Input.parse_input_event(press)
	await physics_frame
	var release := InputEventAction.new()
	release.action = action
	release.pressed = false
	Input.parse_input_event(release)
	await process_frame


func _check_perception() -> bool:
	var packed := load("res://scenes/perception_range.tscn") as PackedScene
	if packed == null:
		printerr("FAIL load perception range")
		return false
	paused = false
	var gm := root.get_node_or_null("GameManager")
	if gm:
		gm.ui_busy = false
		gm.is_dead = false
		gm.god_mode = true
		gm.end_conceal()
		gm.debug_torch = false
	var scene := packed.instantiate()
	root.add_child(scene)
	await process_frame
	await physics_frame
	await physics_frame
	var player := scene.get_node_or_null("Player") as Node3D
	var patrol := scene.get_node_or_null("PatrolEnemy")
	var post := scene.get_node_or_null("PostEnemy")
	var ok := player != null and patrol != null and post != null
	ok = ok and scene.get_node_or_null("HighWall") != null
	ok = ok and scene.get_node_or_null("WaistCrateA") != null
	ok = ok and scene.get_node_or_null("ColumnA") != null
	ok = ok and scene.get_node_or_null("CorridorWest") != null
	ok = ok and scene.get_node_or_null("DarkZone") != null
	ok = ok and scene.get_node_or_null("LitLamp") != null
	ok = ok and scene.get_node_or_null("CheatMenu/Panel/Scroll/VBox/PerceptionButton") != null
	ok = ok and scene.get_node_or_null("CheatMenu/Panel/Scroll/VBox/TorchButton") != null
	ok = ok and gm != null and str(gm.enemy_stats("chaser").get("sense", "")) == "vision"
	ok = ok and float(gm.enemy_stats("perception").get("cover_head", 0.0)) == 0.5
	ok = ok and float(gm.enemy_stats("perception").get("cover_chest", 0.0)) == 0.3
	ok = ok and float(gm.enemy_stats("perception").get("cover_legs", 0.0)) == 0.2
	if player == null or patrol == null or gm == null:
		printerr("FAIL perception range nodes")
		scene.queue_free()
		await process_frame
		return false
	patrol.set_physics_process(false)
	post.set_physics_process(false)
	player.global_position = Vector3(3.2, 0.1, 11.0)
	patrol.global_position = Vector3(3.2, 0.1, 0.6)
	patrol.rotation.y = 0.0
	await physics_frame
	var blocked: bool = not bool(patrol.can_see_player(player))
	gm.debug_torch = true
	player.global_position = Vector3(3.2, 0.1, 4.8)
	patrol.global_position = Vector3(3.2, 0.1, 0.6)
	patrol.rotation.y = 0.0
	await physics_frame
	var close_seen: bool = bool(patrol.can_see_player(player))
	ok = ok and blocked and close_seen
	if not blocked:
		printerr("FAIL waist cover did not shorten sight")
	if not close_seen:
		printerr("FAIL close target behind waist cover was not seen")
	gm.cheat_set_class("archer")
	await process_frame
	var hitbox := player.get_node_or_null("Hitbox/CollisionShape3D") as CollisionShape3D
	gm.cheat_set_class("warrior")
	await process_frame
	var warrior_shape := hitbox.shape as BoxShape3D if hitbox else null
	ok = ok and warrior_shape != null and warrior_shape.size.z > 1.15
	if warrior_shape == null or warrior_shape.size.z <= 1.15:
		printerr("FAIL weapon range stayed at archer size after class swap, size=", warrior_shape.size if warrior_shape else Vector3.ZERO)
	if ok:
		print("PASS perception range")
	else:
		printerr("FAIL perception range")
	scene.queue_free()
	await process_frame
	paused = false
	if gm:
		gm.god_mode = false
		gm.debug_torch = false
	return ok
