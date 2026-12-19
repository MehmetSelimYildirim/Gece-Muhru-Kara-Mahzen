extends Node

var total_scrolls: int = 5
var found_scrolls: int = 0
var exit_unlocked: bool = false

var _player: CharacterBody3D
var _monster: CharacterBody3D
var _village: Node3D
var _ui: CanvasLayer

var _chime_player: AudioStreamPlayer
var _noise_chime_player: AudioStreamPlayer
var _bat_player: AudioStreamPlayer
var _whisper_player: AudioStreamPlayer3D
var _bug_scare_player: AudioStreamPlayer
var _trap_dua_player: AudioStreamPlayer
var _heartbeat_player: AudioStreamPlayer
var _tension_player: AudioStreamPlayer
var _chase_music_player: AudioStreamPlayer
var _ambient_bgm_player: AudioStreamPlayer
var _distant_scream_player: AudioStreamPlayer3D
var _admin_dir_light: DirectionalLight3D

@export var stage_mode: String = "maze"

var _whisper_timer: float = 10.0
var _distant_scream_timer: float = 18.0
var _distant_scream_played: bool = false
var _heartbeat_timer: float = 0.0
var _chase_tween: Tween
var _ambient_bgm_tween: Tween
var _game_ended: bool = false
var _admin_buf: String = ""
var _god_mode: bool = false
var _bonus_twist_pending: bool = false
var _bonus_twist_resolved: bool = false
var _trap_scare_paused: bool = false
var _won_game: bool = false
var _pending_inspect_scroll: Node = null
var _inspect_audio: AudioStreamPlayer

const BONUS_SCROLL_SCENE := preload("res://scroll.tscn")
const PRAYER_ARABIC := [
	"بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ",
	"حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ",
	"لَا حَوْلَ وَلَا قُوَّةَ إِلَّا بِاللَّهِ",
	"رَبِّ يَسِّرْ وَلَا تُعَسِّرْ",
	"قُلْ أَعُوذُ بِرَبِّ النَّاسِ",
	"حَسْبِيَ اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ",
	"رَبَّنَا لَا تُؤَاخِذْنَا",
	"اللَّهُمَّ إِنِّي أَعُوذُ بِكَ",
	"رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً",
	"يَا حَفِيظُ احْفَظْنَا"
]
const SPELL_ARABIC := [
	"فَكُّ خَتْمِ الظُّلْمَةِ",
	"حَلُّ عُقْدَةِ الظِّلِّ",
	"طِلَسْمُ الْبِئْرِ الْأَعْمَى",
	"سِحْرُ الصَّمْتِ الْقَدِيمِ",
	"رُقْيَةُ الْقَمَرِ الْأَحْمَرِ",
	"نَقْشُ الرَّمَادِ",
	"خَرْقُ حِجَابِ اللَّيْلِ",
	"خَتْمُ الصَّدَى الْمُحَجَّرِ",
	"شُعْلَةُ الْفَتِيلِ الْأَبَدِيِّ",
	"بُطْلَانُ اللَّعْنَةِ الْأَخِيرَةِ"
]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	GameConfig.stop_menu_music()

	if get_parent().get_node_or_null("LibraryBuilder") != null:
		stage_mode = "library"
	GameConfig.current_stage = stage_mode
	if stage_mode == "library":
		GameConfig.last_stage_label = "Unutulan Arşiv"
		GameConfig.save_progress("library", GameConfig.diff_key)
	else:
		GameConfig.last_stage_label = "Kara Mahzen Koridorları"

	var d: Dictionary = GameConfig.get_diff()
	total_scrolls = int(d["notes"])

	_player = get_parent().get_node_or_null("Player") as CharacterBody3D
	_monster = get_parent().get_node_or_null("HorrorMonster") as CharacterBody3D
	_village = get_parent().get_node_or_null("VillageBuilder") as Node3D
	if _village == null:
		_village = get_parent().get_node_or_null("LibraryBuilder") as Node3D
	_ui = get_parent().get_node_or_null("UI") as CanvasLayer

	_build_all_audio()
	_connect_signals()

	if _ui:
		_ui.set_stage_mode(stage_mode)
		_ui.update_counter(0, total_scrolls)
		if stage_mode == "library":
			_ui.show_banner("[%s · KÜTÜPHANE] Sandık, çekmece, dolap ve masalarda %d kadim büyüyü bul!" % [d["label"], total_scrolls], 7200)
		elif GameConfig.woke_from_prologue:
			GameConfig.woke_from_prologue = false
			_ui.play_wake_from_black("Burası da neresi?! Ben kendi yatağımda uyumuştum...", 7.8)
			get_tree().create_timer(9.4).timeout.connect(func():
				if is_instance_valid(_ui) and not _game_ended:
					_ui.show_banner("[%s] Odalardaki sandık, çekmece, dolap ve yataklarda %d duayı bul..." % [d["label"], total_scrolls], 7000)
			)
		else:
			_ui.show_banner("[%s] Odalardaki sandık, çekmece, dolap ve yataklarda %d duayı bul..." % [d["label"], total_scrolls], 6800)


