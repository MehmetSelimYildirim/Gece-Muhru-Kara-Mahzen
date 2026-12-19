extends Node
class_name OyunAkisi

## Başlangıçtan labirentte uyanmaya kadar tüm hikaye akışını, altyazıları,
## 3D fısıltıyı, ışık titremesini, jumpscare/bayılma ve kapı/anahtar/yatak sekanslarını yönetir.

enum HikayeAsamasi {
	KOY_YOLU,
	NAMAZ_CALIYOR,
	KORKU_BAKMA_BEKLENIYOR,
	JUMPSCARE_BAYILMA,
	EVE_DONUS_VE_ANAHTAR,
	EV_ICI_YATAK_BEKLEME,
	LABIRENTTE_UYANIS
}

@export_group("Ses Dosyaları (Boş bırakılırsa otomatik geçici ses üretilir)")
@export var tekbir_sesi: AudioStream
@export var fisilti_sesi: AudioStream
@export var selam_sesi: AudioStream
@export var jumpscare_sesi: AudioStream
@export var anahtar_sesi: AudioStream
@export var kapi_acma_sesi: AudioStream

@export_group("Oyuncu FPS Kontrolleri")
@export var yerlesik_fps_kontrolu: bool = true
@export var yurume_hizi: float = 3.6
@export var fare_hassasiyeti: float = 0.0022

var _player: CharacterBody3D
var _camera: Camera3D
var _namaz_area: Area3D
var _cemaat: Node3D
var _korku_varligi: Node3D
var _ev_kapisi_area: Area3D
var _ev_kapisi_mesh: Node3D
var _anahtar_area: Area3D
var _anahtar_mesh: Node3D
var _yatak_area: Area3D
var _labirent_noktasi: Node3D
var _cami_cikis_noktasi: Node3D
var _sfx_player: AudioStreamPlayer
var _fisilti_player: AudioStreamPlayer3D
var _kararma_rect: ColorRect
var _altyazi_label: Label
var _etkilesim_label: Label

var _asama: HikayeAsamasi = HikayeAsamasi.KOY_YOLU
var _oyuncu_kilitli: bool = false
var _namaz_yapildi: bool = false
var _anahtar_alindi: bool = false
var _ev_kapisi_acildi: bool = false
var _yok_anahtar_uyarisi_verildi: bool = false

var _namaz_icinde: bool = false
var _anahtar_icinde: bool = false
var _ev_kapi_icinde: bool = false
var _yatak_icinde: bool = false

var _fisilti_aktif: bool = false
var _fisilti_aci: float = 0.0
var _altyazi_tween: Tween
var _yaw: float = 0.0
var _pitch: float = 0.0
var _flicker_zaman: float = 0.0
var _flicker_noise := FastNoiseLite.new()
var _titreyen_isiklar: Array[Light3D] = []


func _ready() -> void:
	_flicker_noise.seed = 404
	_flicker_noise.frequency = 3.8
	_dugumu_bagla()
	_hazirla_sesler()

	if _korku_varligi != null:
		_korku_varligi.visible = false
	if _kararma_rect != null:
		_kararma_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	if _player != null:
		_yaw = _player.rotation.y
	if _camera != null:
		_pitch = _camera.rotation.x

	if yerlesik_fps_kontrolu and _player != null and _player.get_script() == null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	# Açılış kararmasını aç ve başlangıç iç sesini yaz
	_kararma_gecis(0.0, 1.1)
	await get_tree().create_timer(0.45).timeout
	_altyazi_goster("Şu yatsıyı da kıldırayım da evimde rahat rahat uyuyayım... Bugün çok yoruldum.", 5.8)


