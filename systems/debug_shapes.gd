extends RefCounted


static func make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	mat.no_depth_test = true
	return mat


static func attach_collision_debug(shape_node: CollisionShape3D, color: Color, node_name: String) -> MeshInstance3D:
	if shape_node == null or shape_node.shape == null:
		return null
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.mesh = _mesh_for_shape(shape_node.shape)
	mesh_instance.material_override = make_material(color)
	mesh_instance.transform = shape_node.transform
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape_node.get_parent().add_child(mesh_instance)
	return mesh_instance


static func set_alpha(mesh_instance: MeshInstance3D, alpha: float) -> void:
	if mesh_instance == null:
		return
	var mat := mesh_instance.material_override as StandardMaterial3D
	if mat == null:
		return
	var color := mat.albedo_color
	color.a = alpha
	mat.albedo_color = color


static func _mesh_for_shape(shape: Shape3D) -> Mesh:
	if shape is BoxShape3D:
		var box := BoxMesh.new()
		box.size = (shape as BoxShape3D).size
		return box
	if shape is SphereShape3D:
		var sphere := SphereMesh.new()
		var radius := (shape as SphereShape3D).radius
		sphere.radius = radius
		sphere.height = radius * 2.0
		return sphere
	if shape is CapsuleShape3D:
		var capsule := CapsuleMesh.new()
		var capsule_shape := shape as CapsuleShape3D
		capsule.radius = capsule_shape.radius
		capsule.height = capsule_shape.height
		return capsule
	return BoxMesh.new()
