extends Node3D

const CELL_SIZE: float = 4.0
const FLOOR2_Y: float = 4.2
const TOTAL_HEIGHT: float = 8.4
const ROWS: int = 15
const COLS: int = 17
const GRID_HALF_C: float = 8.0
const GRID_HALF_R: float = 7.0

# Compact 17x15 Ground Floor (Kat 1):
# 0 = walkable floor, 1 = wall, 2 = North Exit Gate (8,0), 4 = Staircase ramp ascending South->North (r=9..7 at c=3,13)
const MAP_F1 := [
	[1,1,1,1,1,1,1,1,2,1,1,1,1,1,1,1,1],
	[1,0,0,0,0,1,0,0,0,0,0,1,0,0,0,0,1],
	[1,0,1,1,0,1,0,1,0,1,0,1,0,1,1,0,1],
	[1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1],
	[1,0,1,0,1,1,0,1,0,1,0,1,1,0,1,0,1],
	[1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1],
	[1,1,1,0,1,0,0,0,0,0,0,0,1,0,1,1,1],
	[1,0,1,4,1,0,0,0,0,0,0,0,1,4,1,0,1],
	[1,0,1,4,1,0,0,0,0,0,0,0,1,4,1,0,1],
	[1,0,0,4,0,0,1,0,0,0,1,0,0,4,0,0,1],
	[1,0,1,0,1,0,0,0,0,0,0,0,1,0,1,0,1],
	[1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1],
	[1,0,1,1,0,1,1,0,0,0,1,1,0,1,1,0,1],
	[1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1],
	[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
]

# Compact 17x15 Second Floor (Kat 2 Mezzanine Gallery, y = 4.2):
# 0 = walkable upper floor, 1 = wall, 3 = open atrium void (overlooks Kat 1), 4 = stair shaft opening
const MAP_F2 := [
	[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1],
	[1,0,0,0,0,0,1,0,0,0,1,0,0,0,0,0,1],
	[1,0,1,1,0,0,0,0,0,0,0,0,0,1,1,0,1],
	[1,0,0,0,0,1,0,1,0,1,0,1,0,0,0,0,1],
	[1,1,1,0,1,1,0,0,0,0,0,1,1,0,1,1,1],
	[1,0,0,0,0,0,3,3,3,3,3,0,0,0,0,0,1],
	[1,0,1,0,1,0,3,3,3,3,3,0,1,0,1,0,1],
	[1,0,1,4,1,0,3,3,3,3,3,0,1,4,1,0,1],
	[1,0,0,4,0,0,0,0,0,0,0,0,0,4,0,0,1],
	[1,0,1,4,1,0,1,0,0,0,1,0,1,4,1,0,1],
	[1,0,0,1,0,0,0,0,1,0,0,0,0,1,0,0,1],
	[1,0,1,1,0,1,0,0,0,0,0,1,0,1,1,0,1],
	[1,0,0,0,0,0,0,1,0,1,0,0,0,0,0,0,1],
	[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1],
	[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
]

const SCROLL_SCENE := preload("res://scroll.tscn")
const BATTERY_SCENE := preload("res://battery.tscn")
const TRAP_SCENE := preload("res://trap.tscn")
const CLOSET_SCENE := preload("res://closet.tscn")
const EXIT_GATE_SCENE := preload("res://exit_gate.tscn")
const CHEST_SCENE := preload("res://chest.tscn")
const DRAWER_SCENE := preload("res://drawer.tscn")
const LOOT_CABINET_SCENE := preload("res://loot_cabinet.tscn")
const PICTURE_SCENE := preload("res://horror_picture.tscn")

var exit_gate: Node3D = null

var _mat_wall: StandardMaterial3D
var _mat_floor: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_beam: StandardMaterial3D
var _mat_trim: StandardMaterial3D
var _mat_carpet: StandardMaterial3D
var _mat_shelf: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_lantern_glow: StandardMaterial3D
var _book_materials: Array[StandardMaterial3D] = []
var _desk_placements: Array[Dictionary] = []
var _mat_bone: StandardMaterial3D
var _mat_page: StandardMaterial3D
var _mat_mattress: StandardMaterial3D
var _mat_blanket: StandardMaterial3D
var _mat_pillow: StandardMaterial3D

var _arabic_font: Font = null
var _sconce_lights: Array[Dictionary] = []
var _flicker_clock: float = 0.0
var _rng := RandomNumberGenerator.new()

var _graph_nodes: Dictionary = {}
var _carpet_rects_f1: Array[Rect2] = []
var _carpet_rects_f2: Array[Rect2] = []

const LIBRARY_ARABIC_WORDS: Array[String] = [
	"كتاب", "ورق", "قلم", "رف", "باب",
	"قديم", "ليل", "صمت", "حرف", "ظل",
	"ك", "ق", "ن", "م", "س", "رصد"
]


func _ready() -> void:
	_rng.randomize()
	_arabic_font = GameConfig.load_font("res://arabic_font.ttf")
	_build_3d_graph()
	_create_materials()
	_setup_dark_environment()
	_build_floors_ceilings_and_walls()
	_build_staircases()
	_build_library_batched_furniture()
	_spawn_entrance_door()
	_spawn_occult_stars_and_inscriptions()
	_spawn_dust_motes()
	_spawn_exit_gate()
	_spawn_dynamic_entities()


func _process(delta: float) -> void:
	if _sconce_lights.is_empty():
		return
	_flicker_clock += delta
	var cam := get_viewport().get_camera_3d()
	var has_cam := cam != null
	var cam_pos := cam.global_position if has_cam else Vector3.ZERO
	for entry in _sconce_lights:
		var lt := entry["light"] as OmniLight3D
		if lt == null:
			continue
		if has_cam and lt.global_position.distance_squared_to(cam_pos) > 576.0:
			continue
		var phase: float = float(entry["phase"])
		var base_e: float = float(entry["base"])
		var wave: float = sin(_flicker_clock * 6.8 + phase) * 0.09 + sin(_flicker_clock * 15.2 + phase * 1.7) * 0.05
		lt.light_energy = maxf(0.18, base_e + wave)


var _shelf_faces: Dictionary = {}

func _is_island_tile(c: int, r: int, f: int) -> bool:
	if f == 0:
		return (c == 8 and (r == 6 or r == 8 or r == 11))
	return (r == 2 and (c == 7 or c == 9))


func _build_3d_graph() -> void:
	_graph_nodes.clear()
	for r in range(ROWS):
		for c in range(COLS):
			var v1: int = int(MAP_F1[r][c])
			if (v1 == 0 or v1 == 2 or v1 == 4) and not _is_island_tile(c, r, 0):
				_graph_nodes[Vector3i(c, r, 0)] = true
			if int(MAP_F2[r][c]) == 0 and not _is_island_tile(c, r, 1):
				_graph_nodes[Vector3i(c, r, 1)] = true


func grid_to_world_floor(c: int, r: int, f: int) -> Vector3:
	var x := (float(c) - GRID_HALF_C) * CELL_SIZE
	var z := (float(r) - GRID_HALF_R) * CELL_SIZE
	var y := 0.0
	if f == 1:
		y = FLOOR2_Y
	elif int(MAP_F1[r][c]) == 4:
		# Stairway r=9 (low) -> r=7 (high)
		if r == 9:
			y = FLOOR2_Y * (1.0 / 6.0)
		elif r == 8:
			y = FLOOR2_Y * 0.5
		else:
			y = FLOOR2_Y * (5.0 / 6.0)
	return Vector3(x, y, z)


func grid_to_world(c: int, r: int) -> Vector3:
	return grid_to_world_floor(c, r, 0)


func world_to_grid_3d(pos: Vector3) -> Vector3i:
	var c := clampi(roundi(pos.x / CELL_SIZE + GRID_HALF_C), 0, COLS - 1)
	var r := clampi(roundi(pos.z / CELL_SIZE + GRID_HALF_R), 0, ROWS - 1)
	if int(MAP_F1[r][c]) == 4:
		return Vector3i(c, r, 0)
	var f: int = 1 if pos.y >= 2.7 else 0
	if not _graph_nodes.has(Vector3i(c, r, f)):
		var other_f: int = 1 - f
		if _graph_nodes.has(Vector3i(c, r, other_f)):
			f = other_f
	return Vector3i(c, r, f)


func world_to_grid(pos: Vector3) -> Vector2i:
	var g := world_to_grid_3d(pos)
	return Vector2i(g.x, g.y)


func snap_world_to_cell_center(pos: Vector3) -> Vector3:
	var g := world_to_grid_3d(pos)
	return grid_to_world_floor(g.x, g.y, g.z)


func get_surface_type_at(world_pos: Vector3) -> String:
	var p2 := Vector2(world_pos.x, world_pos.z)
	if world_pos.y >= 2.7:
		for rect in _carpet_rects_f2:
			if rect.has_point(p2):
				return "carpet"
	else:
		for rect in _carpet_rects_f1:
			if rect.has_point(p2):
				return "carpet"
	return "wood"


func _neighbors_3d(node: Vector3i) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var c := node.x
	var r := node.y
	var f := node.z
	if f == 0:
		if int(MAP_F1[r][c]) == 4:
			for dr in [-1, 1]:
				var nr: int = r + dr
				var nxt := Vector3i(c, nr, 0)
				if _graph_nodes.has(nxt):
					out.append(nxt)
				if r == 7 and nr == 6 and _graph_nodes.has(Vector3i(c, 6, 1)):
					out.append(Vector3i(c, 6, 1))
		else:
			for d in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
				var nc: int = c + d.x
				var nr: int = r + d.y
				if nr < 0 or nr >= ROWS or nc < 0 or nc >= COLS:
					continue
				var nxt := Vector3i(nc, nr, 0)
				if _graph_nodes.has(nxt):
					if int(MAP_F1[nr][nc]) == 4 and not (r == 10 and nr == 9):
						continue
					out.append(nxt)
	else:
		for d: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
			var nxt: Vector3i = Vector3i(c + d.x, r + d.y, 1)
			if _graph_nodes.has(nxt):
				out.append(nxt)
		if r == 6 and (c == 3 or c == 13) and _graph_nodes.has(Vector3i(c, 7, 0)):
			out.append(Vector3i(c, 7, 0))
	return out


func get_random_walkable_world(avoid_world: Vector3, min_tiles: int = 4) -> Vector3:
	var avoid_g := world_to_grid_3d(avoid_world)
	var candidates: Array[Vector3i] = []
	for k in _graph_nodes.keys():
		var g := k as Vector3i
		if int(MAP_F1[g.y][g.x]) == 4 or int(MAP_F1[g.y][g.x]) == 2:
			continue
		var d := Vector2(float(g.x - avoid_g.x), float(g.y - avoid_g.y)).length()
		if d >= float(min_tiles) or g.z != avoid_g.z:
			candidates.append(g)
	if candidates.is_empty():
		return grid_to_world_floor(8, 5, 0)
	var chosen: Vector3i = candidates[_rng.randi_range(0, candidates.size() - 1)]
	return grid_to_world_floor(chosen.x, chosen.y, chosen.z)


func get_farthest_walkable_world(from_world: Vector3) -> Vector3:
	var tiles: Array[Dictionary] = []
	for k in _graph_nodes.keys():
		var g := k as Vector3i
		if int(MAP_F1[g.y][g.x]) == 4 or int(MAP_F1[g.y][g.x]) == 2:
			continue
		var wp := grid_to_world_floor(g.x, g.y, g.z)
		tiles.append({"pos": wp, "dist": wp.distance_to(from_world)})
	tiles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) > float(b["dist"])
	)
	if tiles.is_empty():
		return grid_to_world_floor(8, 2, 1)
	var top_n := mini(6, tiles.size())
	return tiles[_rng.randi_range(0, top_n - 1)]["pos"] as Vector3


func get_bfs_next_world(from_world: Vector3, to_world: Vector3) -> Vector3:
	var start := world_to_grid_3d(from_world)
	var goal := world_to_grid_3d(to_world)
	if start == goal:
		return to_world

	if not _graph_nodes.has(start):
		var best_start: Vector3i = Vector3i(8, 5, 0)
		var best_s_d: float = 999999.0
		for k in _graph_nodes.keys():
			var g := k as Vector3i
			var d: float = grid_to_world_floor(g.x, g.y, g.z).distance_to(from_world)
			if d < best_s_d:
				best_s_d = d
				best_start = g
		start = best_start
		if start == goal:
			return to_world
	if not _graph_nodes.has(goal):
		var best_goal := start
		var best_d := 999999.0
		for k in _graph_nodes.keys():
			var g := k as Vector3i
			var d := grid_to_world_floor(g.x, g.y, g.z).distance_to(to_world)
			if d < best_d:
				best_d = d
				best_goal = g
		goal = best_goal

	var queue: Array[Vector3i] = [start]
	var head: int = 0
	var came_from: Dictionary = {}
	came_from[start] = start
	var found := false

	while head < queue.size():
		var cur: Vector3i = queue[head]
		head += 1
		if cur == goal:
			found = true
			break
		for nxt in _neighbors_3d(cur):
			if not came_from.has(nxt):
				came_from[nxt] = cur
				queue.append(nxt)

	if not found:
		return to_world

	var step: Vector3i = goal
	while came_from.get(step, start) != start:
		step = came_from[step] as Vector3i
	return grid_to_world_floor(step.x, step.y, step.z)


