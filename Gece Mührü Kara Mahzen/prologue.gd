extends Node3D

## Tam otomatik oynanabilir AAA foto-gerçekçi 3D orman giriş bölümü:
## Uzak Orman Evi <-> Kargalı Karanlık Orman Yolu (~135m) <-> Orman Camisi -> Jumpscare/Bayılma -> Anahtar -> Ev -> Yatak -> Labirent.
## "YENİ OYUN" akışından doğrudan açılır ve uyuyunca ana labirente (main.tscn) bağlanır.

enum HikayeAsamasi {
	KOY_YOLU,
	NAMAZ_CALIYOR,
	KORKU_BAKMA_BEKLENIYOR,
	JUMPSCARE_BAYILMA,
	EVE_DONUS_VE_ANAHTAR,
	EV_ICI_YATAK_BEKLEME,
	LABIRENTE_GECIS
}

const EV_MERKEZ := Vector3(-56.0, 0.0, 58.0)
const CAMI_MERKEZ := Vector3(22.0, 0.0, -56.0)

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _player: CharacterBody3D = $Player
@onready var _korku_varligi: CharacterBody3D = $KorkuVarligi

var _namaz_area: Area3D
var _cemaat: Node3D
var _cemaat_colliders: Array[CollisionShape3D] = []
var _ev_kapisi_area: Area3D
var _ev_kapisi_mesh: Node3D
var _ev_kapisi_col: CollisionShape3D
var _anahtar_area: Area3D
var _anahtar_mesh: Node3D
var _anahtar_light: OmniLight3D
var _yatak_area: Area3D
var _cami_cikis_noktasi: Marker3D
var _labirent_dogus_noktasi: Marker3D
var _mid_walk_area: Area3D

var _sfx_player: AudioStreamPlayer
var _fisilti_player: AudioStreamPlayer3D
var _ambient_player: AudioStreamPlayer
var _forest_wind_player: AudioStreamPlayer

var _ui_layer: CanvasLayer
var _kararma_rect: ColorRect
var _jumpscare_rect: TextureRect
var _jumpscare_flash: ColorRect
var _altyazi_panel: PanelContainer
var _altyazi_label: Label
var _etkilesim_panel: PanelContainer
var _etkilesim_label: Label
var _pause_overlay: ColorRect

var _asama: HikayeAsamasi = HikayeAsamasi.KOY_YOLU
var _oyuncu_kilitli: bool = false
var _namaz_yapildi: bool = false
var _anahtar_alindi: bool = false
var _ev_kapisi_acildi: bool = false
var _yok_anahtar_soylendi: bool = false
var _mid_walk_commented: bool = false

var _namaz_icinde: bool = false
var _anahtar_icinde: bool = false
var _ev_kapi_icinde: bool = false
var _yatak_icinde: bool = false

var _fisilti_aktif: bool = false
var _fisilti_aci: float = 0.0
var _altyazi_tween: Tween
var _flicker_time: float = 0.0
var _flicker_noise := FastNoiseLite.new()
var _flicker_lights: Array[Light3D] = []

var _tekbir_stream: AudioStream
var _fisilti_stream: AudioStream
var _selam_stream: AudioStream
var _jumpscare_stream: AudioStream
var _anahtar_stream: AudioStream
var _kapi_stream: AudioStream
var _kilitli_stream: AudioStream
var _crow_streams: Array[AudioStream] = []

var _crow_perches: Array[Dictionary] = []
var _flying_crows: Array[Dictionary] = []
var _crow_ambient_timer: float = 2.4

var _trail_points: Array[Vector2] = [
	Vector2(-52.0, 58.0),
	Vector2(-44.0, 53.0),
	Vector2(-32.0, 39.0),
	Vector2(-19.0, 22.0),
	Vector2(-7.0, 4.0),
	Vector2(4.0, -14.0),
	Vector2(14.0, -32.0),
	Vector2(22.0, -45.0),
	Vector2(22.0, -50.0)
]

var _mat_ground: StandardMaterial3D
var _mat_path: StandardMaterial3D
var _mat_stone_wall: StandardMaterial3D
var _mat_mosque_wall: StandardMaterial3D
var _mat_wood_dark: StandardMaterial3D
var _mat_wood_warm: StandardMaterial3D
var _mat_bark: StandardMaterial3D
var _mat_plaster: StandardMaterial3D
var _mat_roof: StandardMaterial3D
var _mat_carpet: StandardMaterial3D
var _mat_foliage: StandardMaterial3D
var _mat_foliage_dark: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_lantern_flame: StandardMaterial3D
var _mat_cloth_dark: StandardMaterial3D
var _mat_skin_dim: StandardMaterial3D
var _mat_bed_cloth: StandardMaterial3D
var _mat_pillow: StandardMaterial3D
var _mat_crow_feather: StandardMaterial3D
var _mat_crow_beak: StandardMaterial3D
var _mat_crow_eye: StandardMaterial3D
var _mat_puddle_water: StandardMaterial3D

var _display_font: Font
var _ui_font: Font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	GameConfig.stop_menu_music()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameConfig.master_volume, 0.001)))

	_display_font = GameConfig.load_font("res://display_font.ttf")
	_ui_font = GameConfig.load_font("res://ui_font.ttf")
	_flicker_noise.seed = 907
	_flicker_noise.frequency = 3.8

	_create_photoreal_materials()
	_setup_atmosphere()
	_build_audio_streams()
	_build_forest_world()
	_build_mosque()
	_build_player_house()
	_build_crows()
	_build_story_markers_and_nodes()
	_build_audio_players_and_ui()
	_configure_player_and_monster()

	_kararma_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_kararma_gecis(0.0, 1.45)
	await get_tree().create_timer(0.55).timeout
	if is_inside_tree():
		_altyazi_goster("Şu yatsıyı da kıldırayım da evimde rahat rahat uyuyayım... Bugün çok yoruldum.", 8.2)


func _configure_player_and_monster() -> void:
	if _player != null:
		var spawn_pos := Vector3(-46.0, 0.1, 52.0)
		var look_target := Vector3(-32.0, 0.1, 39.0)
		var fwd_dir: Vector3 = (look_target - spawn_pos).normalized()
		_player.global_position = spawn_pos
		_player.rotation = Vector3(0.0, atan2(-fwd_dir.x, -fwd_dir.z), 0.0)
		var head_node: Node3D = _player.get_node_or_null("Head") as Node3D
		if head_node != null:
			head_node.rotation = Vector3(deg_to_rad(-2.0), 0.0, 0.0)
		_player.set("battery", 100.0)

	if _korku_varligi != null:
		_korku_varligi.visible = false
		_korku_varligi.set("removed", true)
		_korku_varligi.set_physics_process(false)
		var cz: Area3D = _korku_varligi.get_node_or_null("CatchZone") as Area3D
		if cz != null:
			cz.monitoring = false
			cz.monitorable = false
		var cs: CollisionShape3D = _korku_varligi.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if cs != null:
			cs.disabled = true


func get_surface_type_at(world_pos: Vector3) -> String:
	# Cami içi halı sesi (merkez 22, -56)
	if world_pos.x >= 17.2 and world_pos.x <= 26.8 and world_pos.z >= -62.8 and world_pos.z <= -49.4:
		return "carpet"
	# Ev içi ahşap zemin sesi (merkez -56, 58)
	if world_pos.x >= -60.0 and world_pos.x <= -52.2 and world_pos.z >= 54.2 and world_pos.z <= 61.8:
		return "wood"
	return "stone"


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			if _pause_overlay != null and _asama != HikayeAsamasi.NAMAZ_CALIYOR and _asama != HikayeAsamasi.JUMPSCARE_BAYILMA and _asama != HikayeAsamasi.LABIRENTE_GECIS:
				var next_p: bool = not get_tree().paused
				get_tree().paused = next_p
				_pause_overlay.visible = next_p
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if next_p else Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()
				return
		if get_tree().paused or _oyuncu_kilitli:
			return
		if event.is_action_pressed("interact") or event.keycode == KEY_E:
			if _try_handle_interact():
				get_viewport().set_input_as_handled()


func _try_handle_interact() -> bool:
	if _namaz_icinde and not _namaz_yapildi and _asama == HikayeAsamasi.KOY_YOLU:
		_namaz_sekansini_baslat()
		return true
	if _anahtar_icinde and not _anahtar_alindi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		_anahtari_al()
		return true
	if _ev_kapi_icinde and not _ev_kapisi_acildi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		if _anahtar_alindi:
			_ev_kapisini_ac()
		else:
			_anahtar_yok_uyarisi()
		return true
	if _yatak_icinde and _asama == HikayeAsamasi.EV_ICI_YATAK_BEKLEME:
		_yatak_ve_labirent_sekansi()
		return true
	return false


func _process(delta: float) -> void:
	if get_tree().paused:
		return

	if _player != null:
		_player.set("battery", 100.0)

	_flicker_time += delta
	for i in range(_flicker_lights.size()):
		var l: Light3D = _flicker_lights[i]
		if not is_instance_valid(l):
			continue
		var base_e: float = float(l.get_meta("base_energy", 1.2))
		var n: float = _flicker_noise.get_noise_1d(_flicker_time * 7.2 + float(i) * 23.7)
		l.light_energy = maxf(0.12, base_e * (1.0 + n * 0.16))

	# Orman kargaları: uçuş + kanat çırpma + tünekte kafa hareketi + yakınlık/ortam ötüşü
	_update_crows(delta)

	if _fisilti_aktif and _fisilti_player != null and _player != null:
		_fisilti_aci += delta * TAU * 0.52
		var center: Vector3 = _player.global_position + Vector3(0.0, 1.55, 0.0)
		_fisilti_player.global_position = center + Vector3(cos(_fisilti_aci) * 2.1, sin(_fisilti_aci * 1.6) * 0.16, sin(_fisilti_aci) * 2.1)

	if _anahtar_mesh != null and _anahtar_mesh.visible:
		_anahtar_mesh.rotation.y += delta * 1.4

	_update_interact_prompt()

	if _asama == HikayeAsamasi.KORKU_BAKMA_BEKLENIYOR and not _oyuncu_kilitli:
		_check_korku_look()


