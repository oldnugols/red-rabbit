extends RefCounted
class_name BalanceData

const PLAYER_PATH := "res://data/player.json"
const CLASSES_PATH := "res://data/classes.json"
const BUILDINGS_PATH := "res://data/buildings.json"
const ENEMIES_PATH := "res://data/enemies.json"
const REWARDS_PATH := "res://data/rewards.json"
const EQUIPMENT_PATH := "res://data/equipment.json"
const DEATH_PATH := "res://data/death.json"


static func load_all() -> Dictionary:
	return {
		"player": _read_dict(PLAYER_PATH),
		"classes": _read_dict(CLASSES_PATH),
		"buildings": _read_dict(BUILDINGS_PATH),
		"enemies": _read_dict(ENEMIES_PATH),
		"rewards": _read_dict(REWARDS_PATH),
		"equipment": _read_dict(EQUIPMENT_PATH),
		"death": _read_dict(DEATH_PATH),
	}


static func _read_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Balance file missing: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("Balance file is not an object: %s" % path)
	return {}


static func player_float(key: String, fallback: float) -> float:
	var player := _read_dict(PLAYER_PATH)
	if player.has(key):
		return float(player[key])
	return fallback
