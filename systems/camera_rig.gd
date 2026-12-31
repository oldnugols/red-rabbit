extends Node3D

@export var target_path: NodePath
@export var follow_rate: float = 8.0
@export var min_distance: float = 6.0
@export var max_distance: float = 16.0
@export var rotate_speed: float = 1.8
@export var mouse_sensitivity: float = 0.005
@export var auto_rotate_rate: float = 1.35
@export var auto_rotate_delay: float = 0.38
@export var auto_rotate_deadzone_deg: float = 7.0
@export var auto_rotate_manual_pause: float = 2.6
@export var auto_rotate_max_speed: float = 1.15

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _camera: Camera3D = $PitchPivot/Camera3D

var _yaw: float = deg_to_rad(45.0)
var _pitch: float = deg_to_rad(-50.0)
var _distance: float = 11.0
var _dragging: bool = false
var _manual_pause_left: float = 0.0
var _move_time: float = 0.0
var _manual_rotate_serial: int = 0


func _ready() -> void:
	# Rig follows in _process, so engine interpolation would smooth it twice and jitter.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_to_group("camera_rig")
	_camera.current = true
	_apply_rig()
	reset_physics_interpolation()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_drag"):
		_dragging = true
	elif event.is_action_released("camera_drag"):
		_dragging = false
	elif event.is_action_pressed("zoom_in"):
		_distance = clampf(_distance - 1.0, min_distance, max_distance)
	elif event.is_action_pressed("zoom_out"):
		_distance = clampf(_distance + 1.0, min_distance, max_distance)
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		if motion.screen_relative.length() > 0.0:
			_note_manual_rotate()
		_yaw -= motion.screen_relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - motion.screen_relative.y * mouse_sensitivity, deg_to_rad(-70.0), deg_to_rad(-25.0))


func _process(delta: float) -> void:
	var target := get_node_or_null(target_path) as Node3D
	if target == null:
		return
	_manual_pause_left = maxf(_manual_pause_left - delta, 0.0)
	var turn := Input.get_axis("camera_left", "camera_right")
	if absf(turn) > 0.001:
		_note_manual_rotate()
		_yaw += turn * rotate_speed * delta
	else:
		_apply_auto_rotate(delta, target)
	var goal := target.get_global_transform_interpolated().origin
	var weight := 1.0 - exp(-follow_rate * delta)
	global_position = global_position.lerp(goal, weight)
	_apply_rig()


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


func get_manual_rotate_serial() -> int:
	return _manual_rotate_serial


func is_auto_rotate_enabled() -> bool:
	return GameManager.auto_camera_enabled


func _apply_auto_rotate(delta: float, target: Node3D) -> void:
	if not GameManager.auto_camera_enabled or GameManager.ui_busy or GameManager.is_dead:
		_move_time = 0.0
		return
	if _dragging or _manual_pause_left > 0.0:
		_move_time = 0.0
		return
	var planar_speed := 0.0
	if target is CharacterBody3D:
		var body := target as CharacterBody3D
		planar_speed = Vector3(body.velocity.x, 0.0, body.velocity.z).length()
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if planar_speed < 0.35 and input_dir.length() < 0.2:
		_move_time = 0.0
		return
	_move_time += delta
	if _move_time < auto_rotate_delay:
		return
	var target_yaw := target.rotation.y + PI
	var error := wrapf(target_yaw - _yaw, -PI, PI)
	if absf(error) <= deg_to_rad(auto_rotate_deadzone_deg):
		return
	var weight := 1.0 - exp(-auto_rotate_rate * delta)
	var next_yaw := lerp_angle(_yaw, target_yaw, weight)
	var step := wrapf(next_yaw - _yaw, -PI, PI)
	var max_step := auto_rotate_max_speed * delta
	if absf(step) > max_step:
		step = signf(step) * max_step
	_yaw += step


func _note_manual_rotate() -> void:
	_manual_pause_left = auto_rotate_manual_pause
	_move_time = 0.0
	_manual_rotate_serial += 1


func _apply_rig() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	_camera.position = Vector3(0.0, 0.0, _distance)
