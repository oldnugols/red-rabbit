extends CanvasLayer

@onready var _health: Label = %HealthLabel
@onready var _health_bar: ProgressBar = %HealthBar
@onready var _coins: Label = %CoinsLabel
@onready var _class_label: Label = %ClassLabel
@onready var _skill: Label = %SkillLabel
@onready var _skill_bar: ProgressBar = %SkillBar
@onready var _roll: Label = %RollLabel
@onready var _roll_bar: ProgressBar = %RollBar
@onready var _prompt: Label = %PromptLabel
@onready var _god: Label = %GodLabel
@onready var _notice: Label = %NoticeLabel
@onready var _controls: Label = %ControlsLabel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.health_changed.connect(_on_health)
	GameManager.coins_changed.connect(_on_coins)
	GameManager.class_changed.connect(_on_class)
	GameManager.skill_changed.connect(_on_skill)
	GameManager.roll_changed.connect(_on_roll)
	GameManager.prompt_changed.connect(_on_prompt)
	GameManager.god_mode_changed.connect(_on_god)
	GameManager.notice_changed.connect(_on_notice)
	_on_health(GameManager.player_health, GameManager.player_max_health)
	_on_coins(GameManager.coins)
	_on_class(GameManager.class_id)
	_on_skill(GameManager.skill_name, GameManager.skill_cooldown_left)
	_on_roll(GameManager.roll_cooldown_left, GameManager.ROLL_COOLDOWN)
	_on_prompt(GameManager.prompt_text)
	_on_god(GameManager.god_mode)
	_on_notice(GameManager.notice_text)
	_controls.text = "WASD — ход   мышь — камера   Tab — захват   колесо — цель   F — действие   ЛКМ — удар   Shift — перекат"
	_style_bar(_health_bar, Color(0.82, 0.22, 0.2))
	_style_bar(_skill_bar, Color(0.9, 0.72, 0.28))
	_style_bar(_roll_bar, Color(0.35, 0.7, 0.95))


func _on_health(current: int, maximum: int) -> void:
	_health.text = "Здоровье: %d / %d" % [current, maximum]
	_health_bar.max_value = maxf(float(maximum), 1.0)
	_health_bar.value = float(current)


func _on_coins(amount: int) -> void:
	_coins.text = "Монеты: %d" % amount


func _on_class(_class_id: String) -> void:
	_class_label.text = "Класс: %s" % GameManager.class_title()


func _on_skill(skill_name: String, cooldown_left: float) -> void:
	if not GameManager.has_class():
		_skill.text = "Навык: сначала выбери класс"
		_skill_bar.value = 0.0
	elif cooldown_left > 0.05:
		_skill.text = "Навык: %s (%.1f)" % [skill_name, cooldown_left]
		_skill_bar.value = 1.0 - clampf(cooldown_left / GameManager.SKILL_COOLDOWN, 0.0, 1.0)
	else:
		_skill.text = "Навык: %s — Пробел" % skill_name
		_skill_bar.value = 1.0


func _on_roll(cooldown_left: float, cooldown_max: float) -> void:
	if cooldown_left > 0.05:
		_roll.text = "Перекат: %.1f" % cooldown_left
		_roll_bar.value = 1.0 - clampf(cooldown_left / maxf(cooldown_max, 0.01), 0.0, 1.0)
	else:
		_roll.text = "Перекат — Shift"
		_roll_bar.value = 1.0


func _on_prompt(text: String) -> void:
	_prompt.text = text


func _on_god(enabled: bool) -> void:
	_god.visible = enabled
	_god.text = "Бессмертие"


func _on_notice(text: String) -> void:
	_notice.text = text


func _style_bar(bar: ProgressBar, fill: Color) -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = Color(0.08, 0.06, 0.07, 0.85)
	var front := StyleBoxFlat.new()
	front.bg_color = fill
	bar.add_theme_stylebox_override("background", back)
	bar.add_theme_stylebox_override("fill", front)
