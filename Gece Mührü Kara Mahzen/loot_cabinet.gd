extends StaticBody3D

signal bug_jumped(world_pos: Vector3)

@onready var interact_area: Area3D = $InteractArea
@onready var visual_root: Node3D = $VisualRoot

var is_open: bool = false
var loot_kind: String = "empty"
var _loot_node: Node3D = null
var _left_door_pivot: Node3D
var _right_door_pivot: Node3D
var _creak_audio: AudioStreamPlayer3D


func _ready() -> void:
	add_to_group("loot_cabinets")
	_build_cabinet_geometry()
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
		return "[E] Dolabı Aç"
	if has_uncollected_loot():
		if loot_kind == "battery":
			return "[E] Gaz Şişesini Al"
		if bool(_loot_node.get("is_spell")):
			return "[E] Büyüyü İncele"
		return "[E] Duayı İncele"
	return ""


func interact(player_node: Node = null) -> void:
	if not is_open:
		open_cabinet(player_node)
		return
	if has_uncollected_loot():
		if loot_kind == "scroll" and _loot_node.has_method("interact"):
			_loot_node.call("interact", player_node)
		elif _loot_node.has_method("collect_now"):
			_loot_node.call("collect_now", player_node)
		var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
		if p_node and p_node.has_method("refresh_interact_prompt"):
			p_node.call("refresh_interact_prompt")


