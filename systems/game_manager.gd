extends Node

signal health_changed(current: int, maximum: int)
signal village_changed
signal prompt_changed(text: String)
signal god_mode_changed(enabled: bool)
signal coins_changed(amount: int)
signal class_changed(class_id: String)
signal player_died
signal skill_changed(skill_name: String, cooldown_left: float)
signal notice_changed(text: String)
signal debug_dirs_changed(enabled: bool)
signal mouse_sensitivity_changed(value: float)
signal lock_assist_changed(enabled: bool)

const VILLAGE_SCENE := "res://scenes/village.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_OVER_SCENE := "res://scenes/ui/game_over.tscn"

const FORGE_COST := 12
const INFIRMARY_COST := 10
const FORGE_DAMAGE_BONUS := 1
const INFIRMARY_HEALTH_BONUS := 2

# Базовые характеристики без класса (пока старейшина не нанёс татуировку).
const DEFAULT_HEALTH := 5
const DEFAULT_DAMAGE := 1
const DEFAULT_SPEED := 5.5

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 1
const MOUSE_SENSITIVITY_DEFAULT := 1.0
const MOUSE_SENSITIVITY_MIN := 0.2
const MOUSE_SENSITIVITY_MAX := 3.0

var player_max_health: int = DEFAULT_HEALTH
var player_health: int = DEFAULT_HEALTH
var player_damage: int = DEFAULT_DAMAGE
var player_speed: float = DEFAULT_SPEED
var coins: int = 0
var class_id: String = ""
var forge_built: bool = false
var infirmary_built: bool = false
var god_mode: bool = false
var prompt_text: String = ""
var ui_busy: bool = false
var is_dead: bool = false
var blocking: bool = false
var skill_name: String = "—"
var skill_cooldown_left: float = 0.0
var notice_text: String = ""
var debug_dirs_visible: bool = OS.is_debug_build()
var mouse_sensitivity: float = MOUSE_SENSITIVITY_DEFAULT
var lock_assist_enabled: bool = true


func _ready() -> void:
	_ensure_input_map()
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_settings()


func start_new_game() -> void:
	_reset_run()
	go_to_village()


func go_to_village() -> void:
	_change_scene(VILLAGE_SCENE)


func go_to_dungeon() -> void:
	_change_scene(DUNGEON_SCENE)


func go_to_menu() -> void:
	get_tree().paused = false
	_change_scene(MENU_SCENE)


func return_from_dungeon() -> void:
	# В деревне королева отдыхает и восстанавливает здоровье.
	heal_player_full()
	go_to_village()


func has_class() -> bool:
	return class_id != ""


func choose_class(new_class_id: String) -> void:
	if has_class():
		return
	_set_class(new_class_id)


func cheat_set_class(new_class_id: String) -> void:
	_set_class(new_class_id)


func _set_class(new_class_id: String) -> void:
	if not _class_table().has(new_class_id):
		return
	class_id = new_class_id
	_apply_class_stats()
	heal_player_full()
	class_changed.emit(class_id)
	skill_changed.emit(skill_name, skill_cooldown_left)


func class_title() -> String:
	if not has_class():
		return "нет"
	return str(_class_table()[class_id]["title"])


func set_prompt(text: String) -> void:
	prompt_text = text
	prompt_changed.emit(text)


func set_notice(text: String) -> void:
	notice_text = text
	notice_changed.emit(text)


func set_god_mode(value: bool) -> void:
	god_mode = value
	god_mode_changed.emit(god_mode)


func toggle_debug_dirs() -> void:
	if not OS.is_debug_build():
		return
	debug_dirs_visible = not debug_dirs_visible
	debug_dirs_changed.emit(debug_dirs_visible)


func toggle_lock_assist() -> void:
	if not OS.is_debug_build():
		return
	lock_assist_enabled = not lock_assist_enabled
	lock_assist_changed.emit(lock_assist_enabled)


func set_lock_assist_enabled(enabled: bool) -> void:
	if lock_assist_enabled == enabled:
		return
	lock_assist_enabled = enabled
	lock_assist_changed.emit(lock_assist_enabled)


func set_mouse_sensitivity(value: float) -> void:
	var next := clampf(value, MOUSE_SENSITIVITY_MIN, MOUSE_SENSITIVITY_MAX)
	if is_equal_approx(mouse_sensitivity, next):
		return
	mouse_sensitivity = next
	save_settings()
	mouse_sensitivity_changed.emit(mouse_sensitivity)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) != OK:
		mouse_sensitivity = MOUSE_SENSITIVITY_DEFAULT
		return
	var version := int(cfg.get_value("meta", "version", 1))
	if version > SETTINGS_VERSION:
		mouse_sensitivity = MOUSE_SENSITIVITY_DEFAULT
		return
	var sensitivity := float(cfg.get_value("camera", "mouse_sensitivity", MOUSE_SENSITIVITY_DEFAULT))
	mouse_sensitivity = clampf(sensitivity, MOUSE_SENSITIVITY_MIN, MOUSE_SENSITIVITY_MAX)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("meta", "version", SETTINGS_VERSION)
	cfg.set_value("camera", "mouse_sensitivity", mouse_sensitivity)
	cfg.save(SETTINGS_PATH)


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event.is_action_pressed("debug_dirs"):
		toggle_debug_dirs()
		get_viewport().set_input_as_handled()


