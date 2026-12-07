class_name Settings
extends RefCounted
## Player options, persisted to user://settings.cfg.

const PATH := "user://settings.cfg"
const BASE_SENS := 0.0022  # radians per pixel at sensitivity 1.0

static var sensitivity := 1.0
static var invert_y := false
static var fov := 80.0
static var _loaded := false


static func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		sensitivity = cf.get_value("mouse", "sensitivity", sensitivity)
		invert_y = cf.get_value("mouse", "invert_y", invert_y)
		fov = cf.get_value("view", "fov", fov)


static func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("mouse", "sensitivity", sensitivity)
	cf.set_value("mouse", "invert_y", invert_y)
	cf.set_value("view", "fov", fov)
	cf.save(PATH)
