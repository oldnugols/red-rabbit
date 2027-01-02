extends Node

signal health_changed(current: float, maximum: float)
signal conceal_changed(active: bool)
signal village_changed
signal prompt_changed(text: String)
signal god_mode_changed(enabled: bool)
signal coins_changed(amount: int)
signal crystals_changed(amount: int)
signal parts_changed
signal class_changed(class_id: String)
signal player_died
signal skill_changed(skill_name: String, cooldown_left: float)
signal roll_changed(cooldown_left: float, cooldown_max: float)
signal notice_changed(text: String)
signal debug_dirs_changed(enabled: bool)
signal debug_perception_changed(enabled: bool)
signal debug_torch_changed(enabled: bool)
signal mouse_sensitivity_changed(value: float)
signal lock_assist_changed(enabled: bool)
signal return_stone_changed(has_stone: bool)
signal return_stone_hold_changed(held: float, needed: float)
signal return_stone_interrupted

const VILLAGE_SCENE := "res://scenes/village.tscn"
const DUNGEON_SCENE := "res://scenes/dungeon.tscn"
const PERCEPTION_SCENE := "res://scenes/perception_range.tscn"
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
const RETURN_STONE_HOLD := 2.5

var forge_cost: int = 12
var infirmary_cost: int = 10
var forge_damage_bonus: int = 10
var infirmary_health_bonus: int = 20
var chest_reward: int = 8
var default_health: int = 50
var default_damage: int = 10
var default_speed: float = 5.5

var player_max_health: float = 50.0
var player_health: float = 50.0
var player_damage: int = 10
var player_speed: float = 5.5
var weapon_id: String = "unarmed"
var weapon_range: float = 1.6
var armor_damage_taken: float = 1.0
var equipment_weight: float = 0.0
var armor_id: String = "none"
var concealed: bool = false
var conceal_left: float = 0.0
var coins: int = 0
var crystals: int = 0
var parts: Dictionary = {}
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
var debug_perception_visible: bool = false
var debug_torch: bool = false
var player_gait: String = "idle"
var player_noise_radius: float = 0.0
var sneak_mult: float = 0.42
var run_mult: float = 1.45
var noise_sneak: float = 1.4
var noise_walk: float = 3.6
var noise_run: float = 9.5
var noise_roll: float = 7.2
var noise_combat: float = 11.0
var night_vision: float = 0.7
var torch_energy: float = 2.6
var torch_range: float = 9.0
var shift_tap_time: float = 0.18
var mouse_sensitivity: float = MOUSE_SENSITIVITY_DEFAULT
var lock_assist_enabled: bool = true
var hitstop_active: bool = false
var progress_loaded: bool = false
var witch_curse_test: bool = false
var has_return_stone: bool = false
var return_stone_hold: float = 0.0
var game_day: int = 1
var run_seconds: float = 0.0
var enemies_killed: int = 0
var crystals_collected: int = 0
var death_cause: String = "enemy"
var death_killer: String = ""
var death_place: String = "—"
var death_curse_pending: bool = false
var death_stats: Dictionary = {}

var _classes: Dictionary = {}
var _enemies: Dictionary = {}
var _equipment: Dictionary = {}
var _death_phrases: Dictionary = {}
var _run_clock_msec: int = 0
var _hitstop_until_usec: int = 0
var _time_scale_before_hitstop: float = 1.0


func _ready() -> void:
	_ensure_input_map()
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_balance()
	_apply_class_stats()
	load_settings()


func _process(delta: float) -> void:
	_update_hitstop()
	_tick_run_clock()
	if not get_tree().paused:
		tick_conceal(delta)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		if progress_loaded and not is_dead:
			save_game()