func _connect_signals() -> void:
	if _player:
		if _player.has_signal("closet_prompt_changed"):
			_player.closet_prompt_changed.connect(func(txt: String):
				if _ui and not _game_ended:
					_ui.set_interact_prompt(txt)
			)
		if _player.has_signal("entered_closet"):
			_player.entered_closet.connect(func(c_pos: Vector3):
				if _monster and _monster.has_method("on_player_entered_closet"):
					_monster.on_player_entered_closet(c_pos)
			)
		if _player.has_signal("banner_requested"):
			_player.banner_requested.connect(func(msg: String, dur: float):
				if _ui and not _game_ended:
					_ui.show_banner(msg, dur)
			)
		if _player.has_signal("stats_changed"):
			_player.stats_changed.connect(func(bat: float, stam: float, exh: bool):
				if _ui and not _game_ended:
					_ui.update_bars(bat, stam, exh)
			)

	if _monster:
		if _monster.has_signal("chase_state_changed"):
			_monster.chase_state_changed.connect(_on_monster_chase_changed)
		if _monster.has_signal("catch_grab_started"):
			_monster.catch_grab_started.connect(_on_monster_catch_grab_started)
		if _monster.has_signal("catch_strike_hit"):
			_monster.catch_strike_hit.connect(_on_monster_catch_strike_hit)
		if _monster.has_signal("caught_player"):
			_monster.caught_player.connect(_on_monster_caught_player)
		if _monster.has_signal("banner_requested"):
			_monster.banner_requested.connect(func(msg: String, dur: float):
				if _ui and not _game_ended:
					_ui.show_banner(msg, dur)
			)

	if _ui:
		if _ui.has_signal("resume_requested"):
			_ui.resume_requested.connect(_resume_game)
		if _ui.has_signal("replay_requested"):
			_ui.replay_requested.connect(_on_replay_requested)
		if _ui.has_signal("main_menu_requested"):
			_ui.main_menu_requested.connect(_on_main_menu_requested)
		if _ui.has_signal("transition_finished"):
			_ui.transition_finished.connect(_on_transition_to_next_stage)
		if _ui.has_signal("inspect_closed"):
			_ui.inspect_closed.connect(_on_inspect_closed)

	# Connect Scrolls (Inspect + Collect)
	var scrolls_node := get_parent().get_node_or_null("Scrolls")
	if scrolls_node:
		for child in scrolls_node.get_children():
			if child.has_signal("collected"):
				child.collected.connect(_on_scroll_collected)
			if child.has_signal("inspect_requested"):
				child.inspect_requested.connect(_on_scroll_inspect_requested)

	# Connect Creepy Pictures & Inspectable Books
	for pic in get_tree().get_nodes_in_group("horror_pictures"):
		if pic.has_signal("inspected"):
			pic.inspected.connect(_on_picture_inspected)

	# Connect Batteries & Traps & Exit Gate
	for bat in get_tree().get_nodes_in_group("batteries"):
		if bat.has_signal("collected"):
			bat.collected.connect(_on_battery_collected)

	for tr in get_tree().get_nodes_in_group("traps"):
		if tr.has_signal("triggered"):
			tr.triggered.connect(_on_trap_triggered)

	for ch in get_tree().get_nodes_in_group("chests"):
		if ch.has_signal("bug_jumped"):
			ch.bug_jumped.connect(_on_chest_bug_jumped)

	for dr in get_tree().get_nodes_in_group("drawers"):
		if dr.has_signal("bug_jumped"):
			dr.bug_jumped.connect(_on_chest_bug_jumped)

	for lc in get_tree().get_nodes_in_group("loot_cabinets"):
		if lc.has_signal("bug_jumped"):
			lc.bug_jumped.connect(_on_chest_bug_jumped)

	for dr_node in get_tree().get_nodes_in_group("room_doors"):
		if dr_node.has_signal("unlocked_and_opened"):
			dr_node.unlocked_and_opened.connect(_on_locked_door_unlocked)

	if _village and _village.get("exit_gate") != null:
		var gate: Node = _village.get("exit_gate")
		if gate.has_signal("escaped"):
			gate.escaped.connect(_on_player_escaped)


func _unhandled_input(event: InputEvent) -> void:
	if _game_ended or _trap_scare_paused:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if _ui and _ui.has_method("is_inspect_open") and bool(_ui.call("is_inspect_open")):
			return
		if event.is_action_pressed("pause"):
			if get_tree().paused:
				_resume_game()
			else:
				_pause_game()
			get_viewport().set_input_as_handled()
			return

		if event.keycode == KEY_K and _god_mode and not get_tree().paused:
			_on_player_escaped()
			return

		if event.unicode >= 65 and event.unicode <= 122:
			var ch := PackedByteArray([event.unicode]).get_string_from_ascii().to_lower()
			if ch.length() == 1 and ch >= "a" and ch <= "z":
				_admin_buf = (_admin_buf + ch).right(11)
				if _admin_buf == "memobabapro":
					_admin_buf = ""
					_god_mode = not _god_mode
					_apply_admin_lighting(_god_mode)
					if _player and _player.has_method("set_god_mode"):
						_player.call("set_god_mode", _god_mode)
					if _ui:
						_ui.call("show_banner", "ADMIN MODU AÇIK: ölümsüzsün, her yer aydınlık · K: oyunu bitir" if _god_mode else "Admin modu kapandı", 3200)


