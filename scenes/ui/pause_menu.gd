extends CanvasLayer

@onready var _panel: Control = $Panel
@onready var _resume: Button = %ResumeButton
@onready var _menu: Button = %MenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	_resume.pressed.connect(_resume_game)
	_menu.pressed.connect(_to_menu)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if GameManager.ui_busy and not _panel.visible:
			return
		if _panel.visible:
			_resume_game()
		else:
			_open()
		get_viewport().set_input_as_handled()


func _open() -> void:
	_panel.visible = true
	get_tree().paused = true
	_resume.grab_focus()


func _resume_game() -> void:
	_panel.visible = false
	get_tree().paused = false


func _to_menu() -> void:
	GameManager.go_to_menu()
