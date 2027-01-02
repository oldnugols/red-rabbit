extends CanvasLayer

@onready var _panel: Control = $Panel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	%VillageButton.pressed.connect(_go_village)
	%DungeonButton.pressed.connect(func() -> void: GameManager.go_to_dungeon())
	%PerceptionButton.pressed.connect(func() -> void: GameManager.go_to_perception_range())
	%KillButton.pressed.connect(_kill_all)
	%UpgradeButton.pressed.connect(func() -> void: GameManager.cheat_build_village())
	%GodButton.pressed.connect(_toggle_god)
	%SpawnButton.pressed.connect(_spawn_enemy)
	%CoinsButton.pressed.connect(func() -> void: GameManager.add_crystals(20))
	%ShieldButton.pressed.connect(func() -> void: GameManager.cheat_set_class("shield"))
	%WarriorButton.pressed.connect(func() -> void: GameManager.cheat_set_class("warrior"))
	%RogueButton.pressed.connect(func() -> void: GameManager.cheat_set_class("rogue"))
	%ArcherButton.pressed.connect(func() -> void: GameManager.cheat_set_class("archer"))
	%DebugDirsButton.pressed.connect(func() -> void: GameManager.toggle_debug_dirs())
	%LockAssistButton.pressed.connect(func() -> void: GameManager.toggle_lock_assist())
	%ResetClassButton.pressed.connect(func() -> void: GameManager.reset_class())
	%CurseButton.pressed.connect(_toggle_curse)
	%PerceptionDebugButton.pressed.connect(func() -> void: GameManager.toggle_debug_perception())
	%TorchButton.pressed.connect(func() -> void: GameManager.toggle_debug_torch())
	_refresh_curse_button()
	_refresh_perception_debug_button()
	_refresh_torch_button()
	GameManager.debug_perception_changed.connect(_on_perception_debug_changed)
	GameManager.debug_torch_changed.connect(_on_torch_changed)
	GameManager.debug_dirs_changed.connect(_on_debug_dirs_changed)
	GameManager.lock_assist_changed.connect(_on_lock_assist_changed)
	_refresh_god_button()
	_refresh_debug_dirs_button()
	_refresh_lock_assist_button()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cheat_menu"):
		_panel.visible = not _panel.visible
		if _panel.visible:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif not get_tree().paused and not GameManager.ui_busy and not GameManager.is_dead:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()


func _go_village() -> void:
	var dungeon := get_parent()
	if dungeon != null and dungeon.name == "Dungeon":
		GameManager.return_from_dungeon()
		return
	GameManager.go_to_village()


func _kill_all() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()


func _toggle_god() -> void:
	GameManager.set_god_mode(not GameManager.god_mode)
	_refresh_god_button()


func _refresh_god_button() -> void:
	%GodButton.text = "Бессмертие: вкл" if GameManager.god_mode else "Бессмертие: выкл"


func _on_debug_dirs_changed(_enabled: bool) -> void:
	_refresh_debug_dirs_button()


func _refresh_debug_dirs_button() -> void:
	%DebugDirsButton.text = "Отладка удара и стрелок: вкл" if GameManager.debug_dirs_visible else "Отладка удара и стрелок: выкл"


func _on_lock_assist_changed(_enabled: bool) -> void:
	_refresh_lock_assist_button()


func _refresh_lock_assist_button() -> void:
	%LockAssistButton.text = "Захват цели: вкл" if GameManager.lock_assist_enabled else "Захват цели: выкл"


func _toggle_curse() -> void:
	GameManager.set_witch_curse_test(not GameManager.witch_curse_test)
	_refresh_curse_button()


func _refresh_curse_button() -> void:
	%CurseButton.text = "Проклятие Ведьмы (тест): вкл" if GameManager.witch_curse_test else "Проклятие Ведьмы (тест): выкл"


func _on_perception_debug_changed(_enabled: bool) -> void:
	_refresh_perception_debug_button()


func _refresh_perception_debug_button() -> void:
	%PerceptionDebugButton.text = "Отладка восприятия: вкл" if GameManager.debug_perception_visible else "Отладка восприятия: выкл"


func _on_torch_changed(_enabled: bool) -> void:
	_refresh_torch_button()


func _refresh_torch_button() -> void:
	%TorchButton.text = "Факел (тест): вкл" if GameManager.debug_torch else "Факел (тест): выкл"


func _spawn_enemy() -> void:
	var dungeon := get_parent()
	if dungeon and dungeon.has_method("spawn_enemy"):
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var pos := Vector3(0.0, 0.1, 0.0)
		if player:
			pos = player.global_position + Vector3(2.0, 0.0, 0.0)
		dungeon.spawn_enemy(pos)
	else:
		GameManager.go_to_dungeon()