func _dugumu_bagla() -> void:
	var root: Node = get_tree().current_scene if get_tree().current_scene != null else get_parent()
	if root == null:
		return

	_player = _bul_ad(root, "Player") as CharacterBody3D
	if _player != null:
		_camera = _bul_tip(_player, &"Camera3D") as Camera3D
	_namaz_area = _bul_ad(root, "NamazArea") as Area3D
	_cemaat = _bul_ad(root, "Cemaat") as Node3D
	_korku_varligi = _bul_ad(root, "KorkuVarligi") as Node3D
	_ev_kapisi_area = _bul_ad(root, "EvKapisiArea") as Area3D
	_ev_kapisi_mesh = _bul_ad(root, "EvKapisiMesh") as Node3D
	_anahtar_area = _bul_ad(root, "AnahtarArea") as Area3D
	_anahtar_mesh = _bul_ad(root, "AnahtarMesh") as Node3D
	_yatak_area = _bul_ad(root, "YatakArea") as Area3D
	_labirent_noktasi = _bul_ad(root, "LabirentDogusNoktasi") as Node3D
	_cami_cikis_noktasi = _bul_ad(root, "CamiCikisNoktasi") as Node3D
	_sfx_player = _bul_ad(root, "SfxPlayer") as AudioStreamPlayer
	_fisilti_player = _bul_ad(root, "FisiltiPlayer3D") as AudioStreamPlayer3D
	_kararma_rect = _bul_ad(root, "KararmaRect") as ColorRect
	_altyazi_label = _bul_ad(root, "AltyaziLabel") as Label
	_etkilesim_label = _bul_ad(root, "EtkilesimLabel") as Label

	_topla_isiklar(root)

	if _namaz_area != null:
		_namaz_area.body_entered.connect(_on_namaz_area_entered)
		_namaz_area.body_exited.connect(_on_namaz_area_exited)
	if _ev_kapisi_area != null:
		_ev_kapisi_area.body_entered.connect(_on_ev_kapisi_entered)
		_ev_kapisi_area.body_exited.connect(_on_ev_kapisi_exited)
	if _anahtar_area != null:
		_anahtar_area.body_entered.connect(_on_anahtar_area_entered)
		_anahtar_area.body_exited.connect(_on_anahtar_area_exited)
	if _yatak_area != null:
		_yatak_area.body_entered.connect(_on_yatak_area_entered)
		_yatak_area.body_exited.connect(_on_yatak_area_exited)


func _bul_ad(node: Node, hedef: String) -> Node:
	if node.name == hedef:
		return node
	for c in node.get_children():
		var h: Node = _bul_ad(c, hedef)
		if h != null:
			return h
	return null


func _bul_tip(node: Node, tip_adi: StringName) -> Node:
	if node.is_class(tip_adi):
		return node
	for c in node.get_children():
		var h: Node = _bul_tip(c, tip_adi)
		if h != null:
			return h
	return null


func _topla_isiklar(node: Node) -> void:
	if node is OmniLight3D or node is SpotLight3D:
		var l: Light3D = node as Light3D
		l.shadow_enabled = true
		if not l.has_meta("base_energy"):
			l.set_meta("base_energy", l.light_energy)
		_titreyen_isiklar.append(l)
	for c in node.get_children():
		_topla_isiklar(c)


func _carpisma_kapat_recursive(node: Node) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).set_deferred("disabled", true)
	for c in node.get_children():
		_carpisma_kapat_recursive(c)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		if yerlesik_fps_kontrolu and _player != null and _player.get_script() == null and not _oyuncu_kilitli:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and not _oyuncu_kilitli:
		if yerlesik_fps_kontrolu and _player != null and _player.get_script() == null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			_yaw -= event.relative.x * fare_hassasiyeti
			_pitch = clampf(_pitch - event.relative.y * fare_hassasiyeti, deg_to_rad(-82.0), deg_to_rad(82.0))
			_player.rotation.y = _yaw
			if _camera != null:
				_camera.rotation.x = _pitch

	if event is InputEventKey and event.pressed and not event.echo and not _oyuncu_kilitli:
		if event.keycode == KEY_E:
			_e_tusu_islem()
		elif event.keycode == KEY_ESCAPE and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	if yerlesik_fps_kontrolu and _player != null and _player.get_script() == null:
		if _oyuncu_kilitli:
			_player.velocity = Vector3.ZERO
		else:
			if not _player.is_on_floor():
				_player.velocity.y -= 9.8 * delta
			else:
				_player.velocity.y = 0.0

			var input_vec := Vector2.ZERO
			if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
				input_vec.y -= 1.0
			if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
				input_vec.y += 1.0
			if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
				input_vec.x -= 1.0
			if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
				input_vec.x += 1.0
			if input_vec.length() > 1.0:
				input_vec = input_vec.normalized()

			var dir: Vector3 = (_player.global_transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)).normalized()
			_player.velocity.x = dir.x * yurume_hizi
			_player.velocity.z = dir.z * yurume_hizi
			_player.move_and_slide()


