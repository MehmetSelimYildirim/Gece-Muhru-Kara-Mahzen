extends Node3D

const CELL_SIZE: float = 4.0
const WALL_HEIGHT: float = 3.8
const ROWS: int = 17
const COLS: int = 21
const GRID_HALF_C: float = 10.0
const GRID_HALF_R: float = 8.0

# 21x17 Multi-Room Labyrinth:
# 0 = Stone Corridor, 1 = Solid Wall, 2 = North Exit Gate, 3 = Wooden Room Interior, 4 = Animated Hinged Door
const MAP := [
	[1,1,1,1,1,1,1,1,1,1,2,1,1,1,1,1,1,1,1,1,1],
	[1,3,3,3,1,0,0,0,0,0,0,0,0,0,0,0,1,3,3,3,1],
	[1,3,3,3,4,0,1,4,1,1,0,1,1,4,1,0,4,3,3,3,1],
	[1,3,3,3,1,0,1,3,3,1,0,1,3,3,1,0,1,3,3,3,1],
	[1,1,1,1,1,0,1,3,3,4,0,4,3,3,1,0,1,1,4,1,1],
	[1,0,0,0,0,0,1,1,1,1,0,1,1,1,1,0,0,0,0,0,1],
	[1,1,1,4,1,0,0,0,0,0,1,0,0,0,0,0,1,4,1,1,1],
	[1,3,3,3,1,0,1,1,4,1,0,1,4,1,1,0,1,3,3,3,1],
	[1,3,3,3,4,0,1,3,3,4,0,4,3,3,1,0,4,3,3,3,1],
	[1,3,3,3,1,0,1,3,3,1,0,1,3,3,1,0,1,3,3,3,1],
	[1,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,1],
	[1,1,4,1,1,0,1,4,1,1,0,1,1,4,1,0,1,1,4,1,1],
	[1,3,3,3,1,0,1,3,3,1,0,1,3,3,1,0,1,3,3,3,1],
	[1,3,3,3,4,0,1,3,3,4,0,4,3,3,1,0,4,3,3,3,1],
	[1,1,1,1,1,0,1,1,1,1,0,1,1,1,1,0,1,1,1,1,1],
	[1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1],
	[1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1]
]

const SCROLL_SCENE := preload("res://scroll.tscn")
const BATTERY_SCENE := preload("res://battery.tscn")
const TRAP_SCENE := preload("res://trap.tscn")
const CLOSET_SCENE := preload("res://closet.tscn")
const EXIT_GATE_SCENE := preload("res://exit_gate.tscn")
const ROOM_DOOR_SCENE := preload("res://room_door.tscn")
const CHEST_SCENE := preload("res://chest.tscn")
const DRAWER_SCENE := preload("res://drawer.tscn")
const LOOT_CABINET_SCENE := preload("res://loot_cabinet.tscn")
const PICTURE_SCENE := preload("res://horror_picture.tscn")

var exit_gate: Node3D = null

var _mat_wall: StandardMaterial3D
var _mat_trim: StandardMaterial3D
var _mat_floor: StandardMaterial3D
var _mat_room_floor: StandardMaterial3D
var _mat_ceiling: StandardMaterial3D
var _mat_beam: StandardMaterial3D
var _mat_puddle: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_lantern_glow: StandardMaterial3D
var _mat_bone: StandardMaterial3D
var _mat_bone_dark: StandardMaterial3D
var _mat_blood_stain: StandardMaterial3D
var _mat_bed_wood: StandardMaterial3D
var _mat_mattress: StandardMaterial3D
var _mat_blanket: StandardMaterial3D
var _mat_pillow: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_rug: StandardMaterial3D
var _arabic_font: Font = null
var _sconce_lights: Array[Dictionary] = []
var _flicker_clock: float = 0.0
var _rng := RandomNumberGenerator.new()

const NEUTRAL_ARABIC_WORDS: Array[String] = [
	"طريق",
	"جدار",
	"باب",
	"شمال",
	"ليل",
	"صمت",
	"ممر",
	"قديم",
	"غرفة",
	"ظل",
	"ط",
	"م",
	"ق",
	"ن",
	"ج",
	"س"
]


func _ready() -> void:
	_rng.randomize()
	_arabic_font = GameConfig.load_font("res://arabic_font.ttf")
	_create_materials()
	_setup_dark_environment()
	_build_floor_and_ceiling()
	_build_maze_walls()
	_spawn_room_doors()
	_build_corridor_architecture()
	_spawn_wall_inscriptions()
	_spawn_floor_skulls_and_stains()
	_spawn_start_star()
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
		var wave: float = sin(_flicker_clock * 7.3 + phase) * 0.09 + sin(_flicker_clock * 17.1 + phase * 2.1) * 0.06
		lt.light_energy = maxf(0.24, base_e + wave)


func grid_to_world(c: int, r: int) -> Vector3:
	return Vector3((float(c) - GRID_HALF_C) * CELL_SIZE, 0.0, (float(r) - GRID_HALF_R) * CELL_SIZE)


func world_to_grid(pos: Vector3) -> Vector2i:
	var c := clampi(roundi(pos.x / CELL_SIZE + GRID_HALF_C), 0, COLS - 1)
	var r := clampi(roundi(pos.z / CELL_SIZE + GRID_HALF_R), 0, ROWS - 1)
	return Vector2i(c, r)


func is_walkable_cell(c: int, r: int) -> bool:
	if r < 0 or r >= ROWS or c < 0 or c >= COLS:
		return false
	var v: int = int(MAP[r][c])
	return v == 0 or v == 3 or v == 4


func get_surface_type_at(world_pos: Vector3) -> String:
	var g: Vector2i = world_to_grid(world_pos)
	var v: int = int(MAP[g.y][g.x])
	if v == 3 or v == 4:
		return "wood"
	return "stone"


func get_random_walkable_world(avoid_world: Vector3, min_tiles: int = 3) -> Vector3:
	var avoid_grid := world_to_grid(avoid_world)
	var candidates: Array[Vector2i] = []
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			var v: int = int(MAP[r][c])
			if v == 0 or v == 3:
				var d := Vector2(float(c - avoid_grid.x), float(r - avoid_grid.y)).length()
				if d >= float(min_tiles):
					candidates.append(Vector2i(c, r))
	if candidates.is_empty():
		return grid_to_world(10, 1)
	var chosen: Vector2i = candidates[_rng.randi_range(0, candidates.size() - 1)]
	return grid_to_world(chosen.x, chosen.y)


func get_farthest_walkable_world(from_world: Vector3) -> Vector3:
	var tiles: Array[Dictionary] = []
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			var v: int = int(MAP[r][c])
			if v == 0 or v == 3:
				var wp := grid_to_world(c, r)
				tiles.append({"pos": wp, "dist": wp.distance_to(from_world)})
	tiles.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) > float(b["dist"])
	)
	if tiles.is_empty():
		return grid_to_world(10, 1)
	var top_n := mini(6, tiles.size())
	return tiles[_rng.randi_range(0, top_n - 1)]["pos"] as Vector3


func get_bfs_next_world(from_world: Vector3, to_world: Vector3) -> Vector3:
	var start := world_to_grid(from_world)
	var goal := world_to_grid(to_world)
	if start == goal:
		return to_world

	if not is_walkable_cell(goal.x, goal.y):
		var best_goal := goal
		var best_d := 999999.0
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nc: int = goal.x + d.x
			var nr: int = goal.y + d.y
			if is_walkable_cell(nc, nr):
				var dist := grid_to_world(nc, nr).distance_to(to_world)
				if dist < best_d:
					best_d = dist
					best_goal = Vector2i(nc, nr)
		goal = best_goal

	var queue: Array[Vector2i] = [start]
	var head: int = 0
	var came_from: Dictionary = {}
	came_from[start] = start

	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var found := false

	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == goal:
			found = true
			break
		for d in dirs:
			var nxt: Vector2i = cur + d
			if is_walkable_cell(nxt.x, nxt.y) and not came_from.has(nxt):
				came_from[nxt] = cur
				queue.append(nxt)

	if not found:
		return to_world

	var step: Vector2i = goal
	while came_from.get(step, start) != start:
		step = came_from[step] as Vector2i
	return grid_to_world(step.x, step.y)