func load_balance() -> void:
	var data: Dictionary = BalanceData.load_all()
	var player: Dictionary = data.get("player", {})
	default_health = int(player.get("health", 50))
	default_damage = int(player.get("damage", 10))
	default_speed = float(player.get("speed", 5.5))
	sneak_mult = float(player.get("sneak_mult", 0.42))
	run_mult = float(player.get("run_mult", 1.45))
	noise_sneak = float(player.get("noise_sneak", 1.4))
	noise_walk = float(player.get("noise_walk", 3.6))
	noise_run = float(player.get("noise_run", 9.5))
	noise_roll = float(player.get("noise_roll", 7.2))
	noise_combat = float(player.get("noise_combat", 11.0))
	night_vision = float(player.get("night_vision", 0.7))
	torch_energy = float(player.get("torch_energy", 2.6))
	torch_range = float(player.get("torch_range", 9.0))
	shift_tap_time = float(player.get("shift_tap_time", 0.18))
	_classes = data.get("classes", {})
	_enemies = data.get("enemies", {})
	_equipment = data.get("equipment", {})
	_death_phrases = data.get("death", {})
	var buildings: Dictionary = data.get("buildings", {})
	var forge: Dictionary = buildings.get("forge", {})
	var infirmary: Dictionary = buildings.get("infirmary", {})
	forge_cost = int(forge.get("cost", 12))
	forge_damage_bonus = int(forge.get("damage_bonus", 10))
	infirmary_cost = int(infirmary.get("cost", 10))
	infirmary_health_bonus = int(infirmary.get("health_bonus", 20))
	var rewards: Dictionary = data.get("rewards", {})
	chest_reward = int(rewards.get("chest", 8))


func enemy_stats(kind: String) -> Dictionary:
	var stats: Variant = _enemies.get(kind, {})
	if stats is Dictionary:
		return stats
	return {}


func class_data() -> Dictionary:
	if class_id != "" and _classes.has(class_id) and _classes[class_id] is Dictionary:
		return _classes[class_id]
	return {}


func class_float(key: String, fallback: float) -> float:
	var data := class_data()
	if data.has(key):
		return float(data[key])
	return fallback


func class_int(key: String, fallback: int) -> int:
	var data := class_data()
	if data.has(key):
		return int(data[key])
	return fallback


func class_color(key: String, fallback: Color) -> Color:
	var data := class_data()
	if not data.has(key):
		return fallback
	var raw: Variant = data[key]
	if raw is Array and raw.size() >= 3:
		var alpha := fallback.a
		if raw.size() >= 4:
			alpha = float(raw[3])
		return Color(float(raw[0]), float(raw[1]), float(raw[2]), alpha)
	return fallback


func class_bool(key: String, fallback: bool) -> bool:
	var data := class_data()
	if data.has(key):
		return bool(data[key])
	return fallback


func attack_kind() -> String:
	return str(class_data().get("attack", "melee"))


func weapon_data() -> Dictionary:
	var weapons: Variant = _equipment.get("weapons", {})
	if weapons is Dictionary and weapons.has(weapon_id) and weapons[weapon_id] is Dictionary:
		return weapons[weapon_id]
	return {}


func weapon_float(key: String, fallback: float) -> float:
	var data := weapon_data()
	if data.has(key):
		return float(data[key])
	return fallback


func weapon_bool(key: String, fallback: bool) -> bool:
	var data := weapon_data()
	if data.has(key):
		return bool(data[key])
	return fallback


func skill_damage() -> int:
	var mult := class_float("skill_damage_mult", 1.0)
	if class_id == "warrior":
		return int(round(float(player_damage) * mult))
	return player_damage


func start_conceal(duration: float) -> void:
	concealed = true
	conceal_left = maxf(duration, 0.0)
	conceal_changed.emit(concealed)


func end_conceal() -> void:
	if not concealed and conceal_left <= 0.0:
		return
	concealed = false
	conceal_left = 0.0
	conceal_changed.emit(concealed)


func tick_conceal(delta: float) -> void:
	if not concealed:
		return
	conceal_left = maxf(conceal_left - delta, 0.0)
	if conceal_left <= 0.0:
		end_conceal()


func start_new_game() -> void:
	_reset_run()
	_begin_run_clock()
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
	_begin_run_clock()
	go_to_village()
	return true


func has_save() -> bool:
	return not _read_save().is_empty()


func go_to_village() -> void:
	progress_loaded = true
	take_return_stone()
	_change_scene(VILLAGE_SCENE)


func go_to_dungeon() -> void:
	progress_loaded = true
	grant_return_stone()
	_change_scene(DUNGEON_SCENE)


func go_to_perception_range() -> void:
	progress_loaded = true
	take_return_stone()
	_change_scene(PERCEPTION_SCENE)


func go_to_menu() -> void:
	if not is_dead:
		save_game()
	progress_loaded = false
	get_tree().paused = false
	_change_scene(MENU_SCENE)


func return_from_dungeon() -> void:
	# В деревне королева отдыхает и восстанавливает здоровье.
	# Камень принадлежит подземелью: любое возвращение домой его забирает.
	# Один цикл «подземелье → деревня» пока считается одним игровым днём.
	take_return_stone()
	heal_player_full()
	game_day += 1
	save_game()
	go_to_village()


