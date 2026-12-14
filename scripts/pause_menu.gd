class_name PauseMenu
extends CanvasLayer
## Esc menu: resume, mouse sensitivity, invert Y, field of view, music volume, difficulty, restart, new campaign, quit.

var root: Control
var sens_lbl: Label
var fov_lbl: Label
var music_lbl: Label


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	var ui := get_viewport().get_visible_rect().size.y / 720.0
	var theme := Theme.new()
	theme.default_font_size = int(22 * ui)
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.32, 0.28, 0.24)
	track.set_content_margin_all(3 * ui)
	theme.set_stylebox("slider", "HSlider", track)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Hud.GOLD.darkened(0.2)
	fill.set_content_margin_all(3 * ui)
	theme.set_stylebox("grabber_area", "HSlider", fill)
	theme.set_stylebox("grabber_area_highlight", "HSlider", fill)

	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.theme = theme
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)

	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.09, 0.08, 0.96)
	sb.border_color = Hud.GOLD.darkened(0.3)
	sb.set_border_width_all(int(3 * ui))
	sb.set_content_margin_all(28 * ui)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(520, 0) * ui
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	root.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", int(10 * ui))
	panel.add_child(box)

	var title := Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", int(40 * ui))
	title.add_theme_color_override("font_color", Hud.GOLD)
	box.add_child(title)

	sens_lbl = Label.new()
	box.add_child(sens_lbl)
	var sens := HSlider.new()
	sens.min_value = 0.1
	sens.max_value = 4.0
	sens.step = 0.05
	sens.value = Settings.sensitivity
	sens.value_changed.connect(func(v: float) -> void:
		Settings.sensitivity = v
		_refresh())
	box.add_child(sens)

	var inv := CheckBox.new()
	inv.text = "Invert mouse Y: %s" % ("ON" if Settings.invert_y else "OFF")
	inv.button_pressed = Settings.invert_y
	inv.toggled.connect(func(on: bool) -> void:
		Settings.invert_y = on
		inv.text = "Invert mouse Y: %s" % ("ON" if on else "OFF"))
	box.add_child(inv)

	fov_lbl = Label.new()
	box.add_child(fov_lbl)
	var fov := HSlider.new()
	fov.min_value = 60
	fov.max_value = 110
	fov.step = 1
	fov.value = Settings.fov
	fov.value_changed.connect(func(v: float) -> void:
		Settings.fov = v
		if Game.inst.player:
			Game.inst.player.cam.fov = v
		_refresh())
	box.add_child(fov)

	music_lbl = Label.new()
	box.add_child(music_lbl)
	var mus := HSlider.new()
	mus.min_value = 0.0
	mus.max_value = 1.0
	mus.step = 0.05
	mus.value = Settings.music_volume
	mus.value_changed.connect(func(v: float) -> void:
		Settings.music_volume = v
		Game.inst.apply_music_volume()
		_refresh())
	box.add_child(mus)

	var diff := Button.new()
	diff.text = "Difficulty: %s" % Settings.diff().name
	diff.pressed.connect(func() -> void:
		Settings.difficulty = (Settings.difficulty + 1) % Settings.DIFFICULTIES.size()
		diff.text = "Difficulty: %s" % Settings.diff().name
		Game.inst.apply_difficulty())
	box.add_child(diff)

	for spec in [["Resume", close], ["Restart level", _restart], ["New campaign", _new_campaign], ["Quit", _quit]]:
		var b := Button.new()
		b.text = spec[0]
		b.pressed.connect(spec[1])
		box.add_child(b)
	_refresh()


func _refresh() -> void:
	sens_lbl.text = "Mouse sensitivity: %.2f" % Settings.sensitivity
	fov_lbl.text = "Field of view: %d" % int(Settings.fov)
	music_lbl.text = "Music volume: %d%%" % roundi(Settings.music_volume * 100)


func is_open() -> bool:
	return root.visible


func open() -> void:
	root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func close() -> void:
	root.visible = false
	Settings.save_settings()
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _restart() -> void:
	Settings.save_settings()
	get_tree().paused = false
	get_tree().reload_current_scene()


func _new_campaign() -> void:
	Game.new_campaign()
	_restart()


func _quit() -> void:
	Settings.save_settings()
	get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		if is_open():
			close()
		else:
			open()
		get_viewport().set_input_as_handled()