func open_cabinet(player_node: Node = null) -> void:
	if is_open:
		return
	is_open = true

	if _creak_audio and _creak_audio.stream:
		_creak_audio.pitch_scale = randf_range(0.92, 1.06)
		_creak_audio.play()

	var tw := create_tween()
	tw.set_parallel(true)
	if _left_door_pivot:
		tw.tween_property(_left_door_pivot, "rotation_degrees:y", -96.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _right_door_pivot:
		tw.tween_property(_right_door_pivot, "rotation_degrees:y", 96.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var trigger_bug: bool = false
	if has_uncollected_loot():
		_loot_node.position = global_position + global_transform.basis.z * 0.16
		if _loot_node.has_method("reveal_from_chest"):
			_loot_node.call("reveal_from_chest")
		if player_node and player_node.has_signal("banner_requested"):
			if loot_kind == "battery":
				player_node.emit_signal("banner_requested", "Dolabın rafında Gaz Şişesi var!", 2400.0)
			elif bool(_loot_node.get("is_spell")):
				player_node.emit_signal("banner_requested", "Dolabın içinden Kadim Büyü çıktı!", 2600.0)
			else:
				player_node.emit_signal("banner_requested", "Dolabın içinden Kutsal Dua çıktı!", 2600.0)
		trigger_bug = (randf() < 0.14)
	else:
		trigger_bug = (randf() < 0.32)
		if not trigger_bug and player_node and player_node.has_signal("banner_requested"):
			player_node.emit_signal("banner_requested", "Dolabın rafları boş...", 2000.0)

	if trigger_bug:
		_spawn_leaping_bug(player_node)
		bug_jumped.emit(global_position)

	var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if p_node and p_node.has_method("refresh_interact_prompt"):
		p_node.call("refresh_interact_prompt")


class CabinetBugActor extends Node3D:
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
			sm.radius = 0.090 - float(si) * 0.011
			sm.height = 0.132
			seg.mesh = sm
			seg.material_override = mat_chitin
			seg.scale = Vector3(1.16, 0.72, 1.05)
			seg.position = Vector3(0.0, 0.0, float(si) * 0.094 - 0.16)
			add_child(seg)

			if si < 4:
				var stripe := MeshInstance3D.new()
				var stm := BoxMesh.new()
				stm.size = Vector3(0.054, 0.023, 0.044)
				stripe.mesh = stm
				stripe.material_override = mat_crimson
				stripe.position = Vector3(0.0, 0.054 - float(si) * 0.005, float(si) * 0.094 - 0.16)
				add_child(stripe)

				for side: float in [-1.0, 1.0]:
					var leg_pivot := Node3D.new()
					leg_pivot.position = Vector3(side * 0.080, -0.005, float(si) * 0.094 - 0.15)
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
					tibia.position = Vector3(side * 0.192, -0.035, 0.0)
					tibia.rotation_degrees = Vector3(12.0, 0.0, side * 14.0)
					leg_pivot.add_child(tibia)

		for ex: float in [-0.036, 0.036]:
			var eye := MeshInstance3D.new()
			var em := SphereMesh.new()
			em.radius = 0.022
			em.height = 0.042
			eye.mesh = em
			eye.material_override = mat_eye
			eye.position = Vector3(ex, 0.036, -0.22)
			add_child(eye)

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
	var bug_root := CabinetBugActor.new()
	var forward_dir: Vector3 = global_transform.basis.z.normalized()
	var start_pos: Vector3 = global_position + forward_dir * 0.16 + Vector3(0.0, 1.38, 0.0)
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

	var target_pos: Vector3 = start_pos + (forward_dir * 1.35) + Vector3(0.0, 0.25, 0.0)
	if player_node is Node3D:
		var cam := (player_node as Node3D).get_node_or_null("Head/CameraRig/Camera3D") as Camera3D
		if cam != null:
			target_pos = cam.global_position + (-cam.global_transform.basis.z * 0.24)
		else:
			target_pos = (player_node as Node3D).global_position + Vector3(0.0, 1.56, 0.0)

	var rim_pos: Vector3 = start_pos + (forward_dir * 0.22) + Vector3(0.0, 0.06, 0.0)
	if rim_pos.distance_to(start_pos) > 0.02:
		bug_root.look_at(rim_pos + Vector3(0.0, 0.04, 0.0), Vector3.UP)

	var tw := bug_root.create_tween()
	tw.tween_property(bug_root, "position", rim_pos, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func():
		if is_instance_valid(bug_root) and target_pos.distance_to(bug_root.global_position) > 0.05:
			bug_root.look_at(target_pos, Vector3.UP)
	)
	tw.tween_property(bug_root, "position", target_pos, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(bug_root, "scale", Vector3(1.58, 1.58, 1.58), 0.18)
	tw.tween_callback(func():
		if is_instance_valid(bug_root):
			bug_root.queue_free()
	)


func _on_interact_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_loot_cabinet"):
		body.call("register_nearby_loot_cabinet", self)


func _on_interact_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_loot_cabinet"):
		body.call("unregister_nearby_loot_cabinet", self)


func _create_cabinet_wood_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 617
	n.frequency = 0.05
	n.fractal_octaves = 4
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var grain: float = sin(float(x) * 0.52 + n.get_noise_2d(float(x) * 1.5, float(y) * 0.15) * 7.5) * 0.5 + 0.5
			h[y * sz + x] = 0.25 + grain * 0.55
			var v: float = 0.072 + grain * 0.075
			alb.set_pixel(x, y, Color(v * 1.18, v * 0.68, v * 0.36))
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


func _add_cab_box(parent_node: Node3D, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent_node.add_child(mi)


func _build_cabinet_geometry() -> void:
	var wood := _create_cabinet_wood_textures()
	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_texture = wood["albedo"] as Texture2D
	mat_wood.normal_enabled = true
	mat_wood.normal_texture = wood["normal"] as Texture2D
	mat_wood.normal_scale = 0.9
	mat_wood.roughness = 0.74
	mat_wood.uv1_triplanar = true
	mat_wood.uv1_scale = Vector3(0.9, 0.9, 0.9)

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_texture = wood["albedo"] as Texture2D
	mat_trim.albedo_color = Color(0.55, 0.42, 0.34)
	mat_trim.roughness = 0.80
	mat_trim.uv1_triplanar = true

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.76, 0.58, 0.24)
	mat_brass.metallic = 0.85
	mat_brass.roughness = 0.28

	# Open-front cabinet box with interior shelves at y = 0.62 and y = 1.44
	_add_cab_box(visual_root, Vector3(1.24, 2.04, 0.06), Vector3(0.0, 1.04, -0.24), mat_wood)   # back
	_add_cab_box(visual_root, Vector3(0.07, 2.04, 0.52), Vector3(-0.585, 1.04, 0.0), mat_wood) # left
	_add_cab_box(visual_root, Vector3(0.07, 2.04, 0.52), Vector3(0.585, 1.04, 0.0), mat_wood)  # right
	_add_cab_box(visual_root, Vector3(1.32, 0.11, 0.58), Vector3(0.0, 2.11, 0.0), mat_trim)    # crown
	_add_cab_box(visual_root, Vector3(1.26, 0.08, 0.54), Vector3(0.0, 0.05, 0.0), mat_trim)    # base
	_add_cab_box(visual_root, Vector3(1.10, 0.04, 0.44), Vector3(0.0, 0.62, -0.02), mat_trim)  # middle shelf
	_add_cab_box(visual_root, Vector3(1.10, 0.04, 0.44), Vector3(0.0, 1.44, -0.02), mat_trim)  # upper shelf

	# Double hinged wooden doors
	_left_door_pivot = Node3D.new()
	_left_door_pivot.position = Vector3(-0.56, 0.0, 0.26)
	visual_root.add_child(_left_door_pivot)

	_right_door_pivot = Node3D.new()
	_right_door_pivot.position = Vector3(0.56, 0.0, 0.26)
	visual_root.add_child(_right_door_pivot)

	for side: int in [-1, 1]:
		var pivot: Node3D = _left_door_pivot if side == -1 else _right_door_pivot
		var dir: float = -float(side)

		_add_cab_box(pivot, Vector3(0.54, 1.94, 0.045), Vector3(dir * 0.275, 1.06, 0.0), mat_wood)
		_add_cab_box(pivot, Vector3(0.42, 0.72, 0.022), Vector3(dir * 0.275, 1.48, 0.025), mat_trim)
		_add_cab_box(pivot, Vector3(0.42, 0.72, 0.022), Vector3(dir * 0.275, 0.62, 0.025), mat_trim)

		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.030
		km.height = 0.060
		knob.mesh = km
		knob.material_override = mat_brass
		knob.position = Vector3(dir * 0.48, 1.06, 0.045)
		pivot.add_child(knob)


func _build_creak_sound() -> void:
	_creak_audio = AudioStreamPlayer3D.new()
	_creak_audio.max_distance = 14.0
	_creak_audio.unit_size = 3.2
	add_child(_creak_audio)

	var sr: int = 22050
	var dur: float = 0.36
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var creak_env: float = exp(-t * 3.8) * sin(PI * minf(t / dur, 1.0))
		var freq: float = lerpf(210.0, 320.0, sin(t * 9.0) * 0.5 + 0.5)
		var creak: float = sin(TAU * freq * t) * 0.35 + sin(TAU * freq * 2.04 * t) * 0.20
		var latch: float = sin(TAU * 130.0 * t) * exp(-t * 42.0) * 0.45
		var val: float = clampf(creak * creak_env * 0.9 + latch, -1.0, 1.0)
		data.encode_s16(i * 2, int(val * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	_creak_audio.stream = wav
