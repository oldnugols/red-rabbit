extends CharacterBody3D

const TURN_SPEED := 12.0
const ATTACK_WINDUP := 0.10
const ATTACK_ACTIVE := 0.10
const ATTACK_RECOVERY := 0.16
const ATTACK_MOVE_SCALE := 0.38
const POWER_ACTIVE_BONUS := 0.04
const INTERACT_RANGE := 2.4
const BLOCK_TIME := 1.3
const DASH_TIME := 0.16
const DASH_SPEED := 16.0
const ROLL_TIME := 0.28
const ROLL_SPEED := 11.5
const ROLL_COOLDOWN := 0.9
const HURT_INVULN := 0.7
const HURT_BLINK := 0.08
const LOCK_BREAK_DISTANCE := 15.0
const LOCK_OCCLUDE_TIME := 1.0
const LOCK_RETARGET_DISTANCE := 15.0

const PROJECTILE_SCENE := preload("res://entities/player/projectile.tscn")
const DEBUG_SHAPES := preload("res://systems/debug_shapes.gd")
const PHASE_SHADER := preload("res://entities/player/phase_afterimage.gdshader")

@export var phase_interval: float = 0.04
@export var phase_life: float = 0.3
@export var phase_color: Color = Color(0.42, 0.36, 0.95)
@export var phase_alpha: float = 0.42
@export var phase_rim_color: Color = Color(0.78, 0.86, 1.0)
@export var phase_body_alpha: float = 0.55

enum AttackPhase { NONE, WINDUP, ACTIVE, RECOVERY }

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _hitbox: Area3D = $Hitbox
@onready var _hitbox_shape: CollisionShape3D = $Hitbox/CollisionShape3D

var _attack_phase: AttackPhase = AttackPhase.NONE
var _phase_left: float = 0.0
var _attack_queued: bool = false
var _attack_heavy: bool = false
var _skill_left: float = 0.0
var _block_left: float = 0.0
var _dash_left: float = 0.0
var _roll_left: float = 0.0
var _roll_cooldown_left: float = 0.0
var _roll_dir: Vector3 = Vector3.FORWARD
var _trail_left: float = 0.0
var _invuln_left: float = 0.0
var _blink_left: float = 0.0
var _flash_left: float = 0.0
var _attack_damage: int = 10
var _camera_rig: Node3D
var _dash_dir: Vector3 = Vector3.FORWARD
var _last_input_world: Vector3 = Vector3.ZERO
var _mesh_rest_position: Vector3 = Vector3.ZERO
var _pose_tween: Tween
var _debug_root: Node3D
var _input_arrow: Node3D
var _camera_arrow: Node3D
var _debug_hitbox: MeshInstance3D

var _stone_hold_blocked: bool = false
var _hard_lock := false
var _lock_target: Node3D
var _lock_marker: MeshInstance3D
var _lock_occluded_for: float = 0.0
var _conceal_label: Label3D
var _phase_ghost_left: float = 0.0
var _phase_active: bool = false
var _phase_audio: AudioStreamPlayer
var _phase_shell: MeshInstance3D
var _shift_held_for: float = 0.0
var _shift_was_held: bool = false
var _torch: OmniLight3D


func _ready() -> void:
	add_to_group("player")
	scale = Vector3.ONE
	_mesh_rest_position = _mesh.position
	_hitbox.monitoring = false
	_hitbox_shape.disabled = true
	var hit_shape := _hitbox_shape.shape as BoxShape3D
	if hit_shape:
		_hitbox_shape.shape = hit_shape.duplicate()
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.class_changed.connect(_on_class_changed)
	_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_own_mesh_material()
	_tint_by_class()
	_apply_weapon_range()
	_setup_debug_markers()
	_setup_lock_marker()
	_setup_conceal_label()
	GameManager.lock_assist_changed.connect(_on_lock_assist_changed)
	GameManager.return_stone_interrupted.connect(_on_return_stone_interrupted)
	GameManager.conceal_changed.connect(_on_conceal_changed)
	GameManager.debug_torch_changed.connect(_on_debug_torch_changed)
	_setup_torch()
	_on_debug_torch_changed(GameManager.debug_torch)


