extends Node3D

@export var target_path: NodePath
@export var follow_rate: float = 14.0
@export var min_distance: float = 2.6
@export var max_distance: float = 8.0
@export var mouse_sensitivity: float = 0.0032
@export var focus_height: float = 1.42

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _spring: SpringArm3D = $PitchPivot/SpringArm3D
@onready var _camera: Camera3D = $PitchPivot/SpringArm3D/Camera3D

var _yaw: float = 0.0
var _pitch: float = deg_to_rad(-12.0)
var _distance: float = 4.6
var _trauma: float = 0.0
var _shake_time: float = 0.0


func _ready() -> void:
	# Pause stops the tree, so the rig must keep running to release the cursor.
	process_mode = Node.PROCESS_MODE_ALWAYS
	# Rig follows in _process, so engine interpolation would smooth it twice and jitter.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("camera_rig")
	_camera.current = true
	_spring.spring_length = _distance
	_spring.collision_mask = 1
	_apply_rig()
	reset_physics_interpolation()
	_sync_mouse_mode()


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("zoom_in"):
		if _cycle_locked_target(-1):
			get_viewport().set_input_as_handled()
			return
		_distance = clampf(_distance - 0.45, min_distance, max_distance)
		_spring.spring_length = _distance
	elif event.is_action_pressed("zoom_out"):
		if _cycle_locked_target(1):
			get_viewport().set_input_as_handled()
			return
		_distance = clampf(_distance + 0.45, min_distance, max_distance)
		_spring.spring_length = _distance
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if _hard_lock_target() != null:
			return
		var motion := event as InputEventMouseMotion
		apply_mouse_look(motion.screen_relative)


func apply_mouse_look(relative: Vector2) -> void:
	var sensitivity := mouse_sensitivity * GameManager.mouse_sensitivity
	_yaw -= relative.x * sensitivity
	_pitch = clampf(_pitch - relative.y * sensitivity, deg_to_rad(-55.0), deg_to_rad(28.0))


func add_trauma(amount: float) -> void:
	_trauma = minf(_trauma + maxf(amount, 0.0), 1.0)


func _process(delta: float) -> void:
	_sync_mouse_mode()
	var real_delta := delta
	if Engine.time_scale > 0.001:
		real_delta = delta / Engine.time_scale
	_update_shake(real_delta)
	if get_tree().paused:
		return
	var target := get_node_or_null(target_path) as Node3D
	if target == null:
		return
	var lock_target := _hard_lock_target()
	if lock_target != null:
		_aim_at_lock(lock_target, delta)
	_apply_night_vision(target)
	var goal := target.get_global_transform_interpolated().origin + Vector3(0.0, focus_height, 0.0)
	var weight := 1.0 - exp(-follow_rate * real_delta)
	global_position = global_position.lerp(goal, weight)
	_apply_rig()
	_apply_shake()


func _cycle_locked_target(step: int) -> bool:
	var player := get_node_or_null(target_path) as Node
	if player == null or _hard_lock_target() == null or not player.has_method("cycle_lock_target"):
		return false
	player.cycle_lock_target(step)
	return true


func _hard_lock_target() -> Node3D:
	var player := get_node_or_null(target_path) as Node3D
	if player == null or not player.has_method("get_hard_lock_target"):
		return null
	return player.get_hard_lock_target() as Node3D


func _aim_at_lock(lock_target: Node3D, delta: float) -> void:
	var focus := lock_target.global_position + Vector3(0.0, 0.9, 0.0)
	var to_target := focus - global_position
	var flat := Vector3(to_target.x, 0.0, to_target.z)
	if flat.length() < 0.05:
		return
	var want_yaw := atan2(-flat.x, -flat.z)
	var want_pitch := clampf(atan2(to_target.y, flat.length()), deg_to_rad(-55.0), deg_to_rad(28.0))
	var blend := 1.0 - exp(-10.0 * delta)
	var lock_delta := delta
	if Engine.time_scale > 0.001:
		lock_delta = delta / Engine.time_scale
	blend = 1.0 - exp(-10.0 * lock_delta)
	_yaw = lerp_angle(_yaw, want_yaw, blend)
	_pitch = lerpf(_pitch, want_pitch, blend)


func get_flat_basis() -> Basis:
	return Basis(Vector3.UP, _yaw)


func get_flat_forward() -> Vector3:
	var forward := -_camera.global_transform.basis.z
	forward.y = 0.0
	if forward.length() < 0.001:
		forward = -global_transform.basis.z
		forward.y = 0.0
	return forward.normalized()


func get_flat_right() -> Vector3:
	var right := _camera.global_transform.basis.x
	right.y = 0.0
	if right.length() < 0.001:
		right = global_transform.basis.x
		right.y = 0.0
	return right.normalized()


func get_yaw() -> float:
	return _yaw


func _sync_mouse_mode() -> void:
	var blocked := GameManager.ui_busy or GameManager.is_dead or get_tree().paused
	var wanted := Input.MOUSE_MODE_VISIBLE if blocked else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _update_shake(delta: float) -> void:
	if _trauma <= 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		return
	_trauma = maxf(_trauma - 1.8 * delta, 0.0)
	_shake_time += delta * 28.0


func _apply_shake() -> void:
	if _trauma <= 0.0:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0
		return
	var shake := _trauma * _trauma
	_camera.h_offset = sin(_shake_time * 1.7) * 0.08 * shake
	_camera.v_offset = sin(_shake_time * 2.2) * 0.06 * shake


func get_trauma() -> float:
	return _trauma


func _apply_night_vision(target: Node3D) -> void:
	var world := get_world_3d()
	var light := WorldSenses.illumination_at(world, target.global_position + Vector3(0.0, 0.9, 0.0))
	var host := get_parent()
	if host == null:
		return
	var world_env := host.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null or world_env.environment == null:
		return
	var env := world_env.environment
	env.adjustment_enabled = true
	var torch_lit := 1.0
	if GameManager.debug_torch:
		env.adjustment_brightness = torch_lit
		env.adjustment_saturation = 1.0
		return
	if light >= 0.7:
		env.adjustment_brightness = 1.0
		env.adjustment_saturation = 1.0
		return
	# Night vision: about 70% of torch brightness, without lighting the queen for enemies.
	var lift := lerpf(GameManager.night_vision, 1.0, clampf(light / 0.7, 0.0, 1.0))
	env.adjustment_brightness = lift / maxf(light, 0.18)
	env.adjustment_brightness = clampf(env.adjustment_brightness, 1.0, 2.4)
	env.adjustment_saturation = lerpf(0.72, 1.0, light)


func _apply_rig() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	_spring.spring_length = _distance
