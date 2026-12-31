extends CanvasLayer

@onready var _panel: Control = $Panel
@onready var _resume: Button = %ResumeButton
@onready var _menu: Button = %MenuButton
@onready var _auto_camera: Button = %AutoCameraButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	_resume.pressed.connect(_resume_game)
	_menu.pressed.connect(_to_menu)
	_auto_camera.pressed.connect(_toggle_auto_camera)
	GameManager.auto_camera_changed.connect(_on_auto_camera_changed)
	_refresh_auto_camera_button()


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


func _toggle_auto_camera() -> void:
	GameManager.toggle_auto_camera()


func _on_auto_camera_changed(_enabled: bool) -> void:
	_refresh_auto_camera_button()


func _refresh_auto_camera_button() -> void:
	_auto_camera.text = "Автоповорот камеры: вкл" if GameManager.auto_camera_enabled else "Автоповорот камеры: выкл"
