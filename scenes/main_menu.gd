extends Control

const SETTINGS_SCENE := preload("res://scenes/ui/settings_menu.tscn")

@onready var _continue: Button = %ContinueButton
@onready var _new_game: Button = %NewGameButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit: Button = %QuitButton
@onready var _confirm: ConfirmationDialog = %NewGameConfirm

var _settings: CanvasLayer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_settings = SETTINGS_SCENE.instantiate()
	add_child(_settings)
	_continue.pressed.connect(_on_continue)
	_new_game.pressed.connect(_on_new_game)
	_settings_button.pressed.connect(_open_settings)
	_quit.pressed.connect(_on_quit)
	_confirm.confirmed.connect(_start_new_game)
	_settings.closed.connect(_on_settings_closed)
	_refresh_continue()
	if _continue.disabled:
		_new_game.grab_focus()
	else:
		_continue.grab_focus()
	print("MAIN_MENU_READY")


func _refresh_continue() -> void:
	_continue.disabled = not GameManager.has_save()


func _open_settings() -> void:
	_settings.open()


func _on_settings_closed() -> void:
	_settings_button.grab_focus()


func _on_continue() -> void:
	if not GameManager.continue_game():
		_refresh_continue()


func _on_new_game() -> void:
	if GameManager.has_save():
		_confirm.popup_centered()
		return
	_start_new_game()


func _start_new_game() -> void:
	GameManager.start_new_game()


func _on_quit() -> void:
	get_tree().quit()
