extends StaticBody3D

signal bug_jumped(world_pos: Vector3)

@onready var interact_area: Area3D = $InteractArea
@onready var visual_root: Node3D = $VisualRoot

var is_open: bool = false
var _is_animating: bool = false
var _first_opened: bool = false
var _key_collected: bool = false
var _key_mesh_pivot: Node3D = null
var loot_kind: String = "empty"
var _loot_node: Node3D = null
var _top_drawer_pivot: Node3D
var _mid_drawer_pivot: Node3D
var _slide_audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("drawers")
	_build_drawer_geometry()
	_build_slide_sound()
	if interact_area:
		interact_area.body_entered.connect(_on_interact_body_entered)
		interact_area.body_exited.connect(_on_interact_body_exited)


func assign_loot(kind: String, loot_node: Node3D) -> void:
	loot_kind = kind
	_loot_node = loot_node
	if kind == "key":
		_key_collected = false
		_ensure_key_mesh()


func _ensure_key_mesh() -> void:
	if _key_mesh_pivot != null or _top_drawer_pivot == null:
		return
	_key_mesh_pivot = Node3D.new()
	_key_mesh_pivot.position = Vector3(0.0, -0.056, 0.055)
	_key_mesh_pivot.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	_top_drawer_pivot.add_child(_key_mesh_pivot)

	var mat_brass_key := StandardMaterial3D.new()
	mat_brass_key.albedo_color = Color(0.88, 0.68, 0.24)
	mat_brass_key.metallic = 0.92
	mat_brass_key.roughness = 0.24
	mat_brass_key.emission_enabled = true
	mat_brass_key.emission = Color(0.75, 0.54, 0.16)
	mat_brass_key.emission_energy_multiplier = 0.35

	var bow := MeshInstance3D.new()
	var bm := TorusMesh.new()
	bm.inner_radius = 0.024
	bm.outer_radius = 0.040
	bow.mesh = bm
	bow.material_override = mat_brass_key
	bow.position = Vector3(-0.075, 0.0, 0.0)
	_key_mesh_pivot.add_child(bow)

	var shaft := MeshInstance3D.new()
	var shm := CylinderMesh.new()
	shm.top_radius = 0.009
	shm.bottom_radius = 0.009
	shm.height = 0.155
	shaft.mesh = shm
	shaft.material_override = mat_brass_key
	shaft.rotation_degrees.z = 90.0
	shaft.position = Vector3(0.032, 0.0, 0.0)
	_key_mesh_pivot.add_child(shaft)

	for tx: float in [0.072, 0.098]:
		var tooth := MeshInstance3D.new()
		var tm := BoxMesh.new()
		tm.size = Vector3(0.016, 0.012, 0.032)
		tooth.mesh = tm
		tooth.material_override = mat_brass_key
		tooth.position = Vector3(tx, 0.0, 0.018)
		_key_mesh_pivot.add_child(tooth)


func has_uncollected_loot() -> bool:
	if loot_kind == "key":
		return not _key_collected
	return _loot_node != null and is_instance_valid(_loot_node) and not bool(_loot_node.get("_is_collected"))


func can_interact() -> bool:
	return not _is_animating


func get_interact_prompt() -> String:
	if _is_animating:
		return ""
	if not is_open:
		return "[E] Çekmeceyi Aç"
	if has_uncollected_loot():
		if loot_kind == "key":
			return "[E] Anahtarı Al"
		if loot_kind == "battery":
			return "[E] Gaz Şişesini Al"
		if bool(_loot_node.get("is_spell")):
			return "[E] Büyüyü İncele"
		return "[E] Duayı İncele"
	return "[E] Çekmeceyi Kapat"