func _create_pbr_stone_textures(tex_size: int, is_floor: bool) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = 73 if is_floor else 37
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.038 if is_floor else 0.046
	noise.fractal_octaves = 5

	var fine_noise := FastNoiseLite.new()
	fine_noise.seed = 199 if is_floor else 293
	fine_noise.frequency = 0.16
	fine_noise.fractal_octaves = 3

	var crack_noise := FastNoiseLite.new()
	crack_noise.seed = 811 if is_floor else 919
	crack_noise.frequency = 0.055
	crack_noise.fractal_octaves = 2

	var damp_noise := FastNoiseLite.new()
	damp_noise.seed = 509 if is_floor else 617
	damp_noise.frequency = 0.022

	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)

	var albedo_img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rough_img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var ao_img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)

	var rows: int = 5 if is_floor else 7
	var cols: int = 5 if is_floor else 4
	var cell_h: int = tex_size / rows
	var cell_w: int = tex_size / cols
	var mortar_w: int = 4

	for y in range(tex_size):
		var row_idx: int = y / cell_h
		var y_in: int = y % cell_h
		var row_jit: int = int(fposmod(sin(float(row_idx) * 19.31) * 43758.5, 1.0) * float(cell_w))
		var v_grime: float = 1.0 if is_floor else lerpf(0.72, 1.0, clampf(float(y) / float(tex_size) * 1.4, 0.0, 1.0))
		for x in range(tex_size):
			var sx: int = (x + row_jit) % tex_size
			var col_idx: int = sx / cell_w
			var x_in: int = sx % cell_w

			var dist_edge_y: int = mini(y_in, cell_h - 1 - y_in)
			var dist_edge_x: int = mini(x_in, cell_w - 1 - x_in)
			var edge_dist: int = mini(dist_edge_x, dist_edge_y)

			var n: float = noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var fn: float = fine_noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var ck: float = absf(crack_noise.get_noise_2d(float(x), float(y)))
			var dn: float = damp_noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5

			var mortar: bool = (y_in < mortar_w) or (x_in < mortar_w) or (ck < 0.022 and not is_floor)
			var bevel: float = clampf(float(edge_dist - mortar_w + 1) / 7.0, 0.0, 1.0)

			var block_hash: float = fposmod(sin(float(row_idx * 41 + col_idx * 97)) * 43758.5453, 1.0)
			var h: float = 0.06 if mortar else (0.24 + bevel * 0.24 + n * 0.36 + fn * 0.16)
			heights[y * tex_size + x] = h

			var base_lum: float = (0.032 if mortar else (0.112 + block_hash * 0.095 + n * 0.10 + fn * 0.045)) * v_grime
			if is_floor:
				base_lum *= 0.86
			var wet_puddle: bool = is_floor and dn > 0.56 and not mortar
			var damp: float = 0.56 if wet_puddle else (1.0 - (0.28 if (dn > 0.57 and not mortar) else 0.0))
			var moss_hint: float = clampf((dn - 0.60) * 2.1, 0.0, 1.0) * (0.0 if mortar else 1.0)
			var ochre_hint: float = clampf(block_hash - 0.52, 0.0, 0.48) * (0.0 if mortar else 0.12)

			var r_col: float = clampf((base_lum * (1.05 - block_hash * 0.07 + ochre_hint) + moss_hint * 0.008) * damp, 0.0, 1.0)
			var g_col: float = clampf((base_lum * (1.00 + moss_hint * 0.22 + ochre_hint * 0.4)) * damp, 0.0, 1.0)
			var b_col: float = clampf((base_lum * (0.94 + (1.0 - block_hash) * 0.12)) * damp, 0.0, 1.0)
			albedo_img.set_pixel(x, y, Color(r_col, g_col, b_col))

			var ao_val: float = 0.20 if mortar else (0.52 + bevel * 0.48)
			ao_img.set_pixel(x, y, Color(ao_val, ao_val, ao_val))

			var r_val: float = 0.96 if mortar else (0.10 if wet_puddle else (0.48 + (1.0 - n) * 0.34 - (0.20 if dn > 0.60 else 0.0)))
			r_val = clampf(r_val, 0.09, 0.97)
			rough_img.set_pixel(x, y, Color(r_val, r_val, r_val))

	var norm_img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var strength: float = 5.4 if is_floor else 6.4
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var hl: float = heights[y * tex_size + xm]
			var hr: float = heights[y * tex_size + xp]
			var hu: float = heights[ym * tex_size + x]
			var hd: float = heights[yp * tex_size + x]
			var nvec := Vector3((hl - hr) * strength, (hu - hd) * strength, 1.0).normalized()
			norm_img.set_pixel(x, y, Color(nvec.x * 0.5 + 0.5, nvec.y * 0.5 + 0.5, nvec.z * 0.5 + 0.5))

	albedo_img.generate_mipmaps()
	norm_img.generate_mipmaps()
	rough_img.generate_mipmaps()
	ao_img.generate_mipmaps()

	return {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(norm_img),
		"rough": ImageTexture.create_from_image(rough_img),
		"ao": ImageTexture.create_from_image(ao_img),
	}


func _create_pbr_wood_textures(tex_size: int, is_floor_planks: bool = false) -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 409 if not is_floor_planks else 613
	n.frequency = 0.045
	n.fractal_octaves = 4

	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var plank_w: int = maxi(1, tex_size / 5)
	for y in range(tex_size):
		for x in range(tex_size):
			var p_idx: int = x / plank_w
			var x_in: int = x % plank_w
			var seam: bool = is_floor_planks and (x_in < 3)
			var shade: float = (0.86 + fposmod(sin(float(p_idx * 47)) * 43758.5, 1.0) * 0.28) if is_floor_planks else 1.0
			var grain: float = sin(float(x) * 0.42 + n.get_noise_2d(float(x + p_idx * 23) * 1.5, float(y) * 0.14) * 7.5) * 0.5 + 0.5
			heights[y * tex_size + x] = 0.08 if seam else grain
			var v: float = 0.035 if seam else ((0.11 + grain * 0.10) * shade)
			alb.set_pixel(x, y, Color(v * 1.24, v * 0.76, v * 0.44))

	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var nv: Vector3 = Vector3((heights[y * tex_size + xm] - heights[y * tex_size + xp]) * 3.0, (heights[ym * tex_size + x] - heights[yp * tex_size + x]) * 1.5, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))

	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _create_pbr_dirt_textures(tex_size: int) -> Dictionary:
	var n_soil := FastNoiseLite.new()
	n_soil.seed = 211
	n_soil.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_soil.frequency = 0.042
	n_soil.fractal_octaves = 5

	var n_grit := FastNoiseLite.new()
	n_grit.seed = 547
	n_grit.frequency = 0.24
	n_grit.fractal_octaves = 3

	var n_pebble := FastNoiseLite.new()
	n_pebble.seed = 773
	n_pebble.frequency = 0.11
	n_pebble.fractal_octaves = 2

	var n_mud := FastNoiseLite.new()
	n_mud.seed = 929
	n_mud.frequency = 0.020

	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rgh := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var ao := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)

	for y in range(tex_size):
		for x in range(tex_size):
			var ns: float = n_soil.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var ng: float = n_grit.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var np: float = n_pebble.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var nm: float = n_mud.get_noise_2d(float(x), float(y)) * 0.5 + 0.5

			var pebble: float = clampf((np - 0.68) * 3.8, 0.0, 1.0)
			var wet_mud: bool = nm > 0.60
			var h: float = ns * 0.45 + ng * 0.25 + pebble * 0.45
			heights[y * tex_size + x] = h

			var base_v: float = 0.085 + ns * 0.080 + ng * 0.032 + pebble * 0.045
			var damp_mul: float = 0.55 if wet_mud else (1.0 - clampf((nm - 0.48) * 1.4, 0.0, 0.28))

			var r_c: float = clampf(base_v * (1.28 + pebble * 0.12) * damp_mul, 0.0, 1.0)
			var g_c: float = clampf(base_v * (0.94 + pebble * 0.10) * damp_mul, 0.0, 1.0)
			var b_c: float = clampf(base_v * (0.64 + pebble * 0.16) * damp_mul, 0.0, 1.0)
			alb.set_pixel(x, y, Color(r_c, g_c, b_c))

			var ao_v: float = clampf(0.45 + ns * 0.35 + pebble * 0.20, 0.25, 1.0)
			ao.set_pixel(x, y, Color(ao_v, ao_v, ao_v))

			var rv: float = 0.18 if wet_mud else clampf(0.76 + (1.0 - ns) * 0.18 - pebble * 0.15, 0.22, 0.98)
			rgh.set_pixel(x, y, Color(rv, rv, rv))

	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var strength: float = 5.6
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var nv := Vector3(
				(heights[y * tex_size + xm] - heights[y * tex_size + xp]) * strength,
				(heights[ym * tex_size + x] - heights[yp * tex_size + x]) * strength,
				1.0
			).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))

	alb.generate_mipmaps()
	norm.generate_mipmaps()
	rgh.generate_mipmaps()
	ao.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": ImageTexture.create_from_image(norm),
		"rough": ImageTexture.create_from_image(rgh),
		"ao": ImageTexture.create_from_image(ao),
	}


