class_name Hud
extends CanvasLayer
## Full-resolution overlay: weapon sprite, status bar, messages and screen flashes.

const GOLD := Color(0.86, 0.68, 0.34)

var ui := 1.0
var screen := Vector2(1280, 720)
var bar_h := 70.0
var weapon_rect: TextureRect
var weapon_atlas := AtlasTexture.new()
var health_lbl: Label
var mana_lbl: Label
var weapon_lbl: Label
var kills_lbl: Label
var key_icon: TextureRect
var msg_lbl: Label
var title_lbl: Label
var subtitle_lbl: Label
var center_lbl: Label
var center_sub: Label
var flash_rect: ColorRect
var boss_box: Control
var boss_lbl: Label
var boss_fill: ColorRect
var _msg_t := 0.0
var _title_t := 0.0
var _flash_a := 0.0


func _label(size: int, color: Color, outline := 6) -> Label:
	var l := Label.new()
	var ls := LabelSettings.new()
	ls.font_size = int(size * ui)
	ls.font_color = color
	ls.outline_size = int(outline * ui)
	ls.outline_color = Color(0.05, 0.03, 0.02)
	ls.shadow_color = Color(0, 0, 0, 0.6)
	ls.shadow_offset = Vector2(2, 2) * ui
	l.label_settings = ls
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _ready() -> void:
	screen = get_viewport().get_visible_rect().size
	ui = screen.y / 720.0
	bar_h = 64.0 * ui

	weapon_rect = TextureRect.new()
	weapon_rect.texture = weapon_atlas
	weapon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	weapon_rect.stretch_mode = TextureRect.STRETCH_SCALE
	weapon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_rect.size = Vector2(160, 100) * 3.8 * ui
	weapon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weapon_rect.modulate = Color(0.92, 0.88, 0.85)
	add_child(weapon_rect)

	var cross := ColorRect.new()
	cross.color = Color(1, 0.9, 0.7, 0.6)
	cross.size = Vector2(3, 3) * ui
	cross.position = screen * 0.5 - cross.size * 0.5 - Vector2(0, bar_h * 0.5) * 0
	add_child(cross)

	# status bar
	var bar := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.09, 0.08)
	sb.border_color = GOLD.darkened(0.3)
	sb.set_border_width_all(int(3 * ui))
	sb.shadow_size = int(6 * ui)
	bar.add_theme_stylebox_override("panel", sb)
	bar.position = Vector2(0, screen.y - bar_h)
	bar.size = Vector2(screen.x, bar_h)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar)

	var cap := func(text: String, x: float) -> void:
		var l := _label(14, GOLD.darkened(0.15), 4)
		l.text = text
		l.position = Vector2(x * ui, screen.y - bar_h + 6 * ui)
	cap.call("HEALTH", 40)
	cap.call("MANA", 250)
	cap.call("WEAPON", 860)
	cap.call("KEY", 640)
	cap.call("SLAIN", 1150)
	health_lbl = _label(34, Color(0.95, 0.25, 0.2))
	health_lbl.position = Vector2(40 * ui, screen.y - bar_h + 20 * ui)
	mana_lbl = _label(34, Color(0.35, 0.6, 1.0))
	mana_lbl.position = Vector2(250 * ui, screen.y - bar_h + 20 * ui)
	weapon_lbl = _label(22, Color(0.92, 0.86, 0.75))
	weapon_lbl.position = Vector2(860 * ui, screen.y - bar_h + 28 * ui)
	kills_lbl = _label(22, Color(0.92, 0.86, 0.75))
	kills_lbl.position = Vector2(1150 * ui, screen.y - bar_h + 28 * ui)
	key_icon = TextureRect.new()
	key_icon.texture = load("res://assets/sprites/key.png")
	key_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	key_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	key_icon.size = Vector2(36, 36) * ui
	key_icon.position = Vector2(640 * ui, screen.y - bar_h + 24 * ui)
	key_icon.visible = false
	add_child(key_icon)

	msg_lbl = _label(22, Color(1.0, 0.92, 0.7))
	msg_lbl.position = Vector2(0, 18 * ui)
	msg_lbl.size = Vector2(screen.x, 40 * ui)
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title_lbl = _label(64, GOLD, 10)
	subtitle_lbl = _label(24, Color(0.85, 0.8, 0.72))
	center_lbl = _label(56, Color(0.9, 0.2, 0.15), 10)
	center_sub = _label(24, Color(0.92, 0.86, 0.75))
	for l in [title_lbl, subtitle_lbl, center_lbl, center_sub]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size = Vector2(screen.x, 100 * ui)
		l.position.x = 0
	title_lbl.position.y = screen.y * 0.28
	subtitle_lbl.position.y = screen.y * 0.28 + 80 * ui
	center_lbl.position.y = screen.y * 0.3
	center_sub.position.y = screen.y * 0.3 + 80 * ui
	center_lbl.visible = false
	center_sub.visible = false

	# boss health bar, top centre (hidden until a boss notices the player)
	boss_box = Control.new()
	boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	boss_box.visible = false
	add_child(boss_box)
	var bw := 560.0 * ui
	var frame := ColorRect.new()
	frame.color = GOLD.darkened(0.35)
	frame.position = Vector2((screen.x - bw) * 0.5 - 3 * ui, 86 * ui)
	frame.size = Vector2(bw + 6 * ui, 22 * ui)
	boss_box.add_child(frame)
	var back := ColorRect.new()
	back.color = Color(0.12, 0.04, 0.03)
	back.position = frame.position + Vector2(3, 3) * ui
	back.size = Vector2(bw, 16 * ui)
	boss_box.add_child(back)
	boss_fill = ColorRect.new()
	boss_fill.color = Color(0.85, 0.25, 0.08)
	boss_fill.position = back.position
	boss_fill.size = back.size
	boss_box.add_child(boss_fill)
	boss_lbl = _label(22, GOLD)
	remove_child(boss_lbl)
	boss_box.add_child(boss_lbl)
	boss_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_lbl.size = Vector2(screen.x, 30 * ui)
	boss_lbl.position = Vector2(0, 56 * ui)

	flash_rect = ColorRect.new()
	flash_rect.size = screen
	flash_rect.color = Color(0, 0, 0, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)
	set_weapon(load("res://assets/sprites/w_mace.png"), 0, Vector2.ZERO)


