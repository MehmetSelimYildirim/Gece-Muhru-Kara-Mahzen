extends Node

const GAME_VERSION: String = "v4.1"
const CELL_SIZE: float = 4.0
const WALL_HEIGHT: float = 3.8
const DAWN_SECONDS: float = 600.0
const DAWN_WINS: bool = false
const SAVE_PATH: String = "user://savegame.cfg"

const DIFFICULTY := {
	"easy": {
		"label": "KOLAY",
		"stamina_drain": 18.0,
		"notes": 2,
		"noise": false,
		"note_spacing": 8,
		"batteries": 6,
		"battery_gain": 60.0,
		"battery_drain": 1.6,
		"base_speed": 2.0,
		"chase_speed": 2.85,
		"investigate_speed": 2.3,
		"boost_max": 0.08,
		"sight_lit": 17.5,
		"sight_dark": 11.5,
		"hear_range": 14.0,
		"hear_walk": 0.0,
		"alert_time": 2.5,
		"hunt": 0.0,
		"traps": 3,
		"lockers": 8,
		"locker_sniff": 0.0
	},
	"medium": {
		"label": "NORMAL",
		"stamina_drain": 26.0,
		"notes": 5,
		"noise": true,
		"note_spacing": 5,
		"batteries": 4,
		"battery_gain": 45.0,
		"battery_drain": 2.3,
		"base_speed": 2.55,
		"chase_speed": 3.65,
		"investigate_speed": 3.15,
		"boost_max": 0.16,
		"sight_lit": 22.0,
		"sight_dark": 15.5,
		"hear_range": 20.0,
		"hear_walk": 0.0,
		"alert_time": 4.0,
		"hunt": 0.0,
		"traps": 5,
		"lockers": 5,
		"locker_sniff": 3.0
	},
	"hard": {
		"label": "ZOR",
		"stamina_drain": 34.0,
		"notes": 10,
		"noise": true,
		"note_spacing": 3,
		"batteries": 4,
		"battery_gain": 35.0,
		"battery_drain": 2.9,
		"base_speed": 2.95,
		"chase_speed": 4.15,
		"investigate_speed": 3.65,
		"boost_max": 0.18,
		"sight_lit": 26.0,
		"sight_dark": 18.5,
		"hear_range": 24.0,
		"hear_walk": 5.5,
		"alert_time": 6.5,
		"hunt": 0.35,
		"traps": 7,
		"lockers": 3,
		"locker_sniff": 2.0
	}
}

const PRAYERS: Array[String] = [
	"Bismillâhirrahmânirrahîm.",
	"Hasbünallâhü ve ni'mel vekîl.",
	"Lâ havle ve lâ kuvvete illâ billâh.",
	"Rabbi yessir ve lâ tuassir, Rabbi temmim bi'l-hayr.",
	"Kul eûzü bi-Rabbi'n-nâs.",
	"Hasbiyallâhü lâ ilâhe illâ hû, aleyhi tevekkeltü.",
	"Rabbenâ lâ tüâhiznâ in nesînâ ev ahtânâ.",
	"Allâhümme innî eûzü bike mine'l-hemmi ve'l-hazen.",
	"Rabbenâ âtinâ fi'd-dünyâ haseneten ve fi'l-âhirati haseneten.",
	"Yâ Hafîz, bizi her şerden koru."
]

const SPELLS: Array[String] = [
	"Zulmet Mührü Bozumu",
	"Gölge Düğümü Çözümü",
	"Kör Kuyu Tılsımı",
	"Kadim Sükût Büyüsü",
	"Kızıl Ay Efsunu",
	"Küllenen Nişan",
	"Gece Perdesi Yırtığı",
	"Taşlaşmış Yankı Mührü",
	"Sönmeyen Fitil Büyüsü",
	"Son Lanet Çözümü"
]

var diff_key: String = "medium"
var current_stage: String = "maze" # "maze" | "library"
var saved_stage: String = "maze"
var saved_diff_key: String = "medium"
var has_saved_game: bool = false
var has_seen_intro_warning: bool = false
var last_outcome: String = "menu" # "menu" | "caught" | "dawn" | "win"
var last_notes_found: int = 0
var last_stage_label: String = "Kara Mahzen Koridorları"
var woke_from_prologue: bool = false
var mouse_sensitivity: float = 0.0024
var master_volume: float = 1.0
var fullscreen: bool = false
var vsync_enabled: bool = true
var graphics_quality: String = "medium" # "low" | "medium" | "high"
var brightness: float = 1.0
var fov: float = 75.0
var invert_y: bool = false
var show_fps: bool = false
var _menu_bgm_player: AudioStreamPlayer = null


func _ready() -> void:
	load_saved_progress()
	apply_display_settings()


func save_progress(stage: String, difficulty: String) -> void:
	saved_stage = stage
	saved_diff_key = difficulty if DIFFICULTY.has(difficulty) else "medium"
	has_saved_game = true
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "stage", saved_stage)
	cfg.set_value("progress", "diff_key", saved_diff_key)
	cfg.set_value("progress", "has_save", true)
	cfg.set_value("intro", "warning_shown", has_seen_intro_warning)
	cfg.save(SAVE_PATH)