func _create_blood_stain_texture(tex_size: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 661
	n.frequency = 0.045
	n.fractal_octaves = 4

	var sp := FastNoiseLite.new()
	sp.seed = 883
	sp.frequency = 0.18
	sp.fractal_octaves = 3

	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	var half: float = float(tex_size) * 0.5
	for y in range(tex_size):
		for x in range(tex_size):
			var dx: float = (float(x) - half) / half
			var dy: float = (float(y) - half) / half
			var dist: float = sqrt(dx * dx + dy * dy)
			var warp: float = n.get_noise_2d(float(x), float(y)) * 0.34
			var drops: float = sp.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var blob: float = clampf((0.68 + warp - dist) * 3.8, 0.0, 1.0)
			var splatter: float = clampf((drops - 0.72) * 5.0, 0.0, 1.0) * clampf(1.0 - dist * 0.95, 0.0, 1.0)
			var alpha: float = clampf(maxf(blob * 0.88, splatter * 0.78), 0.0, 0.92)
			var dark: float = clampf(1.0 - dist * 0.6 + n.get_noise_2d(float(x) * 1.4, float(y) * 1.4) * 0.25, 0.0, 1.0)
			var r_c: float = lerpf(0.065, 0.175, dark)
			var g_c: float = lerpf(0.004, 0.011, dark)
			var b_c: float = lerpf(0.005, 0.012, dark)
			img.set_pixel(x, y, Color(r_c, g_c, b_c, alpha))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_materials() -> void:
	var wall_tex := _create_pbr_stone_textures(384, false)
	_mat_wall = StandardMaterial3D.new()
	_mat_wall.albedo_texture = wall_tex["albedo"] as Texture2D
	_mat_wall.normal_enabled = true
	_mat_wall.normal_texture = wall_tex["normal"] as Texture2D
	_mat_wall.normal_scale = 2.35
	_mat_wall.roughness_texture = wall_tex["rough"] as Texture2D
	_mat_wall.ao_enabled = true
	_mat_wall.ao_texture = wall_tex["ao"] as Texture2D
	_mat_wall.ao_light_affect = 0.78
	_mat_wall.metallic = 0.08
	_mat_wall.metallic_specular = 0.55
	_mat_wall.uv1_triplanar = true
	_mat_wall.uv1_scale = Vector3(0.42, 0.42, 0.42)

	_mat_trim = StandardMaterial3D.new()
	_mat_trim.albedo_color = Color(0.088, 0.084, 0.092)
	_mat_trim.normal_enabled = true
	_mat_trim.normal_texture = wall_tex["normal"] as Texture2D
	_mat_trim.normal_scale = 1.35
	_mat_trim.roughness = 0.50
	_mat_trim.metallic = 0.18

	var dirt_tex := _create_pbr_dirt_textures(384)
	_mat_floor = StandardMaterial3D.new()
	_mat_floor.albedo_texture = dirt_tex["albedo"] as Texture2D
	_mat_floor.normal_enabled = true
	_mat_floor.normal_texture = dirt_tex["normal"] as Texture2D
	_mat_floor.normal_scale = 2.15
	_mat_floor.roughness_texture = dirt_tex["rough"] as Texture2D
	_mat_floor.ao_enabled = true
	_mat_floor.ao_texture = dirt_tex["ao"] as Texture2D
	_mat_floor.ao_light_affect = 0.72
	_mat_floor.metallic = 0.02
	_mat_floor.metallic_specular = 0.35
	_mat_floor.uv1_triplanar = true
	_mat_floor.uv1_scale = Vector3(0.32, 0.32, 0.32)

	var plank_tex := _create_pbr_wood_textures(320, true)
	_mat_room_floor = StandardMaterial3D.new()
	_mat_room_floor.albedo_texture = plank_tex["albedo"] as Texture2D
	_mat_room_floor.normal_enabled = true
	_mat_room_floor.normal_texture = plank_tex["normal"] as Texture2D
	_mat_room_floor.normal_scale = 1.45
	_mat_room_floor.roughness = 0.72
	_mat_room_floor.uv1_triplanar = true
	_mat_room_floor.uv1_scale = Vector3(0.44, 0.44, 0.44)

	var wood_tex := _create_pbr_wood_textures(320, false)
	_mat_beam = StandardMaterial3D.new()
	_mat_beam.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_beam.normal_enabled = true
	_mat_beam.normal_texture = wood_tex["normal"] as Texture2D
	_mat_beam.normal_scale = 1.55
	_mat_beam.roughness = 0.76
	_mat_beam.uv1_triplanar = true
	_mat_beam.uv1_scale = Vector3(0.68, 0.68, 0.68)

	_mat_ceiling = StandardMaterial3D.new()
	_mat_ceiling.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_ceiling.normal_enabled = true
	_mat_ceiling.normal_texture = wood_tex["normal"] as Texture2D
	_mat_ceiling.normal_scale = 1.45
	_mat_ceiling.albedo_color = Color(0.55, 0.50, 0.46)
	_mat_ceiling.roughness = 0.84
	_mat_ceiling.uv1_triplanar = true
	_mat_ceiling.uv1_scale = Vector3(0.45, 0.45, 0.45)

	_mat_puddle = StandardMaterial3D.new()
	_mat_puddle.albedo_color = Color(0.032, 0.024, 0.018, 0.70)
	_mat_puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_puddle.roughness = 0.06
	_mat_puddle.metallic = 0.18
	_mat_puddle.metallic_specular = 0.90

	_mat_iron = StandardMaterial3D.new()
	_mat_iron.albedo_color = Color(0.08, 0.075, 0.07)
	_mat_iron.metallic = 0.86
	_mat_iron.roughness = 0.42

	_mat_lantern_glow = StandardMaterial3D.new()
	_mat_lantern_glow.albedo_color = Color(1.0, 0.66, 0.28)
	_mat_lantern_glow.emission_enabled = true
	_mat_lantern_glow.emission = Color(1.0, 0.52, 0.16)
	_mat_lantern_glow.emission_energy_multiplier = 3.2

	_mat_bone = StandardMaterial3D.new()
	_mat_bone.albedo_color = Color(0.58, 0.53, 0.44)
	_mat_bone.roughness = 0.72
	_mat_bone.normal_enabled = true
	_mat_bone.normal_texture = dirt_tex["normal"] as Texture2D
	_mat_bone.normal_scale = 0.65

	_mat_bone_dark = StandardMaterial3D.new()
	_mat_bone_dark.albedo_color = Color(0.015, 0.012, 0.012)
	_mat_bone_dark.roughness = 0.96

	_mat_blood_stain = StandardMaterial3D.new()
	_mat_blood_stain.albedo_texture = _create_blood_stain_texture(192)
	_mat_blood_stain.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_blood_stain.roughness = 0.36
	_mat_blood_stain.metallic = 0.03
	_mat_blood_stain.render_priority = 1

	_mat_bed_wood = StandardMaterial3D.new()
	_mat_bed_wood.albedo_texture = wood_tex["albedo"] as Texture2D
	_mat_bed_wood.normal_enabled = true
	_mat_bed_wood.normal_texture = wood_tex["normal"] as Texture2D
	_mat_bed_wood.normal_scale = 1.25
	_mat_bed_wood.albedo_color = Color(0.86, 0.72, 0.62)
	_mat_bed_wood.roughness = 0.68
	_mat_bed_wood.uv1_triplanar = true

	_mat_mattress = StandardMaterial3D.new()
	_mat_mattress.albedo_color = Color(0.78, 0.74, 0.65)
	_mat_mattress.roughness = 0.90

	_mat_blanket = StandardMaterial3D.new()
	_mat_blanket.albedo_color = Color(0.32, 0.09, 0.10)
	_mat_blanket.roughness = 0.92

	_mat_pillow = StandardMaterial3D.new()
	_mat_pillow.albedo_color = Color(0.86, 0.82, 0.74)
	_mat_pillow.roughness = 0.86

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.78, 0.58, 0.22)
	_mat_brass.metallic = 0.88
	_mat_brass.roughness = 0.26

	_mat_rug = StandardMaterial3D.new()
	_mat_rug.albedo_color = Color(0.24, 0.07, 0.06)
	_mat_rug.roughness = 0.96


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
	env.ambient_light_color = Color(0.14, 0.145, 0.18)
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
		env.volumetric_fog_density = 0.016
		env.volumetric_fog_albedo = Color(0.10, 0.11, 0.14)
		env.volumetric_fog_anisotropy = 0.65
		env.volumetric_fog_length = 24.0
		env.volumetric_fog_detail_spread = 2.0
		env.volumetric_fog_temporal_reprojection_enabled = true
		env.volumetric_fog_temporal_reprojection_amount = 0.90

	env.fog_enabled = true
	env.fog_light_color = Color(0.035, 0.04, 0.055)
	env.fog_light_energy = 0.18
	env.fog_density = 0.048
	GameConfig.apply_env_settings(env)
	world_env.environment = env


func _build_floor_and_ceiling() -> void:
	var width := float(COLS) * CELL_SIZE
	var depth := float(ROWS) * CELL_SIZE

	var floor_body := StaticBody3D.new()
	floor_body.name = "MazeFloor"
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	floor_body.position = Vector3(0.0, -0.25, 0.0)
	add_child(floor_body)

	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(width, 0.5, depth)
	floor_col.shape = floor_shape
	floor_body.add_child(floor_col)

	var ceil_body := StaticBody3D.new()
	ceil_body.name = "MazeCeiling"
	ceil_body.collision_layer = 1
	ceil_body.collision_mask = 0
	ceil_body.position = Vector3(0.0, WALL_HEIGHT + 0.25, 0.0)
	add_child(ceil_body)

	var ceil_col := CollisionShape3D.new()
	var ceil_shape := BoxShape3D.new()
	ceil_shape.size = Vector3(width, 0.5, depth)
	ceil_col.shape = ceil_shape
	ceil_body.add_child(ceil_col)

	var nx: int = 6
	var nz: int = 5
	var tile_w: float = width / float(nx)
	var tile_d: float = depth / float(nz)
	var floor_tile_box := BoxMesh.new()
	floor_tile_box.size = Vector3(tile_w, 0.5, tile_d)
	var ceil_tile_box := BoxMesh.new()
	ceil_tile_box.size = Vector3(tile_w, 0.5, tile_d)

	for iz in range(nz):
		var cz: float = -depth * 0.5 + tile_d * (float(iz) + 0.5)
		for ix in range(nx):
			var cx: float = -width * 0.5 + tile_w * (float(ix) + 0.5)
			var f_tile := MeshInstance3D.new()
			f_tile.mesh = floor_tile_box
			f_tile.material_override = _mat_floor
			f_tile.position = Vector3(cx, 0.0, cz)
			floor_body.add_child(f_tile)

			var c_tile := MeshInstance3D.new()
			c_tile.mesh = ceil_tile_box
			c_tile.material_override = _mat_ceiling
			c_tile.position = Vector3(cx, 0.0, cz)
			ceil_body.add_child(c_tile)

	# Warm aged wood plank flooring inside enclosed rooms (3) and under doorways (4)
	var room_plank_mesh := BoxMesh.new()
	room_plank_mesh.size = Vector3(CELL_SIZE, 0.04, CELL_SIZE)
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			var v: int = int(MAP[r][c])
			if v == 3 or v == 4:
				var pf := MeshInstance3D.new()
				pf.mesh = room_plank_mesh
				pf.material_override = _mat_room_floor
				pf.position = grid_to_world(c, r) + Vector3(0.0, 0.004, 0.0)
				add_child(pf)


func _build_maze_walls() -> void:
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(CELL_SIZE, WALL_HEIGHT, CELL_SIZE)

	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(CELL_SIZE, WALL_HEIGHT, CELL_SIZE)

	for r in range(ROWS):
		for c in range(COLS):
			if MAP[r][c] == 1:
				var pos := grid_to_world(c, r) + Vector3(0.0, WALL_HEIGHT * 0.5, 0.0)
				var wall := StaticBody3D.new()
				wall.collision_layer = 1
				wall.collision_mask = 0
				wall.position = pos
				add_child(wall)

				var col := CollisionShape3D.new()
				col.shape = wall_shape
				wall.add_child(col)

				var mesh := MeshInstance3D.new()
				mesh.mesh = wall_mesh
				mesh.material_override = _mat_wall
				wall.add_child(mesh)

	var back_wall := StaticBody3D.new()
	back_wall.collision_layer = 1
	back_wall.collision_mask = 0
	back_wall.position = grid_to_world(10, 0) + Vector3(0.0, WALL_HEIGHT * 0.5, -CELL_SIZE * 0.5 - 0.25)
	add_child(back_wall)

	var bw_col := CollisionShape3D.new()
	var bw_shape := BoxShape3D.new()
	bw_shape.size = Vector3(CELL_SIZE, WALL_HEIGHT, 0.5)
	bw_col.shape = bw_shape
	back_wall.add_child(bw_col)

	var bw_mesh := MeshInstance3D.new()
	var bw_box := BoxMesh.new()
	bw_box.size = Vector3(CELL_SIZE, WALL_HEIGHT, 0.5)
	bw_mesh.mesh = bw_box
	bw_mesh.material_override = _mat_wall
	back_wall.add_child(bw_mesh)


func _spawn_room_doors() -> void:
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			if int(MAP[r][c]) != 4:
				continue
			var door := ROOM_DOOR_SCENE.instantiate() as Node3D
			door.position = grid_to_world(c, r)
			if int(MAP[r - 1][c]) == 1 and int(MAP[r + 1][c]) == 1:
				door.rotation.y = PI * 0.5
			if c == 4 and r == 2:
				door.set("is_locked", true)
				door.set("triggers_unlock_jumpscare", true)
			add_child(door)


