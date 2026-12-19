extends Area3D

signal collected(prayer_title: String, prayer_text: String, world_pos: Vector3)
signal inspect_requested(scroll_node: Node, prayer_title: String, prayer_text: String, is_spell: bool)

@export var prayer_title: String = "Kadim Dua"
@export var prayer_text: String = "Karanlık koridorlar nurla aydınlansın."
@export var is_spell: bool = false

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
	if is_spell:
		_build_spell_tome_geometry()
		if glow_light:
			glow_light.light_color = Color(0.76, 0.32, 1.0)
	else:
		_build_scroll_geometry()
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
	_base_y = 0.76
	if visual_pivot:
		visual_pivot.position.y = 0.30
		var tw := create_tween()
		tw.tween_property(visual_pivot, "position:y", 0.76, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if glow_light:
		glow_light.light_energy = 1.25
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
	return "[E] Büyüyü İncele" if is_spell else "[E] Duayı İncele"


func interact(player_node: Node = null) -> void:
	if _is_collected or _in_chest:
		return
	if player_node != null and (bool(player_node.get("is_hidden")) or bool(player_node.get("controls_locked"))):
		return
	inspect_requested.emit(self, prayer_title, prayer_text, is_spell)


func complete_inspect_collect(player_node: Node = null) -> void:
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
	visual_pivot.position.y = _base_y + sin(_time * 2.3) * 0.12
	glow_light.light_energy = 1.25 + sin(_time * 3.8) * 0.30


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
	collected.emit(prayer_title, prayer_text, global_position)
	set_deferred("monitoring", false)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(visual_pivot, "scale", Vector3.ZERO, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(glow_light, "light_energy", 0.0, 0.22)
	tween.chain().tween_callback(queue_free)


func _build_scroll_geometry() -> void:
	var mat_parchment := StandardMaterial3D.new()
	mat_parchment.albedo_color = Color(0.95, 0.87, 0.67)
	mat_parchment.roughness = 0.72
	mat_parchment.emission_enabled = true
	mat_parchment.emission = Color(0.92, 0.74, 0.30)
	mat_parchment.emission_energy_multiplier = 0.55

	var paper := MeshInstance3D.new()
	var paper_mesh := BoxMesh.new()
	paper_mesh.size = Vector3(0.46, 0.64, 0.03)
	paper.mesh = paper_mesh
	paper.material_override = mat_parchment
	paper.rotation_degrees = Vector3(14.0, 0.0, 0.0)
	visual_pivot.add_child(paper)

	var mat_ink := StandardMaterial3D.new()
	mat_ink.albedo_color = Color(0.28, 0.17, 0.09)
	mat_ink.roughness = 0.9

	for i in range(4):
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.28 if i < 3 else 0.18, 0.025, 0.036)
		line.mesh = line_mesh
		line.material_override = mat_ink
		line.position = Vector3(0.0, 0.16 - float(i) * 0.1, 0.0)
		paper.add_child(line)

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.36, 0.21, 0.10)
	mat_wood.roughness = 0.65

	var mat_gold := StandardMaterial3D.new()
	mat_gold.albedo_color = Color(0.94, 0.76, 0.28)
	mat_gold.metallic = 0.75
	mat_gold.roughness = 0.28
	mat_gold.emission_enabled = true
	mat_gold.emission = Color(0.95, 0.78, 0.30)
	mat_gold.emission_energy_multiplier = 0.4

	for y_offset in [-0.33, 0.33]:
		var rod := MeshInstance3D.new()
		var rod_mesh := CylinderMesh.new()
		rod_mesh.top_radius = 0.038
		rod_mesh.bottom_radius = 0.038
		rod_mesh.height = 0.58
		rod.mesh = rod_mesh
		rod.material_override = mat_wood
		rod.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		rod.position = Vector3(0.0, y_offset, 0.0)
		paper.add_child(rod)

		for x_cap in [-0.30, 0.30]:
			var cap := MeshInstance3D.new()
			var cap_mesh := SphereMesh.new()
			cap_mesh.radius = 0.045
			cap_mesh.height = 0.09
			cap.mesh = cap_mesh
			cap.material_override = mat_gold
			cap.position = Vector3(x_cap, y_offset, 0.0)
			paper.add_child(cap)

	var particles := CPUParticles3D.new()
	particles.amount = 14
	particles.lifetime = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.42
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 28.0
	particles.gravity = Vector3(0.0, 0.25, 0.0)
	particles.initial_velocity_min = 0.22
	particles.initial_velocity_max = 0.55

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.025
	mote_mesh.height = 0.05
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	mote_mesh.material = mat_gold
	particles.mesh = mote_mesh
	visual_pivot.add_child(particles)