func add_coins(amount: int) -> void:
	if amount <= 0:
		return
	coins += amount
	coins_changed.emit(coins)


func try_buy_forge() -> bool:
	if forge_built or coins < FORGE_COST:
		return false
	coins -= FORGE_COST
	forge_built = true
	_apply_class_stats()
	coins_changed.emit(coins)
	village_changed.emit()
	return true


func try_buy_infirmary() -> bool:
	if infirmary_built or coins < INFIRMARY_COST:
		return false
	coins -= INFIRMARY_COST
	infirmary_built = true
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(coins)
	village_changed.emit()
	return true


func cheat_build_village() -> void:
	forge_built = true
	infirmary_built = true
	_apply_class_stats()
	heal_player_full()
	village_changed.emit()


func set_blocking(value: bool) -> void:
	blocking = value


func set_skill_cooldown(left: float) -> void:
	skill_cooldown_left = maxf(left, 0.0)
	skill_changed.emit(skill_name, skill_cooldown_left)


func damage_player(amount: int) -> void:
	if is_dead or god_mode or amount <= 0:
		return
	var taken := amount
	if blocking:
		taken = 0
	if taken <= 0:
		return
	player_health = maxi(player_health - taken, 0)
	health_changed.emit(player_health, player_max_health)
	if player_health <= 0:
		_on_player_died()


func heal_player_full() -> void:
	player_health = player_max_health
	health_changed.emit(player_health, player_max_health)


func _on_player_died() -> void:
	is_dead = true
	ui_busy = true
	blocking = false
	player_died.emit()
	get_tree().paused = true
	_change_scene(GAME_OVER_SCENE)


func _reset_run() -> void:
	class_id = ""
	coins = 0
	forge_built = false
	infirmary_built = false
	god_mode = false
	ui_busy = false
	is_dead = false
	blocking = false
	skill_cooldown_left = 0.0
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(coins)
	class_changed.emit(class_id)
	village_changed.emit()
	god_mode_changed.emit(god_mode)
	skill_changed.emit(skill_name, skill_cooldown_left)


func _apply_class_stats() -> void:
	var data: Dictionary = _class_table().get(class_id, {
		"health": DEFAULT_HEALTH,
		"damage": DEFAULT_DAMAGE,
		"speed": DEFAULT_SPEED,
		"skill": "—",
	})
	player_max_health = int(data["health"])
	player_damage = int(data["damage"])
	player_speed = float(data["speed"])
	skill_name = str(data["skill"])
	if forge_built:
		player_damage += FORGE_DAMAGE_BONUS
	if infirmary_built:
		player_max_health += INFIRMARY_HEALTH_BONUS
	player_health = mini(player_health, player_max_health)
	health_changed.emit(player_health, player_max_health)


func _class_table() -> Dictionary:
	return {
		"shield": {
			"title": "Щитоносец",
			"health": 8,
			"damage": 1,
			"speed": 4.6,
			"skill": "Блок щитом",
		},
		"warrior": {
			"title": "Воин",
			"health": 6,
			"damage": 2,
			"speed": 5.2,
			"skill": "Мощный удар",
		},
		"rogue": {
			"title": "Ловкач",
			"health": 5,
			"damage": 1,
			"speed": 7.2,
			"skill": "Рывок",
		},
		"archer": {
			"title": "Стрелок",
			"health": 5,
			"damage": 1,
			"speed": 5.4,
			"skill": "Выстрел",
		},
	}


func _change_scene(path: String) -> void:
	get_tree().paused = path == GAME_OVER_SCENE
	ui_busy = path == GAME_OVER_SCENE
	set_prompt("")
	set_notice("")
	get_tree().change_scene_to_file(path)


func _ensure_input_map() -> void:
	_add_key("move_forward", KEY_W)
	_add_key("move_back", KEY_S)
	_add_key("move_left", KEY_A)
	_add_key("move_right", KEY_D)
	_bind_key_only("interact", KEY_F)
	_bind_mouse_only("attack", MOUSE_BUTTON_LEFT)
	_add_key("skill", KEY_SPACE)
	_bind_key_only("camera_left", KEY_Q)
	_bind_key_only("camera_right", KEY_E)
	_add_mouse("camera_drag", MOUSE_BUTTON_RIGHT)
	_add_mouse("zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("zoom_out", MOUSE_BUTTON_WHEEL_DOWN)
	_add_key("pause", KEY_ESCAPE)
	_add_key("cheat_menu", KEY_F1)
	_add_key("cheat_menu", KEY_QUOTELEFT)
	_add_key("debug_dirs", KEY_F3)
	_bind_key_only("lock_on", KEY_TAB)


func _bind_key_only(action: String, keycode: Key) -> void:
	_reset_action(action)
	_add_key(action, keycode)


func _bind_mouse_only(action: String, button: MouseButton) -> void:
	_reset_action(action)
	_add_mouse(action, button)


func _reset_action(action: String) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	else:
		InputMap.action_erase_events(action)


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
