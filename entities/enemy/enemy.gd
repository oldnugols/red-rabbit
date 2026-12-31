extends CharacterBody3D

const COIN_SCENE := preload("res://entities/loot/coin_pickup.tscn")

@export var speed: float = 2.6
@export var detect_range: float = 12.0
@export var hit_range: float = 1.3
@export var hit_cooldown: float = 0.9
@export var hit_damage: int = 1
@export var coin_drop: int = 3

@onready var _health: Health = $Health
@onready var _mesh: MeshInstance3D = $Mesh

var _hit_cooldown: float = 0.0
var _flash_left: float = 0.0


func _ready() -> void:
	add_to_group("enemies")
	_health.died.connect(_on_died)
	_health.damaged.connect(_on_damaged)


func _physics_process(delta: float) -> void:
	_hit_cooldown = maxf(_hit_cooldown - delta, 0.0)
	_update_flash(delta)
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null or _health.is_dead() or GameManager.is_dead:
		velocity = Vector3.ZERO
		return
	var to_player := player.global_position - global_position
	to_player.y = 0.0
	var distance := to_player.length()
	if distance < detect_range and distance > 0.05:
		var direction := to_player.normalized()
		velocity.x = direction.x * speed
		velocity.z = direction.z * speed
		rotation.y = atan2(direction.x, direction.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0
	velocity.y = 0.0
	move_and_slide()
	if distance <= hit_range and _hit_cooldown <= 0.0 and player.has_method("receive_hit"):
		_hit_cooldown = hit_cooldown
		player.receive_hit(hit_damage)


func receive_hit(amount: int) -> void:
	_health.apply_damage(amount)


func kill_now() -> void:
	_health.apply_damage(_health.current)


func _on_damaged(_current: int, _maximum: int) -> void:
	_flash_left = 0.12


func _on_died() -> void:
	_drop_coins()
	queue_free()


func _drop_coins() -> void:
	var pickup := COIN_SCENE.instantiate() as Area3D
	pickup.set("amount", coin_drop)
	get_parent().add_child(pickup)
	pickup.global_position = global_position


func _update_flash(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left -= delta
	var mat := _mesh.get_active_material(0) as StandardMaterial3D
	if mat == null:
		return
	mat.emission_enabled = _flash_left > 0.0
	mat.emission = Color(1.0, 0.85, 0.2)