func _build_spell_tome_geometry() -> void:
	# Ancient Arcane Spell Grimoire (Kadim Büyü Kitabı) for Stage 2 Library
	var mat_cover := StandardMaterial3D.new()
	mat_cover.albedo_color = Color(0.24, 0.05, 0.14)
	mat_cover.roughness = 0.65

	var mat_pages := StandardMaterial3D.new()
	mat_pages.albedo_color = Color(0.86, 0.80, 0.66)
	mat_pages.roughness = 0.85

	var mat_arcane := StandardMaterial3D.new()
	mat_arcane.albedo_color = Color(0.86, 0.48, 1.0)
	mat_arcane.emission_enabled = true
	mat_arcane.emission = Color(0.68, 0.24, 0.96)
	mat_arcane.emission_energy_multiplier = 2.4

	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.76, 0.58, 0.22)
	mat_brass.metallic = 0.82
	mat_brass.roughness = 0.30

	var tome_root := Node3D.new()
	tome_root.rotation_degrees = Vector3(18.0, 0.0, -10.0)
	visual_pivot.add_child(tome_root)

	var cover := MeshInstance3D.new()
	var cv_box := BoxMesh.new()
	cv_box.size = Vector3(0.42, 0.56, 0.11)
	cover.mesh = cv_box
	cover.material_override = mat_cover
	tome_root.add_child(cover)

	var pages := MeshInstance3D.new()
	var pg_box := BoxMesh.new()
	pg_box.size = Vector3(0.39, 0.52, 0.085)
	pages.mesh = pg_box
	pages.material_override = mat_pages
	pages.position = Vector3(0.015, 0.0, 0.0)
	tome_root.add_child(pages)

	var spine := MeshInstance3D.new()
	var sp_cyl := CylinderMesh.new()
	sp_cyl.top_radius = 0.062
	sp_cyl.bottom_radius = 0.062
	sp_cyl.height = 0.565
	spine.mesh = sp_cyl
	spine.material_override = mat_cover
	spine.position = Vector3(-0.205, 0.0, 0.0)
	tome_root.add_child(spine)

	# Glowing arcane ring & inner cross sigil on front & back cover
	for z_f in [-0.058, 0.058]:
		var sigil_ring := MeshInstance3D.new()
		var sr_tor := TorusMesh.new()
		sr_tor.inner_radius = 0.082
		sr_tor.outer_radius = 0.105
		sigil_ring.mesh = sr_tor
		sigil_ring.material_override = mat_arcane
		sigil_ring.rotation_degrees.x = 90.0
		sigil_ring.position = Vector3(0.01, 0.02, float(z_f))
		tome_root.add_child(sigil_ring)

		var sigil_core := MeshInstance3D.new()
		var sc_box := BoxMesh.new()
		sc_box.size = Vector3(0.085, 0.085, 0.012)
		sigil_core.mesh = sc_box
		sigil_core.material_override = mat_arcane
		sigil_core.rotation_degrees.z = 45.0
		sigil_core.position = Vector3(0.01, 0.02, float(z_f))
		tome_root.add_child(sigil_core)

	# Brass corner clasps
	for cy in [-0.26, 0.26]:
		var clasp := MeshInstance3D.new()
		var cl_box := BoxMesh.new()
		cl_box.size = Vector3(0.11, 0.04, 0.12)
		clasp.mesh = cl_box
		clasp.material_override = mat_brass
		clasp.position = Vector3(0.16, float(cy), 0.0)
		tome_root.add_child(clasp)

	var particles := CPUParticles3D.new()
	particles.amount = 16
	particles.lifetime = 1.6
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 0.44
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 32.0
	particles.gravity = Vector3(0.0, 0.28, 0.0)
	particles.initial_velocity_min = 0.22
	particles.initial_velocity_max = 0.55

	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.024
	mote_mesh.height = 0.048
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	mote_mesh.material = mat_arcane
	particles.mesh = mote_mesh
	visual_pivot.add_child(particles)