func _physics_process(delta: float) -> void:
	if GameManager.is_dead or GameManager.ui_busy:
		velocity = Vector3.ZERO
		_cancel_return_stone_hold()
		return
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_skill_left = maxf(_skill_left - delta, 0.0)
	_roll_cooldown_left = maxf(_roll_cooldown_left - delta, 0.0)
	GameManager.set_skill_cooldown(_skill_left)
	GameManager.set_roll_cooldown(_roll_cooldown_left)
	_update_attack(delta)
	_update_block(delta)
	_update_roll(delta)
	_update_invuln(delta)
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
	_update_shift(delta, direction)
	if Input.is_action_just_pressed("interact"):
		_try_interact()
	if Input.is_action_just_pressed("skill"):
		_try_skill()
	_update_return_stone(delta)
	_emit_move_noise(direction)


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
	if _roll_left > 0.0:
		velocity.x = _roll_dir.x * ROLL_SPEED
		velocity.z = _roll_dir.z * ROLL_SPEED
	elif _dash_left > 0.0:
		_dash_left -= delta
		var dash_speed := GameManager.class_float("dash_speed", DASH_SPEED)
		velocity.x = _dash_dir.x * dash_speed
		velocity.z = _dash_dir.z * dash_speed
		_update_phase_dash(delta)
		if _dash_left <= 0.0:
			_end_phase_dash()
	else:
		var speed := _gait_speed()
		if _attack_phase == AttackPhase.WINDUP or _attack_phase == AttackPhase.RECOVERY:
			speed *= ATTACK_MOVE_SCALE
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		var face_dir := direction
		if _hard_lock and _lock_target_valid():
			face_dir = _direction_to_lock()
		if face_dir.length() > 0.1:
			var target_yaw := atan2(-face_dir.x, -face_dir.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	velocity.y = 0.0
	move_and_slide()


func _try_attack() -> void:
	if _roll_left > 0.0:
		return
	if _attack_phase != AttackPhase.NONE:
		if _attack_phase == AttackPhase.RECOVERY or _attack_phase == AttackPhase.WINDUP or _attack_phase == AttackPhase.ACTIVE:
			_attack_queued = true
		return
	GameManager.end_conceal()
	GameManager.emit_noise(global_position, GameManager.noise_combat)
	_begin_attack(GameManager.player_damage, false)


func _begin_attack(damage: int, heavy: bool) -> void:
	_face_attack_direction()
	_attack_damage = damage
	_attack_heavy = heavy
	_attack_queued = false
	_attack_phase = AttackPhase.WINDUP
	_phase_left = GameManager.class_float("windup", ATTACK_WINDUP)
	_set_hitbox_active(false)
	_tween_pose(Vector3(1.12, 0.78, 1.05), 0.32, _mesh_rest_position + Vector3(0.0, 0.0, 0.12), 0.05)


func _update_attack(delta: float) -> void:
	if _attack_phase == AttackPhase.NONE:
		return
	_phase_left -= delta
	if _phase_left > 0.0:
		return
	match _attack_phase:
		AttackPhase.WINDUP:
			_attack_phase = AttackPhase.ACTIVE
			_phase_left = GameManager.class_float("active", ATTACK_ACTIVE) + (POWER_ACTIVE_BONUS if _attack_heavy else 0.0)
			if GameManager.attack_kind() == "crossbow" and not _attack_heavy:
				_fire_bolt()
				_set_hitbox_active(false)
			else:
				_set_hitbox_active(true)
			_tween_pose(Vector3(0.88, 1.08, 1.28), -0.24, _mesh_rest_position + Vector3(0.0, 0.0, -0.16), 0.06)
		AttackPhase.ACTIVE:
			_attack_phase = AttackPhase.RECOVERY
			_phase_left = GameManager.class_float("recovery", ATTACK_RECOVERY)
			_set_hitbox_active(false)
			_tween_pose(Vector3.ONE, 0.0, _mesh_rest_position, ATTACK_RECOVERY)
		AttackPhase.RECOVERY:
			_attack_phase = AttackPhase.NONE
			_restore_pose()
			if _attack_queued and _roll_left <= 0.0:
				_begin_attack(GameManager.player_damage, false)
		_:
			_attack_phase = AttackPhase.NONE


func _set_hitbox_active(active: bool) -> void:
	_hitbox.monitoring = active
	_hitbox_shape.disabled = not active


func get_attack_phase() -> String:
	match _attack_phase:
		AttackPhase.WINDUP:
			return "windup"
		AttackPhase.ACTIVE:
			return "active"
		AttackPhase.RECOVERY:
			return "recovery"
		_:
			return "none"


func is_hitbox_active() -> bool:
	return _attack_phase == AttackPhase.ACTIVE and _hitbox.monitoring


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


func _on_hitbox_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if owner_node and owner_node.has_method("receive_hit"):
		owner_node.receive_hit(_attack_damage)
		if owner_node.is_in_group("enemies"):
			GameManager.request_hit_feedback(_attack_heavy or _attack_damage >= 20)


func _try_interact() -> void:
	var nearest := _nearest_interactable()
	if nearest and nearest.has_method("interact"):
		nearest.interact(self)


func _try_skill() -> void:
	if _skill_left > 0.0 or not GameManager.has_class() or _roll_left > 0.0:
		return
	match GameManager.class_id:
		"shield":
			_use_block()
		"warrior":
			_use_power_strike()
		"rogue":
			_use_dash()
		"archer":
			_use_conceal()
	_skill_left = GameManager.SKILL_COOLDOWN
	GameManager.set_skill_cooldown(_skill_left)


func _update_shift(delta: float, direction: Vector3) -> void:
	var held := Input.is_action_pressed("roll")
	if held:
		_shift_held_for += delta
		_shift_was_held = true
		return
	if _shift_was_held and _shift_held_for <= GameManager.shift_tap_time:
		_try_roll(direction)
	_shift_held_for = 0.0
	_shift_was_held = false


func _gait_speed() -> float:
	var walk := GameManager.player_speed
	if Input.is_action_pressed("sneak"):
		return walk * GameManager.sneak_mult
	if Input.is_action_pressed("roll") and _shift_held_for > GameManager.shift_tap_time:
		return walk * GameManager.run_mult
	return walk


func _emit_move_noise(direction: Vector3) -> void:
	if _roll_left > 0.0:
		GameManager.set_player_gait("roll", GameManager.noise_roll)
		GameManager.emit_noise(global_position, GameManager.noise_roll)
		return
	if direction.length() < 0.1:
		GameManager.set_player_gait("idle", 0.0)
		return
	if Input.is_action_pressed("sneak"):
		GameManager.set_player_gait("sneak", GameManager.noise_sneak)
		GameManager.emit_noise(global_position, GameManager.noise_sneak)
		return
	if Input.is_action_pressed("roll") and _shift_held_for > GameManager.shift_tap_time:
		GameManager.set_player_gait("run", GameManager.noise_run)
		GameManager.emit_noise(global_position, GameManager.noise_run)
		return
	GameManager.set_player_gait("walk", GameManager.noise_walk)
	GameManager.emit_noise(global_position, GameManager.noise_walk)


func _setup_torch() -> void:
	_torch = OmniLight3D.new()
	_torch.name = "DebugTorch"
	_torch.light_color = Color(1.0, 0.78, 0.42)
	_torch.light_energy = GameManager.torch_energy
	_torch.omni_range = GameManager.torch_range
	_torch.shadow_enabled = true
	_torch.position = Vector3(0.28, 1.35, 0.1)
	_torch.add_to_group("perception_light")
	_torch.visible = false
	add_child(_torch)


func _on_debug_torch_changed(enabled: bool) -> void:
	if _torch:
		_torch.visible = enabled
		_torch.light_energy = GameManager.torch_energy
		_torch.omni_range = GameManager.torch_range


func _try_roll(direction: Vector3) -> void:
	if _roll_left > 0.0 or _roll_cooldown_left > 0.0:
		return
	_cancel_attack()
	GameManager.emit_noise(global_position, GameManager.noise_roll)
	_roll_dir = direction
	if _roll_dir.length() < 0.1:
		_roll_dir = -global_transform.basis.z
		_roll_dir.y = 0.0
		_roll_dir = _roll_dir.normalized()
	_roll_left = ROLL_TIME
	_roll_cooldown_left = ROLL_COOLDOWN
	_invuln_left = maxf(_invuln_left, ROLL_TIME)
	GameManager.set_roll_cooldown(_roll_cooldown_left)
	_tween_pose(Vector3(1.28, 0.52, 1.28), 0.0, _mesh_rest_position, 0.06)
	_spawn_roll_trail()


func _update_roll(delta: float) -> void:
	if _roll_left <= 0.0:
		return
	_roll_left -= delta
	_trail_left -= delta
	if _trail_left <= 0.0:
		_spawn_roll_trail()
		_trail_left = 0.05
	if _roll_left <= 0.0:
		_roll_left = 0.0
		_restore_pose()


func _spawn_roll_trail() -> void:
	var ghost := MeshInstance3D.new()
	ghost.name = "RollTrail"
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.32
	mesh.height = 1.2
	ghost.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.95, 0.45, 0.35, 0.35)
	ghost.material_override = mat
	var host := get_parent()
	if host == null:
		return
	host.add_child(ghost)
	ghost.global_transform = Transform3D(Basis.IDENTITY, _mesh.global_position)
	ghost.scale = Vector3(1.15, 0.7, 1.15)
	var tween := ghost.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.22)
	tween.tween_callback(ghost.queue_free)


