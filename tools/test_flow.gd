extends SceneTree
## Headless smoke test of the level progression: godot --headless --path . -s tools/test_flow.gd

func _initialize() -> void:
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
	quit()
