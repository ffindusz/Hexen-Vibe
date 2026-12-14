class_name Pickup
extends Area3D
## Bobbing item on the floor.

var kind := "health"
var sprite: Sprite3D
var _t := 0.0
var _base_y := 0.4


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	var shape := SphereShape3D.new()
	shape.radius = 0.7
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.6
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % {"health": "health", "mana": "mana", "key": "key", "staff": "staff_pickup", "soulorb": "soulorb", "bow": "bow_pickup"}[kind])
	if kind == "soulorb":
		sprite.hframes = 2
	Level._sprite_defaults(sprite, 0.03, kind == "health")
	_base_y = sprite.texture.get_height() * 0.03 * 0.5 + 0.15
	sprite.position.y = _base_y
	add_child(sprite)
	if kind != "health":
		var l := OmniLight3D.new()
		l.light_color = {"mana": Color(0.3, 0.5, 1.0), "key": Color(0.9, 0.9, 1.0), "staff": Color(1.0, 0.5, 0.2), "soulorb": Color(0.3, 1.0, 0.85), "bow": Color(0.5, 1.0, 0.35)}[kind]
		l.light_energy = 0.8
		l.omni_range = 3.0
		l.position.y = 0.6
		add_child(l)
	_t = randf() * TAU
	body_entered.connect(_on_body)


func _process(delta: float) -> void:
	_t += delta * 2.5
	sprite.position.y = _base_y + sin(_t) * 0.08
	if sprite.hframes > 1:
		sprite.frame = int(_t * 2.0) % sprite.hframes


func _on_body(body: Node) -> void:
	if body is Player and not body.dead and body.give(kind):
		Game.inst.play_sound("key" if kind in ["key", "staff", "soulorb", "bow"] else "pickup")
		Game.inst.hud.flash(Color(1.0, 0.85, 0.3, 0.25))
		queue_free()
