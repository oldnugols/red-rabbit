extends Node
class_name Health

signal died
signal damaged(current: int, maximum: int)

@export var max_health: int = 30

var current: int = 3
var _dead: bool = false


func _ready() -> void:
	current = max_health


func apply_damage(amount: int) -> void:
	if _dead or amount <= 0:
		return
	current = maxi(current - amount, 0)
	damaged.emit(current, max_health)
	if current <= 0:
		_dead = true
		died.emit()


func is_dead() -> bool:
	return _dead