func _cancel_attack() -> void:
	_attack_phase = AttackPhase.NONE
	_phase_left = 0.0
	_attack_queued = false
	_set_hitbox_active(false)


func _use_block() -> void:
	_block_left = GameManager.class_float("block_time", BLOCK_TIME)
	GameManager.set_blocking(true)
	_tween_pose(Vector3(1.25, 1.05, 1.25), 0.0, _mesh_rest_position, 0.08)


func _update_block(delta: float) -> void:
	if _block_left <= 0.0:
		return
	_block_left -= delta
	if _block_left <= 0.0:
		GameManager.set_blocking(false)
		if _attack_phase == AttackPhase.NONE and _roll_left <= 0.0:
			_restore_pose()


func _use_power_strike() -> void:
	if _attack_phase != AttackPhase.NONE:
		return
	_begin_attack(GameManager.skill_damage(), true)


func _use_dash() -> void:
	_dash_dir = -global_transform.basis.z
	_dash_dir.y = 0.0
	_dash_dir = _dash_dir.normalized()
	_dash_left = GameManager.class_float("dash_time", DASH_TIME)
	_begin_phase_dash()


func _begin_phase_dash() -> void:
	_phase_active = true
	_phase_ghost_left = 0.0
	_set_phase_body(true)
	_spawn_phase_ghost()
	_phase_flash()
	_play_phase_sound()


