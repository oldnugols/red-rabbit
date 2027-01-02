extends Node3D

const CLEAR_CHOICE_SCENE := preload("res://scenes/ui/clear_choice.tscn")

@export var label_range: float = 3.6

@onready var _door: MeshInstance3D = $Door
@onready var _seal: MeshInstance3D = $Seal
@onready var _label: Label3D = $Label3D

var _open: bool = false


func _ready() -> void:
	add_to_group("interactable")
	_apply_look()
	_update_label_visibility()


func _process(_delta: float) -> void:
	_update_label_visibility()


func is_open() -> bool:
	return _open


func open_door() -> void:
	_open = true
	_apply_look()


func close_door() -> void:
	_open = false
	_apply_look()


func prompt_text() -> String:
	if not _open:
		return "Дверь выхода запечатана"
	return "E — дверь выхода"


func interact(_player: Node) -> void:
	if not _open:
		GameManager.set_notice("Дверь выхода запечатана, пока комната не зачищена")
		return
	if GameManager.ui_busy:
		return
	var level := get_parent()
	if level == null:
		return
	if level.get_node_or_null("ClearChoice") != null:
		return
	var choice := CLEAR_CHOICE_SCENE.instantiate()
	choice.name = "ClearChoice"
	level.add_child(choice)


func _apply_look() -> void:
	if _open:
		_door.position = Vector3(1.15, 1.1, 0.0)
		_door.rotation.y = deg_to_rad(-70.0)
		_seal.visible = false
		_label.text = "Выход открыт"
	else:
		_door.position = Vector3(0.0, 1.1, 0.0)
		_door.rotation.y = 0.0
		_seal.visible = true
		_label.text = "Выход запечатан"


func _update_label_visibility() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		_label.visible = false
		return
	var near_player := global_position.distance_to(player.global_position) <= label_range
	var camera := get_viewport().get_camera_3d()
	var far_from_camera := camera == null or camera.global_position.distance_to(global_position) >= 2.2
	_label.visible = near_player and far_from_camera