func _update_crows(delta: float) -> void:
	var px: Vector3 = _player.global_position if _player != null else EV_MERKEZ

	# Tünekteki kargalar: yaklaşınca öter ve ürkütücü kafa hareketi yapar
	for cp in _crow_perches:
		var node: Node3D = cp["node"] as Node3D
		if is_instance_valid(node):
			var head_node: Node3D = cp["head"] as Node3D
			var phase: float = float(cp["phase"])
			if is_instance_valid(head_node):
				head_node.rotation.y = sin(_flicker_time * 1.7 + phase) * 0.42
				head_node.rotation.x = sin(_flicker_time * 3.1 + phase) * 0.10
		var cool: float = float(cp["cooldown"]) - delta
		cp["cooldown"] = cool
		if cool <= 0.0 and _asama != HikayeAsamasi.NAMAZ_CALIYOR and _asama != HikayeAsamasi.JUMPSCARE_BAYILMA:
			var pos: Vector3 = cp["pos"]
			var dist: float = px.distance_to(pos)
			if dist < 17.5 and dist > 2.2:
				var snd: AudioStreamPlayer3D = cp["audio"] as AudioStreamPlayer3D
				if is_instance_valid(snd) and not snd.playing and _crow_streams.size() > 0:
					snd.stream = _crow_streams[randi() % _crow_streams.size()]
					snd.pitch_scale = randf_range(0.90, 1.12)
					snd.play()
					cp["cooldown"] = randf_range(9.5, 16.0)

	# Uçan kargalar: ağaç tepeleri üzerinde süzülüş
	for fc in _flying_crows:
		var root: Node3D = fc["node"] as Node3D
		if not is_instance_valid(root):
			continue
		var ang: float = float(fc["angle"]) + delta * float(fc["speed"])
		fc["angle"] = ang
		var center: Vector3 = fc["center"]
		var rad: float = float(fc["radius"])
		var alt: float = float(fc["alt"]) + sin(ang * 2.0 + float(fc["phase"])) * 1.15
		var next_pos := Vector3(center.x + cos(ang) * rad, alt, center.z + sin(ang) * rad)
		var tangent := Vector3(-sin(ang), 0.0, cos(ang)).normalized()
		root.position = next_pos
		root.rotation.y = atan2(-tangent.x, -tangent.z)
		root.rotation.z = sin(ang * 2.0) * 0.16
		var flap: float = sin(_flicker_time * 11.5 + float(fc["phase"])) * 0.62
		var wl: Node3D = fc["wing_l"] as Node3D
		var wr: Node3D = fc["wing_r"] as Node3D
		if is_instance_valid(wl):
			wl.rotation.z = flap
		if is_instance_valid(wr):
			wr.rotation.z = -flap

	# Periyodik orman içi rastgele karga ötüşü (dış mekândayken)
	_crow_ambient_timer -= delta
	if _crow_ambient_timer <= 0.0:
		_crow_ambient_timer = randf_range(6.5, 13.0)
		var inside_building: bool = get_surface_type_at(px) != "stone"
		if not inside_building and _asama != HikayeAsamasi.NAMAZ_CALIYOR and _asama != HikayeAsamasi.JUMPSCARE_BAYILMA and _crow_perches.size() > 0:
			var best_idx: int = -1
			var best_d: float = 9999.0
			for i in range(_crow_perches.size()):
				var d: float = px.distance_to(_crow_perches[i]["pos"])
				if d > 8.0 and d < 46.0 and d < best_d:
					best_d = d
					best_idx = i
			if best_idx >= 0:
				var snd2: AudioStreamPlayer3D = _crow_perches[best_idx]["audio"] as AudioStreamPlayer3D
				if is_instance_valid(snd2) and not snd2.playing and _crow_streams.size() > 0:
					snd2.stream = _crow_streams[randi() % _crow_streams.size()]
					snd2.pitch_scale = randf_range(0.86, 1.14)
					snd2.play()


func _update_interact_prompt() -> void:
	if _etkilesim_panel == null or _etkilesim_label == null:
		return
	if _oyuncu_kilitli:
		_etkilesim_panel.visible = false
		return

	var msg: String = ""
	if _namaz_icinde and not _namaz_yapildi and _asama == HikayeAsamasi.KOY_YOLU:
		msg = "[E] Namaza Dur"
	elif _anahtar_icinde and not _anahtar_alindi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		msg = "[E] Evin Anahtarını Al"
	elif _ev_kapi_icinde and not _ev_kapisi_acildi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		msg = "[E] Kapıyı Aç" if _anahtar_alindi else "[E] Ev Kapısı (Kilitli)"
	elif _yatak_icinde and _asama == HikayeAsamasi.EV_ICI_YATAK_BEKLEME:
		msg = "[E] Yatağa Yat"

	_etkilesim_label.text = msg
	_etkilesim_panel.visible = not msg.is_empty()


func _set_player_locked(locked: bool) -> void:
	_oyuncu_kilitli = locked
	if _player != null:
		_player.set("controls_locked", locked)
		_player.velocity = Vector3.ZERO
	if _etkilesim_panel != null and locked:
		_etkilesim_panel.visible = false


func _namaz_sekansini_baslat() -> void:
	_namaz_yapildi = true
	_asama = HikayeAsamasi.NAMAZ_CALIYOR
	_set_player_locked(true)

	# Oyuncuyu mihraba (-Z) doğru döndür
	if _player != null:
		var smooth_yaw: float = _player.rotation.y + wrapf(0.0 - _player.rotation.y, -PI, PI)
		var head_n: Node3D = _player.get_node_or_null("Head") as Node3D
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_player, "rotation:y", smooth_yaw, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if head_n != null:
			tw.tween_property(head_n, "rotation:x", deg_to_rad(-6.0), 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		await tw.finished

	# 1. Tekbir sesi
	await _play_sfx_and_wait(_tekbir_stream, 2.0)
	if not is_inside_tree():
		return

	# 2. Etrafta dönen 3D fısıltı + altyazı
	_altyazi_goster("Neler oluyor... Arkamda kim var?", 6.8)
	_fisilti_aktif = true
	if _fisilti_player != null:
		_fisilti_player.stream = _fisilti_stream
		_fisilti_player.play()
	await get_tree().create_timer(3.5).timeout
	_fisilti_aktif = false
	if _fisilti_player != null and _fisilti_player.playing:
		_fisilti_player.stop()
	if not is_inside_tree():
		return

	# 3. Selam sesi
	await _play_sfx_and_wait(_selam_stream, 1.9)
	if not is_inside_tree():
		return

	# 4. Cemaati ve çarpışmalarını gizle, KorkuVarligi'ni oyuncunun tam arkasında görünür yap
	if _cemaat != null:
		_cemaat.hide()
	for ccol in _cemaat_colliders:
		if is_instance_valid(ccol):
			ccol.set_deferred("disabled", true)
	if _korku_varligi != null and _player != null:
		var fwd: Vector3 = -_player.global_transform.basis.z
		fwd.y = 0.0
		if fwd.length() < 0.01:
			fwd = Vector3(0.0, 0.0, -1.0)
		fwd = fwd.normalized()
		var back_pos: Vector3 = _player.global_position - fwd * 2.25
		back_pos.y = 0.06
		_korku_varligi.global_position = back_pos
		_korku_varligi.look_at(Vector3(_player.global_position.x, back_pos.y, _player.global_position.z), Vector3.UP)
		_korku_varligi.show()

	_asama = HikayeAsamasi.KORKU_BAKMA_BEKLENIYOR
	_set_player_locked(false)


func _check_korku_look() -> void:
	if _player == null or _korku_varligi == null or not _korku_varligi.visible:
		return
	var cam: Camera3D = _player.get_node_or_null("Head/CameraRig/Camera3D") as Camera3D
	if cam == null:
		return
	var look_dir: Vector3 = (-cam.global_transform.basis.z).normalized()
	var target: Vector3 = _korku_varligi.global_position + Vector3(0.0, 1.48, 0.0)
	var diff: Vector3 = target - cam.global_position
	var dist: float = diff.length()
	if dist > 13.0 or dist < 0.15:
		return
	if look_dir.dot(diff.normalized()) >= 0.68:
		_jumpscare_ve_bayilma()


func _jumpscare_ve_bayilma() -> void:
	_asama = HikayeAsamasi.JUMPSCARE_BAYILMA
	_set_player_locked(true)

	# Çığlık + 1 sn Jumpscare flaşı + kamera sarsıntısı
	if _sfx_player != null and _jumpscare_stream != null:
		_sfx_player.stream = _jumpscare_stream
		_sfx_player.volume_db = 4.0
		_sfx_player.play()
	if _player != null and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 1.0, 0.95)
	if _jumpscare_rect != null:
		_jumpscare_rect.visible = true
	if _jumpscare_flash != null:
		_jumpscare_flash.visible = true
		_jumpscare_flash.color.a = 0.42

	var el: float = 0.0
	while el < 0.85 and is_inside_tree():
		var dt: float = get_process_delta_time()
		el += dt
		if _jumpscare_rect != null:
			_jumpscare_rect.position = Vector2(randf_range(-16.0, 16.0), randf_range(-12.0, 12.0))
		if _jumpscare_flash != null:
			_jumpscare_flash.color.a = 0.36 if int(Time.get_ticks_msec() / 65) % 2 == 0 else 0.08
		await get_tree().process_frame

	await _kararma_gecis(1.0, 0.28)
	if _jumpscare_rect != null:
		_jumpscare_rect.visible = false
		_jumpscare_rect.position = Vector2.ZERO
	if _jumpscare_flash != null:
		_jumpscare_flash.visible = false
	if _korku_varligi != null:
		_korku_varligi.hide()

	# Düşen anahtar cami girişindeki halı kenarında görünür olsun
	if _anahtar_mesh != null:
		_anahtar_mesh.show()
	if _anahtar_light != null:
		_anahtar_light.visible = true

	# Cami çıkış/ön noktasına ışınla (orman yoluna geri baksın)
	if _player != null and _cami_cikis_noktasi != null:
		_player.global_position = _cami_cikis_noktasi.global_position
		_player.rotation.y = _cami_cikis_noktasi.rotation.y
		var head_n: Node3D = _player.get_node_or_null("Head") as Node3D
		if head_n != null:
			head_n.rotation = Vector3(-0.04, 0.0, 0.0)

	await get_tree().create_timer(0.85).timeout
	await _kararma_gecis(0.0, 1.35)
	if not is_inside_tree():
		return

	_asama = HikayeAsamasi.EVE_DONUS_VE_ANAHTAR
	_set_player_locked(false)
	_altyazi_goster("Bismillah... O da neydi öyle? Hemen eve gitmem lazım.", 8.2)


func _on_mid_walk_area_entered(body: Node3D) -> void:
	if body != _player and not body.is_in_group("player"):
		return
	if _mid_walk_commented or _asama != HikayeAsamasi.KOY_YOLU:
		return
	_mid_walk_commented = true
	_altyazi_goster("Bu orman geceleri iyice ürkütücü oldu... Kargalar bile susmuyor.", 7.5)


