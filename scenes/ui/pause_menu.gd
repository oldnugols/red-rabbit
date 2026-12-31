extends CanvasLayer

const SETTINGS_SCENE := preload("res://scenes/ui/settings_menu.tscn")

@onready var _panel: Control = $Panel
@onready var _resume: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _menu: Button = %MenuButton
var _settings: CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_settings = SETTINGS_SCENE.instantiate()
	add_child(_settings)
	_panel.visible = false
	_resume.pressed.connect(_resume_game)
	_settings_button.pressed.connect(_open_settings)
	_menu.pressed.connect(_to_menu)
	_settings.closed.connect(_on_settings_closed)


func _unhandled_input(event: InputEvent) -> void:
	if _settings.is_open():
		return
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
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_resume.grab_focus()


func _resume_game() -> void:
	_panel.visible = false
	get_tree().paused = false
	if not GameManager.ui_busy and not GameManager.is_dead:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _open_settings() -> void:
	_panel.visible = false
	_settings.open()


func _on_settings_closed() -> void:
	if get_tree().paused:
		_panel.visible = true
		_settings_button.grab_focus()


func _to_menu() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameManager.go_to_menu()