func _build_corridor_architecture() -> void:
	var beam_x := BoxMesh.new()
	beam_x.size = Vector3(CELL_SIZE, 0.24, 0.22)

	var beam_z := BoxMesh.new()
	beam_z.size = Vector3(0.22, 0.24, CELL_SIZE)

	var brace_mesh := BoxMesh.new()
	brace_mesh.size = Vector3(0.14, 0.95, 0.14)

	var trim_x := BoxMesh.new()
	trim_x.size = Vector3(CELL_SIZE, 0.18, 0.12)

	var trim_z := BoxMesh.new()
	trim_z.size = Vector3(0.12, 0.18, CELL_SIZE)

	var pilaster_mesh := BoxMesh.new()
	pilaster_mesh.size = Vector3(0.26, WALL_HEIGHT, 0.26)

	var rubble_mesh := BoxMesh.new()
	rubble_mesh.size = Vector3(0.24, 0.09, 0.18)

	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			var v: int = int(MAP[r][c])
			if v != 0 and v != 3:
				continue
			var wp := grid_to_world(c, r)

			var rafter := MeshInstance3D.new()
			var ew: bool = (int(MAP[r][c - 1]) == 1 and int(MAP[r][c + 1]) == 1)
			rafter.mesh = beam_x if ew else beam_z
			rafter.material_override = _mat_beam
			rafter.position = wp + Vector3(0.0, WALL_HEIGHT - 0.12, 0.0)
			add_child(rafter)

			if ew:
				for bx in [-1.0, 1.0]:
					var kb := MeshInstance3D.new()
					kb.mesh = brace_mesh
					kb.material_override = _mat_beam
					kb.position = wp + Vector3(bx * (CELL_SIZE * 0.5 - 0.30), WALL_HEIGHT - 0.44, 0.0)
					kb.rotation_degrees.z = -bx * 45.0
					add_child(kb)

			if int(MAP[r - 1][c]) == 1:
				var tr := MeshInstance3D.new()
				tr.mesh = trim_x
				tr.material_override = _mat_trim
				tr.position = wp + Vector3(0.0, 0.09, -CELL_SIZE * 0.5 + 0.06)
				add_child(tr)
				var top_tr := MeshInstance3D.new()
				top_tr.mesh = trim_x
				top_tr.material_override = _mat_trim
				top_tr.position = wp + Vector3(0.0, WALL_HEIGHT - 0.12, -CELL_SIZE * 0.5 + 0.06)
				add_child(top_tr)
			if int(MAP[r + 1][c]) == 1:
				var tr := MeshInstance3D.new()
				tr.mesh = trim_x
				tr.material_override = _mat_trim
				tr.position = wp + Vector3(0.0, 0.09, CELL_SIZE * 0.5 - 0.06)
				add_child(tr)
				var top_tr := MeshInstance3D.new()
				top_tr.mesh = trim_x
				top_tr.material_override = _mat_trim
				top_tr.position = wp + Vector3(0.0, WALL_HEIGHT - 0.12, CELL_SIZE * 0.5 - 0.06)
				add_child(top_tr)
			if int(MAP[r][c - 1]) == 1:
				var tr := MeshInstance3D.new()
				tr.mesh = trim_z
				tr.material_override = _mat_trim
				tr.position = wp + Vector3(-CELL_SIZE * 0.5 + 0.06, 0.09, 0.0)
				add_child(tr)
				var top_tr := MeshInstance3D.new()
				top_tr.mesh = trim_z
				top_tr.material_override = _mat_trim
				top_tr.position = wp + Vector3(-CELL_SIZE * 0.5 + 0.06, WALL_HEIGHT - 0.12, 0.0)
				add_child(top_tr)
			if int(MAP[r][c + 1]) == 1:
				var tr := MeshInstance3D.new()
				tr.mesh = trim_z
				tr.material_override = _mat_trim
				tr.position = wp + Vector3(CELL_SIZE * 0.5 - 0.06, 0.09, 0.0)
				add_child(tr)
				var top_tr := MeshInstance3D.new()
				top_tr.mesh = trim_z
				top_tr.material_override = _mat_trim
				top_tr.position = wp + Vector3(CELL_SIZE * 0.5 - 0.06, WALL_HEIGHT - 0.12, 0.0)
				add_child(top_tr)

			if int(MAP[r - 1][c]) == 1 and int(MAP[r][c - 1]) == 1:
				var pil := MeshInstance3D.new()
				pil.mesh = pilaster_mesh
				pil.material_override = _mat_trim
				pil.position = wp + Vector3(-CELL_SIZE * 0.5 + 0.10, WALL_HEIGHT * 0.5, -CELL_SIZE * 0.5 + 0.10)
				add_child(pil)
			if int(MAP[r + 1][c]) == 1 and int(MAP[r][c + 1]) == 1:
				var pil := MeshInstance3D.new()
				pil.mesh = pilaster_mesh
				pil.material_override = _mat_trim
				pil.position = wp + Vector3(CELL_SIZE * 0.5 - 0.10, WALL_HEIGHT * 0.5, CELL_SIZE * 0.5 - 0.10)
				add_child(pil)

			if v == 0:
				if (r * 7 + c * 13) % 5 == 0:
					var rub := MeshInstance3D.new()
					rub.mesh = rubble_mesh
					rub.material_override = _mat_trim
					var rx_off: float = -1.45 if int(MAP[r][c - 1]) == 1 else (1.45 if int(MAP[r][c + 1]) == 1 else 0.7)
					var rz_off: float = -1.45 if int(MAP[r - 1][c]) == 1 else (1.45 if int(MAP[r + 1][c]) == 1 else -0.6)
					rub.position = wp + Vector3(rx_off, 0.04, rz_off)
					rub.rotation.y = float((r * 3 + c * 5) % 6) * 0.65
					add_child(rub)
				elif (r * 11 + c * 5) % 7 == 0:
					var pud := MeshInstance3D.new()
					var pm_d := CylinderMesh.new()
					pm_d.top_radius = 0.68
					pm_d.bottom_radius = 0.72
					pm_d.height = 0.004
					pud.mesh = pm_d
					pud.material_override = _mat_puddle
					pud.scale = Vector3(1.15, 1.0, 0.82)
					pud.rotation.y = float((r + c) % 5) * 0.7
					pud.position = wp + Vector3(0.0, 0.003, 0.0)
					add_child(pud)

			if (
				(r == 1 and c == 10) or (r == 5 and c == 5) or (r == 5 and c == 15)
				or (r == 10 and c == 5) or (r == 10 and c == 15) or (r == 15 and c == 5)
				or (r == 15 and c == 15) or (r == 2 and c == 2) or (r == 2 and c == 18)
				or (r == 8 and c == 2) or (r == 8 and c == 18)
			):
				_spawn_wall_sconce(wp, c, r)


func _spawn_wall_sconce(wp: Vector3, c: int, r: int) -> void:
	var dirs: Array[Vector2i] = _wall_dirs(c, r)
	if dirs.is_empty():
		return
	var wdir: Vector2i = dirs[0]
	var wall_pos: Vector3 = wp + Vector3(float(wdir.x), 0.0, float(wdir.y)) * (CELL_SIZE * 0.5 - 0.14)
	wall_pos.y = 2.35

	var sconce := Node3D.new()
	sconce.position = wall_pos
	sconce.rotation.y = atan2(-float(wdir.x), -float(wdir.y))
	add_child(sconce)

	var arm := MeshInstance3D.new()
	var arm_m := BoxMesh.new()
	arm_m.size = Vector3(0.04, 0.04, 0.24)
	arm.mesh = arm_m
	arm.material_override = _mat_iron
	arm.position = Vector3(0.0, 0.08, 0.10)
	sconce.add_child(arm)

	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.03
	cap_m.bottom_radius = 0.095
	cap_m.height = 0.07
	cap.mesh = cap_m
	cap.material_override = _mat_iron
	cap.position = Vector3(0.0, 0.04, 0.20)
	sconce.add_child(cap)

	var flame := MeshInstance3D.new()
	var fl_m := SphereMesh.new()
	fl_m.radius = 0.045
	fl_m.height = 0.085
	flame.mesh = fl_m
	flame.material_override = _mat_lantern_glow
	flame.position = Vector3(0.0, -0.04, 0.20)
	sconce.add_child(flame)

	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, -0.05, 0.28)
	lt.light_color = Color(1.0, 0.60, 0.26)
	var base_e: float = 0.90
	lt.light_energy = base_e
	lt.omni_range = 3.8
	lt.omni_attenuation = 1.65
	lt.distance_fade_enabled = true
	lt.distance_fade_begin = 16.0
	lt.distance_fade_length = 6.0
	sconce.add_child(lt)
	_sconce_lights.append({"light": lt, "base": base_e, "phase": float(r * 3 + c * 7) * 0.9})


func _spawn_wall_inscriptions() -> void:
	if _arabic_font == null:
		return
	var spots: Array[Vector2i] = [
		Vector2i(10, 14), Vector2i(5, 11), Vector2i(15, 11), Vector2i(10, 7),
		Vector2i(5, 7), Vector2i(15, 7), Vector2i(10, 3), Vector2i(5, 3),
		Vector2i(15, 3), Vector2i(2, 1), Vector2i(18, 1), Vector2i(2, 8), Vector2i(18, 8)
	]
	var size_palette: Array[float] = [0.0098, 0.0026, 0.0068, 0.0031, 0.0112, 0.0023, 0.0054, 0.0086]
	var idx: int = 0
	for cell in spots:
		var v: int = int(MAP[cell.y][cell.x])
		if v != 0 and v != 3:
			continue
		var dirs: Array[Vector2i] = _wall_dirs(cell.x, cell.y)
		if dirs.is_empty():
			continue
		var wdir: Vector2i = dirs[idx % dirs.size()]
		var wp: Vector3 = grid_to_world(cell.x, cell.y)
		var wall_normal := Vector3(float(wdir.x), 0.0, float(wdir.y))
		var wall_tangent := Vector3(-float(wdir.y), 0.0, float(wdir.x))
		var wall_yaw: float = atan2(-float(wdir.x), -float(wdir.y))

		var pieces: int = 2 if (idx % 2 == 0) else 1
		for pi in range(pieces):
			var px_sz: float = size_palette[(idx * 3 + pi * 3) % size_palette.size()]
			var h_off: float = _rng.randf_range(-0.95, 0.95) if pieces == 2 else _rng.randf_range(-0.45, 0.45)
			var y_pos: float = _rng.randf_range(1.10, 2.75)
			var wall_face: Vector3 = wp + wall_normal * (CELL_SIZE * 0.5 - 0.025) + wall_tangent * h_off
			wall_face.y = y_pos

			var lbl := Label3D.new()
			lbl.text = NEUTRAL_ARABIC_WORDS[(idx + pi * 5) % NEUTRAL_ARABIC_WORDS.size()]
			lbl.font = _arabic_font
			lbl.font_size = _rng.randi_range(68, 108)
			lbl.pixel_size = px_sz
			lbl.text_direction = TextServer.DIRECTION_RTL
			var alpha_v: float = _rng.randf_range(0.46, 0.80)
			lbl.modulate = Color(0.58, 0.52, 0.44, alpha_v)
			lbl.outline_modulate = Color(0.04, 0.03, 0.03, 0.65)
			lbl.outline_size = 4
			lbl.shaded = true
			lbl.position = wall_face
			lbl.rotation.y = wall_yaw
			lbl.rotation.z = deg_to_rad(_rng.randf_range(-15.0, 15.0))
			add_child(lbl)
		idx += 1


