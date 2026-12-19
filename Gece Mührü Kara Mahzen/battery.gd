extends Area3D

signal collected

@export var custom_base_y: float = -1.0

@onready var visual_pivot: Node3D = $VisualPivot
@onready var glow_light: OmniLight3D = $OmniLight3D

var _time: float = 0.0
var _base_y: float = 0.0
var _is_collected: bool = false
var _in_chest: bool = false


func _ready() -> void:
	_base_y = custom_base_y if custom_base_y >= 0.0 else visual_pivot.position.y
	visual_pivot.position.y = _base_y
	_time = randf() * TAU
	_build_gas_canister_geometry()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	if _in_chest:
		_apply_hidden_chest_state()


func prepare_for_chest() -> void:
	_in_chest = true
	if is_node_ready():
		_apply_hidden_chest_state()


func _apply_hidden_chest_state() -> void:
	visible = false
	set_deferred("monitoring", false)
	set_process(false)
	_base_y = 0.34
	if visual_pivot:
		visual_pivot.position.y = 0.34
	if glow_light:
		glow_light.light_energy = 0.0


func reveal_from_chest() -> void:
	if _is_collected:
		return
	_in_chest = false
	visible = true
	set_process(true)
	_base_y = 0.74
	if visual_pivot:
		visual_pivot.position.y = 0.30
		var tw := create_tween()
		tw.tween_property(visual_pivot, "position:y", 0.74, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if glow_light:
		glow_light.light_energy = 0.92
	var delay_tw := create_tween()
	delay_tw.tween_interval(0.32)
	delay_tw.tween_callback(func():
		if not _is_collected and is_inside_tree():
			monitoring = true
			for b in get_overlapping_bodies():
				if b.is_in_group("player") and b.has_method("register_nearby_pickup"):
					b.call("register_nearby_pickup", self)
	)


func get_interact_prompt() -> String:
	if _is_collected or _in_chest:
		return ""
	return "[E] Gaz Şişesini Al"


func interact(player_node: Node = null) -> void:
	collect_now(player_node)


func collect_now(body: Node) -> void:
	if _is_collected or _in_chest:
		return
	var target: Node3D = null
	if body is Node3D and body.is_in_group("player"):
		target = body as Node3D
	else:
		var p := get_tree().get_first_node_in_group("player")
		if p is Node3D:
			target = p as Node3D
	if target != null:
		_collect_for_player(target)


func _process(delta: float) -> void:
	if _is_collected or _in_chest:
		return
	_time += delta
	visual_pivot.rotate_y(delta * 1.45)
	visual_pivot.position.y = _base_y + sin(_time * 2.4) * 0.09
	glow_light.light_energy = 0.92 + sin(_time * 4.2) * 0.22


func _on_body_entered(body: Node3D) -> void:
	if _is_collected or _in_chest:
		return
	if body.is_in_group("player") and body.has_method("register_nearby_pickup"):
		body.call("register_nearby_pickup", self)


func _on_body_exited(body: Node3D) -> void:
	if body.is_in_group("player") and body.has_method("unregister_nearby_pickup"):
		body.call("unregister_nearby_pickup", self)


func _collect_for_player(body: Node3D) -> void:
	if _is_collected:
		return
	if bool(body.get("is_hidden")) or bool(body.get("controls_locked")):
		return
	_is_collected = true
	if body.has_method("unregister_nearby_pickup"):
		body.call("unregister_nearby_pickup", self)
	collected.emit()
	set_deferred("monitoring", false)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_pivot, "scale", Vector3.ZERO, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(glow_light, "light_energy", 0.0, 0.18)
	tween.chain().tween_callback(queue_free)


func _build_gas_canister_geometry() -> void:
	# Vintage Kerosene / Gas Canister (Gaz Şişesi / Bidonu) replacing battery
	var mat_can := StandardMaterial3D.new()
	mat_can.albedo_color = Color(0.58, 0.14, 0.08)
	mat_can.roughness = 0.36
	mat_can.metallic = 0.48

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.76, 0.56, 0.22)
	mat_brass.metallic = 0.85
	mat_brass.roughness = 0.28

	var mat_fuel_glow := StandardMaterial3D.new()
	mat_fuel_glow.albedo_color = Color(1.0, 0.72, 0.26)
	mat_fuel_glow.roughness = 0.14
	mat_fuel_glow.emission_enabled = true
	mat_fuel_glow.emission = Color(1.0, 0.58, 0.14)
	mat_fuel_glow.emission_energy_multiplier = 1.65

	var root_can := Node3D.new()
	root_can.rotation_degrees = Vector3(8.0, 0.0, 10.0)
	visual_pivot.add_child(root_can)

	# Main fuel canister flask body
	var body := MeshInstance3D.new()
	var b_box := BoxMesh.new()
	b_box.size = Vector3(0.24, 0.32, 0.16)
	body.mesh = b_box
	body.material_override = mat_can
	root_can.add_child(body)

	# Tapered brass shoulder cone
	var shoulder := MeshInstance3D.new()
	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.045
	sh_cyl.bottom_radius = 0.115
	sh_cyl.height = 0.08
	shoulder.mesh = sh_cyl
	shoulder.material_override = mat_brass
	shoulder.position = Vector3(0.0, 0.19, 0.0)
	root_can.add_child(shoulder)

	# Brass screw cap & pouring spout
	var cap := MeshInstance3D.new()
	var c_cyl := CylinderMesh.new()
	c_cyl.top_radius = 0.036
	c_cyl.bottom_radius = 0.038
	c_cyl.height = 0.045
	cap.mesh = c_cyl
	cap.material_override = mat_brass
	cap.position = Vector3(0.0, 0.245, 0.0)
	root_can.add_child(cap)

	var spout := MeshInstance3D.new()
	var sp_cyl := CylinderMesh.new()
	sp_cyl.top_radius = 0.014
	sp_cyl.bottom_radius = 0.022
	sp_cyl.height = 0.095
	spout.mesh = sp_cyl
	spout.material_override = mat_brass
	spout.position = Vector3(-0.075, 0.225, 0.0)
	spout.rotation_degrees.z = 36.0
	root_can.add_child(spout)

	# Side carry handle
	var handle := MeshInstance3D.new()
	var h_tor := TorusMesh.new()
	h_tor.inner_radius = 0.042
	h_tor.outer_radius = 0.058
	handle.mesh = h_tor
	handle.material_override = mat_brass
	handle.position = Vector3(0.125, 0.05, 0.0)
	root_can.add_child(handle)

	# Glowing amber kerosene level sight-glass strips on front/back
	for z_s in [-0.083, 0.083]:
		var gauge := MeshInstance3D.new()
		var g_box := BoxMesh.new()
		g_box.size = Vector3(0.06, 0.18, 0.012)
		gauge.mesh = g_box
		gauge.material_override = mat_fuel_glow
		gauge.position = Vector3(0.0, -0.01, float(z_s))
		root_can.add_child(gauge)
