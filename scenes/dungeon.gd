extends "res://scenes/level_base.gd"

const NPC_EXIT := preload("res://entities/npc/npc_exit.tscn")
const ENEMY_SCENE := preload("res://entities/enemy/enemy.tscn")


func _ready() -> void:
	floor_color = Color(0.22, 0.20, 0.24)
	floor_size = Vector3(22.0, 0.4, 22.0)
	spawn_position = Vector3(0.0, 0.1, 6.0)
	super._ready()


func _after_world_ready() -> void:
	var exit_npc := NPC_EXIT.instantiate() as Node3D
	exit_npc.position = Vector3(0.0, 0.0, 7.5)
	add_child(exit_npc)
	spawn_enemy(Vector3(0.0, 0.1, -3.0))
	print("DUNGEON_READY")


func spawn_enemy(pos: Vector3) -> void:
	var enemy := ENEMY_SCENE.instantiate() as Node3D
	enemy.position = pos
	add_child(enemy)
