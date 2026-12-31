extends CanvasLayer

signal closed

@onready var _panel: Control = $Panel
@onready var _mouse_sensitivity: HSlider = %MouseSensitivitySlider
@onready var _mouse_sensitivity_label: Label = %MouseSensitivityLabel
@onready var _back: Button = %BackButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_panel.visible = false
	_mouse_sensitivity.min_value = GameManager.MOUSE_SENSITIVITY_MIN
	_mouse_sensitivity.max_value = GameManager.MOUSE_SENSITIVITY_MAX
	_mouse_sensitivity.step = 0.1
	_mouse_sensitivity.value_changed.connect(_on_mouse_sensitivity_changed)
	_back.pressed.connect(close)
	GameManager.mouse_sensitivity_changed.connect(_on_mouse_sensitivity_setting_changed)
	_refresh_mouse_sensitivity()


func is_open() -> bool:
	return _panel.visible


func open() -> void:
	_refresh_mouse_sensitivity()
	_panel.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_back.grab_focus()


func close() -> void:
	if not _panel.visible:
		return
	_panel.visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	if event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _on_mouse_sensitivity_changed(value: float) -> void:
	GameManager.set_mouse_sensitivity(value)


func _on_mouse_sensitivity_setting_changed(_value: float) -> void:
	_refresh_mouse_sensitivity()


func _refresh_mouse_sensitivity() -> void:
	_mouse_sensitivity.set_value_no_signal(GameManager.mouse_sensitivity)
	_mouse_sensitivity_label.text = "Чувствительность мыши: %.1f" % GameManager.mouse_sensitivity