func _end_phase_dash() -> void:
	if not _phase_active:
		return
	_phase_active = false
	_spawn_phase_ghost()
	_set_phase_body(false)
	_phase_flash()
	_play_phase_sound()


func _update_phase_dash(delta: float) -> void:
	if not _phase_active:
		return
	_phase_ghost_left -= delta
	if _phase_ghost_left > 0.0:
		return
	_spawn_phase_ghost()
	_phase_ghost_left = _phase_value("phase_interval", phase_interval)


func _phase_value(key: String, fallback: float) -> float:
	return GameManager.class_float(key, fallback)


func _spawn_phase_ghost() -> void:
	var host := get_parent()
	if host == null or _mesh.mesh == null:
		return
	var ghost := MeshInstance3D.new()
	ghost.name = "PhaseGhost"
	ghost.mesh = _mesh.mesh
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = PHASE_SHADER
	var tint := GameManager.class_color("phase_color", phase_color)
	tint.a = _phase_value("phase_alpha", phase_alpha)
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("rim_color", GameManager.class_color("phase_rim_color", phase_rim_color))
	mat.set_shader_parameter("fade", 1.0)
	ghost.material_override = mat
	host.add_child(ghost)
	ghost.global_transform = _mesh.global_transform
	var life := _phase_value("phase_life", phase_life)
	var tween := ghost.create_tween()
	tween.tween_method(func(value: float) -> void:
		if is_instance_valid(ghost):
			mat.set_shader_parameter("fade", value)
	, 1.0, 0.0, life)
	tween.tween_callback(ghost.queue_free)


