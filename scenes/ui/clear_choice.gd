extends CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.ui_busy = true
	%DeeperButton.pressed.connect(_go_deeper)
	%UpButton.pressed.connect(_go_up)
	%VillageButton.pressed.connect(_leave_to_village)
	%CloseButton.pressed.connect(_close)
	%VillageButton.visible = false
	%UpButton.disabled = not GameManager.has_return_stone
	if not GameManager.has_return_stone:
		%UpButton.text = "Нужен камень возврата"
	%DeeperButton.grab_focus()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()


func _go_deeper() -> void:
	%Title.text = "уровень 2 в разработке"
	%DeeperButton.visible = false
	%UpButton.visible = false
	%CloseButton.visible = false
	%VillageButton.visible = true
	%VillageButton.grab_focus()


func _go_up() -> void:
	if not GameManager.has_return_stone:
		GameManager.set_notice("Чтобы подняться, нужен камень возврата")
		return
	_leave_to_village()


func _leave_to_village() -> void:
	GameManager.ui_busy = false
	GameManager.return_from_dungeon()


func _close() -> void:
	GameManager.ui_busy = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	queue_free()
