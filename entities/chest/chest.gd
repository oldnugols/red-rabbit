extends Node3D

const COIN_SCENE := preload("res://entities/loot/coin_pickup.tscn")
const MIMIC_SCENE := preload("res://entities/enemy/enemy_mimic.tscn")
const DEBUG_SHAPES := preload("res://systems/debug_shapes.gd")

@export var is_mimic: bool = false
@export var coin_reward: int = 8

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _label: Label3D = $Label3D

var _opened: bool = false
var _debug_hurtbox: MeshInstance3D


func _ready() -> void:
	add_to_group("interactable")
	coin_reward = GameManager.chest_reward
	_refresh_label()
	_setup_debug_hurtbox()


func prompt_text() -> String:
	if _opened:
		return "Сундук пуст"
	return "E — открыть сундук"


func interact(_player: Node) -> void:
	if _opened:
		return
	_opened = true
	coin_reward = GameManager.chest_reward
	if is_mimic:
		_reveal_mimic()
		return
	_give_loot()


func receive_hit(_amount: int, _pierce: bool = false) -> void:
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
	if mimic.has_method("start_ambush"):
		mimic.start_ambush()
	queue_free()


func _setup_debug_hurtbox() -> void:
	if not OS.is_debug_build():
		return
	var shape := get_node_or_null("Hurtbox/CollisionShape3D") as CollisionShape3D
	_debug_hurtbox = DEBUG_SHAPES.attach_collision_debug(shape, Color(1.0, 0.92, 0.2, 0.32), "DebugHitShape")
	GameManager.debug_dirs_changed.connect(_on_debug_dirs_changed)
	_on_debug_dirs_changed(GameManager.debug_dirs_visible)


func _on_debug_dirs_changed(enabled: bool) -> void:
	if _debug_hurtbox:
		_debug_hurtbox.visible = enabled


func _refresh_label() -> void:
	if _opened:
		_label.text = "Пусто"
	else:
		_label.text = "Сундук"