func _spawn_floor_skulls_and_stains() -> void:
	var candidates: Array[Vector2i] = []
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			if int(MAP[r][c]) != 0:
				continue
			if Vector2i(c, r) == Vector2i(10, 15):
				continue
			candidates.append(Vector2i(c, r))

	for i in range(candidates.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = tmp

	var stain_count: int = mini(22, candidates.size())
	for si in range(stain_count):
		var sc_cell: Vector2i = candidates[si]
		var wp: Vector3 = grid_to_world(sc_cell.x, sc_cell.y)
		_spawn_red_stain(
			wp + Vector3(_rng.randf_range(-0.9, 0.9), 0.006, _rng.randf_range(-0.9, 0.9)),
			_rng.randf_range(0.95, 1.75),
			_rng.randf_range(0.0, TAU)
		)

	var skull_count: int = mini(14, candidates.size())
	for ki in range(skull_count):
		var k_cell: Vector2i = candidates[(ki * 2) % candidates.size()]
		var wp: Vector3 = grid_to_world(k_cell.x, k_cell.y)
		var dirs: Array[Vector2i] = _wall_dirs(k_cell.x, k_cell.y)
		var off := Vector3(_rng.randf_range(-1.1, 1.1), 0.0, _rng.randf_range(-1.1, 1.1))
		if not dirs.is_empty():
			var d: Vector2i = dirs[0]
			off = Vector3(float(d.x), 0.0, float(d.y)) * 1.32 + Vector3(_rng.randf_range(-0.45, 0.45), 0.0, _rng.randf_range(-0.45, 0.45))
		var pos := wp + off
		_spawn_floor_skull(pos, _rng.randf_range(0.0, TAU))
		if ki % 2 == 0:
			_spawn_red_stain(Vector3(pos.x, 0.007, pos.z), _rng.randf_range(0.65, 1.05), _rng.randf_range(0.0, TAU))


func _spawn_red_stain(pos: Vector3, scale_sz: float, yaw: float) -> void:
	var stain := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(scale_sz, scale_sz * _rng.randf_range(0.72, 1.25))
	stain.mesh = qm
	stain.material_override = _mat_blood_stain
	stain.position = pos
	stain.rotation = Vector3(-PI * 0.5, yaw, 0.0)
	add_child(stain)


func _spawn_floor_skull(pos: Vector3, yaw: float) -> void:
	var skull_root := Node3D.new()
	skull_root.position = pos
	skull_root.rotation = Vector3(_rng.randf_range(-0.22, 0.14), yaw, _rng.randf_range(-0.26, 0.26))
	add_child(skull_root)

	var cranium := MeshInstance3D.new()
	var cr_m := SphereMesh.new()
	cr_m.radius = 0.115
	cr_m.height = 0.22
	cranium.mesh = cr_m
	cranium.material_override = _mat_bone
	cranium.scale = Vector3(0.86, 0.92, 1.08)
	cranium.position = Vector3(0.0, 0.095, 0.015)
	skull_root.add_child(cranium)

	var jaw := MeshInstance3D.new()
	var jw_m := BoxMesh.new()
	jw_m.size = Vector3(0.105, 0.075, 0.095)
	jaw.mesh = jw_m
	jaw.material_override = _mat_bone
	jaw.position = Vector3(0.0, 0.048, -0.072)
	skull_root.add_child(jaw)

	for ex in [-0.036, 0.036]:
		var eye_soc := MeshInstance3D.new()
		var es_m := SphereMesh.new()
		es_m.radius = 0.028
		es_m.height = 0.048
		eye_soc.mesh = es_m
		eye_soc.material_override = _mat_bone_dark
		eye_soc.position = Vector3(float(ex), 0.096, -0.092)
		skull_root.add_child(eye_soc)

	var nose_hole := MeshInstance3D.new()
	var nh_m := BoxMesh.new()
	nh_m.size = Vector3(0.022, 0.034, 0.03)
	nose_hole.mesh = nh_m
	nose_hole.material_override = _mat_bone_dark
	nose_hole.position = Vector3(0.0, 0.072, -0.108)
	skull_root.add_child(nose_hole)

	var bone_piece := MeshInstance3D.new()
	var bp_m := CylinderMesh.new()
	bp_m.top_radius = 0.016
	bp_m.bottom_radius = 0.014
	bp_m.height = 0.22
	bone_piece.mesh = bp_m
	bone_piece.material_override = _mat_bone
	bone_piece.position = Vector3(0.22, 0.016, 0.10)
	bone_piece.rotation = Vector3(PI * 0.5, 0.65, 0.0)
	skull_root.add_child(bone_piece)


func _create_star_sigil_texture(tint: Color) -> ImageTexture:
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
							var al: float = clampf(1.0 - d / (rad + 0.35), 0.0, 1.0) * tint.a
							var cur := img.get_pixel(px, py)
							img.set_pixel(px, py, Color(tint.r, tint.g, tint.b, maxf(cur.a, al)))

	for deg in range(360):
		var a0: float = deg_to_rad(float(deg))
		var a1: float = deg_to_rad(float(deg + 1))
		add_line.call(c + Vector2(cos(a0), sin(a0)) * 116.0, c + Vector2(cos(a1), sin(a1)) * 116.0, 2.5)
		if deg % 2 == 0:
			add_line.call(c + Vector2(cos(a0), sin(a0)) * 102.0, c + Vector2(cos(a1), sin(a1)) * 102.0, 1.6)
			add_line.call(c + Vector2(cos(a0), sin(a0)) * 34.0, c + Vector2(cos(a1), sin(a1)) * 34.0, 1.4)

	for sq in range(2):
		var off: float = float(sq) * PI * 0.25
		for k in range(4):
			var p0: Vector2 = c + Vector2(cos(off + float(k) * PI * 0.5), sin(off + float(k) * PI * 0.5)) * 98.0
			var p1: Vector2 = c + Vector2(cos(off + float(k + 1) * PI * 0.5), sin(off + float(k + 1) * PI * 0.5)) * 98.0
			add_line.call(p0, p1, 2.7)
	for k in range(8):
		var ang: float = float(k) * PI * 0.25
		add_line.call(c + Vector2(cos(ang), sin(ang)) * 34.0, c + Vector2(cos(ang), sin(ang)) * 98.0, 1.6)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _spawn_start_star() -> void:
	var center_pos := grid_to_world(10, 15)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _create_star_sigil_texture(Color(0.58, 0.08, 0.08, 0.88))
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission = Color(0.42, 0.06, 0.06)
	mat.emission_energy_multiplier = 0.52
	mat.roughness = 0.72
	var star_mesh := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.35, 3.35)
	star_mesh.mesh = pm
	star_mesh.material_override = mat
	star_mesh.position = center_pos + Vector3(0.0, 0.015, 0.0)
	add_child(star_mesh)

	var mat_wax := StandardMaterial3D.new()
	mat_wax.albedo_color = Color(0.84, 0.78, 0.64)
	mat_wax.roughness = 0.62

	var mat_wick := StandardMaterial3D.new()
	mat_wick.albedo_color = Color(0.08, 0.06, 0.05)
	mat_wick.roughness = 0.90

	var mat_flame := StandardMaterial3D.new()
	mat_flame.albedo_color = Color(1.0, 0.84, 0.38)
	mat_flame.emission_enabled = true
	mat_flame.emission = Color(1.0, 0.56, 0.16)
	mat_flame.emission_energy_multiplier = 4.5

	var candle_ring := Node3D.new()
	candle_ring.position = center_pos
	add_child(candle_ring)

	var heights: Array[float] = [0.22, 0.17, 0.26, 0.19, 0.24, 0.16, 0.25, 0.20]
	for k in range(8):
		var ang: float = float(k) * PI * 0.25
		var rad: float = 1.62
		var cpos := Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		var ch: float = heights[k]

		var wax := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.036
		wm.bottom_radius = 0.044
		wm.height = ch
		wax.mesh = wm
		wax.material_override = mat_wax
		wax.position = cpos + Vector3(0.0, ch * 0.5, 0.0)
		candle_ring.add_child(wax)

		var drip := MeshInstance3D.new()
		var dm := CylinderMesh.new()
		dm.top_radius = 0.052
		dm.bottom_radius = 0.068
		dm.height = 0.025
		drip.mesh = dm
		drip.material_override = mat_wax
		drip.position = cpos + Vector3(0.0, 0.012, 0.0)
		candle_ring.add_child(drip)

		var wick := MeshInstance3D.new()
		var wkm := CylinderMesh.new()
		wkm.top_radius = 0.004
		wkm.bottom_radius = 0.004
		wkm.height = 0.026
		wick.mesh = wkm
		wick.material_override = mat_wick
		wick.position = cpos + Vector3(0.0, ch + 0.012, 0.0)
		candle_ring.add_child(wick)

		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.018
		fm.height = 0.046
		flame.mesh = fm
		flame.material_override = mat_flame
		flame.scale = Vector3(0.75, 1.35, 0.75)
		flame.position = cpos + Vector3(0.0, ch + 0.042, 0.0)
		candle_ring.add_child(flame)

	var candle_lt := OmniLight3D.new()
	candle_lt.position = center_pos + Vector3(0.0, 0.48, 0.0)
	candle_lt.light_color = Color(1.0, 0.58, 0.22)
	candle_lt.light_energy = 0.85
	candle_lt.omni_range = 3.2
	candle_lt.omni_attenuation = 1.65
	candle_lt.distance_fade_enabled = true
	candle_lt.distance_fade_begin = 15.0
	candle_lt.distance_fade_length = 5.0
	add_child(candle_lt)
	_sconce_lights.append({"light": candle_lt, "base": 0.85, "phase": 0.7})


