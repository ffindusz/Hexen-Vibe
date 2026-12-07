class_name Portal
extends Area3D
## Exit portal: touching it ends the level.

var sprite: Sprite3D
var light: OmniLight3D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := CylinderShape3D.new()
	shape.radius = 0.9
	shape.height = 3.0
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 1.5
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/portal.png")
	sprite.hframes = 4
	Level._sprite_defaults(sprite, 0.055, false)
	sprite.position.y = 64 * 0.055 * 0.5
	add_child(sprite)
	light = OmniLight3D.new()
	light.light_color = Color(0.6, 0.45, 1.0)
	light.light_energy = 2.5
	light.omni_range = 10.0
	light.position.y = 1.8
	add_child(light)
	body_entered.connect(_on_body)


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	sprite.frame = int(t * 8.0) % 4
	light.light_energy = 2.3 + sin(t * 3.0) * 0.5


func _on_body(body: Node) -> void:
	if body is Player and not body.dead:
		Game.inst.on_level_complete()
