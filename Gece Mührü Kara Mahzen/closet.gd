extends StaticBody3D

@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var interaction_area: Area3D = $InteractionArea
@onready var hide_point: Node3D = $HidePoint
@onready var exit_point: Node3D = $ExitPoint
@onready var visual_root: Node3D = $VisualRoot
@onready var creak_audio: AudioStreamPlayer3D = $CreakAudio

var _left_door_pivot: Node3D
var _right_door_pivot: Node3D
var _door_tween: Tween
var _exit_audio: AudioStreamPlayer3D


func _ready() -> void:
	_build_closet_geometry()
	_build_creak_sound()
	interaction_area.body_entered.connect(_on_interaction_body_entered)
	interaction_area.body_exited.connect(_on_interaction_body_exited)


func get_hide_transform() -> Transform3D:
	return hide_point.global_transform


func get_exit_position() -> Vector3:
	return exit_point.global_position


func set_occupied(occupied: bool, skip_door_anim: bool = false) -> void:
	body_collision.set_deferred("disabled", occupied)
	if skip_door_anim:
		return

	var target_angle := 8.0 if occupied else 0.0
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween()
	_door_tween.set_parallel(true)
	if _left_door_pivot:
		_door_tween.tween_property(_left_door_pivot, "rotation_degrees:y", -target_angle, 0.25)
	if _right_door_pivot:
		_door_tween.tween_property(_right_door_pivot, "rotation_degrees:y", target_angle, 0.25)


