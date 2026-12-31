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


func _ready() -> void:
	add_to_group("player")
	_hitbox.monitoring = false
	_hitbox_shape.disabled = true
	_hitbox.area_entered.connect(_on_hitbox_area_entered)
	GameManager.health_changed.connect(_on_health_changed)
	GameManager.class_changed.connect(_on_class_changed)
	_camera_rig = get_tree().get_first_node_in_group("camera_rig")
	_tint_by_class()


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

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var basis_yaw := Basis.IDENTITY
	if _camera_rig and _camera_rig.has_method("get_flat_basis"):
		basis_yaw = _camera_rig.get_flat_basis()
	var direction := (basis_yaw * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	_apply_move(delta, direction)
	_update_prompt()

	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("interact"):
		_try_interact()
	if Input.is_action_just_pressed("skill"):
		_try_skill()


func _apply_move(delta: float, direction: Vector3) -> void:
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity.x = _dash_dir.x * DASH_SPEED
		velocity.z = _dash_dir.z * DASH_SPEED
	else:
		velocity.x = direction.x * GameManager.player_speed
		velocity.z = direction.z * GameManager.player_speed
		if direction.length() > 0.1:
			var target_yaw := atan2(direction.x, direction.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-TURN_SPEED * delta))
	velocity.y = 0.0
	move_and_slide()


func _try_attack() -> void:
	if _cooldown_left > 0.0 or _attack_left > 0.0:
		return
	_start_attack(GameManager.player_damage, ATTACK_TIME)


func _start_attack(damage: int, duration: float) -> void:
	_attack_damage = damage
	_attack_left = duration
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
	_start_attack(GameManager.player_damage + POWER_DAMAGE_BONUS, ATTACK_TIME + 0.08)


func _use_dash() -> void:
	_dash_dir = Vector3(sin(rotation.y), 0.0, cos(rotation.y))
	_dash_left = DASH_TIME


func _use_shot() -> void:
	var shot := PROJECTILE_SCENE.instantiate() as Area3D
	get_parent().add_child(shot)
	var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y))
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
