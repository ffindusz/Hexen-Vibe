class_name Effect
extends Sprite3D
## One-shot animated sprite (explosions, blood).

var fps := 12.0
var _t := 0.0


static func spawn(tex: String, pos: Vector3, frames: int, world_size: float, anim_fps: float) -> void:
	var e := Effect.new()
	e.texture = load("res://assets/sprites/%s.png" % tex)
	e.hframes = frames
	e.fps = anim_fps
	Level._sprite_defaults(e, world_size / (e.texture.get_width() / float(frames)), false)
	e.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if tex == "explosion":
		e.modulate = Color(1.8, 1.8, 1.8)
	Game.inst.world.add_child(e)
	e.global_position = pos


func _process(delta: float) -> void:
	_t += delta
	var f := int(_t * fps)
	if f >= hframes:
		queue_free()
	else:
		frame = f