func _create_pbr_plank_textures(tex_size: int) -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 409
	n.frequency = 0.045
	n.fractal_octaves = 3
	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rgh := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var plank_w: int = tex_size / 6
	for y in range(tex_size):
		for x in range(tex_size):
			var p_idx: int = x / plank_w
			var x_in: int = x % plank_w
			var seam: bool = (x_in < 2)
			var grain: float = sin(float(x) * 0.44 + n.get_noise_2d(float(x) * 1.4, float(y) * 0.14) * 7.2) * 0.5 + 0.5
			var p_shade: float = 0.86 + fposmod(sin(float(p_idx * 71)) * 43758.5, 1.0) * 0.28
			heights[y * tex_size + x] = 0.05 if seam else (0.28 + grain * 0.55)
			var v: float = 0.025 if seam else ((0.072 + grain * 0.075) * p_shade)
			alb.set_pixel(x, y, Color(v * 1.18, v * 0.72, v * 0.42))
			var rv: float = 0.92 if seam else clampf(0.42 + (1.0 - grain) * 0.28, 0.24, 0.85)
			rgh.set_pixel(x, y, Color(rv, rv, rv))
	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var h_l: float = heights[y * tex_size + xm]
			var h_r: float = heights[y * tex_size + xp]
			var h_u: float = heights[ym * tex_size + x]
			var h_d: float = heights[yp * tex_size + x]
			var nv := Vector3((h_l - h_r) * 3.2, (h_u - h_d) * 1.5, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	rgh.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm), "rough": ImageTexture.create_from_image(rgh)}


func _create_pbr_stone_textures(tex_size: int) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = 137
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.044
	noise.fractal_octaves = 3
	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rgh := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rows: int = 7
	var cols: int = 4
	var ch: int = tex_size / rows
	var cw: int = tex_size / cols
	for y in range(tex_size):
		var ri: int = y / ch
		var yi: int = y % ch
		var jit: int = (cw / 2) if (ri % 2 == 1) else 0
		for x in range(tex_size):
			var sx: int = (x + jit) % tex_size
			var ci: int = sx / cw
			var xi: int = sx % cw
			var mortar: bool = (yi < 2) or (xi < 2)
			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var hhash: float = fposmod(sin(float(ri * 41 + ci * 89)) * 43758.5, 1.0)
			heights[y * tex_size + x] = 0.08 if mortar else (0.30 + n * 0.55)
			var lum: float = 0.040 if mortar else (0.095 + hhash * 0.055 + n * 0.075)
			alb.set_pixel(x, y, Color(lum * 1.02, lum * 0.96, lum * 0.92))
			var rv: float = 0.94 if mortar else clampf(0.55 + (1.0 - n) * 0.28, 0.30, 0.92)
			rgh.set_pixel(x, y, Color(rv, rv, rv))
	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var h_l2: float = heights[y * tex_size + xm]
			var h_r2: float = heights[y * tex_size + xp]
			var h_u2: float = heights[ym * tex_size + x]
			var h_d2: float = heights[yp * tex_size + x]
			var nv := Vector3((h_l2 - h_r2) * 4.5, (h_u2 - h_d2) * 4.5, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	rgh.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm), "rough": ImageTexture.create_from_image(rgh)}


func _create_carpet_texture(tex_size: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 719
	n.frequency = 0.14
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		for x in range(tex_size):
			var u: float = float(x) / float(tex_size)
			var border: bool = (u < 0.09 or u > 0.91)
			var inner_stripe: bool = (absf(u - 0.14) < 0.02 or absf(u - 0.86) < 0.02)
			var diamond: float = absf(sin(u * PI * 6.0) * cos(float(y) / float(tex_size) * PI * 6.0))
			var weave: float = n.get_noise_2d(float(x), float(y)) * 0.04
			if border:
				img.set_pixel(x, y, Color(0.16 + weave, 0.09 + weave * 0.5, 0.04))
			elif inner_stripe or diamond > 0.72:
				img.set_pixel(x, y, Color(0.28 + weave, 0.18 + weave * 0.6, 0.07))
			else:
				img.set_pixel(x, y, Color(0.18 + weave, 0.025, 0.032))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_star_sigil_texture(star_type: int, tint: Color) -> ImageTexture:
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.5)
	var add_line := func(a: Vector2, b: Vector2, rad: float):
		var steps: int = int(a.distance_to(b)) + 2
		for si in range(steps + 1):
			var p: Vector2 = a.lerp(b, float(si) / float(maxi(steps, 1)))
			for dy in range(-int(ceil(rad)), int(ceil(rad)) + 1):
				for dx in range(-int(ceil(rad)), int(ceil(rad)) + 1):
					var d: float = Vector2(dx, dy).length()
					if d <= rad:
						var px: int = int(p.x) + dx
						var py: int = int(p.y) + dy
						if px >= 0 and px < sz and py >= 0 and py < sz:
							var al: float = clampf(1.0 - d / (rad + 0.3), 0.0, 1.0) * tint.a
							var cur := img.get_pixel(px, py)
							img.set_pixel(px, py, Color(tint.r, tint.g, tint.b, maxf(cur.a, al)))

	for deg in range(360):
		var a0: float = deg_to_rad(float(deg))
		var a1: float = deg_to_rad(float(deg + 1))
		add_line.call(c + Vector2(cos(a0), sin(a0)) * 114.0, c + Vector2(cos(a1), sin(a1)) * 114.0, 2.2)
		if deg % 2 == 0:
			add_line.call(c + Vector2(cos(a0), sin(a0)) * 100.0, c + Vector2(cos(a1), sin(a1)) * 100.0, 1.4)

	if star_type == 0:
		for sq in range(2):
			var off: float = float(sq) * PI * 0.25
			for k in range(4):
				var p0 := c + Vector2(cos(off + float(k) * PI * 0.5), sin(off + float(k) * PI * 0.5)) * 96.0
				var p1 := c + Vector2(cos(off + float(k + 1) * PI * 0.5), sin(off + float(k + 1) * PI * 0.5)) * 96.0
				add_line.call(p0, p1, 2.4)
		for k in range(8):
			var ang: float = float(k) * PI * 0.25
			add_line.call(c + Vector2(cos(ang), sin(ang)) * 28.0, c + Vector2(cos(ang), sin(ang)) * 96.0, 1.4)
	elif star_type == 1:
		for tri in range(2):
			var off: float = float(tri) * PI / 3.0 - PI * 0.5
			for k in range(3):
				var p0 := c + Vector2(cos(off + float(k) * TAU / 3.0), sin(off + float(k) * TAU / 3.0)) * 96.0
				var p1 := c + Vector2(cos(off + float(k + 1) * TAU / 3.0), sin(off + float(k + 1) * TAU / 3.0)) * 96.0
				add_line.call(p0, p1, 2.3)
	else:
		var pts: Array[Vector2] = []
		for k in range(5):
			var a: float = -PI * 0.5 + float(k) * TAU / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * 96.0)
		for k in range(5):
			add_line.call(pts[k], pts[(k + 2) % 5], 2.4)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_materials() -> void:
	var wood_tex := _create_pbr_plank_textures(256)
	var stone_tex := _create_pbr_stone_textures(256)

	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_texture = stone_tex["albedo"] as Texture2D
	_mat_wall.normal_enabled = true
	_mat_wall.normal_texture = stone_tex["normal"] as Texture2D
	_mat_wall.normal_scale = 1.85
	_mat_wall.roughness_texture = stone_tex["rough"] as Texture2D
	_mat_wall.uv1_triplanar = true
	_mat_wall.uv1_scale = Vector3(0.45, 0.45, 0.45)

	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_floor.normal_enabled = true
	_mat_floor.normal_texture = wood_tex["normal"] as Texture2D
	_mat_floor.normal_scale = 1.65
	_mat_floor.roughness_texture = wood_tex["rough"] as Texture2D
	_mat_floor.metallic = 0.04
	_mat_floor.uv1_triplanar = true
	_mat_floor.uv1_scale = Vector3(0.42, 0.42, 0.42)

	_mat_beam = StandardMaterial3D.new()
	_mat_beam.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_beam.albedo_color = Color(0.66, 0.58, 0.52)
	_mat_beam.roughness = 0.78
	_mat_beam.uv1_triplanar = true
	_mat_beam.uv1_scale = Vector3(0.55, 0.55, 0.55)

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_ceiling.albedo_color = Color(0.44, 0.39, 0.35)
	_mat_ceiling.roughness = 0.86
	_mat_ceiling.uv1_triplanar = true
	_mat_ceiling.uv1_scale = Vector3(0.45, 0.45, 0.45)

	_mat_trim = StandardMaterial3D.new()
	_mat_trim.albedo_color = Color(0.08, 0.055, 0.04)
	_mat_trim.roughness = 0.66

	_mat_carpet = StandardMaterial3D.new()
	_mat_carpet.albedo_texture = _create_carpet_texture(128)
	_mat_carpet.roughness = 0.94

	_mat_shelf = StandardMaterial3D.new()
	_mat_shelf.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_shelf.albedo_color = Color(0.84, 0.72, 0.62)
	_mat_shelf.roughness = 0.72
	_mat_shelf.uv1_triplanar = true
	_mat_shelf.uv1_scale = Vector3(0.85, 0.85, 0.85)

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.08, 0.075, 0.07)
	_mat_iron.metallic = 0.84
	_mat_iron.roughness = 0.38

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.58, 0.42, 0.16)
	_mat_brass.metallic = 0.85
	_mat_brass.roughness = 0.32

	_mat_lantern_glow = StandardMaterial3D.new()
	_mat_lantern_glow.albedo_color = Color(1.0, 0.70, 0.32)
	_mat_lantern_glow.emission_enabled = true
	_mat_lantern_glow.emission = Color(1.0, 0.54, 0.18)
	_mat_lantern_glow.emission_energy_multiplier = 3.6

	_book_materials.clear()
	var books_tex: Texture2D = GameConfig.load_texture_2d("res://library_books.jpg")
	for bi: int in range(16):
		var bmat := StandardMaterial3D.new()
		if books_tex != null:
			bmat.albedo_texture = books_tex
		else:
			bmat.albedo_color = Color(0.18, 0.20, 0.24)
		bmat.roughness = 0.72
		bmat.uv1_scale = Vector3(0.25, 0.25, 1.0)
		bmat.uv1_offset = Vector3(float(bi % 4) * 0.25, float(bi / 4) * 0.25, 0.0)
		_book_materials.append(bmat)

	_mat_bone = StandardMaterial3D.new()
	_mat_bone.albedo_color = Color(0.58, 0.53, 0.44)
	_mat_bone.roughness = 0.72

	_mat_page = StandardMaterial3D.new()
	_mat_page.albedo_color = Color(0.84, 0.77, 0.62)
	_mat_page.roughness = 0.86

	_mat_mattress = StandardMaterial3D.new()
	_mat_mattress.albedo_color = Color(0.76, 0.72, 0.64)
	_mat_mattress.roughness = 0.90

	_mat_blanket = StandardMaterial3D.new()
	_mat_blanket.albedo_color = Color(0.24, 0.08, 0.14)
	_mat_blanket.roughness = 0.92

	_mat_pillow = StandardMaterial3D.new()
	_mat_pillow.albedo_color = Color(0.86, 0.82, 0.74)
	_mat_pillow.roughness = 0.88


func _setup_dark_environment() -> void:
	var world_env := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env == null:
		world_env = WorldEnvironment.new()
		world_env.name = "WorldEnvironment"
		get_parent().add_child(world_env)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.15, 0.14, 0.175)
	env.ambient_light_energy = 0.26

	var renderer_name := RenderingServer.get_current_rendering_method()
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if renderer_name == "gl_compatibility" else Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.18
	env.tonemap_white = 1.18
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.06
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.86

	env.glow_enabled = true
	env.glow_intensity = 0.40
	env.glow_strength = 0.82
	env.glow_bloom = 0.16
	env.glow_hdr_threshold = 1.15

	if renderer_name != "gl_compatibility":
		env.ssao_enabled = true
		env.ssao_radius = 1.15
		env.ssao_intensity = 1.9
		env.ssao_power = 1.35
		env.ssil_enabled = false
		env.sdfgi_enabled = false
		env.ssr_enabled = false
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = 0.014
		env.volumetric_fog_albedo = Color(0.10, 0.11, 0.14)
		env.volumetric_fog_anisotropy = 0.65
		env.volumetric_fog_length = 24.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = 0.90

	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.04, 0.055)
	env.fog_light_energy = 0.18
	env.fog_density = 0.045
	GameConfig.apply_env_settings(env)
	world_env.environment = env


