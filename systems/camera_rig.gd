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
		_distance = clampf(_distance - 0.45, min_distance, max_distance)
		_spring.spring_length = _distance
	elif event.is_action_pressed("zoom_out"):
		_distance = clampf(_distance + 0.45, min_distance, max_distance)
		_spring.spring_length = _distance
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var motion := event as InputEventMouseMotion
		var sensitivity := mouse_sensitivity * GameManager.mouse_sensitivity
		_yaw -= motion.screen_relative.x * sensitivity
		_pitch = clampf(_pitch - motion.screen_relative.y * sensitivity, deg_to_rad(-55.0), deg_to_rad(28.0))


func _process(delta: float) -> void:
	_sync_mouse_mode()
	if get_tree().paused:
		return
	var target := get_node_or_null(target_path) as Node3D
	if target == null:
		return
	var turn := Input.get_axis("camera_left", "camera_right")
	if absf(turn) > 0.001:
		_yaw += turn * 2.2 * GameManager.mouse_sensitivity * delta
	var goal := target.get_global_transform_interpolated().origin + Vector3(0.0, focus_height, 0.0)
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


func _sync_mouse_mode() -> void:
	var blocked := GameManager.ui_busy or GameManager.is_dead or get_tree().paused
	var wanted := Input.MOUSE_MODE_VISIBLE if blocked else Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted


func _apply_rig() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	_spring.spring_length = _distance
