extends Control

const SETTINGS_SCENE := preload("res://scenes/ui/settings_menu.tscn")

@onready var _new_game: Button = %NewGameButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit: Button = %QuitButton

var _settings: CanvasLayer


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_settings = SETTINGS_SCENE.instantiate()
	add_child(_settings)
	_new_game.pressed.connect(_on_new_game)
	_settings_button.pressed.connect(_open_settings)
	_quit.pressed.connect(_on_quit)
	_settings.closed.connect(_on_settings_closed)
	_new_game.grab_focus()
	print("MAIN_MENU_READY")


func _open_settings() -> void:
	_settings.open()


func _on_settings_closed() -> void:
	_settings_button.grab_focus()


func _on_new_game() -> void:
	GameManager.start_new_game()


func _on_quit() -> void:
	get_tree().quit()
