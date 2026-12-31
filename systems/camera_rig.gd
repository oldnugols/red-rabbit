extends Node3D

@export var target_path: NodePath
@export var follow_rate: float = 8.0
@export var min_distance: float = 6.0
@export var max_distance: float = 16.0
@export var rotate_speed: float = 1.8
@export var mouse_sensitivity: float = 0.005

@onready var _pitch_pivot: Node3D = $PitchPivot
@onready var _camera: Camera3D = $PitchPivot/Camera3D

var _yaw: float = deg_to_rad(45.0)
var _pitch: float = deg_to_rad(-50.0)
var _distance: float = 11.0
var _dragging: bool = false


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
		_yaw -= motion.screen_relative.x * mouse_sensitivity
		_pitch = clampf(_pitch - motion.screen_relative.y * mouse_sensitivity, deg_to_rad(-70.0), deg_to_rad(-25.0))


func _process(delta: float) -> void:
	var target := get_node_or_null(target_path) as Node3D
	if target == null:
		return
	var turn := Input.get_axis("camera_left", "camera_right")
	_yaw += turn * rotate_speed * delta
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


func _apply_rig() -> void:
	rotation = Vector3(0.0, _yaw, 0.0)
	_pitch_pivot.rotation = Vector3(_pitch, 0.0, 0.0)
	_camera.position = Vector3(0.0, 0.0, _distance)