func load_saved_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		has_saved_game = bool(cfg.get_value("progress", "has_save", false))
		has_seen_intro_warning = bool(cfg.get_value("intro", "warning_shown", false))
		var st: String = str(cfg.get_value("progress", "stage", "maze"))
		var dk: String = str(cfg.get_value("progress", "diff_key", "medium"))
		saved_stage = st if (st == "maze" or st == "library") else "maze"
		saved_diff_key = dk if DIFFICULTY.has(dk) else "medium"
		if not has_saved_game:
			saved_stage = "maze"
		mouse_sensitivity = clampf(float(cfg.get_value("settings", "mouse_sensitivity", 0.0024)), 0.0010, 0.0055)
		master_volume = clampf(float(cfg.get_value("settings", "master_volume", 1.0)), 0.0, 1.25)
		fullscreen = bool(cfg.get_value("settings", "fullscreen", false))
		vsync_enabled = bool(cfg.get_value("settings", "vsync", true))
		var gq: String = str(cfg.get_value("settings", "graphics_quality", "medium"))
		graphics_quality = gq if (gq == "low" or gq == "medium" or gq == "high") else "medium"
		brightness = clampf(float(cfg.get_value("settings", "brightness", 1.0)), 0.75, 1.50)
		fov = clampf(float(cfg.get_value("settings", "fov", 75.0)), 60.0, 95.0)
		invert_y = bool(cfg.get_value("settings", "invert_y", false))
		show_fps = bool(cfg.get_value("settings", "show_fps", false))
	else:
		has_saved_game = false
		has_seen_intro_warning = false
		saved_stage = "maze"
		saved_diff_key = diff_key


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("settings", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("settings", "master_volume", master_volume)
	cfg.set_value("settings", "fullscreen", fullscreen)
	cfg.set_value("settings", "vsync", vsync_enabled)
	cfg.set_value("settings", "graphics_quality", graphics_quality)
	cfg.set_value("settings", "brightness", brightness)
	cfg.set_value("settings", "fov", fov)
	cfg.set_value("settings", "invert_y", invert_y)
	cfg.set_value("settings", "show_fps", show_fps)
	cfg.save(SAVE_PATH)


func reset_settings() -> void:
	mouse_sensitivity = 0.0024
	master_volume = 1.0
	fullscreen = false
	vsync_enabled = true
	graphics_quality = "medium"
	brightness = 1.0
	fov = 75.0
	invert_y = false
	show_fps = false
	apply_display_settings()
	save_settings()


func apply_display_settings() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(master_volume, 0.001)))
	if DisplayServer.get_name() != "headless":
		var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != target_mode:
			DisplayServer.window_set_mode(target_mode)
		DisplayServer.window_set_vsync_mode(
			DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
		)


func get_graphics_quality_label() -> String:
	match graphics_quality:
		"low":
			return "DÜŞÜK"
		"high":
			return "YÜKSEK"
		_:
			return "ORTA"


func apply_env_settings(env: Environment) -> void:
	if env == null:
		return
	env.adjustment_enabled = true
	env.adjustment_brightness = clampf(1.06 * brightness, 0.72, 1.65)
	var is_compat := (RenderingServer.get_current_rendering_method() == "gl_compatibility")
	match graphics_quality:
		"low":
			env.ssao_enabled = false
			env.volumetric_fog_enabled = false
			env.glow_enabled = false
		"high":
			env.glow_enabled = true
			if not is_compat:
				env.ssao_enabled = true
				env.volumetric_fog_enabled = true
				env.volumetric_fog_length = 28.0
		_:
			env.glow_enabled = true
			if not is_compat:
				env.ssao_enabled = true
				env.volumetric_fog_enabled = true
				env.volumetric_fog_length = 24.0


func clear_saved_progress() -> void:
	has_saved_game = false
	saved_stage = "maze"
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "stage", "maze")
	cfg.set_value("progress", "diff_key", diff_key)
	cfg.set_value("progress", "has_save", false)
	cfg.set_value("intro", "warning_shown", has_seen_intro_warning)
	cfg.save(SAVE_PATH)


func mark_intro_warning_seen() -> void:
	if has_seen_intro_warning:
		return
	has_seen_intro_warning = true
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("intro", "warning_shown", true)
	cfg.save(SAVE_PATH)


func play_menu_music() -> void:
	if _menu_bgm_player != null and is_instance_valid(_menu_bgm_player) and _menu_bgm_player.playing:
		return
	if _menu_bgm_player == null or not is_instance_valid(_menu_bgm_player):
		var bgm_stream := load_audio_stream("res://menu_music.ogg")
		if bgm_stream is AudioStreamOggVorbis:
			(bgm_stream as AudioStreamOggVorbis).loop = true
		if bgm_stream == null:
			return
		_menu_bgm_player = AudioStreamPlayer.new()
		_menu_bgm_player.stream = bgm_stream
		_menu_bgm_player.volume_db = -1.5
		add_child(_menu_bgm_player)
	_menu_bgm_player.play()


func stop_menu_music() -> void:
	if _menu_bgm_player != null and is_instance_valid(_menu_bgm_player) and _menu_bgm_player.playing:
		_menu_bgm_player.stop()


func get_diff() -> Dictionary:
	return DIFFICULTY.get(diff_key, DIFFICULTY["medium"])


func set_difficulty(key: String) -> void:
	if DIFFICULTY.has(key):
		diff_key = key


func load_texture_2d(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var tex := load(res_path) as Texture2D
		if tex != null:
			return tex
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


func load_audio_stream(res_path: String) -> AudioStream:
	if ResourceLoader.exists(res_path):
		var res := load(res_path) as AudioStream
		if res != null:
			return res
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	if res_path.ends_with(".ogg"):
		return AudioStreamOggVorbis.load_from_file(abs_path)
	if res_path.ends_with(".mp3"):
		var bytes := FileAccess.get_file_as_bytes(abs_path)
		if bytes.size() > 0:
			var mp3 := AudioStreamMP3.new()
			mp3.data = bytes
			return mp3
	return null


func load_font(res_path: String) -> Font:
	if ResourceLoader.exists(res_path):
		var f := load(res_path) as Font
		if f != null:
			return f
	var abs_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_path):
		var ff := FontFile.new()
		if ff.load_dynamic_font(abs_path) == OK:
			return ff
	return null