func _on_namaz_area_entered(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_namaz_icinde = true


func _on_namaz_area_exited(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_namaz_icinde = false


func _on_anahtar_area_entered(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_anahtar_icinde = true


func _on_anahtar_area_exited(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_anahtar_icinde = false


func _on_ev_kapisi_entered(body: Node3D) -> void:
	if body != _player and not body.is_in_group("player"):
		return
	_ev_kapi_icinde = true
	if _asama != HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		return
	if not _anahtar_alindi:
		_anahtar_yok_uyarisi()
	elif not _ev_kapisi_acildi:
		_ev_kapisini_ac()


func _on_ev_kapisi_exited(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_ev_kapi_icinde = false


func _on_yatak_area_entered(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_yatak_icinde = true


func _on_yatak_area_exited(body: Node3D) -> void:
	if body == _player or body.is_in_group("player"):
		_yatak_icinde = false


func _anahtar_yok_uyarisi() -> void:
	if _sfx_player != null and _kilitli_stream != null:
		_sfx_player.stream = _kilitli_stream
		_sfx_player.volume_db = -1.5
		_sfx_player.play()
	if not _yok_anahtar_soylendi:
		_yok_anahtar_soylendi = true
	_altyazi_goster("Eyvah, evin anahtarını camide düşürmüşüm... Geri dönüp almam gerek.", 8.2)


func _anahtari_al() -> void:
	_anahtar_alindi = true
	if _anahtar_mesh != null:
		_anahtar_mesh.hide()
	if _anahtar_light != null:
		_anahtar_light.visible = false
	if _sfx_player != null and _anahtar_stream != null:
		_sfx_player.stream = _anahtar_stream
		_sfx_player.volume_db = 0.0
		_sfx_player.play()
	_altyazi_goster("Anahtarı buldum, hemen eve döneyim.", 7.2)


func _ev_kapisini_ac() -> void:
	_ev_kapisi_acildi = true
	_asama = HikayeAsamasi.EV_ICI_YATAK_BEKLEME
	if _sfx_player != null and _kapi_stream != null:
		_sfx_player.stream = _kapi_stream
		_sfx_player.volume_db = 1.0
		_sfx_player.play()
	if _ev_kapisi_col != null:
		_ev_kapisi_col.set_deferred("disabled", true)
	if _ev_kapisi_mesh != null:
		var tw: Tween = create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_ev_kapisi_mesh, "rotation_degrees:y", _ev_kapisi_mesh.rotation_degrees.y + 92.0, 1.0)


func _yatak_ve_labirent_sekansi() -> void:
	_asama = HikayeAsamasi.LABIRENTE_GECIS
	_set_player_locked(true)
	_altyazi_goster("Nihayet yatağıma kavuşabildim...", 4.5)

	# Yatağa doğru hafif yaklaşma/eğilme (EV_MERKEZ -56, 0, 58)
	if _player != null:
		var head_n: Node3D = _player.get_node_or_null("Head") as Node3D
		var tw: Tween = create_tween()
		tw.set_parallel(true)
		tw.tween_property(_player, "global_position", EV_MERKEZ + Vector3(-1.2, 0.1, 0.0), 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		if head_n != null:
			tw.tween_property(head_n, "rotation:x", deg_to_rad(-24.0), 1.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	await get_tree().create_timer(1.65).timeout
	await _kararma_gecis(1.0, 1.45)
	if not is_inside_tree():
		return

	GameConfig.woke_from_prologue = true
	GameConfig.current_stage = "maze"
	get_tree().change_scene_to_file("res://main.tscn")


func _kararma_gecis(target_alpha: float, dur: float) -> void:
	if _kararma_rect == null:
		await get_tree().create_timer(dur).timeout
		return
	var tw: Tween = create_tween()
	tw.tween_property(_kararma_rect, "color:a", target_alpha, dur)
	await tw.finished


func _altyazi_goster(metin: String, sure: float = 7.6) -> void:
	if _altyazi_label == null or _altyazi_panel == null:
		return
	if _altyazi_tween != null and _altyazi_tween.is_valid():
		_altyazi_tween.kill()

	var hold_s: float = maxf(sure, 6.8)
	_altyazi_panel.visible = true
	_altyazi_panel.modulate.a = 0.0
	_altyazi_label.text = metin
	_altyazi_label.visible_ratio = 0.0

	var type_dur: float = clampf(float(metin.length()) * 0.032, 0.85, 2.3)
	_altyazi_tween = create_tween()
	_altyazi_tween.set_parallel(true)
	_altyazi_tween.tween_property(_altyazi_panel, "modulate:a", 1.0, 0.40)
	_altyazi_tween.tween_property(_altyazi_label, "visible_ratio", 1.0, type_dur)
	_altyazi_tween.chain()
	_altyazi_tween.tween_interval(hold_s)
	_altyazi_tween.tween_property(_altyazi_panel, "modulate:a", 0.0, 0.75)
	_altyazi_tween.tween_callback(func():
		if is_instance_valid(_altyazi_panel):
			_altyazi_panel.visible = false
	)


func _play_sfx_and_wait(stream: AudioStream, fallback_dur: float) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.volume_db = 0.0
		_sfx_player.play()
		var slen: float = stream.get_length()
		await get_tree().create_timer(maxf(slen, 0.45)).timeout
	else:
		await get_tree().create_timer(fallback_dur).timeout


# ==============================================================================
# AAA FOTO-GERÇEKÇİ ATMOSFER & PBR MATERYALLER (Forward+, ACES, SDFGI, SSIL, SSR)
# ==============================================================================
func _setup_atmosphere() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.005, 0.008, 0.014)

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.88
	env.tonemap_white = 1.25

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.020, 0.026, 0.040)
	env.ambient_light_energy = 0.055
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 2.15
	env.ssao_power = 1.45
	env.ssao_detail = 0.7

	env.ssil_enabled = true
	env.ssil_radius = 4.5
	env.ssil_intensity = 0.85

	env.sdfgi_enabled = true
	env.sdfgi_use_occlusion = true
	env.sdfgi_bounce_feedback = 0.4

	env.ssr_enabled = true
	env.ssr_max_steps = 32

	env.fog_enabled = true
	env.fog_light_color = Color(0.032, 0.040, 0.058)
	env.fog_light_energy = 0.55
	env.fog_density = 0.015
	env.fog_sky_affect = 0.5

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.028
	env.volumetric_fog_albedo = Color(0.11, 0.13, 0.19)
	env.volumetric_fog_emission = Color(0.006, 0.008, 0.014)
	env.volumetric_fog_emission_energy = 0.24
	env.volumetric_fog_anisotropy = 0.66
	env.volumetric_fog_length = 42.0
	env.volumetric_fog_ambient_inject = 0.06

	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_strength = 0.72
	env.glow_bloom = 0.12
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.glow_hdr_threshold = 1.15

	env.adjustment_enabled = true
	env.adjustment_brightness = 0.96
	env.adjustment_contrast = 1.18
	env.adjustment_saturation = 0.80

	_world_env.environment = env

	var moon := DirectionalLight3D.new()
	moon.name = "MoonLight"
	moon.light_color = Color(0.42, 0.54, 0.78)
	moon.light_energy = 0.12
	moon.shadow_enabled = true
	moon.directional_shadow_blend_splits = true
	moon.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(moon)


func _make_dirty_material(base_col: Color, dirt_col: Color, rough_min: float, rough_max: float, seed_val: int, freq: float, triplanar_scale: float = 0.35, norm_strength: float = 0.95, tex_size: int = 160) -> StandardMaterial3D:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.frequency = freq
	n.fractal_octaves = 5

	var n_fine := FastNoiseLite.new()
	n_fine.seed = seed_val + 409
	n_fine.frequency = freq * 3.4
	n_fine.fractal_octaves = 3

	var sz: int = tex_size
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var nimg := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rimg := Image.create(sz, sz, false, Image.FORMAT_L8)
	var h := PackedFloat32Array()
	h.resize(sz * sz)

	for y in range(sz):
		for x in range(sz):
			var v0: float = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v1: float = n_fine.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v: float = clampf(v0 * 0.72 + v1 * 0.28, 0.0, 1.0)
			h[y * sz + x] = v
			var c: Color = base_col.lerp(dirt_col, clampf((v - 0.28) * 1.48, 0.0, 1.0))
			img.set_pixel(x, y, c)
			var rv: float = lerpf(rough_min, rough_max, clampf(v * 1.15 - 0.08, 0.0, 1.0))
			rimg.set_pixel(x, y, Color(rv, rv, rv))

	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv := Vector3((h[y * sz + xm] - h[y * sz + xp]) * 2.4, (h[ym * sz + x] - h[yp * sz + x]) * 2.4, 1.0).normalized()
			nimg.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))

	img.generate_mipmaps()
	nimg.generate_mipmaps()
	rimg.generate_mipmaps()

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(nimg)
	mat.normal_scale = norm_strength
	mat.roughness_texture = ImageTexture.create_from_image(rimg)
	mat.roughness = 1.0
	mat.metallic = 0.0
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	return mat


func _create_photoreal_materials() -> void:
	# Orman toprağı & ıslak çamurlu patika (SSR su birikintisi parlaklığı için rough_min düşük)
	_mat_ground = _make_dirty_material(Color(0.065, 0.080, 0.048), Color(0.032, 0.025, 0.018), 0.42, 0.95, 11, 0.07, 0.22, 1.05, 224)
	_mat_path = _make_dirty_material(Color(0.16, 0.14, 0.11), Color(0.075, 0.062, 0.048), 0.30, 0.94, 23, 0.14, 0.45, 1.20, 224)
	_mat_stone_wall = _make_dirty_material(Color(0.22, 0.20, 0.18), Color(0.10, 0.09, 0.07), 0.85, 0.95, 37, 0.12, 0.42, 1.15, 192)
	_mat_mosque_wall = _make_dirty_material(Color(0.28, 0.26, 0.22), Color(0.14, 0.12, 0.10), 0.85, 0.94, 53, 0.09, 0.36, 1.05, 192)
	_mat_wood_dark = _make_dirty_material(Color(0.14, 0.09, 0.055), Color(0.06, 0.04, 0.025), 0.85, 0.94, 71, 0.18, 0.60, 0.95, 160)
	_mat_wood_warm = _make_dirty_material(Color(0.22, 0.14, 0.08), Color(0.11, 0.07, 0.038), 0.85, 0.93, 89, 0.16, 0.56, 0.85, 160)
	_mat_bark = _make_dirty_material(Color(0.10, 0.075, 0.055), Color(0.045, 0.055, 0.032), 0.88, 0.95, 97, 0.22, 0.55, 1.25, 160)
	_mat_plaster = _make_dirty_material(Color(0.32, 0.29, 0.24), Color(0.16, 0.14, 0.11), 0.86, 0.95, 103, 0.08, 0.32, 0.75, 160)
	_mat_roof = _make_dirty_material(Color(0.13, 0.10, 0.09), Color(0.06, 0.045, 0.04), 0.85, 0.94, 127, 0.14, 0.48, 0.95, 144)
	_mat_carpet = _make_dirty_material(Color(0.34, 0.08, 0.08), Color(0.16, 0.04, 0.05), 0.89, 0.95, 149, 0.22, 0.82, 0.65, 144)
	_mat_foliage = _make_dirty_material(Color(0.042, 0.078, 0.044), Color(0.018, 0.036, 0.020), 0.86, 0.95, 173, 0.17, 0.45, 0.75, 128)
	_mat_foliage_dark = _make_dirty_material(Color(0.025, 0.048, 0.028), Color(0.012, 0.022, 0.014), 0.88, 0.95, 181, 0.20, 0.42, 0.75, 128)
	_mat_cloth_dark = _make_dirty_material(Color(0.08, 0.08, 0.095), Color(0.035, 0.035, 0.045), 0.88, 0.95, 191, 0.14, 0.5, 0.50, 96)
	_mat_skin_dim = _make_dirty_material(Color(0.30, 0.23, 0.18), Color(0.22, 0.16, 0.12), 0.85, 0.92, 211, 0.12, 0.5, 0.35, 96)
	_mat_bed_cloth = _make_dirty_material(Color(0.25, 0.19, 0.15), Color(0.13, 0.09, 0.07), 0.88, 0.95, 229, 0.15, 0.6, 0.50, 128)
	_mat_pillow = _make_dirty_material(Color(0.42, 0.39, 0.34), Color(0.27, 0.24, 0.20), 0.86, 0.94, 241, 0.12, 0.5, 0.35, 96)

	_mat_brass = StandardMaterial3D.new()
	_mat_brass.albedo_color = Color(0.50, 0.38, 0.16)
	_mat_brass.roughness = 0.85
	_mat_brass.metallic = 0.0

	_mat_lantern_flame = StandardMaterial3D.new()
	_mat_lantern_flame.albedo_color = Color(1.0, 0.76, 0.32)
	_mat_lantern_flame.emission_enabled = true
	_mat_lantern_flame.emission = Color(1.0, 0.55, 0.14)
	_mat_lantern_flame.emission_energy_multiplier = 4.2

	_mat_crow_feather = StandardMaterial3D.new()
	_mat_crow_feather.albedo_color = Color(0.035, 0.038, 0.046)
	_mat_crow_feather.roughness = 0.62
	_mat_crow_feather.metallic = 0.0

	_mat_crow_beak = StandardMaterial3D.new()
	_mat_crow_beak.albedo_color = Color(0.14, 0.13, 0.11)
	_mat_crow_beak.roughness = 0.55

	_mat_crow_eye = StandardMaterial3D.new()
	_mat_crow_eye.albedo_color = Color(0.02, 0.02, 0.02)
	_mat_crow_eye.emission_enabled = true
	_mat_crow_eye.emission = Color(0.45, 0.38, 0.22)
	_mat_crow_eye.emission_energy_multiplier = 0.5

	_mat_puddle_water = StandardMaterial3D.new()
	_mat_puddle_water.albedo_color = Color(0.02, 0.028, 0.034, 0.78)
	_mat_puddle_water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_puddle_water.roughness = 0.06
	_mat_puddle_water.metallic = 0.0


# ==============================================================================
# 3D SAHNE İNŞASI (Yoğun Orman, Uzak Patika, Fenerler, Çevre Silüetleri)
# ==============================================================================
func _add_box(parent: Node3D, box_name: String, pos: Vector3, sz: Vector3, mat: Material, with_col: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = box_name
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = sz
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _add_oriented_box(parent: Node3D, box_name: String, pos: Vector3, sz: Vector3, yaw_rad: float, mat: Material, with_col: bool = true) -> MeshInstance3D:
	var mi := _add_box(parent, box_name, pos, sz, mat, with_col)
	mi.rotation.y = yaw_rad
	return mi


func _spawn_lantern(parent: Node3D, pos: Vector3, yaw_deg: float, energy: float, light_range: float, col: Color = Color(1.0, 0.65, 0.28), cast_shadow: bool = true) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	parent.add_child(root)

	_add_box(root, "Pole", Vector3(0.0, 1.40, 0.0), Vector3(0.11, 2.8, 0.11), _mat_wood_dark, true)
	_add_box(root, "Arm", Vector3(0.0, 2.75, -0.24), Vector3(0.08, 0.08, 0.56), _mat_wood_dark, false)
	_add_box(root, "LampCap", Vector3(0.0, 2.58, -0.46), Vector3(0.20, 0.07, 0.20), _mat_brass, false)
	_add_box(root, "Flame", Vector3(0.0, 2.43, -0.46), Vector3(0.10, 0.18, 0.10), _mat_lantern_flame, false)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.38, -0.46)
	light.light_color = col
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.45
	light.shadow_enabled = cast_shadow
	light.shadow_bias = 0.03
	light.set_meta("base_energy", energy)
	root.add_child(light)
	_flicker_lights.append(light)


func _dist_to_trail_xz(px: float, pz: float) -> float:
	var p := Vector2(px, pz)
	var min_d: float = 9999.0
	for i in range(_trail_points.size() - 1):
		var a: Vector2 = _trail_points[i]
		var b: Vector2 = _trail_points[i + 1]
		var ab: Vector2 = b - a
		var len_sq: float = ab.length_squared()
		if len_sq < 0.001:
			continue
		var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var closest: Vector2 = a + ab * t
		var d: float = p.distance_to(closest)
		if d < min_d:
			min_d = d
	return min_d


func _build_forest_world() -> void:
	var env_root := Node3D.new()
	env_root.name = "OrmanYolu"
	add_child(env_root)

	# Geniş orman zemini (230m x 230m)
	_add_box(env_root, "OrmanZemin", Vector3(-16.0, -0.25, 2.0), Vector3(230.0, 0.5, 230.0), _mat_ground, true)

	# Evden Camiye kıvrılarak uzanan ~138m taşlı çamurlu orman patikası
	for i in range(_trail_points.size() - 1):
		var a: Vector2 = _trail_points[i]
		var b: Vector2 = _trail_points[i + 1]
		var mid: Vector2 = (a + b) * 0.5
		var diff: Vector2 = b - a
		var seg_len: float = diff.length() + 2.4
		var yaw: float = atan2(diff.x, diff.y)
		_add_oriented_box(env_root, "PatikaSeg_%d" % i, Vector3(mid.x, 0.015, mid.y), Vector3(4.1, 0.04, seg_len), yaw, _mat_path, true)

		# Yol kenarı taş sınırları & ıslak su birikintileri
		var perp := Vector2(-diff.y, diff.x).normalized()
		if i > 0 and i < _trail_points.size() - 2:
			var pud_pos: Vector2 = mid + perp * randf_range(-0.9, 0.9)
			_add_oriented_box(env_root, "SuBirikinti_%d" % i, Vector3(pud_pos.x, 0.040, pud_pos.y), Vector3(1.5, 0.008, 2.2), yaw + 0.4, _mat_puddle_water, false)

	# Cami önü taş avlu & Ev önü bahçe avlusu
	_add_box(env_root, "CamiAvlu", CAMI_MERKEZ + Vector3(0.0, 0.018, 9.5), Vector3(12.0, 0.04, 11.0), _mat_path, true)
	_add_box(env_root, "EvAvlu", EV_MERKEZ + Vector3(6.8, 0.018, -1.5), Vector3(11.0, 0.04, 12.0), _mat_path, true)

	# Orman yolu fenerleri (~24m aralıklarla sisin içinden parıldayan sıcak ışıklar)
	var lantern_locs: Array[Vector3] = [
		Vector3(-48.5, 0.0, 52.5),
		Vector3(-35.5, 0.0, 44.0),
		Vector3(-22.5, 0.0, 27.5),
		Vector3(-10.5, 0.0, 8.5),
		Vector3(1.5, 0.0, -9.0),
		Vector3(11.5, 0.0, -27.0),
		Vector3(18.5, 0.0, -44.0),
		Vector3(25.5, 0.0, -45.5),
	]
	for idx in range(lantern_locs.size()):
		var lp: Vector3 = lantern_locs[idx]
		var cast_sh: bool = (idx % 2 == 0)
		_spawn_lantern(env_root, lp, float(idx) * 37.0, 1.55, 13.5, Color(1.0, 0.64, 0.26), cast_sh)

	# Yol kenarı yön tabelası (Ev çıkışında Cami yönünü gösterir)
	var sign_post := Node3D.new()
	sign_post.position = Vector3(-43.0, 0.0, 55.5)
	env_root.add_child(sign_post)
	_add_box(sign_post, "Direk", Vector3(0.0, 0.9, 0.0), Vector3(0.12, 1.8, 0.12), _mat_wood_dark, true)
	_add_oriented_box(sign_post, "Tahta", Vector3(0.0, 1.55, 0.08), Vector3(1.1, 0.28, 0.06), -0.65, _mat_wood_warm, false)
	var sign_lbl := Label3D.new()
	sign_lbl.text = "CAMİ  →"
	sign_lbl.position = Vector3(0.02, 1.55, 0.12)
	sign_lbl.rotation.y = -0.65
	sign_lbl.pixel_size = 0.0085
	sign_lbl.modulate = Color(0.92, 0.84, 0.68)
	sign_post.add_child(sign_lbl)

	# Eski taş köy kuyusu (patika ortası dönemeçte atmosfer detayı)
	var well := Node3D.new()
	well.position = Vector3(-13.5, 0.0, 14.0)
	env_root.add_child(well)
	var well_m := CylinderMesh.new()
	well_m.top_radius = 0.88
	well_m.bottom_radius = 0.96
	well_m.height = 1.05
	var well_mi := MeshInstance3D.new()
	well_mi.mesh = well_m
	well_mi.material_override = _mat_stone_wall
	well_mi.position = Vector3(0.0, 0.52, 0.0)
	well.add_child(well_mi)
	_add_box(well, "KuyuDirek1", Vector3(-0.78, 1.25, 0.0), Vector3(0.11, 2.2, 0.11), _mat_wood_dark, true)
	_add_box(well, "KuyuDirek2", Vector3(0.78, 1.25, 0.0), Vector3(0.11, 2.2, 0.11), _mat_wood_dark, true)
	_add_box(well, "KuyuCati", Vector3(0.0, 2.38, 0.0), Vector3(1.85, 0.18, 1.25), _mat_roof, false)

	# Yoğun Orman Ağaçları (380+ yüksek çam ve gövdeler - MultiMesh ile akıcı performans + yol kenarı fiziksel çarpışmalı gövdeler)
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260424

	var trunk_xforms: Array[Transform3D] = []
	var crown1_xforms: Array[Transform3D] = []
	var crown2_xforms: Array[Transform3D] = []
	var rock_xforms: Array[Transform3D] = []
	var collider_spots: Array[Vector3] = []

	for _i in range(620):
		var tx: float = rng.randf_range(-92.0, 56.0)
		var tz: float = rng.randf_range(-92.0, 88.0)

		# Ev ve Cami açıklıklarından uzak tut
		if Vector2(tx, tz).distance_to(Vector2(EV_MERKEZ.x, EV_MERKEZ.z)) < 13.5:
			continue
		if Vector2(tx, tz).distance_to(Vector2(CAMI_MERKEZ.x, CAMI_MERKEZ.z)) < 15.5:
			continue
		var trail_d: float = _dist_to_trail_xz(tx, tz)
		if trail_d < 4.5 or trail_d > 52.0:
			continue

		var sc_h: float = rng.randf_range(0.85, 1.65)
		var sc_r: float = rng.randf_range(0.80, 1.35)
		var yaw: float = rng.randf_range(0.0, TAU)
		var tilt_x: float = rng.randf_range(-0.04, 0.04)
		var tilt_z: float = rng.randf_range(-0.04, 0.04)

		var t_basis := Basis.from_euler(Vector3(tilt_x, yaw, tilt_z)).scaled(Vector3(sc_r, sc_h, sc_r))
		trunk_xforms.append(Transform3D(t_basis, Vector3(tx, 3.2 * sc_h, tz)))

		var c1_basis := Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sc_r * 1.15, sc_h * 1.05, sc_r * 1.15))
		crown1_xforms.append(Transform3D(c1_basis, Vector3(tx, 5.2 * sc_h, tz)))

		var c2_basis := Basis.from_euler(Vector3(0.0, yaw + 0.8, 0.0)).scaled(Vector3(sc_r * 0.82, sc_h * 0.95, sc_r * 0.82))
		crown2_xforms.append(Transform3D(c2_basis, Vector3(tx, 8.1 * sc_h, tz)))

		# Patikaya yakın ağaçlara fiziksel gövde çarpışması & yer kayaları
		if trail_d < 11.5 and collider_spots.size() < 95:
			collider_spots.append(Vector3(tx, 2.5, tz))
		if rng.randf() < 0.32 and rock_xforms.size() < 160:
			var rx: float = tx + rng.randf_range(-1.8, 1.8)
			var rz: float = tz + rng.randf_range(-1.8, 1.8)
			if _dist_to_trail_xz(rx, rz) > 3.2:
				var r_sc := Vector3(rng.randf_range(0.45, 1.45), rng.randf_range(0.28, 0.72), rng.randf_range(0.45, 1.35))
				var r_b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), 0.0)).scaled(r_sc)
				rock_xforms.append(Transform3D(r_b, Vector3(rx, 0.14, rz)))

	# MultiMesh 1: Ağaç gövdeleri
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.32
	trunk_mesh.height = 6.4
	trunk_mesh.material = _mat_bark
	_create_multimesh_batch(env_root, "OrmanGovdeler", trunk_mesh, trunk_xforms)

	# MultiMesh 2: Alt yoğun çam yaprak katmanı
	var c1_mesh := CylinderMesh.new()
	c1_mesh.top_radius = 0.25
	c1_mesh.bottom_radius = 2.45
	c1_mesh.height = 5.4
	c1_mesh.material = _mat_foliage_dark
	_create_multimesh_batch(env_root, "OrmanYaprakAlt", c1_mesh, crown1_xforms)

	# MultiMesh 3: Üst sivri çam tepeleri
	var c2_mesh := CylinderMesh.new()
	c2_mesh.top_radius = 0.04
	c2_mesh.bottom_radius = 1.75
	c2_mesh.height = 4.8
	c2_mesh.material = _mat_foliage
	_create_multimesh_batch(env_root, "OrmanYaprakUst", c2_mesh, crown2_xforms)

	# MultiMesh 4: Orman zemini yosunlu kayalar
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.65
	rock_mesh.height = 0.75
	rock_mesh.material = _mat_stone_wall
	_create_multimesh_batch(env_root, "OrmanKayalar", rock_mesh, rock_xforms)

	# Yol kenarı gövde çarpışmaları ve orman koridoru görünmez sınırı
	var forest_col_body := StaticBody3D.new()
	forest_col_body.name = "OrmanCarpisma"
	env_root.add_child(forest_col_body)
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = 0.34
	cyl_shape.height = 5.0
	for cp in collider_spots:
		var cs := CollisionShape3D.new()
		cs.shape = cyl_shape
		cs.position = cp
		forest_col_body.add_child(cs)

	# Görünmez dış orman sınırları (oyuncu derin ormanda sonsuza kaybolmasın)
	_add_box(env_root, "SinirGuney", Vector3(-18.0, 2.5, 76.0), Vector3(130.0, 5.0, 1.0), _mat_stone_wall, true).visible = false
	_add_box(env_root, "SinirKuzey", Vector3(-18.0, 2.5, -74.0), Vector3(130.0, 5.0, 1.0), _mat_stone_wall, true).visible = false
	_add_box(env_root, "SinirDogu", Vector3(44.0, 2.5, 0.0), Vector3(1.0, 5.0, 155.0), _mat_stone_wall, true).visible = false
	_add_box(env_root, "SinirBati", Vector3(-76.0, 2.5, 0.0), Vector3(1.0, 5.0, 155.0), _mat_stone_wall, true).visible = false


