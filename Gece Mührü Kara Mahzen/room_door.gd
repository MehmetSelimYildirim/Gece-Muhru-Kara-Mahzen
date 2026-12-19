extends Node3D

signal unlocked_and_opened(world_pos: Vector3)

@export var is_locked: bool = false
@export var triggers_unlock_jumpscare: bool = false

@onready var interact_area: Area3D = $InteractArea
@onready var monster_area: Area3D = $MonsterArea
@onready var visual_root: Node3D = $VisualRoot

var is_open: bool = false
var _is_animating: bool = false
var _hinge_pivot: Node3D
var _handle_pivot: Node3D
var _lock_pivot: Node3D
var _leaf_collider: CollisionShape3D
var _open_audio: AudioStreamPlayer3D
var _close_audio: AudioStreamPlayer3D
var _key_audio: AudioStreamPlayer3D
var _open_tween: Tween
var _handle_tween: Tween


func _ready() -> void:
	add_to_group("room_doors")
	_build_doorway_geometry()
	_build_door_sounds()
	if interact_area:
		interact_area.body_entered.connect(_on_interact_body_entered)
		interact_area.body_exited.connect(_on_interact_body_exited)
	if monster_area:
		monster_area.body_entered.connect(_on_monster_body_entered)


func _is_monster_chasing() -> bool:
	for m in get_tree().get_nodes_in_group("monster"):
		if is_instance_valid(m) and m.has_method("is_chasing") and bool(m.call("is_chasing")):
			return true
	return false


func get_interact_prompt() -> String:
	if _is_animating:
		return ""
	if is_locked:
		var pn: Node = get_tree().get_first_node_in_group("player")
		if pn != null and bool(pn.get("has_room_key")):
			return "[E] Anahtarla Kapıyı Aç"
		return "[E] Kilitli Kapıyı Aç (Anahtar Gerekli)"
	return "[E] Kapıyı Kapat" if is_open else "[E] Kapıyı Aç"


func _compute_door_duration(open_state: bool) -> float:
	if _is_monster_chasing():
		return 0.24 if open_state else 0.20
	if open_state:
		return 0.78
	return 0.46


func interact(player_node: Node = null) -> void:
	if _is_animating:
		return
	var p_node: Node = player_node if player_node != null else get_tree().get_first_node_in_group("player")
	if is_locked:
		var has_key: bool = p_node != null and bool(p_node.get("has_room_key"))
		if not has_key:
			_is_animating = true
			if _key_audio and _key_audio.stream:
				_key_audio.pitch_scale = 0.78
				_key_audio.play()
			if p_node and p_node.has_signal("banner_requested"):
				p_node.emit_signal("banner_requested", "Kapı kilitli! Labirentin bir yerindeki çekmeceden anahtarı bul.", 2800.0)
			if _handle_tween and _handle_tween.is_running():
				_handle_tween.kill()
			_handle_tween = create_tween()
			if _handle_pivot:
				_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 14.0, 0.06)
				_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", -4.0, 0.06)
				_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.08)
			if _lock_pivot:
				_handle_tween.parallel().tween_property(_lock_pivot, "rotation_degrees:z", 9.0, 0.07)
				_handle_tween.tween_property(_lock_pivot, "rotation_degrees:z", -7.0, 0.07)
				_handle_tween.tween_property(_lock_pivot, "rotation_degrees:z", 0.0, 0.08)
			_handle_tween.tween_callback(func():
				_is_animating = false
				if p_node and p_node.has_method("refresh_interact_prompt"):
					p_node.call("refresh_interact_prompt")
			)
			return
		_unlock_and_open_door(p_node)
		return

	var next_open: bool = not is_open
	var anim_dur: float = _compute_door_duration(next_open)
	if p_node != null and p_node.has_method("start_door_interaction"):
		var door_center_pos: Vector3 = _hinge_pivot.to_global(Vector3(0.61, 1.32, 0.0)) if _hinge_pivot else (global_position + Vector3(0.0, 1.32, 0.0))
		p_node.call("start_door_interaction", self, next_open, anim_dur, door_center_pos)
	set_door_open(next_open, false)