func _process(delta: float) -> void:
	if _msg_t > 0.0:
		_msg_t -= delta
		msg_lbl.modulate.a = clampf(_msg_t, 0.0, 1.0)
	if _title_t > 0.0:
		_title_t -= delta
		var a := clampf(_title_t, 0.0, 1.0)
		title_lbl.modulate.a = a
		subtitle_lbl.modulate.a = a
	_flash_a = maxf(0.0, _flash_a - delta * 1.8)
	flash_rect.color.a = _flash_a
	if Game.inst:
		kills_lbl.text = "%d / %d" % [Game.inst.kills, Game.inst.total_enemies]


func set_weapon(tex: Texture2D, frame: int, bob: Vector2) -> void:
	weapon_atlas.atlas = tex
	weapon_atlas.region = Rect2(frame * 160, 0, 160, 100)
	var s := 3.8 * ui
	weapon_rect.position = Vector2(screen.x * 0.5 - 80 * s + 50 * ui, screen.y - bar_h - 100 * s + 12 * ui) + bob * ui


func hide_weapon() -> void:
	weapon_rect.visible = false


func set_stats(health: int, mana: int, has_key: bool, weapon_name: String) -> void:
	health_lbl.text = str(health)
	mana_lbl.text = str(mana)
	key_icon.visible = has_key
	weapon_lbl.text = weapon_name


func message(text: String, duration := 3.0) -> void:
	msg_lbl.text = text
	_msg_t = duration


func show_title(t: String, sub: String) -> void:
	title_lbl.text = t
	subtitle_lbl.text = sub
	_title_t = 4.0


func show_center(t: String, sub: String) -> void:
	center_lbl.text = t
	center_sub.text = sub
	center_lbl.visible = true
	center_sub.visible = true
	center_lbl.label_settings.font_color = GOLD if Game.inst.state == "won" else Color(0.9, 0.2, 0.15)


func flash(c: Color) -> void:
	flash_rect.color = Color(c.r, c.g, c.b, flash_rect.color.a)
	_flash_a = maxf(_flash_a, c.a)


func show_boss(boss_name: String) -> void:
	boss_lbl.text = boss_name
	boss_box.visible = true
	set_boss_health(1.0)


func set_boss_health(frac: float) -> void:
	boss_fill.size.x = 560.0 * ui * clampf(frac, 0.0, 1.0)
	boss_fill.color = Color(1.0, 0.45, 0.1) if frac < 0.25 else Color(0.85, 0.25, 0.08)


func hide_boss() -> void:
	boss_box.visible = false
