@tool
extends Node3D
class_name SahneKurucu

## Karanlık gerçekçi Türk korku oyunu için tek tıkla @tool sahne kurucu.
## Yeni 3D model çizmez; sahnedeki mevcut .glb modellerini, odaları ve ışıkları koruyarak
## atmosferi, WorldEnvironment ayarlarını, kirli/mat materyalleri ve tüm hikaye düğümlerini kurar.

@export var kurulumu_calistir: bool = false:
	set(value):
		kurulumu_calistir = false
		if value and is_inside_tree():
			_kurulumu_calistir()

@export var sahne_acilisinda_otomatik_kur: bool = true
@export var oyun_akis_scriptini_bagla: bool = true

@export_group("Atmosfer Ayarları")
@export_range(0.01, 0.15, 0.005) var ortam_isigi_gucu: float = 0.07
@export var ortam_isigi_rengi: Color = Color(0.03, 0.036, 0.048)
@export_range(0.005, 0.12, 0.005) var volumetric_fog_yogunlugu: float = 0.028
@export_range(0.85, 0.95, 0.01) var min_matlik: float = 0.85
@export_range(0.85, 0.95, 0.01) var max_matlik: float = 0.95


func _ready() -> void:
	if sahne_acilisinda_otomatik_kur:
		call_deferred("_kurulumu_calistir")


func _kurulumu_calistir() -> void:
	var root: Node = _hedef_kok_bul()
	if root == null:
		return

	_world_environment_kur(root)
	_tum_materyalleri_kirlet_ve_matlastir(root)
	_isiklari_ve_golgeleri_kur(root)
	_hikaye_dugumlerini_kur(root)

	if oyun_akis_scriptini_bagla:
		_oyun_akisi_dugumunu_kur(root)


func _hedef_kok_bul() -> Node:
	if Engine.is_editor_hint() and get_tree() != null and get_tree().edited_scene_root != null:
		return get_tree().edited_scene_root
	if get_tree() != null and get_tree().current_scene != null:
		return get_tree().current_scene
	return get_parent() if get_parent() != null else self


func _sahiplik_ver(node: Node, root: Node) -> void:
	if Engine.is_editor_hint() and root != null and node != root:
		node.owner = root


func _dugum_bul_recursive(node: Node, hedef_ad: String) -> Node:
	if node.name == hedef_ad:
		return node
	for child in node.get_children():
		var hit: Node = _dugum_bul_recursive(child, hedef_ad)
		if hit != null:
			return hit
	return null


func _tip_bul_recursive(node: Node, tip_adi: StringName) -> Node:
	if node.is_class(tip_adi):
		return node
	for child in node.get_children():
		var hit: Node = _tip_bul_recursive(child, tip_adi)
		if hit != null:
			return hit
	return null


func _world_environment_kur(root: Node) -> void:
	var we: WorldEnvironment = _tip_bul_recursive(root, &"WorldEnvironment") as WorldEnvironment
	if we == null:
		we = WorldEnvironment.new()
		we.name = "WorldEnvironment"
		root.add_child(we)
		_sahiplik_ver(we, root)

	var env: Environment = we.environment
	if env == null:
		env = Environment.new()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.012, 0.014, 0.020)

	# 1. Tonemap = ACES
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.90
	env.tonemap_white = 1.15

	# Ortam ışığı kısık
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ortam_isigi_rengi
	env.ambient_light_energy = ortam_isigi_gucu
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	# SSAO aktif
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.95
	env.ssao_power = 1.45
	env.ssao_detail = 0.65

	# Hafif Volumetric Fog
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = volumetric_fog_yogunlugu
	env.volumetric_fog_albedo = Color(0.14, 0.16, 0.21)
	env.volumetric_fog_emission = Color(0.01, 0.012, 0.018)
	env.volumetric_fog_emission_energy = 0.25
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 28.0
	env.volumetric_fog_ambient_inject = 0.05

	# Hafif Glow
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_strength = 0.80
	env.glow_bloom = 0.14
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.10

	we.environment = env


func _tum_materyalleri_kirlet_ve_matlastir(root: Node) -> void:
	var meshs: Array[MeshInstance3D] = []
	_topla_mesh_instance(root, meshs)

	for mi in meshs:
		if mi.mesh == null:
			continue
		var surf_sayisi: int = mi.mesh.get_surface_count()
		for surf_idx in range(surf_sayisi):
			var aktif_mat: Material = mi.get_active_material(surf_idx)
			var r_val: float = _deterministik_matlik(mi.name, surf_idx)
			if aktif_mat == null:
				var yeni_mat := StandardMaterial3D.new()
				yeni_mat.albedo_color = Color(0.32, 0.30, 0.28)
				yeni_mat.roughness = r_val
				yeni_mat.metallic = 0.0
				mi.set_surface_override_material(surf_idx, yeni_mat)
			elif aktif_mat is BaseMaterial3D:
				var kopya: BaseMaterial3D = aktif_mat.duplicate() as BaseMaterial3D
				kopya.roughness = r_val
				kopya.metallic = 0.0
				# Varsa normal map açık kalsın
				if kopya.normal_texture != null:
					kopya.normal_enabled = true
				# Aşırı parlak/temiz beyaz yüzeyleri hafif eskitip kirlet
				var c: Color = kopya.albedo_color
				kopya.albedo_color = Color(
					clampf(c.r * 0.84, 0.0, 1.0),
					clampf(c.g * 0.82, 0.0, 1.0),
					clampf(c.b * 0.79, 0.0, 1.0),
					c.a
				)
				mi.set_surface_override_material(surf_idx, kopya)


