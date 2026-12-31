extends CharacterBody3D

const TURN_SPEED := 12.0
const ATTACK_TIME := 0.18
const ATTACK_COOLDOWN := 0.35
const INTERACT_RANGE := 2.4
const SKILL_COOLDOWN := 1.4
const BLOCK_TIME := 1.3
const DASH_TIME := 0.16
const DASH_SPEED := 16.0
const POWER_DAMAGE_BONUS := 2

const PROJECTILE_SCENE := preload("res://entities/player/projectile.tscn")
const DEBUG_SHAPES := preload("res://systems/debug_shapes.gd")

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _hitbox: Area3D = $Hitbox
@onready var _hitbox_shape: CollisionShape3D = $Hitbox/CollisionShape3D

var _attack_left: float = 0.0
var _cooldown_left: float = 0.0
var _skill_left: float = 0.0
var _block_left: float = 0.0
var _dash_left: float = 0.0
var _flash_left: float = 0.0
var _attack_damage: int = 1
var _camera_rig: Node3D
var _dash_dir: Vector3 = Vector3.FORWARD
var _last_input_world: Vector3 = Vector3.ZERO
var _debug_root: Node3D
var _input_arrow: Node3D
var _camera_arrow: Node3D
var _debug_hitbox: MeshInstance3D
const LOCK_BREAK_DISTANCE := 15.0
const LOCK_OCCLUDE_TIME := 1.0
const LOCK_RETARGET_DISTANCE := 15.0

var _hard_lock := false
var _lock_target: Node3D
var _lock_marker: MeshInstance3D
var _lock_occluded_for: float = 0.0


func _ready() -> void:
	add_to_group("player")
	_hitbox.monitoring = false
	_hitbox_shape.disabled = true
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.class_changed.connect(_on_class_changed)
	_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_own_mesh_material()
	_tint_by_class()
	_setup_debug_markers()
	_setup_lock_marker()
	GameManager.lock_assist_changed.connect(_on_lock_assist_changed)


func _physics_process(delta: float) -> void:
	if GameManager.is_dead or GameManager.ui_busy:
		velocity = Vector3.ZERO
		return
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_skill_left = maxf(_skill_left - delta, 0.0)
	GameManager.set_skill_cooldown(_skill_left)
	_update_attack(delta)
	_update_block(delta)
	_update_flash(delta)
	_update_lock_state()

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _camera_relative_direction(input_dir)
	_last_input_world = direction
	_apply_move(delta, direction)
	_update_prompt()

	if Input.is_action_just_pressed("lock_on"):
		_toggle_hard_lock()
	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("interact"):
		_try_interact()
	if Input.is_action_just_pressed("skill"):
		_try_skill()


func _camera_relative_direction(input_dir: Vector2) -> Vector3:
	if input_dir.length() < 0.001:
		return Vector3.ZERO
	var forward := Vector3.FORWARD
	var right := Vector3.RIGHT
	if _camera_rig and _camera_rig.has_method("get_flat_forward") and _camera_rig.has_method("get_flat_right"):
		forward = _camera_rig.get_flat_forward()
		right = _camera_rig.get_flat_right()
	elif _camera_rig and _camera_rig.has_method("get_flat_basis"):
		var basis_yaw: Basis = _camera_rig.get_flat_basis()
		forward = -(basis_yaw.z)
		right = basis_yaw.x
		forward.y = 0.0
		right.y = 0.0
		forward = forward.normalized()
		right = right.normalized()
	var direction := right * input_dir.x + forward * (-input_dir.y)
	if direction.length() < 0.001:
		return Vector3.ZERO
	return direction.normalized()


