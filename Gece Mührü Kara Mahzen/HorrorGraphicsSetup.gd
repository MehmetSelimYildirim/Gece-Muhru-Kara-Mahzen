@tool
extends Node3D
class_name HorrorGraphicsSetup

## Godot 4.7.2 (Forward+ renderer) için otomatik karanlık korku atmosferi ve grafik kurulumu.
## Ana sahneye (veya bir Node3D'ye) bağlandığında ortam, hacimsel sis, gölge/GI, kenar yumuşatma
## ve Godot 4.7 AreaLight3D örnek alan ışığını otomatik yapılandırır.

@export var apply_on_ready: bool = true
@export var apply_project_settings: bool = true
@export var spawn_sample_area_light: bool = true
@export var boost_scene_volumetric_fog: bool = true
@export var preserve_existing_environment: bool = true

@export_group("Tonemap & Atmosphere")
@export_range(0.3, 1.6, 0.02) var exposure: float = 0.82
@export_range(0.0, 0.3, 0.01) var ambient_energy: float = 0.06
@export var ambient_color: Color = Color(0.035, 0.045, 0.065)

@export_group("Volumetric Fog")
@export_range(0.005, 0.25, 0.005) var volumetric_fog_density: float = 0.065
@export var volumetric_fog_albedo: Color = Color(0.11, 0.14, 0.20)
@export var volumetric_fog_emission: Color = Color(0.012, 0.018, 0.030)
@export_range(-0.9, 0.9, 0.05) var volumetric_fog_anisotropy: float = 0.70

@export_group("Sample AreaLight3D")
@export var area_light_position: Vector3 = Vector3(0.0, 2.55, -2.5)
@export var area_light_rotation_deg: Vector3 = Vector3(-42.0, 0.0, 0.0)
@export var area_light_color: Color = Color(0.48, 0.64, 0.90)
@export_range(0.1, 10.0, 0.1) var area_light_energy: float = 2.4
@export var area_light_size: Vector2 = Vector2(1.4, 2.2)
@export_range(2.0, 30.0, 0.5) var area_light_range: float = 12.0


func _ready() -> void:
	if apply_on_ready:
		setup_horror_graphics()


func setup_horror_graphics() -> void:
	var target_root: Node = get_parent() if get_parent() != null else self
	var world_env: WorldEnvironment = _find_or_create_world_environment(target_root)
	var env: Environment = _configure_environment(world_env)
	world_env.environment = env

	_configure_quality_and_aa()

	if boost_scene_volumetric_fog:
		_boost_lights_for_god_rays(target_root)

	if spawn_sample_area_light:
		_ensure_sample_area_light(target_root)


func _find_or_create_world_environment(root: Node) -> WorldEnvironment:
	var found: WorldEnvironment = _find_world_environment_recursive(root)
	if found != null:
		return found
	var created: WorldEnvironment = WorldEnvironment.new()
	created.name = "HorrorWorldEnvironment"
	root.add_child(created)
	return created


func _find_world_environment_recursive(node: Node) -> WorldEnvironment:
	if node is WorldEnvironment:
		return node as WorldEnvironment
	for child in node.get_children():
		var hit: WorldEnvironment = _find_world_environment_recursive(child)
		if hit != null:
			return hit
	return null