func _add_mm_mesh(transforms: Array[Transform3D], mesh: Mesh, mat: Material, colors: Array[Color] = [], cast_shadows: bool = true) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	if not cast_shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _create_textured_book_mesh(flat_desk: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var su0: float = 0.012
	var su1: float = 0.228
	var cu0: float = 0.252
	var cu1: float = 0.988
	var v0: float = 0.018
	var v1: float = 0.982
	var eu0: float = 0.04
	var eu1: float = 0.16
	var ev0: float = 0.04
	var ev1: float = 0.10

	var add_quad := func(tl: Vector3, tr: Vector3, br: Vector3, bl: Vector3, nrm: Vector3, u0: float, u1: float, vv0: float, vv1: float) -> void:
		st.set_normal(nrm)
		st.set_uv(Vector2(u0, vv0))
		st.add_vertex(tl)
		st.set_normal(nrm)
		st.set_uv(Vector2(u1, vv0))
		st.add_vertex(tr)
		st.set_normal(nrm)
		st.set_uv(Vector2(u1, vv1))
		st.add_vertex(br)
		st.set_normal(nrm)
		st.set_uv(Vector2(u0, vv0))
		st.add_vertex(tl)
		st.set_normal(nrm)
		st.set_uv(Vector2(u1, vv1))
		st.add_vertex(br)
		st.set_normal(nrm)
		st.set_uv(Vector2(u0, vv1))
		st.add_vertex(bl)

	if flat_desk:
		# Flat stack / desk books: +Y & -Y show real front cover, -X shows spine, edges match spine tone
		add_quad.call(Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3.UP, cu0, cu1, v0, v1)
		add_quad.call(Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, -0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3.DOWN, cu0, cu1, v0, v1)
		add_quad.call(Vector3(-0.5, 0.5, -0.5), Vector3(-0.5, 0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, -0.5, -0.5), Vector3.LEFT, su0, su1, v0, v1)
		add_quad.call(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3.RIGHT, eu0, eu1, ev0, ev1)
		add_quad.call(Vector3(-0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3.BACK, eu0, eu1, ev0, ev1)
		add_quad.call(Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3.FORWARD, eu0, eu1, ev0, ev1)
	else:
		# Upright shelf books: +Z & -Z show real spine, +X & -X show real front cover, +Y/-Y muted edge
		add_quad.call(Vector3(-0.5, 0.5, 0.5), Vector3(0.5, 0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3.BACK, su0, su1, v0, v1)
		add_quad.call(Vector3(0.5, 0.5, -0.5), Vector3(-0.5, 0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3.FORWARD, su0, su1, v0, v1)
		add_quad.call(Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, -0.5, -0.5), Vector3(0.5, -0.5, 0.5), Vector3.RIGHT, cu0, cu1, v0, v1)
		add_quad.call(Vector3(-0.5, 0.5, -0.5), Vector3(-0.5, 0.5, 0.5), Vector3(-0.5, -0.5, 0.5), Vector3(-0.5, -0.5, -0.5), Vector3.LEFT, cu0, cu1, v0, v1)
		add_quad.call(Vector3(-0.5, 0.5, -0.5), Vector3(0.5, 0.5, -0.5), Vector3(0.5, 0.5, 0.5), Vector3(-0.5, 0.5, 0.5), Vector3.UP, eu0, eu1, ev0, ev1)
		add_quad.call(Vector3(-0.5, -0.5, 0.5), Vector3(0.5, -0.5, 0.5), Vector3(0.5, -0.5, -0.5), Vector3(-0.5, -0.5, -0.5), Vector3.DOWN, eu0, eu1, ev0, ev1)

	return st.commit()


func _build_floors_ceilings_and_walls() -> void:
	var width := float(COLS) * CELL_SIZE
	var depth := float(ROWS) * CELL_SIZE

	var floor_body := StaticBody3D.new()
	floor_body.name = "LibraryFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(0.0, -0.25, 0.0)
	add_child(floor_body)

	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(width, 0.5, depth)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)

	var roof_body := StaticBody3D.new()
	roof_body.name = "LibraryRoof"
	roof_body.collision_layer = 1
	roof_body.collision_mask = 0
	roof_body.position = Vector3(0.0, TOTAL_HEIGHT + 0.25, 0.0)
	add_child(roof_body)

	var roof_col := CollisionShape3D.new()
	var roof_shape := BoxShape3D.new()
	roof_shape.size = Vector3(width, 0.5, depth)
	roof_col.shape = roof_shape
	roof_body.add_child(roof_col)

	var nx: int = 5
	var nz: int = 4
	var tile_w: float = width / float(nx)
	var tile_d: float = depth / float(nz)
	var tile_box := BoxMesh.new()
	tile_box.size = Vector3(tile_w, 0.5, tile_d)
	for iz in range(nz):
		var cz: float = -depth * 0.5 + tile_d * (float(iz) + 0.5)
		for ix in range(nx):
			var cx: float = -width * 0.5 + tile_w * (float(ix) + 0.5)
			var f_tile := MeshInstance3D.new()
			f_tile.mesh = tile_box
			f_tile.material_override = _mat_floor
			f_tile.position = Vector3(cx, 0.0, cz)
			floor_body.add_child(f_tile)

			var c_tile := MeshInstance3D.new()
			c_tile.mesh = tile_box
			c_tile.material_override = _mat_ceiling
			c_tile.position = Vector3(cx, 0.0, cz)
			roof_body.add_child(c_tile)

	var walls_body := StaticBody3D.new()
	walls_body.name = "LibraryArchitectureBody"
	walls_body.collision_layer = 1
	walls_body.collision_mask = 0
	add_child(walls_body)

	var story_wall_shape := BoxShape3D.new()
	story_wall_shape.size = Vector3(CELL_SIZE + 0.08, FLOOR2_Y + 0.04, CELL_SIZE + 0.08)
	var f2_slab_shape := BoxShape3D.new()
	f2_slab_shape.size = Vector3(CELL_SIZE + 0.04, 0.32, CELL_SIZE + 0.04)
	var rail_shape := BoxShape3D.new()
	rail_shape.size = Vector3(CELL_SIZE + 0.08, 1.55, 0.24)

	var wall_transforms: Array[Transform3D] = []
	var slab_transforms: Array[Transform3D] = []
	var rail_transforms: Array[Transform3D] = []

	for r in range(ROWS):
		for c in range(COLS):
			var wp := Vector3((float(c) - GRID_HALF_C) * CELL_SIZE, 0.0, (float(r) - GRID_HALF_R) * CELL_SIZE)
			var v1: int = int(MAP_F1[r][c])
			var v2: int = int(MAP_F2[r][c])

			if v1 == 1:
				var pos1 := wp + Vector3(0.0, FLOOR2_Y * 0.5, 0.0)
				wall_transforms.append(Transform3D(Basis(), pos1))
				var wb1 := StaticBody3D.new()
				wb1.collision_layer = 1
				wb1.collision_mask = 0
				wb1.position = pos1
				add_child(wb1)
				var col1 := CollisionShape3D.new()
				col1.shape = story_wall_shape
				wb1.add_child(col1)

			if v2 == 1:
				var pos2 := wp + Vector3(0.0, FLOOR2_Y + FLOOR2_Y * 0.5, 0.0)
				wall_transforms.append(Transform3D(Basis(), pos2))
				var wb2 := StaticBody3D.new()
				wb2.collision_layer = 1
				wb2.collision_mask = 0
				wb2.position = pos2
				add_child(wb2)
				var col2 := CollisionShape3D.new()
				col2.shape = story_wall_shape
				wb2.add_child(col2)

			if v2 == 0 or (v2 == 1 and v1 == 0):
				var slab_pos := wp + Vector3(0.0, FLOOR2_Y - 0.15, 0.0)
				slab_transforms.append(Transform3D(Basis(), slab_pos))
				var scol := CollisionShape3D.new()
				scol.shape = f2_slab_shape
				scol.position = slab_pos
				walls_body.add_child(scol)

			if v2 == 0:
				for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nc: int = c + dir.x
					var nr: int = r + dir.y
					if nr >= 0 and nr < ROWS and nc >= 0 and nc < COLS and int(MAP_F2[nr][nc]) == 3:
						var edge_pos: Vector3 = wp + Vector3(float(dir.x), 0.0, float(dir.y)) * (CELL_SIZE * 0.5 - 0.09) + Vector3(0.0, FLOOR2_Y + 0.525, 0.0)
						var col_edge_pos: Vector3 = wp + Vector3(float(dir.x), 0.0, float(dir.y)) * (CELL_SIZE * 0.5 - 0.09) + Vector3(0.0, FLOOR2_Y + 0.775, 0.0)
						var yaw: float = atan2(-float(dir.x), -float(dir.y))
						var r_basis := Basis(Vector3.UP, yaw)
						rail_transforms.append(Transform3D(r_basis, edge_pos))
						var rcol := CollisionShape3D.new()
						rcol.shape = rail_shape
						rcol.transform = Transform3D(r_basis, col_edge_pos)
						walls_body.add_child(rcol)

	var bw_pos := grid_to_world_floor(8, 0, 0) + Vector3(0.0, FLOOR2_Y * 0.5, -CELL_SIZE * 0.5 - 0.25)
	var bw_body := StaticBody3D.new()
	bw_body.collision_layer = 1
	bw_body.collision_mask = 0
	bw_body.position = bw_pos
	add_child(bw_body)
	var bw_col := CollisionShape3D.new()
	var bw_shape := BoxShape3D.new()
	bw_shape.size = Vector3(CELL_SIZE + 0.2, FLOOR2_Y, 0.8)
	bw_col.shape = bw_shape
	bw_body.add_child(bw_col)

	var bw_mesh := MeshInstance3D.new()
	var bw_box := BoxMesh.new()
	bw_box.size = Vector3(CELL_SIZE, FLOOR2_Y, 0.5)
	bw_mesh.mesh = bw_box
	bw_mesh.material_override = _mat_wall
	bw_mesh.position = bw_pos
	add_child(bw_mesh)

	var wall_unit_mesh := BoxMesh.new()
	wall_unit_mesh.size = Vector3(CELL_SIZE, FLOOR2_Y, CELL_SIZE)
	_add_mm_mesh(wall_transforms, wall_unit_mesh, _mat_wall)

	var slab_unit_mesh := BoxMesh.new()
	slab_unit_mesh.size = Vector3(CELL_SIZE, 0.30, CELL_SIZE)
	_add_mm_mesh(slab_transforms, slab_unit_mesh, _mat_floor)

	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(CELL_SIZE, 1.05, 0.18)
	_add_mm_mesh(rail_transforms, rail_mesh, _mat_beam)


func _build_staircases() -> void:
	# Two wooden staircases at West (c=3, r=9..7) and East (c=13, r=9..7) rising South -> North
	var tread_transforms: Array[Transform3D] = []
	var rail_transforms: Array[Transform3D] = []

	var stair_body := StaticBody3D.new()
	stair_body.name = "LibraryStaircases"
	stair_body.collision_layer = 1
	stair_body.collision_mask = 0
	add_child(stair_body)

	var ramp_len: float = 3.0 * CELL_SIZE
	var hyp_len: float = sqrt(ramp_len * ramp_len + FLOOR2_Y * FLOOR2_Y)
	var slope_angle: float = atan2(FLOOR2_Y, ramp_len)

	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = Vector3(3.4, 0.30, hyp_len)

	var guard_shape := BoxShape3D.new()
	guard_shape.size = Vector3(0.40, FLOOR2_Y + 1.8, ramp_len)

	for sc in [3, 13]:
		var sx: float = (float(sc) - GRID_HALF_C) * CELL_SIZE
		var z_south: float = (9.0 - GRID_HALF_R) * CELL_SIZE + CELL_SIZE * 0.5
		var z_north: float = (7.0 - GRID_HALF_R) * CELL_SIZE - CELL_SIZE * 0.5
		var z_mid: float = (z_south + z_north) * 0.5

		var rcol := CollisionShape3D.new()
		rcol.shape = ramp_shape
		var rbasis := Basis(Vector3.RIGHT, slope_angle)
		rcol.transform = Transform3D(rbasis, Vector3(sx, FLOOR2_Y * 0.5 - 0.12, z_mid))
		stair_body.add_child(rcol)

		for side_x: float in [-1.84, 1.84]:
			var g_pos: Vector3 = Vector3(sx + side_x, (FLOOR2_Y + 1.4) * 0.5, z_mid)
			var g_col_pos: Vector3 = Vector3(sx + side_x, (FLOOR2_Y + 1.8) * 0.5, z_mid)
			var gcol := CollisionShape3D.new()
			gcol.shape = guard_shape
			gcol.position = g_col_pos
			stair_body.add_child(gcol)
			rail_transforms.append(Transform3D(Basis().scaled(Vector3(0.32, FLOOR2_Y + 1.4, ramp_len)), g_pos))

		var under_wall := MeshInstance3D.new()
		var uw_m := BoxMesh.new()
		uw_m.size = Vector3(3.48, FLOOR2_Y - 0.5, 0.24)
		under_wall.mesh = uw_m
		under_wall.material_override = _mat_beam
		under_wall.position = Vector3(sx, (FLOOR2_Y - 0.5) * 0.5, z_north + 0.12)
		add_child(under_wall)

		var num_steps: int = 18
		for si in range(num_steps):
			var frac: float = (float(si) + 0.5) / float(num_steps)
			var step_y: float = frac * FLOOR2_Y - 0.08
			var step_z: float = lerpf(z_south, z_north, frac)
			tread_transforms.append(Transform3D(Basis(), Vector3(sx, step_y, step_z)))

	var tread_mesh := BoxMesh.new()
	tread_mesh.size = Vector3(3.36, 0.22, ramp_len / 18.0 + 0.08)
	_add_mm_mesh(tread_transforms, tread_mesh, _mat_shelf)

	var guard_mesh := BoxMesh.new()
	guard_mesh.size = Vector3.ONE
	_add_mm_mesh(rail_transforms, guard_mesh, _mat_beam)


func _build_reserved_wall_faces() -> Dictionary:
	var res: Dictionary = {}
	var reserve_list := [
		# Drawers (cekmece)
		Vector3i(4, 1, 0), Vector2i(1, 0),
		Vector3i(4, 1, 0), Vector2i(0, -1),
		Vector3i(12, 1, 0), Vector2i(-1, 0),
		Vector3i(12, 1, 0), Vector2i(0, -1),
		Vector3i(5, 13, 0), Vector2i(0, 1),
		Vector3i(11, 13, 0), Vector2i(0, 1),
		Vector3i(4, 1, 1), Vector2i(0, -1),
		Vector3i(12, 1, 1), Vector2i(0, -1),
		Vector3i(5, 12, 1), Vector2i(0, 1),
		Vector3i(11, 12, 1), Vector2i(0, 1),
		# Beds
		Vector3i(1, 8, 0), Vector2i(-1, 0),
		Vector3i(15, 8, 0), Vector2i(1, 0),
		Vector3i(1, 1, 1), Vector2i(-1, 0),
		Vector3i(1, 1, 1), Vector2i(0, -1),
		Vector3i(15, 1, 1), Vector2i(1, 0),
		Vector3i(15, 1, 1), Vector2i(0, -1),
		# Loot cabinets & crates
		Vector3i(1, 7, 0), Vector2i(-1, 0),
		Vector3i(1, 7, 0), Vector2i(0, -1),
		Vector3i(15, 7, 0), Vector2i(1, 0),
		Vector3i(15, 7, 0), Vector2i(0, -1),
		Vector3i(7, 11, 0), Vector2i(-1, 0),
		Vector3i(9, 11, 0), Vector2i(1, 0),
		Vector3i(1, 10, 0), Vector2i(-1, 0),
		Vector3i(15, 10, 0), Vector2i(1, 0),
		Vector3i(8, 12, 1), Vector2i(0, 1),
		Vector3i(8, 12, 1), Vector2i(-1, 0),
		Vector3i(8, 12, 1), Vector2i(1, 0),
		Vector3i(8, 1, 1), Vector2i(0, -1),
		# Chests
		Vector3i(1, 1, 0), Vector2i(-1, 0),
		Vector3i(1, 1, 0), Vector2i(0, -1),
		Vector3i(15, 1, 0), Vector2i(1, 0),
		Vector3i(15, 1, 0), Vector2i(0, -1),
		Vector3i(6, 1, 0), Vector2i(-1, 0),
		Vector3i(6, 1, 0), Vector2i(0, -1),
		Vector3i(10, 1, 0), Vector2i(1, 0),
		Vector3i(10, 1, 0), Vector2i(0, -1),
		Vector3i(1, 13, 0), Vector2i(-1, 0),
		Vector3i(1, 13, 0), Vector2i(0, 1),
		Vector3i(15, 13, 0), Vector2i(1, 0),
		Vector3i(15, 13, 0), Vector2i(0, 1),
		Vector3i(5, 1, 1), Vector2i(1, 0),
		Vector3i(5, 1, 1), Vector2i(0, -1),
		Vector3i(11, 1, 1), Vector2i(-1, 0),
		Vector3i(11, 1, 1), Vector2i(0, -1),
		Vector3i(1, 5, 1), Vector2i(-1, 0),
		Vector3i(15, 5, 1), Vector2i(1, 0),
		Vector3i(1, 12, 1), Vector2i(-1, 0),
		Vector3i(1, 12, 1), Vector2i(0, 1),
		Vector3i(15, 12, 1), Vector2i(1, 0),
		Vector3i(15, 12, 1), Vector2i(0, 1),
		# Desks near walls
		Vector3i(2, 1, 0), Vector2i(0, -1),
		Vector3i(14, 1, 0), Vector2i(0, -1),
		Vector3i(2, 13, 0), Vector2i(0, 1),
		Vector3i(14, 13, 0), Vector2i(0, 1),
		Vector3i(2, 1, 1), Vector2i(0, -1),
		Vector3i(14, 1, 1), Vector2i(0, -1),
	]
	for idx in range(0, reserve_list.size(), 2):
		var g: Vector3i = reserve_list[idx] as Vector3i
		var wd: Vector2i = reserve_list[idx + 1] as Vector2i
		res["%d_%d_%d_%d_%d" % [g.x, g.y, g.z, wd.x, wd.y]] = true
	return res


func _build_library_batched_furniture() -> void:
	_shelf_faces.clear()
	var reserved_faces := _build_reserved_wall_faces()
	var furn_root := Node3D.new()
	furn_root.name = "LibraryFurnitureColliders"
	add_child(furn_root)

	var shelf_col_shape := BoxShape3D.new()
	shelf_col_shape.size = Vector3(3.92, 4.20, 1.06)

	var island_col_shape := BoxShape3D.new()
	island_col_shape.size = Vector3(2.94, 4.00, 1.08)

	var desk_col_shape := BoxShape3D.new()
	desk_col_shape.size = Vector3(1.88, 1.40, 1.54)

	var book_stack_col_shape := BoxShape3D.new()
	book_stack_col_shape.size = Vector3(0.74, 0.55, 0.74)

	var pillar_col_shape := BoxShape3D.new()
	pillar_col_shape.size = Vector3(0.64, FLOOR2_Y, 0.64)

	var shelf_box_xforms: Array[Transform3D] = []
	var backing_xforms: Array[Transform3D] = []
	var beam_xforms: Array[Transform3D] = []
	var desk_xforms: Array[Transform3D] = []
	var page_xforms: Array[Transform3D] = []
	var bone_xforms: Array[Transform3D] = []
	var brass_xforms: Array[Transform3D] = []
	var flame_xforms: Array[Transform3D] = []
	var shelf_book_batches: Array = []
	var desk_book_batches: Array = []
	for _bi_init: int in range(16):
		shelf_book_batches.append([])
		desk_book_batches.append([])
	_desk_placements.clear()

	var add_bookshelf_batched := func(wp: Vector3, wdir: Vector2i, seed_idx: int):
		var root_pos := wp + Vector3(float(wdir.x), 0.0, float(wdir.y)) * (CELL_SIZE * 0.5 - 0.24)
		var yaw := atan2(-float(wdir.x), -float(wdir.y))
		var b_rot := Basis(Vector3.UP, yaw)

		# Full-cell-width solid collider flush against wall so player & camera never clip into shelves or corners
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.transform = Transform3D(b_rot, root_pos + b_rot * Vector3(0.0, 2.10, 0.04))
		furn_root.add_child(sb)
		var scol := CollisionShape3D.new()
		scol.shape = shelf_col_shape
		sb.add_child(scol)

		backing_xforms.append(Transform3D(b_rot.scaled(Vector3(2.44, 3.25, 0.06)), root_pos + b_rot * Vector3(0.0, 1.625, -0.15)))
		for sx in [-1.16, 1.16]:
			shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(0.10, 3.30, 0.36)), root_pos + b_rot * Vector3(float(sx), 1.65, 0.0)))
		shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(2.56, 0.14, 0.42)), root_pos + b_rot * Vector3(0.0, 3.30, 0.02)))

		for sy: float in [0.22, 0.94, 1.66, 2.38]:
			shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(2.14, 0.055, 0.30)), root_pos + b_rot * Vector3(0.0, sy, 0.01)))
			var bx: float = -0.96
			var bi: int = 0
			while bx < 0.94:
				var bw: float = 0.068 + float((seed_idx + bi) % 3) * 0.022
				var bh: float = 0.38 + float((seed_idx * 3 + bi * 7) % 4) * 0.048
				var tilt := Basis(Vector3.FORWARD, -0.18) if ((seed_idx + bi) % 13 == 0 and bx < 0.80) else Basis()
				var bk_rot := b_rot * tilt
				var bk_pos: Vector3 = root_pos + b_rot * Vector3(bx + bw * 0.5, sy + 0.03 + bh * 0.5, 0.02)
				var book_idx: int = (seed_idx * 5 + bi * 3 + int(sy * 3.0)) % 16
				var batch := shelf_book_batches[book_idx] as Array
				batch.append(Transform3D(bk_rot.scaled(Vector3(bw, bh, 0.24)), bk_pos))
				bx += bw + (0.045 if ((seed_idx + bi) % 13 == 0) else 0.014)
				bi += 1

	var add_island_shelf := func(wp: Vector3, yaw_deg: float, seed_idx: int):
		var b_rot := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		sb.collision_mask = 0
		sb.transform = Transform3D(b_rot, wp + Vector3(0.0, 1.90, 0.0))
		furn_root.add_child(sb)
		var scol := CollisionShape3D.new()
		scol.shape = island_col_shape
		sb.add_child(scol)

		backing_xforms.append(Transform3D(b_rot.scaled(Vector3(2.42, 3.25, 0.08)), wp + Vector3(0.0, 1.625, 0.0)))
		for sx: float in [-1.18, 1.18]:
			shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(0.11, 3.30, 0.64)), wp + b_rot * Vector3(sx, 1.65, 0.0)))
		shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(2.54, 0.16, 0.70)), wp + Vector3(0.0, 3.30, 0.0)))
		for sy: float in [0.22, 0.94, 1.66, 2.38]:
			shelf_box_xforms.append(Transform3D(b_rot.scaled(Vector3(2.26, 0.055, 0.62)), wp + Vector3(0.0, sy, 0.0)))
			for side_z: float in [-0.16, 0.16]:
				var bx: float = -0.96
				var bi: int = 0
				while bx < 0.94:
					var bw: float = 0.070 + float((seed_idx + bi) % 3) * 0.022
					var bh: float = 0.38 + float((seed_idx * 5 + bi * 3) % 4) * 0.045
					var bk_pos: Vector3 = wp + b_rot * Vector3(bx + bw * 0.5, sy + 0.03 + bh * 0.5, side_z)
					var book_idx: int = (seed_idx * 7 + bi * 5 + int(absf(side_z) * 10.0)) % 16
					var batch := shelf_book_batches[book_idx] as Array
					batch.append(Transform3D(b_rot.scaled(Vector3(bw, bh, 0.22)), bk_pos))
					bx += bw + 0.016
					bi += 1

	var add_reading_desk := func(wp: Vector3, yaw_deg: float, seed_idx: int):
		var d_rot := Basis(Vector3.UP, deg_to_rad(yaw_deg))
		var db := StaticBody3D.new()
		db.collision_layer = 1
		db.collision_mask = 0
		db.transform = Transform3D(d_rot, wp + Vector3(0.0, 0.575, 0.0))
		furn_root.add_child(db)
		var dcol := CollisionShape3D.new()
		dcol.shape = desk_col_shape
		db.add_child(dcol)

		# Heavy oak tabletop + 4 carved legs
		desk_xforms.append(Transform3D(d_rot.scaled(Vector3(1.56, 0.08, 0.86)), wp + Vector3(0.0, 0.78, 0.0)))
		for lx: float in [-0.68, 0.68]:
			for lz: float in [-0.34, 0.34]:
				desk_xforms.append(Transform3D(d_rot.scaled(Vector3(0.09, 0.76, 0.09)), wp + d_rot * Vector3(lx, 0.38, lz)))

		# Two wooden study chairs tucked neatly on opposite sides of the table
		for cz_s: float in [-0.52, 0.52]:
			var chair_p: Vector3 = wp + d_rot * Vector3(0.0, 0.0, cz_s)
			desk_xforms.append(Transform3D(d_rot.scaled(Vector3(0.46, 0.05, 0.44)), chair_p + Vector3(0.0, 0.44, 0.0)))
			desk_xforms.append(Transform3D(d_rot.scaled(Vector3(0.46, 0.50, 0.05)), chair_p + d_rot * Vector3(0.0, 0.70, cz_s * 0.38)))
			for clx: float in [-0.19, 0.19]:
				for clz: float in [-0.18, 0.18]:
					desk_xforms.append(Transform3D(d_rot.scaled(Vector3(0.045, 0.44, 0.045)), chair_p + d_rot * Vector3(clx, 0.22, clz)))

		# Open parchment manuscript, stacked real Turkish books & brass candlestick on table
		page_xforms.append(Transform3D((d_rot * Basis(Vector3.UP, 0.18)).scaled(Vector3(0.42, 0.03, 0.30)), wp + d_rot * Vector3(-0.22, 0.835, 0.04)))
		for bi in range(2):
			var book_idx: int = (seed_idx * 3 + bi * 5) % 16
			var dbatch := desk_book_batches[book_idx] as Array
			dbatch.append(Transform3D((d_rot * Basis(Vector3.UP, 0.3 * float(bi))).scaled(Vector3(0.28, 0.055, 0.22)), wp + d_rot * Vector3(0.36, 0.85 + float(bi) * 0.056, -0.14)))
		brass_xforms.append(Transform3D(d_rot.scaled(Vector3(0.11, 0.20, 0.11)), wp + d_rot * Vector3(0.42, 0.92, 0.18)))
		flame_xforms.append(Transform3D(d_rot.scaled(Vector3(0.04, 0.08, 0.04)), wp + d_rot * Vector3(0.42, 1.07, 0.18)))

	# Runner carpets (registered both visually AND for footstep surface checks)
	_carpet_rects_f1.clear()
	_carpet_rects_f2.clear()
	var runner_mat_spots: Array[Dictionary] = [
		{"f": 0, "cx": 0.0, "cz": -2.0, "w": 2.4, "d": 46.0},
		{"f": 0, "cx": 0.0, "cz": -4.0, "w": 20.0, "d": 2.4},
		{"f": 1, "cx": 0.0, "cz": -12.0, "w": 36.0, "d": 2.2},
		{"f": 1, "cx": 0.0, "cz": 4.0, "w": 36.0, "d": 2.2},
	]
	for cm: Dictionary in runner_mat_spots:
		var cw: float = float(cm["w"])
		var cd: float = float(cm["d"])
		var cx: float = float(cm["cx"])
		var cz: float = float(cm["cz"])
		var fl: int = int(cm["f"])
		var rect := Rect2(cx - cw * 0.5, cz - cd * 0.5, cw, cd)
		if fl == 0:
			_carpet_rects_f1.append(rect)
		else:
			_carpet_rects_f2.append(rect)

		var rug := MeshInstance3D.new()
		var rp := PlaneMesh.new()
		rp.size = Vector2(cw, cd)
		rug.mesh = rp
		rug.material_override = _mat_carpet
		rug.position = Vector3(cx, (FLOOR2_Y if fl == 1 else 0.0) + 0.012, cz)
		add_child(rug)

	# Wall bookshelves & ceiling timber beams across both floors
	var shelf_idx: int = 0
	for fl in [0, 1]:
		var floor_y: float = FLOOR2_Y if fl == 1 else 0.0
		for r in range(1, ROWS - 1):
			for c in range(1, COLS - 1):
				var v: int = int(MAP_F1[r][c]) if fl == 0 else int(MAP_F2[r][c])
				if v != 0:
					continue
				var wp := Vector3((float(c) - GRID_HALF_C) * CELL_SIZE, floor_y, (float(r) - GRID_HALF_R) * CELL_SIZE)

				var beam_y: float = TOTAL_HEIGHT - 0.14 if (fl == 1 or int(MAP_F2[r][c]) == 3) else FLOOR2_Y - 0.42
				beam_xforms.append(Transform3D(Basis().scaled(Vector3(CELL_SIZE, 0.24, 0.22)), Vector3(wp.x, beam_y, wp.z)))

				var dirs := _wall_dirs_floor(c, r, fl)
				for wdir in dirs:
					if fl == 0 and r == 1 and c == 8 and wdir == Vector2i(0, -1):
						continue
					if fl == 0 and r == 13 and c == 8 and wdir == Vector2i(0, 1):
						continue
					var face_key: String = "%d_%d_%d_%d_%d" % [c, r, fl, wdir.x, wdir.y]
					if reserved_faces.has(face_key):
						continue
					if (r * 3 + c * 5 + fl * 7 + wdir.x * 2 + wdir.y * 11) % 4 != 0:
						_shelf_faces[face_key] = true
						add_bookshelf_batched.call(wp, wdir, shelf_idx)
						shelf_idx += 1

				if (r + c * 2 + fl) % 8 == 0 and not (fl == 0 and r == 13 and c == 8) and not _is_island_tile(c, r, fl):
					var st_pos := wp + Vector3(_rng.randf_range(-0.55, 0.55), 0.0, _rng.randf_range(-0.55, 0.55))
					var bsb := StaticBody3D.new()
					bsb.collision_layer = 1
					bsb.collision_mask = 0
					bsb.position = st_pos + Vector3(0.0, 0.275, 0.0)
					furn_root.add_child(bsb)
					var bcol := CollisionShape3D.new()
					bcol.shape = book_stack_col_shape
					bsb.add_child(bcol)
					for bi in range(3):
						var byaw := float(bi) * 0.45 + _rng.randf_range(-0.3, 0.3)
						var book_idx: int = (r * 3 + c * 5 + bi * 7) % 16
						var dbatch := desk_book_batches[book_idx] as Array
						dbatch.append(Transform3D(Basis(Vector3.UP, byaw).scaled(Vector3(0.28, 0.055, 0.22)), st_pos + Vector3(0.0, 0.028 + float(bi) * 0.056, 0.0)))
					if (r + c) % 2 == 0:
						bone_xforms.append(Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.8, 0.8)).scaled(Vector3(0.18, 0.19, 0.21)), st_pos + Vector3(0.28, 0.095, 0.06)))

	# Free-standing double-sided bookcase islands in spacious halls (all solid!)
	var island_spots: Array[Dictionary] = [
		{"g": Vector3i(8, 6, 0), "yaw": 0.0},
		{"g": Vector3i(8, 8, 0), "yaw": 0.0},
		{"g": Vector3i(8, 11, 0), "yaw": 90.0},
		{"g": Vector3i(7, 2, 1), "yaw": 90.0},
		{"g": Vector3i(9, 2, 1), "yaw": 90.0},
	]
	for ii in range(island_spots.size()):
		var isp: Dictionary = island_spots[ii]
		var g := isp["g"] as Vector3i
		add_island_shelf.call(grid_to_world_floor(g.x, g.y, g.z), float(isp["yaw"]), 100 + ii)

	# Furnished Reading Desks + Wooden Chairs offset neatly so corridor centers stay open for smooth navigation
	var desk_spots: Array[Dictionary] = [
		{"g": Vector3i(6, 6, 0), "yaw": 0.0, "off": Vector3(-0.75, 0.0, 0.0)},
		{"g": Vector3i(10, 6, 0), "yaw": 0.0, "off": Vector3(0.75, 0.0, 0.0)},
		{"g": Vector3i(6, 8, 0), "yaw": 90.0, "off": Vector3(-0.75, 0.0, 0.0)},
		{"g": Vector3i(10, 8, 0), "yaw": 90.0, "off": Vector3(0.75, 0.0, 0.0)},
		{"g": Vector3i(2, 1, 0), "yaw": 0.0, "off": Vector3(0.0, 0.0, -0.55)},
		{"g": Vector3i(14, 1, 0), "yaw": 0.0, "off": Vector3(0.0, 0.0, -0.55)},
		{"g": Vector3i(2, 13, 0), "yaw": 90.0, "off": Vector3(0.0, 0.0, 0.60)},
		{"g": Vector3i(14, 13, 0), "yaw": 90.0, "off": Vector3(0.0, 0.0, 0.60)},
		{"g": Vector3i(2, 1, 1), "yaw": 0.0, "off": Vector3(0.0, 0.0, -0.55)},
		{"g": Vector3i(14, 1, 1), "yaw": 0.0, "off": Vector3(0.0, 0.0, -0.55)},
		{"g": Vector3i(7, 8, 1), "yaw": 0.0, "off": Vector3(-0.45, 0.0, 0.45)},
		{"g": Vector3i(9, 8, 1), "yaw": 0.0, "off": Vector3(0.45, 0.0, 0.45)},
	]
	for di in range(desk_spots.size()):
		var dsp: Dictionary = desk_spots[di]
		var dg := dsp["g"] as Vector3i
		var doff := dsp["off"] as Vector3
		var desk_wpos: Vector3 = grid_to_world_floor(dg.x, dg.y, dg.z) + doff
		var dyaw: float = float(dsp["yaw"])
		_desk_placements.append({"pos": desk_wpos, "yaw": dyaw})
		add_reading_desk.call(desk_wpos, dyaw, 200 + di)

	# Carved Oak Atrium Support Pillars framing Kat 1 -> Kat 2 balcony corners
	for pc: Vector2i in [Vector2i(5, 5), Vector2i(11, 5), Vector2i(5, 8), Vector2i(11, 8)]:
		var ppos: Vector3 = grid_to_world_floor(pc.x, pc.y, 0) + Vector3(1.6 if pc.x == 5 else -1.6, FLOOR2_Y * 0.5, 0.0)
		beam_xforms.append(Transform3D(Basis().scaled(Vector3(0.46, FLOOR2_Y, 0.46)), ppos))
		var pb := StaticBody3D.new()
		pb.collision_layer = 1
		pb.collision_mask = 0
		pb.position = ppos
		furn_root.add_child(pb)
		var pcol := CollisionShape3D.new()
		pcol.shape = pillar_col_shape
		pb.add_child(pcol)

	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	_add_mm_mesh(shelf_box_xforms, unit_box, _mat_shelf)
	_add_mm_mesh(backing_xforms, unit_box, _mat_trim)
	_add_mm_mesh(beam_xforms, unit_box, _mat_beam)
	_add_mm_mesh(desk_xforms, unit_box, _mat_shelf)
	_add_mm_mesh(page_xforms, unit_box, _mat_page)
	_add_mm_mesh(brass_xforms, unit_box, _mat_brass)
	_add_mm_mesh(flame_xforms, unit_box, _mat_lantern_glow)

	var shelf_book_mesh := _create_textured_book_mesh(false)
	var desk_book_mesh := _create_textured_book_mesh(true)
	for b_i: int in range(16):
		var s_raw := shelf_book_batches[b_i] as Array
		if not s_raw.is_empty():
			var s_xforms: Array[Transform3D] = []
			for xf in s_raw:
				s_xforms.append(xf as Transform3D)
			_add_mm_mesh(s_xforms, shelf_book_mesh, _book_materials[b_i], [], false)
		var d_raw := desk_book_batches[b_i] as Array
		if not d_raw.is_empty():
			var d_xforms: Array[Transform3D] = []
			for xf in d_raw:
				d_xforms.append(xf as Transform3D)
			_add_mm_mesh(d_xforms, desk_book_mesh, _book_materials[b_i], [], false)

	var skull_sphere := SphereMesh.new()
	skull_sphere.radius = 0.5
	skull_sphere.height = 1.0
	_add_mm_mesh(bone_xforms, skull_sphere, _mat_bone)

	# Grand Iron Chandelier + strategic Kat 1 & Kat 2 wing lights
	_spawn_atrium_chandelier(grid_to_world_floor(8, 6, 0) + Vector3(0.0, TOTAL_HEIGHT - 1.5, 0.0))
	_spawn_library_light(grid_to_world_floor(8, 13, 0) + Vector3(0.0, 2.8, 1.2), 0.95, 4.6, 1.0)
	_spawn_library_light(grid_to_world_floor(3, 8, 0) + Vector3(0.0, 3.8, 0.0), 0.95, 4.8, 2.2)
	_spawn_library_light(grid_to_world_floor(13, 8, 0) + Vector3(0.0, 3.8, 0.0), 0.95, 4.8, 4.1)
	_spawn_library_light(grid_to_world_floor(3, 6, 1) + Vector3(0.0, 3.2, 0.0), 0.95, 4.6, 5.2)
	_spawn_library_light(grid_to_world_floor(13, 6, 1) + Vector3(0.0, 3.2, 0.0), 0.95, 4.6, 6.3)