func _deterministik_matlik(ad: String, surf_idx: int) -> float:
	var h: int = absi(ad.hash() + surf_idx * 31) % 101
	var t: float = float(h) / 100.0
	return lerpf(min_matlik, max_matlik, t)


func _topla_mesh_instance(node: Node, liste: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		liste.append(node as MeshInstance3D)
	for child in node.get_children():
		_topla_mesh_instance(child, liste)


func _isiklari_ve_golgeleri_kur(root: Node) -> void:
	var isiklar: Array[Light3D] = []
	_topla_isiklar(root, isiklar)

	for l in isiklar:
		if l is DirectionalLight3D:
			l.shadow_enabled = true
			if l.light_energy > 0.35:
				l.light_energy = 0.22
		elif l is OmniLight3D or l is SpotLight3D:
			l.shadow_enabled = true
			l.light_volumetric_fog_energy = maxf(l.light_volumetric_fog_energy, 1.35)
			if not l.is_in_group("titreyen_isik"):
				l.add_to_group("titreyen_isik", true)
			if not l.has_meta("base_energy"):
				l.set_meta("base_energy", l.light_energy)


func _topla_isiklar(node: Node, liste: Array[Light3D]) -> void:
	if node is Light3D:
		liste.append(node as Light3D)
	for child in node.get_children():
		_topla_isiklar(child, liste)


func _hikaye_dugumlerini_kur(root: Node) -> void:
	# 1. Player (CharacterBody3D + Camera3D)
	var player: CharacterBody3D = _dugum_bul_recursive(root, "Player") as CharacterBody3D
	if player == null:
		player = CharacterBody3D.new()
		player.name = "Player"
		player.position = Vector3(0.0, 0.2, 12.0)
		root.add_child(player)
		_sahiplik_ver(player, root)

	if _tip_bul_recursive(player, &"CollisionShape3D") == null:
		var p_col := CollisionShape3D.new()
		p_col.name = "CollisionShape3D"
		var cap := CapsuleShape3D.new()
		cap.radius = 0.34
		cap.height = 1.75
		p_col.shape = cap
		p_col.position = Vector3(0.0, 0.88, 0.0)
		player.add_child(p_col)
		_sahiplik_ver(p_col, root)

	if _tip_bul_recursive(player, &"Camera3D") == null:
		var cam := Camera3D.new()
		cam.name = "Camera3D"
		cam.position = Vector3(0.0, 1.62, 0.0)
		cam.current = true
		player.add_child(cam)
		_sahiplik_ver(cam, root)

	# 2. Alanlar ve Sahne Düğümleri (Mevcutsa korur, eksikse oluşturur; yeni 3D model çizmez)
	_area_sagla(root, "NamazArea", Vector3(0.0, 1.0, 0.0), Vector3(3.2, 2.4, 3.2))
	_node3d_sagla(root, "Cemaat", Vector3(0.0, 0.0, -1.5), true)

	var varlik: Node3D = _node3d_sagla(root, "KorkuVarligi", Vector3(0.0, 0.0, 2.0), false)
	varlik.visible = false

	_area_sagla(root, "EvKapisiArea", Vector3(-8.0, 1.0, 0.0), Vector3(2.4, 2.5, 2.4))
	_node3d_sagla(root, "EvKapisiMesh", Vector3(-8.0, 0.0, 0.0), true)

	_area_sagla(root, "AnahtarArea", Vector3(1.5, 1.0, -1.0), Vector3(2.0, 2.2, 2.0))
	_node3d_sagla(root, "AnahtarMesh", Vector3(1.5, 0.25, -1.0), true)

	_area_sagla(root, "YatakArea", Vector3(-11.0, 1.0, -2.0), Vector3(2.6, 2.4, 2.6))
	_marker_sagla(root, "LabirentDogusNoktasi", Vector3(25.0, 0.3, -25.0))
	_marker_sagla(root, "CamiCikisNoktasi", Vector3(0.0, 0.2, 6.5))

	# 3. Ses oynatıcıları
	if _dugum_bul_recursive(root, "SfxPlayer") == null:
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SfxPlayer"
		root.add_child(sfx)
		_sahiplik_ver(sfx, root)

	if _dugum_bul_recursive(root, "FisiltiPlayer3D") == null:
		var fis := AudioStreamPlayer3D.new()
		fis.name = "FisiltiPlayer3D"
		fis.unit_size = 3.5
		fis.max_distance = 18.0
		root.add_child(fis)
		_sahiplik_ver(fis, root)

	# 4. UI Katmanı: KararmaRect + AltyaziLabel + EtkilesimLabel
	var ui_layer: CanvasLayer = _dugum_bul_recursive(root, "HikayeUI") as CanvasLayer
	if ui_layer == null:
		ui_layer = CanvasLayer.new()
		ui_layer.name = "HikayeUI"
		ui_layer.layer = 10
		root.add_child(ui_layer)
		_sahiplik_ver(ui_layer, root)

	var kararma: ColorRect = _dugum_bul_recursive(root, "KararmaRect") as ColorRect
	if kararma == null:
		kararma = ColorRect.new()
		kararma.name = "KararmaRect"
		kararma.set_anchors_preset(Control.PRESET_FULL_RECT)
		kararma.color = Color(0.0, 0.0, 0.0, 0.0)
		kararma.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_layer.add_child(kararma)
		_sahiplik_ver(kararma, root)

	var altyazi: Label = _dugum_bul_recursive(root, "AltyaziLabel") as Label
	if altyazi == null:
		altyazi = Label.new()
		altyazi.name = "AltyaziLabel"
		altyazi.anchor_left = 0.14
		altyazi.anchor_right = 0.86
		altyazi.anchor_top = 0.80
		altyazi.anchor_bottom = 0.94
		altyazi.offset_left = 0.0
		altyazi.offset_right = 0.0
		altyazi.offset_top = 0.0
		altyazi.offset_bottom = 0.0
		altyazi.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		altyazi.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		altyazi.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		altyazi.mouse_filter = Control.MOUSE_FILTER_IGNORE
		altyazi.add_theme_font_size_override("font_size", 22)
		altyazi.add_theme_color_override("font_color", Color(0.95, 0.92, 0.86, 1.0))
		altyazi.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.92))
		altyazi.add_theme_constant_override("outline_size", 5)
		altyazi.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.80))
		altyazi.add_theme_constant_override("shadow_offset_x", 2)
		altyazi.add_theme_constant_override("shadow_offset_y", 2)
		altyazi.modulate.a = 0.0
		ui_layer.add_child(altyazi)
		_sahiplik_ver(altyazi, root)

	var etkilesim: Label = _dugum_bul_recursive(root, "EtkilesimLabel") as Label
	if etkilesim == null:
		etkilesim = Label.new()
		etkilesim.name = "EtkilesimLabel"
		etkilesim.set_anchors_preset(Control.PRESET_CENTER)
		etkilesim.offset_left = -180.0
		etkilesim.offset_right = 180.0
		etkilesim.offset_top = 56.0
		etkilesim.offset_bottom = 92.0
		etkilesim.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		etkilesim.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		etkilesim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		etkilesim.add_theme_font_size_override("font_size", 18)
		etkilesim.add_theme_color_override("font_color", Color(0.98, 0.88, 0.65))
		etkilesim.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.95))
		etkilesim.add_theme_constant_override("outline_size", 4)
		etkilesim.visible = false
		ui_layer.add_child(etkilesim)
		_sahiplik_ver(etkilesim, root)


