class_name Player
extends Actor
## The Warden of the Gate: a heavy melee fighter with an iron mace, an ember staff and a thornbow.

const WALK := 6.5
const RUN := 10.0
const JUMP := 7.0
const EYE := 1.55
const MAX_HEALTH := 100.0
const MAX_OVERHEAL := 150.0
const MAX_MANA := 200
const STAFF_COST := 3
const BOW_COST := 5
const WEAPON_NAMES := ["IRON MACE", "EMBER STAFF", "THORNBOW"]

var yaw := 0.0
var pitch := 0.0
var head: Node3D
var cam: Camera3D
var mana := 0
var has_key := false
var has_staff := false
var has_bow := false
var weapon := 0          # 0 = mace, 1 = ember staff, 2 = thornbow
var attack_t := -1.0     # time since attack started, < 0 when idle
var _hit_done := false
var bob_t := 0.0
var dead := false
var frozen := false
var god := false
var _mace_tex: Texture2D
var _staff_tex: Texture2D
var _bow_tex: Texture2D


func _ready() -> void:
	health = MAX_HEALTH
	collision_layer = 2
	collision_mask = 1 | 4
	floor_snap_length = 0.5
	floor_max_angle = deg_to_rad(50)
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.7
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = 0.85
	add_child(cs)
	head = Node3D.new()
	head.position.y = EYE
	add_child(head)
	cam = Camera3D.new()
	cam.fov = Settings.fov
	cam.near = 0.05
	cam.current = true
	head.add_child(cam)
	_mace_tex = load("res://assets/sprites/w_mace.png")
	_staff_tex = load("res://assets/sprites/w_staff.png")
	_bow_tex = load("res://assets/sprites/w_bow.png")
	_update_hud()


