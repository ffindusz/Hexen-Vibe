class_name Game
extends Node
## Root of the game: sets up the low-res 3D viewport, the world, the HUD, input and sound.

static var inst: Game
## Survive scene reloads: which level is being played, and what the player had when entering it.
static var level_index := 0
static var carry: Dictionary = {}
static var _level_arg_used := false
## Campaign progress: the level reached and what the player carried into it. Rewritten on entering
## each level, read once on launch so the game resumes there. The test points this elsewhere.
static var save_path := "user://save.cfg"
static var _save_loaded := false

const SOUNDS := [
	"swing", "hit", "hitwall", "cast", "explode", "ghoul_sight", "ghoul_pain", "ghoul_death",
	"wisp_sight", "wisp_death", "warden_sight", "warden_death", "player_pain", "player_death",
	"door", "pickup", "key", "lever", "portal", "ambient", "bow", "spider_sight", "spider_death",
	"brute_sight", "brute_pain", "brute_death", "rock", "secret", "bloater_sight", "bloater_death", "king_sight", "king_pain", "king_death",
]

var sounds := {}
var container: SubViewportContainer
var viewport: SubViewport
var world: Node3D
var level: Level
var player: Player
var hud: Hud
var pause_menu: PauseMenu
var music: AudioStreamPlayer
var _typed := ""  # recent letters, for cheat codes
var kills := 0
var total_enemies := 0
var secrets := 0
var total_secrets := 0
var play_time := 0.0
var state := "play"  # play | dead | won
var info: Dictionary   # entry of Levels.LIST being played

# debug / screenshot support: godot --path . -- --shot=C:/out.png [--frames=90] [--at=x,z,yaw_deg]
var _shot_path := ""
var _shot_frames := 90
var _frame := 0


func _ready() -> void:
	inst = self
	Settings.load_settings()
	_setup_input()
	for n in SOUNDS:
		sounds[n] = load("res://assets/sounds/%s.wav" % n)
	var amb := _looped(sounds["ambient"])

	var win_h := get_viewport().get_visible_rect().size.y
	container = SubViewportContainer.new()
	container.stretch = true
	container.stretch_shrink = maxi(1, roundi(win_h / 320.0))
	container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(container)
	viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.audio_listener_enable_3d = true
	viewport.positional_shadow_atlas_size = 4096
	container.add_child(viewport)

	_load_save()
	_parse_level_arg()
	info = Levels.LIST[level_index]
	_write_save()

	world = Node3D.new()
	world.name = "World"
	viewport.add_child(world)
	_setup_environment()

	hud = Hud.new()
	add_child(hud)
	pause_menu = PauseMenu.new()
	add_child(pause_menu)

	level = Level.new()
	world.add_child(level)
	level.regions = info.regions
	level.build(info.file)

	player = Player.new()
	world.add_child(player)
	player.global_position = level.player_spawn
	player.yaw = 0.0  # face north (towards -Z)
	player.restore(carry if not carry.is_empty() else info.start)
	total_enemies = get_tree().get_nodes_in_group("enemies").size()
	total_secrets = get_tree().get_nodes_in_group("secrets").size()

	var wind := AudioStreamPlayer.new()
	wind.stream = amb
	wind.volume_db = -18.0
	add_child(wind)
	wind.play()
	music = AudioStreamPlayer.new()
	music.stream = _looped(load("res://assets/sounds/%s.wav" % info.get("music", "music1")))
	add_child(music)
	apply_music_volume()
	music.play()

	_parse_args()
	if _shot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_title(info.title, info.subtitle)
	if level_index == 0:
		hud.message("WASD move - Mouse look - LMB attack - E use - 1/2/3 weapons", 6.0)


func _setup_input() -> void:
	var keys := {
		"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "use": [KEY_E, KEY_F], "weapon1": [KEY_1],
		"weapon2": [KEY_2], "weapon3": [KEY_3], "restart": [KEY_R], "attack": [KEY_CTRL],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	InputMap.action_add_event("attack", mb)


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := PanoramaSkyMaterial.new()
	sky_mat.panorama = load("res://assets/textures/sky.png")
	sky_mat.set("filter", false)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.38, 0.48)
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.07, 0.06, 0.09)
	env.fog_density = 0.022
	env.fog_sky_affect = 0.15
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_hdr_threshold = 0.9
	var o: Dictionary = info.get("env", {})
	env.fog_light_color = o.get("fog", env.fog_light_color)
	env.fog_density = o.get("fog_density", env.fog_density)
	env.ambient_light_color = o.get("ambient", env.ambient_light_color)
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = o.get("moon", Color(0.6, 0.65, 0.95))
	moon.light_energy = 1.1
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-55, -35, 0)
	world.add_child(moon)


static func _load_save() -> void:
	if _save_loaded:
		return
	_save_loaded = true
	var cf := ConfigFile.new()
	if cf.load(save_path) == OK:
		level_index = clampi(cf.get_value("campaign", "level", 0), 0, Levels.LIST.size() - 1)
		carry = cf.get_value("campaign", "carry", {})


static func _write_save() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			return  # screenshot runs leave the player's progress alone
	var cf := ConfigFile.new()
	cf.set_value("campaign", "level", level_index)
	cf.set_value("campaign", "carry", carry)
	cf.save(save_path)


## Forgets all progress and starts again from the first level (the caller reloads the scene).
static func new_campaign() -> void:
	level_index = 0
	carry = {}
	DirAccess.remove_absolute(save_path)


