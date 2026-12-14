class_name Enemy
extends Actor
## Sprite-based monster with a small state machine.
## Sheet layout: 8 columns (move1 move2 attack1 attack2 pain die1 die2 corpse) x 8 rows, where row r
## shows the monster turned r*45 degrees from facing the viewer (death frames repeat in every row).

enum { IDLE, CHASE, ATTACK, PAIN, DEAD }

## melee: can hit when closer than "range".  proj: ranged projectile kind ("" = none).
## keep: ranged-only monsters back off when nearer than this.  lunge: pounces at the player.
## burst: explodes on death or when its melee attack lands, hurting everything around (monsters too).
## boss: shown on the HUD bar, three phases by health. slam: melee hits an area in front of it.
## volley: projectiles per ranged attack, fanned out. summon: minion kinds it raises from phase 2.
const TYPES := {
	"ghoul": {
		"tex": "ghoul", "px": 0.03, "hp": 60.0, "speed": 3.8, "melee": true, "range": 1.9,
		"dmg": Vector2(8, 14), "atk_time": 0.75, "hit_at": 0.4, "radius": 0.45, "height": 1.7,
		"sight": "ghoul_sight", "pain": "ghoul_pain", "death": "ghoul_death", "pain_chance": 0.7,
	},
	"wisp": {
		"tex": "wisp", "px": 0.027, "hp": 45.0, "speed": 3.2, "melee": false,
		"proj": "wispbolt", "proj_speed": 13.0, "shoot_range": 18.0, "shoot_snd": "cast", "keep": 6.0,
		"dmg": Vector2(10, 15), "atk_time": 0.9, "hit_at": 0.5, "radius": 0.45, "height": 1.6, "cool": Vector2(1.4, 2.8),
		"sight": "wisp_sight", "pain": "wisp_sight", "death": "wisp_death", "pain_chance": 0.5, "fly": true,
	},
	"warden": {
		"tex": "warden", "px": 0.032, "hp": 180.0, "speed": 2.9, "melee": true, "range": 2.4,
		"dmg": Vector2(16, 26), "atk_time": 1.05, "hit_at": 0.6, "radius": 0.6, "height": 2.5,
		"sight": "warden_sight", "pain": "hitwall", "death": "warden_death", "pain_chance": 0.25, "heavy": true,
	},
	"archer": {
		"tex": "archer", "px": 0.028, "hp": 50.0, "speed": 3.4, "melee": false,
		"proj": "arrow", "proj_speed": 22.0, "shoot_range": 24.0, "shoot_snd": "bow", "keep": 8.0,
		"dmg": Vector2(7, 12), "atk_time": 0.85, "hit_at": 0.6, "radius": 0.4, "height": 1.8, "cool": Vector2(1.0, 2.2),
		"sight": "bow", "pain": "hitwall", "death": "warden_death", "pain_chance": 0.6,
	},
	"spider": {
		"tex": "spider", "px": 0.03, "hp": 25.0, "speed": 6.0, "melee": true, "range": 1.5,
		"dmg": Vector2(4, 8), "atk_time": 0.45, "hit_at": 0.2, "radius": 0.45, "height": 0.9,
		"sight": "spider_sight", "pain": "spider_sight", "death": "spider_death", "pain_chance": 0.8, "lunge": true,
	},
	"brute": {
		"tex": "brute", "px": 0.03, "hp": 420.0, "speed": 2.6, "melee": true, "range": 2.9,
		"proj": "rock", "proj_speed": 15.0, "shoot_range": 20.0, "shoot_snd": "swing", "shoot_chance": 0.02,
		"pdmg": Vector2(14, 22), "cool": Vector2(2.0, 3.5),
		"dmg": Vector2(25, 38), "atk_time": 1.2, "hit_at": 0.7, "radius": 0.85, "height": 2.9,
		"sight": "brute_sight", "pain": "brute_pain", "death": "brute_death", "pain_chance": 0.12, "heavy": true,
	},
	"bloater": {
		"tex": "bloater", "px": 0.03, "hp": 70.0, "speed": 2.1, "melee": true, "range": 1.9,
		"dmg": Vector2(0, 0), "atk_time": 0.9, "hit_at": 0.55, "radius": 0.6, "height": 1.9,
		"sight": "bloater_sight", "pain": "ghoul_pain", "death": "bloater_death", "pain_chance": 0.35,
		"burst": {"radius": 3.5, "dmg": 48.0},
	},
	"king": {
		"tex": "king", "px": 0.034, "hp": 1800.0, "speed": 2.5, "melee": true, "range": 3.6,
		"proj": "kingfire", "proj_speed": 17.0, "shoot_range": 34.0, "shoot_snd": "cast", "shoot_chance": 0.04,
		"pdmg": Vector2(10, 16), "cool": Vector2(1.6, 2.6), "volley": 3,
		"dmg": Vector2(26, 34), "atk_time": 1.15, "hit_at": 0.65, "radius": 1.1, "height": 4.4,
		"sight": "king_sight", "pain": "king_pain", "death": "king_death", "pain_chance": 0.05, "heavy": true,
		"boss": true, "name": "THE CINDER KING", "slam": {"radius": 3.8, "reach": 2.2},
		"summon": ["ghoul", "spider"],
	},
}