func _process(delta: float) -> void:
	_isik_titremesi_guncelle(delta)
	_fisilti_konumu_guncelle(delta)
	_etkilesim_ipucu_guncelle()

	if _asama == HikayeAsamasi.KORKU_BAKMA_BEKLENIYOR and not _oyuncu_kilitli:
		_korku_bakis_kontrol()


func _isik_titremesi_guncelle(delta: float) -> void:
	_flicker_zaman += delta
	for i in range(_titreyen_isiklar.size()):
		var l: Light3D = _titreyen_isiklar[i]
		if not is_instance_valid(l):
			continue
		var baz: float = float(l.get_meta("base_energy", 1.0))
		var n: float = _flicker_noise.get_noise_1d(_flicker_zaman * 7.5 + float(i) * 19.3)
		var titreme: float = 1.0 + n * 0.14
		l.light_energy = maxf(0.05, baz * titreme)


func _fisilti_konumu_guncelle(delta: float) -> void:
	if not _fisilti_aktif or _fisilti_player == null or _player == null:
		return
	_fisilti_aci += delta * TAU * 0.48
	var merkez: Vector3 = _player.global_position + Vector3(0.0, 1.55, 0.0)
	_fisilti_player.global_position = merkez + Vector3(cos(_fisilti_aci) * 2.1, sin(_fisilti_aci * 1.7) * 0.15, sin(_fisilti_aci) * 2.1)


func _etkilesim_ipucu_guncelle() -> void:
	if _etkilesim_label == null:
		return
	if _oyuncu_kilitli:
		_etkilesim_label.visible = false
		return

	var metin: String = ""
	if _namaz_icinde and not _namaz_yapildi and _asama == HikayeAsamasi.KOY_YOLU:
		metin = "[E] Namaza Dur"
	elif _anahtar_icinde and not _anahtar_alindi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		metin = "[E] Evin Anahtarını Al"
	elif _ev_kapi_icinde and _anahtar_alindi and not _ev_kapisi_acildi:
		metin = "[E] Kapıyı Aç"
	elif _yatak_icinde and _asama == HikayeAsamasi.EV_ICI_YATAK_BEKLEME:
		metin = "[E] Yatağa Yat"

	_etkilesim_label.text = metin
	_etkilesim_label.visible = not metin.is_empty()


func _e_tusu_islem() -> void:
	if _namaz_icinde and not _namaz_yapildi and _asama == HikayeAsamasi.KOY_YOLU:
		_namaz_sekansini_baslat()
	elif _anahtar_icinde and not _anahtar_alindi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		_anahtari_al()
	elif _ev_kapi_icinde and not _ev_kapisi_acildi and _asama == HikayeAsamasi.EVE_DONUS_VE_ANAHTAR:
		if _anahtar_alindi:
			_ev_kapisini_ac()
		else:
			_anahtar_yok_uyarisi()
	elif _yatak_icinde and _asama == HikayeAsamasi.EV_ICI_YATAK_BEKLEME:
		_yatak_ve_labirent_sekansi()


