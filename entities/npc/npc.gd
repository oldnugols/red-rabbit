extends Node3D

enum Role { BUILDER, DUNGEON, EXIT, ELDER }

const CLASS_CHOICE_SCENE := preload("res://scenes/ui/class_choice.tscn")
const BUILDER_SHOP_SCENE := preload("res://scenes/ui/builder_shop.tscn")

@export var role: Role = Role.BUILDER

@onready var _label: Label3D = $Label3D


func _ready() -> void:
	add_to_group("interactable")
	_refresh_label()
	GameManager.village_changed.connect(_on_village_changed)
	GameManager.class_changed.connect(_on_class_changed)


func prompt_text() -> String:
	match role:
		Role.BUILDER:
			return "E — поговорить со строителем"
		Role.DUNGEON:
			if not GameManager.has_class():
				return "Сначала получи татуировку у старейшины"
			return "E — уйти в подземелье"
		Role.EXIT:
			return "Дверь выхода запечатана"
		Role.ELDER:
			if GameManager.has_class():
				return "Татуировка: %s" % GameManager.class_title()
			return "E — выбрать класс у старейшины"
	return "E — взаимодействие"


func interact(_player: Node) -> void:
	match role:
		Role.BUILDER:
			_open_ui(BUILDER_SHOP_SCENE)
		Role.DUNGEON:
			if not GameManager.has_class():
				GameManager.set_prompt("Проводник: сначала татуировка у старейшины")
				return
			GameManager.go_to_dungeon()
		Role.EXIT:
			GameManager.set_notice("Дверь выхода запечатана, пока комната не зачищена")
		Role.ELDER:
			if GameManager.has_class():
				return
			_open_ui(CLASS_CHOICE_SCENE)


func _open_ui(scene: PackedScene) -> void:
	if GameManager.ui_busy:
		return
	var ui := scene.instantiate()
	get_parent().add_child(ui)


func _on_village_changed() -> void:
	_refresh_label()


func _on_class_changed(_class_id: String) -> void:
	_refresh_label()


func _refresh_label() -> void:
	match role:
		Role.BUILDER:
			_label.text = "Строитель"
		Role.DUNGEON:
			_label.text = "В данж"
		Role.EXIT:
			_label.text = "Выход"
		Role.ELDER:
			_label.text = "Старейшина"
