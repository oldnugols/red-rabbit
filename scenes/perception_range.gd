extends "res://scenes/level_base.gd"

const ENEMY_SCENE := preload("res://entities/enemy/enemy.tscn")

var _patrol: Node3D
var _post: Node3D


func _ready() -> void:
	floor_color = Color(0.16, 0.15, 0.18)
	floor_size = Vector3(36.0, 0.4, 36.0)
	spawn_position = Vector3(0.0, 0.1, 12.0)
	super._ready()


func _build_world() -> void:
	_add_sun()
	_add_environment()
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun:
		sun.light_energy = 0.18
	_add_box("Floor", Vector3(0.0, -0.2, 0.0), floor_size, floor_color, true)
	_add_box("WallNorth", Vector3(0.0, 1.6, -floor_size.z * 0.5), Vector3(floor_size.x, 3.2, 0.4), Color(0.22, 0.2, 0.2), true)
	_add_box("WallSouth", Vector3(0.0, 1.6, floor_size.z * 0.5), Vector3(floor_size.x, 3.2, 0.4), Color(0.22, 0.2, 0.2), true)
	_add_box("WallWest", Vector3(-floor_size.x * 0.5, 1.6, 0.0), Vector3(0.4, 3.2, floor_size.z), Color(0.22, 0.2, 0.2), true)
	_add_box("WallEast", Vector3(floor_size.x * 0.5, 1.6, 0.0), Vector3(0.4, 3.2, floor_size.z), Color(0.22, 0.2, 0.2), true)
	_add_box("HighWall", Vector3(-2.0, 1.6, 1.0), Vector3(0.45, 3.2, 8.0), Color(0.28, 0.24, 0.22), true)
	_add_box("WaistCrateA", Vector3(3.2, 0.5, 3.4), Vector3(1.6, 1.0, 1.1), Color(0.42, 0.32, 0.2), true)
	_add_box("WaistCrateB", Vector3(5.4, 0.5, 1.6), Vector3(1.2, 1.0, 1.8), Color(0.4, 0.3, 0.18), true)
	_add_box("HalfWall", Vector3(1.4, 0.55, -1.2), Vector3(3.4, 1.1, 0.4), Color(0.34, 0.3, 0.26), true)
	_add_box("ColumnA", Vector3(-7.0, 1.5, -3.0), Vector3(0.8, 3.0, 0.8), Color(0.3, 0.28, 0.26), true)
	_add_box("ColumnB", Vector3(-7.0, 1.5, 2.5), Vector3(0.8, 3.0, 0.8), Color(0.3, 0.28, 0.26), true)
	_add_box("CorridorWest", Vector3(8.6, 1.5, -6.5), Vector3(0.4, 3.0, 8.0), Color(0.26, 0.23, 0.22), true)
	_add_box("CorridorEast", Vector3(11.4, 1.5, -8.2), Vector3(0.4, 3.0, 4.6), Color(0.26, 0.23, 0.22), true)
	_add_box("CorridorCorner", Vector3(10.0, 1.5, -10.6), Vector3(3.2, 3.0, 0.4), Color(0.26, 0.23, 0.22), true)
	_add_dark_zone()
	_add_lit_zone()


func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.04, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.12, 0.13, 0.16)
	env.ambient_light_energy = 0.22
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = true
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func _add_dark_zone() -> void:
	var marker := _add_box("DarkZone", Vector3(-10.5, 0.02, 6.0), Vector3(8.0, 0.04, 8.0), Color(0.05, 0.05, 0.07), false)
	marker.name = "DarkZone"


func _add_lit_zone() -> void:
	_add_box("LitZone", Vector3(10.0, 0.02, 6.5), Vector3(8.0, 0.04, 8.0), Color(0.28, 0.24, 0.16), false)
	var lamp := OmniLight3D.new()
	lamp.name = "LitLamp"
	lamp.light_color = Color(1.0, 0.86, 0.55)
	lamp.light_energy = 2.8
	lamp.omni_range = 8.5
	lamp.shadow_enabled = true
	lamp.position = Vector3(10.0, 2.6, 6.5)
	lamp.add_to_group("perception_light")
	add_child(lamp)


func _after_world_ready() -> void:
	_patrol = _spawn_guard("PatrolEnemy", Vector3(-6.5, 0.1, -8.0), "patrol")
	if _patrol:
		_patrol.set("patrol_points", PackedVector3Array([
			Vector3(-6.5, 0.1, -8.0),
			Vector3(-10.5, 0.1, -4.0),
			Vector3(-4.0, 0.1, -3.5),
		]))
	_post = _spawn_guard("PostEnemy", Vector3(9.8, 0.1, -4.2), "post")
	if _post:
		_post.rotation.y = deg_to_rad(180.0)
	GameManager.debug_perception_visible = true
	GameManager.debug_perception_changed.emit(true)
	call_deferred("bake_navigation")
	print("PERCEPTION_READY")


func spawn_enemy(pos: Vector3) -> void:
	_spawn_guard("SpawnedEnemy", pos, "post")


func _spawn_guard(node_name: String, pos: Vector3, guard_duty: String) -> Node3D:
	var enemy := ENEMY_SCENE.instantiate() as Node3D
	enemy.name = node_name
	enemy.position = pos
	enemy.set("duty", guard_duty)
	add_child(enemy)
	return enemy
