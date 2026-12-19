extends StaticBody3D

signal bug_jumped(world_pos: Vector3)

@onready var interact_area: Area3D = $InteractArea
@onready var visual_root: Node3D = $VisualRoot

var is_open: bool = false
var loot_kind: String = "empty" # "scroll" | "battery" | "empty"
var _loot_node: Node3D = null
var _lid_pivot: Node3D
var _creak_audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("chests")
	_build_chest_geometry()
	_build_creak_sound()
	if interact_area:
		interact_area.body_entered.connect(_on_interact_body_entered)
		interact_area.body_exited.connect(_on_interact_body_exited)


func assign_loot(kind: String, loot_node: Node3D) -> void:
	loot_kind = kind
	_loot_node = loot_node


func has_uncollected_loot() -> bool:
	return _loot_node != null and is_instance_valid(_loot_node) and not bool(_loot_node.get("_is_collected"))


func can_interact() -> bool:
	if not is_open:
		return true
	return has_uncollected_loot()


func get_interact_prompt() -> String:
	if not is_open:
		return "[E] Sandığı Aç"
	if has_uncollected_loot():
		if loot_kind == "battery":
			return "[E] Gaz Şişesini Al"
		if bool(_loot_node.get("is_spell")):
			return "[E] Büyüyü İncele"
		return "[E] Duayı İncele"
	return ""


func interact(player_node: Node = null) -> void:
	if not is_open:
		open_chest(player_node)
		return
	if has_uncollected_loot():
		if loot_kind == "scroll" and _loot_node.has_method("interact"):
			_loot_node.call("interact", player_node)
		elif _loot_node.has_method("collect_now"):
			_loot_node.call("collect_now", player_node)
		var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
		if p_node and p_node.has_method("refresh_interact_prompt"):
			p_node.call("refresh_interact_prompt")


func open_chest(player_node: Node = null) -> void:
	if is_open:
		return
	is_open = true

	if _creak_audio and _creak_audio.stream:
		_creak_audio.pitch_scale = randf_range(0.94, 1.06)
		_creak_audio.play()

	if _lid_pivot:
		var tw := create_tween()
		tw.tween_property(_lid_pivot, "rotation_degrees:x", -98.0, 0.95).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var trigger_bug: bool = false
	if has_uncollected_loot():
		if _loot_node.has_method("reveal_from_chest"):
			_loot_node.call("reveal_from_chest")
		if player_node and player_node.has_signal("banner_requested"):
			if loot_kind == "battery":
				player_node.emit_signal("banner_requested", "Sandığın içinde Gaz Şişesi var!", 2400.0)
			elif bool(_loot_node.get("is_spell")):
				player_node.emit_signal("banner_requested", "Sandığın içinden Kadim Büyü çıktı!", 2600.0)
			else:
				player_node.emit_signal("banner_requested", "Sandığın içinden Kutsal Dua çıktı!", 2600.0)
		trigger_bug = (randf() < 0.16)
	else:
		trigger_bug = (randf() < 0.45)
		if not trigger_bug and player_node and player_node.has_signal("banner_requested"):
			player_node.emit_signal("banner_requested", "Sandık boş çıktı...", 2000.0)

	if trigger_bug:
		_spawn_leaping_bug(player_node)
		bug_jumped.emit(global_position)

	var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if p_node and p_node.has_method("refresh_interact_prompt"):
		p_node.call("refresh_interact_prompt")