func _create_multimesh_batch(parent: Node3D, mm_name: String, mesh_res: Mesh, xforms: Array[Transform3D]) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh_res
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = mm_name
	mmi.multimesh = mm
	parent.add_child(mmi)


func _build_mosque() -> void:
	var cami := Node3D.new()
	cami.name = "Cami"
	cami.position = CAMI_MERKEZ
	add_child(cami)

	# Zemin ve büyük cami halısı (Yerel z = -7 .. +7, giriş +7'de)
	_add_box(cami, "CamiZemin", Vector3(0.0, 0.02, 0.0), Vector3(10.6, 0.06, 14.4), _mat_mosque_wall, true)
	_add_box(cami, "CamiHali", Vector3(0.0, 0.055, -0.2), Vector3(9.0, 0.02, 12.6), _mat_carpet, false)

	# Cami duvarları (Ön duvar z=+7.0'da açık giriş: x = -1.6 .. 1.6)
	_add_box(cami, "CamiKuzey", Vector3(0.0, 2.4, -7.0), Vector3(10.6, 4.8, 0.45), _mat_mosque_wall, true)
	_add_box(cami, "CamiBati", Vector3(-5.1, 2.4, 0.0), Vector3(0.45, 4.8, 14.4), _mat_mosque_wall, true)
	_add_box(cami, "CamiDogu", Vector3(5.1, 2.4, 0.0), Vector3(0.45, 4.8, 14.4), _mat_mosque_wall, true)
	_add_box(cami, "CamiOnSol", Vector3(-3.35, 2.4, 7.0), Vector3(3.5, 4.8, 0.45), _mat_mosque_wall, true)
	_add_box(cami, "CamiOnSag", Vector3(3.35, 2.4, 7.0), Vector3(3.5, 4.8, 0.45), _mat_mosque_wall, true)
	_add_box(cami, "CamiGirisUst", Vector3(0.0, 3.9, 7.0), Vector3(3.3, 1.8, 0.45), _mat_mosque_wall, true)

	# Çatı ve Kubbe
	_add_box(cami, "CamiTavan", Vector3(0.0, 4.95, 0.0), Vector3(11.0, 0.35, 14.8), _mat_wood_dark, true)
	var dome := MeshInstance3D.new()
	var dm := SphereMesh.new()
	dm.radius = 3.8
	dm.height = 4.2
	dome.mesh = dm
	dome.material_override = _mat_roof
	dome.position = Vector3(0.0, 5.1, 0.0)
	cami.add_child(dome)

	# Minare silüeti (sağ ön köşe)
	var minaret := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.58
	mm.bottom_radius = 0.72
	mm.height = 13.0
	minaret.mesh = mm
	minaret.material_override = _mat_mosque_wall
	minaret.position = Vector3(5.8, 6.5, 6.2)
	cami.add_child(minaret)
	var spire := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.04
	sm.bottom_radius = 0.64
	sm.height = 2.8
	spire.mesh = sm
	spire.material_override = _mat_roof
	spire.position = Vector3(5.8, 14.2, 6.2)
	cami.add_child(spire)

	# Minare şerefe feneri (uzaktan ormanın tepesinden seçilir)
	var minare_light := OmniLight3D.new()
	minare_light.position = Vector3(5.8, 12.2, 6.2)
	minare_light.light_color = Color(0.92, 0.72, 0.36)
	minare_light.light_energy = 1.4
	minare_light.omni_range = 16.0
	minare_light.shadow_enabled = false
	minare_light.set_meta("base_energy", 1.4)
	cami.add_child(minare_light)
	_flicker_lights.append(minare_light)

	# Mihrap nişi (Kuzey duvar ortası) ve ahşap Minber
	_add_box(cami, "MihrapSol", Vector3(-1.05, 1.65, -6.55), Vector3(0.35, 3.3, 0.55), _mat_stone_wall, true)
	_add_box(cami, "MihrapSag", Vector3(1.05, 1.65, -6.55), Vector3(0.35, 3.3, 0.55), _mat_stone_wall, true)
	_add_box(cami, "MihrapTacl", Vector3(0.0, 3.45, -6.55), Vector3(2.45, 0.4, 0.55), _mat_stone_wall, false)
	_add_box(cami, "Minber", Vector3(2.3, 1.25, -5.7), Vector3(0.95, 2.5, 2.0), _mat_wood_warm, true)

	# Cami iç aydınlatma (loş, titrek avize ve mihrap kandilleri)
	_add_box(cami, "AvizeGovde", Vector3(0.0, 3.65, -0.2), Vector3(1.3, 0.10, 1.3), _mat_brass, false)
	_add_box(cami, "AvizeZincir", Vector3(0.0, 4.30, -0.2), Vector3(0.06, 1.2, 0.06), _mat_brass, false)
	_add_box(cami, "AvizeIsik", Vector3(0.0, 3.55, -0.2), Vector3(0.24, 0.16, 0.24), _mat_lantern_flame, false)

	var cami_main_light := OmniLight3D.new()
	cami_main_light.position = Vector3(0.0, 3.35, -0.2)
	cami_main_light.light_color = Color(1.0, 0.70, 0.34)
	cami_main_light.light_energy = 1.75
	cami_main_light.omni_range = 13.0
	cami_main_light.omni_attenuation = 1.35
	cami_main_light.shadow_enabled = true
	cami_main_light.set_meta("base_energy", 1.75)
	cami.add_child(cami_main_light)
	_flicker_lights.append(cami_main_light)

	var mihrap_light := OmniLight3D.new()
	mihrap_light.position = Vector3(0.0, 2.35, -5.8)
	mihrap_light.light_color = Color(1.0, 0.64, 0.26)
	mihrap_light.light_energy = 1.25
	mihrap_light.omni_range = 8.0
	mihrap_light.shadow_enabled = true
	mihrap_light.set_meta("base_energy", 1.25)
	cami.add_child(mihrap_light)
	_flicker_lights.append(mihrap_light)

	# Cemaat düğümü (Namaz sırasında safta duran sessiz gölgeli cemaat siluetleri)
	_cemaat = Node3D.new()
	_cemaat.name = "Cemaat"
	cami.add_child(_cemaat)

	var cemaat_spots: Array[Vector3] = [
		Vector3(-2.6, 0.06, -2.6),
		Vector3(-1.4, 0.06, -2.6),
		Vector3(1.4, 0.06, -2.6),
		Vector3(2.6, 0.06, -2.6),
		Vector3(-2.1, 0.06, -0.6),
		Vector3(2.1, 0.06, -0.6),
	]
	for p in cemaat_spots:
		var person := Node3D.new()
		person.position = p
		_cemaat.add_child(person)
		_add_box(person, "Govde", Vector3(0.0, 0.72, 0.0), Vector3(0.46, 1.32, 0.28), _mat_cloth_dark, false)
		var head_m := MeshInstance3D.new()
		var hs := SphereMesh.new()
		hs.radius = 0.14
		hs.height = 0.28
		head_m.mesh = hs
		head_m.material_override = _mat_skin_dim
		head_m.position = Vector3(0.0, 1.52, 0.0)
		person.add_child(head_m)
		var takke := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.12
		tm.bottom_radius = 0.14
		tm.height = 0.10
		takke.mesh = tm
		takke.material_override = _mat_cloth_dark
		takke.position = Vector3(0.0, 1.62, 0.0)
		person.add_child(takke)

		var c_sb := StaticBody3D.new()
		var c_cs := CollisionShape3D.new()
		var c_cap := CapsuleShape3D.new()
		c_cap.radius = 0.32
		c_cap.height = 1.68
		c_cs.shape = c_cap
		c_cs.position = Vector3(0.0, 0.84, 0.0)
		c_sb.add_child(c_cs)
		person.add_child(c_sb)
		_cemaat_colliders.append(c_cs)


