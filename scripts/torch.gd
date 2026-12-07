class_name Torch
extends StaticBody3D
## Standing torch or iron brazier with a flickering light.

var brazier := false
var sprite: Sprite3D
var light: OmniLight3D
var _seed := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = 0.25 if not brazier else 0.4
	shape.height = 1.6
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.8
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % ("brazier" if brazier else "torch"))
	sprite.hframes = 3
	var px := 0.045 if brazier else 0.042
	Level._sprite_defaults(sprite, px, false)
	sprite.position.y = sprite.texture.get_height() * px * 0.5
	add_child(sprite)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = 12.0
	light.omni_attenuation = 1.2
	light.shadow_enabled = true
	light.position.y = 1.0 if brazier else 1.9
	add_child(light)
	_seed = randf() * 100.0


func _process(_delta: float) -> void:
	var t := Time.get_ticks_msec() * 0.001 + _seed
	sprite.frame = int(t * 9.0) % 3
	light.light_energy = 3.2 + sin(t * 11.0) * 0.25 + sin(t * 23.7) * 0.15
