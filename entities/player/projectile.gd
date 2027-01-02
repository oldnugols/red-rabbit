extends Area3D

var _direction: Vector3 = Vector3.FORWARD
var _damage: int = 10
var _speed: float = 14.0
var _life_left: float = 1.1
var _pierce: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector3, damage: int, speed: float = 14.0, life: float = 1.1, pierce: bool = false) -> void:
	_direction = direction.normalized()
	_damage = damage
	_speed = speed
	_life_left = life
	_pierce = pierce
	look_at(global_position + _direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	global_position += _direction * _speed * delta
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()


func _on_body_entered(_body: Node) -> void:
	queue_free()


func _on_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if owner_node and owner_node.has_method("receive_hit"):
		owner_node.receive_hit(_damage, _pierce)
		if owner_node.is_in_group("enemies"):
			GameManager.request_hit_feedback(_damage >= 20)
			GameManager.end_conceal()
		queue_free()