func _oyuncu_kilidi_ayarla(kilitli: bool) -> void:
	_oyuncu_kilitli = kilitli
	if _player != null:
		if _player.has_method("set_controls_locked"):
			_player.call("set_controls_locked", kilitli)
		elif _player.has_method("set_movement_locked"):
			_player.call("set_movement_locked", kilitli)
		else:
			for prop_name in ["controls_locked", "movement_locked", "locked", "can_move"]:
				for p in _player.get_property_list():
					if String(p.get("name", "")) == prop_name:
						_player.set(prop_name, (not kilitli) if prop_name == "can_move" else kilitli)


func _namaz_sekansini_baslat() -> void:
	_namaz_yapildi = true
	_asama = HikayeAsamasi.NAMAZ_CALIYOR
	_oyuncu_kilidi_ayarla(true)
	if _etkilesim_label != null:
		_etkilesim_label.visible = false

	# 1. Tekbir sesi
	await _sfx_cal_ve_bekle(tekbir_sesi, 2.0)

	# 2. Etrafta dönen 3D fısıltı + altyazı
	_altyazi_goster("Neler oluyor... Arkamda kim var?", 3.6)
	_fisilti_aktif = true
	if _fisilti_player != null:
		_fisilti_player.stream = fisilti_sesi
		_fisilti_player.play()
	await get_tree().create_timer(3.4).timeout
	_fisilti_aktif = false
	if _fisilti_player != null and _fisilti_player.playing:
		_fisilti_player.stop()

	# 3. Selam sesi
	await _sfx_cal_ve_bekle(selam_sesi, 2.0)

	# 4. Selam bitince cemaat kaybolur, korku varlığı oyuncunun arkasında belirir
	if _cemaat != null:
		_cemaat.hide()
		_carpisma_kapat_recursive(_cemaat)
	if _korku_varligi != null and _player != null:
		var ileri: Vector3 = -_player.global_transform.basis.z
		if _camera != null:
			ileri = -_camera.global_transform.basis.z
		ileri.y = 0.0
		if ileri.length() < 0.01:
			ileri = Vector3(0.0, 0.0, -1.0)
		ileri = ileri.normalized()

		var arka_konum: Vector3 = _player.global_position - ileri * 2.35
		arka_konum.y = _player.global_position.y
		_korku_varligi.global_position = arka_konum
		_korku_varligi.look_at(Vector3(_player.global_position.x, arka_konum.y, _player.global_position.z), Vector3.UP)
		_korku_varligi.show()

	_asama = HikayeAsamasi.KORKU_BAKMA_BEKLENIYOR
	_oyuncu_kilidi_ayarla(false)


func _korku_bakis_kontrol() -> void:
	if _camera == null or _korku_varligi == null or not _korku_varligi.visible:
		return
	var bakis_yonu: Vector3 = (-_camera.global_transform.basis.z).normalized()
	var varlik_hedef: Vector3 = _korku_varligi.global_position + Vector3(0.0, 1.45, 0.0)
	var fark: Vector3 = varlik_hedef - _camera.global_position
	var mesafe: float = fark.length()
	if mesafe > 14.0 or mesafe < 0.15:
		return
	var aci_benzerligi: float = bakis_yonu.dot(fark.normalized())
	if aci_benzerligi >= 0.72:
		_jumpscare_ve_bayilma()


