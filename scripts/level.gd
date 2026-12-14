class_name Level
extends Node3D
## Builds the level from an ASCII grid: geometry, collision, doors, entities and a
## flow field used by monsters to path towards the player.

const CELL := 2.0
const OUT_WALL_H := 8.0
const DOOR_H := 3.5
const WATER_DEPTH := 0.35
const INF_H := 1000.0

const WALL_TEX := {"#": "wall_castle", "B": "wall_blocks", "M": "wall_mossy", "T": "wall_tile", "R": "wall_rock"}
const FLOOR_TEX := {".": "floor_stone", ",": "floor_cobble", "_": "floor_wood", "~": "floor_stone"}
const FLOOR_CHARS := ".,_~"
const DOOR_CHARS := "DLGZ"  # Z = secret wall

const DIRS := [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]

var w := 0
var h := 0
var cells: Array[String] = []        # one char per cell: wall / floor / door
var floor_char := PackedStringArray()
var region := PackedInt32Array()
var region_props := {}
var regions: Array = []           ## per-level region settings (see Levels)
var doors := {}                       # Vector2i -> Door
var flow := PackedInt32Array()
var player_spawn := Vector3.ZERO
var boss_portal_cell := Vector2i(-1, -1)  ## Y: where the exit opens once the boss is dead
var mats := {}
var water_mat: StandardMaterial3D
var _flow_timer := 0.0
var _col_faces := PackedVector3Array()


# ----------------------------------------------------------------------------- helpers
func idx(c: Vector2i) -> int:
	return c.y * w + c.x


func ch(c: Vector2i) -> String:
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return "R"
	return cells[c.y][c.x]


func is_wall(c: Vector2i) -> bool:
	return WALL_TEX.has(ch(c))


func is_door(c: Vector2i) -> bool:
	return DOOR_CHARS.contains(ch(c))


func floor_h(c: Vector2i) -> float:
	if is_wall(c):
		return 0.0
	return -WATER_DEPTH if floor_char[idx(c)] == "~" else 0.0


func is_outdoor(c: Vector2i) -> bool:
	if is_wall(c) or is_door(c):
		return false
	return region_props.get(region[idx(c)], {}).get("outdoor", false)


func cell_top(c: Vector2i) -> float:
	if is_door(c):
		return DOOR_H
	var p: Dictionary = region_props.get(region[idx(c)], {})
	if p.get("outdoor", false):
		return OUT_WALL_H
	return p.get("ceil", 4.0)


func cell_center(c: Vector2i) -> Vector3:
	return Vector3((c.x + 0.5) * CELL, floor_h(c), (c.y + 0.5) * CELL)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func mat(tex_name: String) -> StandardMaterial3D:
	if not mats.has(tex_name):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/textures/%s.png" % tex_name)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 1.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats[tex_name] = m
	return mats[tex_name]


# ----------------------------------------------------------------------------- build
func build(path: String) -> void:
	var txt := FileAccess.get_file_as_string(path)
	var lines := txt.replace("\r", "").strip_edges().split("\n")
	h = lines.size()
	for l in lines:
		w = maxi(w, l.length())
	var entities := []
	for y in h:
		var row: String = lines[y].rpad(w, "R")
		var out := ""
		for x in w:
			var c := row[x]
			if WALL_TEX.has(c) or FLOOR_CHARS.contains(c) or DOOR_CHARS.contains(c):
				out += c
			else:
				entities.append({"ch": c, "cell": Vector2i(x, y)})
				out += "?"
		cells.append(out)
	_resolve_floors()
	_find_regions()
	_build_geometry()
	_spawn_doors()
	for e in entities:
		_spawn_entity(e.ch, e.cell)
	flow.resize(w * h)
	flow.fill(-1)


func _resolve_floors() -> void:
	floor_char.resize(w * h)
	for y in h:
		for x in w:
			var c := cells[y][x]
			floor_char[y * w + x] = c if FLOOR_CHARS.contains(c) else ""
	# entity cells and doors inherit the most common neighbouring floor
	var changed := true
	while changed:
		changed = false
		for y in h:
			for x in w:
				var c := cells[y][x]
				if (c == "?" or DOOR_CHARS.contains(c)) and floor_char[y * w + x] == "":
					var counts := {}
					for d in DIRS:
						var n: Vector2i = Vector2i(x, y) + d
						if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
							continue
						var f := floor_char[n.y * w + n.x]
						if f != "" and not (DOOR_CHARS.contains(c) and f == "~"):
							counts[f] = counts.get(f, 0) + 1
					if counts.size() > 0:
						var best := ""
						for f in counts:
							if best == "" or counts[f] > counts[best]:
								best = f
						floor_char[y * w + x] = best
						changed = true
	for y in h:
		var row := cells[y]
		for x in w:
			if row[x] == "?":
				row[x] = floor_char[y * w + x] if floor_char[y * w + x] != "" else "."
		cells[y] = row