func _spawn_atrium_chandelier(pos: Vector3) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var chain := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.03
	cm.height = 1.6
	chain.mesh = cm
	chain.material_override = _mat_iron
	chain.position = Vector3(0.0, 0.8, 0.0)
	root.add_child(chain)

	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 1.05
	rm.outer_radius = 1.16
	ring.mesh = rm
	ring.material_override = _mat_iron
	root.add_child(ring)

	for ci in range(6):
		var a := float(ci) * TAU / 6.0
		var fl := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.055
		fm.height = 0.11
		fl.mesh = fm
		fl.material_override = _mat_lantern_glow
		fl.position = Vector3(cos(a) * 1.10, 0.14, sin(a) * 1.10)
		root.add_child(fl)

	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, -0.25, 0.0)
	lt.light_color = Color(1.0, 0.62, 0.28)
	lt.light_energy = 1.10
	lt.omni_range = 6.5
	lt.omni_attenuation = 1.45
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 22.0
	lt.distance_fade_length = 8.0
	root.add_child(lt)
	_sconce_lights.append({"light": lt, "base": 1.10, "phase": 0.4})


func _spawn_library_light(pos: Vector3, base_e: float, range_v: float, phase: float) -> void:
	var fl := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.06
	fm.height = 0.10
	fl.mesh = fm
	fl.material_override = _mat_lantern_glow
	fl.position = pos
	add_child(fl)

	var lt := OmniLight3D.new()
	lt.position = pos + Vector3(0.0, -0.1, 0.0)
	lt.light_color = Color(1.0, 0.60, 0.26)
	lt.light_energy = base_e
	lt.omni_range = range_v
	lt.omni_attenuation = 1.55
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 16.0
	lt.distance_fade_length = 6.0
	add_child(lt)
	_sconce_lights.append({"light": lt, "base": base_e, "phase": phase})


