extends Control

var _warning_center: CenterContainer
var _scare_rect: TextureRect
var _flash_rect: ColorRect
var _scream_player: AudioStreamPlayer

var _elapsed: float = 0.0
var _scare_started: bool = false
var _scare_elapsed: float = 0.0
var _finished: bool = false

const WARNING_DURATION: float = 5.0
var _scare_duration: float = 1.0


func _ready() -> void:
	GameConfig.mark_intro_warning_seen()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameConfig.master_volume, 0.001)))
	_build_intro()
	if _scream_player and _scream_player.stream:
		var slen: float = _scream_player.stream.get_length()
		if slen > 0.2:
			_scare_duration = minf(slen, 1.0)
	_warning_center.modulate.a = 0.0


func _process(delta: float) -> void:
	if _finished:
		return

	if not _scare_started:
		_elapsed += delta
		_warning_center.modulate.a = clampf(_elapsed / 0.75, 0.0, 1.0)
		if _elapsed >= WARNING_DURATION:
			_trigger_jumpscare()
	else:
		_scare_elapsed += delta
		var shake_amp: float = 34.0 * maxf(1.0 - _scare_elapsed / _scare_duration, 0.18)
		_scare_rect.position = Vector2(randf_range(-shake_amp, shake_amp), randf_range(-shake_amp, shake_amp))
		var pulse: float = absf(sin(_scare_elapsed * 42.0))
		_flash_rect.color = Color(0.85, 0.04, 0.04, 0.34 * pulse * (1.0 - _scare_elapsed / (_scare_duration + 0.15)))
		if _scare_elapsed >= _scare_duration:
			_finished = true
			if _scream_player and _scream_player.playing:
				_scream_player.stop()
			get_tree().change_scene_to_file("res://main.tscn")


func _trigger_jumpscare() -> void:
	_scare_started = true
	_scare_elapsed = 0.0
	_warning_center.visible = false
	_scare_rect.visible = true
	_flash_rect.visible = true
	if _scream_player and _scream_player.stream:
		_scream_player.play()


func _build_intro() -> void:
	var display_font: Font = GameConfig.load_font("res://display_font.ttf")
	var ui_font: Font = GameConfig.load_font("res://ui_font.ttf")

	var bg := ColorRect.new()
	bg.color = Color(0.0, 0.0, 0.0, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	_warning_center = CenterContainer.new()
	_warning_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_warning_center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(820, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 22)
	_warning_center.add_child(vbox)

	var title := Label.new()
	title.text = "UYARI"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if display_font != null:
		title.add_theme_font_override("font", display_font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.84, 0.18, 0.18))
	vbox.add_child(title)

	var disclaimer := Label.new()
	disclaimer.text = "Bu oyunda herhangi bir değerle dalga ya da alay geçilmemiştir."
	disclaimer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disclaimer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if ui_font != null:
		disclaimer.add_theme_font_override("font", ui_font)
	disclaimer.add_theme_font_size_override("font_size", 25)
	disclaimer.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86))
	vbox.add_child(disclaimer)

	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(220, 1)
	divider.color = Color(0.32, 0.12, 0.12, 0.75)
	divider.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	vbox.add_child(divider)

	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(104, 104)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.texture = _make_headphone_texture()
	vbox.add_child(icon_rect)

	var headphone_lbl := Label.new()
	headphone_lbl.text = "Daha iyi deneyim için kulaklıkla oynayınız."
	headphone_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui_font != null:
		headphone_lbl.add_theme_font_override("font", ui_font)
	headphone_lbl.add_theme_font_size_override("font_size", 20)
	headphone_lbl.add_theme_color_override("font_color", Color(0.86, 0.76, 0.56))
	vbox.add_child(headphone_lbl)

	# Fullscreen jumpscare texture hidden until WARNING_DURATION elapses
	_scare_rect = TextureRect.new()
	_scare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scare_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scare_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_scare_rect.texture = GameConfig.load_texture_2d("res://jumpscare.jpg")
	_scare_rect.visible = false
	add_child(_scare_rect)

	_flash_rect = ColorRect.new()
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.color = Color(0.85, 0.04, 0.04, 0.0)
	_flash_rect.visible = false
	add_child(_flash_rect)

	_scream_player = AudioStreamPlayer.new()
	_scream_player.stream = GameConfig.load_audio_stream("res://catch_scream.ogg")
	_scream_player.volume_db = 4.0
	add_child(_scream_player)


func _make_headphone_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var col_main := Color(0.92, 0.84, 0.66, 1.0)
	var col_pad := Color(0.76, 0.22, 0.20, 1.0)
	var col_wave := Color(0.86, 0.76, 0.56, 0.72)

	var cx: float = 64.0
	var cy: float = 62.0

	for y in range(sz):
		for x in range(sz):
			var p := Vector2(float(x), float(y))

			# Upper headband arch (semicircle above earcups)
			var dx_h: float = p.x - cx
			var dy_h: float = p.y - cy
			var r_h: float = sqrt(dx_h * dx_h + dy_h * dy_h)
			if p.y <= cy + 6.0 and r_h >= 34.0 and r_h <= 43.0:
				var edge: float = minf(r_h - 34.0, 43.0 - r_h)
				var a: float = clampf(edge * 0.9, 0.0, 1.0)
				img.set_pixel(x, y, Color(col_main.r, col_main.g, col_main.b, a))
				continue

			# Top headband cushion highlight
			if p.y <= 32.0 and absf(dx_h) < 19.0 and r_h >= 32.0 and r_h <= 45.0:
				img.set_pixel(x, y, col_main)
				continue

			# Left and right earcups (rounded capsules)
			for sx: float in [-38.0, 38.0]:
				var cup_c: Vector2 = Vector2(cx + sx, cy + 16.0)
				var lx: float = absf(p.x - cup_c.x)
				var ly: float = absf(p.y - cup_c.y)
				if lx <= 10.5 and ly <= 18.0:
					var corner: float = maxf(lx - 4.5, 0.0) ** 2 + maxf(ly - 12.0, 0.0) ** 2
					if corner <= 36.0:
						var inner_cup: bool = (sx < 0.0 and p.x > cup_c.x + 2.0) or (sx > 0.0 and p.x < cup_c.x - 2.0)
						img.set_pixel(x, y, col_pad if inner_cup else col_main)
						break

			# Subtle outer sound waves on left and right
			for dir_s: float in [-1.0, 1.0]:
				var wc: Vector2 = Vector2(cx + dir_s * 44.0, cy + 16.0)
				var wd: float = p.distance_to(wc)
				var in_dir: bool = (p.x - wc.x) * dir_s > 4.0 and absf(p.y - wc.y) < 18.0
				if in_dir and ((wd >= 10.5 and wd <= 13.5) or (wd >= 16.5 and wd <= 19.0)):
					img.set_pixel(x, y, col_wave)

	return ImageTexture.create_from_image(img)
