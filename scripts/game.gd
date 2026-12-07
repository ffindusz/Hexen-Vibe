class_name Game
extends Node
## Root of the game: sets up the low-res 3D viewport, the world, the HUD, input and sound.

static var inst: Game

const SOUNDS := [
	"swing", "hit", "hitwall", "cast", "explode", "ghoul_sight", "ghoul_pain", "ghoul_death",
	"wisp_sight", "wisp_death", "warden_sight", "warden_death", "player_pain", "player_death",
	"door", "pickup", "key", "lever", "portal", "ambient", "bow", "spider_sight", "spider_death",
	"brute_sight", "brute_pain", "brute_death", "rock", "secret",
]

var sounds := {}
var container: SubViewportContainer
var viewport: SubViewport
var world: Node3D
var level: Level
var player: Player
var hud: Hud
var pause_menu: PauseMenu
var kills := 0
var total_enemies := 0
var secrets := 0
var total_secrets := 0
var play_time := 0.0
var state := "play"  # play | dead | won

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
	var amb: AudioStreamWAV = sounds["ambient"]
	amb.loop_mode = AudioStreamWAV.LOOP_FORWARD
	amb.loop_end = amb.data.size() / 2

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
	level.build("res://levels/level1.txt")

	player = Player.new()
	world.add_child(player)
	player.global_position = level.player_spawn
	player.yaw = 0.0  # face north (towards -Z)
	total_enemies = get_tree().get_nodes_in_group("enemies").size()
	total_secrets = get_tree().get_nodes_in_group("secrets").size()

	var music := AudioStreamPlayer.new()
	music.stream = amb
	music.volume_db = -14.0
	add_child(music)
	music.play()

	_parse_args()
	if _shot_path == "":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_title("THE ASHGATE", "Find a way through the sealed gate")
	hud.message("WASD move - Mouse look - LMB attack - E use - 1/2 weapons", 6.0)


func _setup_input() -> void:
	var keys := {
		"forward": [KEY_W, KEY_UP], "back": [KEY_S, KEY_DOWN], "left": [KEY_A], "right": [KEY_D],
		"jump": [KEY_SPACE], "run": [KEY_SHIFT], "use": [KEY_E, KEY_F], "weapon1": [KEY_1],
		"weapon2": [KEY_2], "restart": [KEY_R], "attack": [KEY_CTRL],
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
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.6, 0.65, 0.95)
	moon.light_energy = 1.1
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-55, -35, 0)
	world.add_child(moon)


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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if state != "play":
		if event.is_action_pressed("attack") or event.is_action_pressed("restart") or event.is_action_pressed("use"):
			get_tree().reload_current_scene()
		return
	if event.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if player:
		player.handle_input(event)


# --------------------------------------------------------------------------------------------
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


func on_player_dead() -> void:
	state = "dead"
	hud.show_center("YOU HAVE FALLEN", "Click or press R to rise again")


func on_level_complete() -> void:
	if state != "play":
		return
	state = "won"
	play_sound("portal")
	var t := int(play_time)
	hud.show_center("THE ASHGATE IS BEHIND YOU",
		"Foes slain %d / %d     Secrets %d / %d     Time %d:%02d\n\nClick to play again" % [kills, total_enemies, secrets, total_secrets, t / 60, t % 60])
	player.frozen = true
