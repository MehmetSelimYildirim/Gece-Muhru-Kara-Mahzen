extends Area3D

signal inspected(mode: String, title: String, subtitle: String, arabic_word: String, caption: String, tex: Texture2D, accent_col: Color)

@export var item_mode: String = "picture" # "picture" | "book"
@export var variant_key: String = "corridor" # "corridor" | "ritual" | "library" | "family" | "book_0".."book_15"
@export var item_title: String = "Terk Edilmiş Koridor Fotoğrafı"
@export var item_subtitle: String = "Kara Mahzen · Arşiv"
@export var item_caption: String = "Karanlık taş koridorun sonunda duvara sinmiş bir siluet görülüyor."

@onready var visual_root: Node3D = $VisualRoot

const PIC_ARABIC_MAP := {
	"corridor": "مَمَرُّ الظَّلَامِ",
	"ritual": "خَتْمُ الدَّمِ",
	"family": "وُجُوهٌ مَمْحُوَّةٌ",
	"library": "كِتَابُ الظِّلِّ",
}

var _display_tex: Texture2D = null
var _accent_col: Color = Color(0.84, 0.66, 0.34)
var _arabic_word: String = ""
var _highlight_border: Node3D = null


func _ready() -> void:
	add_to_group("horror_pictures")
	if item_mode == "book":
		_build_book_prop()
	else:
		_build_picture_frame()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func set_highlighted(enabled: bool) -> void:
	if _highlight_border != null:
		_highlight_border.visible = enabled


func get_interact_prompt() -> String:
	return "[E] Kitabı İncele" if item_mode == "book" else "[E] Resmi İncele"


func interact(_player_node: Node = null) -> void:
	inspected.emit(item_mode, item_title, item_subtitle, _arabic_word, item_caption, _display_tex, _accent_col)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_picture"):
		body.call("register_nearby_picture", self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_picture"):
		body.call("unregister_nearby_picture", self)


func _build_picture_frame() -> void:
	var frame_pivot := Node3D.new()
	frame_pivot.position = Vector3(0.0, 0.015, 0.0)
	frame_pivot.rotation_degrees.x = -56.0
	visual_root.add_child(frame_pivot)

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.14, 0.085, 0.05)
	mat_wood.roughness = 0.62

	var mat_matboard := StandardMaterial3D.new()
	mat_matboard.albedo_color = Color(0.76, 0.71, 0.61)
	mat_matboard.roughness = 0.90

	if variant_key == "ritual":
		_display_tex = GameConfig.load_texture_2d("res://photo_ritual.jpg")
		_accent_col = Color(0.82, 0.28, 0.24)
	elif variant_key == "library":
		_display_tex = GameConfig.load_texture_2d("res://photo_library.jpg")
		_accent_col = Color(0.76, 0.58, 0.34)
	elif variant_key == "family":
		_display_tex = _create_scratched_family_texture()
		_accent_col = Color(0.78, 0.32, 0.28)
	else:
		_display_tex = GameConfig.load_texture_2d("res://photo_corridor.jpg")
		_accent_col = Color(0.68, 0.64, 0.56)

	# Outer dark wood frame bars + backing + subtle easel leg
	var back := MeshInstance3D.new()
	var bk_m := BoxMesh.new()
	bk_m.size = Vector3(0.32, 0.25, 0.016)
	back.mesh = bk_m
	back.material_override = mat_wood
	back.position = Vector3(0.0, 0.125, 0.0)
	frame_pivot.add_child(back)

	for sy: float in [-0.115, 0.115]:
		var bar := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.34, 0.024, 0.028)
		bar.mesh = bm
		bar.material_override = mat_wood
		bar.position = Vector3(0.0, 0.125 + sy, 0.008)
		frame_pivot.add_child(bar)

	for sx: float in [-0.158, 0.158]:
		var side := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.024, 0.254, 0.028)
		side.mesh = sm
		side.material_override = mat_wood
		side.position = Vector3(sx, 0.125, 0.008)
		frame_pivot.add_child(side)

	var mat_quad := MeshInstance3D.new()
	var mq_m := QuadMesh.new()
	mq_m.size = Vector2(0.292, 0.212)
	mat_quad.mesh = mq_m
	mat_quad.material_override = mat_matboard
	mat_quad.position = Vector3(0.0, 0.125, 0.010)
	frame_pivot.add_child(mat_quad)

	var photo_quad := MeshInstance3D.new()
	var pq_m := QuadMesh.new()
	pq_m.size = Vector2(0.255, 0.178)
	photo_quad.mesh = pq_m
	var mat_photo := StandardMaterial3D.new()
	mat_photo.albedo_texture = _display_tex
	mat_photo.roughness = 0.58
	photo_quad.material_override = mat_photo
	photo_quad.position = Vector3(0.0, 0.125, 0.0125)
	frame_pivot.add_child(photo_quad)

	_arabic_word = String(PIC_ARABIC_MAP.get(variant_key, "ظِلٌّ قَدِيمٌ"))
	var ar_font: Font = GameConfig.load_font("res://arabic_font.ttf")
	var ar_lbl := Label3D.new()
	ar_lbl.text = _arabic_word
	if ar_font != null:
		ar_lbl.font = ar_font
	ar_lbl.font_size = 72
	ar_lbl.pixel_size = 0.00052
	ar_lbl.text_direction = TextServer.DIRECTION_RTL
	ar_lbl.modulate = Color(0.72, 0.08, 0.06, 0.92)
	ar_lbl.outline_modulate = Color(0.05, 0.02, 0.02, 0.90)
	ar_lbl.outline_size = 6
	ar_lbl.position = Vector3(0.045, 0.175, 0.0145)
	frame_pivot.add_child(ar_lbl)

	# White highlight outline around targeted picture frame
	_highlight_border = Node3D.new()
	_highlight_border.visible = false
	frame_pivot.add_child(_highlight_border)
	var mat_white := StandardMaterial3D.new()
	mat_white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_white.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	for sy: float in [-0.130, 0.130]:
		var hb := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(0.362, 0.009, 0.034)
		hb.mesh = hbm
		hb.material_override = mat_white
		hb.position = Vector3(0.0, 0.125 + sy, 0.009)
		_highlight_border.add_child(hb)
	for sx: float in [-0.176, 0.176]:
		var vb := MeshInstance3D.new()
		var vbm := BoxMesh.new()
		vbm.size = Vector3(0.009, 0.269, 0.034)
		vb.mesh = vbm
		vb.material_override = mat_white
		vb.position = Vector3(sx, 0.125, 0.009)
		_highlight_border.add_child(vb)

	# Small easel stand behind frame
	var stand := MeshInstance3D.new()
	var st_m := BoxMesh.new()
	st_m.size = Vector3(0.045, 0.18, 0.014)
	stand.mesh = st_m
	stand.material_override = mat_wood
	stand.position = Vector3(0.0, 0.09, -0.048)
	stand.rotation_degrees.x = 24.0
	frame_pivot.add_child(stand)