class ChestBugActor extends Node3D:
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
			sm.radius = 0.092 - float(si) * 0.011
			sm.height = 0.135
			seg.mesh = sm
			seg.material_override = mat_chitin
			seg.scale = Vector3(1.18, 0.72, 1.05)
			seg.position = Vector3(0.0, 0.0, float(si) * 0.095 - 0.16)
			add_child(seg)

			if si < 4:
				var stripe := MeshInstance3D.new()
				var stm := BoxMesh.new()
				stm.size = Vector3(0.055, 0.024, 0.045)
				stripe.mesh = stm
				stripe.material_override = mat_crimson
				stripe.position = Vector3(0.0, 0.055 - float(si) * 0.005, float(si) * 0.095 - 0.16)
				add_child(stripe)

				for side: float in [-1.0, 1.0]:
					var leg_pivot := Node3D.new()
					leg_pivot.position = Vector3(side * 0.082, -0.005, float(si) * 0.095 - 0.15)
					leg_pivot.set_meta("side", side)
					leg_pivot.set_meta("idx", si)
					add_child(leg_pivot)
					_legs.append(leg_pivot)

					var femur := MeshInstance3D.new()
					var fm := CylinderMesh.new()
					fm.top_radius = 0.014
					fm.bottom_radius = 0.009
					fm.height = 0.18
					femur.mesh = fm
					femur.material_override = mat_chitin
					femur.position = Vector3(side * 0.075, 0.045, 0.0)
					femur.rotation_degrees = Vector3(0.0, 0.0, side * -58.0)
					leg_pivot.add_child(femur)

					var tibia := MeshInstance3D.new()
					var tm := CylinderMesh.new()
					tm.top_radius = 0.009
					tm.bottom_radius = 0.0025
					tm.height = 0.22
					tibia.mesh = tm
					tibia.material_override = mat_chitin
					tibia.position = Vector3(side * 0.195, -0.035, 0.0)
					tibia.rotation_degrees = Vector3(12.0, 0.0, side * 14.0)
					leg_pivot.add_child(tibia)

		# Glowing red compound eyes + snapping pincer mandibles + antennae
		for ex: float in [-0.036, 0.036]:
			var eye := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radius = 0.022
			em.height = 0.042
			eye.mesh = em
			eye.material_override = mat_eye
			eye.position = Vector3(ex, 0.036, -0.22)
			add_child(eye)

			var ant := MeshInstance3D.new()
			var am := CylinderMesh.new()
			am.top_radius = 0.004
			am.bottom_radius = 0.0015
			am.height = 0.22
			ant.mesh = am
			ant.material_override = mat_chitin
			ant.position = Vector3(ex * 1.4, 0.06, -0.29)
			ant.rotation_degrees = Vector3(-52.0, signf(ex) * -22.0, 0.0)
			add_child(ant)

			var mand_pivot := Node3D.new()
			mand_pivot.position = Vector3(ex * 0.85, -0.01, -0.23)
			mand_pivot.set_meta("side", signf(ex))
			add_child(mand_pivot)
			_mandibles.append(mand_pivot)

			var pincer := MeshInstance3D.new()
			var pm := CylinderMesh.new()
			pm.top_radius = 0.012
			pm.bottom_radius = 0.003
			pm.height = 0.13
			pincer.mesh = pm
			pincer.material_override = mat_crimson
			pincer.position = Vector3(0.0, 0.0, -0.058)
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
	var bug_root := ChestBugActor.new()
	var start_pos: Vector3 = global_position + Vector3(0.0, 0.34, 0.0)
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

	var forward_dir: Vector3 = global_transform.basis.z.normalized()
	var target_pos: Vector3 = start_pos + (forward_dir * 1.45) + Vector3(0.0, 1.32, 0.0)
	if player_node is Node3D:
		var cam := (player_node as Node3D).get_node_or_null("Head/CameraRig/Camera3D") as Camera3D
		if cam != null:
			target_pos = cam.global_position + (-cam.global_transform.basis.z * 0.24)
		else:
			target_pos = (player_node as Node3D).global_position + Vector3(0.0, 1.56, 0.0)

	var rim_pos: Vector3 = global_position + (forward_dir * 0.24) + Vector3(0.0, 0.56, 0.0)
	var rear_pos: Vector3 = rim_pos + (forward_dir * 0.10) + Vector3(0.0, 0.24, 0.0)
	if rim_pos.distance_to(start_pos) > 0.02:
		bug_root.look_at(rim_pos + Vector3(0.0, 0.18, 0.0), Vector3.UP)

	var tw := bug_root.create_tween()
	tw.tween_property(bug_root, "position", rim_pos, 0.15).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(bug_root, "scale", Vector3(1.12, 1.12, 1.12), 0.15)
	tw.tween_callback(func():
		if is_instance_valid(bug_root) and target_pos.distance_to(bug_root.global_position) > 0.05:
			bug_root.look_at(target_pos, Vector3.UP)
	)
	tw.tween_property(bug_root, "position", rear_pos, 0.11).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(bug_root, "rotation_degrees:x", -28.0, 0.11)
	tw.tween_property(bug_root, "position", target_pos, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bug_root, "scale", Vector3(1.65, 1.65, 1.65), 0.22)
	tw.parallel().tween_property(bug_root, "rotation_degrees:z", 22.0, 0.22)
	tw.tween_callback(bug_root.queue_free)


func _on_interact_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_chest"):
		body.call("register_nearby_chest", self)


func _on_interact_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_chest"):
		body.call("unregister_nearby_chest", self)


