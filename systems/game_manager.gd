extends Node

signal health_changed(current: int, maximum: int)
signal village_changed
signal prompt_changed(text: String)
signal god_mode_changed(enabled: bool)
signal coins_changed(amount: int)
signal class_changed(class_id: String)
signal player_died
signal skill_changed(skill_name: String, cooldown_left: float)
signal roll_changed(cooldown_left: float, cooldown_max: float)
signal notice_changed(text: String)
signal debug_dirs_changed(enabled: bool)
signal mouse_sensitivity_changed(value: float)
signal lock_assist_changed(enabled: bool)

const VILLAGE_SCENE := "res://scenes/village.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const MENU_SCENE := "res://scenes/main_menu.tscn"
const GAME_OVER_SCENE := "res://scenes/ui/game_over.tscn"

const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 1
const MOUSE_SENSITIVITY_DEFAULT := 1.0
const MOUSE_SENSITIVITY_MIN := 0.2
const MOUSE_SENSITIVITY_MAX := 3.0

const SAVE_PATH := "user://save.json"
const SAVE_VERSION := 1

const HITSTOP_LIGHT := 0.05
const HITSTOP_HEAVY := 0.08
const HITSTOP_SCALE := 0.05
const SHAKE_LIGHT := 0.28
const SHAKE_HEAVY := 0.42
const ROLL_COOLDOWN := 0.9
const SKILL_COOLDOWN := 1.4

var forge_cost: int = 12
var infirmary_cost: int = 10
var forge_damage_bonus: int = 1
var infirmary_health_bonus: int = 2
var chest_reward: int = 8
var default_health: int = 5
var default_damage: int = 1
var default_speed: float = 5.5

var player_max_health: int = 5
var player_health: int = 5
var player_damage: int = 1
var player_speed: float = 5.5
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
var roll_cooldown_left: float = 0.0
var notice_text: String = ""
var debug_dirs_visible: bool = OS.is_debug_build()
var mouse_sensitivity: float = MOUSE_SENSITIVITY_DEFAULT
var lock_assist_enabled: bool = true
var hitstop_active: bool = false
var progress_loaded: bool = false

var _classes: Dictionary = {}
var _enemies: Dictionary = {}
var _hitstop_until_usec: int = 0
var _time_scale_before_hitstop: float = 1.0


func _ready() -> void:
	_ensure_input_map()
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_balance()
	_apply_class_stats()
	load_settings()


func _process(_delta: float) -> void:
	_update_hitstop()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if progress_loaded and not is_dead:
			save_game()


func load_balance() -> void:
	var data: Dictionary = BalanceData.load_all()
	var player: Dictionary = data.get("player", {})
	default_health = int(player.get("health", 5))
	default_damage = int(player.get("damage", 1))
	default_speed = float(player.get("speed", 5.5))
	_classes = data.get("classes", {})
	_enemies = data.get("enemies", {})
	var buildings: Dictionary = data.get("buildings", {})
	var forge: Dictionary = buildings.get("forge", {})
	var infirmary: Dictionary = buildings.get("infirmary", {})
	forge_cost = int(forge.get("cost", 12))
	forge_damage_bonus = int(forge.get("damage_bonus", 1))
	infirmary_cost = int(infirmary.get("cost", 10))
	infirmary_health_bonus = int(infirmary.get("health_bonus", 2))
	var rewards: Dictionary = data.get("rewards", {})
	chest_reward = int(rewards.get("chest", 8))


func enemy_stats(kind: String) -> Dictionary:
	var stats: Variant = _enemies.get(kind, {})
	if stats is Dictionary:
		return stats
	return {}


func start_new_game() -> void:
	_reset_run()
	save_game()
	go_to_village()


func start_new_run() -> void:
	var kept_class := class_id
	if kept_class == "":
		kept_class = _saved_class_id()
	_reset_run()
	if kept_class != "":
		_set_class(kept_class)
	save_game()
	go_to_village()


func continue_game() -> bool:
	if not load_game():
		return false
	is_dead = false
	ui_busy = false
	go_to_village()
	return true


func has_save() -> bool:
	return not _read_save().is_empty()


func go_to_village() -> void:
	progress_loaded = true
	_change_scene(VILLAGE_SCENE)


func go_to_dungeon() -> void:
	progress_loaded = true
	_change_scene(DUNGEON_SCENE)


func go_to_menu() -> void:
	if not is_dead:
		save_game()
	progress_loaded = false
	get_tree().paused = false
	_change_scene(MENU_SCENE)


func return_from_dungeon() -> void:
	# В деревне королева отдыхает и восстанавливает здоровье.
	heal_player_full()
	save_game()
	go_to_village()


func has_class() -> bool:
	return class_id != ""


func choose_class(new_class_id: String) -> void:
	if has_class():
		return
	_set_class(new_class_id)
	save_game()


func cheat_set_class(new_class_id: String) -> void:
	_set_class(new_class_id)
	save_game()


func reset_class() -> void:
	class_id = ""
	_apply_class_stats()
	heal_player_full()
	class_changed.emit(class_id)
	skill_changed.emit(skill_name, skill_cooldown_left)
	save_game()


func _set_class(new_class_id: String) -> void:
	if not _classes.has(new_class_id):
		return
	class_id = new_class_id
	_apply_class_stats()
	heal_player_full()
	class_changed.emit(class_id)
	skill_changed.emit(skill_name, skill_cooldown_left)