func grant_return_stone() -> void:
	has_return_stone = true
	return_stone_hold = 0.0
	return_stone_changed.emit(has_return_stone)
	return_stone_hold_changed.emit(return_stone_hold, RETURN_STONE_HOLD)


func take_return_stone() -> void:
	has_return_stone = false
	return_stone_hold = 0.0
	return_stone_changed.emit(has_return_stone)
	return_stone_hold_changed.emit(return_stone_hold, RETURN_STONE_HOLD)


func advance_return_stone_hold(delta: float) -> bool:
	if not has_return_stone or delta <= 0.0:
		return false
	return_stone_hold = minf(return_stone_hold + delta, RETURN_STONE_HOLD)
	return_stone_hold_changed.emit(return_stone_hold, RETURN_STONE_HOLD)
	return return_stone_hold >= RETURN_STONE_HOLD


func cancel_return_stone_hold() -> void:
	if return_stone_hold <= 0.0:
		return
	return_stone_hold = 0.0
	return_stone_hold_changed.emit(return_stone_hold, RETURN_STONE_HOLD)


func interrupt_return_stone_hold() -> void:
	if return_stone_hold <= 0.0:
		return
	return_stone_hold = 0.0
	return_stone_hold_changed.emit(return_stone_hold, RETURN_STONE_HOLD)
	return_stone_interrupted.emit()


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
	end_conceal()
	_apply_class_stats()
	heal_player_full()
	class_changed.emit(class_id)
	skill_changed.emit(skill_name, skill_cooldown_left)
	save_game()


func _set_class(new_class_id: String) -> void:
	if not _classes.has(new_class_id):
		return
	class_id = new_class_id
	end_conceal()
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
		"crystals": crystals,
		"parts": parts,
		"forge_built": forge_built,
		"infirmary_built": infirmary_built,
		"class_id": class_id,
		"game_day": game_day,
		"run_seconds": run_seconds,
		"enemies_killed": enemies_killed,
		"crystals_collected": crystals_collected,
	}
	_flush_run_clock()
	data["run_seconds"] = run_seconds
	_write_save_atomic(data)


func load_game() -> bool:
	var data := _read_save()
	if data.is_empty():
		return false
	if data.has("crystals"):
		crystals = maxi(int(data.get("crystals", 0)), 0)
	else:
		crystals = maxi(int(data.get("coins", 0)), 0)
	coins = crystals
	parts = {}
	var saved_parts: Variant = data.get("parts", {})
	if saved_parts is Dictionary:
		for key in saved_parts.keys():
			parts[str(key)] = maxi(int(saved_parts[key]), 0)
	forge_built = bool(data.get("forge_built", false))
	infirmary_built = bool(data.get("infirmary_built", false))
	class_id = str(data.get("class_id", ""))
	if class_id != "" and not _classes.has(class_id):
		class_id = ""
	game_day = maxi(int(data.get("game_day", 1)), 1)
	run_seconds = maxf(float(data.get("run_seconds", 0.0)), 0.0)
	enemies_killed = maxi(int(data.get("enemies_killed", 0)), 0)
	crystals_collected = maxi(int(data.get("crystals_collected", crystals)), crystals)
	god_mode = false
	ui_busy = false
	is_dead = false
	blocking = false
	skill_cooldown_left = 0.0
	roll_cooldown_left = 0.0
	end_conceal()
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(crystals)
	crystals_changed.emit(crystals)
	parts_changed.emit()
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
	add_crystals(amount)


func add_crystals(amount: int) -> void:
	if amount <= 0:
		return
	crystals += amount
	crystals_collected += amount
	coins = crystals
	coins_changed.emit(crystals)
	crystals_changed.emit(crystals)


func add_part(part_id: String, amount: int = 1) -> void:
	if part_id == "" or amount <= 0:
		return
	parts[part_id] = int(parts.get(part_id, 0)) + amount
	parts_changed.emit()


func part_count(part_id: String) -> int:
	return int(parts.get(part_id, 0))


func part_title(part_id: String) -> String:
	var stats: Dictionary = enemy_stats(part_id)
	var title := str(stats.get("part_name", ""))
	if title != "":
		return title
	return part_id