func _apply_move(delta: float, direction: Vector3) -> void:
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
	else:
		velocity.x = direction.x * GameManager.player_speed
		velocity.z = direction.z * GameManager.player_speed
		var face_dir := direction
		if _hard_lock and _lock_target_valid():
			face_dir = _direction_to_lock()
		if face_dir.length() > 0.1:
			var target_yaw := atan2(-face_dir.x, -face_dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	velocity.y = 0.0
	move_and_slide()


func _try_attack() -> void:
	if _cooldown_left > 0.0 or _attack_left > 0.0:
		return
	_face_attack_direction()
	_start_attack(GameManager.player_damage, ATTACK_TIME)


func _start_attack(damage: int, duration: float) -> void:
	_attack_damage = damage
	_attack_left = duration
	_cooldown_left = ATTACK_COOLDOWN
	_hitbox.monitoring = true
	_hitbox_shape.disabled = false
	_mesh.scale = Vector3(1.15, 0.9, 1.15)


func _face_attack_direction() -> void:
	var direction := Vector3.ZERO
	if GameManager.lock_assist_enabled:
		var soft_target := _lock_target if _hard_lock and _lock_target_valid() else _find_soft_lock_target()
		if soft_target != null:
			direction = soft_target.global_position - global_position
			direction.y = 0.0
	if direction.length() < 0.1:
		var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		direction = _camera_relative_direction(input_dir)
	if direction.length() < 0.1:
		direction = _camera_flat_forward()
	if direction.length() < 0.1:
		return
	rotation.y = atan2(-direction.x, -direction.z)
	reset_physics_interpolation()


func get_hard_lock_target() -> Node3D:
	if _hard_lock and _lock_target_valid():
		return _lock_target
	return null


func _toggle_hard_lock() -> void:
	if not GameManager.lock_assist_enabled:
		return
	if _hard_lock:
		_clear_lock()
		return
	var next := _find_soft_lock_target()
	if next == null:
		return
	_hard_lock = true
	_lock_target = next
	_lock_occluded_for = 0.0


func _update_lock_state() -> void:
	if not GameManager.lock_assist_enabled:
		_clear_lock()
		return
	if not _hard_lock:
		return
	if not _lock_target_alive():
		_retarget_after_death()
		return
	if global_position.distance_to(_lock_target.global_position) > LOCK_BREAK_DISTANCE:
		_clear_lock()
		return
	if _has_lock_line_of_sight(_lock_target):
		_lock_occluded_for = 0.0
	else:
		_lock_occluded_for += get_physics_process_delta_time()
		if _lock_occluded_for > LOCK_OCCLUDE_TIME:
			_clear_lock()


func cycle_lock_target(step: int) -> void:
	if not _hard_lock:
		return
	_cycle_lock(step)


func _cycle_lock(step: int) -> void:
	var enemies := _lock_candidates()
	if enemies.is_empty():
		_clear_lock()
		return
	var index := enemies.find(_lock_target)
	if index < 0:
		index = 0
	else:
		index = posmod(index + step, enemies.size())
	_lock_target = enemies[index]
	_lock_occluded_for = 0.0


func _retarget_after_death() -> void:
	var next := _find_nearest_lock_target(LOCK_RETARGET_DISTANCE)
	if next == null:
		_clear_lock()
		return
	_hard_lock = true
	_lock_target = next
	_lock_occluded_for = 0.0


func _find_nearest_lock_target(max_distance: float) -> Node3D:
	var best: Node3D = null
	var best_distance := max_distance
	for enemy in _lock_candidates():
		var distance := global_position.distance_to(enemy.global_position)
		if distance <= best_distance:
			best_distance = distance
			best = enemy
	return best


func _find_soft_lock_target() -> Node3D:
	var best: Node3D = null
	var best_score := -INF
	var camera_forward := _camera_flat_forward()
	for enemy in _lock_candidates():
		var to_enemy := enemy.global_position - global_position
		to_enemy.y = 0.0
		var distance := to_enemy.length()
		if distance < 0.05 or distance > 8.0:
			continue
		var align := camera_forward.dot(to_enemy / distance)
		if align < -0.15:
			continue
		var score := align * 2.0 - distance * 0.12
		if score > best_score:
			best_score = score
			best = enemy
	return best


func _lock_candidates() -> Array[Node3D]:
	var result: Array[Node3D] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node3D and is_instance_valid(node):
			result.append(node as Node3D)
	result.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var angle_a := atan2(a.global_position.x - global_position.x, a.global_position.z - global_position.z)
		var angle_b := atan2(b.global_position.x - global_position.x, b.global_position.z - global_position.z)
		return angle_a < angle_b
	)
	return result


func _lock_target_alive() -> bool:
	return _lock_target != null and is_instance_valid(_lock_target) and _lock_target.is_inside_tree()


func _lock_target_valid() -> bool:
	if not _lock_target_alive():
		return false
	return global_position.distance_to(_lock_target.global_position) <= LOCK_BREAK_DISTANCE


func _has_lock_line_of_sight(target: Node3D) -> bool:
	var world := get_world_3d()
	if world == null:
		return true
	var from := global_position + Vector3(0.0, 1.2, 0.0)
	var to := target.global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1
	query.exclude = [get_rid()]
	var hit := world.direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _direction_to_lock() -> Vector3:
	if not _lock_target_valid():
		return Vector3.ZERO
	var direction := _lock_target.global_position - global_position
	direction.y = 0.0
	if direction.length() < 0.05:
		return Vector3.ZERO
	return direction.normalized()


