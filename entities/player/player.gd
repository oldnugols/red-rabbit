extends CharacterBody3D

const SPEED := 5.5
const TURN_SPEED := 12.0
const ATTACK_TIME := 0.18
const ATTACK_COOLDOWN := 0.35
const INTERACT_RANGE := 2.4

@onready var _mesh: MeshInstance3D = $Mesh
@onready var _hitbox: Area3D = $Hitbox
@onready var _hitbox_shape: CollisionShape3D = $Hitbox/CollisionShape3D

var _attack_left: float = 0.0
var _cooldown_left: float = 0.0
var _flash_left: float = 0.0
var _camera_rig: Node3D


func _ready() -> void:
	add_to_group("player")
	_hitbox.monitoring = false
	_hitbox_shape.disabled = true
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	GameManager.health_changed.connect(_on_health_changed)
	_camera_rig = get_tree().get_first_node_in_group("camera_rig")


func _physics_process(delta: float) -> void:
	if _camera_rig == null:
		_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_update_attack(delta)
	_update_flash(delta)

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis.IDENTITY
	if _camera_rig and _camera_rig.has_method("get_flat_basis"):
		basis_yaw = _camera_rig.get_flat_basis()
	var direction := (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	velocity.x = direction.x * SPEED
	velocity.z = direction.z * SPEED
	velocity.y = 0.0
	if direction.length() > 0.1:
		var target_yaw := atan2(direction.x, direction.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	move_and_slide()
	_update_prompt()

	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("interact"):
		_try_interact()


func _try_attack() -> void:
	if _cooldown_left > 0.0 or _attack_left > 0.0:
		return
	_attack_left = ATTACK_TIME
	_cooldown_left = ATTACK_COOLDOWN
	_hitbox.monitoring = true
	_hitbox_shape.disabled = false
	_mesh.scale = Vector3(1.15, 0.9, 1.15)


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
		owner_node.receive_hit(1)


func _try_interact() -> void:
	var nearest := _nearest_interactable()
	if nearest and nearest.has_method("interact"):
		nearest.interact(self)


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


func receive_hit(amount: int) -> void:
	GameManager.damage_player(amount)
	_flash_left = 0.15


func _on_health_changed(_current: int, _maximum: int) -> void:
	_flash_left = 0.15


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0:
		_mesh.material_override = _mesh.material_override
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