func _spawn_dust_motes() -> void:
	var mat_dust := StandardMaterial3D.new()
	mat_dust.albedo_color = Color(0.65, 0.65, 0.68, 0.35)
	mat_dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_dust.roughness = 0.9

	var mote := SphereMesh.new()
	mote.radius = 0.016
	mote.height = 0.032
	mote.radial_segments = 4
	mote.rings = 2
	mote.material = mat_dust

	for pz in [-22.0, -8.0, 8.0, 22.0]:
		for px in [-24.0, 0.0, 24.0]:
			var p := CPUParticles3D.new()
			p.position = Vector3(px, 1.7, pz)
			p.amount = 28
			p.lifetime = 5.5
			p.preprocess = 2.0
			p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			p.emission_box_extents = Vector3(11.0, 1.4, 9.0)
			p.gravity = Vector3(0.0, -0.015, 0.0)
			p.initial_velocity_min = 0.04
			p.initial_velocity_max = 0.14
			p.direction = Vector3(1.0, 0.2, 1.0)
			p.spread = 180.0
			p.mesh = mote
			add_child(p)


func _spawn_exit_gate() -> void:
	exit_gate = EXIT_GATE_SCENE.instantiate() as Node3D
	exit_gate.position = grid_to_world(10, 0)
	add_child(exit_gate)


func _wall_dirs(c: int, r: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nc: int = c + dir.x
		var nr: int = r + dir.y
		if nr >= 0 and nr < ROWS and nc >= 0 and nc < COLS and int(MAP[nr][nc]) == 1:
			out.append(dir)
	return out


func _spawn_bed(pos: Vector3, yaw_deg: float) -> Vector3:
	var bed := StaticBody3D.new()
	bed.collision_layer = 1
	bed.collision_mask = 0
	bed.position = pos
	bed.rotation_degrees.y = yaw_deg
	add_child(bed)

	# Full-height solid collider so player can never walk through or climb atop beds
	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.36, 1.35, 2.26)
	col.shape = cs
	col.position = Vector3(0.0, 0.675, 0.0)
	bed.add_child(col)

	# Woven bedside rug underneath bed
	var rug := MeshInstance3D.new()
	var rgm := PlaneMesh.new()
	rgm.size = Vector2(2.05, 2.55)
	rug.mesh = rgm
	rug.material_override = _mat_rug
	rug.position = Vector3(0.0, 0.025, 0.0)
	bed.add_child(rug)

	# Turned corner bedposts + brass finials
	for px: float in [-0.60, 0.60]:
		for pz: float in [-1.02, 1.02]:
			var post_h: float = 1.24 if pz < 0.0 else 0.78
			var post := MeshInstance3D.new()
			var pm_c := CylinderMesh.new()
			pm_c.top_radius = 0.052
			pm_c.bottom_radius = 0.062
			pm_c.height = post_h
			post.mesh = pm_c
			post.material_override = _mat_bed_wood
			post.position = Vector3(px, post_h * 0.5, pz)
			bed.add_child(post)

			var finial := MeshInstance3D.new()
			var fnm := SphereMesh.new()
			fnm.radius = 0.058
			fnm.height = 0.115
			finial.mesh = fnm
			finial.material_override = _mat_brass
			finial.position = Vector3(px, post_h + 0.04, pz)
			bed.add_child(finial)

	# Paneled headboard & footboard
	var headboard := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(1.18, 0.76, 0.09)
	headboard.mesh = hbm
	headboard.material_override = _mat_bed_wood
	headboard.position = Vector3(0.0, 0.72, -1.02)
	bed.add_child(headboard)

	var footboard := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(1.18, 0.36, 0.08)
	footboard.mesh = fbm
	footboard.material_override = _mat_bed_wood
	footboard.position = Vector3(0.0, 0.46, 1.02)
	bed.add_child(footboard)

	var frame := MeshInstance3D.new()
	var frm := BoxMesh.new()
	frm.size = Vector3(1.24, 0.18, 2.02)
	frame.mesh = frm
	frame.material_override = _mat_bed_wood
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

	var fold_trim := MeshInstance3D.new()
	var ftm := BoxMesh.new()
	ftm.size = Vector3(1.20, 0.06, 0.14)
	fold_trim.mesh = ftm
	fold_trim.material_override = _mat_pillow
	fold_trim.position = Vector3(0.0, 0.62, -0.34)
	bed.add_child(fold_trim)

	for plx: float in [-0.28, 0.28]:
		var pillow := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.46, 0.14, 0.36)
		pillow.mesh = pm
		pillow.material_override = _mat_pillow
		pillow.position = Vector3(plx, 0.61, -0.74)
		pillow.rotation_degrees.x = 10.0
		bed.add_child(pillow)

	return pos


func _spawn_room_table(pos: Vector3, yaw_deg: float, with_candle: bool = true) -> Vector3:
	var tbl := StaticBody3D.new()
	tbl.collision_layer = 1
	tbl.collision_mask = 0
	tbl.position = pos
	tbl.rotation_degrees.y = yaw_deg
	add_child(tbl)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.36, 1.15, 1.18)
	col.shape = cs
	col.position = Vector3(0.0, 0.575, 0.0)
	tbl.add_child(col)

	var top := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.28, 0.075, 0.82)
	top.mesh = tm
	top.material_override = _mat_bed_wood
	top.position = Vector3(0.0, 0.78, 0.0)
	tbl.add_child(top)

	for lx: float in [-0.56, 0.56]:
		for lz: float in [-0.34, 0.34]:
			var leg := MeshInstance3D.new()
			var lm := BoxMesh.new()
			lm.size = Vector3(0.085, 0.76, 0.085)
			leg.mesh = lm
			leg.material_override = _mat_bed_wood
			leg.position = Vector3(lx, 0.38, lz)
			tbl.add_child(leg)

	# 2 Wooden chairs tucked near table
	for sz_c: float in [-0.48, 0.48]:
		var ch_seat := MeshInstance3D.new()
		var csm := BoxMesh.new()
		csm.size = Vector3(0.44, 0.05, 0.42)
		ch_seat.mesh = csm
		ch_seat.material_override = _mat_bed_wood
		ch_seat.position = Vector3(0.0, 0.44, sz_c)
		tbl.add_child(ch_seat)

		var ch_back := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.44, 0.48, 0.05)
		ch_back.mesh = cbm
		ch_back.material_override = _mat_bed_wood
		ch_back.position = Vector3(0.0, 0.68, sz_c * 1.42)
		tbl.add_child(ch_back)

		for clx: float in [-0.18, 0.18]:
			for clz: float in [-0.16, 0.16]:
				var cleg := MeshInstance3D.new()
				var clm := BoxMesh.new()
				clm.size = Vector3(0.045, 0.44, 0.045)
				cleg.mesh = clm
				cleg.material_override = _mat_bed_wood
				cleg.position = Vector3(clx, 0.22, sz_c + clz)
				tbl.add_child(cleg)

	if with_candle:
		var holder := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.045
		hm.bottom_radius = 0.075
		hm.height = 0.04
		holder.mesh = hm
		holder.material_override = _mat_brass
		holder.position = Vector3(0.36, 0.835, -0.18)
		tbl.add_child(holder)

		var wax := MeshInstance3D.new()
		var wm := CylinderMesh.new()
		wm.top_radius = 0.025
		wm.bottom_radius = 0.03
		wm.height = 0.16
		wax.mesh = wm
		wax.material_override = _mat_pillow
		wax.position = Vector3(0.36, 0.93, -0.18)
		tbl.add_child(wax)

		var flame := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.018
		fm.height = 0.04
		flame.mesh = fm
		flame.material_override = _mat_lantern_glow
		flame.position = Vector3(0.36, 1.03, -0.18)
		tbl.add_child(flame)

	return pos


func _spawn_room_cabinet(pos: Vector3, yaw_deg: float) -> void:
	var cab := StaticBody3D.new()
	cab.collision_layer = 1
	cab.collision_mask = 0
	cab.position = pos
	cab.rotation_degrees.y = yaw_deg
	add_child(cab)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.32, 2.20, 0.62)
	col.shape = cs
	col.position = Vector3(0.0, 1.10, 0.0)
	cab.add_child(col)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.24, 2.08, 0.54)
	body.mesh = bm
	body.material_override = _mat_bed_wood
	body.position = Vector3(0.0, 1.04, 0.0)
	cab.add_child(body)

	var crown := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(1.32, 0.12, 0.60)
	crown.mesh = cm
	crown.material_override = _mat_beam
	crown.position = Vector3(0.0, 2.12, 0.0)
	cab.add_child(crown)

	for dx: float in [-0.29, 0.29]:
		var door_panel := MeshInstance3D.new()
		var dpm := BoxMesh.new()
		dpm.size = Vector3(0.52, 1.72, 0.04)
		door_panel.mesh = dpm
		door_panel.material_override = _mat_beam
		door_panel.position = Vector3(dx, 1.04, 0.275)
		cab.add_child(door_panel)

		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.028
		km.height = 0.056
		knob.mesh = km
		knob.material_override = _mat_brass
		knob.position = Vector3(dx * 0.28, 1.04, 0.305)
		cab.add_child(knob)