func _build_book_prop() -> void:
	var book_idx: int = 0
	if variant_key.begins_with("book_"):
		book_idx = clampi(int(variant_key.substr(5)), 0, 15)
	var col_i: int = book_idx % 4
	var row_i: int = book_idx / 4

	var full_atlas := GameConfig.load_texture_2d("res://library_books.jpg")
	if full_atlas != null:
		var atlas_tex := AtlasTexture.new()
		atlas_tex.atlas = full_atlas
		# Cover occupies x in [124..508] within each 512x512 cell of 2048x2048 grid
		atlas_tex.region = Rect2(float(col_i) * 512.0 + 124.0, float(row_i) * 512.0 + 6.0, 382.0, 500.0)
		_display_tex = atlas_tex
	_accent_col = Color(0.76, 0.64, 0.42)

	var mat_pages := StandardMaterial3D.new()
	mat_pages.albedo_color = Color(0.86, 0.81, 0.70)
	mat_pages.roughness = 0.85

	var mat_cover := StandardMaterial3D.new()
	if full_atlas != null:
		mat_cover.albedo_texture = full_atlas
	mat_cover.roughness = 0.64
	mat_cover.uv1_scale = Vector3(0.25, 0.25, 1.0)
	mat_cover.uv1_offset = Vector3(float(col_i) * 0.25, float(row_i) * 0.25, 0.0)

	# White paper page block
	var pages := MeshInstance3D.new()
	var pg_m := BoxMesh.new()
	pg_m.size = Vector3(0.22, 0.042, 0.30)
	pages.mesh = pg_m
	pages.material_override = mat_pages
	pages.position = Vector3(0.0, 0.025, 0.0)
	visual_root.add_child(pages)

	# Bottom board + spine edge + top cover textured with the real Turkish cover
	var top_cover := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u0: float = 0.244
	var u1: float = 0.994
	var v0: float = 0.012
	var v1: float = 0.988
	var y_top: float = 0.049
	var p0 := Vector3(-0.116, y_top, -0.156)
	var p1 := Vector3(0.116, y_top, -0.156)
	var p2 := Vector3(0.116, y_top, 0.156)
	var p3 := Vector3(-0.116, y_top, 0.156)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(p0)
	st.set_uv(Vector2(u1, v0))
	st.add_vertex(p1)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(p2)
	st.set_uv(Vector2(u0, v0))
	st.add_vertex(p0)
	st.set_uv(Vector2(u1, v1))
	st.add_vertex(p2)
	st.set_uv(Vector2(u0, v1))
	st.add_vertex(p3)
	st.generate_normals()
	top_cover.mesh = st.commit()
	top_cover.material_override = mat_cover
	visual_root.add_child(top_cover)

	# Left spine + bottom board matching cover palette
	var spine_bar := MeshInstance3D.new()
	var sb_m := BoxMesh.new()
	sb_m.size = Vector3(0.016, 0.049, 0.312)
	spine_bar.mesh = sb_m
	spine_bar.material_override = mat_cover
	spine_bar.position = Vector3(-0.110, 0.025, 0.0)
	visual_root.add_child(spine_bar)

	# White highlight outline around targeted book
	_highlight_border = Node3D.new()
	_highlight_border.visible = false
	visual_root.add_child(_highlight_border)
	var mat_white_b := StandardMaterial3D.new()
	mat_white_b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_white_b.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	for bz: float in [-0.162, 0.162]:
		var hb := MeshInstance3D.new()
		var hbm := BoxMesh.new()
		hbm.size = Vector3(0.244, 0.007, 0.008)
		hb.mesh = hbm
		hb.material_override = mat_white_b
		hb.position = Vector3(0.0, 0.052, bz)
		_highlight_border.add_child(hb)
	for bx: float in [-0.120, 0.120]:
		var vb := MeshInstance3D.new()
		var vbm := BoxMesh.new()
		vbm.size = Vector3(0.008, 0.007, 0.332)
		vb.mesh = vbm
		vb.material_override = mat_white_b
		vb.position = Vector3(bx, 0.052, 0.0)
		_highlight_border.add_child(vb)


