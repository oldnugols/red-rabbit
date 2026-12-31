extends Node3D

enum Role { BUILDER, DUNGEON, EXIT }

@export var role: Role = Role.BUILDER

@onready var _label: Label3D = $Label3D


func _ready() -> void:
	add_to_group("interactable")
	_refresh_label()
	GameManager.village_changed.connect(_on_village_changed)


func prompt_text() -> String:
	match role:
		Role.BUILDER:
			if GameManager.village_upgraded:
				return "Строитель: дом уже стоит"
			return "E — попросить строителя поставить дом"
		Role.DUNGEON:
			return "E — уйти в подземелье"
		Role.EXIT:
			return "E — вернуться в деревню"
	return "E — взаимодействие"


func interact(_player: Node) -> void:
	match role:
		Role.BUILDER:
			GameManager.set_village_upgraded(true)
			_refresh_label()
		Role.DUNGEON:
			GameManager.go_to_dungeon()
		Role.EXIT:
			GameManager.go_to_village()


func _on_village_changed(_upgraded: bool) -> void:
	_refresh_label()


func _refresh_label() -> void:
	match role:
		Role.BUILDER:
			_label.text = "Строитель"
		Role.DUNGEON:
			_label.text = "В данж"
		Role.EXIT:
			_label.text = "Выход"
