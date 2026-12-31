extends CanvasLayer

@onready var _health: Label = %HealthLabel
@onready var _prompt: Label = %PromptLabel
@onready var _god: Label = %GodLabel


func _ready() -> void:
	GameManager.health_changed.connect(_on_health)
	GameManager.prompt_changed.connect(_on_prompt)
	GameManager.god_mode_changed.connect(_on_god)
	_on_health(GameManager.player_health, GameManager.player_max_health)
	_on_prompt(GameManager.prompt_text)
	_on_god(GameManager.god_mode)


func _on_health(current: int, maximum: int) -> void:
	_health.text = "Здоровье: %d / %d" % [current, maximum]


func _on_prompt(text: String) -> void:
	_prompt.text = text


func _on_god(enabled: bool) -> void:
	_god.visible = enabled
	_god.text = "Бессмертие"