func _process(delta: float) -> void:
	if _game_ended or get_tree().paused:
		return

	# Proximity tension, heartbeat & periodic whisper.mp3
	var proximity := 0.0
	var boost := 0.0
	if _monster and _monster.has_method("get_proximity_to_player"):
		proximity = float(_monster.call("get_proximity_to_player"))
		boost = float(_monster.call("get_boost"))

	if _tension_player:
		_tension_player.volume_db = lerpf(-26.0, -13.5, proximity)

	if _ui:
		_ui.set_proximity_vignette(proximity)

	if not _distant_scream_played:
		_distant_scream_timer -= delta
		if _distant_scream_timer <= 0.0:
			_distant_scream_played = true
			if _distant_scream_player and _distant_scream_player.stream:
				var p_pos: Vector3 = _player.global_position if _player else Vector3.ZERO
				_distant_scream_player.global_position = p_pos + Vector3(15.0, 1.5, -16.0)
				_distant_scream_player.play()

	if not exit_unlocked and _whisper_player and _whisper_player.stream:
		if not _whisper_player.playing:
			_whisper_timer -= delta
			if _whisper_timer <= 0.0:
				var p_pos: Vector3 = _player.global_position if _player else Vector3.ZERO
				var ang: float = randf_range(0.0, TAU)
				var dist: float = randf_range(10.0, 16.0)
				_whisper_player.global_position = p_pos + Vector3(cos(ang) * dist, 1.45, sin(ang) * dist)
				_whisper_player.volume_db = 2.0
				_whisper_player.pitch_scale = randf_range(0.94, 1.03)
				_whisper_player.play()
				_whisper_timer = randf_range(16.0, 26.0)

	if proximity > 0.15:
		_heartbeat_timer += delta * (1.1 + proximity * 2.4 + boost * 1.5)
		if _heartbeat_timer >= 0.85:
			_heartbeat_timer = 0.0
			if _heartbeat_player and _heartbeat_player.stream:
				_heartbeat_player.volume_db = lerpf(-14.0, -2.0, proximity)
				_heartbeat_player.play()


func _pause_game() -> void:
	if _game_ended or _trap_scare_paused:
		return
	get_tree().paused = true
	_set_gameplay_audio_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _ui:
		_ui.set_pause_visible(true)


func _resume_game() -> void:
	if _game_ended:
		return
	_set_gameplay_audio_paused(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if _ui:
		_ui.set_pause_visible(false)


func _set_gameplay_audio_paused(paused: bool) -> void:
	for p in [
		_ambient_bgm_player, _tension_player, _chase_music_player,
		_whisper_player, _bug_scare_player, _heartbeat_player,
		_trap_dua_player, _distant_scream_player,
		_chime_player, _noise_chime_player, _bat_player
	]:
		if p and is_instance_valid(p):
			p.stream_paused = paused
	if _player and is_instance_valid(_player):
		for pn in ["step_audio", "run_step_audio", "breath_audio", "bump_audio", "click_audio", "_wood_loop_audio"]:
			var ap = _player.get(pn)
			if ap and is_instance_valid(ap):
				ap.stream_paused = paused
	if _monster and is_instance_valid(_monster):
		for mn in ["growl_audio", "scare_audio"]:
			var mp = _monster.get(mn)
			if mp and is_instance_valid(mp):
				mp.stream_paused = paused


func _on_chest_bug_jumped(_world_pos: Vector3) -> void:
	if _game_ended or _trap_scare_paused:
		return
	if _bug_scare_player and _bug_scare_player.stream:
		_bug_scare_player.pitch_scale = randf_range(0.95, 1.08)
		_bug_scare_player.play()
	if _player and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 0.85, 0.50)
	if _ui:
		_ui.call("show_bug_scare", 0.92)
		_ui.call("show_banner", "İçinden böcek fırladı!", 2000)


