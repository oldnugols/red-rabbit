extends CanvasLayer

@onready var _panel: Control = $Panel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	%VillageButton.pressed.connect(func() -> void: GameManager.go_to_village())
	%DungeonButton.pressed.connect(func() -> void: GameManager.go_to_dungeon())
	%KillButton.pressed.connect(_kill_all)
	%UpgradeButton.pressed.connect(func() -> void: GameManager.set_village_upgraded(true))
	%GodButton.pressed.connect(_toggle_god)
	%SpawnButton.pressed.connect(_spawn_enemy)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cheat_menu"):
		_panel.visible = not _panel.visible
		get_viewport().set_input_as_handled()


func _kill_all() -> void:
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("kill_now"):
			enemy.kill_now()


func _toggle_god() -> void:
	GameManager.set_god_mode(not GameManager.god_mode)
	%GodButton.text = "Бессмертие: вкл" if GameManager.god_mode else "Бессмертие: выкл"


func _spawn_enemy() -> void:
	var dungeon := get_tree().current_scene
	if dungeon and dungeon.has_method("spawn_enemy"):
		var player := get_tree().get_first_node_in_group("player") as Node3D
		var pos := Vector3(0.0, 0.1, 0.0)
		if player:
			pos = player.global_position + Vector3(2.0, 0.0, 0.0)
		dungeon.spawn_enemy(pos)
	else:
		GameManager.go_to_dungeon()
