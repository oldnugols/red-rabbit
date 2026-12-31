extends Node3D

const COIN_SCENE := preload("res://entities/loot/coin_pickup.tscn")
const MIMIC_SCENE := preload("res://entities/enemy/enemy_mimic.tscn")

@export var is_mimic: bool = false
@export var coin_reward: int = 8

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $Label3D

var _opened: bool = false


func _ready() -> void:
	add_to_group("interactable")
	_refresh_label()


func prompt_text() -> String:
	if _opened:
		return "Сундук пуст"
	return "E — открыть сундук"


func interact(_player: Node) -> void:
	if _opened:
		return
	_opened = true
	if is_mimic:
		_reveal_mimic()
		return
	_give_loot()


func receive_hit(_amount: int) -> void:
	# Удар по закрытому мимику тоже раскрывает его.
	if is_mimic and not _opened:
		_opened = true
		_reveal_mimic()


func _give_loot() -> void:
	remove_from_group("interactable")
	_mesh.scale = Vector3(1.0, 0.45, 1.0)
	_mesh.position.y = 0.22
	_refresh_label()
	var pickup := COIN_SCENE.instantiate() as Area3D
	pickup.set("amount", coin_reward)
	get_parent().add_child(pickup)
	pickup.global_position = global_position + Vector3(0.0, 0.0, 0.8)


func _reveal_mimic() -> void:
	remove_from_group("interactable")
	var mimic := MIMIC_SCENE.instantiate() as Node3D
	get_parent().add_child(mimic)
	mimic.global_position = global_position
	queue_free()


func _refresh_label() -> void:
	if _opened:
		_label.text = "Пусто"
	else:
		_label.text = "Сундук"
