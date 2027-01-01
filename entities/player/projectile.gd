extends Area3D

const SPEED := 14.0
const LIFE := 1.1

var _direction: Vector3 = Vector3.FORWARD
var _damage: int = 1
var _life_left: float = LIFE


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)


func setup(direction: Vector3, damage: int) -> void:
	_direction = direction.normalized()
	_damage = damage
	look_at(global_position + _direction, Vector3.UP)


func _physics_process(delta: float) -> void:
	global_position += _direction * SPEED * delta
	_life_left -= delta
	if _life_left <= 0.0:
		queue_free()


func _on_body_entered(_body: Node) -> void:
	queue_free()


func _on_area_entered(area: Area3D) -> void:
	var owner_node := area.get_parent()
	if owner_node and owner_node.has_method("receive_hit"):
		owner_node.receive_hit(_damage)
		if owner_node.is_in_group("enemies"):
			GameManager.request_hit_feedback(_damage >= 2)
		queue_free()