func play_enter_doors() -> void:
	body_collision.set_deferred("disabled", true)
	if creak_audio and creak_audio.stream:
		creak_audio.pitch_scale = randf_range(0.98, 1.02)
		creak_audio.play()
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween()
	if _left_door_pivot and _right_door_pivot:
		_door_tween.set_parallel(true)
		_door_tween.tween_property(_left_door_pivot, "rotation_degrees:y", -78.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_door_tween.tween_property(_right_door_pivot, "rotation_degrees:y", 78.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_door_tween.chain().tween_interval(0.64)
		_door_tween.chain().set_parallel(true)
		_door_tween.tween_property(_left_door_pivot, "rotation_degrees:y", -8.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_door_tween.tween_property(_right_door_pivot, "rotation_degrees:y", 8.0, 0.46).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func play_exit_doors() -> void:
	if creak_audio and creak_audio.stream:
		creak_audio.pitch_scale = randf_range(0.98, 1.02)
		creak_audio.play()
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	_door_tween = create_tween()
	if _left_door_pivot and _right_door_pivot:
		_door_tween.set_parallel(true)
		_door_tween.tween_property(_left_door_pivot, "rotation_degrees:y", -78.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_door_tween.tween_property(_right_door_pivot, "rotation_degrees:y", 78.0, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_door_tween.chain().tween_interval(0.50)
		_door_tween.chain().set_parallel(true)
		_door_tween.tween_property(_left_door_pivot, "rotation_degrees:y", 0.0, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		_door_tween.tween_property(_right_door_pivot, "rotation_degrees:y", 0.0, 0.44).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


func _on_interaction_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_closet"):
		body.register_nearby_closet(self)


func _on_interaction_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_closet"):
		body.unregister_nearby_closet(self)


func _create_wood_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 21
	n.frequency = 0.045
	n.fractal_octaves = 4
	var sz: int = 256
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var plank_w: int = sz / 4
	for y in range(sz):
		for x in range(sz):
			var p_idx: int = x / plank_w
			var x_in: int = x % plank_w
			var seam: bool = (x_in < 2)
			var grain: float = sin(float(x) * 0.45 + n.get_noise_2d(float(x) * 1.6, float(y) * 0.14) * 8.0) * 0.5 + 0.5
			var knot: float = n.get_noise_2d(float(x + p_idx * 37) * 0.12, float(y) * 0.08) * 0.5 + 0.5
			var p_shade: float = 0.88 + fposmod(sin(float(p_idx * 73)) * 43758.5, 1.0) * 0.24
			h[y * sz + x] = 0.05 if seam else (grain * 0.7 + knot * 0.3)
			var v: float = 0.04 if seam else ((0.10 + grain * 0.11 + knot * 0.04) * p_shade)
			alb.set_pixel(x, y, Color(v * 1.15, v * 0.68, v * 0.36))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv: Vector3 = Vector3((h[y * sz + xm] - h[y * sz + xp]) * 3.0, (h[ym * sz + x] - h[yp * sz + x]) * 1.5, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _build_closet_geometry() -> void:
	var wood_tex := _create_wood_textures()

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_texture = wood_tex["albedo"]
	mat_wood.normal_enabled = true
	mat_wood.normal_texture = wood_tex["normal"]
	mat_wood.normal_scale = 0.9
	mat_wood.roughness = 0.78
	mat_wood.uv1_triplanar = true
	mat_wood.uv1_scale = Vector3(0.7, 0.7, 0.7)

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.11, 0.06, 0.03)
	mat_trim.normal_enabled = true
	mat_trim.normal_texture = wood_tex["normal"]
	mat_trim.roughness = 0.84

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.78, 0.62, 0.26)
	mat_brass.metallic = 0.85
	mat_brass.roughness = 0.28

	# Back, Left, Right, Top, Bottom panels
	var panels := [
		{"size": Vector3(1.35, 2.35, 0.08), "pos": Vector3(0.0, 1.175, -0.41), "mat": mat_wood},
		{"size": Vector3(0.08, 2.35, 0.90), "pos": Vector3(-0.635, 1.175, 0.0), "mat": mat_wood},
		{"size": Vector3(0.08, 2.35, 0.90), "pos": Vector3(0.635, 1.175, 0.0), "mat": mat_wood},
		{"size": Vector3(1.42, 0.10, 0.96), "pos": Vector3(0.0, 2.35, 0.0), "mat": mat_trim},
		{"size": Vector3(1.38, 0.08, 0.92), "pos": Vector3(0.0, 0.04, 0.0), "mat": mat_trim},
	]
	for p in panels:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = p["size"] as Vector3
		m.mesh = box
		m.material_override = p["mat"] as Material
		m.position = p["pos"] as Vector3
		visual_root.add_child(m)

	# Left & Right Slatted Doors (leaving a narrow center slit to peek through when hidden)
	_left_door_pivot = Node3D.new()
	_left_door_pivot.position = Vector3(-0.59, 0.0, 0.42)
	visual_root.add_child(_left_door_pivot)

	_right_door_pivot = Node3D.new()
	_right_door_pivot.position = Vector3(0.59, 0.0, 0.42)
	visual_root.add_child(_right_door_pivot)

	for side: int in [-1, 1]:
		var pivot: Node3D = _left_door_pivot if side == -1 else _right_door_pivot
		var dir: float = -float(side) # inward toward center

		# Lower solid half of door
		var lower := MeshInstance3D.new()
		var lower_box := BoxMesh.new()
		lower_box.size = Vector3(0.54, 1.24, 0.05)
		lower.mesh = lower_box
		lower.material_override = mat_wood
		lower.position = Vector3(dir * 0.27, 0.64, 0.0)
		pivot.add_child(lower)

		# Top solid header
		var upper := MeshInstance3D.new()
		var upper_box := BoxMesh.new()
		upper_box.size = Vector3(0.54, 0.36, 0.05)
		upper.mesh = upper_box
		upper.material_override = mat_wood
		upper.position = Vector3(dir * 0.27, 2.13, 0.0)
		pivot.add_child(upper)

		# Outer vertical stile
		var stile := MeshInstance3D.new()
		var stile_box := BoxMesh.new()
		stile_box.size = Vector3(0.09, 0.72, 0.055)
		stile.mesh = stile_box
		stile.material_override = mat_trim
		stile.position = Vector3(dir * 0.045, 1.60, 0.0)
		pivot.add_child(stile)

		# Inner thin vertical stile (frames the center seam)
		var inner_stile := MeshInstance3D.new()
		var i_box := BoxMesh.new()
		i_box.size = Vector3(0.06, 0.72, 0.055)
		inner_stile.mesh = i_box
		inner_stile.material_override = mat_trim
		inner_stile.position = Vector3(dir * 0.51, 1.60, 0.0)
		pivot.add_child(inner_stile)

		# Crossed 3D ızgara (grate) bars at eye level (y = 1.26 .. 1.95)
		for slat_y in [1.36, 1.50, 1.64, 1.78, 1.90]:
			var slat := MeshInstance3D.new()
			var s_box := BoxMesh.new()
			s_box.size = Vector3(0.41, 0.020, 0.022)
			slat.mesh = s_box
			slat.material_override = mat_trim
			slat.position = Vector3(dir * 0.28, slat_y, 0.0)
			pivot.add_child(slat)

		for bar_x in [0.16, 0.27, 0.38]:
			var vbar := MeshInstance3D.new()
			var vb_box := BoxMesh.new()
			vb_box.size = Vector3(0.020, 0.70, 0.022)
			vbar.mesh = vb_box
			vbar.material_override = mat_trim
			vbar.position = Vector3(dir * bar_x, 1.60, 0.0)
			pivot.add_child(vbar)

		# Brass doorknob
		var knob := MeshInstance3D.new()
		var knob_mesh := SphereMesh.new()
		knob_mesh.radius = 0.042
		knob_mesh.height = 0.084
		knob.mesh = knob_mesh
		knob.material_override = mat_brass
		knob.position = Vector3(dir * 0.48, 1.15, 0.05)
		pivot.add_child(knob)


func _build_creak_sound() -> void:
	var sample_rate: int = 22050
	var duration: float = 0.44
	var num_samples: int = int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)

	for i in range(num_samples):
		var t: float = float(i) / float(sample_rate)
		var env: float = minf(t / 0.025, 1.0) * exp(-t * 6.2)
		var freq: float = lerpf(175.0, 122.0, t / duration) + sin(t * 28.0) * 26.0
		var wave: float = sin(TAU * freq * t) * 0.52 + sin(TAU * (freq * 1.49) * t) * 0.30
		var sample_val: int = int(clampf(wave * env * 0.58, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample_val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data

	_exit_audio = AudioStreamPlayer3D.new()
	_exit_audio.position = Vector3(0.0, 1.2, 0.35)
	_exit_audio.volume_db = 2.0
	_exit_audio.max_db = 4.5
	_exit_audio.unit_size = 6.0
	_exit_audio.max_distance = 18.0
	_exit_audio.stream = wav
	add_child(_exit_audio)

	var real_closet := GameConfig.load_audio_stream("res://closet_enter.mp3")
	if real_closet != null:
		creak_audio.stream = real_closet
		creak_audio.volume_db = 5.5
		creak_audio.max_db = 7.5
		creak_audio.unit_size = 7.0
		creak_audio.max_distance = 20.0
	else:
		creak_audio.stream = wav