func handle_input(event: InputEvent) -> void:
	if dead or frozen:
		return
	if event.is_action_pressed("use"):
		_use()
	elif event.is_action_pressed("weapon1"):
		_switch(0)
	elif event.is_action_pressed("weapon2"):
		_switch(1)
	elif event.is_action_pressed("weapon3"):
		_switch(2)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cycle(-1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cycle(1)


func owned_weapons() -> Array[int]:
	var w: Array[int] = [0]
	if has_staff:
		w.append(1)
	if has_bow:
		w.append(2)
	return w


func _cycle(step: int) -> void:
	var w := owned_weapons()
	_switch(w[posmod(w.find(weapon) + step, w.size())])


## Standard mouselook: yaw from horizontal motion, pitch from vertical, clamped just short of
## straight up/down. Uses screen_relative so the low-res 3D viewport doesn't scale the motion.
func look(motion: Vector2) -> void:
	if dead or frozen:
		return
	var s := Settings.BASE_SENS * Settings.sensitivity
	yaw = wrapf(yaw - motion.x * s, -PI, PI)
	var dy := motion.y * s * (-1.0 if Settings.invert_y else 1.0)
	pitch = clampf(pitch - dy, deg_to_rad(-89), deg_to_rad(89))
	rotation.y = yaw
	head.rotation.x = pitch


func _switch(wp: int) -> void:
	if attack_t >= 0.0 or wp == weapon:
		return
	if wp == 1 and not has_staff:
		Game.inst.hud.message("You have no staff yet.")
		return
	if wp == 2 and not has_bow:
		Game.inst.hud.message("You have no thornbow yet.")
		return
	weapon = wp
	_update_hud()


func _physics_process(delta: float) -> void:
	rotation.y = yaw
	head.rotation.x = pitch
	if dead:
		velocity.x = move_toward(velocity.x, 0, 20 * delta)
		velocity.z = move_toward(velocity.z, 0, 20 * delta)
		velocity.y -= GRAVITY * delta
		move_and_slide()
		return

	var input := Vector2.ZERO
	if not frozen:
		input = Input.get_vector("left", "right", "forward", "back")
	var speed := RUN if Input.is_action_pressed("run") else WALK
	if global_position.y < -0.15:
		speed *= 0.6  # wading through water
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var accel := 50.0 if is_on_floor() else 12.0
	velocity.x = move_toward(velocity.x, dir.x * speed, accel * delta)
	velocity.z = move_toward(velocity.z, dir.z * speed, accel * delta)
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and not frozen:
			velocity.y = JUMP
	else:
		velocity.y -= GRAVITY * delta
	step_move()

	# view bob
	var hspeed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and hspeed > 0.5:
		bob_t += delta * hspeed * 1.6
	var bob := sin(bob_t) * 0.06 * clampf(hspeed / WALK, 0, 1)
	head.position.y = lerpf(head.position.y, EYE + bob, 0.5)

	# attacking
	if not frozen and Input.is_action_pressed("attack") and attack_t < 0.0:
		_start_attack()
	if attack_t >= 0.0:
		attack_t += delta
		_tick_attack()
	_update_weapon_sprite(hspeed)


# ------------------------------------------------------------------------------- weapons
func _start_attack() -> void:
	if weapon > 0 and mana < [0, STAFF_COST, BOW_COST][weapon]:
		Game.inst.hud.message("Your %s is spent. Find more mana." % ["", "staff's ember", "thornbow"][weapon])
		weapon = 0
		_update_hud()
		return
	attack_t = 0.0
	_hit_done = false
	if weapon == 0:
		Game.inst.play_sound("swing", null, -4.0)


func _tick_attack() -> void:
	if weapon == 0:
		if attack_t >= 0.17 and not _hit_done:
			_hit_done = true
			_mace_hit()
		if attack_t >= 0.55:
			attack_t = -1.0
	elif weapon == 1:
		if attack_t >= 0.06 and not _hit_done:
			_hit_done = true
			_cast()
		if attack_t >= 0.42:
			attack_t = -1.0
	else:
		if attack_t >= 0.05 and not _hit_done:
			_hit_done = true
			_shoot_bow()
		if attack_t >= 0.7:
			attack_t = -1.0


func _mace_hit() -> void:
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var best: Enemy = null
	var best_d := 2.7
	for e in get_tree().get_nodes_in_group("enemies"):
		var en := e as Enemy
		if en.state == Enemy.DEAD:
			continue
		var target := en.global_position + Vector3(0, en.cfg.height * 0.5, 0)
		var to := target - origin
		var flat := Vector2(to.x, to.z)
		var d: float = flat.length() - en.cfg.radius
		if d > best_d:
			continue
		var ang := Vector2(fwd.x, fwd.z).normalized().angle_to(flat.normalized())
		if absf(ang) > deg_to_rad(45):
			continue
		if not Game.inst.level.has_los(origin, target):
			continue
		best = en
		best_d = d
	if best:
		var dmg := randf_range(30, 48)
		best.take_damage(dmg, self, (best.global_position - global_position).normalized() * 5.0)
		Game.inst.play_sound("hit", best.global_position)
		Effect.spawn("blood", best.global_position + Vector3(0, best.cfg.height * 0.6, 0) - fwd * 0.3, 2, 0.6, 12.0)
		return
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 2.3, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if not hit.is_empty():
		Game.inst.play_sound("hitwall", hit.position, -6.0)


func _cast() -> void:
	mana -= STAFF_COST
	_update_hud()
	Game.inst.play_sound("cast", null, -3.0)
	var fwd := -cam.global_transform.basis.z
	var origin := cam.global_position + fwd * 0.5 - cam.global_transform.basis.y * 0.15
	Projectile.fire(self, origin, fwd * 24.0, randf_range(20, 30), "fireball")


## Thornbow: a fan of three thorn bolts, aimed where the camera looks.
func _shoot_bow() -> void:
	mana -= BOW_COST
	_update_hud()
	Game.inst.play_sound("bow", null, -2.0)
	var fwd := -cam.global_transform.basis.z
	var up := cam.global_transform.basis.y
	var origin := cam.global_position + fwd * 0.5 - up * 0.2
	for a in [-0.07, 0.0, 0.07]:
		Projectile.fire(self, origin, fwd.rotated(up, a) * 34.0, randf_range(14, 20), "thorn")


func _update_weapon_sprite(hspeed: float) -> void:
	var frame := 0
	if weapon == 0 and attack_t >= 0.0:
		if attack_t < 0.12:
			frame = 1
		elif attack_t < 0.24:
			frame = 2
		elif attack_t < 0.4:
			frame = 3
	elif weapon == 1 and attack_t >= 0.0:
		frame = 1 if attack_t < 0.18 else (2 if attack_t < 0.32 else 0)
	elif weapon == 2 and attack_t >= 0.0:
		frame = 1 if attack_t < 0.15 else (2 if attack_t < 0.55 else 0)
	var amt := clampf(hspeed / WALK, 0, 1) if attack_t < 0.0 else 0.0
	var bob := Vector2(cos(bob_t * 0.5) * 14.0, absf(sin(bob_t * 0.5)) * 10.0) * amt
	Game.inst.hud.set_weapon([_mace_tex, _staff_tex, _bow_tex][weapon], frame, bob)


# ------------------------------------------------------------------------------- interaction
func _use() -> void:
	var origin := cam.global_position
	var fwd := -cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 2.8, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var col: Object = hit.collider
	if col and col.has_method("use"):
		col.use(self)


func take_damage(amount: float, _from: Node = null, push := Vector3.ZERO) -> void:
	if dead or frozen:
		return
	amount *= Settings.diff().taken
	if god:
		amount = 0.0
	health -= amount
	velocity += push
	Game.inst.hud.flash(Color(0.8, 0.0, 0.0, 0.45))
	if health <= 0.0:
		health = 0.0
		dead = true
		Game.inst.play_sound("player_death")
		var tw := create_tween()
		tw.tween_property(head, "position:y", 0.3, 0.6).set_trans(Tween.TRANS_BOUNCE)
		tw.parallel().tween_property(head, "rotation:z", 0.5, 0.6)
		Game.inst.hud.hide_weapon()
		Game.inst.on_player_dead()
	else:
		Game.inst.play_sound("player_pain", null, -2.0)
	_update_hud()


func give(kind: String) -> bool:
	match kind:
		"health":
			if health >= MAX_HEALTH:
				return false
			health = minf(MAX_HEALTH, health + 25)
			Game.inst.hud.message("Quartz flask: +25 health")
		"soulorb":
			if health >= MAX_OVERHEAL:
				return false
			health = minf(MAX_OVERHEAL, health + 50)
			Game.inst.hud.message("SOUL ORB: +50 health")
		"mana":
			if mana >= MAX_MANA:
				return false
			mana = mini(MAX_MANA, mana + 40)
			Game.inst.hud.message("Ember shard: +40 mana")
		"key":
			has_key = true
			Game.inst.hud.message("You found the IRON KEY!")
		"staff":
			has_staff = true
			mana = maxi(mana, 40)
			weapon = 1
			attack_t = -1.0
			Game.inst.hud.message("EMBER STAFF! Press 2 to wield it, 1 for the mace.")
		"bow":
			has_bow = true
			mana = maxi(mana, 40)
			weapon = 2
			attack_t = -1.0
			Game.inst.hud.message("THORNBOW! Press 3 to wield it: three bolts a shot, 5 mana.")
	_update_hud()
	return true


## What carries over to the next level (the key does not: every level has its own lock).
func snapshot() -> Dictionary:
	return {"health": health, "mana": mana, "has_staff": has_staff, "has_bow": has_bow, "weapon": weapon}


func restore(d: Dictionary) -> void:
	health = d.get("health", health)
	mana = d.get("mana", mana)
	has_staff = d.get("has_staff", has_staff)
	has_bow = d.get("has_bow", has_bow)
	weapon = d.get("weapon", 2 if has_bow else (1 if has_staff else 0))
	if not weapon in owned_weapons():
		weapon = 0
	_update_hud()


func _update_hud() -> void:
	if Game.inst and Game.inst.hud:
		Game.inst.hud.set_stats(int(ceil(health)), mana, has_key, WEAPON_NAMES[weapon])
