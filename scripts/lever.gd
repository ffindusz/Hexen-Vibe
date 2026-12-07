class_name Lever
extends StaticBody3D
## Wall lever: raises every portcullis in the level.

var pulled := false
var sprite: Sprite3D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.7, 1.3, 0.7)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.65
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/lever.png")
	sprite.hframes = 2
	Level._sprite_defaults(sprite, 0.045)
	sprite.position.y = 32 * 0.045 * 0.5
	add_child(sprite)


func use(_by: Node) -> void:
	if pulled:
		return
	pulled = true
	sprite.frame = 1
	Game.inst.play_sound("lever", global_position)
	Game.inst.hud.message("You pull the lever. Far away, a heavy gate grinds open...", 4.0)
	Game.inst.level.open_gates()