var kind := "ghoul"
var cfg: Dictionary
var state := IDLE
var sprite: Sprite3D
var state_t := 0.0
var _think_t := 0.0
var _anim_t := 0.0
var _cooldown := 0.0
var _attack_done := false
var _attack_melee := true
var _knock := Vector3.ZERO
var _jump := 0.0
var _hover_phase := 0.0
var anim := 0              # column in the sheet
var facing := 0.0          # yaw the monster looks along: forward = (sin, 0, cos)
var _sees_now := false
var _burst_done := false
var max_hp := 0.0          # cfg.hp scaled by difficulty
var phase := 1             # bosses: 1 above 60% health, 2 below, 3 (enraged) below 25%
var _summon_t := 4.0
var minions: Array[Enemy] = []


func _ready() -> void:
	cfg = TYPES[kind]
	max_hp = cfg.hp * Settings.diff().hp
	health = max_hp
	add_to_group("enemies")
	collision_layer = 4
	collision_mask = 1 | 2 | 4
	floor_snap_length = 0.5
	var shape := CapsuleShape3D.new()
	shape.radius = cfg.radius
	shape.height = maxf(cfg.height, cfg.radius * 2.0 + 0.1)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = shape.height * 0.5
	add_child(cs)
	sprite = Sprite3D.new()
	sprite.texture = load("res://assets/sprites/%s.png" % cfg.tex)
	sprite.hframes = 8
	sprite.vframes = 8
	Level._sprite_defaults(sprite, cfg.px)
	var fh: float = sprite.texture.get_height() / 8.0
	sprite.position.y = fh * cfg.px * 0.5 - 0.06
	add_child(sprite)
	_hover_phase = randf() * TAU
	if cfg.get("boss", false):  # the boss carries his own ember glow, so he reads from across the hall
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.5, 0.2)
		glow.light_energy = 2.2
		glow.omni_range = 9.0
		glow.position = Vector3(0, cfg.height * 0.6, 0.8)
		add_child(glow)
	_think_t = randf() * 0.3
	facing = randi_range(0, 7) * PI / 4.0


