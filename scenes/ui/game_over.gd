extends Control

const CURSE_HOLD := 1.6

@onready var _title: Label = %Title
@onready var _stats: Label = %Stats
@onready var _restart: Button = %RestartButton

var _curse_left: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_restart.pressed.connect(_on_restart)
	if GameManager.death_curse_pending:
		_title.text = GameManager.death_phrase("curse")
		_stats.visible = false
		_restart.visible = false
		_curse_left = CURSE_HOLD
	else:
		_title.text = str(GameManager.death_stats.get("phrase", GameManager.death_phrase("enemy")))
		_stats.text = _stats_text()
		_restart.grab_focus()
	print("GAME_OVER_READY")


func _process(delta: float) -> void:
	if _curse_left <= 0.0:
		return
	_curse_left -= delta
	if _curse_left <= 0.0:
		GameManager.finish_curse_rollback()


func _on_restart() -> void:
	GameManager.finish_death_screen()


func _stats_text() -> String:
	var stats: Dictionary = GameManager.death_stats
	var day := int(stats.get("game_day", 1))
	var lines: PackedStringArray = [
		"Класс: %s" % str(stats.get("class_title", "нет")),
		"Прожила: %s, %s" % [_day_text(day), _time_text(float(stats.get("run_seconds", 0.0)))],
		"Кто убил: %s" % str(stats.get("killer", "—")),
		"Где погибла: %s" % str(stats.get("place", "—")),
		"Убито врагов: %d" % int(stats.get("enemies_killed", 0)),
		"Собрано кристаллов: %d" % int(stats.get("crystals_collected", 0)),
		"Собрано частей: %s" % _parts_text(stats.get("parts", {})),
	]
	return "\n".join(lines)


func _day_text(day: int) -> String:
	var n := day % 100
	var n1 := n % 10
	if n > 10 and n < 20:
		return "%d дней" % day
	if n1 == 1:
		return "%d день" % day
	if n1 >= 2 and n1 <= 4:
		return "%d дня" % day
	return "%d дней" % day


func _time_text(seconds: float) -> String:
	var total := maxi(int(seconds), 0)
	var hours := total / 3600
	var minutes := (total % 3600) / 60
	var secs := total % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, secs]
	return "%02d:%02d" % [minutes, secs]


func _parts_text(raw: Variant) -> String:
	if not (raw is Dictionary) or raw.is_empty():
		return "нет"
	var parts: Dictionary = raw
	var bits: PackedStringArray = []
	for key in parts.keys():
		var part_id := str(key)
		bits.append("%s ×%d" % [GameManager.part_title(part_id), int(parts[key])])
	return ", ".join(bits)