func _find_regions() -> void:
	region.resize(w * h)
	region.fill(-1)
	var next_id := 0
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if region[idx(c)] != -1 or is_wall(c) or is_door(c):
				continue
			var stack := [c]
			region[idx(c)] = next_id
			while stack.size() > 0:
				var cur: Vector2i = stack.pop_back()
				for d in DIRS:
					var n: Vector2i = cur + d
					if ch(n) == "R" and (n.x < 0 or n.y < 0 or n.x >= w or n.y >= h):
						continue
					if is_wall(n) or is_door(n) or region[idx(n)] != -1:
						continue
					region[idx(n)] = next_id
					stack.append(n)
			next_id += 1
	for r in regions:
		var id := region[idx(r.cell)]
		region_props[id] = r


func _build_geometry() -> void:
	var surfaces := {}  # tex -> SurfaceTool
	_col_faces = PackedVector3Array()
	var water_st := SurfaceTool.new()
	water_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var has_water := false

	var add_quad := func(tex: String, v: Array, n: Vector3, uv: Array, collide: bool) -> void:
		if not surfaces.has(tex):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			surfaces[tex] = st
		var s: SurfaceTool = surfaces[tex]
		for i in [0, 1, 2, 0, 2, 3]:
			s.set_normal(n)
			s.set_uv(uv[i])
			s.add_vertex(v[i])
			if collide:
				_col_faces.append(v[i])

	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if is_wall(c):
				continue
			var x0 := x * CELL
			var x1 := x0 + CELL
			var z0 := y * CELL
			var z1 := z0 + CELL
			var fa := floor_h(c)
			var ta := cell_top(c)
			var outdoor := is_outdoor(c)
			# floor
			var ftex: String = FLOOR_TEX.get(floor_char[idx(c)], "floor_stone")
			var fv := [Vector3(x0, fa, z0), Vector3(x1, fa, z0), Vector3(x1, fa, z1), Vector3(x0, fa, z1)]
			var fuv := [Vector2(x0, z0) / CELL, Vector2(x1, z0) / CELL, Vector2(x1, z1) / CELL, Vector2(x0, z1) / CELL]
			add_quad.call(ftex, fv, Vector3.UP, fuv, true)
			if floor_char[idx(c)] == "~":
				has_water = true
				var wy := -0.07
				for i in [0, 1, 2, 0, 2, 3]:
					water_st.set_normal(Vector3.UP)
					water_st.set_uv(fuv[i])
					water_st.add_vertex(Vector3(fv[i].x, wy, fv[i].z))
			# ceiling
			if not outdoor:
				var ctex := "ceil_stone"
				if not is_door(c):
					ctex = region_props.get(region[idx(c)], {}).get("tex", "ceil_stone")
				var cv := [Vector3(x0, ta, z0), Vector3(x0, ta, z1), Vector3(x1, ta, z1), Vector3(x1, ta, z0)]
				var cuv := [Vector2(x0, z0) / CELL, Vector2(x0, z1) / CELL, Vector2(x1, z1) / CELL, Vector2(x1, z0) / CELL]
				add_quad.call(ctex, cv, Vector3.DOWN, cuv, true)
			# walls / steps / lintels towards each neighbour
			for d in DIRS:
				var n: Vector2i = c + d
				var p0: Vector2
				var p1: Vector2
				if d.y == -1:
					p0 = Vector2(x0, z0); p1 = Vector2(x1, z0)
				elif d.y == 1:
					p0 = Vector2(x1, z1); p1 = Vector2(x0, z1)
				elif d.x == -1:
					p0 = Vector2(x0, z1); p1 = Vector2(x0, z0)
				else:
					p0 = Vector2(x1, z0); p1 = Vector2(x1, z1)
				var normal := Vector3(-d.x, 0, -d.y)
				if is_wall(n):
					_vface(add_quad, WALL_TEX[ch(n)], p0, p1, fa, ta, normal)
				else:
					var fn := floor_h(n)
					if fn > fa:
						_vface(add_quad, "wall_blocks", p0, p1, fa, fn, normal)
					var tn := INF_H if is_outdoor(n) else cell_top(n)
					if tn < ta:
						_vface(add_quad, _lintel_tex(n), p0, p1, tn, ta, normal)

	var mesh := ArrayMesh.new()
	for tex in surfaces:
		var st: SurfaceTool = surfaces[tex]
		st.commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat(tex))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	add_child(mi)

	if has_water:
		water_mat = StandardMaterial3D.new()
		water_mat.albedo_texture = load("res://assets/textures/water.png")
		water_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		water_mat.albedo_color = Color(0.7, 0.9, 0.85, 0.72)
		water_mat.emission_enabled = true
		water_mat.emission = Color(0.02, 0.06, 0.06)
		water_mat.roughness = 0.15
		water_mat.metallic_specular = 0.8
		water_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var wm := MeshInstance3D.new()
		wm.mesh = water_st.commit()
		wm.material_override = water_mat
		wm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wm)

	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_col_faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


