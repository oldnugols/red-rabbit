extends Control

@onready var _restart: Button = %RestartButton
@onready var _menu: Button = %MenuButton


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_restart.pressed.connect(_on_restart)
	_menu.pressed.connect(_on_menu)
	_restart.grab_focus()
	print("GAME_OVER_READY")


func _on_restart() -> void:
	get_tree().paused = false
	GameManager.start_new_game()


func _on_menu() -> void:
	get_tree().paused = false
	GameManager.go_to_menu()
