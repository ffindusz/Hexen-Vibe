class_name SecretTrigger
extends Area3D
## Invisible trigger inside a hidden room; counts the secret the first time the player enters.


func _ready() -> void:
	add_to_group("secrets")
	collision_layer = 0
	collision_mask = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(Level.CELL, 2.0, Level.CELL)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 1.0
	add_child(cs)
	body_entered.connect(_on_body)


func _on_body(body: Node) -> void:
	if body is Player:
		Game.inst.on_secret_found()
		queue_free()