func _create_chest_wood_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 523
	n.frequency = 0.06
	n.fractal_octaves = 3
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var plank_h: int = sz / 4
	for y in range(sz):
		var seam: bool = (y % plank_h) < 2
		for x in range(sz):
			var g: float = sin(float(y) * 0.42 + n.get_noise_2d(float(x) * 0.22, float(y) * 1.4) * 6.5) * 0.5 + 0.5
			h[y * sz + x] = 0.05 if seam else (0.25 + g * 0.55)
			var lum: float = 0.05 if seam else (0.14 + g * 0.10)
			alb.set_pixel(x, y, Color(lum * 1.35, lum * 0.78, lum * 0.40))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv := Vector3((h[y * sz + xm] - h[y * sz + xp]) * 2.2, (h[ym * sz + x] - h[yp * sz + x]) * 3.0, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _build_chest_geometry() -> void:
	var wtex := _create_chest_wood_textures()
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_texture = wtex["albedo"] as Texture2D
	mat_wood.normal_enabled = true
	mat_wood.normal_texture = wtex["normal"] as Texture2D
	mat_wood.normal_scale = 1.45
	mat_wood.roughness = 0.68
	mat_wood.uv1_triplanar = true
	mat_wood.uv1_scale = Vector3(1.1, 1.1, 1.1)

	var mat_velvet := StandardMaterial3D.new()
	mat_velvet.albedo_color = Color(0.22, 0.035, 0.045)
	mat_velvet.roughness = 0.94

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.085, 0.085, 0.095)
	mat_iron.metallic = 0.88
	mat_iron.roughness = 0.34

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.80, 0.60, 0.22)
	mat_brass.metallic = 0.90
	mat_brass.roughness = 0.24

	# Carved base plinth & corner feet
	for fx: float in [-0.46, 0.46]:
		for fz: float in [-0.26, 0.26]:
			var foot := MeshInstance3D.new()
			var fm := BoxMesh.new()
			fm.size = Vector3(0.14, 0.07, 0.14)
			foot.mesh = fm
			foot.material_override = mat_iron
			foot.position = Vector3(fx, 0.035, fz)
			visual_root.add_child(foot)

	# Hollow chest basin with velvet lining
	var bot := MeshInstance3D.new()
	var bot_m := BoxMesh.new()
	bot_m.size = Vector3(1.06, 0.09, 0.66)
	bot.mesh = bot_m
	bot.material_override = mat_velvet
	bot.position = Vector3(0.0, 0.095, 0.0)
	visual_root.add_child(bot)

	for sz_w: float in [-0.295, 0.295]:
		var wall_fb := MeshInstance3D.new()
		var wfb_m := BoxMesh.new()
		wfb_m.size = Vector3(1.06, 0.38, 0.07)
		wall_fb.mesh = wfb_m
		wall_fb.material_override = mat_wood
		wall_fb.position = Vector3(0.0, 0.28, sz_w)
		visual_root.add_child(wall_fb)

		var trim_fb := MeshInstance3D.new()
		var tfb_m := BoxMesh.new()
		tfb_m.size = Vector3(1.10, 0.045, 0.085)
		trim_fb.mesh = tfb_m
		trim_fb.material_override = mat_iron
		trim_fb.position = Vector3(0.0, 0.095, sz_w * 1.02)
		visual_root.add_child(trim_fb)

	for sx_w: float in [-0.495, 0.495]:
		var wall_lr := MeshInstance3D.new()
		var wlr_m := BoxMesh.new()
		wlr_m.size = Vector3(0.07, 0.38, 0.58)
		wall_lr.mesh = wlr_m
		wall_lr.material_override = mat_wood
		wall_lr.position = Vector3(sx_w, 0.28, 0.0)
		visual_root.add_child(wall_lr)

	# Iron corner brackets + studs
	for sx_b: float in [-0.48, 0.48]:
		for sz_b: float in [-0.305, 0.305]:
			var corner := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.11, 0.42, 0.085)
			corner.mesh = cm
			corner.material_override = mat_iron
			corner.position = Vector3(sx_b, 0.27, sz_b)
			visual_root.add_child(corner)

	# Front vertical iron straps + ornate brass lock plate & padlock
	for bx_s: float in [-0.34, 0.34]:
		var f_strap := MeshInstance3D.new()
		var fsm := BoxMesh.new()
		fsm.size = Vector3(0.065, 0.39, 0.03)
		f_strap.mesh = fsm
		f_strap.material_override = mat_iron
		f_strap.position = Vector3(bx_s, 0.275, 0.33)
		visual_root.add_child(f_strap)

	var lock_plate := MeshInstance3D.new()
	var lpm := BoxMesh.new()
	lpm.size = Vector3(0.16, 0.18, 0.032)
	lock_plate.mesh = lpm
	lock_plate.material_override = mat_brass
	lock_plate.position = Vector3(0.0, 0.35, 0.338)
	visual_root.add_child(lock_plate)

	var padlock := MeshInstance3D.new()
	var plm := BoxMesh.new()
	plm.size = Vector3(0.075, 0.095, 0.038)
	padlock.mesh = plm
	padlock.material_override = mat_brass
	padlock.position = Vector3(0.0, 0.26, 0.352)
	visual_root.add_child(padlock)

	var keyhole := MeshInstance3D.new()
	var khm := BoxMesh.new()
	khm.size = Vector3(0.018, 0.040, 0.044)
	keyhole.mesh = khm
	keyhole.material_override = mat_iron
	keyhole.position = Vector3(0.0, 0.26, 0.356)
	visual_root.add_child(keyhole)

	# Side iron carrying rings
	for sx_r: float in [-0.555, 0.555]:
		var bracket := MeshInstance3D.new()
		var brm := BoxMesh.new()
		brm.size = Vector3(0.03, 0.09, 0.12)
		bracket.mesh = brm
		bracket.material_override = mat_iron
		bracket.position = Vector3(sx_r * 0.96, 0.29, 0.0)
		visual_root.add_child(bracket)

		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.048
		rm.outer_radius = 0.072
		ring.mesh = rm
		ring.material_override = mat_iron
		ring.rotation_degrees.z = 90.0
		ring.position = Vector3(sx_r, 0.26, 0.0)
		visual_root.add_child(ring)

	# Hinged vaulted Lid Pivot at back top edge (-Z)
	_lid_pivot = Node3D.new()
	_lid_pivot.position = Vector3(0.0, 0.47, -0.33)
	visual_root.add_child(_lid_pivot)

	var lid_main := MeshInstance3D.new()
	var lm_box := BoxMesh.new()
	lm_box.size = Vector3(1.10, 0.13, 0.69)
	lid_main.mesh = lm_box
	lid_main.material_override = mat_wood
	lid_main.position = Vector3(0.0, 0.065, 0.33)
	_lid_pivot.add_child(lid_main)

	var lid_crown := MeshInstance3D.new()
	var lc_box := BoxMesh.new()
	lc_box.size = Vector3(1.06, 0.095, 0.50)
	lid_crown.mesh = lc_box
	lid_crown.material_override = mat_wood
	lid_crown.position = Vector3(0.0, 0.165, 0.33)
	_lid_pivot.add_child(lid_crown)

	var lid_ridge := MeshInstance3D.new()
	var lr_box := BoxMesh.new()
	lr_box.size = Vector3(1.04, 0.055, 0.28)
	lid_ridge.mesh = lr_box
	lid_ridge.material_override = mat_wood
	lid_ridge.position = Vector3(0.0, 0.225, 0.33)
	_lid_pivot.add_child(lid_ridge)

	for bx: float in [-0.36, 0.0, 0.36]:
		var band := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.075, 0.26, 0.72)
		band.mesh = bm
		band.material_override = mat_iron
		band.position = Vector3(bx, 0.125, 0.33)
		_lid_pivot.add_child(band)

	var hasp := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.085, 0.15, 0.042)
	hasp.mesh = hm
	hasp.material_override = mat_brass
	hasp.position = Vector3(0.0, -0.02, 0.685)
	_lid_pivot.add_child(hasp)