func _on_scroll_inspect_requested(scroll_node: Node, p_title: String, p_text: String, is_spell: bool) -> void:
	if _game_ended or _trap_scare_paused or get_tree().paused:
		return
	_pending_inspect_scroll = scroll_node
	if _inspect_audio and _inspect_audio.stream:
		_inspect_audio.pitch_scale = randf_range(0.95, 1.05)
		_inspect_audio.play()
	var ar_list: Array = SPELL_ARABIC if is_spell else PRAYER_ARABIC
	var match_idx: int = (GameConfig.SPELLS.find(p_text) if is_spell else GameConfig.PRAYERS.find(p_text))
	if match_idx < 0:
		match_idx = found_scrolls % ar_list.size()
	var ar_text: String = String(ar_list[match_idx % ar_list.size()])
	var sub_text: String = "Unutulan Arşiv · Mühür Defteri" if is_spell else "Kara Mahzen · 1983"
	var acc_col: Color = Color(0.84, 0.56, 1.0) if is_spell else Color(0.95, 0.78, 0.34)
	get_tree().paused = true
	_set_gameplay_audio_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _ui and _ui.has_method("show_inspect"):
		_ui.call("show_inspect", "spell" if is_spell else "prayer", p_title, sub_text, ar_text, p_text, null, acc_col, true)


func _on_picture_inspected(mode: String, title: String, subtitle: String, arabic_word: String, caption: String, tex: Texture2D, accent_col: Color) -> void:
	if _game_ended or _trap_scare_paused or get_tree().paused:
		return
	_pending_inspect_scroll = null
	if _inspect_audio and _inspect_audio.stream:
		_inspect_audio.pitch_scale = randf_range(0.94, 1.04)
		_inspect_audio.play()
	get_tree().paused = true
	_set_gameplay_audio_paused(true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _ui and _ui.has_method("show_inspect"):
		_ui.call("show_inspect", mode, title, subtitle, arabic_word, caption, tex, accent_col, false)


func _on_inspect_closed(collect_pending: bool) -> void:
	if _game_ended:
		return
	_set_gameplay_audio_paused(false)
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var pending := _pending_inspect_scroll
	_pending_inspect_scroll = null
	if collect_pending and pending != null and is_instance_valid(pending) and pending.has_method("complete_inspect_collect"):
		pending.call("complete_inspect_collect", _player)


func _on_scroll_collected(_title: String, prayer_text: String, world_pos: Vector3) -> void:
	if _game_ended:
		return
	var d: Dictionary = GameConfig.get_diff()
	found_scrolls += 1

	if bool(d["noise"]):
		if _noise_chime_player and _noise_chime_player.stream:
			_noise_chime_player.play()
		if _monster and _monster.has_method("alert_monster"):
			_monster.alert_monster(world_pos)
	else:
		if _chime_player and _chime_player.stream:
			_chime_player.play()

	if _player and _player.has_method("trigger_screen_shake"):
		_player.trigger_screen_shake(0.85, 0.55)

	if _ui:
		_ui.update_counter(found_scrolls, total_scrolls)

	if found_scrolls >= total_scrolls:
		if not _bonus_twist_resolved:
			_bonus_twist_pending = (randf() < 0.60)
		else:
			_bonus_twist_pending = false
		exit_unlocked = true
		if _ambient_bgm_tween and _ambient_bgm_tween.is_running():
			_ambient_bgm_tween.kill()
		if _whisper_player:
			_whisper_player.stop()
		if _ambient_bgm_player:
			_ambient_bgm_player.stop()
		if _tension_player:
			_tension_player.stop()
		if _village and _village.get("exit_gate") != null:
			var unlocked_gate := _village.get("exit_gate") as Node3D
			if unlocked_gate and unlocked_gate.has_method("set_seal_broken"):
				unlocked_gate.call("set_seal_broken", true)
		if _ui:
			_ui.set_status_unlocked()
			if stage_mode == "library":
				_ui.show_banner("\"%s\"\nTÜM MÜHÜR SAYFALARI TOPLANDI! Mahzeni mühürlemek… ya da açmak için kuzey kapısına [E] bas!" % prayer_text, 5600)
			else:
				_ui.show_banner("\"%s\"\nTÜM DUALAR TOPLANDI! Unutulan Arşiv'e inmek için kuzey kapısını [E] ile aç!" % prayer_text, 5600)
	else:
		var extra := "\nGürültü yaptın! Varlık sesin geldiği yere geliyor..." if bool(d["noise"]) else ""
		if _ui:
			_ui.show_banner("\"%s\" (%d/%d)%s" % [prayer_text, found_scrolls, total_scrolls, extra], 4200)


func handle_gate_open_attempt(gate: Node, _player_node: Node) -> bool:
	if not _bonus_twist_pending or _bonus_twist_resolved:
		return true

	_bonus_twist_pending = false
	_bonus_twist_resolved = true
	exit_unlocked = false
	total_scrolls += 1

	if gate and gate.has_method("set_seal_broken"):
		gate.call("set_seal_broken", false)

	var p_pos: Vector3 = _player.global_position if _player else Vector3.ZERO
	var spawn_pos: Vector3 = p_pos + Vector3(0.0, 0.0, 12.0)
	if _village and _village.has_method("get_random_walkable_world"):
		spawn_pos = _village.call("get_random_walkable_world", p_pos, 5) as Vector3

	var scrolls_holder := get_parent().get_node_or_null("Scrolls")
	if scrolls_holder == null:
		scrolls_holder = get_parent()

	var sc := BONUS_SCROLL_SCENE.instantiate() as Node3D
	sc.position = spawn_pos
	if stage_mode == "library":
		sc.set("is_spell", true)
		sc.set("prayer_title", "Son Kadim Büyü")
		sc.set("prayer_text", GameConfig.SPELLS[found_scrolls % GameConfig.SPELLS.size()])
	else:
		sc.set("is_spell", false)
		sc.set("prayer_title", "Son Kutsal Dua")
		sc.set("prayer_text", GameConfig.PRAYERS[found_scrolls % GameConfig.PRAYERS.size()])
	scrolls_holder.add_child(sc)
	if sc.has_signal("collected"):
		sc.collected.connect(_on_scroll_collected)
	if sc.has_signal("inspect_requested"):
		sc.inspect_requested.connect(_on_scroll_inspect_requested)

	if _ambient_bgm_player and _ambient_bgm_player.stream and not _ambient_bgm_player.playing:
		_ambient_bgm_player.volume_db = -22.5
		_ambient_bgm_player.play()
	if _tension_player and _tension_player.stream and not _tension_player.playing:
		_tension_player.play()
	if _noise_chime_player and _noise_chime_player.stream:
		_noise_chime_player.play()
	if _player and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 0.75, 0.55)

	if _ui:
		_ui.update_counter(found_scrolls, total_scrolls)
		_ui.set_stage_mode(stage_mode)
		if stage_mode == "library":
			_ui.show_banner("KAPI KİLİTLİ KALDI! Defterde 1 eksik mühür sayfası daha var — arşivde belirdi!", 5200)
		else:
			_ui.show_banner("MÜHÜR AÇILMADI! 1 eksik dua daha var — mahzenin bir odasında belirdi!", 5200)
	return false


