extends Control

@onready var _new_game: Button = %NewGameButton
@onready var _quit: Button = %QuitButton


func _ready() -> void:
	_new_game.pressed.connect(_on_new_game)
	_quit.pressed.connect(_on_quit)
	_new_game.grab_focus()
	print("MAIN_MENU_READY")


func _on_new_game() -> void:
	GameManager.start_new_game()


func _on_quit() -> void:
	get_tree().quit()
