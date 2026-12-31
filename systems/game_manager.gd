extends Node

signal health_changed(current: int, maximum: int)
signal village_changed(upgraded: bool)
signal prompt_changed(text: String)
signal god_mode_changed(enabled: bool)

const VILLAGE_SCENE := "res://scenes/village.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"

var player_max_health: int = 5
var player_health: int = 5
var village_upgraded: bool = false
var god_mode: bool = false
var prompt_text: String = ""


func _ready() -> void:
	_ensure_input_map()
	process_mode = Node.PROCESS_MODE_ALWAYS


func start_new_game() -> void:
	player_health = player_max_health
	village_upgraded = false
	god_mode = false
	health_changed.emit(player_health, player_max_health)
	village_changed.emit(village_upgraded)
	god_mode_changed.emit(god_mode)
	go_to_village()


func go_to_village() -> void:
	_change_scene(VILLAGE_SCENE)


func go_to_dungeon() -> void:
	_change_scene(DUNGEON_SCENE)


func go_to_menu() -> void:
	get_tree().paused = false
	_change_scene(MENU_SCENE)


func set_prompt(text: String) -> void:
	prompt_text = text
	prompt_changed.emit(text)


func set_village_upgraded(value: bool) -> void:
	village_upgraded = value
	village_changed.emit(village_upgraded)


func set_god_mode(value: bool) -> void:
	god_mode = value
	god_mode_changed.emit(god_mode)


func damage_player(amount: int) -> void:
	if god_mode or amount <= 0:
		return
	player_health = maxi(player_health - amount, 0)
	health_changed.emit(player_health, player_max_health)
	if player_health <= 0:
		player_health = player_max_health
		health_changed.emit(player_health, player_max_health)
		go_to_village()


func heal_player_full() -> void:
	player_health = player_max_health
	health_changed.emit(player_health, player_max_health)


func _change_scene(path: String) -> void:
	get_tree().paused = false
	set_prompt("")
	get_tree().change_scene_to_file(path)


func _ensure_input_map() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_add_key("interact", KEY_E)
	_add_key("attack", KEY_F)
	_add_mouse("attack", MOUSE_BUTTON_LEFT)
	_add_key("camera_left", KEY_Q)
	_add_key("camera_right", KEY_R)
	_add_mouse("camera_drag", MOUSE_BUTTON_RIGHT)
	_add_mouse("zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("zoom_out", MOUSE_BUTTON_WHEEL_DOWN)
	_add_key("pause", KEY_ESCAPE)
	_add_key("cheat_menu", KEY_F1)
	_add_key("cheat_menu", KEY_QUOTELEFT)


func _add_key(action: String, keycode: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventKey.new()
	event.physical_keycode = keycode
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _add_mouse(action: String, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)
