extends "res://scenes/level_base.gd"

const EXIT_DOOR := preload("res://entities/exit_door/exit_door.tscn")
const ENEMY_SCENE := preload("res://entities/enemy/enemy.tscn")
const BRUTE_SCENE := preload("res://entities/enemy/enemy_brute.tscn")
const CHEST_SCENE := preload("res://entities/chest/chest.tscn")
const MIMIC_SCENE := preload("res://entities/chest/mimic_chest.tscn")

var _cleared_announced: bool = false
var _exit_door: Node3D


func _ready() -> void:
	floor_color = Color(0.22, 0.20, 0.24)
	floor_size = Vector3(22.0, 0.4, 22.0)
	spawn_position = Vector3(0.0, 0.1, 6.0)
	super._ready()


func _after_world_ready() -> void:
	_exit_door = EXIT_DOOR.instantiate() as Node3D
	_exit_door.name = "ExitDoor"
	_exit_door.position = Vector3(0.0, 0.0, 7.5)
	add_child(_exit_door)
	spawn_enemy(Vector3(-3.5, 0.1, -2.0))
	spawn_enemy(Vector3(3.5, 0.1, -3.5))
	_spawn_brute(Vector3(0.0, 0.1, -6.5))
	_spawn_chest(CHEST_SCENE, "LootChest", Vector3(-6.5, 0.0, 1.5))
	_spawn_chest(MIMIC_SCENE, "MimicChest", Vector3(6.5, 0.0, 1.5))
	GameManager.grant_return_stone()
	call_deferred("bake_navigation")
	print("DUNGEON_READY")


func _process(_delta: float) -> void:
	var blocked := _room_has_threat()
	var door_open := _exit_door != null and _exit_door.has_method("is_open") and bool(_exit_door.is_open())
	if blocked:
		if door_open and _exit_door.has_method("close_door"):
			_exit_door.close_door()
			_close_exit_choice()
			if GameManager.notice_text == "Дверь выхода открыта":
				GameManager.set_notice("")
		_cleared_announced = false
		return
	if _cleared_announced:
		return
	_cleared_announced = true
	GameManager.set_notice("Дверь выхода открыта")
	if _exit_door != null and _exit_door.has_method("open_door"):
		_exit_door.open_door()


func _room_has_threat() -> bool:
	if not get_tree().get_nodes_in_group("enemies").is_empty():
		return true
	var mimic := get_node_or_null("MimicChest")
	return mimic != null and is_instance_valid(mimic)


func _close_exit_choice() -> void:
	var choice := get_node_or_null("ClearChoice")
	if choice == null:
		return
	choice.queue_free()
	GameManager.ui_busy = false


func is_cleared() -> bool:
	return _cleared_announced and not _room_has_threat()


func spawn_enemy(pos: Vector3) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Node3D
	enemy.position = pos
	add_child(enemy)
	if get_node_or_null("Enemy") == null:
		enemy.name = "Enemy"


func _spawn_brute(pos: Vector3) -> void:
	var brute := BRUTE_SCENE.instantiate() as Node3D
	brute.name = "EnemyBrute"
	brute.position = pos
	add_child(brute)


func _spawn_chest(scene: PackedScene, node_name: String, pos: Vector3) -> void:
	var chest := scene.instantiate() as Node3D
	chest.name = node_name
	chest.position = pos
	add_child(chest)