func _spawn_entrance_door() -> void:
	var door_pos := grid_to_world_floor(8, 13, 0) + Vector3(0.0, 0.0, CELL_SIZE * 0.5 - 0.14)
	var door_root := Node3D.new()
	door_root.position = door_pos
	add_child(door_root)

	var mat_door := StandardMaterial3D.new()
	mat_door.albedo_color = Color(0.16, 0.09, 0.05)
	mat_door.roughness = 0.68

	for px in [-1.28, 1.28]:
		var jamb := MeshInstance3D.new()
		var jm := BoxMesh.new()
		jm.size = Vector3(0.24, 3.25, 0.28)
		jamb.mesh = jm
		jamb.material_override = _mat_beam
		jamb.position = Vector3(float(px), 1.625, 0.0)
		door_root.add_child(jamb)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(2.85, 0.30, 0.30)
	lintel.mesh = lm
	lintel.material_override = _mat_beam
	lintel.position = Vector3(0.0, 3.28, 0.0)
	door_root.add_child(lintel)

	for lx in [-0.58, 0.58]:
		var leaf := MeshInstance3D.new()
		var lfm := BoxMesh.new()
		lfm.size = Vector3(1.12, 3.12, 0.14)
		leaf.mesh = lfm
		leaf.material_override = mat_door
		leaf.position = Vector3(float(lx), 1.56, 0.02)
		door_root.add_child(leaf)

		for ry in [0.65, 1.55, 2.55]:
			var strap := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(1.06, 0.08, 0.16)
			strap.mesh = sm
			strap.material_override = _mat_iron
			strap.position = Vector3(float(lx), float(ry), 0.02)
			door_root.add_child(strap)

		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.055
		rm.outer_radius = 0.085
		ring.mesh = rm
		ring.material_override = _mat_brass
		ring.position = Vector3(float(lx) * 0.28, 1.32, -0.08)
		ring.rotation_degrees.x = 90.0
		door_root.add_child(ring)