func _jumpscare_ve_bayilma() -> void:
	_asama = HikayeAsamasi.JUMPSCARE_BAYILMA
	_oyuncu_kilidi_ayarla(true)

	if _sfx_player != null and jumpscare_sesi != null:
		_sfx_player.stream = jumpscare_sesi
		_sfx_player.play()

	# Kısa şok ve kararma
	await get_tree().create_timer(0.45).timeout
	await _kararma_gecis(1.0, 0.35)

	if _korku_varligi != null:
		_korku_varligi.hide()

	# Cami çıkış/ön noktasına ışınla
	if _player != null:
		if _cami_cikis_noktasi != null:
			_player.global_position = _cami_cikis_noktasi.global_position
			_player.rotation.y = _cami_cikis_noktasi.rotation.y
			_yaw = _player.rotation.y
		else:
			_player.global_position += Vector3(0.0, 0.0, 5.5)
		if _camera != null:
			_pitch = 0.0
			_camera.rotation.x = 0.0

	await get_tree().create_timer(0.85).timeout
	await _kararma_gecis(0.0, 1.35)

	_asama = HikayeAsamasi.EVE_DONUS_VE_ANAHTAR
	_oyuncu_kilidi_ayarla(false)
	_altyazi_goster("Bismillah... O da neydi öyle? Hemen eve gitmem lazım.", 5.0)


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
	if _yok_anahtar_uyarisi_verildi:
		_altyazi_goster("Eyvah, evin anahtarını camide düşürmüşüm... Geri dönüp almam gerek.", 4.6)
		return
	_yok_anahtar_uyarisi_verildi = true
	_altyazi_goster("Eyvah, evin anahtarını camide düşürmüşüm... Geri dönüp almam gerek.", 5.0)


func _anahtari_al() -> void:
	_anahtar_alindi = true
	if _anahtar_mesh != null:
		_anahtar_mesh.hide()
	if _sfx_player != null and anahtar_sesi != null:
		_sfx_player.stream = anahtar_sesi
		_sfx_player.play()
	_altyazi_goster("Anahtarı buldum, hemen eve döneyim.", 4.5)


func _ev_kapisini_ac() -> void:
	_ev_kapisi_acildi = true
	_asama = HikayeAsamasi.EV_ICI_YATAK_BEKLEME
	if _sfx_player != null and kapi_acma_sesi != null:
		_sfx_player.stream = kapi_acma_sesi
		_sfx_player.play()

	if _ev_kapisi_mesh != null:
		# Kapı içinde çarpışma gövdesi varsa geçişe izin ver
		_kapi_carpisma_kapat(_ev_kapisi_mesh)
		var tw: Tween = create_tween()
		tw.set_ease(Tween.EASE_OUT)
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(_ev_kapisi_mesh, "rotation_degrees:y", _ev_kapisi_mesh.rotation_degrees.y + 92.0, 1.05)


func _kapi_carpisma_kapat(node: Node) -> void:
	if node is CollisionShape3D:
		(node as CollisionShape3D).disabled = true
	for c in node.get_children():
		_kapi_carpisma_kapat(c)


func _yatak_ve_labirent_sekansi() -> void:
	_asama = HikayeAsamasi.LABIRENTTE_UYANIS
	_oyuncu_kilidi_ayarla(true)
	if _etkilesim_label != null:
		_etkilesim_label.visible = false

	_altyazi_goster("Nihayet yatağıma kavuşabildim...", 2.8)
	await get_tree().create_timer(1.6).timeout
	await _kararma_gecis(1.0, 1.2)

	if _player != null and _labirent_noktasi != null:
		_player.global_position = _labirent_noktasi.global_position
		_player.rotation.y = _labirent_noktasi.rotation.y
		_yaw = _player.rotation.y
		if _camera != null:
			_pitch = 0.0
			_camera.rotation.x = 0.0

	await get_tree().create_timer(1.0).timeout
	await _kararma_gecis(0.0, 1.5)
	_oyuncu_kilidi_ayarla(false)
	_altyazi_goster("Burası da neresi?! Ben kendi yatağımda uyumuştum...", 5.5)


func _kararma_gecis(hedef_alpha: float, sure: float) -> void:
	if _kararma_rect == null:
		await get_tree().create_timer(sure).timeout
		return
	var tw: Tween = create_tween()
	tw.tween_property(_kararma_rect, "color:a", hedef_alpha, sure)
	await tw.finished


