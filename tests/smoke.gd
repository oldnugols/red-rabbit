extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var failed := false
	failed = not await _check_scene("res://scenes/main_menu.tscn", "MAIN_MENU_READY") or failed
	failed = not await _check_scene("res://scenes/village.tscn", "VILLAGE_READY") or failed
	failed = not await _check_scene("res://scenes/dungeon.tscn", "DUNGEON_READY") or failed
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
	elif path.ends_with("dungeon.tscn"):
		ok = scene.get_node_or_null("Player") != null and scene.get_node_or_null("Enemy") != null
		ok = ok and scene.get_node_or_null("NpcExit") != null
	elif path.ends_with("main_menu.tscn"):
		ok = scene.get_node_or_null("Center/VBox/NewGameButton") != null
	if not ok:
		printerr("FAIL nodes ", path)
	else:
		print("PASS ", path, " ", marker)
	scene.queue_free()
	await process_frame
	return ok