func parts_summary() -> String:
	var bits: PackedStringArray = []
	for key in parts.keys():
		var count := int(parts[key])
		if count > 0:
			bits.append("%s: %d" % [part_title(str(key)), count])
	if bits.is_empty():
		return "Части: нет"
	return "Части: " + ", ".join(bits)


func try_buy_forge() -> bool:
	if forge_built or crystals < forge_cost:
		return false
	crystals -= forge_cost
	coins = crystals
	forge_built = true
	_apply_class_stats()
	coins_changed.emit(crystals)
	crystals_changed.emit(crystals)
	village_changed.emit()
	save_game()
	return true


func try_buy_infirmary() -> bool:
	if infirmary_built or crystals < infirmary_cost:
		return false
	crystals -= infirmary_cost
	coins = crystals
	infirmary_built = true
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(crystals)
	crystals_changed.emit(crystals)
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


func damage_player(amount: float, cause: String = "enemy", killer_name: String = "") -> void:
	if is_dead or god_mode or amount <= 0.0:
		return
	var taken := amount
	if blocking:
		taken = 0.0
	else:
		taken = amount * armor_damage_taken
		if taken > 0.0:
			taken = maxf(taken, 1.0)
	if taken <= 0.0:
		return
	player_health = maxf(player_health - taken, 0.0)
	health_changed.emit(player_health, player_max_health)
	interrupt_return_stone_hold()
	if player_health <= 0.0:
		death_cause = cause
		death_killer = killer_name
		_on_player_died()


func die_from_darkness() -> void:
	if is_dead or god_mode:
		return
	death_cause = "darkness"
	death_killer = ""
	player_health = 0.0
	health_changed.emit(player_health, player_max_health)
	_on_player_died()


func note_enemy_killed() -> void:
	enemies_killed += 1


func enemy_title(kind: String) -> String:
	var stats := enemy_stats(kind)
	var title := str(stats.get("title", ""))
	if title != "":
		return title
	return kind


func death_phrase(cause: String) -> String:
	var listed: Variant = _death_phrases.get(cause, [])
	if listed is Array and not listed.is_empty():
		var options: Array = listed
		return str(options[randi() % options.size()])
	if cause == "darkness":
		return "Тьма поглотила тебя"
	if cause == "curse":
		return "Ведьма не отпускает тебя…"
	return "Подземелье забрало тебя"


func finish_death_screen() -> void:
	is_dead = false
	death_curse_pending = false
	ui_busy = false
	progress_loaded = false
	get_tree().paused = false
	_change_scene(MENU_SCENE)


func finish_curse_rollback() -> void:
	death_curse_pending = false
	if load_game():
		progress_loaded = true
		is_dead = false
		get_tree().paused = false
		_begin_run_clock()
		go_to_village()
		return
	_show_permadeath_screen()


func heal_player_full() -> void:
	player_health = player_max_health
	health_changed.emit(player_health, player_max_health)


func set_witch_curse_test(enabled: bool) -> void:
	if not OS.is_debug_build():
		witch_curse_test = false
		return
	witch_curse_test = enabled


func _on_player_died() -> void:
	if is_dead:
		return
	blocking = false
	_restore_hitstop()
	_flush_run_clock()
	is_dead = true
	death_place = _current_death_place()
	player_died.emit()
	if witch_curse_test and OS.is_debug_build() and has_save():
		death_curse_pending = true
		_change_scene(GAME_OVER_SCENE)
		return
	_snapshot_death_stats()
	clear_save_file()
	_reset_run()
	is_dead = true
	_show_permadeath_screen()


func _show_permadeath_screen() -> void:
	death_curse_pending = false
	_change_scene(GAME_OVER_SCENE)


func _snapshot_death_stats() -> void:
	death_stats = {
		"cause": death_cause,
		"phrase": death_phrase(death_cause),
		"class_title": class_title(),
		"game_day": game_day,
		"run_seconds": run_seconds,
		"killer": death_killer if death_killer != "" else "—",
		"place": death_place,
		"enemies_killed": enemies_killed,
		"crystals_collected": crystals_collected,
		"parts": parts.duplicate(),
	}


func _current_death_place() -> String:
	var tree := get_tree()
	if tree == null:
		return "—"
	if tree.root.get_node_or_null("Dungeon") != null:
		return "Подземелье 1, комната"
	if tree.root.get_node_or_null("Village") != null:
		return "Деревня"
	var scene := tree.current_scene
	if scene != null and scene.name == "Dungeon":
		return "Подземелье 1, комната"
	if scene != null and scene.name == "Village":
		return "Деревня"
	return "—"