func _on_battery_collected() -> void:
	if _game_ended:
		return
	var d: Dictionary = GameConfig.get_diff()
	var gain := float(d["battery_gain"])
	if _player and _player.has_method("add_battery"):
		_player.add_battery(gain)
	if _bat_player and _bat_player.stream:
		_bat_player.play()
	if _ui:
		_ui.show_banner("Gaz şişesi alındı (+%d%%)" % int(gain), 2400)


func _on_trap_triggered(world_pos: Vector3) -> void:
	if _game_ended or _trap_scare_paused:
		return
	_trap_scare_paused = true
	var scare_dur: float = 0.95

	get_tree().paused = true
	_set_gameplay_audio_paused(true)
	if _trap_dua_player and _trap_dua_player.stream:
		_trap_dua_player.stream_paused = false
		_trap_dua_player.play()

	if _ui:
		_ui.show_trap_scare(scare_dur)

	await get_tree().create_timer(scare_dur, true).timeout
	if not is_inside_tree():
		return

	if _trap_dua_player:
		_trap_dua_player.stop()

	_trap_scare_paused = false
	if _game_ended:
		return

	_set_gameplay_audio_paused(false)
	get_tree().paused = false
	if _monster:
		_monster.set("scare_freeze", 0.45)
		if _monster.has_method("alert_monster"):
			_monster.alert_monster(world_pos)
	if _player and _player.has_method("trigger_screen_shake"):
		_player.trigger_screen_shake(0.85, 0.55)
	if _ui:
		_ui.show_banner("Tuzağa bastın! Varlık çığlığı duydu...", 3500)


func _on_monster_chase_changed(is_chasing: bool) -> void:
	if _game_ended:
		return
	if _ui:
		_ui.set_danger_state(is_chasing)
	if not exit_unlocked and _ambient_bgm_player and _ambient_bgm_player.stream:
		if _ambient_bgm_tween and _ambient_bgm_tween.is_running():
			_ambient_bgm_tween.kill()
		_ambient_bgm_tween = create_tween()
		_ambient_bgm_tween.tween_property(_ambient_bgm_player, "volume_db", -38.0 if is_chasing else -22.5, 0.45 if is_chasing else 1.2)
	if _chase_music_player and _chase_music_player.stream:
		if _chase_tween and _chase_tween.is_running():
			_chase_tween.kill()
		_chase_tween = create_tween()
		if is_chasing:
			if not _chase_music_player.playing:
				_chase_music_player.volume_db = -40.0
				_chase_music_player.play()
			_chase_tween.tween_property(_chase_music_player, "volume_db", -6.5, 0.25)
		else:
			if _chase_music_player.playing:
				_chase_tween.tween_property(_chase_music_player, "volume_db", -42.0, 1.45)
				_chase_tween.tween_callback(_chase_music_player.stop)


func _on_monster_catch_grab_started(face_world_pos: Vector3) -> void:
	if _game_ended:
		return
	_trap_scare_paused = true
	_stop_ambient_audio()
	if _ui:
		_ui.set_interact_prompt("")
	if _player and _player.has_method("start_catch_grab"):
		_player.call("start_catch_grab", face_world_pos)


func _on_monster_catch_strike_hit() -> void:
	if _player and _player.has_method("on_monster_strike_hit"):
		_player.call("on_monster_strike_hit")
	if _ui and _ui.has_method("flash_catch_hit"):
		_ui.call("flash_catch_hit")


