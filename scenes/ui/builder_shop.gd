extends CanvasLayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameManager.ui_busy = true
	%ForgeButton.pressed.connect(_buy_forge)
	%InfirmaryButton.pressed.connect(_buy_infirmary)
	%CloseButton.pressed.connect(_close)
	GameManager.crystals_changed.connect(_on_coins_changed)
	GameManager.village_changed.connect(_refresh)
	_refresh()
	%CloseButton.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	# Esc закрывает лавку и не открывает паузу поверх неё.
	if event.is_action_pressed("pause"):
		_close()
		get_viewport().set_input_as_handled()


func _buy_forge() -> void:
	if GameManager.try_buy_forge():
		_refresh()
	else:
		%StatusLabel.text = "Не хватает кристаллов или кузница уже стоит"


func _buy_infirmary() -> void:
	if GameManager.try_buy_infirmary():
		_refresh()
	else:
		%StatusLabel.text = "Не хватает кристаллов или лазарет уже стоит"


func _on_coins_changed(_amount: int) -> void:
	_refresh()


func _refresh() -> void:
	%CoinsLabel.text = "Кристаллы: %d" % GameManager.crystals
	if GameManager.forge_built:
		%ForgeButton.text = "Кузница построена (+%d урон)" % GameManager.forge_damage_bonus
		%ForgeButton.disabled = true
	else:
		%ForgeButton.text = "Кузница — %d кристаллов (+%d урон)" % [GameManager.forge_cost, GameManager.forge_damage_bonus]
		%ForgeButton.disabled = false
	if GameManager.infirmary_built:
		%InfirmaryButton.text = "Лазарет построен (+%d макс. HP)" % GameManager.infirmary_health_bonus
		%InfirmaryButton.disabled = true
	else:
		%InfirmaryButton.text = "Лазарет — %d кристаллов (+%d макс. HP)" % [GameManager.infirmary_cost, GameManager.infirmary_health_bonus]
		%InfirmaryButton.disabled = false
	%StatusLabel.text = "Потрать добычу из подземелья на деревню"


func _close() -> void:
	GameManager.ui_busy = false
	queue_free()
