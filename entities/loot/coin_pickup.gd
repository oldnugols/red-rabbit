extends Area3D

@export var amount: int = 3

var _taken: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _taken:
		return
	if not body.is_in_group("player"):
		return
	_taken = true
	GameManager.add_crystals(amount)
	queue_free()