func _altyazi_goster(metin: String, sure: float = 4.5) -> void:
	if _altyazi_label == null:
		return
	if _altyazi_tween != null and _altyazi_tween.is_valid():
		_altyazi_tween.kill()

	_altyazi_label.text = metin
	_altyazi_label.visible_ratio = 0.0
	_altyazi_label.modulate.a = 0.0

	var daktilo_sure: float = clampf(float(metin.length()) * 0.032, 0.7, 2.2)
	_altyazi_tween = create_tween()
	_altyazi_tween.set_parallel(true)
	_altyazi_tween.tween_property(_altyazi_label, "modulate:a", 1.0, 0.35)
	_altyazi_tween.tween_property(_altyazi_label, "visible_ratio", 1.0, daktilo_sure)
	_altyazi_tween.chain()
	_altyazi_tween.tween_interval(sure)
	_altyazi_tween.tween_property(_altyazi_label, "modulate:a", 0.0, 0.65)


func _sfx_cal_ve_bekle(stream: AudioStream, varsayilan_sure: float) -> void:
	if _sfx_player != null and stream != null:
		_sfx_player.stream = stream
		_sfx_player.play()
		var s_sure: float = stream.get_length()
		await get_tree().create_timer(maxf(s_sure, 0.4)).timeout
	else:
		await get_tree().create_timer(varsayilan_sure).timeout


func _hazirla_sesler() -> void:
	# Editörden ses dosyası verilmediyse prosedürel yedek ses üret
	if tekbir_sesi == null:
		tekbir_sesi = _uret_ton_wav(1.4, 145.0, 125.0, 0.35)
	if fisilti_sesi == null:
		fisilti_sesi = _uret_fisilti_wav(3.4)
	if selam_sesi == null:
		selam_sesi = _uret_ton_wav(1.5, 160.0, 130.0, 0.30)
	if jumpscare_sesi == null:
		jumpscare_sesi = _uret_jumpscare_wav(1.0)
	if anahtar_sesi == null:
		anahtar_sesi = _uret_anahtar_wav(0.28)
	if kapi_acma_sesi == null:
		kapi_acma_sesi = _uret_gici_kapi_wav(0.9)


func _uret_ton_wav(sure: float, f1: float, f2: float, genlik: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * sure)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = sin(PI * clampf(t / sure, 0.0, 1.0))
		var freq: float = lerpf(f1, f2, t / sure)
		var w: float = (sin(TAU * freq * t) * 0.65 + sin(TAU * freq * 1.5 * t) * 0.25) * env * genlik
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _wav_paketle(data, sr)


func _uret_fisilti_wav(sure: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * sure)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(t / 0.35, 1.0) * minf((sure - t) / 0.45, 1.0)
		var pulse: float = 0.5 + 0.5 * sin(TAU * 2.2 * t)
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), 0.32)
		var s: float = lp * pulse * env * 0.48
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav_paketle(data, sr)


func _uret_jumpscare_wav(sure: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * sure)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 666
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(t / 0.015, 1.0) * exp(-t * 1.8)
		var ciglik: float = sin(TAU * lerpf(980.0, 420.0, t / sure) * t) * 0.55 + rng.randf_range(-0.45, 0.45)
		var s: float = tanh(ciglik * 2.2) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _wav_paketle(data, sr)


func _uret_anahtar_wav(sure: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * sure)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = exp(-t * 16.0)
		var w: float = (sin(TAU * 2420.0 * t) + sin(TAU * 3680.0 * t) * 0.6) * env * 0.32
		data.encode_s16(i * 2, int(clampf(w, -1.0, 1.0) * 32767.0))
	return _wav_paketle(data, sr)


func _uret_gici_kapi_wav(sure: float) -> AudioStreamWAV:
	var sr: int = 22050
	var n: int = int(sr * sure)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = sin(PI * (t / sure))
		var creak: float = sin(TAU * lerpf(210.0, 340.0, t / sure) * t) * sin(TAU * 24.0 * t)
		data.encode_s16(i * 2, int(clampf(creak * env * 0.45, -1.0, 1.0) * 32767.0))
	return _wav_paketle(data, sr)


func _wav_paketle(data: PackedByteArray, sr: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.data = data
	return wav