func _on_locked_door_unlocked(_world_pos: Vector3) -> void:
	if _game_ended or _trap_scare_paused:
		return
	_trap_scare_paused = true
	var scare_dur: float = 1.0

	get_tree().paused = true
	_set_gameplay_audio_paused(true)
	if _trap_dua_player and _trap_dua_player.stream:
		_trap_dua_player.stream_paused = false
		_trap_dua_player.play()

	if _ui:
		_ui.show_catch_jumpscare()

	await get_tree().create_timer(scare_dur, true).timeout
	if not is_inside_tree():
		return

	if _trap_dua_player:
		_trap_dua_player.stop()

	_trap_scare_paused = false
	if _ui and _ui.has_method("hide_catch_jumpscare"):
		_ui.call("hide_catch_jumpscare")
	if _game_ended:
		return

	_set_gameplay_audio_paused(false)
	get_tree().paused = false
	if _player and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 0.90, 0.55)
	if _ui:
		_ui.show_banner("Mühürlü oda açıldı!", 2800)


func _on_monster_caught_player() -> void:
	if _game_ended:
		return
	_game_ended = true
	_trap_scare_paused = false
	_stop_ambient_audio()

	var scream_dur: float = 1.0
	if _monster and _monster.has_method("get_jumpscare_duration"):
		scream_dur = float(_monster.call("get_jumpscare_duration"))

	if _player:
		_player.set("controls_locked", true)
		if _player.has_method("trigger_screen_shake"):
			_player.trigger_screen_shake(1.0, scream_dur)

	if _ui:
		_ui.show_catch_jumpscare()

	get_tree().paused = true
	await get_tree().create_timer(scream_dur, true).timeout
	if not is_inside_tree():
		return

	if _monster and is_instance_valid(_monster):
		var sa = _monster.get("scare_audio")
		if sa != null and is_instance_valid(sa) and sa is AudioStreamPlayer:
			(sa as AudioStreamPlayer).stop()

	var d: Dictionary = GameConfig.get_diff()
	GameConfig.last_outcome = "caught"
	GameConfig.last_notes_found = found_scrolls
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _ui and _ui.has_method("show_game_over"):
		_ui.call("show_game_over", "caught", GameConfig.last_stage_label, String(d["label"]), found_scrolls, total_scrolls)
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file("res://menu.tscn")


func _on_player_escaped() -> void:
	if _game_ended:
		return
	_game_ended = true
	_stop_ambient_audio()
	if _monster and _monster.has_method("freeze_monster"):
		_monster.freeze_monster()
	if _player:
		_player.set("controls_locked", true)
		_player.call("set_mouse_captured", false)

	var d: Dictionary = GameConfig.get_diff()
	if stage_mode == "maze":
		GameConfig.save_progress("library", GameConfig.diff_key)
		GameConfig.current_stage = "library"
		if _chime_player and _chime_player.stream:
			_chime_player.play()
		if _ui:
			_ui.start_stage_transition("library", total_scrolls, String(d["label"]))
	else:
		_won_game = true
		GameConfig.clear_saved_progress()
		if _ui:
			_ui.start_ending_sequence(total_scrolls, String(d["label"]))


func _on_transition_to_next_stage() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://library.tscn")


func _stop_ambient_audio() -> void:
	_set_gameplay_audio_paused(false)
	if _chase_tween and _chase_tween.is_running():
		_chase_tween.kill()
	if _ambient_bgm_tween and _ambient_bgm_tween.is_running():
		_ambient_bgm_tween.kill()
	for p in [_whisper_player, _tension_player, _chase_music_player, _ambient_bgm_player, _bug_scare_player, _heartbeat_player, _trap_dua_player, _distant_scream_player]:
		if p:
			p.stop()


func _on_replay_requested() -> void:
	_set_gameplay_audio_paused(false)
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_main_menu_requested() -> void:
	_stop_ambient_audio()
	get_tree().paused = false
	var won_game: bool = _game_ended and _won_game
	GameConfig.last_outcome = "win" if won_game else "menu"
	if won_game:
		GameConfig.current_stage = "maze"
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://menu.tscn")


func _apply_admin_lighting(enabled: bool) -> void:
	var world_env := get_parent().get_node_or_null("WorldEnvironment") as WorldEnvironment
	if world_env and world_env.environment:
		var env: Environment = world_env.environment
		if enabled:
			env.ambient_light_color = Color(0.86, 0.87, 0.90)
			env.ambient_light_energy = 1.95
			env.fog_enabled = false
			env.volumetric_fog_enabled = false
			env.adjustment_brightness = 1.15
		else:
			env.ambient_light_color = Color(0.14, 0.145, 0.18)
			env.ambient_light_energy = 0.26
			env.fog_enabled = true
			env.fog_density = 0.048
			env.volumetric_fog_enabled = (RenderingServer.get_current_rendering_method() != "gl_compatibility")
			env.adjustment_brightness = 1.06

	if enabled:
		if _admin_dir_light == null or not is_instance_valid(_admin_dir_light):
			_admin_dir_light = DirectionalLight3D.new()
			_admin_dir_light.rotation_degrees = Vector3(-68.0, 24.0, 0.0)
			_admin_dir_light.light_color = Color(0.95, 0.96, 1.0)
			_admin_dir_light.light_energy = 0.85
			_admin_dir_light.shadow_enabled = false
			get_parent().add_child(_admin_dir_light)
		_admin_dir_light.visible = true
	elif _admin_dir_light and is_instance_valid(_admin_dir_light):
		_admin_dir_light.visible = false