## --level=N (1-based) jumps straight to a level; only honoured on the first load.
func _parse_level_arg() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level=") and not _level_arg_used:
			_level_arg_used = true
			level_index = clampi(int(a.substr(8)) - 1, 0, Levels.LIST.size() - 1)
			carry = {}



func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--frames="):
			_shot_frames = int(a.substr(9))
		elif a.begins_with("--at="):
			var p := a.substr(5).split(",")
			player.global_position = Vector3(float(p[0]), 0.2, float(p[1]))
			if p.size() > 2:
				player.yaw = deg_to_rad(float(p[2]))
			if p.size() > 3:
				player.pitch = deg_to_rad(float(p[3]))
		elif a == "--god":
			player.god = true
		elif a == "--give":
			player.has_key = true
			player.has_staff = true
			player.has_bow = true
			player.mana = 200


func _process(delta: float) -> void:
	if state == "play":
		play_time += delta
	if _shot_path != "":
		_frame += 1
		if _frame == _shot_frames:
			var img := get_viewport().get_texture().get_image()
			img.save_png(_shot_path)
			get_tree().quit()


## Mouse motion is read in _input (before any GUI/viewport handling) so look never gets swallowed.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and state == "play" and player and not get_tree().paused:
		player.look(event.screen_relative)
	elif event is InputEventKey and event.pressed and not event.echo and event.unicode > 0:
		_typed = (_typed + char(event.unicode).to_lower()).right(12)
		var n := cheat_level(_typed)
		if n > 0:
			_typed = ""
			warp(n)


## Cheat code for testing: typing "vigil" and a level number (vigil1, vigil2...) warps to that level.
## Returns the level number (1-based) when the typed text ends with a valid code, else 0.
static func cheat_level(typed: String) -> int:
	for n in range(1, Levels.LIST.size() + 1):
		if typed.ends_with("vigil%d" % n):
			return n
	return 0


## Starts level n (1-based) with that level's own starting kit, as --level=n does.
func warp(n: int) -> void:
	level_index = n - 1
	carry = {}
	get_tree().paused = false
	get_tree().reload_current_scene()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if state != "play":
		if event.is_action_pressed("attack") or event.is_action_pressed("restart") or event.is_action_pressed("use"):
			if state == "won":
				advance()
			get_tree().reload_current_scene()
		return
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if player:
		player.handle_input(event)


# --------------------------------------------------------------------------------------------
static func _looped(s: AudioStreamWAV) -> AudioStreamWAV:
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = roundi(s.get_length() * s.mix_rate)  # frames; data may be QOA-compressed
	return s


func apply_music_volume() -> void:
	music.volume_db = linear_to_db(maxf(Settings.music_volume, 0.0001)) - 8.0


func play_sound(sname: String, pos: Variant = null, volume_db := 0.0, pitch_rand := 0.08) -> void:
	if not sounds.has(sname):
		return
	if pos == null:
		var p := AudioStreamPlayer.new()
		p.stream = sounds[sname]
		p.volume_db = volume_db
		p.pitch_scale = 1.0 + randf_range(-pitch_rand, pitch_rand)
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
	else:
		var p3 := AudioStreamPlayer3D.new()
		p3.stream = sounds[sname]
		p3.volume_db = volume_db + 4.0
		p3.unit_size = 6.0
		p3.max_distance = 45.0
		p3.pitch_scale = 1.0 + randf_range(-pitch_rand, pitch_rand)
		world.add_child(p3)
		p3.global_position = pos
		p3.play()
		p3.finished.connect(p3.queue_free)


func on_enemy_killed() -> void:
	kills += 1


func on_secret_found() -> void:
	secrets += 1
	play_sound("secret")
	hud.message("A SECRET AREA! (%d / %d)" % [secrets, total_secrets], 3.5)
	hud.flash(Color(0.3, 1.0, 0.8, 0.2))


func apply_difficulty() -> void:
	for e in get_tree().get_nodes_in_group("enemies"):
		e.rescale_health(e.cfg.hp * Settings.diff().hp)


func on_boss_alert(boss: Enemy) -> void:
	hud.show_boss(boss.cfg.name)
	if info.has("boss_music"):
		music.stream = _looped(load("res://assets/sounds/%s.wav" % info.boss_music))
		music.play()


func on_boss_killed(boss: Enemy) -> void:
	hud.hide_boss()
	hud.message("%s HAS FALLEN. The way out opens." % boss.cfg.name, 5.0)
	hud.flash(Color(1.0, 0.8, 0.4, 0.35))
	level.open_boss_portal()


func on_player_dead() -> void:
	state = "dead"
	hud.show_center("YOU HAVE FALLEN", "Click or press R to rise again")


func on_level_complete() -> void:
	if state != "play":
		return
	state = "won"
	play_sound("portal")
	var t := int(play_time)
	var next := "Click to enter %s" % Levels.LIST[level_index + 1].title if has_next_level() \
		else "Your vigil is over.\n\nClick to play again"
	hud.show_center(info.end,
		"Foes slain %d / %d     Secrets %d / %d     Time %d:%02d     %s\n\n%s" % [kills, total_enemies, secrets, total_secrets, t / 60, t % 60, Settings.diff().name, next])
	player.frozen = true


func has_next_level() -> bool:
	return level_index + 1 < Levels.LIST.size()


## Moves the campaign on after a won level (the caller reloads the scene). The player keeps
## health, mana and weapons; after the last level everything starts over.
func advance() -> void:
	if has_next_level():
		level_index += 1
		carry = player.snapshot()
	else:
		level_index = 0
		carry = {}