func _spawn_occult_stars_and_inscriptions() -> void:
	var floor_sigils := [
		{"type": 0, "pos": grid_to_world_floor(8, 7, 0) + Vector3(0.0, 0.018, 0.0), "size": 3.2, "col": Color(0.76, 0.54, 0.22, 0.72), "em": Color(0.45, 0.26, 0.08), "em_e": 0.45},
		{"type": 1, "pos": grid_to_world_floor(8, 2, 1) + Vector3(0.0, 0.018, 0.0), "size": 2.4, "col": Color(0.68, 0.18, 0.20, 0.75), "em": Color(0.48, 0.10, 0.10), "em_e": 0.45},
		{"type": 2, "pos": grid_to_world_floor(3, 1, 1) + Vector3(0.0, 0.018, 0.0), "size": 2.0, "col": Color(0.54, 0.30, 0.78, 0.72), "em": Color(0.32, 0.14, 0.55), "em_e": 0.45},
		{"type": 2, "pos": grid_to_world_floor(13, 1, 1) + Vector3(0.0, 0.018, 0.0), "size": 2.0, "col": Color(0.54, 0.30, 0.78, 0.72), "em": Color(0.32, 0.14, 0.55), "em_e": 0.45},
	]
	for fs: Dictionary in floor_sigils:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _create_star_sigil_texture(int(fs["type"]), fs["col"] as Color)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = fs["em"] as Color
		mat.emission_energy_multiplier = float(fs["em_e"])
		var m := MeshInstance3D.new()
		var p := PlaneMesh.new()
		var sz: float = float(fs["size"])
		p.size = Vector2(sz, sz)
		m.mesh = p
		m.material_override = mat
		m.position = fs["pos"] as Vector3
		add_child(m)

	if _arabic_font == null:
		return

	var spots: Array[Vector3i] = [
		Vector3i(8, 11, 0), Vector3i(4, 11, 0), Vector3i(12, 11, 0),
		Vector3i(1, 5, 0), Vector3i(15, 5, 0), Vector3i(8, 3, 0),
		Vector3i(4, 3, 1), Vector3i(12, 3, 1), Vector3i(8, 9, 1)
	]
	var size_palette: Array[float] = [0.0092, 0.0028, 0.0064, 0.0036, 0.0102]
	var idx: int = 0
	for cell: Vector3i in spots:
		var dirs: Array[Vector2i] = _wall_dirs_floor(cell.x, cell.y, cell.z)
		if dirs.is_empty():
			continue
		var wdir: Vector2i = dirs[idx % dirs.size()]
		var wp: Vector3 = grid_to_world_floor(cell.x, cell.y, cell.z)
		var wall_normal := Vector3(float(wdir.x), 0.0, float(wdir.y))
		var wall_tangent := Vector3(-float(wdir.y), 0.0, float(wdir.x))
		var wall_yaw: float = atan2(-float(wdir.x), -float(wdir.y))
		var lbl := Label3D.new()
		lbl.text = LIBRARY_ARABIC_WORDS[idx % LIBRARY_ARABIC_WORDS.size()]
		lbl.font = _arabic_font
		lbl.font_size = 88
		lbl.pixel_size = size_palette[idx % size_palette.size()]
		lbl.text_direction = TextServer.DIRECTION_RTL
		lbl.modulate = Color(0.70, 0.56, 0.36, 0.78)
		lbl.outline_modulate = Color(0.04, 0.03, 0.03, 0.65)
		lbl.outline_size = 4
		lbl.shaded = true
		lbl.position = wp + wall_normal * (CELL_SIZE * 0.5 - 0.03) + wall_tangent * _rng.randf_range(-0.6, 0.6) + Vector3(0.0, 3.45, 0.0)
		lbl.rotation.y = wall_yaw
		lbl.rotation.z = deg_to_rad(_rng.randf_range(-12.0, 12.0))
		add_child(lbl)
		idx += 1


func _spawn_dust_motes() -> void:
	var mat_dust := StandardMaterial3D.new()
	mat_dust.albedo_color = Color(0.75, 0.70, 0.62, 0.30)
	mat_dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mote := SphereMesh.new()
	mote.radius = 0.016
	mote.height = 0.032
	mote.radial_segments = 4
	mote.rings = 2
	mote.material = mat_dust

	for pos in [Vector3(0.0, 3.5, -4.0), Vector3(-14.0, 2.2, 6.0), Vector3(14.0, 2.2, 6.0)]:
		var p := CPUParticles3D.new()
		p.position = pos
		p.amount = 24
		p.lifetime = 5.5
		p.preprocess = 1.5
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(11.0, 3.0, 12.0)
		p.gravity = Vector3(0.0, -0.012, 0.0)
		p.initial_velocity_min = 0.03
		p.initial_velocity_max = 0.12
		p.spread = 180.0
		p.mesh = mote
		add_child(p)


func _spawn_exit_gate() -> void:
	exit_gate = EXIT_GATE_SCENE.instantiate() as Node3D
	exit_gate.position = grid_to_world_floor(8, 0, 0)
	add_child(exit_gate)


func _wall_dirs_floor(c: int, r: int, f: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nc: int = c + dir.x
		var nr: int = r + dir.y
		if nr >= 0 and nr < ROWS and nc >= 0 and nc < COLS:
			var v: int = int(MAP_F1[nr][nc]) if f == 0 else int(MAP_F2[nr][nc])
			if v == 1:
				out.append(dir)
	return out


func _is_furnished_tile(g: Vector3i) -> bool:
	# Keep random traps/lockers out of island shelf, desk, bed, chest, cabinet & crate footprints
	var blocked: Array[Vector3i] = [
		Vector3i(8, 6, 0), Vector3i(8, 8, 0), Vector3i(8, 11, 0),
		Vector3i(7, 2, 1), Vector3i(9, 2, 1),
		Vector3i(6, 6, 0), Vector3i(10, 6, 0), Vector3i(6, 8, 0), Vector3i(10, 8, 0),
		Vector3i(2, 1, 0), Vector3i(14, 1, 0), Vector3i(2, 13, 0), Vector3i(14, 13, 0),
		Vector3i(5, 5, 0), Vector3i(11, 5, 0), Vector3i(2, 1, 1), Vector3i(14, 1, 1),
		Vector3i(7, 8, 1), Vector3i(9, 8, 1),
		Vector3i(1, 8, 0), Vector3i(15, 8, 0), Vector3i(1, 1, 1), Vector3i(15, 1, 1),
		Vector3i(1, 1, 0), Vector3i(15, 1, 0), Vector3i(6, 1, 0), Vector3i(10, 1, 0),
		Vector3i(1, 13, 0), Vector3i(15, 13, 0), Vector3i(5, 1, 1), Vector3i(11, 1, 1),
		Vector3i(1, 5, 1), Vector3i(15, 5, 1), Vector3i(1, 12, 1), Vector3i(15, 12, 1),
		Vector3i(1, 7, 0), Vector3i(15, 7, 0), Vector3i(7, 11, 0), Vector3i(9, 11, 0),
		Vector3i(8, 12, 1),
		Vector3i(4, 1, 0), Vector3i(12, 1, 0), Vector3i(1, 10, 0), Vector3i(15, 10, 0),
		Vector3i(5, 13, 0), Vector3i(11, 13, 0),
		Vector3i(4, 1, 1), Vector3i(8, 1, 1), Vector3i(12, 1, 1), Vector3i(5, 12, 1), Vector3i(11, 12, 1)
	]
	return blocked.has(g)


func _pick_tiles_3d(count: int, spacing: int, taken: Array[Vector3i], require_wall: bool = false, split_floors: bool = false) -> Array[Vector3i]:
	if count <= 0:
		var empty: Array[Vector3i] = []
		return empty
	var f1_pool: Array[Vector3i] = []
	var f2_pool: Array[Vector3i] = []
	for k in _graph_nodes.keys():
		var g := k as Vector3i
		if int(MAP_F1[g.y][g.x]) == 4 or int(MAP_F1[g.y][g.x]) == 2:
			continue
		if _is_furnished_tile(g):
			continue
		if g.z == 0 and Vector2(float(g.x - 8), float(g.y - 13)).length() < 3.5:
			continue
		if g.z == 0 and Vector2(float(g.x - 8), float(g.y - 1)).length() < 2.2:
			continue
		if require_wall and _wall_dirs_floor(g.x, g.y, g.z).is_empty():
			continue
		if g.z == 0:
			f1_pool.append(g)
		else:
			f2_pool.append(g)

	for i in range(f1_pool.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector3i = f1_pool[i]
		f1_pool[i] = f1_pool[j]
		f1_pool[j] = tmp

	for i in range(f2_pool.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector3i = f2_pool[i]
		f2_pool[i] = f2_pool[j]
		f2_pool[j] = tmp

	var chosen: Array[Vector3i] = []
	var f2_target: int = count / 2 if split_floors else 0
	if split_floors and count > 0:
		for s in range(spacing, -1, -1):
			for t in f2_pool:
				if chosen.size() >= f2_target:
					break
				var ok := true
				for o in taken:
					if o == t or (o.z == t.z and Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s)):
						ok = false
						break
				for o in chosen:
					if o == t or (o.z == t.z and Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s)):
						ok = false
						break
				if ok:
					chosen.append(t)
			if chosen.size() >= f2_target:
				break

	var merged: Array[Vector3i] = []
	merged.append_array(f1_pool)
	merged.append_array(f2_pool)
	for i in range(merged.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector3i = merged[i]
		merged[i] = merged[j]
		merged[j] = tmp

	for s in range(spacing, -1, -1):
		if chosen.size() >= count:
			break
		for t in merged:
			if chosen.size() >= count:
				break
			var ok := true
			for o in taken:
				if o == t or (o.z == t.z and Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s)):
					ok = false
					break
			if not ok:
				continue
			for o in chosen:
				if o == t or (o.z == t.z and Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s)):
					ok = false
					break
			if ok:
				chosen.append(t)
	return chosen


