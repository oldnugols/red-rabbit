extends CanvasLayer

@onready var _panel: Control = $Panel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.ui_busy = true
	%ShieldButton.pressed.connect(_pick.bind("shield"))
	%WarriorButton.pressed.connect(_pick.bind("warrior"))
	%RogueButton.pressed.connect(_pick.bind("rogue"))
	%ArcherButton.pressed.connect(_pick.bind("archer"))
	%CloseButton.pressed.connect(_close)
	%ShieldButton.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# Esc закрывает выбор класса, татуировку можно взять позже.
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()


func _pick(class_id: String) -> void:
	GameManager.choose_class(class_id)
	_close()


func _close() -> void:
	GameManager.ui_busy = false
	queue_free()