func _unlock_and_open_door(player_node: Node) -> void:
	_is_animating = true
	var total_dur: float = 0.92
	if player_node != null and player_node.has_method("start_door_interaction"):
		var door_center_pos: Vector3 = _hinge_pivot.to_global(Vector3(0.61, 1.32, 0.0)) if _hinge_pivot else (global_position + Vector3(0.0, 1.32, 0.0))
		player_node.call("start_door_interaction", self, true, total_dur, door_center_pos)
	if _key_audio and _key_audio.stream:
		_key_audio.pitch_scale = 1.0
		_key_audio.play()
	var tw := create_tween()
	if _lock_pivot:
		tw.tween_property(_lock_pivot, "rotation_degrees:z", 24.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_lock_pivot, "position:y", -0.28, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func():
			if _lock_pivot:
				_lock_pivot.visible = false
		)
	else:
		tw.tween_interval(0.36)
	tw.tween_callback(func():
		is_locked = false
		is_open = true
		if _leaf_collider:
			_leaf_collider.set_deferred("disabled", true)
		if _handle_pivot:
			var ht := create_tween()
			ht.tween_property(_handle_pivot, "rotation_degrees:z", 34.0, 0.10)
			ht.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.14)
		if _open_audio and _open_audio.stream:
			_open_audio.volume_db = 6.0
			_open_audio.pitch_scale = 1.08
			_open_audio.play()
	)
	if _hinge_pivot:
		tw.tween_property(_hinge_pivot, "rotation_degrees:y", 92.0, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		tw.tween_interval(0.48)
	tw.tween_callback(func():
		_is_animating = false
		if _leaf_collider:
			_leaf_collider.set_deferred("disabled", false)
		if _open_audio and _open_audio.playing:
			_open_audio.stop()
		if triggers_unlock_jumpscare:
			triggers_unlock_jumpscare = false
			unlocked_and_opened.emit(global_position)
		var pn: Node = get_tree().get_first_node_in_group("player")
		if pn and pn.has_method("refresh_interact_prompt"):
			pn.call("refresh_interact_prompt")
	)


func open_by_monster() -> void:
	if is_locked:
		return
	if not is_open:
		set_door_open(true, true)


func set_door_open(open_state: bool, by_monster: bool = false) -> void:
	if is_locked or is_open == open_state or _is_animating:
		return
	is_open = open_state
	_is_animating = true

	if _leaf_collider:
		_leaf_collider.set_deferred("disabled", true)

	if _open_tween and _open_tween.is_running():
		_open_tween.kill()
	if _handle_tween and _handle_tween.is_running():
		_handle_tween.kill()

	var fast_chase: bool = (not by_monster) and _is_monster_chasing()

	if _hinge_pivot:
		_open_tween = create_tween()
		if is_open:
			if by_monster:
				if _open_audio and _open_audio.stream:
					_open_audio.volume_db = 6.0
					_open_audio.pitch_scale = 1.25
					_open_audio.play()
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 92.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			elif fast_chase:
				if _handle_pivot:
					_handle_tween = create_tween()
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 34.0, 0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
				if _open_audio and _open_audio.stream:
					_open_audio.volume_db = 6.0
					_open_audio.pitch_scale = 1.26
					_open_audio.play()
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 92.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			else:
				if _handle_pivot:
					_handle_tween = create_tween()
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 34.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
					_handle_tween.tween_interval(0.08)
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
				_open_tween.tween_interval(0.10)
				_open_tween.tween_callback(func():
					if _open_audio and _open_audio.stream:
						_open_audio.volume_db = 6.0
						_open_audio.pitch_scale = randf_range(1.06, 1.15)
						_open_audio.play()
				)
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 7.0, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 92.0, 0.54).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		else:
			if fast_chase:
				if _handle_pivot:
					_handle_tween = create_tween()
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 24.0, 0.05)
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.06)
				if _close_audio and _close_audio.stream:
					_close_audio.pitch_scale = 1.24
					_close_audio.play()
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			else:
				if _handle_pivot:
					_handle_tween = create_tween()
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 26.0, 0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
					_handle_tween.tween_property(_handle_pivot, "rotation_degrees:z", 0.0, 0.14)
				_open_tween.tween_interval(0.10)
				_open_tween.tween_callback(func():
					if _close_audio and _close_audio.stream:
						_close_audio.pitch_scale = randf_range(1.02, 1.10)
						_close_audio.play()
				)
				_open_tween.tween_property(_hinge_pivot, "rotation_degrees:y", 0.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_open_tween.tween_callback(func():
			_is_animating = false
			if _leaf_collider:
				_leaf_collider.set_deferred("disabled", false)
			if is_open and _open_audio and _open_audio.playing:
				var fade_tw := create_tween()
				fade_tw.tween_property(_open_audio, "volume_db", -36.0, 0.20)
				fade_tw.tween_callback(func():
					if is_instance_valid(_open_audio):
						_open_audio.stop()
						_open_audio.volume_db = 6.0
				)
			var pn := get_tree().get_first_node_in_group("player")
			if pn and pn.has_method("refresh_interact_prompt"):
				pn.call("refresh_interact_prompt")
		)
	else:
		_is_animating = false

	var player_node := get_tree().get_first_node_in_group("player")
	if player_node and player_node.has_method("refresh_interact_prompt"):
		player_node.call("refresh_interact_prompt")


func _on_interact_body_entered(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("register_nearby_door"):
		body.call("register_nearby_door", self)


func _on_interact_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_door"):
		body.call("unregister_nearby_door", self)


func _on_monster_body_entered(body: Node3D) -> void:
	if not is_locked and not is_open and (body.is_in_group("monster") or body.has_method("alert_monster")):
		set_door_open(true, true)


func _create_oak_door_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 677
	n.frequency = 0.055
	n.fractal_octaves = 3
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var pw: int = sz / 5
	for y in range(sz):
		for x in range(sz):
			var seam: bool = (x % pw) < 2
			var g: float = sin(float(x) * 0.40 + n.get_noise_2d(float(x) * 1.4, float(y) * 0.16) * 6.8) * 0.5 + 0.5
			h[y * sz + x] = 0.04 if seam else (0.24 + g * 0.56)
			var lum: float = 0.045 if seam else (0.145 + g * 0.095)
			alb.set_pixel(x, y, Color(lum * 1.32, lum * 0.80, lum * 0.44))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv := Vector3((h[y * sz + xm] - h[y * sz + xp]) * 3.0, (h[ym * sz + x] - h[yp * sz + x]) * 1.6, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _create_door_stone_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 317
	n.frequency = 0.042
	n.fractal_octaves = 4
	var nm := FastNoiseLite.new()
	nm.seed = 733
	nm.frequency = 0.16
	nm.fractal_octaves = 3
	var sz: int = 256
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rgh := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rows: int = 7
	var cols: int = 4
	var ch: int = sz / rows
	var cw: int = sz / cols
	for y in range(sz):
		var ay: float = TAU * float(y) / float(sz)
		var ri: int = y / ch
		var yi: int = y % ch
		var stagger: int = (cw / 2) if (ri % 2 == 1) else 0
		for x in range(sz):
			var ax: float = TAU * float(x) / float(sz)
			var sx: int = (x + stagger) % sz
			var ci: int = sx / cw
			var xi: int = sx % cw
			var ed: int = mini(mini(xi, cw - 1 - xi), mini(yi, ch - 1 - yi))
			var mortar: bool = (yi < 3) or (xi < 3)
			var bevel: float = clampf(float(ed - 2) / 9.0, 0.0, 1.0)
			var px: float = cos(ax) * 34.0 + sin(ay) * 12.0
			var py: float = sin(ax) * 34.0 + cos(ay) * 34.0
			var nv: float = n.get_noise_2d(px, py) * 0.5 + 0.5
			var mv: float = nm.get_noise_2d(cos(ax * 2.0) * 48.0, sin(ay * 2.0) * 48.0) * 0.5 + 0.5
			var bhash: float = fposmod(sin(float(ri * 41 + ci * 83)) * 43758.5453, 1.0)
			var damp: float = clampf(1.0 - float(sz - y) / float(sz) * 0.45, 0.72, 1.0)
			var hv: float = 0.12 if mortar else (0.28 + bevel * 0.24 + nv * 0.32 + mv * 0.16)
			h[y * sz + x] = hv
			var lum: float = 0.055 if mortar else (0.095 + bhash * 0.065 + nv * 0.085 + mv * 0.035) * damp
			var moss: float = clampf((nv - 0.58) * 1.4, 0.0, 0.28)
			alb.set_pixel(x, y, Color(lum * (0.98 - moss * 0.18), lum * (0.96 + moss * 0.12), lum * (0.94 - moss * 0.20)))
			var rv: float = 0.94 if mortar else clampf(0.62 + (1.0 - nv) * 0.28, 0.34, 0.94)
			rgh.set_pixel(x, y, Color(rv, rv, rv))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv_vec := Vector3((h[y * sz + xm] - h[y * sz + xp]) * 4.4, (h[ym * sz + x] - h[yp * sz + x]) * 4.4, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv_vec.x * 0.5 + 0.5, nv_vec.y * 0.5 + 0.5, nv_vec.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	rgh.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm), "rough": ImageTexture.create_from_image(rgh)}


func _build_doorway_geometry() -> void:
	var oak_tex := _create_oak_door_textures()
	var stone_tex := _create_door_stone_textures()

	var mat_stone := StandardMaterial3D.new()
	mat_stone.albedo_texture = stone_tex["albedo"] as Texture2D
	mat_stone.normal_enabled = true
	mat_stone.normal_texture = stone_tex["normal"] as Texture2D
	mat_stone.normal_scale = 2.05
	mat_stone.roughness_texture = stone_tex["rough"] as Texture2D
	mat_stone.metallic = 0.05
	mat_stone.uv1_triplanar = true
	mat_stone.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var mat_plinth_stone := StandardMaterial3D.new()
	mat_plinth_stone.albedo_texture = stone_tex["albedo"] as Texture2D
	mat_plinth_stone.albedo_color = Color(0.76, 0.74, 0.72)
	mat_plinth_stone.normal_enabled = true
	mat_plinth_stone.normal_texture = stone_tex["normal"] as Texture2D
	mat_plinth_stone.normal_scale = 1.65
	mat_plinth_stone.roughness = 0.80
	mat_plinth_stone.uv1_triplanar = true
	mat_plinth_stone.uv1_scale = Vector3(0.60, 0.60, 0.60)

	var mat_frame := StandardMaterial3D.new()
	mat_frame.albedo_texture = oak_tex["albedo"] as Texture2D
	mat_frame.normal_enabled = true
	mat_frame.normal_texture = oak_tex["normal"] as Texture2D
	mat_frame.normal_scale = 1.25
	mat_frame.albedo_color = Color(0.70, 0.65, 0.60)
	mat_frame.roughness = 0.76
	mat_frame.uv1_triplanar = true

	var mat_door := StandardMaterial3D.new()
	mat_door.albedo_texture = oak_tex["albedo"] as Texture2D
	mat_door.normal_enabled = true
	mat_door.normal_texture = oak_tex["normal"] as Texture2D
	mat_door.normal_scale = 1.55
	mat_door.roughness = 0.68
	mat_door.uv1_triplanar = true

	var mat_panel := StandardMaterial3D.new()
	mat_panel.albedo_texture = oak_tex["albedo"] as Texture2D
	mat_panel.albedo_color = Color(0.84, 0.80, 0.75)
	mat_panel.roughness = 0.72
	mat_panel.uv1_triplanar = true

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.08, 0.08, 0.09)
	mat_iron.metallic = 0.88
	mat_iron.roughness = 0.34

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.80, 0.60, 0.22)
	mat_brass.metallic = 0.90
	mat_brass.roughness = 0.24

	# Tight solid masonry flank walls leaving a 1.32m wide x 2.48m tall doorway
	var wall_body := StaticBody3D.new()
	wall_body.name = "DoorWallBody"
	wall_body.collision_layer = 1
	wall_body.collision_mask = 0
	add_child(wall_body)

	var flank_shape := BoxShape3D.new()
	flank_shape.size = Vector3(1.36, 3.80, 0.54)
	var flank_mesh := BoxMesh.new()
	flank_mesh.size = Vector3(1.32, 3.80, 0.42)

	for sx: float in [-1.34, 1.34]:
		var fcol := CollisionShape3D.new()
		fcol.shape = flank_shape
		fcol.position = Vector3(sx, 1.90, 0.0)
		wall_body.add_child(fcol)

		var fmesh := MeshInstance3D.new()
		fmesh.mesh = flank_mesh
		fmesh.material_override = mat_stone
		fmesh.position = Vector3(sx, 1.90, 0.0)
		visual_root.add_child(fmesh)

	var hdr_shape := BoxShape3D.new()
	hdr_shape.size = Vector3(1.44, 1.34, 0.54)
	var hdr_col := CollisionShape3D.new()
	hdr_col.shape = hdr_shape
	hdr_col.position = Vector3(0.0, 3.14, 0.0)
	wall_body.add_child(hdr_col)

	var hdr_mesh := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.40, 1.32, 0.42)
	hdr_mesh.mesh = hm
	hdr_mesh.material_override = mat_stone
	hdr_mesh.position = Vector3(0.0, 3.14, 0.0)
	visual_root.add_child(hdr_mesh)

	# Carved stone base plinths, side pilasters & architrave stone trim on doorway flanks
	for sx: float in [-1.34, 1.34]:
		var s_base := MeshInstance3D.new()
		var sbm := BoxMesh.new()
		sbm.size = Vector3(1.36, 0.24, 0.48)
		s_base.mesh = sbm
		s_base.material_override = mat_plinth_stone
		s_base.position = Vector3(sx, 0.12, 0.0)
		visual_root.add_child(s_base)

		var s_crown := MeshInstance3D.new()
		var scm := BoxMesh.new()
		scm.size = Vector3(1.36, 0.18, 0.48)
		s_crown.mesh = scm
		s_crown.material_override = mat_plinth_stone
		s_crown.position = Vector3(sx, 3.71, 0.0)
		visual_root.add_child(s_crown)

		var s_pilaster := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.18, 3.55, 0.46)
		s_pilaster.mesh = spm
		s_pilaster.material_override = mat_plinth_stone
		s_pilaster.position = Vector3(sx - signf(sx) * 0.56, 1.90, 0.0)
		visual_root.add_child(s_pilaster)

	var keystone := MeshInstance3D.new()
	var ksm := BoxMesh.new()
	ksm.size = Vector3(0.24, 0.34, 0.49)
	keystone.mesh = ksm
	keystone.material_override = mat_plinth_stone
	keystone.position = Vector3(0.0, 2.70, 0.0)
	visual_root.add_child(keystone)

	# Heavy carved oak door jambs, stone keystone & timber threshold
	for jx: float in [-0.67, 0.67]:
		var jamb := MeshInstance3D.new()
		var jm := BoxMesh.new()
		jm.size = Vector3(0.12, 2.50, 0.48)
		jamb.mesh = jm
		jamb.material_override = mat_frame
		jamb.position = Vector3(jx, 1.25, 0.0)
		visual_root.add_child(jamb)

	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(1.52, 0.15, 0.50)
	lintel.mesh = lm
	lintel.material_override = mat_frame
	lintel.position = Vector3(0.0, 2.50, 0.0)
	visual_root.add_child(lintel)

	var threshold := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(1.38, 0.035, 0.46)
	threshold.mesh = tm
	threshold.material_override = mat_frame
	threshold.position = Vector3(0.0, 0.017, 0.0)
	visual_root.add_child(threshold)

	# Hinged Paneled Oak Door Leaf with iron hinge barrels, studs & brass latch
	_hinge_pivot = Node3D.new()
	_hinge_pivot.position = Vector3(-0.61, 0.0, 0.0)
	visual_root.add_child(_hinge_pivot)

	var leaf_body := StaticBody3D.new()
	leaf_body.name = "DoorLeafBody"
	leaf_body.collision_layer = 1
	leaf_body.collision_mask = 0
	_hinge_pivot.add_child(leaf_body)

	var leaf_shape := BoxShape3D.new()
	leaf_shape.size = Vector3(1.26, 2.48, 0.18)
	_leaf_collider = CollisionShape3D.new()
	_leaf_collider.shape = leaf_shape
	_leaf_collider.position = Vector3(0.61, 1.24, 0.0)
	leaf_body.add_child(_leaf_collider)

	var slab := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(1.22, 2.42, 0.085)
	slab.mesh = sb
	slab.material_override = mat_door
	slab.position = Vector3(0.61, 1.22, 0.0)
	_hinge_pivot.add_child(slab)

	# Raised oak panel reliefs (upper & lower beveled panels)
	for py: float in [0.70, 1.78]:
		var p_frame := MeshInstance3D.new()
		var pfm := BoxMesh.new()
		pfm.size = Vector3(0.86, 0.72, 0.11)
		p_frame.mesh = pfm
		p_frame.material_override = mat_panel
		p_frame.position = Vector3(0.61, py, 0.0)
		_hinge_pivot.add_child(p_frame)

	for cy: float in [0.22, 1.22, 2.24]:
		var rail := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(1.20, 0.12, 0.115)
		rail.mesh = rm
		rail.material_override = mat_frame
		rail.position = Vector3(0.61, cy, 0.0)
		_hinge_pivot.add_child(rail)

	# Iron hinge barrels + riveted straps
	for hy: float in [0.46, 1.22, 1.98]:
		var barrel := MeshInstance3D.new()
		var brm := CylinderMesh.new()
		brm.top_radius = 0.022
		brm.bottom_radius = 0.022
		brm.height = 0.14
		barrel.mesh = brm
		barrel.material_override = mat_iron
		barrel.position = Vector3(0.01, hy, 0.04)
		_hinge_pivot.add_child(barrel)

		var strap := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.68, 0.075, 0.125)
		strap.mesh = sm
		strap.material_override = mat_iron
		strap.position = Vector3(0.35, hy, 0.0)
		_hinge_pivot.add_child(strap)

	# Escutcheon plate, keyhole & dual brass lever handles
	var plate := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.08, 0.26, 0.12)
	plate.mesh = pm
	plate.material_override = mat_iron
	plate.position = Vector3(1.07, 1.08, 0.0)
	_hinge_pivot.add_child(plate)

	_handle_pivot = Node3D.new()
	_handle_pivot.position = Vector3(1.07, 1.11, 0.0)
	_hinge_pivot.add_child(_handle_pivot)

	for sz_face: float in [-1.0, 1.0]:
		var stem := MeshInstance3D.new()
		var stm := CylinderMesh.new()
		stm.top_radius = 0.015
		stm.bottom_radius = 0.015
		stm.height = 0.06
		stem.mesh = stm
		stem.material_override = mat_brass
		stem.rotation_degrees.x = 90.0
		stem.position = Vector3(0.0, 0.0, sz_face * 0.072)
		_handle_pivot.add_child(stem)

		var lever := MeshInstance3D.new()
		var lvm := BoxMesh.new()
		lvm.size = Vector3(0.13, 0.026, 0.026)
		lever.mesh = lvm
		lever.material_override = mat_brass
		lever.position = Vector3(-0.06, 0.0, sz_face * 0.10)
		_handle_pivot.add_child(lever)

	# Heavy brass padlock + iron chain bar when locked
	_lock_pivot = Node3D.new()
	_lock_pivot.visible = is_locked
	_hinge_pivot.add_child(_lock_pivot)

	var lock_bar := MeshInstance3D.new()
	var lbm := BoxMesh.new()
	lbm.size = Vector3(0.32, 0.048, 0.145)
	lock_bar.mesh = lbm
	lock_bar.material_override = mat_iron
	lock_bar.position = Vector3(1.14, 0.94, 0.0)
	_lock_pivot.add_child(lock_bar)

	for sz_l: float in [-1.0, 1.0]:
		var shackle := MeshInstance3D.new()
		var shm := TorusMesh.new()
		shm.inner_radius = 0.022
		shm.outer_radius = 0.032
		shackle.mesh = shm
		shackle.material_override = mat_iron
		shackle.rotation_degrees.x = 90.0
		shackle.position = Vector3(1.07, 0.95, sz_l * 0.088)
		_lock_pivot.add_child(shackle)

		var padlock_body := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.085, 0.105, 0.036)
		padlock_body.mesh = pbm
		padlock_body.material_override = mat_brass
		padlock_body.position = Vector3(1.07, 0.87, sz_l * 0.092)
		_lock_pivot.add_child(padlock_body)