func _physics_process(delta: float) -> void:
	var game := Game.inst
	if game == null or game.player == null:
		return
	var player := game.player
	state_t += delta
	_anim_t += delta
	_cooldown -= delta
	var to_player := player.global_position - global_position
	var flat := Vector3(to_player.x, 0, to_player.z)
	var dist := flat.length()
	var want := Vector3.ZERO

	match state:
		IDLE:
			anim = 0
			_think_t -= delta
			if _think_t <= 0.0:
				_think_t = 0.3
				if not player.dead and (dist < 3.5 or (dist < 26.0 and _sees(player))):
					_alert()
		CHASE:
			anim = int(_anim_t * (6.0 if kind == "spider" else 4.0)) % 2
			if phase >= 2 and cfg.has("summon"):
				_summon_t -= delta
				if _summon_t <= 0.0:
					_summon_t = 9.0 if phase == 2 else 6.5
					_summon()
			if cfg.get("lunge", false) and not is_on_floor():
				anim = 2
			if player.dead:
				state = IDLE
			else:
				var sees := _sees(player)
				_sees_now = sees
				var can_melee: bool = cfg.melee and dist < cfg.range
				var can_shoot: bool = cfg.get("proj", "") != "" and dist < cfg.get("shoot_range", 0.0) \
					and (not cfg.melee or dist > 4.0) and randf() < cfg.get("shoot_chance", 1.0)
				if sees and _cooldown <= 0.0 and (can_melee or can_shoot):
					_begin_attack(can_melee)
				else:
					var target := player.global_position
					if not sees:
						target = game.level.next_step(global_position)
					var dir := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
					if sees and dist < cfg.get("keep", 0.0):
						dir = -flat + flat.cross(Vector3.UP) * sin(_hover_phase + state_t)  # keep distance
					if dir.length() > 0.05:
						want = dir.normalized() * cfg.speed
					if cfg.get("lunge", false) and sees and dist > 2.2 and dist < 6.0 and _cooldown <= 0.0 \
							and is_on_floor() and randf() < 0.05:
						_knock = flat.normalized() * 9.0
						_jump = 5.0
						_cooldown = 0.5
						game.play_sound("spider_sight", global_position, -6.0, 0.3)
		ATTACK:
			anim = 2 if state_t < cfg.hit_at else 3
			if state_t >= cfg.hit_at and not _attack_done:
				_attack_done = true
				_do_attack(player, dist)
			if state_t >= cfg.atk_time:
				state = CHASE
				var cool: Vector2 = cfg.get("cool", Vector2(1.4, 2.8))
				_cooldown = (randf_range(0.2, 0.6) if _attack_melee else randf_range(cool.x, cool.y)) * Settings.diff().cool
		PAIN:
			anim = 4
			if state_t > 0.3:
				state = CHASE
		DEAD:
			if state_t < 0.14:
				anim = 5
			elif state_t < 0.3:
				anim = 6
			else:
				anim = 7

	# facing: look at the player while fighting or shooting, otherwise along the walk direction
	if state == ATTACK or state == PAIN or (state == CHASE and _sees_now and not cfg.melee):
		_turn_towards(atan2(flat.x, flat.z), delta)
	elif want.length() > 0.1:
		_turn_towards(atan2(want.x, want.z), delta)

	# movement
	_knock = _knock.move_toward(Vector3.ZERO, (6.0 if _jump > 0.0 or not is_on_floor() else 18.0) * delta)
	velocity.x = want.x + _knock.x
	velocity.z = want.z + _knock.z
	if cfg.get("fly", false) and state != DEAD:
		var floor_y := game.level.floor_h(game.level.world_to_cell(global_position))
		var target_y := floor_y + 0.7 + sin(Time.get_ticks_msec() * 0.003 + _hover_phase) * 0.2
		velocity.y = (target_y - global_position.y) * 3.0
		move_and_slide()
	else:
		if _jump > 0.0:
			velocity.y = _jump
			_jump = 0.0
		elif is_on_floor():
			velocity.y = -0.5
		else:
			velocity.y -= GRAVITY * delta
		step_move()


func _turn_towards(target_yaw: float, delta: float) -> void:
	facing = lerp_angle(facing, target_yaw, minf(1.0, 10.0 * delta))


