extends SceneTree
## Headless smoke test of the level progression: godot --headless --path . -s tools/test_flow.gd

const SAVE := "user://test_save.cfg"


func _initialize() -> void:
	Game.save_path = SAVE  # never touch the player's real save
	Settings.load_settings()
	Settings.difficulty = 1  # test on Normal, whatever the player chose
	DirAccess.remove_absolute(SAVE)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _check(cond: bool, what: String) -> void:
	print(("PASS " if cond else "FAIL ") + what)


func _run() -> void:
	await _wait(10)
	var g: Game = Game.inst
	var p: Player = g.player
	var lv: Level = g.level
	p.god = true
	# 8-direction sprites: row depends on monster facing vs camera position
	var probe: Enemy = get_nodes_in_group("enemies")[0]
	probe.set_physics_process(false)
	probe.global_position = p.global_position + Vector3(0, 0, -6)  # straight ahead of the player
	await _wait(2)
	var to_cam := p.cam.global_position - probe.global_position
	var cam_yaw := atan2(to_cam.x, to_cam.z)
	var rows := {}
	for k in [0, 2, 4, 6]:
		probe.facing = cam_yaw + k * PI / 4.0
		probe.anim = 0
		probe._process(0.0)
		rows[k] = probe.sprite.frame / 8
	_check(rows[0] == 0 and rows[4] == 4, "facing the camera shows the front, facing away the back (%s)" % rows)
	_check(rows[2] == 2 and rows[6] == 6, "turned sideways shows the side rows (%s)" % rows)
	var counts := {}
	for e in get_nodes_in_group("enemies"):
		counts[e.kind] = counts.get(e.kind, 0) + 1
		e.queue_free()  # keep the test deterministic
	print("enemies: ", counts)
	await _wait(2)
	# mouselook
	Settings.sensitivity = 1.0
	Settings.invert_y = false
	var yaw0 := p.yaw
	p.look(Vector2(100, 0))
	_check(p.yaw < yaw0, "moving the mouse right turns right")
	p.look(Vector2(0, -100))
	_check(p.pitch > 0.0, "moving the mouse up looks up")
	p.look(Vector2(0, -100000))
	_check(is_equal_approx(p.pitch, deg_to_rad(89)), "pitch clamps at 89 degrees")
	Settings.invert_y = true
	var pitch0 := p.pitch
	p.look(Vector2(0, -200))
	_check(p.pitch < pitch0, "invert Y flips vertical look")
	Settings.invert_y = false
	p.pitch = 0.0
	g.pause_menu.open()
	_check(paused and g.pause_menu.is_open(), "pause menu pauses the game")
	g.pause_menu.close()
	_check(not paused, "closing the menu resumes")
	var locked: Door = lv.doors[Vector2i(38, 27)]
	locked.use(p)
	await _wait(5)
	_check(not locked.is_open, "iron door stays shut without key")
	p.global_position = lv.cell_center(Vector2i(30, 3)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(p.has_key, "picked up iron key")
	locked.use(p)
	await _wait(60)
	_check(locked.is_open, "iron door opens with key")
	var gate: Door = lv.doors[Vector2i(10, 17)]
	gate.use(p)
	await _wait(30)
	_check(not gate.is_open, "portcullis ignores direct use")
	for c in lv.get_children():
		if c is Lever:
			c.use(p)
	await _wait(60)
	_check(gate.is_open, "lever raises portcullis")
	p.global_position = lv.cell_center(Vector2i(3, 19)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(p.has_staff, "picked up ember staff")
	_check(g.total_secrets == 3, "level has 3 secrets (found %d)" % g.total_secrets)
	for z in [Vector2i(2, 17), Vector2i(38, 33), Vector2i(22, 4)]:
		lv.doors[z].use(p)
	await _wait(80)
	_check(lv.doors[Vector2i(2, 17)].is_open and lv.doors[Vector2i(22, 4)].is_open, "secret walls slide open")
	for c in [Vector2i(2, 14), Vector2i(2, 12), Vector2i(40, 34), Vector2i(20, 4), Vector2i(16, 4)]:
		p.global_position = lv.cell_center(c) + Vector3(0, 0.3, 0)
		await _wait(15)
	_check(g.secrets == 3, "all secrets counted (%d)" % g.secrets)
	_check(p.health > 100.0, "soul orb overheals (%d)" % p.health)
	var kinds := {}
	for k in ["archer", "spider", "brute"]:
		kinds[k] = 0
	p.global_position = lv.cell_center(Vector2i(10, 9)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(g.state == "won", "portal completes the level")
	_check(g.has_next_level(), "level 1 leads to another level")
	await _level2(g)
	await _finish()


## Frees the game and lets its sound players stop before quitting, so nothing leaks at exit.
func _finish() -> void:
	for n in root.find_children("*", "AudioStreamPlayer", true, false) + root.find_children("*", "AudioStreamPlayer3D", true, false):
		n.stop()
	if is_instance_valid(Game.inst):
		Game.inst.queue_free()
	await _wait(5)
	quit()


## Advances the campaign the way the end screen does, rebuilds the game and plays level 2.
func _level2(g1: Game) -> void:
	var hp := g1.player.health
	g1.advance()
	g1.queue_free()
	await _wait(2)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _wait(10)
	var g: Game = Game.inst
	var p: Player = g.player
	var lv: Level = g.level
	p.god = true
	_check(Game.level_index == 1 and g.info.title == "THE CINDER ABBEY", "second level loads")
	_check(p.has_staff and is_equal_approx(p.health, hp) and not p.has_key, "staff and health carry over, key does not")
	var counts := {}
	for e in get_nodes_in_group("enemies"):
		counts[e.kind] = counts.get(e.kind, 0) + 1
		e.queue_free()
	print("level 2 enemies: ", counts)
	_check(counts.size() == 6, "level 2 has every enemy type")
	await _wait(2)
	await _thornbow_and_bloater(g)
	var locked: Door = lv.doors[Vector2i(36, 20)]
	locked.use(p)
	await _wait(5)
	_check(not locked.is_open, "undercroft door stays shut without key")
	lv.doors[Vector2i(14, 20)].use(p)
	await _wait(60)
	_check(lv.doors[Vector2i(14, 20)].is_open, "scriptorium door opens")
	p.global_position = lv.cell_center(Vector2i(3, 16)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(p.has_key, "picked up the abbey's iron key")
	locked.use(p)
	await _wait(60)
	_check(locked.is_open, "undercroft door opens with key")
	var gate: Door = lv.doors[Vector2i(25, 12)]
	for c in lv.get_children():
		if c is Lever:
			c.use(p)
	await _wait(60)
	_check(gate.is_open, "undercroft lever raises the sanctum gate")
	_check(g.total_secrets == 3, "level 2 has 3 secrets (found %d)" % g.total_secrets)
	for z in [Vector2i(15, 35), Vector2i(8, 14), Vector2i(48, 27)]:
		lv.doors[z].use(p)
	await _wait(80)
	for c in [Vector2i(12, 35), Vector2i(8, 12), Vector2i(50, 27)]:
		p.global_position = lv.cell_center(c) + Vector3(0, 0.3, 0)
		await _wait(15)
	_check(g.secrets == 3, "all level 2 secrets counted (%d)" % g.secrets)
	p.global_position = lv.cell_center(Vector2i(25, 4)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(g.state == "won" and g.has_next_level(), "abbey portal leads on to the third level")
	var music_ok := g.music.playing and (g.music.stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
	_check(music_ok and (g.music.stream as AudioStreamWAV).resource_path.ends_with("music2.wav"), "level 2 plays its own looping music")
	await _level3(g)


## Level 3, The Hollow Spire: thornbow on the bridge, key in the barracks, lever atop the spire stair.
func _level3(g2: Game) -> void:
	g2.advance()
	g2.queue_free()
	await _wait(2)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _wait(10)
	var g: Game = Game.inst
	var p: Player = g.player
	var lv: Level = g.level
	p.god = true
	_check(Game.level_index == 2 and g.info.title == "THE HOLLOW SPIRE", "third level loads")
	_check(p.has_staff and p.has_bow, "staff and thornbow carry over into level 3")
	_check((g.music.stream as AudioStreamWAV).resource_path.ends_with("music3.wav"), "level 3 plays its own music")
	var counts := {}
	for e in get_nodes_in_group("enemies"):
		counts[e.kind] = counts.get(e.kind, 0) + 1
		e.queue_free()
	print("level 3 enemies: ", counts)
	_check(counts.size() == 7, "level 3 has all seven enemy types, bloaters included")
	await _wait(2)
	var bow_on_bridge := false
	for c in lv.get_children():
		if c is Pickup and c.kind == "bow":
			bow_on_bridge = true
	_check(bow_on_bridge, "the thornbow lies on the chasm bridge")
	lv.doors[Vector2i(27, 32)].use(p)
	var locked: Door = lv.doors[Vector2i(38, 26)]
	locked.use(p)
	await _wait(5)
	_check(not locked.is_open, "cistern door stays shut without key")
	lv.doors[Vector2i(16, 26)].use(p)
	await _wait(60)
	p.global_position = lv.cell_center(Vector2i(3, 19)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(p.has_key, "picked up the garrison's iron key in the barracks")
	locked.use(p)
	await _wait(60)
	_check(locked.is_open, "cistern door opens with key")
	var gate: Door = lv.doors[Vector2i(27, 20)]
	_check(not gate.is_open, "beacon hall gate is shut")
	for c in lv.get_children():
		if c is Lever:
			c.use(p)
	await _wait(60)
	_check(gate.is_open, "the lever atop the spire raises the beacon hall gate")
	_check(g.total_secrets == 3, "level 3 has 3 secrets (found %d)" % g.total_secrets)
	for z in [Vector2i(13, 38), Vector2i(7, 18), Vector2i(18, 10)]:
		lv.doors[z].use(p)
	await _wait(80)
	for c in [Vector2i(10, 38), Vector2i(7, 15), Vector2i(14, 10)]:
		p.global_position = lv.cell_center(c) + Vector3(0, 0.3, 0)
		await _wait(15)
	_check(g.secrets == 3, "all level 3 secrets counted (%d)" % g.secrets)
	p.global_position = lv.cell_center(Vector2i(27, 6)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(g.state == "won" and g.has_next_level(), "the beacon portal leads on to the fourth level")
	await _level4(g)


## Level 4, The Ember Throne: key in the ossuary, lever in the forge, then the Cinder King.
func _level4(g3: Game) -> void:
	g3.advance()
	g3.queue_free()
	await _wait(2)
	root.add_child(load("res://scenes/main.tscn").instantiate())
	await _wait(10)
	var g: Game = Game.inst
	var p: Player = g.player
	var lv: Level = g.level
	p.god = true
	_check(Game.level_index == 3 and g.info.title == "THE EMBER THRONE", "fourth level loads")
	var king: Enemy = null
	var counts := {}
	for e in get_nodes_in_group("enemies"):
		counts[e.kind] = counts.get(e.kind, 0) + 1
		if e.kind == "king":
			king = e
		else:
			e.queue_free()
	print("level 4 enemies: ", counts)
	_check(counts.get("king", 0) == 1, "the Cinder King waits in the throne hall")
	_check(not lv.has_node("Portal") and lv.get_children().all(func(c: Node) -> bool: return not c is Portal), "no exit until the king is dead")
	await _wait(2)
	var locked: Door = lv.doors[Vector2i(34, 30)]
	locked.use(p)
	await _wait(5)
	_check(not locked.is_open, "forge door stays shut without key")
	lv.doors[Vector2i(16, 30)].use(p)
	await _wait(60)
	p.global_position = lv.cell_center(Vector2i(3, 25)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(p.has_key, "picked up the iron key in the ossuary")
	locked.use(p)
	await _wait(60)
	_check(locked.is_open, "forge door opens with key")
	var gate: Door = lv.doors[Vector2i(25, 24)]
	for c in lv.get_children():
		if c is Lever:
			c.use(p)
	await _wait(60)
	_check(gate.is_open, "the forge lever raises the throne hall gate")
	_check(g.total_secrets == 3, "level 4 has 3 secrets (found %d)" % g.total_secrets)
	for z in [Vector2i(39, 41), Vector2i(7, 36), Vector2i(48, 30)]:
		lv.doors[z].use(p)
	await _wait(80)
	for c in [Vector2i(42, 41), Vector2i(7, 40), Vector2i(50, 30)]:
		p.global_position = lv.cell_center(c) + Vector3(0, 0.3, 0)
		await _wait(15)
	_check(g.secrets == 3, "all level 4 secrets counted (%d)" % g.secrets)

	# the boss fight
	p.global_position = lv.cell_center(Vector2i(25, 20)) + Vector3(0, 0.3, 0)
	await _wait(30)
	_check(king.state != Enemy.IDLE and g.hud.boss_box.visible, "the king notices the player and his health bar appears")
	_check((g.music.stream as AudioStreamWAV).resource_path.ends_with("music_boss.wav"), "the boss music starts")
	king.take_damage(king.max_hp * 0.45, p)
	_check(king.phase == 2, "below 60%% health the king enters phase 2 (phase %d)" % king.phase)
	var before := get_nodes_in_group("enemies").size()
	king._summon()
	await _wait(3)
	_check(get_nodes_in_group("enemies").size() > before and g.total_enemies > 36, "in phase 2 he raises minions")
	var speed: float = king.cfg.speed
	king.take_damage(king.max_hp * 0.35, p)
	_check(king.phase == 3 and king.cfg.speed > speed, "below 25% he is enraged and faster")
	_check(Enemy.TYPES.king.speed == speed, "enraging changes only this king, not the type")
	var mid := g.hud.boss_fill.size.x
	king.take_damage(9999.0, p)
	await _wait(5)
	_check(king.state == Enemy.DEAD and not g.hud.boss_box.visible, "the king falls and his bar disappears")
	_check(mid > 0.0 and g.state == "play", "killing the king does not end the level by itself")
	var portal: Portal = null
	for c in lv.get_children():
		if c is Portal:
			portal = c
	_check(portal != null and lv.world_to_cell(portal.global_position) == Vector2i(25, 4), "the exit opens on the throne dais")
	p.global_position = lv.cell_center(Vector2i(25, 4)) + Vector3(0, 0.3, 0)
	await _wait(20)
	_check(g.state == "won" and not g.has_next_level(), "the throne portal ends the campaign")
	g.advance()
	_check(Game.level_index == 0 and Game.carry.is_empty(), "finishing the campaign starts over")
	# the save still holds level 4 (the scene was not reloaded): a fresh launch resumes there
	Game._save_loaded = false
	Game._load_save()
	_check(Game.level_index == 3 and Game.carry.get("has_bow", false), "a new launch resumes at the saved level")
	Game.new_campaign()
	_check(Game.level_index == 0 and not FileAccess.file_exists(SAVE), "new campaign wipes the save")
	_check(Game.cheat_level("wasdvigil4") == 4 and Game.cheat_level("vigil2") == 2, "typing vigil<N> warps to level N")
	_check(Game.cheat_level("vigil") == 0 and Game.cheat_level("vigil9") == 0, "incomplete or unknown warp codes do nothing")


## Runs in the emptied cloister of level 2: the thornbow's fan of bolts and the bloater's burst.
func _thornbow_and_bloater(g: Game) -> void:
	var p := g.player
	var lv := g.level
	var start := p.global_position
	p.give("bow")
	_check(p.weapon == 2 and 2 in p.owned_weapons(), "picking up the thornbow wields it")
	var mana := p.mana
	p._start_attack()
	await _wait(4)
	var bolts := 0
	for n in g.world.get_children():
		if n is Projectile and n.kind == "thorn":
			bolts += 1
	_check(bolts == 3 and p.mana == mana - Player.BOW_COST, "a thornbow shot looses 3 bolts for %d mana (%d bolts)" % [Player.BOW_COST, bolts])
	await _wait(50)
	p._cycle(1)
	_check(p.weapon == 0, "the mouse wheel cycles past the last weapon back to the mace")
	_check(p.snapshot().get("has_bow", false), "the thornbow carries over between levels")

	p.god = false
	p.health = 100.0
	var b := _spawn(lv, "bloater", start + Vector3(0, 0, -2.5))
	var gh := _spawn(lv, "ghoul", start + Vector3(1.5, 0, -4.0))
	await _wait(2)
	b.set_physics_process(false)
	gh.set_physics_process(false)
	b.take_damage(999.0, p)
	await _wait(25)
	_check(b._burst_done, "a slain bloater bursts")
	_check(p.health < 100.0, "the burst hurts the player nearby (health %d)" % p.health)
	_check(gh.health < 60.0, "the burst hurts other monsters too (ghoul %d)" % gh.health)
	p.god = true
	p.health = 100.0
	gh.queue_free()
	var b2 := _spawn(lv, "bloater", start + Vector3(0, 0, -3.0))
	for i in 200:
		await physics_frame
		if b2._burst_done:
			break
	_check(b2._burst_done and b2.state == Enemy.DEAD, "a bloater that reaches the player bursts by itself")
	p.global_position = start
	await _difficulty(g)


## Hard makes monsters tougher and hits harder; switching mid-level rescales living monsters.
func _difficulty(g: Game) -> void:
	var p := g.player
	p.god = false
	p.health = 100.0
	p.take_damage(10.0)
	var normal_hit := 100.0 - p.health
	Settings.difficulty = 2
	p.health = 100.0
	p.take_damage(10.0)
	_check(is_equal_approx(100.0 - p.health, normal_hit * 1.5), "Hard: the player takes 1.5x damage")
	var gh := _spawn(g.level, "ghoul", p.global_position + Vector3(0, 0, -6))
	await _wait(2)
	gh.set_physics_process(false)
	_check(is_equal_approx(gh.max_hp, 60.0 * 1.3), "Hard: monsters have 1.3x health (%d)" % gh.max_hp)
	gh.health = gh.max_hp * 0.5
	Settings.difficulty = 0
	g.apply_difficulty()
	_check(is_equal_approx(gh.max_hp, 60.0 * 0.75) and is_equal_approx(gh.health, gh.max_hp * 0.5), "switching to Easy rescales living monsters, keeping their wounds")
	p.health = 100.0
	p.take_damage(10.0)
	_check(is_equal_approx(100.0 - p.health, normal_hit * 0.5), "Easy: the player takes half damage")
	Settings.difficulty = 1
	gh.queue_free()
	p.health = 100.0
	p.god = true


func _spawn(lv: Level, kind: String, pos: Vector3) -> Enemy:
	var e := Enemy.new()
	e.kind = kind
	lv.add_child(e)
	e.global_position = pos
	return e
