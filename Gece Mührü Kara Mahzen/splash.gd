extends Control

## Açılış ekranı (v4.1):
## Yalnızca Yıldırım Studio logosu (res://yildirim_studio.jpg) sabit olarak görünür,
## sallanmaz/büyümez ve tuşla/tıklamayla geçilemez. Bitince ana menüye geçer.

enum SplashPhase {
	STUDIO_FADE_IN,
	STUDIO_HOLD,
	STUDIO_FADE_OUT,
	DONE
}

const STUDIO_IN_DUR: float = 0.85
const STUDIO_HOLD_DUR: float = 2.6
const STUDIO_OUT_DUR: float = 0.95

var _bg: ColorRect
var _studio_rect: TextureRect

var _phase: SplashPhase = SplashPhase.STUDIO_FADE_IN
var _t: float = 0.0
var _studio_bg_col: Color = Color(0.0, 0.0, 0.0, 1.0)


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	get_tree().paused = false
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameConfig.master_volume, 0.001)))
	_build_ui()
	_bg.color = _studio_bg_col
	_studio_rect.modulate.a = 0.0


func _process(delta: float) -> void:
	if _phase == SplashPhase.DONE:
		return

	_t += delta

	match _phase:
		SplashPhase.STUDIO_FADE_IN:
			var p: float = clampf(_t / STUDIO_IN_DUR, 0.0, 1.0)
			_studio_rect.modulate.a = _smooth(p)
			if p >= 1.0:
				_phase = SplashPhase.STUDIO_HOLD
				_t = 0.0

		SplashPhase.STUDIO_HOLD:
			_studio_rect.modulate.a = 1.0
			if _t >= STUDIO_HOLD_DUR:
				_phase = SplashPhase.STUDIO_FADE_OUT
				_t = 0.0

		SplashPhase.STUDIO_FADE_OUT:
			var p: float = clampf(_t / STUDIO_OUT_DUR, 0.0, 1.0)
			_studio_rect.modulate.a = 1.0 - _smooth(p)
			if p >= 1.0:
				_phase = SplashPhase.DONE
				_go_next()


func _smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


func _go_next() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://menu.tscn")


func _build_ui() -> void:
	_bg = ColorRect.new()
	_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)

	_studio_rect = TextureRect.new()
	_studio_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_studio_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_studio_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_studio_rect.scale = Vector2.ONE
	_studio_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var studio_tex := GameConfig.load_texture_2d("res://yildirim_studio.jpg")
	if studio_tex != null:
		_studio_rect.texture = studio_tex
		var img := studio_tex.get_image()
		if img != null and not img.is_empty() and not img.is_compressed():
			_studio_bg_col = img.get_pixel(0, 0)
			_studio_bg_col.a = 1.0
	add_child(_studio_rect)