func _build_player_house() -> void:
	var ev := Node3D.new()
	ev.name = "OyuncuEvi"
	ev.position = EV_MERKEZ
	add_child(ev)

	# Ev zemini & iç halı (Yerel x = -4..+4, z = -4..+4; Dünya x = -60..-52, z = 54..62)
	_add_box(ev, "EvZemin", Vector3(0.0, 0.025, 0.0), Vector3(8.2, 0.05, 8.2), _mat_wood_warm, true)
	_add_box(ev, "EvKilim", Vector3(0.4, 0.055, 0.0), Vector3(3.6, 0.015, 4.4), _mat_carpet, false)

	# Ev duvarları (Doğu duvarı x=+4.0'de kapı boşluğu z=-0.8..+0.8)
	_add_box(ev, "EvBati", Vector3(-4.0, 1.65, 0.0), Vector3(0.36, 3.3, 8.2), _mat_plaster, true)
	_add_box(ev, "EvKuzey", Vector3(0.0, 1.65, -4.0), Vector3(8.2, 3.3, 0.36), _mat_plaster, true)
	_add_box(ev, "EvGuney", Vector3(0.0, 1.65, 4.0), Vector3(8.2, 3.3, 0.36), _mat_plaster, true)
	_add_box(ev, "EvDoguKuzey", Vector3(4.0, 1.65, -2.4), Vector3(0.36, 3.3, 3.2), _mat_plaster, true)
	_add_box(ev, "EvDoguGuney", Vector3(4.0, 1.65, 2.4), Vector3(0.36, 3.3, 3.2), _mat_plaster, true)
	_add_box(ev, "EvKapiUst", Vector3(4.0, 2.82, 0.0), Vector3(0.36, 0.96, 1.65), _mat_plaster, true)

	# Ahşap tavan ve çatı
	_add_box(ev, "EvTavan", Vector3(0.0, 3.4, 0.0), Vector3(8.8, 0.32, 8.8), _mat_roof, true)

	# Kapı menteşesi & EvKapisiMesh (yerel x=+4.0, z=-0.8..+0.8)
	_ev_kapisi_mesh = Node3D.new()
	_ev_kapisi_mesh.name = "EvKapisiMesh"
	_ev_kapisi_mesh.position = Vector3(4.0, 0.04, -0.78)
	ev.add_child(_ev_kapisi_mesh)

	var door_panel := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.11, 2.30, 1.56)
	door_panel.mesh = dm
	door_panel.material_override = _mat_wood_dark
	door_panel.position = Vector3(0.0, 1.15, 0.78)
	_ev_kapisi_mesh.add_child(door_panel)

	var door_handle := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.055
	hm.height = 0.11
	door_handle.mesh = hm
	door_handle.material_override = _mat_brass
	door_handle.position = Vector3(0.08, 1.05, 1.38)
	_ev_kapisi_mesh.add_child(door_handle)

	var door_sb := StaticBody3D.new()
	_ev_kapisi_col = CollisionShape3D.new()
	var d_shape := BoxShape3D.new()
	d_shape.size = Vector3(0.22, 2.35, 1.62)
	_ev_kapisi_col.shape = d_shape
	_ev_kapisi_col.position = Vector3(0.0, 1.15, 0.78)
	door_sb.add_child(_ev_kapisi_col)
	_ev_kapisi_mesh.add_child(door_sb)

	# Sundurma feneri (ev kapısını gösterir)
	_spawn_lantern(ev, Vector3(4.9, 0.0, 1.7), 0.0, 1.50, 10.5, Color(1.0, 0.65, 0.28), true)

	# Ev içi eşyalar ve Yatak
	var yatak := Node3D.new()
	yatak.name = "Yatak"
	yatak.position = Vector3(-2.4, 0.05, 0.0)
	ev.add_child(yatak)
	_add_box(yatak, "Karyola", Vector3(0.0, 0.22, 0.0), Vector3(2.15, 0.44, 1.35), _mat_wood_dark, true)
	_add_box(yatak, "Baslik", Vector3(-1.02, 0.66, 0.0), Vector3(0.12, 0.88, 1.40), _mat_wood_dark, true)
	_add_box(yatak, "Yorgan", Vector3(0.12, 0.49, 0.0), Vector3(1.85, 0.20, 1.24), _mat_bed_cloth, false)
	_add_box(yatak, "Yastik", Vector3(-0.72, 0.59, 0.0), Vector3(0.40, 0.14, 0.88), _mat_pillow, false)

	# Başucu komodini ve loş gaz lambası
	_add_box(ev, "Komodin", Vector3(-2.8, 0.36, -2.2), Vector3(0.65, 0.72, 0.65), _mat_wood_warm, true)
	_add_box(ev, "LambaAlev", Vector3(-2.8, 0.88, -2.2), Vector3(0.10, 0.16, 0.10), _mat_lantern_flame, false)
	var bed_light := OmniLight3D.new()
	bed_light.position = Vector3(-2.5, 1.05, -2.2)
	bed_light.light_color = Color(1.0, 0.65, 0.28)
	bed_light.light_energy = 1.20
	bed_light.omni_range = 7.5
	bed_light.shadow_enabled = true
	bed_light.set_meta("base_energy", 1.20)
	ev.add_child(bed_light)
	_flicker_lights.append(bed_light)