func _spawn_crates_cluster(pos: Vector3, yaw_deg: float) -> void:
	var cl := StaticBody3D.new()
	cl.collision_layer = 1
	cl.collision_mask = 0
	cl.position = pos
	cl.rotation_degrees.y = yaw_deg
	add_child(cl)

	var col := CollisionShape3D.new()
	var cs := BoxShape3D.new()
	cs.size = Vector3(1.12, 1.18, 0.90)
	col.shape = cs
	col.position = Vector3(0.0, 0.59, 0.0)
	cl.add_child(col)

	var crate1 := MeshInstance3D.new()
	var c1m := BoxMesh.new()
	c1m.size = Vector3(0.62, 0.62, 0.62)
	crate1.mesh = c1m
	crate1.material_override = _mat_beam
	crate1.position = Vector3(-0.22, 0.31, 0.0)
	cl.add_child(crate1)

	var crate2 := MeshInstance3D.new()
	var c2m := BoxMesh.new()
	c2m.size = Vector3(0.46, 0.46, 0.46)
	crate2.mesh = c2m
	crate2.material_override = _mat_bed_wood
	crate2.position = Vector3(-0.20, 0.85, 0.04)
	crate2.rotation_degrees.y = 18.0
	cl.add_child(crate2)

	var barrel := MeshInstance3D.new()
	var brm := CylinderMesh.new()
	brm.top_radius = 0.24
	brm.bottom_radius = 0.25
	brm.height = 0.78
	barrel.mesh = brm
	barrel.material_override = _mat_bed_wood
	barrel.position = Vector3(0.32, 0.39, 0.08)
	cl.add_child(barrel)

	for hy: float in [0.16, 0.62]:
		var hoop := MeshInstance3D.new()
		var hpm := CylinderMesh.new()
		hpm.top_radius = 0.265
		hpm.bottom_radius = 0.265
		hpm.height = 0.045
		hoop.mesh = hpm
		hoop.material_override = _mat_iron
		hoop.position = Vector3(0.32, hy, 0.08)
		cl.add_child(hoop)


func _spawn_chest(pos: Vector3, yaw_deg: float) -> Node3D:
	var chest := CHEST_SCENE.instantiate() as Node3D
	chest.position = pos
	chest.rotation_degrees.y = yaw_deg
	add_child(chest)
	return chest


func _spawn_drawer(pos: Vector3, yaw_deg: float) -> Node3D:
	var dr := DRAWER_SCENE.instantiate() as Node3D
	dr.position = pos
	dr.rotation_degrees.y = yaw_deg
	add_child(dr)
	return dr


func _spawn_loot_cabinet(pos: Vector3, yaw_deg: float) -> Node3D:
	var cab := LOOT_CABINET_SCENE.instantiate() as Node3D
	cab.position = pos
	cab.rotation_degrees.y = yaw_deg
	add_child(cab)
	return cab


func _pick_tiles(count: int, spacing: int, taken: Array[Vector2i], require_wall: bool = false, corridor_only: bool = false) -> Array[Vector2i]:
	if count <= 0:
		var empty: Array[Vector2i] = []
		return empty
	var base: Array[Vector2i] = []
	for r in range(1, ROWS - 1):
		for c in range(1, COLS - 1):
			var v: int = int(MAP[r][c])
			if corridor_only:
				if v != 0:
					continue
			elif v != 0 and v != 3:
				continue
			if Vector2(float(c - 10), float(r - 15)).length() < 3.5:
				continue
			if Vector2(float(c - 10), float(r - 1)).length() < 2.2:
				continue
			if require_wall and _wall_dirs(c, r).is_empty():
				continue
			base.append(Vector2i(c, r))

	for i in range(base.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp: Vector2i = base[i]
		base[i] = base[j]
		base[j] = tmp

	var chosen: Array[Vector2i] = []
	for s in range(spacing, -1, -1):
		if chosen.size() >= count:
			break
		for t in base:
			if chosen.size() >= count:
				break
			var valid := true
			for o in taken:
				if o == t or Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s):
					valid = false
					break
			if not valid:
				continue
			for o in chosen:
				if o == t or Vector2(float(o.x - t.x), float(o.y - t.y)).length() < float(s):
					valid = false
					break
			if valid:
				chosen.append(t)
	return chosen