func _build_all_audio() -> void:
	_whisper_player = AudioStreamPlayer3D.new()
	_whisper_player.stream = GameConfig.load_audio_stream("res://whisper.ogg")
	_whisper_player.volume_db = 2.0
	_whisper_player.max_db = 3.5
	_whisper_player.unit_size = 7.5
	_whisper_player.max_distance = 45.0
	_whisper_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	_whisper_player.attenuation_filter_cutoff_hz = 2600.0
	_whisper_player.attenuation_filter_db = -10.0
	add_child(_whisper_player)
	_bug_scare_player = _add_audio_player(4.0, _make_bug_screech_wav())
	_trap_dua_player = _add_audio_player(3.5, GameConfig.load_audio_stream("res://catch_scream.ogg"))
	_trap_dua_player.process_mode = Node.PROCESS_MODE_ALWAYS

	_distant_scream_player = AudioStreamPlayer3D.new()
	_distant_scream_player.stream = GameConfig.load_audio_stream("res://distant_scream.ogg")
	_distant_scream_player.volume_db = 1.5
	_distant_scream_player.unit_size = 7.5
	_distant_scream_player.max_distance = 55.0
	_distant_scream_player.pitch_scale = 0.94
	add_child(_distant_scream_player)

	_chime_player = _add_audio_player(-5.0, _make_chime_wav(false))
	_noise_chime_player = _add_audio_player(-3.0, _make_chime_wav(true))
	_bat_player = _add_audio_player(-5.0, _make_battery_wav())
	_inspect_audio = _add_audio_player(-3.5, _make_inspect_paper_wav())
	_inspect_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	_heartbeat_player = _add_audio_player(-8.0, _make_heartbeat_wav())
	_tension_player = _add_audio_player(-24.0, _make_tension_drone_wav())
	if _tension_player and _tension_player.stream:
		_tension_player.play()

	var chase_stream := GameConfig.load_audio_stream("res://chase_music.ogg")
	if chase_stream is AudioStreamOggVorbis:
		(chase_stream as AudioStreamOggVorbis).loop = true
	if chase_stream == null:
		chase_stream = _make_chase_music_wav()
	_chase_music_player = _add_audio_player(-42.0, chase_stream)

	var ambient_stream := GameConfig.load_audio_stream("res://ambient_bgm.ogg")
	if ambient_stream is AudioStreamOggVorbis:
		(ambient_stream as AudioStreamOggVorbis).loop = true
	if ambient_stream != null:
		_ambient_bgm_player = _add_audio_player(-22.5, ambient_stream)
		_ambient_bgm_player.play()


