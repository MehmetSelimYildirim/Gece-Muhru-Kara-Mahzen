extends Node3D

signal escaped

@onready var door_blocker: CollisionShape3D = $DoorBlocker/CollisionShape3D
@onready var exit_trigger: Area3D = $ExitTrigger
@onready var interact_area: Area3D = $InteractArea
@onready var visual_root: Node3D = $VisualRoot
@onready var gate_light: OmniLight3D = $GateLight

var seal_broken: bool = false
var is_opened: bool = false
var _left_hinge: Node3D
var _right_hinge: Node3D
var _lock_bar: MeshInstance3D
var _flank_lights: Array[OmniLight3D] = []
var _flicker_t: float = 0.0
var _nearby_player: Node = null
var _door_creak_audio: AudioStreamPlayer3D


func _ready() -> void:
	_build_gate_geometry()
	_build_door_sound()
	if gate_light:
		gate_light.light_energy = 0.0
	exit_trigger.body_entered.connect(_on_exit_trigger_body_entered)
	if interact_area:
		interact_area.body_entered.connect(_on_interact_body_entered)
		interact_area.body_exited.connect(_on_interact_body_exited)


func _process(delta: float) -> void:
	if _flank_lights.is_empty():
		return
	_flicker_t += delta
	for i in range(_flank_lights.size()):
		var lt: OmniLight3D = _flank_lights[i]
		if lt:
			var ph: float = float(i) * 2.1
			lt.light_energy = 0.85 + sin(_flicker_t * 6.8 + ph) * 0.08 + sin(_flicker_t * 16.4 + ph) * 0.05


func set_seal_broken(broken: bool) -> void:
	seal_broken = broken
	if _nearby_player and is_instance_valid(_nearby_player) and _nearby_player.has_method("refresh_exit_gate_prompt"):
		_nearby_player.call("refresh_exit_gate_prompt")


func try_open(player_node: Node) -> void:
	if is_opened:
		return
	if not seal_broken:
		if player_node and player_node.has_signal("banner_requested"):
			var req_txt := "büyüleri" if GameConfig.current_stage == "library" else "duaları"
			player_node.emit_signal("banner_requested", "Kapı mühürlü! Önce tüm %s topla." % req_txt, 2400.0)
		return
	var gm := get_tree().current_scene.get_node_or_null("GameManager")
	if gm and gm.has_method("handle_gate_open_attempt"):
		if not bool(gm.call("handle_gate_open_attempt", self, player_node)):
			_rattle_locked_door()
			return
	unlock_gate()
	if player_node and player_node.has_method("refresh_exit_gate_prompt"):
		player_node.call("refresh_exit_gate_prompt")


func _rattle_locked_door() -> void:
	if _door_creak_audio and _door_creak_audio.stream:
		_door_creak_audio.pitch_scale = 0.72
		_door_creak_audio.play()
	if visual_root:
		var tw := create_tween()
		tw.tween_property(visual_root, "position:x", 0.06, 0.05)
		tw.tween_property(visual_root, "position:x", -0.06, 0.05)
		tw.tween_property(visual_root, "position:x", 0.04, 0.05)
		tw.tween_property(visual_root, "position:x", 0.0, 0.05)