# ==============================================================================
# ORMAN KARGALARI (3D Tünek Kargaları + Uçan Kargalar + Mekansal Gaaak Sesleri)
# ==============================================================================
func _build_crow_mesh(with_wings_spread: bool) -> Dictionary:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.12
	bm.height = 0.34
	body.mesh = bm
	body.material_override = _mat_crow_feather
	body.rotation_degrees.x = 72.0 if with_wings_spread else 36.0
	root.add_child(body)

	var tail := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.11, 0.025, 0.22)
	tail.mesh = tm
	tail.material_override = _mat_crow_feather
	tail.position = Vector3(0.0, -0.04 if with_wings_spread else -0.09, 0.22)
	tail.rotation_degrees.x = 12.0 if with_wings_spread else -24.0
	root.add_child(tail)

	var head := Node3D.new()
	head.position = Vector3(0.0, 0.08 if with_wings_spread else 0.16, -0.14 if with_wings_spread else -0.09)
	root.add_child(head)

	var skull := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.072
	sm.height = 0.14
	skull.mesh = sm
	skull.material_override = _mat_crow_feather
	head.add_child(skull)

	var beak := MeshInstance3D.new()
	var bkm := CylinderMesh.new()
	bkm.top_radius = 0.005
	bkm.bottom_radius = 0.032
	bkm.height = 0.11
	beak.mesh = bkm
	beak.material_override = _mat_crow_beak
	beak.rotation_degrees.x = -88.0
	beak.position = Vector3(0.0, -0.01, -0.095)
	head.add_child(beak)

	var eye_l := MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.014
	em.height = 0.028
	eye_l.mesh = em
	eye_l.material_override = _mat_crow_eye
	eye_l.position = Vector3(-0.042, 0.015, -0.048)
	head.add_child(eye_l)

	var eye_r := MeshInstance3D.new()
	eye_r.mesh = em
	eye_r.material_override = _mat_crow_eye
	eye_r.position = Vector3(0.042, 0.015, -0.048)
	head.add_child(eye_r)

	var wl := Node3D.new()
	var wr := Node3D.new()
	if with_wings_spread:
		wl.position = Vector3(-0.08, 0.03, 0.0)
		wr.position = Vector3(0.08, 0.03, 0.0)
		var wm := BoxMesh.new()
		wm.size = Vector3(0.46, 0.02, 0.20)
		var wml := MeshInstance3D.new()
		wml.mesh = wm
		wml.material_override = _mat_crow_feather
		wml.position = Vector3(-0.22, 0.0, 0.02)
		wl.add_child(wml)
		var wmr := MeshInstance3D.new()
		wmr.mesh = wm
		wmr.material_override = _mat_crow_feather
		wmr.position = Vector3(0.22, 0.0, 0.02)
		wr.add_child(wmr)
		root.add_child(wl)
		root.add_child(wr)
	else:
		var fw := BoxMesh.new()
		fw.size = Vector3(0.04, 0.14, 0.26)
		var fwl := MeshInstance3D.new()
		fwl.mesh = fw
		fwl.material_override = _mat_crow_feather
		fwl.position = Vector3(-0.11, 0.02, 0.03)
		fwl.rotation_degrees = Vector3(-28.0, 0.0, 12.0)
		root.add_child(fwl)
		var fwr := MeshInstance3D.new()
		fwr.mesh = fw
		fwr.material_override = _mat_crow_feather
		fwr.position = Vector3(0.11, 0.02, 0.03)
		fwr.rotation_degrees = Vector3(-28.0, 0.0, -12.0)
		root.add_child(fwr)

	return {"root": root, "head": head, "wing_l": wl, "wing_r": wr}