func _clear_lock() -> void:
	_hard_lock = false
	_lock_target = null
	_lock_occluded_for = 0.0
	if _lock_marker:
		_lock_marker.visible = false


func _on_lock_assist_changed(enabled: bool) -> void:
	if not enabled:
		_clear_lock()


func _setup_lock_marker() -> void:
	_lock_marker = MeshInstance3D.new()
	_lock_marker.name = "LockMarker"
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	_lock_marker.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.2)
	_lock_marker.material_override = mat
	_lock_marker.top_level = true
	_lock_marker.visible = false
	add_child(_lock_marker)


func _update_lock_marker() -> void:
	if _lock_marker == null:
		return
	if not _hard_lock or not _lock_target_valid():
		_lock_marker.visible = false
		return
	_lock_marker.visible = true
	_lock_marker.global_position = _lock_target.global_position + Vector3(0.0, 2.05, 0.0)


func _camera_flat_forward() -> Vector3:
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	if _camera_rig and _camera_rig.has_method("get_flat_forward"):
		return _camera_rig.get_flat_forward()
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		return Vector3.FORWARD
	return forward.normalized()


func _update_attack(delta: float) -> void:
	if _attack_left <= 0.0:
		return
	_attack_left -= delta
	if _attack_left <= 0.0:
		_hitbox.monitoring = false
		_hitbox_shape.disabled = true
		_mesh.scale = Vector3.ONE


func _on_hitbox_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if owner_node and owner_node.has_method("receive_hit"):
		owner_node.receive_hit(_attack_damage)


func _try_interact() -> void:
	var nearest := _nearest_interactable()
	if nearest and nearest.has_method("interact"):
		nearest.interact(self)


func _try_skill() -> void:
	if _skill_left > 0.0 or not GameManager.has_class():
		return
	match GameManager.class_id:
		"shield":
			_use_block()
		"warrior":
			_use_power_strike()
		"rogue":
			_use_dash()
		"archer":
			_use_shot()
	_skill_left = SKILL_COOLDOWN
	GameManager.set_skill_cooldown(_skill_left)


func _use_block() -> void:
	_block_left = BLOCK_TIME
	GameManager.set_blocking(true)
	_mesh.scale = Vector3(1.25, 1.05, 1.25)


func _update_block(delta: float) -> void:
	if _block_left <= 0.0:
		return
	_block_left -= delta
	if _block_left <= 0.0:
		GameManager.set_blocking(false)
		_mesh.scale = Vector3.ONE


func _use_power_strike() -> void:
	_face_attack_direction()
	_start_attack(GameManager.player_damage + POWER_DAMAGE_BONUS, ATTACK_TIME + 0.08)


func _use_dash() -> void:
	_dash_dir = -global_transform.basis.z
	_dash_dir.y = 0.0
	_dash_dir = _dash_dir.normalized()
	_dash_left = DASH_TIME


func _use_shot() -> void:
	_face_attack_direction()
	var shot := PROJECTILE_SCENE.instantiate() as Area3D
	get_parent().add_child(shot)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	shot.global_position = global_position + Vector3(0.0, 0.8, 0.0) + forward * 0.8
	if shot.has_method("setup"):
		shot.setup(forward, GameManager.player_damage)


func _nearest_interactable() -> Node:
	var best: Node = null
	var best_dist := INTERACT_RANGE
	for node in get_tree().get_nodes_in_group("interactable"):
		if not (node is Node3D):
			continue
		var dist := global_position.distance_to((node as Node3D).global_position)
		if dist <= best_dist:
			best = node
			best_dist = dist
	return best


func _update_prompt() -> void:
	var nearest := _nearest_interactable()
	if nearest and nearest.has_method("prompt_text"):
		GameManager.set_prompt(str(nearest.prompt_text()))
	elif GameManager.notice_text != "":
		GameManager.set_prompt(GameManager.notice_text)
	else:
		GameManager.set_prompt("")


func receive_hit(amount: int) -> void:
	if _dash_left > 0.0:
		return
	GameManager.damage_player(amount)
	_flash_left = 0.15


func _on_health_changed(_current: int, _maximum: int) -> void:
	_flash_left = 0.15


func _on_class_changed(_class_id: String) -> void:
	_tint_by_class()


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	if _flash_left > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.3, 0.3)
	else:
		mat.emission_enabled = false