func class_title() -> String:
	if not has_class():
		return "нет"
	var data: Dictionary = _classes.get(class_id, {})
	return str(data.get("title", class_id))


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


func save_game() -> void:
	var data := {
		"version": SAVE_VERSION,
		"coins": coins,
		"forge_built": forge_built,
		"infirmary_built": infirmary_built,
		"class_id": class_id,
	}
	_write_save_atomic(data)


func load_game() -> bool:
	var data := _read_save()
	if data.is_empty():
		return false
	coins = maxi(int(data.get("coins", 0)), 0)
	forge_built = bool(data.get("forge_built", false))
	infirmary_built = bool(data.get("infirmary_built", false))
	class_id = str(data.get("class_id", ""))
	if class_id != "" and not _classes.has(class_id):
		class_id = ""
	god_mode = false
	ui_busy = false
	is_dead = false
	blocking = false
	skill_cooldown_left = 0.0
	roll_cooldown_left = 0.0
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(coins)
	class_changed.emit(class_id)
	village_changed.emit()
	god_mode_changed.emit(god_mode)
	skill_changed.emit(skill_name, skill_cooldown_left)
	roll_changed.emit(roll_cooldown_left, ROLL_COOLDOWN)
	return true


func clear_save_file() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _saved_class_id() -> String:
	var data := _read_save()
	var saved := str(data.get("class_id", ""))
	if saved != "" and _classes.has(saved):
		return saved
	return ""


func _read_save() -> Dictionary:
	for path in [SAVE_PATH, SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary and parsed.has("version") and int(parsed.get("version", 0)) <= SAVE_VERSION:
			return parsed
	return {}


func _write_save_atomic(data: Dictionary) -> void:
	var tmp := SAVE_PATH + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("Не удалось записать сохранение")
		return
	file.store_string(JSON.stringify(data))
	file.close()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(SAVE_PATH + ".bak"))
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(SAVE_PATH))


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
	if forge_built or coins < forge_cost:
		return false
	coins -= forge_cost
	forge_built = true
	_apply_class_stats()
	coins_changed.emit(coins)
	village_changed.emit()
	save_game()
	return true


func try_buy_infirmary() -> bool:
	if infirmary_built or coins < infirmary_cost:
		return false
	coins -= infirmary_cost
	infirmary_built = true
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(coins)
	village_changed.emit()
	save_game()
	return true


func cheat_build_village() -> void:
	forge_built = true
	infirmary_built = true
	_apply_class_stats()
	heal_player_full()
	village_changed.emit()
	save_game()


func set_blocking(value: bool) -> void:
	blocking = value


func set_skill_cooldown(left: float) -> void:
	skill_cooldown_left = maxf(left, 0.0)
	skill_changed.emit(skill_name, skill_cooldown_left)


func set_roll_cooldown(left: float) -> void:
	roll_cooldown_left = maxf(left, 0.0)
	roll_changed.emit(roll_cooldown_left, ROLL_COOLDOWN)


func request_hit_feedback(heavy: bool) -> void:
	request_hitstop(HITSTOP_HEAVY if heavy else HITSTOP_LIGHT)
	var rig := get_tree().get_first_node_in_group("camera_rig")
	if rig and rig.has_method("add_trauma"):
		rig.add_trauma(SHAKE_HEAVY if heavy else SHAKE_LIGHT)


func request_hitstop(duration: float) -> void:
	if duration <= 0.0:
		return
	if _hitstop_until_usec == 0:
		_time_scale_before_hitstop = Engine.time_scale
	_hitstop_until_usec = maxi(_hitstop_until_usec, Time.get_ticks_usec() + int(duration * 1000000.0))
	Engine.time_scale = minf(Engine.time_scale, HITSTOP_SCALE)
	hitstop_active = true


func _update_hitstop() -> void:
	if _hitstop_until_usec == 0:
		return
	if get_tree().paused or Time.get_ticks_usec() >= _hitstop_until_usec:
		_restore_hitstop()


func _restore_hitstop() -> void:
	if _hitstop_until_usec == 0 and not hitstop_active:
		return
	Engine.time_scale = _time_scale_before_hitstop
	_hitstop_until_usec = 0
	hitstop_active = false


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
	blocking = false
	var kept_class := class_id
	_restore_hitstop()
	_reset_run()
	if kept_class != "":
		_set_class(kept_class)
	is_dead = true
	ui_busy = true
	progress_loaded = false
	save_game()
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
	roll_cooldown_left = 0.0
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(coins)
	class_changed.emit(class_id)
	village_changed.emit()
	god_mode_changed.emit(god_mode)
	skill_changed.emit(skill_name, skill_cooldown_left)
	roll_changed.emit(roll_cooldown_left, ROLL_COOLDOWN)


func _apply_class_stats() -> void:
	var data: Dictionary = {
		"health": default_health,
		"damage": default_damage,
		"speed": default_speed,
		"skill": "—",
	}
	if class_id != "" and _classes.has(class_id):
		data = _classes[class_id]
	player_max_health = int(data.get("health", default_health))
	player_damage = int(data.get("damage", default_damage))
	player_speed = float(data.get("speed", default_speed))
	skill_name = str(data.get("skill", "—"))
	if forge_built:
		player_damage += forge_damage_bonus
	if infirmary_built:
		player_max_health += infirmary_health_bonus
	player_health = mini(player_health, player_max_health)
	health_changed.emit(player_health, player_max_health)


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
	_bind_key_only("roll", KEY_SHIFT)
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