func _build_creak_sound() -> void:
	_creak_audio = AudioStreamPlayer3D.new()
	_creak_audio.position = Vector3(0.0, 0.5, 0.0)
	_creak_audio.volume_db = 5.5
	_creak_audio.max_db = 7.0
	_creak_audio.unit_size = 6.5
	_creak_audio.max_distance = 22.0
	add_child(_creak_audio)

	var sr: int = 22050
	var dur: float = 0.34
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 419
	var lp := 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, raw, 0.22)
		# Brass latch snap at start
		var latch: float = (sin(TAU * 680.0 * t) * 0.5 + sin(TAU * 1120.0 * t) * 0.35 + lp * 0.4) * exp(-t * 62.0) * 0.65
		# Eerie wooden lid hinge creak sweeping pitch quickly
		var creak_t: float = maxf(0.0, t - 0.03)
		var creak_env: float = minf(creak_t / 0.03, 1.0) * exp(-creak_t * 6.8) if t >= 0.03 else 0.0
		var stick_slip: float = 0.55 + 0.45 * sin(TAU * 24.0 * creak_t)
		var freq: float = lerpf(135.0, 228.0, clampf(creak_t / 0.22, 0.0, 1.0)) + sin(creak_t * 36.0) * 14.0
		var creak: float = (sin(TAU * freq * creak_t) * 0.55 + sin(TAU * freq * 1.54 * creak_t) * 0.35 + sin(TAU * freq * 2.28 * creak_t) * 0.20) * stick_slip * creak_env
		# Wood thump when lid hits stop around 0.24s
		var thump_t: float = maxf(0.0, t - 0.23)
		var thump: float = (sin(TAU * 90.0 * thump_t) * 0.7 + lp * 0.5) * exp(-thump_t * 32.0) * 0.55 if t >= 0.23 else 0.0
		var mix: float = clampf((latch + creak + thump) * 0.85, -1.0, 1.0)
		data.encode_s16(i * 2, int(mix * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	_creak_audio.stream = wav
