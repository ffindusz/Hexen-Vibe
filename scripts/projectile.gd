class_name Projectile
extends Area3D
## Bolts, arrows and thrown rocks.

const KINDS := {
	"fireball": {"light": Color(1.0, 0.55, 0.2), "fx": "explosion", "snd": "explode", "px": 0.04, "glow": true},
	"kingfire": {"light": Color(1.0, 0.35, 0.1), "fx": "explosion", "snd": "explode", "px": 0.05, "glow": true, "radius": 0.3},
	"wispbolt": {"light": Color(0.7, 0.3, 1.0), "fx": "explosion", "snd": "explode", "px": 0.04, "glow": true},
	"arrow": {"fx": "dust", "snd": "hitwall", "px": 0.022},
	"thorn": {"fx": "dust", "snd": "hitwall", "px": 0.018, "light": Color(0.5, 1.0, 0.35)},
	"rock": {"fx": "dust", "snd": "rock", "px": 0.05, "grav": 9.0, "radius": 0.3},
}

var vel := Vector3.ZERO
var damage := 20.0
var shooter: Node
var kind := "fireball"
var life := 4.0
var sprite: Sprite3D
var info: Dictionary


static func fire(from_node: Node, origin: Vector3, velocity: Vector3, dmg: float, k: String) -> void:
	var p := Projectile.new()
	p.shooter = from_node
	p.vel = velocity
	p.damage = dmg
	p.kind = k
	Game.inst.world.add_child(p)
	p.global_position = origin


func _ready() -> void:
	info = KINDS[kind]
	collision_layer = 0
	collision_mask = 1 | 2 | 4
	var shape := SphereShape3D.new()
	shape.radius = info.get("radius", 0.18)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % kind)
	sprite.hframes = 2
	var glow: bool = info.get("glow", false)
	Level._sprite_defaults(sprite, info.px, not glow)
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	if glow:
		sprite.modulate = Color(2.0, 2.0, 2.0)
	add_child(sprite)
	if info.has("light"):
		var l := OmniLight3D.new()
		l.light_color = info.light
		l.light_energy = 2.0
		l.omni_range = 5.0
		add_child(l)
	body_entered.connect(_on_body)


func _physics_process(delta: float) -> void:
	vel.y -= info.get("grav", 0.0) * delta
	global_position += vel * delta
	life -= delta
	sprite.frame = int(life * 12.0) % 2
	if life <= 0.0:
		queue_free()


func _on_body(body: Node) -> void:
	if body == shooter or is_queued_for_deletion():
		return
	if body.has_method("take_damage"):
		if shooter is Enemy and body is Enemy:
			return  # monsters don't hurt each other
		body.take_damage(damage, shooter, vel.normalized() * 3.0)
	Game.inst.play_sound(info.snd, global_position, -6.0)
	Effect.spawn(info.fx, global_position - vel.normalized() * 0.2, 3, 0.9 if info.fx == "explosion" else 0.7, 14.0)
	queue_free()