func _process(_delta: float) -> void:
	_update_debug_markers()
	_update_lock_marker()


func _setup_debug_markers() -> void:
	if not OS.is_debug_build():
		return
	var nose := MeshInstance3D.new()
	nose.name = "DebugNose"
	var nose_mesh := SphereMesh.new()
	nose_mesh.radius = 0.16
	nose_mesh.height = 0.32
	nose.mesh = nose_mesh
	nose.material_override = _debug_material(Color(1.0, 0.92, 0.35))
	nose.position = Vector3(0.0, 1.38, -0.48)
	add_child(nose)

	_debug_root = Node3D.new()
	_debug_root.name = "DebugDirs"
	_debug_root.top_level = true
	_debug_root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_debug_root)
	_input_arrow = _make_arrow("InputArrow", Color(0.2, 0.95, 0.35))
	_camera_arrow = _make_arrow("CameraArrow", Color(0.25, 0.7, 1.0))
	_debug_root.add_child(_input_arrow)
	_debug_root.add_child(_camera_arrow)
	_debug_hitbox = DEBUG_SHAPES.attach_collision_debug(_hitbox_shape, Color(1.0, 0.45, 0.08, 0.34), "DebugHitShape")
	GameManager.debug_dirs_changed.connect(_on_debug_dirs_changed)
	_on_debug_dirs_changed(GameManager.debug_dirs_visible)


func _make_arrow(arrow_name: String, color: Color) -> Node3D:
	var arrow := Node3D.new()
	arrow.name = arrow_name
	var shaft := MeshInstance3D.new()
	shaft.name = "Shaft"
	var shaft_mesh := BoxMesh.new()
	shaft_mesh.size = Vector3(0.12, 0.12, 1.35)
	shaft.mesh = shaft_mesh
	shaft.material_override = _debug_material(color)
	shaft.position = Vector3(0.0, 0.0, -0.85)
	arrow.add_child(shaft)
	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := BoxMesh.new()
	head_mesh.size = Vector3(0.26, 0.26, 0.26)
	head.mesh = head_mesh
	head.material_override = _debug_material(color)
	head.position = Vector3(0.0, 0.0, -1.62)
	arrow.add_child(head)
	return arrow


func _debug_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.disable_receive_shadows = true
	return mat


func _on_debug_dirs_changed(enabled: bool) -> void:
	var nose := get_node_or_null("DebugNose") as Node3D
	if nose:
		nose.visible = enabled
	if _debug_root:
		_debug_root.visible = enabled
	if _debug_hitbox:
		_debug_hitbox.visible = enabled


func _update_debug_markers() -> void:
	if _debug_hitbox and _debug_hitbox.visible:
		DEBUG_SHAPES.set_alpha(_debug_hitbox, 0.62 if _attack_left > 0.0 else 0.34)
	if _debug_root == null or not _debug_root.visible:
		return
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_debug_root.global_position = get_global_transform_interpolated().origin
	_debug_root.global_rotation = Vector3.ZERO
	_place_arrow(_input_arrow, _last_input_world, 0.08)
	var camera_forward := Vector3.ZERO
	if _camera_rig and _camera_rig.has_method("get_flat_forward"):
		camera_forward = _camera_rig.get_flat_forward()
	_place_arrow(_camera_arrow, camera_forward, 1.55)


func _place_arrow(arrow: Node3D, direction: Vector3, height: float) -> void:
	if arrow == null:
		return
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.05:
		arrow.visible = false
		return
	arrow.visible = true
	flat = flat.normalized()
	arrow.position = Vector3(0.0, height, 0.0)
	arrow.look_at(arrow.global_position + flat, Vector3.UP)


func _own_mesh_material() -> void:
	var source := _mesh.get_active_material(0)
	if source == null:
		return
	var unique := source.duplicate() as StandardMaterial3D
	if unique == null:
		return
	unique.emission_enabled = false
	_mesh.material_override = unique


func _tint_by_class() -> void:
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	match GameManager.class_id:
		"shield":
			mat.albedo_color = Color(0.55, 0.58, 0.7)
		"warrior":
			mat.albedo_color = Color(0.75, 0.22, 0.2)
		"rogue":
			mat.albedo_color = Color(0.35, 0.7, 0.4)
		"archer":
			mat.albedo_color = Color(0.75, 0.55, 0.2)
		_:
			mat.albedo_color = Color(0.75, 0.22, 0.2)