func _spawn_library_bed(pos: Vector3, yaw_deg: float) -> Vector3:
	var bed := StaticBody3D.new()
	bed.collision_layer = 1
	bed.collision_mask = 0
	bed.position = pos
	bed.rotation_degrees.y = yaw_deg
	add_child(bed)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.36, 1.35, 2.26)
	col.shape = cs
	col.position = Vector3(0.0, 0.675, 0.0)
	bed.add_child(col)

	for px: float in [-0.60, 0.60]:
		for pz: float in [-1.02, 1.02]:
			var post_h: float = 1.20 if pz < 0.0 else 0.76
			var post := MeshInstance3D.new()
			var pm_c := CylinderMesh.new()
			pm_c.top_radius = 0.050
			pm_c.bottom_radius = 0.060
			pm_c.height = post_h
			post.mesh = pm_c
			post.material_override = _mat_shelf
			post.position = Vector3(px, post_h * 0.5, pz)
			bed.add_child(post)

			var finial := MeshInstance3D.new()
			var fnm := SphereMesh.new()
			fnm.radius = 0.055
			fnm.height = 0.11
			finial.mesh = fnm
			finial.material_override = _mat_brass
			finial.position = Vector3(px, post_h + 0.035, pz)
			bed.add_child(finial)

	var headboard := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(1.18, 0.74, 0.09)
	headboard.mesh = hbm
	headboard.material_override = _mat_shelf
	headboard.position = Vector3(0.0, 0.70, -1.02)
	bed.add_child(headboard)

	var footboard := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.18, 0.34, 0.08)
	footboard.mesh = fbm
	footboard.material_override = _mat_shelf
	footboard.position = Vector3(0.0, 0.45, 1.02)
	bed.add_child(footboard)

	var frame := MeshInstance3D.new()
	var frm := BoxMesh.new()
	frm.size = Vector3(1.24, 0.18, 2.02)
	frame.mesh = frm
	frame.material_override = _mat_beam
	frame.position = Vector3(0.0, 0.28, 0.0)
	bed.add_child(frame)

	var mattress := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(1.14, 0.24, 1.94)
	mattress.mesh = mm
	mattress.material_override = _mat_mattress
	mattress.position = Vector3(0.0, 0.46, 0.0)
	bed.add_child(mattress)

	var blanket := MeshInstance3D.new()
	var blm := BoxMesh.new()
	blm.size = Vector3(1.18, 0.09, 1.32)
	blanket.mesh = blm
	blanket.material_override = _mat_blanket
	blanket.position = Vector3(0.0, 0.59, 0.29)
	bed.add_child(blanket)

	for plx: float in [-0.28, 0.28]:
		var pillow := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.46, 0.14, 0.36)
		pillow.mesh = pm
		pillow.material_override = _mat_pillow
		pillow.position = Vector3(plx, 0.61, -0.74)
		bed.add_child(pillow)

	return pos


func _spawn_library_cabinet_or_crates(pos: Vector3, yaw_deg: float, is_cabinet: bool) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	sb.rotation_degrees.y = yaw_deg
	add_child(sb)

	if is_cabinet:
		var col := CollisionShape3D.new()
		var cs := BoxShape3D.new()
		cs.size = Vector3(1.30, 2.18, 0.60)
		col.shape = cs
		col.position = Vector3(0.0, 1.09, 0.0)
		sb.add_child(col)

		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.22, 2.06, 0.52)
		body.mesh = bm
		body.material_override = _mat_shelf
		body.position = Vector3(0.0, 1.03, 0.0)
		sb.add_child(body)

		for dx: float in [-0.28, 0.28]:
			var door_panel := MeshInstance3D.new()
			var dpm := BoxMesh.new()
			dpm.size = Vector3(0.50, 1.68, 0.04)
			door_panel.mesh = dpm
			door_panel.material_override = _mat_beam
			door_panel.position = Vector3(dx, 1.03, 0.27)
			sb.add_child(door_panel)

			var knob := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = 0.026
			km.height = 0.052
			knob.mesh = km
			knob.material_override = _mat_brass
			knob.position = Vector3(dx * 0.28, 1.03, 0.30)
			sb.add_child(knob)
	else:
		var col := CollisionShape3D.new()
		var cs := BoxShape3D.new()
		cs.size = Vector3(1.08, 1.15, 0.86)
		col.shape = cs
		col.position = Vector3(0.0, 0.575, 0.0)
		sb.add_child(col)

		var crate := MeshInstance3D.new()
		var c1m := BoxMesh.new()
		c1m.size = Vector3(0.60, 0.60, 0.60)
		crate.mesh = c1m
		crate.material_override = _mat_beam
		crate.position = Vector3(-0.20, 0.30, 0.0)
		sb.add_child(crate)

		var barrel := MeshInstance3D.new()
		var brm := CylinderMesh.new()
		brm.top_radius = 0.23
		brm.bottom_radius = 0.24
		brm.height = 0.74
		barrel.mesh = brm
		barrel.material_override = _mat_shelf
		barrel.position = Vector3(0.30, 0.37, 0.05)
		sb.add_child(barrel)


func _spawn_library_chest(pos: Vector3, yaw_deg: float) -> Node3D:
	var chest := CHEST_SCENE.instantiate() as Node3D
	chest.position = pos
	chest.rotation_degrees.y = yaw_deg
	add_child(chest)
	return chest


func _spawn_library_drawer(pos: Vector3, yaw_deg: float) -> Node3D:
	var dr := DRAWER_SCENE.instantiate() as Node3D
	dr.position = pos
	dr.rotation_degrees.y = yaw_deg
	add_child(dr)
	return dr


func _spawn_library_loot_cabinet(pos: Vector3, yaw_deg: float) -> Node3D:
	var cab := LOOT_CABINET_SCENE.instantiate() as Node3D
	cab.position = pos
	cab.rotation_degrees.y = yaw_deg
	add_child(cab)
	return cab