func _build_crows() -> void:
	var crow_group := Node3D.new()
	crow_group.name = "OrmanKargalari"
	add_child(crow_group)

	# 1. Yol boyu kuru ağaç dalları ve direkler üstünde tüneyen kargalar + 3D ötüş hoparlörleri
	var perch_spots: Array[Vector3] = [
		Vector3(-42.5, 2.85, 50.0),
		Vector3(-33.0, 3.30, 41.5),
		Vector3(-21.0, 3.10, 26.0),
		Vector3(-13.5, 2.55, 14.0),
		Vector3(-4.0, 3.45, 2.0),
		Vector3(6.5, 3.15, -16.5),
		Vector3(16.0, 3.35, -35.0),
		Vector3(26.0, 2.95, -45.2),
	]
	for i in range(perch_spots.size()):
		var pp: Vector3 = perch_spots[i]
		# Kuru tünek direği / dalı (kuyu üstündekine direk gerekmez)
		if i != 3:
			_add_box(crow_group, "KargaDirek_%d" % i, Vector3(pp.x, pp.y * 0.5, pp.z), Vector3(0.10, pp.y, 0.10), _mat_wood_dark, true)
			_add_oriented_box(crow_group, "KargaDal_%d" % i, Vector3(pp.x, pp.y - 0.15, pp.z), Vector3(0.75, 0.07, 0.07), float(i) * 0.9, _mat_bark, false)

		var cm_dict: Dictionary = _build_crow_mesh(false)
		var crow_node: Node3D = cm_dict["root"] as Node3D
		crow_node.position = pp + Vector3(0.0, 0.14, 0.0)
		crow_node.rotation.y = float(i) * 1.15
		crow_group.add_child(crow_node)

		var audio3d := AudioStreamPlayer3D.new()
		audio3d.position = pp
		audio3d.max_distance = 52.0
		audio3d.volume_db = 2.0
		audio3d.unit_size = 7.5
		crow_group.add_child(audio3d)

		_crow_perches.append({
			"node": crow_node,
			"head": cm_dict["head"],
			"pos": pp,
			"audio": audio3d,
			"cooldown": randf_range(0.5, 3.0),
			"phase": float(i) * 1.7
		})

	# 2. Sisli orman tepelerinde uçan kara kargalar
	var orbit_centers: Array[Vector3] = [
		Vector3(-36.0, 0.0, 42.0),
		Vector3(-18.0, 0.0, 20.0),
		Vector3(-4.0, 0.0, 0.0),
		Vector3(10.0, 0.0, -24.0),
		Vector3(20.0, 0.0, -48.0),
		Vector3(-50.0, 0.0, 56.0),
	]
	for j in range(orbit_centers.size()):
		var fm: Dictionary = _build_crow_mesh(true)
		var fnode: Node3D = fm["root"] as Node3D
		fnode.scale = Vector3(1.45, 1.45, 1.45)
		crow_group.add_child(fnode)
		_flying_crows.append({
			"node": fnode,
			"wing_l": fm["wing_l"],
			"wing_r": fm["wing_r"],
			"center": orbit_centers[j],
			"radius": randf_range(9.0, 17.0),
			"alt": randf_range(9.5, 15.5),
			"speed": randf_range(0.28, 0.46) * (1.0 if j % 2 == 0 else -1.0),
			"angle": float(j) * 1.2,
			"phase": float(j) * 1.9
		})


func _make_trigger_area(area_name: String, pos: Vector3, sz: Vector3) -> Area3D:
	var a := Area3D.new()
	a.name = area_name
	a.position = pos
	a.monitoring = true
	a.monitorable = true
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = sz
	cs.shape = sh
	a.add_child(cs)
	add_child(a)
	return a


func _build_story_markers_and_nodes() -> void:
	# 0. Orman yürüyüşü orta bölge (altyazı tetikleyici)
	_mid_walk_area = _make_trigger_area("OrmanOrtaArea", Vector3(-16.0, 1.2, 18.0), Vector3(12.0, 2.4, 12.0))
	_mid_walk_area.body_entered.connect(_on_mid_walk_area_entered)

	# 1. NamazArea (cami içinde mihrap önü / imam yeri)
	_namaz_area = _make_trigger_area("NamazArea", CAMI_MERKEZ + Vector3(0.0, 1.1, -4.4), Vector3(3.2, 2.2, 2.6))
	_namaz_area.body_entered.connect(_on_namaz_area_entered)
	_namaz_area.body_exited.connect(_on_namaz_area_exited)

	# 2. EvKapisiArea (ev kapısının hemen önünde)
	_ev_kapisi_area = _make_trigger_area("EvKapisiArea", EV_MERKEZ + Vector3(5.1, 1.1, 0.0), Vector3(2.4, 2.2, 2.4))
	_ev_kapisi_area.body_entered.connect(_on_ev_kapisi_entered)
	_ev_kapisi_area.body_exited.connect(_on_ev_kapisi_exited)

	# 3. AnahtarArea ve AnahtarMesh (bayılma sonrası cami girişindeki halı kenarında görünür)
	_anahtar_area = _make_trigger_area("AnahtarArea", CAMI_MERKEZ + Vector3(2.1, 0.9, 3.8), Vector3(2.3, 1.8, 2.3))
	_anahtar_area.body_entered.connect(_on_anahtar_area_entered)
	_anahtar_area.body_exited.connect(_on_anahtar_area_exited)

	_anahtar_mesh = Node3D.new()
	_anahtar_mesh.name = "AnahtarMesh"
	_anahtar_mesh.position = CAMI_MERKEZ + Vector3(2.1, 0.14, 3.8)
	_anahtar_mesh.visible = false
	add_child(_anahtar_mesh)

	var key_ring := MeshInstance3D.new()
	var tr := TorusMesh.new()
	tr.inner_radius = 0.045
	tr.outer_radius = 0.075
	key_ring.mesh = tr
	key_ring.material_override = _mat_brass
	key_ring.position = Vector3(-0.08, 0.0, 0.0)
	_anahtar_mesh.add_child(key_ring)
	_add_box(_anahtar_mesh, "KeyShaft", Vector3(0.06, 0.0, 0.0), Vector3(0.22, 0.025, 0.028), _mat_brass, false)
	_add_box(_anahtar_mesh, "KeyTooth1", Vector3(0.14, 0.0, 0.035), Vector3(0.03, 0.025, 0.05), _mat_brass, false)
	_add_box(_anahtar_mesh, "KeyTooth2", Vector3(0.09, 0.0, 0.035), Vector3(0.03, 0.025, 0.045), _mat_brass, false)

	_anahtar_light = OmniLight3D.new()
	_anahtar_light.position = CAMI_MERKEZ + Vector3(2.1, 0.55, 3.8)
	_anahtar_light.light_color = Color(1.0, 0.80, 0.38)
	_anahtar_light.light_energy = 0.80
	_anahtar_light.omni_range = 3.0
	_anahtar_light.visible = false
	add_child(_anahtar_light)

	# 4. YatakArea (ev içindeki yatak yanı)
	_yatak_area = _make_trigger_area("YatakArea", EV_MERKEZ + Vector3(-1.2, 1.0, 0.0), Vector3(2.8, 2.0, 2.6))
	_yatak_area.body_entered.connect(_on_yatak_area_entered)
	_yatak_area.body_exited.connect(_on_yatak_area_exited)

	# 5. CamiCikisNoktasi (bayılınca cami önü, Güney-Batı orman patikasına bakan)
	var exit_pos: Vector3 = CAMI_MERKEZ + Vector3(0.0, 0.1, 9.6)
	var look_back_dir: Vector3 = (Vector3(14.0, 0.1, -32.0) - exit_pos).normalized()
	_cami_cikis_noktasi = Marker3D.new()
	_cami_cikis_noktasi.name = "CamiCikisNoktasi"
	_cami_cikis_noktasi.position = exit_pos
	_cami_cikis_noktasi.rotation = Vector3(0.0, atan2(-look_back_dir.x, -look_back_dir.z), 0.0)
	add_child(_cami_cikis_noktasi)

	# 6. LabirentDogusNoktasi
	_labirent_dogus_noktasi = Marker3D.new()
	_labirent_dogus_noktasi.name = "LabirentDogusNoktasi"
	_labirent_dogus_noktasi.position = Vector3(0.0, 0.1, 28.0)
	add_child(_labirent_dogus_noktasi)


# ==============================================================================
# SES AKIŞLARI, LENS SHADER VE SİNEMATİK ALTYAZI UI
# ==============================================================================
func _build_audio_streams() -> void:
	_tekbir_stream = _make_tone_wav(1.5, 138.0, 118.0, 0.34)
	_selam_stream = _make_tone_wav(1.6, 152.0, 126.0, 0.30)
	_anahtar_stream = _make_key_wav(0.32)
	_kilitli_stream = _make_locked_wav(0.24)

	var real_whisper: AudioStream = GameConfig.load_audio_stream("res://whisper.ogg")
	_fisilti_stream = real_whisper if real_whisper != null else _make_whisper_wav(3.4)

	var real_scare: AudioStream = GameConfig.load_audio_stream("res://catch_scream.ogg")
	_jumpscare_stream = real_scare if real_scare != null else _make_scream_wav(0.95)

	var real_door: AudioStream = GameConfig.load_audio_stream("res://door_open.mp3")
	_kapi_stream = real_door if real_door != null else _make_door_creak_wav(0.95)

	# 3 farklı gıcırtılı orman karga ötüşü ("Gaaak!")
	_crow_streams.append(_make_crow_caw_wav(2, 0))
	_crow_streams.append(_make_crow_caw_wav(3, 1))
	_crow_streams.append(_make_crow_caw_wav(2, 2))


