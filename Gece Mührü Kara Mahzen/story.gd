extends Control

var _photo_frame: PanelContainer
var _loc_label: Label
var _title_label: Label
var _paragraphs: Array[RichTextLabel] = []
var _start_btn: Button
var _skip_hint: Label
var _ready_to_enter: bool = false
var _elapsed: float = 0.0
var _skipped: bool = false


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	GameConfig.play_menu_music()
	_build_story()
	_set_all_alpha(0.0)


func _process(delta: float) -> void:
	if _skipped:
		return
	_elapsed += delta
	_photo_frame.modulate.a = clampf(_elapsed / 1.4, 0.0, 1.0)
	_loc_label.modulate.a = clampf((_elapsed - 0.5) / 1.0, 0.0, 1.0)
	_title_label.modulate.a = clampf((_elapsed - 0.8) / 1.0, 0.0, 1.0)

	var delays := [1.5, 3.6, 5.8, 8.2]
	for i in range(_paragraphs.size()):
		_paragraphs[i].modulate.a = clampf((_elapsed - delays[i]) / 1.1, 0.0, 1.0)

	if _elapsed >= 9.6 and not _ready_to_enter:
		_mark_ready()
	elif _ready_to_enter:
		_start_btn.modulate.a = clampf((_elapsed - 9.6) / 0.8, 0.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not _ready_to_enter:
			_skip_story()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER or event.keycode == KEY_SPACE:
			if _ready_to_enter:
				_enter_maze()
			else:
				_skip_story()


func _set_all_alpha(a: float) -> void:
	_photo_frame.modulate.a = a
	_loc_label.modulate.a = a
	_title_label.modulate.a = a
	for p in _paragraphs:
		p.modulate.a = a
	_start_btn.modulate.a = maxf(a, 0.35)


func _skip_story() -> void:
	_skipped = true
	_set_all_alpha(1.0)
	_mark_ready()


func _mark_ready() -> void:
	_ready_to_enter = true
	_start_btn.disabled = false
	_start_btn.modulate.a = 1.0
	_skip_hint.visible = false


func _on_start_btn_pressed() -> void:
	if not _ready_to_enter:
		_skip_story()
	else:
		_enter_maze()


func _enter_maze() -> void:
	GameConfig.stop_menu_music()
	GameConfig.woke_from_prologue = false
	get_tree().change_scene_to_file("res://main.tscn")


func _build_story() -> void:
	var display_font: Font = GameConfig.load_font("res://display_font.ttf")
	var ui_font: Font = GameConfig.load_font("res://ui_font.ttf")

	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.025, 0.02, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.custom_minimum_size = Vector2(760, 0)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	center.add_child(vbox)

	# Photo Frame
	_photo_frame = PanelContainer.new()
	var frame_sb := StyleBoxFlat.new()
	frame_sb.bg_color = Color(0.04, 0.035, 0.03)
	frame_sb.border_color = Color(0.24, 0.14, 0.12)
	frame_sb.set_border_width_all(2)
	frame_sb.set_corner_radius_all(0)
	frame_sb.content_margin_left = 4
	frame_sb.content_margin_right = 4
	frame_sb.content_margin_top = 4
	frame_sb.content_margin_bottom = 4
	_photo_frame.add_theme_stylebox_override("panel", frame_sb)
	vbox.add_child(_photo_frame)

	var photo_rect := TextureRect.new()
	photo_rect.custom_minimum_size = Vector2(740, 240)
	photo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	photo_rect.texture = GameConfig.load_texture_2d("res://kosaca_story.jpg")
	photo_rect.modulate = Color(0.84, 0.80, 0.74, 1.0)
	_photo_frame.add_child(photo_rect)

	_loc_label = Label.new()
	_loc_label.text = "KARANLIKSU  ·  1983"
	_loc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if ui_font != null:
		_loc_label.add_theme_font_override("font", ui_font)
	_loc_label.add_theme_font_size_override("font_size", 12)
	_loc_label.add_theme_color_override("font_color", Color(0.58, 0.16, 0.14))
	vbox.add_child(_loc_label)

	_title_label = Label.new()
	_title_label.text = "KARA MAHZEN"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if display_font != null:
		_title_label.add_theme_font_override("font", display_font)
	_title_label.add_theme_font_size_override("font_size", 36)
	_title_label.add_theme_color_override("font_color", Color(0.76, 0.14, 0.12))
	_title_label.add_theme_color_override("font_shadow_color", Color(0.55, 0.0, 0.0, 0.55))
	_title_label.add_theme_constant_override("shadow_outline_size", 8)
	vbox.add_child(_title_label)

	var texts := [
		"1983 kışında eski medresenin altındaki Kara Mahzen mühürlendi; içeriden çıkmayı bekleyen bekçi bir gece geride yalnızca yarım yanmış bir gaz lambası bıraktı.",
		"Yıllar sonra mührün yeniden çatladığını fark eden genç imam [color=#e8d9a8]Yusuf Hoca[/color], köyü saran ağır gölgeyi durdurmak için tek başına taş koridorlara indi.",
		"Ancak mahzen kimseyi kolay kolay bırakmıyor. Kuzeydeki demir kapıyı açmak için odalara dağılmış koruyucu duaları, ardından Unutulan Arşiv'deki kayıp mühür sayfalarını bulmak zorundasın.",
		"[center][i][color=#d9a0a0]Karanlık sadece çıkışa kadar değil… Mühür kırıldığında neyin dışarı çıkacağını bilmiyorsun.[/color][/i][/center]"
	]

	for t in texts:
		var rtl := RichTextLabel.new()
		rtl.bbcode_enabled = true
		rtl.fit_content = true
		rtl.scroll_active = false
		rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rtl.custom_minimum_size = Vector2(740, 0)
		if ui_font != null:
			rtl.add_theme_font_override("normal_font", ui_font)
			rtl.add_theme_font_override("italics_font", ui_font)
			rtl.add_theme_font_override("bold_font", display_font if display_font != null else ui_font)
		rtl.add_theme_font_size_override("normal_font_size", 15)
		rtl.add_theme_font_size_override("italics_font_size", 15)
		rtl.add_theme_color_override("default_color", Color(0.80, 0.78, 0.73))
		rtl.text = t
		vbox.add_child(rtl)
		_paragraphs.append(rtl)

	var btn_box := HBoxContainer.new()
	btn_box.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(btn_box)

	_start_btn = Button.new()
	_start_btn.text = "KARANLIĞA ADIM AT"
	_start_btn.disabled = false
	_start_btn.focus_mode = Control.FOCUS_NONE
	_start_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_start_btn.custom_minimum_size = Vector2(280, 48)
	_start_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if display_font != null:
		_start_btn.add_theme_font_override("font", display_font)
	_start_btn.add_theme_font_size_override("font_size", 18)
	_start_btn.add_theme_color_override("font_color", Color(0.94, 0.90, 0.84))
	_start_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78))

	var sb_norm := StyleBoxFlat.new()
	sb_norm.bg_color = Color(0.08, 0.025, 0.025, 0.88)
	sb_norm.border_color = Color(0.74, 0.16, 0.14)
	sb_norm.border_width_left = 5
	sb_norm.border_width_right = 1
	sb_norm.border_width_top = 1
	sb_norm.border_width_bottom = 1
	sb_norm.set_corner_radius_all(0)
	_start_btn.add_theme_stylebox_override("normal", sb_norm)

	var sb_hov := StyleBoxFlat.new()
	sb_hov.bg_color = Color(0.18, 0.11, 0.035, 0.94)
	sb_hov.border_color = Color(0.96, 0.78, 0.38)
	sb_hov.border_width_left = 6
	sb_hov.border_width_right = 1
	sb_hov.border_width_top = 1
	sb_hov.border_width_bottom = 1
	sb_hov.set_corner_radius_all(0)
	_start_btn.add_theme_stylebox_override("hover", sb_hov)
	_start_btn.add_theme_stylebox_override("pressed", sb_hov)
	_start_btn.pressed.connect(_on_start_btn_pressed)
	btn_box.add_child(_start_btn)

	_skip_hint = Label.new()
	_skip_hint.text = "Geçmek için tıkla veya Space / Enter'a bas"
	_skip_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skip_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ui_font != null:
		_skip_hint.add_theme_font_override("font", ui_font)
	_skip_hint.add_theme_font_size_override("font_size", 12)
	_skip_hint.add_theme_color_override("font_color", Color(0.42, 0.40, 0.42))
	vbox.add_child(_skip_hint)