## Pick the sheet row from the angle between where the monster faces and where the camera is.
func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var to_cam := cam.global_position - global_position
	var rel := wrapf(facing - atan2(to_cam.x, to_cam.z), -PI, PI)
	var row := posmod(roundi(rel / (PI / 4.0)), 8)
	sprite.frame = row * 8 + anim


func _sees(player: Player) -> bool:
	var eye := global_position + Vector3(0, cfg.height * 0.8, 0)
	return Game.inst.level.has_los(eye, player.cam.global_position)


func _alert() -> void:
	if state != IDLE:
		return
	state = CHASE
	state_t = 0.0
	Game.inst.play_sound(cfg.sight, global_position, 0.0 if kind in ["brute", "king"] else -2.0)
	if cfg.get("boss", false):
		Game.inst.on_boss_alert(self)


func _begin_attack(melee: bool) -> void:
	state = ATTACK
	state_t = 0.0
	_attack_done = false
	_attack_melee = melee


func _do_attack(player: Player, dist: float) -> void:
	if _attack_melee and cfg.has("burst"):
		_die()  # it bursts on the spot
		return
	if _attack_melee and cfg.has("slam"):
		var fwd := Vector3(sin(facing), 0, cos(facing))
		var at: Vector3 = global_position + fwd * float(cfg.slam.reach) + Vector3(0, 0.9, 0)
		Game.inst.play_sound("rock", at, 2.0)
		Effect.spawn("dust", at, 3, 3.0, 10.0)
		_radial(at, cfg.slam.radius, randf_range(cfg.dmg.x, cfg.dmg.y), 10.0)
		return
	if _attack_melee:
		Game.inst.play_sound("swing", global_position, -6.0)
		if dist < cfg.range + 0.6 and _sees(player):
			var push := (player.global_position - global_position).normalized() * (9.0 if kind == "brute" else 4.0)
			player.take_damage(randf_range(cfg.dmg.x, cfg.dmg.y), self, Vector3(push.x, 0, push.z))
		return
	var origin := global_position + Vector3(0, cfg.height * 0.8, 0)
	var aim := player.global_position + Vector3(0, 1.2, 0) - origin
	var speed: float = cfg.proj_speed
	var vel := aim.normalized() * speed
	var grav := Projectile.KINDS[cfg.proj].get("grav", 0.0) as float
	if grav > 0.0:
		vel.y += grav * (aim.length() / speed) * 0.5  # lob so it arcs onto the target
	var dmg: Vector2 = cfg.get("pdmg", cfg.dmg)
	Game.inst.play_sound(cfg.shoot_snd, origin, -4.0)
	var n: int = cfg.get("volley", 1) + (2 if phase == 3 else 0)
	for i in n:
		var a := (i - (n - 1) * 0.5) * 0.14
		var v := vel.rotated(Vector3.UP, a)
		Projectile.fire(self, origin + v.normalized() * (cfg.radius + 0.3), v, randf_range(dmg.x, dmg.y), cfg.proj)


func take_damage(amount: float, _from: Node = null, push := Vector3.ZERO) -> void:
	if state == DEAD:
		return
	health -= amount
	_knock += Vector3(push.x, 0, push.z) * (0.3 if cfg.get("heavy", false) else 1.0)
	if cfg.get("boss", false):
		Game.inst.hud.set_boss_health(maxf(health, 0.0) / max_hp)
		_check_phase()
	if health <= 0.0:
		_die()
		return
	if state == IDLE:
		_alert()
	if randf() < cfg.pain_chance:
		state = PAIN
		state_t = 0.0
		Game.inst.play_sound(cfg.pain, global_position, -4.0)


func _die() -> void:
	state = DEAD
	state_t = 0.0
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 1
	Game.inst.play_sound(cfg.death, global_position)
	Game.inst.on_enemy_killed()
	if cfg.has("burst"):
		get_tree().create_timer(0.12, false).timeout.connect(_burst)  # a beat later, so chains ripple
	if cfg.get("boss", false):
		Effect.spawn("explosion", global_position + Vector3(0, 2.0, 0), 3, 5.0, 8.0)
		Game.inst.on_boss_killed(self)
	if cfg.get("fly", false):
		cfg = cfg.duplicate()
		cfg.fly = false
		Effect.spawn("explosion", global_position + Vector3(0, 1.0, 0), 3, 1.2, 10.0)