func _spawn_dynamic_entities() -> void:
	var d: Dictionary = GameConfig.get_diff()
	var taken: Array[Vector3i] = []

	# 1. Place library Beds/Cots, Cabinets, Crates, and Chests across Kat 1 & Kat 2
	var lib_bed_specs: Array[Dictionary] = [
		{"g": Vector3i(1, 8, 0), "off": Vector3(-0.85, 0.0, 0.0), "yaw": 90.0},
		{"g": Vector3i(15, 8, 0), "off": Vector3(0.85, 0.0, 0.0), "yaw": -90.0},
		{"g": Vector3i(1, 1, 1), "off": Vector3(-0.85, 0.0, -0.55), "yaw": 90.0},
		{"g": Vector3i(15, 1, 1), "off": Vector3(0.85, 0.0, -0.55), "yaw": -90.0},
	]
	var bed_positions: Array[Vector3] = []
	for bs: Dictionary in lib_bed_specs:
		var g: Vector3i = bs["g"] as Vector3i
		var bpos: Vector3 = grid_to_world_floor(g.x, g.y, g.z) + (bs["off"] as Vector3)
		bed_positions.append(_spawn_library_bed(bpos, float(bs["yaw"])))

	var lib_prop_specs: Array[Dictionary] = [
		{"g": Vector3i(1, 7, 0), "off": Vector3(-1.10, 0.0, -0.85), "yaw": 20.0, "cab": false},
		{"g": Vector3i(15, 7, 0), "off": Vector3(1.10, 0.0, -0.85), "yaw": -20.0, "cab": false},
		{"g": Vector3i(7, 11, 0), "off": Vector3(-1.25, 0.0, 0.0), "yaw": 90.0, "cab": true},
		{"g": Vector3i(9, 11, 0), "off": Vector3(1.25, 0.0, 0.0), "yaw": -90.0, "cab": true},
		{"g": Vector3i(1, 10, 0), "off": Vector3(-1.55, 0.0, 0.0), "yaw": 90.0, "cab": true},
		{"g": Vector3i(15, 10, 0), "off": Vector3(1.55, 0.0, 0.0), "yaw": -90.0, "cab": true},
		{"g": Vector3i(8, 12, 1), "off": Vector3(0.0, 0.0, 1.35), "yaw": 180.0, "cab": true},
		{"g": Vector3i(8, 1, 1), "off": Vector3(0.0, 0.0, -1.55), "yaw": 0.0, "cab": true},
	]
	var loot_cabinets: Array[Node3D] = []
	for ps: Dictionary in lib_prop_specs:
		var pg: Vector3i = ps["g"] as Vector3i
		var ppos: Vector3 = grid_to_world_floor(pg.x, pg.y, pg.z) + (ps["off"] as Vector3)
		if bool(ps["cab"]):
			loot_cabinets.append(_spawn_library_loot_cabinet(ppos, float(ps["yaw"])))
		else:
			_spawn_library_cabinet_or_crates(ppos, float(ps["yaw"]), false)

	var lib_drawer_specs: Array[Dictionary] = [
		{"g": Vector3i(4, 1, 0), "off": Vector3(1.60, 0.0, -0.40), "yaw": -90.0},
		{"g": Vector3i(12, 1, 0), "off": Vector3(-1.60, 0.0, -0.40), "yaw": 90.0},
		{"g": Vector3i(5, 13, 0), "off": Vector3(0.0, 0.0, 1.60), "yaw": 180.0},
		{"g": Vector3i(11, 13, 0), "off": Vector3(0.0, 0.0, 1.60), "yaw": 180.0},
		{"g": Vector3i(4, 1, 1), "off": Vector3(0.0, 0.0, -1.60), "yaw": 0.0},
		{"g": Vector3i(12, 1, 1), "off": Vector3(0.0, 0.0, -1.60), "yaw": 0.0},
		{"g": Vector3i(5, 12, 1), "off": Vector3(0.0, 0.0, 1.60), "yaw": 180.0},
		{"g": Vector3i(11, 12, 1), "off": Vector3(0.0, 0.0, 1.60), "yaw": 180.0},
	]
	var drawers: Array[Node3D] = []
	for ds: Dictionary in lib_drawer_specs:
		var dg: Vector3i = ds["g"] as Vector3i
		drawers.append(_spawn_library_drawer(grid_to_world_floor(dg.x, dg.y, dg.z) + (ds["off"] as Vector3), float(ds["yaw"])))

	var lib_chest_specs: Array[Dictionary] = [
		{"g": Vector3i(1, 1, 0), "off": Vector3(-0.85, 0.0, -1.05), "yaw": 0.0},
		{"g": Vector3i(15, 1, 0), "off": Vector3(0.85, 0.0, -1.05), "yaw": 0.0},
		{"g": Vector3i(6, 1, 0), "off": Vector3(-1.15, 0.0, -0.95), "yaw": 90.0},
		{"g": Vector3i(10, 1, 0), "off": Vector3(1.15, 0.0, -0.95), "yaw": -90.0},
		{"g": Vector3i(1, 13, 0), "off": Vector3(-0.90, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector3i(15, 13, 0), "off": Vector3(0.90, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector3i(5, 1, 1), "off": Vector3(1.05, 0.0, -1.05), "yaw": -90.0},
		{"g": Vector3i(11, 1, 1), "off": Vector3(-1.05, 0.0, -1.05), "yaw": 90.0},
		{"g": Vector3i(1, 5, 1), "off": Vector3(-1.15, 0.0, 0.0), "yaw": 90.0},
		{"g": Vector3i(15, 5, 1), "off": Vector3(1.15, 0.0, 0.0), "yaw": -90.0},
		{"g": Vector3i(1, 12, 1), "off": Vector3(-0.90, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector3i(15, 12, 1), "off": Vector3(0.90, 0.0, 1.15), "yaw": 180.0},
	]
	var chests: Array[Node3D] = []
	for cs: Dictionary in lib_chest_specs:
		var cg: Vector3i = cs["g"] as Vector3i
		chests.append(_spawn_library_chest(grid_to_world_floor(cg.x, cg.y, cg.z) + (cs["off"] as Vector3), float(cs["yaw"])))

	var desk_loot_spots: Array[Vector3] = [
		grid_to_world_floor(6, 6, 0) + Vector3(-0.75, 0.0, 0.0),
		grid_to_world_floor(10, 6, 0) + Vector3(0.75, 0.0, 0.0),
		grid_to_world_floor(2, 13, 0) + Vector3(0.0, 0.0, 0.60),
		grid_to_world_floor(14, 13, 0) + Vector3(0.0, 0.0, 0.60),
		grid_to_world_floor(7, 8, 1) + Vector3(-0.45, 0.0, 0.45),
		grid_to_world_floor(9, 8, 1) + Vector3(0.45, 0.0, 0.45),
	]

	# Spawn 6 creepy framed pictures and 6 inspectable real Turkish classic books across the 12 reading desks
	var lib_photo_specs: Array[Dictionary] = [
		{"desk": 0, "var": "library", "title": "Lanetli Okuma Salonu", "sub": "Karanlık Kütüphane · 1952", "cap": "Kütüphanenin orta galerisi gece yarısından sonra çekilmiş. Üst korkuluktan sarkan figür net seçiliyor."},
		{"desk": 2, "var": "ritual", "title": "Yasak Mühür Eskizi", "sub": "Arşiv Dosyası · Kat 1", "cap": "Sayfanın köşesine kanla çizilmiş tılsım şeması. Altındaki notta: 'Kitapları değil gölgeleri dinle'."},
		{"desk": 4, "var": "corridor", "title": "Alt Mahzen Geçidi", "sub": "Kara Mahzen Bağlantısı", "cap": "Medrese odalarının Unutulan Arşiv'e bağlandığı taş geçit. Bekçinin feneri o anda sönmüş."},
		{"desk": 6, "var": "family", "title": "Kütüphaneci Ailesi", "sub": "Kaybolan Kayıtlar", "cap": "Eski kütüphane bekçisi ve ailesi. Tüm yüzler tırnak izleriyle derin biçimde kazınmış."},
		{"desk": 8, "var": "ritual", "title": "Üst Kat Tılsımı", "sub": "Kat 2 · Galeri Notu", "cap": "Mezzanin katında mum ışığında çizilen gece dairesi. Mürekkep hala nemli görünüyor."},
		{"desk": 10, "var": "library", "title": "Gece Nöbeti Kare-7", "sub": "Kat 2 · Arşiv", "cap": "İki raf arasında uzun kolları yere değen gölge kadraja yakalanmış."},
	]
	for p_spec: Dictionary in lib_photo_specs:
		var di: int = int(p_spec["desk"])
		if di >= _desk_placements.size():
			continue
		var dp: Dictionary = _desk_placements[di]
		var dpos: Vector3 = dp["pos"] as Vector3
		var dyaw: float = float(dp["yaw"])
		var d_rot := Basis(Vector3.UP, deg_to_rad(dyaw))
		var pic := PICTURE_SCENE.instantiate() as Node3D
		pic.set("item_mode", "picture")
		pic.set("variant_key", String(p_spec["var"]))
		pic.set("item_title", String(p_spec["title"]))
		pic.set("item_subtitle", String(p_spec["sub"]))
		pic.set("item_caption", String(p_spec["cap"]))
		pic.position = dpos + d_rot * Vector3(-0.46, 0.822, -0.20)
		pic.rotation_degrees.y = dyaw + 18.0
		add_child(pic)

	var lib_book_specs: Array[Dictionary] = [
		{"desk": 1, "var": "book_0", "title": "Beyaz Gemi", "sub": "Cengiz Aytmatov · Ötüken Neşriyat", "cap": "Issık Göl kıyısında dedesiyle yaşayan küçük bir çocuğun, dürbünle izlediği beyaz gemiye dair hüzünlü düşleri."},
		{"desk": 3, "var": "book_1", "title": "Fareler ve İnsanlar", "sub": "John Steinbeck · Sel Yayıncılık", "cap": "Büyük Buhran yıllarında bir çiftlik hayali kuran George ve Lennie'nin sarsıcı dostluk ve kader hikayesi."},
		{"desk": 5, "var": "book_2", "title": "Kürk Mantolu Madonna", "sub": "Sabahattin Ali · Yapı Kredi Yayınları", "cap": "Raif Efendi'nin Berlin yıllarından kalan siyah kaplı defteri ve Maria Puder'e duyduğu sessiz aşk."},
		{"desk": 7, "var": "book_3", "title": "Suç ve Ceza", "sub": "Fyodor Dostoyevski · İş Bankası Kültür", "cap": "Raskolnikov'un Petersburg'un karanlık sokaklarında vicdanı ve adalet duygusuyla hesaplaşmasını anlatan klasik."},
		{"desk": 9, "var": "book_4", "title": "1984", "sub": "George Orwell · Can Yayınları", "cap": "Büyük Birader'in her hareketi izlediği distopik düzende hakikati arayan Winston Smith'in günlüğü."},
		{"desk": 11, "var": "book_11", "title": "Saatleri Ayarlama Enstitüsü", "sub": "Ahmet Hamdi Tanpınar · Dergâh Yayınları", "cap": "Hayri İrdal'ın modernleşme sancıları içinde zamanı ve toplumu hicveden Türk edebiyatı başyapıtı."},
	]
	for b_spec: Dictionary in lib_book_specs:
		var di: int = int(b_spec["desk"])
		if di >= _desk_placements.size():
			continue
		var dp: Dictionary = _desk_placements[di]
		var dpos: Vector3 = dp["pos"] as Vector3
		var dyaw: float = float(dp["yaw"])
		var d_rot := Basis(Vector3.UP, deg_to_rad(dyaw))
		var hbook := PICTURE_SCENE.instantiate() as Node3D
		hbook.set("item_mode", "book")
		hbook.set("variant_key", String(b_spec["var"]))
		hbook.set("item_title", String(b_spec["title"]))
		hbook.set("item_subtitle", String(b_spec["sub"]))
		hbook.set("item_caption", String(b_spec["cap"]))
		hbook.position = dpos + d_rot * Vector3(-0.48, 0.822, -0.18)
		hbook.rotation_degrees.y = dyaw - 14.0
		add_child(hbook)

	for i in range(bed_positions.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_b: Vector3 = bed_positions[i]
		bed_positions[i] = bed_positions[j]
		bed_positions[j] = tmp_b

	for i in range(chests.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_c: Node3D = chests[i]
		chests[i] = chests[j]
		chests[j] = tmp_c

	for i in range(drawers.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_dr: Node3D = drawers[i]
		drawers[i] = drawers[j]
		drawers[j] = tmp_dr

	for i in range(loot_cabinets.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_lc: Node3D = loot_cabinets[i]
		loot_cabinets[i] = loot_cabinets[j]
		loot_cabinets[j] = tmp_lc

	for i in range(desk_loot_spots.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_d: Vector3 = desk_loot_spots[i]
		desk_loot_spots[i] = desk_loot_spots[j]
		desk_loot_spots[j] = tmp_d

	# 2. Distribute Spells (Büyüler) across Chests, Drawers, Loot Cabinets, Beds, Reading Desks, and remaining floors
	var total_notes: int = int(d["notes"])
	var chest_note_count: int = 1 if total_notes <= 2 else (2 if total_notes <= 5 else 3)
	var drawer_note_count: int = 1 if total_notes <= 2 else (1 if total_notes <= 5 else 3)
	var cab_note_count: int = 0 if total_notes <= 2 else (1 if total_notes <= 5 else 2)
	var bed_note_count: int = 0 if total_notes <= 2 else 1
	chest_note_count = mini(chest_note_count, chests.size())
	drawer_note_count = mini(drawer_note_count, drawers.size())
	cab_note_count = mini(cab_note_count, loot_cabinets.size())
	bed_note_count = mini(bed_note_count, bed_positions.size())
	var open_note_count: int = maxi(0, total_notes - chest_note_count - drawer_note_count - cab_note_count - bed_note_count)

	var scrolls_holder := get_parent().get_node_or_null("Scrolls")
	if scrolls_holder == null:
		scrolls_holder = self

	var note_idx: int = 0
	for ci in range(chest_note_count):
		var ch: Node3D = chests[ci]
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = ch.position
		sc.set("is_spell", true)
		sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
		if sc.has_method("prepare_for_chest"):
			sc.call("prepare_for_chest")
		scrolls_holder.add_child(sc)
		if ch.has_method("assign_loot"):
			ch.call("assign_loot", "scroll", sc)
		note_idx += 1

	for di in range(drawer_note_count):
		var dr: Node3D = drawers[di]
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = dr.position
		sc.set("is_spell", true)
		sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
		if sc.has_method("prepare_for_chest"):
			sc.call("prepare_for_chest")
		scrolls_holder.add_child(sc)
		if dr.has_method("assign_loot"):
			dr.call("assign_loot", "scroll", sc)
		note_idx += 1

	for lci in range(cab_note_count):
		var cab: Node3D = loot_cabinets[lci]
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = cab.position
		sc.set("is_spell", true)
		sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
		if sc.has_method("prepare_for_chest"):
			sc.call("prepare_for_chest")
		scrolls_holder.add_child(sc)
		if cab.has_method("assign_loot"):
			cab.call("assign_loot", "scroll", sc)
		note_idx += 1

	for bi in range(bed_note_count):
		var b_pos: Vector3 = bed_positions[bi]
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = b_pos
		sc.set("custom_base_y", 0.86)
		sc.set("is_spell", true)
		sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
		scrolls_holder.add_child(sc)
		note_idx += 1

	var used_desks: int = 0
	while open_note_count > 0 and used_desks < desk_loot_spots.size():
		var d_pos: Vector3 = desk_loot_spots[used_desks]
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = d_pos
		sc.set("custom_base_y", 1.00)
		sc.set("is_spell", true)
		sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
		scrolls_holder.add_child(sc)
		note_idx += 1
		used_desks += 1
		open_note_count -= 1

	if open_note_count > 0:
		var spell_tiles := _pick_tiles_3d(open_note_count, int(d["note_spacing"]), taken, false, true)
		taken.append_array(spell_tiles)
		for t: Vector3i in spell_tiles:
			var sc := SCROLL_SCENE.instantiate() as Node3D
			sc.position = grid_to_world_floor(t.x, t.y, t.z)
			sc.set("is_spell", true)
			sc.set("prayer_title", "Kadim Büyü %d" % (note_idx + 1))
			sc.set("prayer_text", GameConfig.SPELLS[note_idx % GameConfig.SPELLS.size()])
			scrolls_holder.add_child(sc)
			note_idx += 1

	# 3. Gas canisters across Chests, Drawers, Loot Cabinets, Beds, and Reading Desks
	var total_bats: int = int(d["batteries"])
	var rem_bats: int = total_bats
	var chest_bat_idx: int = chest_note_count
	var drawer_bat_idx: int = drawer_note_count
	var cab_bat_idx: int = cab_note_count
	var b_idx: int = bed_note_count
	var d_idx: int = used_desks

	var round_robin_pass: int = 0
	while rem_bats > 0 and round_robin_pass < 24:
		round_robin_pass += 1
		if rem_bats > 0 and drawer_bat_idx < drawers.size():
			var dr_b: Node3D = drawers[drawer_bat_idx]
			var bat_d := BATTERY_SCENE.instantiate() as Node3D
			bat_d.add_to_group("batteries")
			bat_d.position = dr_b.position
			if bat_d.has_method("prepare_for_chest"):
				bat_d.call("prepare_for_chest")
			add_child(bat_d)
			if dr_b.has_method("assign_loot"):
				dr_b.call("assign_loot", "battery", bat_d)
			drawer_bat_idx += 1
			rem_bats -= 1
		if rem_bats > 0 and cab_bat_idx < loot_cabinets.size():
			var cab_b: Node3D = loot_cabinets[cab_bat_idx]
			var bat_c := BATTERY_SCENE.instantiate() as Node3D
			bat_c.add_to_group("batteries")
			bat_c.position = cab_b.position
			if bat_c.has_method("prepare_for_chest"):
				bat_c.call("prepare_for_chest")
			add_child(bat_c)
			if cab_b.has_method("assign_loot"):
				cab_b.call("assign_loot", "battery", bat_c)
			cab_bat_idx += 1
			rem_bats -= 1
		if rem_bats > 0 and chest_bat_idx < chests.size():
			var ch_b: Node3D = chests[chest_bat_idx]
			var bat_ch := BATTERY_SCENE.instantiate() as Node3D
			bat_ch.add_to_group("batteries")
			bat_ch.position = ch_b.position
			if bat_ch.has_method("prepare_for_chest"):
				bat_ch.call("prepare_for_chest")
			add_child(bat_ch)
			if ch_b.has_method("assign_loot"):
				ch_b.call("assign_loot", "battery", bat_ch)
			chest_bat_idx += 1
			rem_bats -= 1
		if rem_bats > 0 and b_idx < bed_positions.size():
			var bat_bed := BATTERY_SCENE.instantiate() as Node3D
			bat_bed.add_to_group("batteries")
			bat_bed.position = bed_positions[b_idx]
			bat_bed.set("custom_base_y", 0.84)
			add_child(bat_bed)
			b_idx += 1
			rem_bats -= 1
		if rem_bats > 0 and d_idx < desk_loot_spots.size():
			var bat_dsk := BATTERY_SCENE.instantiate() as Node3D
			bat_dsk.add_to_group("batteries")
			bat_dsk.position = desk_loot_spots[d_idx]
			bat_dsk.set("custom_base_y", 0.98)
			add_child(bat_dsk)
			d_idx += 1
			rem_bats -= 1

	var trap_count := maxi(3, int(d["traps"]))
	if trap_count > 0:
		var trap_tiles := _pick_tiles_3d(trap_count, 2, taken, false, true)
		taken.append_array(trap_tiles)
		for t in trap_tiles:
			var tr := TRAP_SCENE.instantiate() as Node3D
			tr.add_to_group("traps")
			tr.position = grid_to_world_floor(t.x, t.y, t.z)
			add_child(tr)

	var locker_count := int(d["lockers"])
	if locker_count > 0:
		var locker_tiles := _pick_tiles_3d(locker_count, 3, taken, true, true)
		for t: Vector3i in locker_tiles:
			var dirs: Array[Vector2i] = _wall_dirs_floor(t.x, t.y, t.z)
			var free_dirs: Array[Vector2i] = []
			for wd: Vector2i in dirs:
				if _shelf_faces.has("%d_%d_%d_%d_%d" % [t.x, t.y, t.z, wd.x, wd.y]):
					continue
				var opp_c: int = t.x - wd.x
				var opp_r: int = t.y - wd.y
				if opp_r >= 0 and opp_r < ROWS and opp_c >= 0 and opp_c < COLS:
					var opp_v: int = int(MAP_F1[opp_r][opp_c]) if t.z == 0 else int(MAP_F2[opp_r][opp_c])
					if opp_v == 0:
						free_dirs.append(wd)
			if free_dirs.is_empty():
				continue
			var dir: Vector2i = free_dirs[_rng.randi_range(0, free_dirs.size() - 1)]
			var tile_center: Vector3 = grid_to_world_floor(t.x, t.y, t.z)
			var closet := CLOSET_SCENE.instantiate() as Node3D
			closet.position = tile_center + Vector3(float(dir.x), 0.0, float(dir.y)) * (CELL_SIZE * 0.5 - 0.52)
			closet.rotation.y = atan2(-float(dir.x), -float(dir.y))
			add_child(closet)