func _spawn_dynamic_entities() -> void:
	var d: Dictionary = GameConfig.get_diff()
	var taken: Array[Vector2i] = []

	# 1. Furnish all 12 rooms with wooden Beds (yatak) and hinged Chests (sandık)
	var bed_specs: Array[Dictionary] = [
		{"g": Vector2i(1, 1), "off": Vector3(-0.70, 0.0, -0.55), "yaw": 0.0},
		{"g": Vector2i(19, 1), "off": Vector3(0.70, 0.0, -0.55), "yaw": 0.0},
		{"g": Vector2i(1, 7), "off": Vector3(-0.55, 0.0, -0.70), "yaw": 90.0},
		{"g": Vector2i(19, 7), "off": Vector3(0.55, 0.0, -0.70), "yaw": -90.0},
		{"g": Vector2i(1, 13), "off": Vector3(-0.65, 0.0, 0.55), "yaw": 180.0},
		{"g": Vector2i(19, 13), "off": Vector3(0.65, 0.0, 0.55), "yaw": 180.0},
		{"g": Vector2i(7, 4), "off": Vector3(-0.65, 0.0, 0.55), "yaw": 180.0},
		{"g": Vector2i(13, 4), "off": Vector3(0.65, 0.0, 0.55), "yaw": 180.0},
		{"g": Vector2i(7, 9), "off": Vector3(-0.65, 0.0, 0.55), "yaw": 180.0},
		{"g": Vector2i(13, 9), "off": Vector3(0.65, 0.0, 0.55), "yaw": 180.0},
	]
	var is_locked_room := func(g: Vector2i) -> bool:
		return g.x <= 3 and g.y <= 3

	var bed_positions: Array[Vector3] = []
	for bs: Dictionary in bed_specs:
		var g: Vector2i = bs["g"] as Vector2i
		taken.append(g)
		var bpos: Vector3 = grid_to_world(g.x, g.y) + (bs["off"] as Vector3)
		var spawned_b: Vector3 = _spawn_bed(bpos, float(bs["yaw"]))
		if not is_locked_room.call(g):
			bed_positions.append(spawned_b)

	var chest_specs: Array[Dictionary] = [
		{"g": Vector2i(3, 1), "off": Vector3(0.65, 0.0, -1.15), "yaw": 0.0},
		{"g": Vector2i(1, 3), "off": Vector3(-1.20, 0.0, 0.30), "yaw": 90.0},
		{"g": Vector2i(17, 1), "off": Vector3(-0.65, 0.0, -1.15), "yaw": 0.0},
		{"g": Vector2i(19, 3), "off": Vector3(1.20, 0.0, 0.30), "yaw": -90.0},
		{"g": Vector2i(1, 9), "off": Vector3(-1.15, 0.0, 0.65), "yaw": 90.0},
		{"g": Vector2i(19, 9), "off": Vector3(1.15, 0.0, 0.65), "yaw": -90.0},
		{"g": Vector2i(3, 13), "off": Vector3(0.65, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector2i(17, 13), "off": Vector3(-0.65, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector2i(8, 3), "off": Vector3(1.15, 0.0, -0.75), "yaw": -90.0},
		{"g": Vector2i(12, 3), "off": Vector3(-1.15, 0.0, -0.75), "yaw": 90.0},
		{"g": Vector2i(7, 8), "off": Vector3(-1.18, 0.0, -0.60), "yaw": 90.0},
		{"g": Vector2i(13, 8), "off": Vector3(1.18, 0.0, -0.60), "yaw": -90.0},
		{"g": Vector2i(8, 13), "off": Vector3(0.55, 0.0, 1.15), "yaw": 180.0},
		{"g": Vector2i(12, 13), "off": Vector3(-0.55, 0.0, 1.15), "yaw": 180.0},
	]
	var chests: Array[Node3D] = []
	for cs: Dictionary in chest_specs:
		var g: Vector2i = cs["g"] as Vector2i
		taken.append(g)
		var cpos: Vector3 = grid_to_world(g.x, g.y) + (cs["off"] as Vector3)
		var ch_node: Node3D = _spawn_chest(cpos, float(cs["yaw"]))
		if not is_locked_room.call(g):
			chests.append(ch_node)

	# 1b. Extra Room Tables, Chairs, Cabinets & Crates across all 12 rooms
	var table_specs: Array[Dictionary] = [
		{"g": Vector2i(3, 3), "off": Vector3(0.55, 0.0, 0.65), "yaw": 0.0},
		{"g": Vector2i(17, 3), "off": Vector3(-0.55, 0.0, 0.65), "yaw": 0.0},
		{"g": Vector2i(2, 7), "off": Vector3(0.0, 0.0, -0.85), "yaw": 0.0},
		{"g": Vector2i(18, 7), "off": Vector3(0.0, 0.0, -0.85), "yaw": 0.0},
		{"g": Vector2i(3, 12), "off": Vector3(0.75, 0.0, -0.85), "yaw": 0.0},
		{"g": Vector2i(17, 12), "off": Vector3(-0.75, 0.0, -0.85), "yaw": 0.0},
		{"g": Vector2i(8, 9), "off": Vector3(0.85, 0.0, 0.90), "yaw": -24.0},
		{"g": Vector2i(12, 9), "off": Vector3(-0.85, 0.0, 0.90), "yaw": 24.0},
	]
	var table_positions: Array[Vector3] = []
	for ts: Dictionary in table_specs:
		var tg: Vector2i = ts["g"] as Vector2i
		taken.append(tg)
		var tpos: Vector3 = grid_to_world(tg.x, tg.y) + (ts["off"] as Vector3)
		var tbl_p: Vector3 = _spawn_room_table(tpos, float(ts["yaw"]), true)
		if not is_locked_room.call(tg):
			table_positions.append(tbl_p)

	var village_photo_specs: Array[Dictionary] = [
		{"idx": 0, "var": "corridor", "title": "Kara Mahzen Taş Koridor (1983)", "sub": "Karanlıksu · Arşiv", "cap": "Medresenin altındaki taş koridor mühürlenmeden hemen önce çekilmiş. Ucunda bekleyen gölge lambaya bakmıyor."},
		{"idx": 1, "var": "ritual", "title": "Kırık Mühür Eskizi", "sub": "Bekçi Odası · Not", "cap": "Kayıp bekçinin masasının altında bulunan yırtık sayfa. Kenarına 'Dışarı çıktığında ben içeride kaldım' yazılmış."},
		{"idx": 2, "var": "family", "title": "Gözleri Kazınmış Kayıt", "sub": "Karanlıksu · 1981", "cap": "Fotoğraftaki yüzlerin gözleri tırnak veya bıçakla kazınmış. Arka yüzünde yalnızca 'Aynaya değil lambaya bak' yazılı."},
		{"idx": 3, "var": "library", "title": "Unutulan Arşiv Girişi", "sub": "Yeraltı Arşivi · Kayıt", "cap": "Kuzey kapısının ardına gizlenen arşiv salonu. Rafların arasından biri kameraya doğru eğilmiş."},
		{"idx": 4, "var": "corridor", "title": "Son Devriye Kare-4", "sub": "Kara Mahzen · Bekçi Notu", "cap": "Fener ışığının ucunda beliren uzun gölge. Fotoğraf tab edilirken kağıt üzerinde kül izi bırakmış."},
		{"idx": 5, "var": "family", "title": "Kapanan Medrese", "sub": "Karanlıksu · 1983", "cap": "Demir kapıya kilit vurulmadan bir gün önce çekilmiş son kare. Arkadaki kapı hâlâ aralık duruyor."},
	]
	for pi: int in range(village_photo_specs.size()):
		var vp: Dictionary = village_photo_specs[pi]
		var ti: int = int(vp["idx"])
		if ti >= table_specs.size():
			continue
		var ts_row: Dictionary = table_specs[ti]
		var tg_row: Vector2i = ts_row["g"] as Vector2i
		var tyaw: float = float(ts_row["yaw"])
		var t_pos: Vector3 = grid_to_world(tg_row.x, tg_row.y) + (ts_row["off"] as Vector3)
		var t_basis := Basis(Vector3.UP, deg_to_rad(tyaw))
		var pic := PICTURE_SCENE.instantiate() as Node3D
		pic.set("item_mode", "picture")
		pic.set("variant_key", String(vp["var"]))
		pic.set("item_title", String(vp["title"]))
		pic.set("item_subtitle", String(vp["sub"]))
		pic.set("item_caption", String(vp["cap"]))
		pic.position = t_pos + t_basis * Vector3(-0.36, 0.818, -0.16)
		pic.rotation_degrees.y = tyaw + (18.0 if (pi % 2 == 0) else -16.0)
		add_child(pic)

	var cabinet_specs: Array[Dictionary] = [
		{"g": Vector2i(2, 1), "off": Vector3(0.0, 0.0, -1.55), "yaw": 0.0},
		{"g": Vector2i(18, 1), "off": Vector3(0.0, 0.0, -1.55), "yaw": 0.0},
		{"g": Vector2i(1, 8), "off": Vector3(-1.55, 0.0, 0.0), "yaw": 90.0},
		{"g": Vector2i(19, 8), "off": Vector3(1.55, 0.0, 0.0), "yaw": -90.0},
		{"g": Vector2i(1, 12), "off": Vector3(-1.55, 0.0, 0.0), "yaw": 90.0},
		{"g": Vector2i(19, 12), "off": Vector3(1.55, 0.0, 0.0), "yaw": -90.0},
		{"g": Vector2i(8, 12), "off": Vector3(1.45, 0.0, -1.10), "yaw": -90.0},
		{"g": Vector2i(12, 12), "off": Vector3(-1.45, 0.0, -1.10), "yaw": 90.0},
	]
	var loot_cabinets: Array[Node3D] = []
	for cb: Dictionary in cabinet_specs:
		var cg: Vector2i = cb["g"] as Vector2i
		taken.append(cg)
		var cab_n: Node3D = _spawn_loot_cabinet(grid_to_world(cg.x, cg.y) + (cb["off"] as Vector3), float(cb["yaw"]))
		if not is_locked_room.call(cg):
			loot_cabinets.append(cab_n)

	var drawer_specs: Array[Dictionary] = [
		{"g": Vector2i(1, 2), "off": Vector3(-1.65, 0.0, 0.0), "yaw": 90.0},
		{"g": Vector2i(19, 2), "off": Vector3(1.65, 0.0, 0.0), "yaw": -90.0},
		{"g": Vector2i(3, 7), "off": Vector3(1.65, 0.0, -0.45), "yaw": -90.0},
		{"g": Vector2i(17, 7), "off": Vector3(-1.65, 0.0, -0.45), "yaw": 90.0},
		{"g": Vector2i(2, 13), "off": Vector3(0.0, 0.0, 1.65), "yaw": 180.0},
		{"g": Vector2i(18, 13), "off": Vector3(0.0, 0.0, 1.65), "yaw": 180.0},
		{"g": Vector2i(8, 4), "off": Vector3(0.55, 0.0, 1.65), "yaw": 180.0},
		{"g": Vector2i(12, 4), "off": Vector3(-0.55, 0.0, 1.65), "yaw": 180.0},
		{"g": Vector2i(7, 12), "off": Vector3(-1.65, 0.0, -0.45), "yaw": 90.0},
		{"g": Vector2i(13, 12), "off": Vector3(1.65, 0.0, -0.45), "yaw": -90.0},
	]
	var drawers: Array[Node3D] = []
	for ds: Dictionary in drawer_specs:
		var dg: Vector2i = ds["g"] as Vector2i
		taken.append(dg)
		var dr_n: Node3D = _spawn_drawer(grid_to_world(dg.x, dg.y) + (ds["off"] as Vector3), float(ds["yaw"]))
		if not is_locked_room.call(dg):
			drawers.append(dr_n)

	var crate_specs: Array[Dictionary] = [
		{"g": Vector2i(7, 3), "off": Vector3(-1.25, 0.0, -1.25), "yaw": 12.0},
		{"g": Vector2i(13, 3), "off": Vector3(1.25, 0.0, -1.25), "yaw": -12.0},
		{"g": Vector2i(3, 9), "off": Vector3(1.15, 0.0, 1.15), "yaw": -18.0},
		{"g": Vector2i(17, 9), "off": Vector3(-1.15, 0.0, 1.15), "yaw": 18.0},
		{"g": Vector2i(7, 13), "off": Vector3(-1.25, 0.0, 1.15), "yaw": 15.0},
		{"g": Vector2i(13, 13), "off": Vector3(1.25, 0.0, 1.15), "yaw": -15.0},
	]
	for cr: Dictionary in crate_specs:
		var k_g: Vector2i = cr["g"] as Vector2i
		taken.append(k_g)
		_spawn_crates_cluster(grid_to_world(k_g.x, k_g.y) + (cr["off"] as Vector3), float(cr["yaw"]))

	for i in range(bed_positions.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_b: Vector3 = bed_positions[i]
		bed_positions[i] = bed_positions[j]
		bed_positions[j] = tmp_b

	for i in range(table_positions.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_t: Vector3 = table_positions[i]
		table_positions[i] = table_positions[j]
		table_positions[j] = tmp_t

	for i in range(chests.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_c: Node3D = chests[i]
		chests[i] = chests[j]
		chests[j] = tmp_c

	for i in range(drawers.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_d: Node3D = drawers[i]
		drawers[i] = drawers[j]
		drawers[j] = tmp_d

	for i in range(loot_cabinets.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp_lc: Node3D = loot_cabinets[i]
		loot_cabinets[i] = loot_cabinets[j]
		loot_cabinets[j] = tmp_lc

	# 2. Place Prayers (Dualar) across Chests, Drawers, Loot Cabinets, Beds, and Room Tables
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
		sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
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
		sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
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
		sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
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
		sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
		scrolls_holder.add_child(sc)
		note_idx += 1

	var used_tables: int = 0
	while open_note_count > 0 and used_tables < table_positions.size():
		var sc := SCROLL_SCENE.instantiate() as Node3D
		sc.position = table_positions[used_tables]
		sc.set("custom_base_y", 1.00)
		sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
		sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
		scrolls_holder.add_child(sc)
		note_idx += 1
		used_tables += 1
		open_note_count -= 1

	if open_note_count > 0:
		var note_tiles := _pick_tiles(open_note_count, int(d["note_spacing"]), taken, false, false)
		taken.append_array(note_tiles)
		for t: Vector2i in note_tiles:
			var sc := SCROLL_SCENE.instantiate() as Node3D
			sc.position = grid_to_world(t.x, t.y)
			sc.set("prayer_title", "Kutsal Dua %d" % (note_idx + 1))
			sc.set("prayer_text", GameConfig.PRAYERS[note_idx % GameConfig.PRAYERS.size()])
			scrolls_holder.add_child(sc)
			note_idx += 1

	# 2b. Place Brass Key for the locked maze room in an unlocked drawer
	var drawer_bat_idx: int = drawer_note_count
	if drawer_note_count < drawers.size():
		var key_dr: Node3D = drawers[drawer_note_count]
		if key_dr.has_method("assign_loot"):
			key_dr.call("assign_loot", "key", null)
		drawer_bat_idx = drawer_note_count + 1

	# 3. Gas canisters across Chests, Drawers, Loot Cabinets, Beds, and Room Tables
	var total_bats: int = int(d["batteries"])
	var rem_bats: int = total_bats
	var chest_bat_idx: int = chest_note_count
	var cab_bat_idx: int = cab_note_count
	var b_idx: int = bed_note_count
	var t_idx: int = used_tables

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
		if rem_bats > 0 and t_idx < table_positions.size():
			var bat_tbl := BATTERY_SCENE.instantiate() as Node3D
			bat_tbl.add_to_group("batteries")
			bat_tbl.position = table_positions[t_idx]
			bat_tbl.set("custom_base_y", 0.98)
			add_child(bat_tbl)
			t_idx += 1
			rem_bats -= 1

	# 4. Hidden jumpscare traps (in corridors so room doorways stay clean)
	var trap_count := int(d["traps"])
	if trap_count > 0:
		var trap_tiles := _pick_tiles(trap_count, 3, taken, false, true)
		taken.append_array(trap_tiles)
		for t: Vector2i in trap_tiles:
			var tr := TRAP_SCENE.instantiate() as Node3D
			tr.add_to_group("traps")
			tr.position = grid_to_world(t.x, t.y)
			add_child(tr)

	# 5. Hiding closets along corridor walls (keeps room doors/furniture clear)
	var locker_count := int(d["lockers"])
	if locker_count > 0:
		var locker_tiles := _pick_tiles(locker_count, 4, taken, true, true)
		for t: Vector2i in locker_tiles:
			var dirs: Array[Vector2i] = _wall_dirs(t.x, t.y)
			if dirs.is_empty():
				continue
			var dir: Vector2i = dirs[_rng.randi_range(0, dirs.size() - 1)]
			var tile_center: Vector3 = grid_to_world(t.x, t.y)
			var closet := CLOSET_SCENE.instantiate() as Node3D
			closet.position = tile_center + Vector3(float(dir.x), 0.0, float(dir.y)) * (CELL_SIZE * 0.5 - 0.52)
			closet.rotation.y = atan2(-float(dir.x), -float(dir.y))
			add_child(closet)
