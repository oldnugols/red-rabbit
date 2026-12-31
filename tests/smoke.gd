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
	elif path.ends_with("dungeon.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("Enemy") != null
		ok = ok and scene.get_node_or_null("EnemyBrute") != null
		ok = ok and scene.get_node_or_null("LootChest") != null and scene.get_node_or_null("MimicChest") != null
		ok = ok and scene.get_node_or_null("NpcExit") != null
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