func unlock_gate() -> void:
	if is_opened:
		return
	seal_broken = true
	is_opened = true
	door_blocker.set_deferred("disabled", true)
	if _lock_bar:
		_lock_bar.visible = false
	if _door_creak_audio and _door_creak_audio.stream:
		_door_creak_audio.play()
	if _left_hinge and _right_hinge:
		var tween := create_tween().set_parallel(true)
		tween.tween_property(_left_hinge, "rotation_degrees:y", 94.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(_right_hinge, "rotation_degrees:y", -94.0, 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _on_interact_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_nearby_player = body
		if body.has_method("register_nearby_exit_gate"):
			body.call("register_nearby_exit_gate", self)


func _on_interact_body_exited(body: Node3D) -> void:
	if body == _nearby_player:
		_nearby_player = null
	if body.is_in_group("player") and body.has_method("unregister_nearby_exit_gate"):
		body.call("unregister_nearby_exit_gate", self)


func _on_exit_trigger_body_entered(body: Node3D) -> void:
	if is_opened and body.is_in_group("player"):
		escaped.emit()


func _build_door_sound() -> void:
	_door_creak_audio = AudioStreamPlayer3D.new()
	_door_creak_audio.position = Vector3(0.0, 1.6, 1.4)
	_door_creak_audio.volume_db = 1.0
	add_child(_door_creak_audio)

	var sr := 22050
	var dur := 0.85
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := minf(t / 0.04, 1.0) * exp(-t * 2.6)
		var f := lerpf(95.0, 62.0, t / dur) + sin(t * 22.0) * 14.0
		var thump := sin(TAU * 48.0 * t) * exp(-t * 18.0) * 0.55
		var creak := (sin(TAU * f * t) * 0.45 + sin(TAU * f * 1.49 * t) * 0.30) * env
		data.encode_s16(i * 2, int(clampf((creak + thump) * 0.65, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	_door_creak_audio.stream = wav


func _build_gate_geometry() -> void:
	var mat_frame := StandardMaterial3D.new()
	mat_frame.albedo_color = Color(0.085, 0.082, 0.086)
	mat_frame.metallic = 0.16
	mat_frame.roughness = 0.78

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.145, 0.088, 0.052)
	mat_wood.roughness = 0.82

	var mat_iron := StandardMaterial3D.new()
	mat_iron.albedo_color = Color(0.085, 0.082, 0.088)
	mat_iron.metallic = 0.84
	mat_iron.roughness = 0.38

	var mat_lamp_glow := StandardMaterial3D.new()
	mat_lamp_glow.albedo_color = Color(1.0, 0.74, 0.36)
	mat_lamp_glow.emission_enabled = true
	mat_lamp_glow.emission = Color(1.0, 0.56, 0.18)
	mat_lamp_glow.emission_energy_multiplier = 4.2

	# Natural carved stone archway pillars & heavy lintel (no artificial neon strips)
	for x_pos in [-1.85, 1.85]:
		var pillar := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.36, 3.8, 0.50)
		pillar.mesh = p_box
		pillar.material_override = mat_frame
		pillar.position = Vector3(float(x_pos), 1.9, 1.4)
		visual_root.add_child(pillar)

	var lintel := MeshInstance3D.new()
	var l_box := BoxMesh.new()
	l_box.size = Vector3(4.06, 0.46, 0.54)
	lintel.mesh = l_box
	lintel.material_override = mat_frame
	lintel.position = Vector3(0.0, 3.56, 1.4)
	visual_root.add_child(lintel)

	# Heavy double hinged oak doors with wrought-iron straps & ring handles
	_left_hinge = Node3D.new()
	_left_hinge.position = Vector3(-1.68, 0.0, 1.4)
	visual_root.add_child(_left_hinge)
	_build_door_leaf(_left_hinge, 1.0, mat_wood, mat_iron)

	_right_hinge = Node3D.new()
	_right_hinge.position = Vector3(1.68, 0.0, 1.4)
	visual_root.add_child(_right_hinge)
	_build_door_leaf(_right_hinge, -1.0, mat_wood, mat_iron)

	# Natural wrought-iron center latch bar (dark iron, non-colored)
	_lock_bar = MeshInstance3D.new()
	var lb_box := BoxMesh.new()
	lb_box.size = Vector3(0.56, 0.12, 0.22)
	_lock_bar.mesh = lb_box
	_lock_bar.material_override = mat_iron
	_lock_bar.position = Vector3(0.0, 1.48, 1.4)
	visual_root.add_child(_lock_bar)

	# 2 Wrought-iron oil lamps flanking the left and right sides of the exit door
	for lx in [-1.82, 1.82]:
		var lamp_root := Node3D.new()
		lamp_root.position = Vector3(float(lx), 2.38, 1.72)
		visual_root.add_child(lamp_root)

		var bracket := MeshInstance3D.new()
		var br_m := BoxMesh.new()
		br_m.size = Vector3(0.05, 0.05, 0.26)
		bracket.mesh = br_m
		bracket.material_override = mat_iron
		bracket.position = Vector3(0.0, 0.08, 0.08)
		lamp_root.add_child(bracket)

		var hood := MeshInstance3D.new()
		var hd_m := CylinderMesh.new()
		hd_m.top_radius = 0.03
		hd_m.bottom_radius = 0.11
		hd_m.height = 0.08
		hood.mesh = hd_m
		hood.material_override = mat_iron
		hood.position = Vector3(0.0, 0.04, 0.18)
		lamp_root.add_child(hood)

		var flame := MeshInstance3D.new()
		var fl_m := SphereMesh.new()
		fl_m.radius = 0.055
		fl_m.height = 0.105
		flame.mesh = fl_m
		flame.material_override = mat_lamp_glow
		flame.position = Vector3(0.0, -0.04, 0.18)
		lamp_root.add_child(flame)

		var base_cup := MeshInstance3D.new()
		var bc_m := CylinderMesh.new()
		bc_m.top_radius = 0.075
		bc_m.bottom_radius = 0.055
		bc_m.height = 0.06
		base_cup.mesh = bc_m
		base_cup.material_override = mat_iron
		base_cup.position = Vector3(0.0, -0.11, 0.18)
		lamp_root.add_child(base_cup)

		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, -0.04, 0.28)
		lt.light_color = Color(1.0, 0.64, 0.28)
		lt.light_energy = 0.85
		lt.omni_range = 2.2
		lt.omni_attenuation = 1.85
		lamp_root.add_child(lt)
		_flank_lights.append(lt)


func _build_door_leaf(hinge: Node3D, dir_sign: float, mat_wood: Material, mat_iron: Material) -> void:
	var leaf_w: float = 1.67
	var cx: float = dir_sign * (leaf_w * 0.5)

	var slab := MeshInstance3D.new()
	var sb := BoxMesh.new()
	sb.size = Vector3(leaf_w, 3.34, 0.16)
	slab.mesh = sb
	slab.material_override = mat_wood
	slab.position = Vector3(cx, 1.67, 0.0)
	hinge.add_child(slab)

	# Vertical plank seam grooves
	for pi in range(3):
		var groove := MeshInstance3D.new()
		var gb := BoxMesh.new()
		gb.size = Vector3(0.03, 3.30, 0.175)
		groove.mesh = gb
		groove.material_override = mat_iron
		groove.position = Vector3(dir_sign * (0.42 + float(pi) * 0.42), 1.67, 0.0)
		hinge.add_child(groove)

	# Horizontal wrought-iron hinge bands
	for hy in [0.55, 1.68, 2.78]:
		var strap := MeshInstance3D.new()
		var st_m := BoxMesh.new()
		st_m.size = Vector3(leaf_w * 0.88, 0.11, 0.185)
		strap.mesh = st_m
		strap.material_override = mat_iron
		strap.position = Vector3(dir_sign * (leaf_w * 0.46), float(hy), 0.0)
		hinge.add_child(strap)

	# Iron door ring handle facing into the maze (+Z side)
	var handle := MeshInstance3D.new()
	var hm := TorusMesh.new()
	hm.inner_radius = 0.055
	hm.outer_radius = 0.085
	handle.mesh = hm
	handle.material_override = mat_iron
	handle.position = Vector3(dir_sign * (leaf_w - 0.24), 1.38, 0.11)
	handle.rotation_degrees.x = 90.0
	hinge.add_child(handle)