func _configure_environment(world_env: WorldEnvironment) -> Environment:
	var env: Environment
	if preserve_existing_environment and world_env.environment != null:
		env = world_env.environment
	else:
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.015, 0.018, 0.026)

	# 1. WorldEnvironment: AgX (Godot 4.3+/4.7) veya Filmic tonemap, düşük pozlama ve düşük ortam ışığı
	if ClassDB.class_has_integer_constant(&"Environment", &"TONE_MAPPER_AGX"):
		var agx_mode: int = ClassDB.class_get_integer_constant(&"Environment", &"TONE_MAPPER_AGX")
		env.tonemap_mode = agx_mode as Environment.ToneMapper
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	env.tonemap_exposure = exposure
	env.tonemap_white = 1.1

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	# 2. Hacimsel Sis (Volumetric Fog) ve ışık huzmeleri (God Rays)
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = volumetric_fog_density
	env.volumetric_fog_albedo = volumetric_fog_albedo
	env.volumetric_fog_emission = volumetric_fog_emission
	env.volumetric_fog_emission_energy = 0.35
	env.volumetric_fog_anisotropy = volumetric_fog_anisotropy
	env.volumetric_fog_length = 28.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.65
	env.volumetric_fog_ambient_inject = 0.05
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.90

	# 3. Gölgeler ve Derinlik: SSAO, SSIL, SDFGI ve hafif Glow (Bloom)
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	env.ssao_detail = 0.65
	env.ssao_horizon = 0.08
	env.ssao_sharpness = 0.96

	env.ssil_enabled = true
	env.ssil_radius = 4.5
	env.ssil_intensity = 0.85
	env.ssil_sharpness = 0.85
	env.ssil_normal_rejection = 1.0

	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = false
	env.sdfgi_cascades = 4
	env.sdfgi_min_cell_size = 0.25
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_energy = 0.85
	env.sdfgi_normal_bias = 1.1
	env.sdfgi_probe_bias = 1.1

	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.48
	env.glow_strength = 0.85
	env.glow_bloom = 0.16
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_scale = 1.5

	return env


func _configure_quality_and_aa() -> void:
	# 4. ProjectSettings ve çalışma zamanı üzerinden TAA + MSAA 2x + Soft Shadow Filter High
	if apply_project_settings:
		ProjectSettings.set_setting("rendering/anti_aliasing/quality/use_taa", true)
		ProjectSettings.set_setting("rendering/anti_aliasing/quality/msaa_3d", Viewport.MSAA_2X)
		ProjectSettings.set_setting("rendering/lights_and_shadows/positional_shadow/soft_shadow_filter_quality", RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		ProjectSettings.set_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality", RenderingServer.SHADOW_QUALITY_SOFT_HIGH)

	if not Engine.is_editor_hint():
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.use_taa = true
			vp.msaa_3d = Viewport.MSAA_2X
		RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
		RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)


func _boost_lights_for_god_rays(node: Node) -> void:
	if node is Light3D:
		var l: Light3D = node as Light3D
		if l.light_volumetric_fog_energy < 1.35:
			l.light_volumetric_fog_energy = 1.6
	for child in node.get_children():
		_boost_lights_for_god_rays(child)


func _ensure_sample_area_light(root: Node) -> void:
	var existing: Node = root.get_node_or_null("WindowCorridorAreaLight")
	if existing != null:
		return

	# 5. Gerçekçi Alan Işığı: Godot 4.7 AreaLight3D düğümü (eski sürümlerde güvenli SpotLight3D yedeği)
	var area_node: Node3D
	if ClassDB.class_exists(&"AreaLight3D"):
		var inst: Variant = ClassDB.instantiate(&"AreaLight3D")
		area_node = inst as Node3D
	else:
		var fallback: SpotLight3D = SpotLight3D.new()
		fallback.spot_range = area_light_range
		fallback.spot_angle = 58.0
		fallback.spot_attenuation = 1.35
		area_node = fallback

	if area_node == null:
		return

	area_node.name = "WindowCorridorAreaLight"
	area_node.position = area_light_position
	area_node.rotation_degrees = area_light_rotation_deg

	if area_node is Light3D:
		var light_base: Light3D = area_node as Light3D
		light_base.light_color = area_light_color
		light_base.light_energy = area_light_energy
		light_base.light_indirect_energy = 1.25
		light_base.light_volumetric_fog_energy = 2.8
		light_base.shadow_enabled = true
		light_base.shadow_blur = 1.4

	_set_first_matching_property(area_node, [&"size", &"area_size", &"area/size"], area_light_size)
	_set_first_matching_property(area_node, [&"range", &"light_range", &"area_range"], area_light_range)
	_set_first_matching_property(area_node, [&"attenuation", &"area_attenuation"], 1.2)

	root.add_child(area_node)


func _set_first_matching_property(target: Object, candidates: Array[StringName], value: Variant) -> void:
	var prop_list: Array[Dictionary] = target.get_property_list()
	var prop_names: Dictionary = {}
	for prop in prop_list:
		var pname: String = str(prop.get("name", ""))
		prop_names[pname] = true
	for candidate in candidates:
		var cname: String = String(candidate)
		if prop_names.has(cname):
			target.set(cname, value)
			return