func _create_scratched_family_texture() -> ImageTexture:
	var w: int = 320
	var h: int = 240
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var n := FastNoiseLite.new()
	n.seed = 9871
	n.frequency = 0.045
	for y in range(h):
		for x in range(w):
			var nx: float = (float(x) / float(w)) * 2.0 - 1.0
			var ny: float = (float(y) / float(h)) * 2.0 - 1.0
			var vig: float = clampf(1.0 - (nx * nx + ny * ny) * 0.58, 0.08, 1.0)
			var grain: float = n.get_noise_2d(float(x), float(y)) * 0.09
			var base: float = clampf((0.26 + grain) * vig, 0.02, 0.48)
			img.set_pixel(x, y, Color(base * 1.15, base * 0.96, base * 0.76))

	var draw_blob := func(cx: float, cy: float, rx: float, ry: float, col: Color):
		for py in range(maxi(0, int(cy - ry) - 1), mini(h, int(cy + ry) + 2)):
			for px in range(maxi(0, int(cx - rx) - 1), mini(w, int(cx + rx) + 2)):
				var dx: float = (float(px) - cx) / rx
				var dy: float = (float(py) - cy) / ry
				var d: float = dx * dx + dy * dy
				if d <= 1.0:
					var al: float = clampf((1.0 - d) * 1.8, 0.0, 1.0) * col.a
					var prev: Color = img.get_pixel(px, py)
					img.set_pixel(px, py, prev.lerp(Color(col.r, col.g, col.b), al))

	# 3 ghostly dark standing family silhouettes
	for p_spec in [
		{"x": 92.0, "y": 130.0, "sc": 0.96},
		{"x": 160.0, "y": 144.0, "sc": 0.76},
		{"x": 228.0, "y": 124.0, "sc": 1.04},
	]:
		var fx: float = float(p_spec["x"])
		var fy: float = float(p_spec["y"])
		var sc: float = float(p_spec["sc"])
		draw_blob.call(fx, fy + 48.0 * sc, 28.0 * sc, 54.0 * sc, Color(0.05, 0.04, 0.035, 0.96))
		draw_blob.call(fx, fy - 20.0 * sc, 18.0 * sc, 23.0 * sc, Color(0.32, 0.27, 0.21, 0.90))
		# Scratched hollow eye sockets & bloody scratch marks
		for sx: float in [-5.5, 5.5]:
			draw_blob.call(fx + sx * sc, fy - 22.0 * sc, 4.2 * sc, 5.0 * sc, Color(0.02, 0.01, 0.01, 0.98))
		for k in range(-22, 23):
			var px: int = int(fx) + k
			var py: int = int(fy - 22.0 * sc + sin(float(k) * 0.4) * 3.0)
			if px >= 0 and px < w and py >= 1 and py < h - 1:
				img.set_pixel(px, py, Color(0.42, 0.05, 0.04))
				img.set_pixel(px, py + 1, Color(0.04, 0.02, 0.02))

	# Jagged dark scratches across photograph
	for si in range(6):
		var sx0: float = 36.0 + float(si) * 44.0
		for step in range(90):
			var t: float = float(step) / 90.0
			var px: int = int(sx0 + t * 28.0 + sin(t * 14.0 + float(si)) * 3.0)
			var py: int = int(42.0 + t * 150.0)
			if px >= 0 and px < w and py >= 0 and py < h:
				img.set_pixel(px, py, Color(0.05, 0.03, 0.025))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
