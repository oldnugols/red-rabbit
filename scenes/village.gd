extends "res://scenes/level_base.gd"

const NPC_BUILDER := preload("res://entities/npc/npc_builder.tscn")
const NPC_DUNGEON := preload("res://entities/npc/npc_dungeon.tscn")

var _house: Node3D


func _ready() -> void:
	floor_color = Color(0.38, 0.48, 0.30)
	super._ready()


func _after_world_ready() -> void:
	var builder := NPC_BUILDER.instantiate() as Node3D
	builder.position = Vector3(-4.0, 0.0, 0.0)
	add_child(builder)
	var guide := NPC_DUNGEON.instantiate() as Node3D
	guide.position = Vector3(4.0, 0.0, -2.0)
	add_child(guide)
	_house = _make_house()
	_set_house_visible(GameManager.village_upgraded)
	GameManager.village_changed.connect(_on_village_changed)
	print("VILLAGE_READY")


func _on_village_changed(upgraded: bool) -> void:
	_set_house_visible(upgraded)


func _set_house_visible(upgraded: bool) -> void:
	if _house == null:
		return
	_house.visible = upgraded
	_house.process_mode = Node.PROCESS_MODE_INHERIT if upgraded else Node.PROCESS_MODE_DISABLED
	for child in _house.get_children():
		if child is StaticBody3D:
			(child as StaticBody3D).collision_layer = 1 if upgraded else 0


func _make_house() -> Node3D:
	var house := Node3D.new()
	house.name = "House"
	house.position = Vector3(-4.0, 0.0, -4.0)
	add_child(house)
	var body := _child_box(house, "Body", Vector3(0.0, 1.0, 0.0), Vector3(3.0, 2.0, 3.0), Color(0.55, 0.38, 0.24))
	_child_box(house, "Roof", Vector3(0.0, 2.3, 0.0), Vector3(3.4, 0.5, 3.4), Color(0.45, 0.16, 0.14))
	var collider := StaticBody3D.new()
	collider.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.0, 2.0, 3.0)
	shape.shape = box
	shape.position = Vector3(0.0, 1.0, 0.0)
	collider.add_child(shape)
	house.add_child(collider)
	body.name = "Body"
	return house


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
