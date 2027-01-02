extends Node3D

const PLAYER_SCENE := preload("res://entities/player/player.tscn")
const CAMERA_SCENE := preload("res://systems/camera_rig.tscn")
const PAUSE_SCENE := preload("res://scenes/ui/pause_menu.tscn")
const CHEAT_SCENE := preload("res://scenes/ui/cheat_menu.tscn")
const HUD_SCENE := preload("res://scenes/ui/hud.tscn")

@export var spawn_position: Vector3 = Vector3(0.0, 0.1, 4.0)
@export var floor_color: Color = Color(0.35, 0.42, 0.28)
@export var floor_size: Vector3 = Vector3(28.0, 0.4, 28.0)


func _ready() -> void:
	_build_world()
	_spawn_player_and_camera()
	_spawn_ui()
	_after_world_ready()


func _after_world_ready() -> void:
	pass


func _build_world() -> void:
	_add_sun()
	_add_environment()
	_add_box("Floor", Vector3(0.0, -0.2, 0.0), floor_size, floor_color, true)
	_add_box("WallNorth", Vector3(0.0, 1.0, -floor_size.z * 0.5), Vector3(floor_size.x, 2.0, 0.4), Color(0.25, 0.22, 0.2), true)
	_add_box("WallSouth", Vector3(0.0, 1.0, floor_size.z * 0.5), Vector3(floor_size.x, 2.0, 0.4), Color(0.25, 0.22, 0.2), true)
	_add_box("WallWest", Vector3(-floor_size.x * 0.5, 1.0, 0.0), Vector3(0.4, 2.0, floor_size.z), Color(0.25, 0.22, 0.2), true)
	_add_box("WallEast", Vector3(floor_size.x * 0.5, 1.0, 0.0), Vector3(0.4, 2.0, floor_size.z), Color(0.25, 0.22, 0.2), true)


func _spawn_player_and_camera() -> void:
	var player := PLAYER_SCENE.instantiate() as CharacterBody3D
	player.name = "Player"
	player.position = spawn_position
	add_child(player)
	var camera := CAMERA_SCENE.instantiate() as Node3D
	camera.name = "CameraRig"
	add_child(camera)
	camera.set("target_path", NodePath("../Player"))
	camera.global_position = player.global_position
	player.reset_physics_interpolation()
	camera.reset_physics_interpolation()


func _spawn_ui() -> void:
	add_child(HUD_SCENE.instantiate())
	add_child(PAUSE_SCENE.instantiate())
	if OS.is_debug_build():
		add_child(CHEAT_SCENE.instantiate())


func _add_sun() -> void:
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -30.0, 0.0)
	sun.shadow_enabled = true
	sun.add_to_group("perception_light")
	add_child(sun)


func _add_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)


func _add_box(node_name: String, pos: Vector3, size: Vector3, color: Color, collide: bool) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mesh_instance.material_override = mat
	mesh_instance.position = pos
	add_child(mesh_instance)
	if collide:
		var body := StaticBody3D.new()
		body.name = node_name + "Body"
		body.collision_layer = 1
		body.collision_mask = 0
		body.position = pos
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		add_child(body)
	return mesh_instance


func bake_navigation() -> void:
	var region := get_node_or_null("NavigationRegion3D") as NavigationRegion3D
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "NavigationRegion3D"
		add_child(region)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_collision_mask = 1
	nav_mesh.agent_radius = 0.45
	nav_mesh.agent_height = 1.6
	region.navigation_mesh = nav_mesh
	region.bake_navigation_mesh()