func _area_sagla(root: Node, ad: String, varsayilan_konum: Vector3, kutu_boyut: Vector3) -> Area3D:
	var area: Area3D = _dugum_bul_recursive(root, ad) as Area3D
	if area == null:
		area = Area3D.new()
		area.name = ad
		area.position = varsayilan_konum
		root.add_child(area)
		_sahiplik_ver(area, root)
	area.monitoring = true
	area.monitorable = true
	if _tip_bul_recursive(area, &"CollisionShape3D") == null:
		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var box := BoxShape3D.new()
		box.size = kutu_boyut
		col.shape = box
		area.add_child(col)
		_sahiplik_ver(col, root)
	return area


func _node3d_sagla(root: Node, ad: String, varsayilan_konum: Vector3, varsayilan_gorunur: bool) -> Node3D:
	var dugum: Node3D = _dugum_bul_recursive(root, ad) as Node3D
	if dugum == null:
		dugum = Node3D.new()
		dugum.name = ad
		dugum.position = varsayilan_konum
		dugum.visible = varsayilan_gorunur
		root.add_child(dugum)
		_sahiplik_ver(dugum, root)
	return dugum


func _marker_sagla(root: Node, ad: String, varsayilan_konum: Vector3) -> Marker3D:
	var mevcut: Node3D = _dugum_bul_recursive(root, ad) as Node3D
	if mevcut != null and mevcut is Marker3D:
		return mevcut as Marker3D
	if mevcut != null:
		return null
	var m := Marker3D.new()
	m.name = ad
	m.position = varsayilan_konum
	root.add_child(m)
	_sahiplik_ver(m, root)
	return m


func _oyun_akisi_dugumunu_kur(root: Node) -> void:
	if _dugum_bul_recursive(root, "OyunAkisi") != null:
		return
	var akis_script: Script = load("res://OyunAkisi.gd") as Script
	if akis_script == null:
		return
	var akis := Node.new()
	akis.name = "OyunAkisi"
	akis.set_script(akis_script)
	root.add_child(akis)
	_sahiplik_ver(akis, root)