func interact(player_node: Node = null) -> void:
	if _is_animating:
		return
	if not is_open:
		open_drawer(player_node)
		return
	if has_uncollected_loot():
		if loot_kind == "key":
			_key_collected = true
			if _key_mesh_pivot:
				_key_mesh_pivot.visible = false
			var p_k: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
			if p_k and p_k.has_method("collect_room_key"):
				p_k.call("collect_room_key")
			if p_k and p_k.has_signal("banner_requested"):
				p_k.emit_signal("banner_requested", "Paslı Anahtar alındı! Labirentteki kilitli kapıyı açabilir.", 3400.0)
			if p_k and p_k.has_method("refresh_interact_prompt"):
				p_k.call("refresh_interact_prompt")
			return
		if loot_kind == "scroll" and _loot_node.has_method("interact"):
			_loot_node.call("interact", player_node)
		elif _loot_node.has_method("collect_now"):
			_loot_node.call("collect_now", player_node)
		var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
		if p_node and p_node.has_method("refresh_interact_prompt"):
			p_node.call("refresh_interact_prompt")
		return
	close_drawer(player_node)


func open_drawer(player_node: Node = null) -> void:
	if is_open or _is_animating:
		return
	is_open = true
	_is_animating = true
	var first_time: bool = not _first_opened
	_first_opened = true

	if _slide_audio and _slide_audio.stream:
		_slide_audio.pitch_scale = randf_range(0.84, 0.94)
		_slide_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	if _top_drawer_pivot:
		tw.tween_property(_top_drawer_pivot, "position:z", 0.34, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _mid_drawer_pivot:
		tw.tween_property(_mid_drawer_pivot, "position:z", 0.16, 0.90).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.chain().tween_callback(func():
		_is_animating = false
		var p_done: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
		if p_done and p_done.has_method("refresh_interact_prompt"):
			p_done.call("refresh_interact_prompt")
	)

	if first_time:
		var trigger_bug: bool = false
		if has_uncollected_loot():
			if loot_kind == "key":
				_ensure_key_mesh()
				if player_node and player_node.has_signal("banner_requested"):
					player_node.emit_signal("banner_requested", "Çekmecenin içinde paslı bir Anahtar parlıyor!", 2800.0)
				trigger_bug = false
			else:
				_loot_node.position = global_position + global_transform.basis.z * 0.30
				if _loot_node.has_method("reveal_from_chest"):
					_loot_node.call("reveal_from_chest")
				if player_node and player_node.has_signal("banner_requested"):
					if loot_kind == "battery":
						player_node.emit_signal("banner_requested", "Çekmecenin içinde Gaz Şişesi var!", 2400.0)
					elif bool(_loot_node.get("is_spell")):
						player_node.emit_signal("banner_requested", "Çekmeceden Kadim Büyü çıktı!", 2600.0)
					else:
						player_node.emit_signal("banner_requested", "Çekmeceden Kutsal Dua çıktı!", 2600.0)
				trigger_bug = (randf() < 0.14)
		else:
			trigger_bug = (randf() < 0.32)
			if not trigger_bug and player_node and player_node.has_signal("banner_requested"):
				player_node.emit_signal("banner_requested", "Çekmece boş çıktı...", 2000.0)

		if trigger_bug:
			_spawn_leaping_bug(player_node)
			bug_jumped.emit(global_position)

	var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if p_node and p_node.has_method("refresh_interact_prompt"):
		p_node.call("refresh_interact_prompt")


func close_drawer(player_node: Node = null) -> void:
	if not is_open or _is_animating:
		return
	is_open = false
	_is_animating = true

	if _slide_audio and _slide_audio.stream:
		_slide_audio.pitch_scale = randf_range(0.88, 0.98)
		_slide_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	if _top_drawer_pivot:
		tw.tween_property(_top_drawer_pivot, "position:z", 0.0, 0.82).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if _mid_drawer_pivot:
		tw.tween_property(_mid_drawer_pivot, "position:z", 0.0, 0.86).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.chain().tween_callback(func():
		_is_animating = false
		var p_done: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
		if p_done and p_done.has_method("refresh_interact_prompt"):
			p_done.call("refresh_interact_prompt")
	)

	var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if p_node and p_node.has_method("refresh_interact_prompt"):
		p_node.call("refresh_interact_prompt")


class DrawerBugActor extends Node3D:
	var _legs: Array[Node3D] = []
	var _mandibles: Array[Node3D] = []
	var _t: float = 0.0

	func setup(mat_chitin: Material, mat_eye: Material, mat_crimson: Material) -> void:
		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.12, 0.06)
		glow.light_energy = 1.4
		glow.omni_range = 1.6
		glow.position = Vector3(0.0, 0.06, -0.18)
		add_child(glow)

		for si in range(5):
			var seg := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.088 - float(si) * 0.010
			sm.height = 0.128
			seg.mesh = sm
			seg.material_override = mat_chitin
			seg.scale = Vector3(1.16, 0.72, 1.05)
			seg.position = Vector3(0.0, 0.0, float(si) * 0.092 - 0.15)
			add_child(seg)

			if si < 4:
				var stripe := MeshInstance3D.new()
				var stm := BoxMesh.new()
				stm.size = Vector3(0.052, 0.022, 0.042)
				stripe.mesh = stm
				stripe.material_override = mat_crimson
				stripe.position = Vector3(0.0, 0.052 - float(si) * 0.005, float(si) * 0.092 - 0.15)
				add_child(stripe)

				for side: float in [-1.0, 1.0]:
					var leg_pivot := Node3D.new()
					leg_pivot.position = Vector3(side * 0.078, -0.005, float(si) * 0.092 - 0.14)
					leg_pivot.set_meta("side", side)
					leg_pivot.set_meta("idx", si)
					add_child(leg_pivot)
					_legs.append(leg_pivot)

					var femur := MeshInstance3D.new()
					var fm := CylinderMesh.new()
					fm.top_radius = 0.013
					fm.bottom_radius = 0.008
					fm.height = 0.17
					femur.mesh = fm
					femur.material_override = mat_chitin
					femur.position = Vector3(side * 0.072, 0.042, 0.0)
					femur.rotation_degrees = Vector3(0.0, 0.0, side * -58.0)
					leg_pivot.add_child(femur)

					var tibia := MeshInstance3D.new()
					var tm := CylinderMesh.new()
					tm.top_radius = 0.008
					tm.bottom_radius = 0.0024
					tm.height = 0.21
					tibia.mesh = tm
					tibia.material_override = mat_chitin
					tibia.position = Vector3(side * 0.185, -0.032, 0.0)
					tibia.rotation_degrees = Vector3(12.0, 0.0, side * 14.0)
					leg_pivot.add_child(tibia)

		for ex: float in [-0.034, 0.034]:
			var eye := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radius = 0.021
			em.height = 0.040
			eye.mesh = em
			eye.material_override = mat_eye
			eye.position = Vector3(ex, 0.034, -0.21)
			add_child(eye)

			var mand_pivot := Node3D.new()
			mand_pivot.position = Vector3(ex * 0.85, -0.01, -0.22)
			mand_pivot.set_meta("side", signf(ex))
			add_child(mand_pivot)
			_mandibles.append(mand_pivot)

			var pincer := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.011
			pm.bottom_radius = 0.003
			pm.height = 0.12
			pincer.mesh = pm
			pincer.material_override = mat_crimson
			pincer.position = Vector3(0.0, 0.0, -0.054)
			pincer.rotation_degrees = Vector3(88.0, signf(ex) * 24.0, 0.0)
			mand_pivot.add_child(pincer)

	func _process(delta: float) -> void:
		_t += delta
		for lp in _legs:
			var side: float = float(lp.get_meta("side"))
			var idx: int = int(lp.get_meta("idx"))
			var phase: float = _t * 36.0 + float(idx) * 1.45 + (PI if side > 0.0 else 0.0)
			lp.rotation.y = sin(phase) * 0.48
			lp.rotation.z = cos(phase) * 0.34 * side
		for mp in _mandibles:
			var side: float = float(mp.get_meta("side"))
			mp.rotation.y = side * (0.15 + 0.35 * absf(sin(_t * 28.0)))