func _begin_run_clock() -> void:
	_run_clock_msec = Time.get_ticks_msec()


func _tick_run_clock() -> void:
	if not progress_loaded or is_dead:
		return
	_flush_run_clock()


func _flush_run_clock() -> void:
	if _run_clock_msec <= 0:
		_run_clock_msec = Time.get_ticks_msec()
		return
	var now := Time.get_ticks_msec()
	run_seconds += float(now - _run_clock_msec) / 1000.0
	_run_clock_msec = now


func _reset_run() -> void:
	class_id = ""
	coins = 0
	crystals = 0
	parts = {}
	game_day = 1
	run_seconds = 0.0
	enemies_killed = 0
	crystals_collected = 0
	forge_built = false
	infirmary_built = false
	god_mode = false
	ui_busy = false
	is_dead = false
	blocking = false
	skill_cooldown_left = 0.0
	roll_cooldown_left = 0.0
	end_conceal()
	_apply_class_stats()
	heal_player_full()
	coins_changed.emit(crystals)
	crystals_changed.emit(crystals)
	parts_changed.emit()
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
	player_max_health = float(data.get("health", default_health))
	skill_name = str(data.get("skill", "—"))
	_apply_equipment()
	var weapon := weapon_data()
	player_damage = int(weapon.get("damage", default_damage))
	player_speed = float(weapon.get("speed", default_speed))
	weapon_range = float(weapon.get("range", 1.6))
	if forge_built:
		player_damage += forge_damage_bonus
	if infirmary_built:
		player_max_health += float(infirmary_health_bonus)
	player_health = minf(player_health, player_max_health)
	health_changed.emit(player_health, player_max_health)


func _apply_equipment() -> void:
	armor_id = "none"
	weapon_id = "unarmed"
	armor_damage_taken = 1.0
	equipment_weight = 0.0
	var class_gear: Variant = {}
	var classes_gear: Variant = _equipment.get("classes", {})
	if classes_gear is Dictionary:
		class_gear = classes_gear.get(class_id, {})
	if class_gear is Dictionary:
		armor_id = str(class_gear.get("armor", "none"))
		weapon_id = str(class_gear.get("weapon", "unarmed"))
	var armor_table: Variant = _equipment.get("armor", {})
	if armor_table is Dictionary and armor_table.has(armor_id) and armor_table[armor_id] is Dictionary:
		var armor: Dictionary = armor_table[armor_id]
		armor_damage_taken = float(armor.get("damage_taken", 1.0))
		equipment_weight = float(armor.get("weight", 0.0))
	var stone: Variant = _equipment.get("return_stone", {})
	if stone is Dictionary and has_return_stone:
		equipment_weight += float(stone.get("weight", 0.0))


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
	_bind_key_only("interact", KEY_E)
	_bind_mouse_only("attack", MOUSE_BUTTON_LEFT)
	_add_key("skill", KEY_SPACE)
	_bind_key_only("roll", KEY_SHIFT)
	_bind_key_only("sneak", KEY_CTRL)
	_reset_action("camera_left")
	_reset_action("camera_right")
	_add_mouse("camera_drag", MOUSE_BUTTON_RIGHT)
	_add_mouse("zoom_in", MOUSE_BUTTON_WHEEL_UP)
	_add_mouse("zoom_out", MOUSE_BUTTON_WHEEL_DOWN)
	_add_key("pause", KEY_ESCAPE)
	_add_key("cheat_menu", KEY_F1)
	_add_key("cheat_menu", KEY_QUOTELEFT)
	_add_key("debug_dirs", KEY_F3)
	_bind_key_only("lock_on", KEY_TAB)
	_bind_key_only("return_stone", KEY_H)


func player_float(key: String, fallback: float) -> float:
	return BalanceData.player_float(key, fallback)


func set_player_gait(gait: String, noise_radius: float) -> void:
	player_gait = gait
	player_noise_radius = maxf(noise_radius, 0.0)


func emit_noise(at: Vector3, radius: float) -> void:
	if radius <= 0.0:
		return
	get_tree().call_group("enemies", "hear_noise", at, radius)


func toggle_debug_perception() -> void:
	debug_perception_visible = not debug_perception_visible
	debug_perception_changed.emit(debug_perception_visible)


func toggle_debug_torch() -> void:
	debug_torch = not debug_torch
	debug_torch_changed.emit(debug_torch)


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