## Radial fire damage with falloff; walls block it. Hurts the player and other monsters alike.
func _burst() -> void:
	if _burst_done or not is_inside_tree():
		return
	_burst_done = true
	var center := global_position + Vector3(0, 1.0, 0)
	Game.inst.play_sound("explode", center, 2.0)
	Effect.spawn("explosion", center, 3, 3.2, 10.0)
	_radial(center, cfg.burst.radius, cfg.burst.dmg, 7.0)


## Damages everything (player and monsters, never itself) within radius of center, with falloff.
func _radial(center: Vector3, radius: float, dmg: float, push_str: float) -> void:
	var lv := Game.inst.level
	var targets: Array = get_tree().get_nodes_in_group("enemies")
	targets.append(Game.inst.player)
	for t in targets:
		if t == self or (cfg.get("boss", false) and t is Enemy):
			continue  # a boss's sweep spares its own minions
		var tc: Vector3 = t.global_position + Vector3(0, 0.9, 0)
		var d := center.distance_to(tc)
		if d > radius or not lv.has_los(center, tc):
			continue
		var push := (tc - center).normalized() * push_str
		t.take_damage(dmg * (1.0 - 0.6 * d / radius), self, Vector3(push.x, 2.0, push.z))


## Difficulty changed mid-level: keep the same fraction of health under the new maximum.
func rescale_health(new_max: float) -> void:
	if state == DEAD:
		return
	health *= new_max / max_hp
	max_hp = new_max
	if cfg.get("boss", false) and state != IDLE:
		Game.inst.hud.set_boss_health(health / max_hp)


# ------------------------------------------------------------------------------- bosses
func _check_phase() -> void:
	var frac := health / max_hp
	var p := 3 if frac < 0.25 else (2 if frac < 0.6 else 1)
	if p <= phase or health <= 0.0:
		return
	phase = p
	Game.inst.play_sound(cfg.sight, global_position, 2.0, 0.0)
	if phase == 2:
		_summon_t = 1.0
		Game.inst.hud.message("%s calls up his dead!" % cfg.name, 3.0)
	else:
		cfg = cfg.duplicate()
		cfg.speed *= 1.5
		cfg.cool = cfg.cool * 0.55
		cfg.atk_time *= 0.8
		cfg.hit_at *= 0.8
		sprite.modulate = Color(1.35, 0.85, 0.75)
		Game.inst.hud.message("%s is ENRAGED!" % cfg.name, 3.0)
		Game.inst.hud.flash(Color(1.0, 0.3, 0.1, 0.25))


## Raises two minions out of the floor beside the boss (at most 6 alive at once).
func _summon() -> void:
	minions = minions.filter(func(m: Enemy) -> bool: return is_instance_valid(m) and m.state != DEAD)
	var lv := Game.inst.level
	var side := Vector3(cos(facing), 0, -sin(facing))
	for i in 2:
		if minions.size() >= 6:
			return
		var pos := global_position + side * (3.5 if i == 0 else -3.5) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		var c := lv.world_to_cell(pos)
		if lv.is_wall(c) or lv.is_door(c):
			continue
		var m := Enemy.new()
		m.kind = cfg.summon[randi() % cfg.summon.size()]
		lv.add_child(m)
		m.global_position = Vector3(pos.x, lv.floor_h(c) + 0.05, pos.z)
		m._alert.call_deferred()
		minions.append(m)
		Game.inst.total_enemies += 1
		Effect.spawn("explosion", m.global_position + Vector3(0, 0.8, 0), 3, 1.8, 10.0)
	Game.inst.play_sound("portal", global_position, -6.0, 0.2)