func _build_audio_players_and_ui() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	add_child(_sfx_player)

	_fisilti_player = AudioStreamPlayer3D.new()
	_fisilti_player.name = "FisiltiPlayer3D"
	_fisilti_player.max_distance = 16.0
	_fisilti_player.volume_db = 2.5
	add_child(_fisilti_player)

	_ambient_player = AudioStreamPlayer.new()
	var amb_s: AudioStream = GameConfig.load_audio_stream("res://ambient_bgm.ogg")
	if amb_s is AudioStreamOggVorbis:
		(amb_s as AudioStreamOggVorbis).loop = true
	if amb_s != null:
		_ambient_player.stream = amb_s
		_ambient_player.volume_db = -12.0
		add_child(_ambient_player)
		_ambient_player.play()

	# Gece orman rüzgarı uğultusu
	_forest_wind_player = AudioStreamPlayer.new()
	var wind_wav := _make_forest_wind_wav(6.0)
	wind_wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wind_wav.loop_begin = 0
	wind_wav.loop_end = int(6.0 * 22050)
	_forest_wind_player.stream = wind_wav
	_forest_wind_player.volume_db = -14.5
	add_child(_forest_wind_player)
	_forest_wind_player.play()

	# UI Layer
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "PrologueUI"
	_ui_layer.layer = 10
	add_child(_ui_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_layer.add_child(root)

	# Photorealistic Optical Lens / 35mm Film Grain & Vignette Shader
	var lens_fx := ColorRect.new()
	lens_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	lens_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 d = uv - vec2(0.5);
	float r2 = dot(d, d);
	vec2 ca = d * r2 * 0.0045;
	float cr = texture(screen_tex, clamp(uv + ca, vec2(0.001), vec2(0.999))).r;
	float cg = texture(screen_tex, uv).g;
	float cb = texture(screen_tex, clamp(uv - ca, vec2(0.001), vec2(0.999))).b;
	vec3 col = vec3(cr, cg, cb);
	float grain = (hash12(uv * vec2(1280.0, 720.0) + fract(TIME * 37.0) * 97.0) - 0.5) * 0.042;
	float vig = smoothstep(0.18, 0.92, r2 * 1.45);
	col = clamp(col + grain, vec3(0.0), vec3(1.0));
	col *= (1.0 - vig * 0.42);
	COLOR = vec4(col, 1.0);
}
"""
	var smat := ShaderMaterial.new()
	smat.shader = sh
	lens_fx.material = smat
	root.add_child(lens_fx)

	# Jumpscare image + red flash
	_jumpscare_rect = TextureRect.new()
	_jumpscare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jumpscare_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_jumpscare_rect.texture = GameConfig.load_texture_2d("res://jumpscare.jpg")
	_jumpscare_rect.visible = false
	_jumpscare_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_jumpscare_rect)

	_jumpscare_flash = ColorRect.new()
	_jumpscare_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_flash.color = Color(0.84, 0.02, 0.02, 0.0)
	_jumpscare_flash.visible = false
	_jumpscare_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_jumpscare_flash)

	# Subtle neutral reticle
	var ret := ColorRect.new()
	ret.size = Vector2(3, 3)
	ret.color = Color(0.85, 0.85, 0.88, 0.24)
	ret.set_anchors_preset(Control.PRESET_CENTER)
	ret.offset_left = -1.5
	ret.offset_top = -1.5
	ret.offset_right = 1.5
	ret.offset_bottom = 1.5
	ret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(ret)

	# Interact Prompt
	_etkilesim_panel = PanelContainer.new()
	_etkilesim_panel.visible = false
	_etkilesim_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_etkilesim_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_etkilesim_panel.offset_left = -165
	_etkilesim_panel.offset_right = 165
	_etkilesim_panel.offset_top = -148
	_etkilesim_panel.offset_bottom = -112
	_etkilesim_panel.add_theme_stylebox_override("panel", _make_box(Color(0.02, 0.03, 0.028, 0.86), Color(0.32, 0.66, 0.48), 3, 12, 6))
	root.add_child(_etkilesim_panel)

	_etkilesim_label = Label.new()
	_etkilesim_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _ui_font != null:
		_etkilesim_label.add_theme_font_override("font", _ui_font)
	_etkilesim_label.add_theme_font_size_override("font_size", 15)
	_etkilesim_label.add_theme_color_override("font_color", Color(0.80, 0.94, 0.84))
	_etkilesim_panel.add_child(_etkilesim_label)

	# AltyaziLabel (Kenarsız sinematik şeffaf şerit + sıcak fildişi/kehribar renk)
	_altyazi_panel = PanelContainer.new()
	_altyazi_panel.visible = false
	_altyazi_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_altyazi_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_altyazi_panel.offset_left = -430
	_altyazi_panel.offset_right = 430
	_altyazi_panel.offset_top = -94
	_altyazi_panel.offset_bottom = -24
	_altyazi_panel.add_theme_stylebox_override("panel", _make_box(Color(0.0, 0.0, 0.0, 0.36), Color(0.0, 0.0, 0.0, 0.0), 0, 24, 10))
	root.add_child(_altyazi_panel)

	_altyazi_label = Label.new()
	_altyazi_label.name = "AltyaziLabel"
	_altyazi_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_altyazi_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_altyazi_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if _ui_font != null:
		_altyazi_label.add_theme_font_override("font", _ui_font)
	_altyazi_label.add_theme_font_size_override("font_size", 18)
	_altyazi_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	_altyazi_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_altyazi_label.add_theme_constant_override("shadow_offset_x", 1)
	_altyazi_label.add_theme_constant_override("shadow_offset_y", 2)
	_altyazi_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_altyazi_label.add_theme_constant_override("outline_size", 3)
	_altyazi_panel.add_child(_altyazi_label)

	# KararmaRect
	_kararma_rect = ColorRect.new()
	_kararma_rect.name = "KararmaRect"
	_kararma_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_kararma_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_kararma_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_kararma_rect)

	# Pause Overlay
	_pause_overlay = ColorRect.new()
	_pause_overlay.visible = false
	_pause_overlay.color = Color(0.0, 0.0, 0.0, 0.78)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_pause_overlay)

	var pc := CenterContainer.new()
	pc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(pc)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 14)
	pc.add_child(pv)

	var pt := Label.new()
	pt.text = "DURAKLATILDI"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _display_font != null:
		pt.add_theme_font_override("font", _display_font)
	pt.add_theme_font_size_override("font_size", 36)
	pt.add_theme_color_override("font_color", Color(0.76, 0.14, 0.12))
	pv.add_child(pt)

	var resume_btn := Button.new()
	resume_btn.text = "DEVAM ET"
	resume_btn.custom_minimum_size = Vector2(240, 44)
	resume_btn.focus_mode = Control.FOCUS_NONE
	if _display_font != null:
		resume_btn.add_theme_font_override("font", _display_font)
	resume_btn.add_theme_font_size_override("font_size", 17)
	resume_btn.pressed.connect(func():
		get_tree().paused = false
		_pause_overlay.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	)
	pv.add_child(resume_btn)

	var menu_btn := Button.new()
	menu_btn.text = "ANA MENÜYE DÖN"
	menu_btn.custom_minimum_size = Vector2(240, 44)
	menu_btn.focus_mode = Control.FOCUS_NONE
	if _display_font != null:
		menu_btn.add_theme_font_override("font", _display_font)
	menu_btn.add_theme_font_size_override("font_size", 17)
	menu_btn.pressed.connect(func():
		get_tree().paused = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().change_scene_to_file("res://menu.tscn")
	)
	pv.add_child(menu_btn)


func _make_box(bg: Color, border: Color, left_w: int, pad_x: int, pad_y: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = left_w
	sb.border_width_top = 1 if left_w > 0 else 0
	sb.border_width_right = 1 if left_w > 0 else 0
	sb.border_width_bottom = 1 if left_w > 0 else 0
	sb.set_corner_radius_all(2 if left_w == 0 else 0)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


# ==============================================================================
# PROSEDÜREL SESLER (Karga Ötüşü, Orman Rüzgarı & Hikaye Sesleri)
# ==============================================================================
func _pack_wav(data: PackedByteArray, sr: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav


func _make_crow_caw_wav(caw_count: int, seed_offset: int) -> AudioStreamWAV:
	var sr: int = 22050
	var single_dur: float = 0.44
	var gap_dur: float = 0.24
	var total_dur: float = float(caw_count) * single_dur + float(maxi(caw_count - 1, 0)) * gap_dur
	var n: int = int(sr * total_dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 + seed_offset * 97
	var bp1: float = 0.0
	var bp2: float = 0.0

	for i in range(n):
		var t: float = float(i) / float(sr)
		var slot_dur: float = single_dur + gap_dur
		var local_t: float = fmod(t, slot_dur)
		var sample: float = 0.0
		if local_t < single_dur:
			var u: float = local_t / single_dur
			var env: float = sin(PI * clampf(u, 0.0, 1.0)) * (1.0 - 0.18 * u)
			var base_f: float = lerpf(420.0 + float(seed_offset) * 18.0, 315.0, pow(u, 0.8))
			var pulse_ph: float = fmod(local_t * base_f, 1.0)
			var glottal: float = (1.0 - pulse_ph * 1.8)
			var rasp: float = glottal * 0.65 + rng.randf_range(-0.42, 0.42)
			# Karga gırtlak rezonansları (~850Hz ve ~1420Hz bant geçiş simülasyonu)
			bp1 = lerpf(bp1, rasp * sin(TAU * 860.0 * t + sin(TAU * 42.0 * t) * 0.5), 0.35)
			bp2 = lerpf(bp2, rasp * sin(TAU * 1420.0 * t), 0.25)
			sample = tanh((rasp * 0.38 + bp1 * 0.95 + bp2 * 0.72) * 1.85) * env * 0.56
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_forest_wind_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8821
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var gust: float = 0.52 + 0.32 * sin(TAU * (1.0 / dur) * t) + 0.16 * sin(TAU * (3.0 / dur) * t + 0.9)
		var wn: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, wn, 0.045)
		lp2 = lerpf(lp2, lp1, 0.065)
		var w: float = (lp2 * 0.85 + lp1 * 0.22) * gust * 0.46
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_tone_wav(dur: float, f1: float, f2: float, amp: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = sin(PI * clampf(t / dur, 0.0, 1.0))
		var freq: float = lerpf(f1, f2, t / dur)
		var w: float = (sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 1.5 * t) * 0.25) * env * amp
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_whisper_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(t / 0.35, 1.0) * minf((dur - t) / 0.45, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(TAU * 2.2 * t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.30)
		data.encode_s16(i * 2, int(clampf(lp * pulse * env * 0.48, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_scream_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(t / 0.015, 1.0) * exp(-t * 1.9)
		var raw: float = sin(TAU * lerpf(980.0, 420.0, t / dur) * t) * 0.55 + rng.randf_range(-0.45, 0.45)
		data.encode_s16(i * 2, int(clampf(tanh(raw * 2.1) * env, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_key_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = exp(-t * 15.0)
		var w: float = (sin(TAU * 2450.0 * t) + sin(TAU * 3720.0 * t) * 0.6) * env * 0.32
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_locked_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var hit: float = exp(-t * 42.0) + exp(-maxf(0.0, t - 0.09) * 38.0) * (1.0 if t >= 0.09 else 0.0)
		var w: float = sin(TAU * 135.0 * t) * hit * 0.45
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)


func _make_door_creak_wav(dur: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = sin(PI * (t / dur))
		var creak: float = sin(TAU * lerpf(210.0, 340.0, t / dur) * t) * sin(TAU * 24.0 * t)
		data.encode_s16(i * 2, int(clampf(creak * env * 0.45, -1.0, 1.0) * 32767.0))
	return _pack_wav(data, sr)