func _set_phase_body(active: bool) -> void:
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	if active:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color.a = _phase_value("phase_body_alpha", phase_body_alpha)
		_ensure_phase_shell()
		if _phase_shell:
			_phase_shell.visible = true
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.albedo_color.a = 1.0
		if _phase_shell:
			_phase_shell.visible = false


func _ensure_phase_shell() -> void:
	if _phase_shell != null:
		return
	_phase_shell = MeshInstance3D.new()
	_phase_shell.name = "PhaseShell"
	_phase_shell.mesh = _mesh.mesh
	_phase_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = PHASE_SHADER
	var tint := GameManager.class_color("phase_color", phase_color)
	tint.a = 0.22
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("rim_color", GameManager.class_color("phase_rim_color", phase_rim_color))
	mat.set_shader_parameter("fade", 0.7)
	_phase_shell.material_override = mat
	_phase_shell.scale = Vector3(1.08, 1.04, 1.08)
	_mesh.add_child(_phase_shell)
	_phase_shell.visible = false


func _phase_flash() -> void:
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	if _camera_rig == null:
		return
	var camera := _camera_rig.get_node_or_null("PitchPivot/SpringArm3D/Camera3D") as Camera3D
	if camera == null:
		return
	var base_fov := 55.0
	camera.fov = base_fov
	var tween := create_tween()
	tween.tween_property(camera, "fov", base_fov + 6.0, 0.04)
	tween.tween_property(camera, "fov", base_fov, 0.1)


func _play_phase_sound() -> void:
	if _phase_audio == null:
		_phase_audio = AudioStreamPlayer.new()
		_phase_audio.name = "PhaseAudio"
		_phase_audio.volume_db = -16.0
		add_child(_phase_audio)
	_phase_audio.stream = _make_phase_stream()
	_phase_audio.play()