func _add_audio_player(vol_db: float, stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.volume_db = vol_db
	p.stream = stream
	add_child(p)
	return p


func _make_bug_screech_wav() -> AudioStreamWAV:
	var sr: int = 22050
	var dur: float = 0.62
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4911
	var lp: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var env: float = minf(t / 0.015, 1.0) * exp(-t * 4.4)
		var chitter: float = 0.45 + 0.55 * absf(sin(TAU * 28.0 * t))
		var hiss: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, hiss, 0.42)
		var sharp_noise: float = hiss - lp
		var screech: float = (sin(TAU * lerpf(1850.0, 740.0, t / dur) * t + sin(TAU * 42.0 * t) * 2.2) * 0.48 + sharp_noise * 0.62)
		var val: float = tanh(screech * env * chitter * 1.45)
		data.encode_s16(i * 2, int(clampf(val, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_chime_wav(loud_noise: bool) -> AudioStreamWAV:
	var sr := 22050
	var dur := 1.0 if loud_noise else 0.35
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * (2.6 if loud_noise else 8.0))
		var freq := 520.0 if loud_noise and t > 0.1 else (330.0 if t < 0.08 else 495.0)
		var wave := sin(TAU * freq * t) * 0.55 + (sin(TAU * (freq * 1.498) * t) * 0.35 if loud_noise else 0.0)
		data.encode_s16(i * 2, int(clampf(wave * env * 0.65, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_battery_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.28
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var env := exp(-t * 10.0)
		var freq := 440.0 if t < 0.07 else 660.0
		var wave := sin(TAU * freq * t)
		data.encode_s16(i * 2, int(clampf(wave * env * 0.55, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_inspect_paper_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.22
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3199
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw, 0.34)
		lp2 = lerpf(lp2, lp1, 0.14)
		var rustle := (lp1 - lp2) * sin(PI * clampf(t / dur, 0.0, 1.0)) * exp(-t * 5.2) * 1.4
		data.encode_s16(i * 2, int(clampf(rustle, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_heartbeat_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 0.36
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		var pulse := 0.0
		if t < 0.14:
			pulse = sin(TAU * lerpf(72.0, 28.0, t / 0.14) * t) * exp(-t * 22.0)
		elif t >= 0.16 and t < 0.32:
			var t2 := t - 0.16
			pulse = sin(TAU * lerpf(64.0, 26.0, t2 / 0.16) * t2) * exp(-t2 * 24.0) * 0.85
		data.encode_s16(i * 2, int(clampf(pulse * 0.85, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_tension_drone_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 4.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in range(n):
		var t := float(i) / float(sr)
		# Loop-friendly seamless harmonic sub-bass drone
		var w1 := sin(TAU * 41.25 * t) * 0.45
		var w2 := sin(TAU * 43.75 * t) * 0.35
		var w3 := sin(TAU * 82.50 * t) * 0.20
		var lfo := 0.72 + 0.28 * sin(TAU * 0.25 * t)
		data.encode_s16(i * 2, int(clampf((w1 + w2 + w3) * lfo * 0.55, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	w.data = data
	return w


func _make_chase_music_wav() -> AudioStreamWAV:
	var sr := 22050
	var dur := 8.0
	var n := int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var lp_drum := 0.0
	var lp_bow := 0.0
	var bp_breath := 0.0
	var prev_breath := 0.0
	for i in range(n):
		var t := float(i) / float(sr)

		# 1. Deep ominous sub-bass dread & syncopated war-drum slams (integer cycles in 8.0s)
		var sub_swell := 0.65 + 0.35 * sin(TAU * 0.5 * t)
		var sub := (sin(TAU * 37.0 * t) * 0.58 + sin(TAU * 55.5 * t) * 0.28 + tanh(sin(TAU * 37.0 * t) * 1.9) * 0.22) * sub_swell

		# Irregular terrifying double-slam heartbeat & heavy cave percussion (2.5 Hz base = 20 cycles in 8s)
		var beat_t := fmod(t * 2.5, 1.0)
		var hit1 := exp(-beat_t * 11.0)
		var hit2 := exp(-maxf(0.0, beat_t - 0.28) * 14.0) if beat_t >= 0.28 else 0.0
		var slam_env := hit1 + hit2 * 0.78
		var raw_n := rng.randf_range(-1.0, 1.0)
		lp_drum = lerpf(lp_drum, raw_n, 0.14)
		var drum_pitch := lerpf(92.0, 34.0, minf(beat_t * 4.5, 1.0))
		var drum := (sin(TAU * drum_pitch * beat_t) * 0.65 + lp_drum * 0.55) * slam_env

		# 2. Psychological horror bowed string clusters & minor-2nd tension screech
		var bow_vib := sin(TAU * 0.25 * t) * 3.0 + sin(TAU * 1.75 * t) * 1.5
		var cluster := (
			sin(TAU * (148.0 + bow_vib * 0.4) * t) * 0.34 +
			sin(TAU * (156.0 + bow_vib * 0.5) * t) * 0.32 +
			sin(TAU * (221.0 + bow_vib) * t) * 0.28 +
			sin(TAU * (312.0 + bow_vib * 1.2) * t) * 0.24
		)
		var rosin := lerpf(lp_bow, raw_n, 0.36)
		lp_bow = rosin
		var bow_swell := pow(0.5 + 0.5 * sin(TAU * 0.375 * t - 1.1), 1.6)
		var strings := tanh((cluster + rosin * 0.14) * 1.65) * (0.35 + 0.65 * bow_swell)

		# 3. Eerie high-tension metallic horror shriek / waterphone shimmer
		var sh_env := pow(0.5 + 0.5 * sin(TAU * 0.25 * t + 2.2), 4.0)
		var waterphone := (sin(TAU * 622.0 * t + sin(TAU * 4.5 * t) * 2.4) * 0.5 + sin(TAU * 880.0 * t) * 0.35) * sh_env * 0.24

		# 4. Panicked breathy whisper wind
		bp_breath = lerpf(bp_breath, raw_n, 0.22)
		var breath_air := (bp_breath - prev_breath) * 2.1
		prev_breath = lerpf(prev_breath, bp_breath, 0.15)
		var breath_env := 0.4 + 0.6 * absf(sin(TAU * 0.625 * t))
		var whisper_pad := breath_air * breath_env * 0.42

		var mix := (sub * 0.48 + drum * 0.55 + strings * 0.46 + waterphone + whisper_pad) * 0.72
		data.encode_s16(i * 2, int(clampf(tanh(mix), -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.loop_mode = AudioStreamWAV.LOOP_FORWARD
	w.loop_end = n
	w.data = data
	return w