func _vface(add_quad: Callable, tex: String, p0: Vector2, p1: Vector2, y0: float, y1: float, n: Vector3) -> void:
	var u0 := p0.x / CELL
	var u1 := p1.x / CELL
	if is_equal_approx(p0.x, p1.x):
		u0 = p0.y / CELL
		u1 = p1.y / CELL
	var v := [Vector3(p0.x, y1, p0.y), Vector3(p1.x, y1, p1.y), Vector3(p1.x, y0, p1.y), Vector3(p0.x, y0, p0.y)]
	var uv := [Vector2(u0, -y1 / CELL), Vector2(u1, -y1 / CELL), Vector2(u1, -y0 / CELL), Vector2(u0, -y0 / CELL)]
	add_quad.call(tex, v, n, uv, true)


func _lintel_tex(c: Vector2i) -> String:
	for d in DIRS:
		if is_wall(c + d):
			return WALL_TEX[ch(c + d)]
	return "wall_castle"


func _spawn_doors() -> void:
	for y in h:
		for x in w:
			var c := Vector2i(x, y)
			if not is_door(c):
				continue
			var along_x := not is_wall(c + Vector2i(-1, 0)) and not is_wall(c + Vector2i(1, 0))
			var door := Door.new()
			add_child(door)
			door.setup(ch(c), along_x, cell_center(c), c, _lintel_tex(c))
			doors[c] = door


func is_passable(c: Vector2i) -> bool:
	if is_wall(c):
		return false
	if is_door(c):
		return doors.has(c) and doors[c].is_open
	return true


func open_gates() -> void:
	for c in doors:
		if doors[c].kind == "G":
			doors[c].open()


# ----------------------------------------------------------------------------- entities
func _spawn_entity(e: String, c: Vector2i) -> void:
	var pos := cell_center(c)
	match e:
		"P":
			player_spawn = pos + Vector3(0, 0.1, 0)
		"g", "w", "r", "a", "s", "o", "p", "K":
			var en := Enemy.new()
			en.kind = {"g": "ghoul", "w": "wisp", "r": "warden", "a": "archer", "s": "spider", "o": "brute", "p": "bloater", "K": "king"}[e]
			add_child(en)
			en.global_position = pos + Vector3(0, 0.05, 0)
		"h", "m", "k", "S", "O", "C":
			var p := Pickup.new()
			p.kind = {"h": "health", "m": "mana", "k": "key", "S": "staff", "O": "soulorb", "C": "bow"}[e]
			add_child(p)
			p.global_position = pos
		"t":
			var t := Torch.new()
			add_child(t)
			t.global_position = pos
		"f":
			var b := Torch.new()
			b.brazier = true
			add_child(b)
			b.global_position = pos
		"b":
			var s := Sprite3D.new()
			s.texture = load("res://assets/sprites/bones.png")
			_sprite_defaults(s, 0.04)
			add_child(s)
			s.global_position = pos + Vector3(randf_range(-0.4, 0.4), 0.3, randf_range(-0.4, 0.4))
		"l":
			var lv := Lever.new()
			add_child(lv)
			lv.global_position = pos
		"*":
			var st := SecretTrigger.new()
			add_child(st)
			st.global_position = pos
		"X":
			var portal := Portal.new()
			add_child(portal)
			portal.global_position = pos
		"Y":
			boss_portal_cell = c


func open_boss_portal() -> void:
	if boss_portal_cell.x < 0:
		return
	var portal := Portal.new()
	add_child(portal)
	portal.global_position = cell_center(boss_portal_cell)
	Effect.spawn("explosion", portal.global_position + Vector3(0, 1.5, 0), 3, 4.0, 8.0)
	Game.inst.play_sound("portal", portal.global_position)


static func _sprite_defaults(s: Sprite3D, px: float, shaded := true) -> void:
	s.pixel_size = px
	s.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.shaded = shaded
	s.double_sided = true


# ----------------------------------------------------------------------------- pathing
func _physics_process(delta: float) -> void:
	_flow_timer -= delta
	if _flow_timer <= 0.0 and Game.inst and Game.inst.player:
		_flow_timer = 0.25
		_update_flow(world_to_cell(Game.inst.player.global_position))
	if water_mat:
		water_mat.uv1_offset.x += delta * 0.03
		water_mat.uv1_offset.y += delta * 0.015


func _update_flow(target: Vector2i) -> void:
	flow.fill(-1)
	if target.x < 0 or target.y < 0 or target.x >= w or target.y >= h:
		return
	var queue := [target]
	flow[idx(target)] = 0
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var dcur := flow[idx(cur)]
		for d in DIRS:
			var n: Vector2i = cur + d
			if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
				continue
			if flow[idx(n)] != -1 or not is_passable(n):
				continue
			flow[idx(n)] = dcur + 1
			queue.append(n)


## Returns the centre of the next cell on the way to the player, or the position itself.
func next_step(from: Vector3) -> Vector3:
	var c := world_to_cell(from)
	if c.x < 0 or c.y < 0 or c.x >= w or c.y >= h:
		return from
	var best := c
	var best_d := flow[idx(c)]
	if best_d == -1:
		best_d = 1 << 30
	for d in DIRS:
		var n: Vector2i = c + d
		if n.x < 0 or n.y < 0 or n.x >= w or n.y >= h:
			continue
		var dn := flow[idx(n)]
		if dn != -1 and dn < best_d:
			best_d = dn
			best = n
	return cell_center(best)


func has_los(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