func _spawn_leaping_bug(player_node: Node) -> void:
	var bug_root := DrawerBugActor.new()
	var forward_dir: Vector3 = global_transform.basis.z.normalized()
	var start_pos: Vector3 = global_position + forward_dir * 0.22 + Vector3(0.0, 0.74, 0.0)
	bug_root.position = start_pos
	get_parent().add_child(bug_root)

	var mat_chitin := StandardMaterial3D.new()
	mat_chitin.albedo_color = Color(0.06, 0.032, 0.024)
	mat_chitin.roughness = 0.22
	mat_chitin.metallic = 0.38

	var mat_crimson := StandardMaterial3D.new()
	mat_crimson.albedo_color = Color(0.38, 0.04, 0.03)
	mat_crimson.roughness = 0.30

	var mat_eye := StandardMaterial3D.new()
	mat_eye.albedo_color = Color(1.0, 0.12, 0.08)
	mat_eye.emission_enabled = true
	mat_eye.emission = Color(1.0, 0.08, 0.05)
	mat_eye.emission_energy_multiplier = 5.2

	bug_root.setup(mat_chitin, mat_eye, mat_crimson)

	var target_pos: Vector3 = start_pos + (forward_dir * 1.35) + Vector3(0.0, 0.90, 0.0)
	if player_node is Node3D:
		var cam := (player_node as Node3D).get_node_or_null("Head/CameraRig/Camera3D") as Camera3D
		if cam != null:
			target_pos = cam.global_position + (-cam.global_transform.basis.z * 0.24)
		else:
			target_pos = (player_node as Node3D).global_position + Vector3(0.0, 1.56, 0.0)

	var rim_pos: Vector3 = start_pos + (forward_dir * 0.18) + Vector3(0.0, 0.16, 0.0)
	var rear_pos: Vector3 = rim_pos + Vector3(0.0, 0.18, 0.0)
	if rim_pos.distance_to(start_pos) > 0.02:
		bug_root.look_at(rim_pos + Vector3(0.0, 0.10, 0.0), Vector3.UP)

	var tw := bug_root.create_tween()
	tw.tween_property(bug_root, "position", rim_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(bug_root) and target_pos.distance_to(bug_root.global_position) > 0.05:
			bug_root.look_at(target_pos, Vector3.UP)
	)
	tw.tween_property(bug_root, "position", rear_pos, 0.10).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(bug_root, "position", target_pos, 0.17).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bug_root, "scale", Vector3(1.58, 1.58, 1.58), 0.17)
	tw.tween_callback(func():
		if is_instance_valid(bug_root):
			bug_root.queue_free()
	)