func _build_door_sounds() -> void:
	_open_audio = AudioStreamPlayer3D.new()
	_open_audio.position = Vector3(0.0, 1.2, 0.0)
	_open_audio.volume_db = 6.0
	_open_audio.max_db = 8.0
	_open_audio.unit_size = 7.5
	_open_audio.max_distance = 26.0
	add_child(_open_audio)

	_close_audio = AudioStreamPlayer3D.new()
	_close_audio.position = Vector3(0.0, 1.2, 0.0)
	_close_audio.volume_db = 7.5
	_close_audio.max_db = 9.0
	_close_audio.unit_size = 8.5
	_close_audio.max_distance = 28.0
	add_child(_close_audio)

	_key_audio = AudioStreamPlayer3D.new()
	_key_audio.position = Vector3(0.0, 1.1, 0.0)
	_key_audio.volume_db = 6.0
	_key_audio.max_db = 8.0
	_key_audio.unit_size = 6.5
	_key_audio.max_distance = 20.0
	add_child(_key_audio)
	var k_sr: int = 22050
	var k_dur: float = 0.42
	var k_n: int = int(k_sr * k_dur)
	var k_data := PackedByteArray()
	k_data.resize(k_n * 2)
	for i in range(k_n):
		var t: float = float(i) / float(k_sr)
		var c1: float = (sin(TAU * 1340.0 * t) * 0.45 + sin(TAU * 2180.0 * t) * 0.35) * exp(-t * 48.0)
		var t2: float = maxf(0.0, t - 0.14)
		var c2: float = (sin(TAU * 980.0 * t2) * 0.55 + sin(TAU * 1650.0 * t2) * 0.40) * exp(-t2 * 38.0) if t >= 0.14 else 0.0
		var t3: float = maxf(0.0, t - 0.27)
		var c3: float = sin(TAU * 520.0 * t3) * exp(-t3 * 26.0) * 0.55 if t >= 0.27 else 0.0
		var mix_k: float = clampf((c1 + c2 + c3) * 0.72, -1.0, 1.0)
		k_data.encode_s16(i * 2, int(mix_k * 32767.0))
	var k_wav := AudioStreamWAV.new()
	k_wav.format = AudioStreamWAV.FORMAT_16_BITS
	k_wav.mix_rate = k_sr
	k_wav.data = k_data
	_key_audio.stream = k_wav

	var real_open: AudioStream = GameConfig.load_audio_stream("res://door_open.mp3")
	if real_open != null:
		_open_audio.stream = real_open
	else:
		var sr: int = 22050
		var o_dur: float = 0.54
		var o_n: int = int(sr * o_dur)
		var o_data := PackedByteArray()
		o_data.resize(o_n * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 881
		var lp := 0.0
		for i in range(o_n):
			var t: float = float(i) / float(sr)
			lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.24)
			var latch: float = (sin(TAU * 480.0 * t) * 0.55 + sin(TAU * 920.0 * t) * 0.35 + lp * 0.4) * exp(-t * 52.0) * 0.72
			var ct: float = maxf(0.0, t - 0.05)
			var c_env: float = minf(ct / 0.04, 1.0) * exp(-ct * 4.5) if t >= 0.05 else 0.0
			var slip: float = 0.5 + 0.5 * sin(TAU * 19.0 * ct)
			var freq: float = lerpf(178.0, 114.0, clampf(ct / 0.44, 0.0, 1.0)) + sin(ct * 31.0) * 20.0
			var creak: float = (sin(TAU * freq * ct) * 0.55 + sin(TAU * freq * 1.49 * ct) * 0.35 + sin(TAU * freq * 2.15 * ct) * 0.22) * slip * c_env
			var mix: float = clampf((latch + creak) * 0.84, -1.0, 1.0)
			o_data.encode_s16(i * 2, int(mix * 32767.0))
		var o_wav := AudioStreamWAV.new()
		o_wav.format = AudioStreamWAV.FORMAT_16_BITS
		o_wav.mix_rate = sr
		o_wav.data = o_data
		_open_audio.stream = o_wav

	var real_close: AudioStream = GameConfig.load_audio_stream("res://door_close.mp3")
	if real_close != null:
		_close_audio.stream = real_close
	else:
		var sr_c: int = 22050
		var c_dur: float = 0.42
		var c_n: int = int(sr_c * c_dur)
		var c_data := PackedByteArray()
		c_data.resize(c_n * 2)
		var rng_c := RandomNumberGenerator.new()
		rng_c.seed = 882
		var lp_c := 0.0
		for i in range(c_n):
			var t: float = float(i) / float(sr_c)
			lp_c = lerpf(lp_c, rng_c.randf_range(-1.0, 1.0), 0.20)
			var pre_creak: float = (sin(TAU * 145.0 * t) * 0.45 + sin(TAU * 212.0 * t) * 0.25) * minf(t / 0.03, 1.0) * exp(-t * 7.5) * 0.55
			var st: float = maxf(0.0, t - 0.20)
			var slam: float = (sin(TAU * lerpf(98.0, 38.0, clampf(st / 0.08, 0.0, 1.0)) * st) * 0.85 + lp_c * 0.55) * exp(-st * 22.0) if t >= 0.20 else 0.0
			var click_lock: float = sin(TAU * 760.0 * st) * exp(-st * 65.0) * 0.45 if t >= 0.22 else 0.0
			var mix: float = clampf((pre_creak + slam + click_lock) * 0.86, -1.0, 1.0)
			c_data.encode_s16(i * 2, int(mix * 32767.0))
		var c_wav := AudioStreamWAV.new()
		c_wav.format = AudioStreamWAV.FORMAT_16_BITS
		c_wav.mix_rate = sr_c
		c_wav.data = c_data
		_close_audio.stream = c_wav
