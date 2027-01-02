extends "res://scenes/level_base.gd"

const NPC_BUILDER := preload("res://entities/npc/npc_builder.tscn")
const NPC_DUNGEON := preload("res://entities/npc/npc_dungeon.tscn")
const NPC_ELDER := preload("res://entities/npc/npc_elder.tscn")

var _forge: Node3D
var _infirmary: Node3D


func _ready() -> void:
	floor_color = Color(0.38, 0.48, 0.30)
	super._ready()


func _after_world_ready() -> void:
	GameManager.take_return_stone()
	var builder := NPC_BUILDER.instantiate() as Node3D
	builder.position = Vector3(-4.0, 0.0, 0.0)
	add_child(builder)
	var guide := NPC_DUNGEON.instantiate() as Node3D
	guide.position = Vector3(4.0, 0.0, -2.0)
	add_child(guide)
	var elder := NPC_ELDER.instantiate() as Node3D
	elder.position = Vector3(0.0, 0.0, -4.0)
	add_child(elder)
	_forge = _make_forge()
	_infirmary = _make_infirmary()
	_refresh_buildings()
	GameManager.village_changed.connect(_refresh_buildings)
	print("VILLAGE_READY")


func _refresh_buildings() -> void:
	_set_building_visible(_forge, GameManager.forge_built)
	_set_building_visible(_infirmary, GameManager.infirmary_built)


func _set_building_visible(building: Node3D, visible_now: bool) -> void:
	if building == null:
		return
	building.visible = visible_now
	building.process_mode = Node.PROCESS_MODE_INHERIT if visible_now else Node.PROCESS_MODE_DISABLED
	for child in building.get_children():
		if child is StaticBody3D:
			(child as StaticBody3D).collision_layer = 1 if visible_now else 0


func _make_forge() -> Node3D:
	var forge := Node3D.new()
	forge.name = "Forge"
	forge.position = Vector3(-4.0, 0.0, -4.0)
	add_child(forge)
	_child_box(forge, "Body", Vector3(0.0, 1.0, 0.0), Vector3(3.0, 2.0, 3.0), Color(0.35, 0.32, 0.3))
	_child_box(forge, "Chimney", Vector3(0.9, 2.4, -0.8), Vector3(0.6, 1.2, 0.6), Color(0.25, 0.22, 0.2))
	_child_box(forge, "Anvil", Vector3(1.8, 0.35, 0.6), Vector3(0.8, 0.7, 0.5), Color(0.2, 0.2, 0.22))
	_add_building_collider(forge, Vector3(3.0, 2.0, 3.0))
	return forge


func _make_infirmary() -> Node3D:
	var hut := Node3D.new()
	hut.name = "Infirmary"
	hut.position = Vector3(4.0, 0.0, -5.0)
	add_child(hut)
	_child_box(hut, "Body", Vector3(0.0, 0.9, 0.0), Vector3(2.6, 1.8, 2.6), Color(0.72, 0.7, 0.62))
	_child_box(hut, "Roof", Vector3(0.0, 2.05, 0.0), Vector3(3.0, 0.4, 3.0), Color(0.55, 0.2, 0.2))
	_child_box(hut, "Cross", Vector3(0.0, 1.3, 1.35), Vector3(0.25, 0.8, 0.08), Color(0.75, 0.15, 0.15))
	_add_building_collider(hut, Vector3(2.6, 1.8, 2.6))
	return hut


func _add_building_collider(building: Node3D, size: Vector3) -> void:
	var collider := StaticBody3D.new()
	collider.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = Vector3(0.0, size.y * 0.5, 0.0)
	collider.add_child(shape)
	building.add_child(collider)


func _child_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mesh_instance.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh_instance.material_override = mat
	mesh_instance.position = pos
	parent.add_child(mesh_instance)
	return mesh_instance
