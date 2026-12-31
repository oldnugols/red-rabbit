extends CanvasLayer

@onready var _health: Label = %HealthLabel
@onready var _coins: Label = %CoinsLabel
@onready var _class_label: Label = %ClassLabel
@onready var _skill: Label = %SkillLabel
@onready var _prompt: Label = %PromptLabel
@onready var _god: Label = %GodLabel
@onready var _notice: Label = %NoticeLabel
@onready var _controls: Label = %ControlsLabel


func _ready() -> void:
	GameManager.health_changed.connect(_on_health)
	GameManager.coins_changed.connect(_on_coins)
	GameManager.class_changed.connect(_on_class)
	GameManager.skill_changed.connect(_on_skill)
	GameManager.prompt_changed.connect(_on_prompt)
	GameManager.god_mode_changed.connect(_on_god)
	GameManager.notice_changed.connect(_on_notice)
	_on_health(GameManager.player_health, GameManager.player_max_health)
	_on_coins(GameManager.coins)
	_on_class(GameManager.class_id)
	_on_skill(GameManager.skill_name, GameManager.skill_cooldown_left)
	_on_prompt(GameManager.prompt_text)
	_on_god(GameManager.god_mode)
	_on_notice(GameManager.notice_text)
	_controls.text = "WASD — ход   мышь — камера   Tab — захват   колесо — цель   F — действие   ЛКМ — удар"


func _on_health(current: int, maximum: int) -> void:
	_health.text = "Здоровье: %d / %d" % [current, maximum]


func _on_coins(amount: int) -> void:
	_coins.text = "Монеты: %d" % amount


func _on_class(_class_id: String) -> void:
	_class_label.text = "Класс: %s" % GameManager.class_title()


func _on_skill(skill_name: String, cooldown_left: float) -> void:
	if not GameManager.has_class():
		_skill.text = "Навык: сначала выбери класс"
	elif cooldown_left > 0.05:
		_skill.text = "Навык: %s (%.1f)" % [skill_name, cooldown_left]
	else:
		_skill.text = "Навык: %s — Пробел" % skill_name


func _on_prompt(text: String) -> void:
	_prompt.text = text


func _on_god(enabled: bool) -> void:
	_god.visible = enabled
	_god.text = "Бессмертие"


func _on_notice(text: String) -> void:
	_notice.text = text