func _on_interact_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_drawer"):
		body.call("register_nearby_drawer", self)


func _on_interact_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_drawer"):
		body.call("unregister_nearby_drawer", self)


func _create_drawer_wood_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 491
	n.frequency = 0.055
	n.fractal_octaves = 4
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var grain: float = sin(float(x) * 0.58 + n.get_noise_2d(float(x) * 1.4, float(y) * 0.18) * 7.0) * 0.5 + 0.5
			h[y * sz + x] = 0.25 + grain * 0.55
			var v: float = 0.082 + grain * 0.088
			alb.set_pixel(x, y, Color(v * 1.24, v * 0.72, v * 0.36))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv := Vector3((h[y * sz + xm] - h[y * sz + xp]) * 2.8, (h[ym * sz + x] - h[yp * sz + x]) * 1.4, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _add_drawer_box(parent_node: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent_node.add_child(mi)


func _build_drawer_geometry() -> void:
	var wood := _create_drawer_wood_textures()
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_texture = wood["albedo"] as Texture2D
	mat_wood.normal_enabled = true
	mat_wood.normal_texture = wood["normal"] as Texture2D
	mat_wood.normal_scale = 0.9
	mat_wood.roughness = 0.72
	mat_wood.uv1_triplanar = true
	mat_wood.uv1_scale = Vector3(1.1, 1.1, 1.1)

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_texture = wood["albedo"] as Texture2D
	mat_trim.albedo_color = Color(0.58, 0.44, 0.34)
	mat_trim.roughness = 0.78
	mat_trim.uv1_triplanar = true

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.76, 0.58, 0.24)
	mat_brass.metallic = 0.84
	mat_brass.roughness = 0.28

	# Outer cabinet shell (open front bays so drawers actually slide out!)
	_add_drawer_box(visual_root, Vector3(1.06, 0.07, 0.52), Vector3(0.0, 0.905, 0.0), mat_trim) # top overhanging ledge
	_add_drawer_box(visual_root, Vector3(1.00, 0.06, 0.48), Vector3(0.0, 0.11, 0.0), mat_trim)  # bottom plinth
	_add_drawer_box(visual_root, Vector3(0.06, 0.76, 0.48), Vector3(-0.47, 0.50, 0.0), mat_wood) # left side
	_add_drawer_box(visual_root, Vector3(0.06, 0.76, 0.48), Vector3(0.47, 0.50, 0.0), mat_wood)  # right side
	_add_drawer_box(visual_root, Vector3(0.88, 0.76, 0.05), Vector3(0.0, 0.50, -0.215), mat_wood) # back panel
	_add_drawer_box(visual_root, Vector3(0.90, 0.03, 0.44), Vector3(0.0, 0.625, 0.0), mat_trim) # divider shelf
	_add_drawer_box(visual_root, Vector3(0.90, 0.03, 0.44), Vector3(0.0, 0.375, 0.0), mat_trim) # divider shelf

	# 4 corner carved feet
	for fx: float in [-0.45, 0.45]:
		for fz: float in [-0.20, 0.20]:
			_add_drawer_box(visual_root, Vector3(0.07, 0.08, 0.07), Vector3(fx, 0.04, fz), mat_trim)

	# 3 tiered sliding drawers (top & middle animate out!)
	var drawer_heights := [0.75, 0.50, 0.25]
	for di in range(3):
		var pivot := Node3D.new()
		pivot.position = Vector3(0.0, drawer_heights[di], 0.0)
		visual_root.add_child(pivot)
		if di == 0:
			_top_drawer_pivot = pivot
		elif di == 1:
			_mid_drawer_pivot = pivot

		# Drawer tray sides & bottom
		_add_drawer_box(pivot, Vector3(0.84, 0.025, 0.40), Vector3(0.0, -0.085, 0.0), mat_trim)
		_add_drawer_box(pivot, Vector3(0.03, 0.16, 0.40), Vector3(-0.405, 0.0, 0.0), mat_trim)
		_add_drawer_box(pivot, Vector3(0.03, 0.16, 0.40), Vector3(0.405, 0.0, 0.0), mat_trim)
		_add_drawer_box(pivot, Vector3(0.84, 0.16, 0.03), Vector3(0.0, 0.0, -0.185), mat_trim)
		# Ornate beveled front face
		_add_drawer_box(pivot, Vector3(0.88, 0.21, 0.045), Vector3(0.0, 0.0, 0.22), mat_wood)
		# Brass pulls (left & right knobs)
		for kx: float in [-0.24, 0.24]:
			var knob := MeshInstance3D.new()
			var km := SphereMesh.new()
			km.radius = 0.022
			km.height = 0.044
			knob.mesh = km
			knob.material_override = mat_brass
			knob.position = Vector3(kx, 0.0, 0.255)
			pivot.add_child(knob)


func _build_slide_sound() -> void:
	_slide_audio = AudioStreamPlayer3D.new()
	_slide_audio.max_distance = 14.0
	_slide_audio.unit_size = 3.2
	add_child(_slide_audio)

	var sr: int = 22050
	var dur: float = 0.34
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9411
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.18)
		var slide_env: float = sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 2.2)
		var wood_rub: float = lp * 0.65 + sin(TAU * lerpf(160.0, 110.0, t / dur) * t) * 0.22
		var clack: float = sin(TAU * 95.0 * t) * exp(-t * 36.0) * 0.45
		var val: float = clampf((wood_rub * slide_env + clack) * 0.72, -1.0, 1.0)
		data.encode_s16(i * 2, int(val * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	_slide_audio.stream = wav
