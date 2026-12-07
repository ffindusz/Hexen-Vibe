class_name Door
extends AnimatableBody3D
## Sliding door. D = wooden door, L = iron door needing the key, G = portcullis opened by a lever,
## Z = secret wall that looks like the surrounding masonry.

var kind := "D"
var cell := Vector2i.ZERO
var is_open := false
var _moving := false
var _height := 3.5


func setup(k: String, along_x: bool, center: Vector3, c: Vector2i, wall_tex := "wall_castle") -> void:
	kind = k
	cell = c
	collision_layer = 1
	collision_mask = 0
	_height = Level.DOOR_H - 0.02
	var thick := 0.12 if kind == "G" else 0.3
	if kind == "Z":
		_height = Level.DOOR_H
		thick = Level.CELL - 0.04  # inset so it never z-fights the lintel above
	var span := Level.CELL - (0.02 if kind == "Z" else 0.0)
	var size := Vector3(thick, _height, span) if along_x else Vector3(span, _height, thick)
	var box := BoxMesh.new()
	box.size = size
	var m := StandardMaterial3D.new()
	var tex: String = {"D": "door_wood", "L": "door_iron", "G": "portcullis", "Z": wall_tex}[kind]
	m.albedo_texture = load("res://assets/textures/%s.png" % tex)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(0.5, 0.29, 0.5) if kind != "G" else Vector3(0.5, 0.25, 0.5)
	m.uv1_offset = Vector3(0.5, 0.5, 0.5)
	if kind == "Z":
		# world-aligned so the false wall lines up with the real masonry; a shade darker as a hint
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.5, 0.5, 0.5)
		m.uv1_offset = Vector3.ZERO
		m.albedo_color = Color(0.82, 0.8, 0.8)
	m.roughness = 0.9
	if kind == "G":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if kind == "L":
		m.metallic = 0.4
		m.roughness = 0.6
	box.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = box
	add_child(mi)
	var shape := BoxShape3D.new()
	shape.size = size
	var cs := CollisionShape3D.new()
	cs.shape = shape
	add_child(cs)
	global_position = center + Vector3(0, _height * 0.5, 0)


func use(by: Node) -> void:
	if is_open or _moving:
		return
	if kind == "G":
		Game.inst.hud.message("The gate will not budge. A mechanism must raise it.")
		return
	if kind == "L" and not by.has_key:
		Game.inst.hud.message("This iron door is locked. You need the IRON KEY.")
		Game.inst.play_sound("hitwall", global_position, -4.0)
		return
	if kind == "L":
		Game.inst.hud.message("The iron key turns in the lock...")
	if kind == "Z":
		Game.inst.hud.message("The wall shifts under your hand...")
	open()


func open() -> void:
	if is_open or _moving:
		return
	_moving = true
	Game.inst.play_sound("door", global_position)
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y + _height - 0.25, 1.6 if kind == "G" else 1.0)
	tw.finished.connect(func() -> void: _moving = false)
	get_tree().create_timer(0.4).timeout.connect(func() -> void: is_open = true)