func _make_phase_stream() -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = 22050
	stream.stereo = false
	var frames := 1800
	var data := PackedByteArray()
	data.resize(frames * 2)
	for i in frames:
		var t := float(i) / 22050.0
		var env := 1.0 - float(i) / float(frames)
		var tone := sin(TAU * (420.0 - 180.0 * t) * t)
		var noise := randf_range(-1.0, 1.0) * 0.18
		var sample := int(clampf((tone * 0.35 + noise) * env, -1.0, 1.0) * 22000.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	stream.data = data
	return stream


func _use_conceal() -> void:
	GameManager.start_conceal(GameManager.class_float("conceal_time", 3.0))
	_apply_conceal_look(true)


func _fire_bolt() -> void:
	_face_attack_direction()
	var shot := PROJECTILE_SCENE.instantiate() as Area3D
	get_parent().add_child(shot)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	shot.global_position = global_position + Vector3(0.0, 0.8, 0.0) + forward * 0.8
	if shot.has_method("setup"):
		shot.setup(
			forward,
			GameManager.player_damage,
			GameManager.weapon_float("bolt_speed", 16.0),
			_bolt_life(),
			GameManager.weapon_bool("pierce_defense", true)
		)
	_push_point_blank()


func _push_point_blank() -> void:
	var reach := GameManager.weapon_float("point_blank_range", 1.8)
	var nearest: Node3D = null
	var best := reach
	for node in get_tree().get_nodes_in_group("enemies"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var enemy := node as Node3D
		var dist := global_position.distance_to(enemy.global_position)
		if dist <= best:
			best = dist
			nearest = enemy
	if nearest != null and nearest.has_method("push_from"):
		nearest.push_from(global_position)


func _setup_conceal_label() -> void:
	_conceal_label = Label3D.new()
	_conceal_label.name = "ConcealLabel"
	_conceal_label.text = "Сокрытие"
	_conceal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_conceal_label.font_size = 42
	_conceal_label.modulate = Color(0.92, 0.88, 0.7)
	_conceal_label.position = Vector3(0.0, 2.05, 0.0)
	_conceal_label.no_depth_test = true
	_conceal_label.visible = false
	add_child(_conceal_label)


func _apply_conceal_look(active: bool) -> void:
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	if active:
		_tint_by_class()
		mat.albedo_color = mat.albedo_color.lightened(0.35)
		mat.emission_enabled = true
		mat.emission = Color(0.75, 0.7, 0.55)
	else:
		_tint_by_class()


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
	else:
		GameManager.set_prompt("")


func _update_return_stone(delta: float) -> void:
	if not _in_dungeon() or not GameManager.has_return_stone:
		_cancel_return_stone_hold()
		return
	if not Input.is_action_pressed("return_stone"):
		_stone_hold_blocked = false
		_cancel_return_stone_hold()
		return
	if _stone_hold_blocked:
		return
	# Удержание считается по реальному времени, чтобы хитстоп не растягивал 2.5 с.
	var real_delta := delta / maxf(Engine.time_scale, 0.001)
	if GameManager.advance_return_stone_hold(real_delta):
		GameManager.return_from_dungeon()


func _cancel_return_stone_hold() -> void:
	GameManager.cancel_return_stone_hold()


func _on_return_stone_interrupted() -> void:
	_stone_hold_blocked = true


func _in_dungeon() -> bool:
	var scene := get_tree().current_scene
	if scene != null and scene.name == "Dungeon":
		return true
	var parent := get_parent()
	return parent != null and parent.name == "Dungeon"


func receive_hit(amount: int, killer_name: String = "") -> void:
	if _dash_left > 0.0 or _roll_left > 0.0 or _invuln_left > 0.0:
		return
	var before := GameManager.player_health
	GameManager.damage_player(float(amount), "enemy", killer_name)
	if GameManager.player_health < before:
		_invuln_left = HURT_INVULN
		_flash_left = 0.12
		_tween_pose(Vector3(1.08, 0.9, 0.92), 0.38, _mesh_rest_position + Vector3(0.0, 0.0, 0.18), 0.08)
		GameManager.request_hit_feedback(amount >= 20)


func _on_health_changed(_current: float, _maximum: float) -> void:
	pass


func _on_class_changed(_class_id: String) -> void:
	_tint_by_class()
	_apply_weapon_range()


func _bolt_life() -> float:
	var speed := GameManager.weapon_float("bolt_speed", 16.0)
	var reach := GameManager.weapon_range
	if speed <= 0.05:
		return 1.2
	return reach / speed


func _apply_weapon_range() -> void:
	var reach := 1.6
	if GameManager.attack_kind() != "crossbow":
		reach = maxf(GameManager.weapon_range, 0.8)
	var scale := reach / 1.6
	_hitbox.position.z = -0.9 * scale
	var shape := _hitbox_shape.shape as BoxShape3D
	if shape:
		shape.size = Vector3(1.1 * scale, 1.0, 1.1 * scale)


func _on_conceal_changed(active: bool) -> void:
	_apply_conceal_look(active)
	if _conceal_label:
		_conceal_label.visible = active


func _update_invuln(delta: float) -> void:
	if _invuln_left <= 0.0:
		_mesh.visible = true
		return
	_invuln_left -= delta
	_blink_left -= delta
	if _blink_left <= 0.0:
		_mesh.visible = not _mesh.visible
		_blink_left = HURT_BLINK
	if _invuln_left <= 0.0:
		_invuln_left = 0.0
		_mesh.visible = true
		if _attack_phase == AttackPhase.NONE and _roll_left <= 0.0:
			_restore_pose()


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	if _flash_left > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.35, 0.3)
	else:
		mat.emission_enabled = false


func _tween_pose(pose_scale: Vector3, rot_x: float, local_position: Vector3, duration: float) -> void:
	if _pose_tween and _pose_tween.is_valid():
		_pose_tween.kill()
	_pose_tween = create_tween()
	_pose_tween.set_parallel(true)
	_pose_tween.tween_property(_mesh, "scale", pose_scale, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(_mesh, "rotation:x", rot_x, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_pose_tween.tween_property(_mesh, "position", local_position, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _restore_pose() -> void:
	_tween_pose(Vector3.ONE, 0.0, _mesh_rest_position, 0.08)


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
		DEBUG_SHAPES.set_alpha(_debug_hitbox, 0.62 if is_hitbox_active() else 0.34)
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
	mat.emission_enabled = false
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
