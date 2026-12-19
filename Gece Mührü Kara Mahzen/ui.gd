extends CanvasLayer

signal resume_requested
signal replay_requested
signal main_menu_requested
signal transition_finished
signal inspect_closed(collect_pending: bool)

class SaveSpinner extends Control:
	var angle: float = 0.0

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			angle += delta * 5.2
			queue_redraw()

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var rad: float = minf(size.x, size.y) * 0.40
		draw_arc(center, rad, 0.0, TAU, 24, Color(0.24, 0.24, 0.28, 0.65), 2.5, true)
		draw_arc(center, rad, angle, angle + PI * 1.42, 24, Color(0.94, 0.94, 0.96, 0.96), 3.0, true)


var _notes_title_label: Label
var _notes_label: Label
var _battery_fill: ColorRect
var _mission_title_label: Label
var _status_label: Label

var _interact_panel: PanelContainer
var _interact_label: Label
var _banner_panel: PanelContainer
var _banner_label: Label
var _danger_tint: ColorRect

var _jumpscare_layer: Control
var _jumpscare_rect: TextureRect
var _jumpscare_flash: ColorRect
var _hit_flash_rect: ColorRect

var _trap_layer: Control
var _trap_rect: TextureRect
var _trap_flash: ColorRect

var _bug_layer: Control
var _bug_rect: TextureRect
var _bug_flash: ColorRect
var _bug_timer: float = 0.0

var _pause_overlay: ColorRect
var _game_over_root: Control
var _game_over_title: Label
var _game_over_desc: Label

var _ending_root: Control
var _ending_bg: TextureRect
var _ending_caption: Label
var _ending_flash: ColorRect
var _ending_final_box: Control
var _ending_final_desc: Label
var _ending_skip_btn: Button

var _banner_tween: Tween
var _trap_timer: float = 0.0
var _is_chasing: bool = false
var _proximity: float = 0.0
var _pulse_time: float = 0.0
var _jumpscare_active: bool = false

var _ending_active: bool = false
var _ending_time: float = 0.0
var _ending_final_shown: bool = false
var _ending_captions: Array[Dictionary] = []
var _fps_label: Label
var _fps_accum: float = 0.0

var _transition_root: Control
var _transition_active: bool = false
var _transition_timer: float = 0.0
var _wake_fade_rect: ColorRect
var _wake_sub_panel: PanelContainer
var _wake_sub_label: Label

var _inspect_root: ColorRect
var _inspect_viewer_frame: Control
var _inspect_visual_stage: Control
var _inspect_light_glow: TextureRect
var _inspect_hint_lbl: Label
var _inspect_badge: Label
var _inspect_title: Label
var _inspect_subtitle: Label
var _inspect_divider: ColorRect
var _inspect_picture_rect: TextureRect
var _inspect_scroll_card: Control
var _inspect_parchment_tex: TextureRect
var _inspect_thumb_tex: TextureRect
var _inspect_arabic_lbl: Label
var _inspect_picture_arabic_lbl: Label
var _inspect_scroll_body: Label
var _inspect_caption: Label
var _inspect_primary_btn: Button
var _inspect_secondary_btn: Button
var _inspect_active: bool = false
var _inspect_collect_mode: bool = false
var _inspect_zoom: float = 1.12
var _inspect_target_zoom: float = 1.12
var _inspect_hover_norm: Vector2 = Vector2.ZERO
var _inspect_pan: Vector2 = Vector2.ZERO
var _inspect_light_pos: Vector2 = Vector2(245.0, 290.0)
var _parchment_prayer_tex: ImageTexture = null
var _parchment_spell_tex: ImageTexture = null


var _display_font: Font = null
var _ui_font: Font = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_display_font = GameConfig.load_font("res://display_font.ttf")
	_ui_font = GameConfig.load_font("res://ui_font.ttf")
	_build_ui()


func _apply_font(ctrl: Control, f: Font) -> void:
	if ctrl != null and f != null:
		ctrl.add_theme_font_override("font", f)


func _input(event: InputEvent) -> void:
	if not _inspect_active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_close_inspect(false)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact") or event.keycode == KEY_E or event.keycode == KEY_SPACE or event.keycode == KEY_ENTER:
			_close_inspect(_inspect_collect_mode)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_inspect_target_zoom = clampf(_inspect_target_zoom + 0.18, 1.0, 2.50)
				_update_inspect_hint()
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_inspect_target_zoom = clampf(_inspect_target_zoom - 0.18, 1.0, 2.50)
				_update_inspect_hint()
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_LEFT and _inspect_viewer_frame:
				var lm: Vector2 = _inspect_viewer_frame.get_local_mouse_position()
				var fsz: Vector2 = _inspect_viewer_frame.size
				if lm.x >= 0.0 and lm.x <= fsz.x and lm.y >= 0.0 and lm.y <= fsz.y:
					_inspect_target_zoom = 1.85 if _inspect_target_zoom < 1.45 else 1.12
					_update_inspect_hint()
					get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _inspect_viewer_frame:
		var lm: Vector2 = _inspect_viewer_frame.get_local_mouse_position()
		var fsz: Vector2 = _inspect_viewer_frame.size
		if fsz.x > 10.0 and fsz.y > 10.0:
			var pad: float = 48.0
			if lm.x >= -pad and lm.x <= fsz.x + pad and lm.y >= -pad and lm.y <= fsz.y + pad:
				var nx: float = clampf((lm.x / fsz.x) * 2.0 - 1.0, -1.0, 1.0)
				var ny: float = clampf((lm.y / fsz.y) * 2.0 - 1.0, -1.0, 1.0)
				_inspect_hover_norm = Vector2(nx, ny)
				_inspect_light_pos = Vector2(clampf(lm.x, 0.0, fsz.x), clampf(lm.y, 0.0, fsz.y))


func _process(delta: float) -> void:
	if _fps_label:
		_fps_label.visible = GameConfig.show_fps
		if GameConfig.show_fps:
			_fps_accum += delta
			if _fps_accum >= 0.25:
				_fps_accum = 0.0
				_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	# Proximity + chase vignette pulse
	if _danger_tint and not _jumpscare_active and not _ending_active:
		var target_alpha := 0.0
		if _is_chasing:
			_pulse_time += delta * 6.0
			target_alpha = 0.14 + absf(sin(_pulse_time)) * 0.14
		elif _proximity > 0.25:
			_pulse_time += delta * 3.5
			target_alpha = (_proximity - 0.25) * 0.22
		_danger_tint.visible = target_alpha > 0.01
		_danger_tint.color.a = target_alpha

	# Catch jumpscare shake & red strobe
	if _jumpscare_active and _jumpscare_rect:
		_jumpscare_rect.pivot_offset = _jumpscare_rect.size * 0.5
		var z := randf_range(1.04, 1.13)
		_jumpscare_rect.scale = Vector2(z, z)
		_jumpscare_rect.position = Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0))
		_jumpscare_flash.color.a = 0.28 if int(Time.get_ticks_msec() / 70) % 2 == 0 else 0.04

	# Trap jumpscare countdown & shake
	if _trap_timer > 0.0:
		_trap_timer -= delta
		if _trap_rect:
			_trap_rect.pivot_offset = _trap_rect.size * 0.5
			var tz := randf_range(1.06, 1.14)
			_trap_rect.scale = Vector2(tz, tz)
			_trap_rect.position = Vector2(randf_range(-18.0, 18.0), randf_range(-14.0, 14.0))
			_trap_flash.color.a = 0.45 if int(Time.get_ticks_msec() / 65) % 2 == 0 else 0.10
		if _trap_timer <= 0.0 and _trap_layer:
			_trap_layer.visible = false

	# Chest/Container bug scare animation (scuttles across lens, snaps & darts away)
	if _bug_timer > 0.0:
		_bug_timer -= delta
		if _bug_rect:
			var prog: float = clampf(1.0 - (_bug_timer / 0.92), 0.0, 1.0)
			_bug_rect.pivot_offset = _bug_rect.size * 0.5
			var sc: float = 1.0
			var path_x: float = 0.0
			var path_y: float = 0.0
			if prog < 0.22:
				var u: float = prog / 0.22
				sc = lerpf(0.32, 1.24, u)
				path_y = lerpf(160.0, 10.0, u)
			elif prog < 0.78:
				var u2: float = (prog - 0.22) / 0.56
				sc = 1.24 + sin(u2 * PI * 3.0) * 0.14
				path_x = sin(u2 * PI * 2.5) * 95.0
				path_y = lerpf(10.0, -75.0, u2) + cos(u2 * PI * 5.0) * 26.0
			else:
				var u3: float = (prog - 0.78) / 0.22
				sc = lerpf(1.24, 0.75, u3)
				path_x = lerpf(75.0, 260.0, u3)
				path_y = lerpf(-75.0, -280.0, u3)
			_bug_rect.scale = Vector2(sc, sc)
			_bug_rect.rotation_degrees = sin(prog * PI * 14.0) * 18.0 + (28.0 if prog > 0.78 else 0.0)
			_bug_rect.position = Vector2(path_x + randf_range(-10.0, 10.0), path_y + randf_range(-10.0, 10.0))
			_bug_rect.modulate.a = clampf(lerpf(1.0, 0.0, maxf(0.0, (prog - 0.80) / 0.20)), 0.0, 1.0)
			_bug_flash.color.a = lerpf(0.38, 0.0, minf(prog * 1.6, 1.0))
		if _bug_timer <= 0.0 and _bug_layer:
			_bug_layer.visible = false

	# Ending cinematic timeline
	if _ending_active:
		_ending_time += delta
		var fl := maxf(0.0, 1.0 - _ending_time / 2.2)
		_ending_flash.color.a = fl

		if _ending_bg:
			var sc := 1.0 + minf(_ending_time / 16.0, 1.0) * 0.14
			_ending_bg.pivot_offset = _ending_bg.size * 0.5
			_ending_bg.scale = Vector2(sc, sc)
			var p := clampf(_ending_time / 12.0, 0.0, 1.0)
			_ending_bg.modulate = Color(lerpf(0.26, 0.48, p), lerpf(0.24, 0.18, p), lerpf(0.28, 0.18, p), 0.78)

		var active_cap: Dictionary = {}
		for cap in _ending_captions:
			if _ending_time >= float(cap["t0"]) and _ending_time <= float(cap["t1"]):
				active_cap = cap
				break

		if not active_cap.is_empty():
			_ending_caption.text = String(active_cap["text"])
			_ending_caption.add_theme_color_override("font_color", active_cap["color"] as Color)
			var a := minf(1.0, minf((_ending_time - float(active_cap["t0"])) / 0.6, (float(active_cap["t1"]) - _ending_time) / 0.6))
			_ending_caption.modulate.a = clampf(a, 0.0, 1.0)
		else:
			_ending_caption.modulate.a = 0.0

		if _ending_time >= 16.5 and not _ending_final_shown:
			_show_ending_final()

	if _transition_active:
		_transition_timer += delta
		if _transition_timer >= 2.2:
			_finish_transition()

	if _inspect_active and _inspect_visual_stage and _inspect_viewer_frame:
		_inspect_zoom = lerpf(_inspect_zoom, _inspect_target_zoom, clampf(delta * 10.0, 0.0, 1.0))
		var fsz: Vector2 = _inspect_viewer_frame.size
		if fsz.x > 10.0 and fsz.y > 10.0:
			_inspect_visual_stage.pivot_offset = fsz * 0.5
			_inspect_visual_stage.scale = Vector2(_inspect_zoom, _inspect_zoom)
			var max_x: float = maxf(26.0, fsz.x * (_inspect_zoom - 1.0) * 0.52 + 22.0)
			var max_y: float = maxf(46.0, fsz.y * (_inspect_zoom - 1.0) * 0.54 + 42.0)
			var target_pan := Vector2(-_inspect_hover_norm.x * max_x, -_inspect_hover_norm.y * max_y)
			_inspect_pan = _inspect_pan.lerp(target_pan, clampf(delta * 8.5, 0.0, 1.0))
			_inspect_visual_stage.position = _inspect_pan
		if _inspect_light_glow:
			_inspect_light_glow.position = _inspect_light_pos - _inspect_light_glow.size * 0.5


func set_stage_mode(stage_mode: String) -> void:
	if _mission_title_label:
		_mission_title_label.text = "GÖREV"
	if _status_label:
		_status_label.add_theme_color_override("font_color", Color(0.89, 0.89, 0.91))
	if stage_mode == "library":
		if _notes_title_label:
			_notes_title_label.text = "TOPLANAN BÜYÜLER"
		if _status_label:
			_status_label.text = "Büyüleri Bul"
	else:
		if _notes_title_label:
			_notes_title_label.text = "TOPLANAN DUALAR"
		if _status_label:
			_status_label.text = "Duaları Bul"


func update_counter(found: int, total: int) -> void:
	if _notes_label:
		_notes_label.text = "%d / %d" % [found, total]


func set_status_unlocked() -> void:
	if _status_label:
		_status_label.text = "Çıkış Kapısını [E] ile Aç!"
		_status_label.add_theme_color_override("font_color", Color(0.31, 0.80, 0.64))


func update_bars(battery: float, _stamina: float = 100.0, _exhausted: bool = false) -> void:
	if _battery_fill:
		_battery_fill.size.x = clampf(battery / 100.0, 0.0, 1.0) * 148.0
		if battery > 35.0:
			_battery_fill.color = Color(0.31, 0.80, 0.64)
		elif battery > 15.0:
			_battery_fill.color = Color(0.94, 0.65, 0.0)
		else:
			_battery_fill.color = Color(0.85, 0.13, 0.15)


func set_interact_prompt(prompt_text: String) -> void:
	if _interact_panel == null:
		return
	if prompt_text.is_empty():
		_interact_panel.visible = false
	else:
		_interact_label.text = prompt_text
		_interact_panel.visible = not _jumpscare_active and not _ending_active and not _inspect_active


func is_inspect_open() -> bool:
	return _inspect_active


func _update_inspect_hint() -> void:
	if _inspect_hint_lbl == null:
		return
	var act_txt: String = "[E] Al ve Kapat" if _inspect_collect_mode else "[E] Kapat"
	_inspect_hint_lbl.text = "[Fare] İncele   ·   [Tekerlek/Tık] Yakınlaştır (%.1fx)   ·   %s   ·   [ESC] Kapat" % [_inspect_target_zoom, act_txt]


func show_inspect(mode: String, title: String, subtitle: String, arabic_word: String, caption: String, tex: Texture2D, accent: Color, collect_mode: bool) -> void:
	if _inspect_root == null:
		return
	_inspect_active = true
	_inspect_collect_mode = collect_mode
	_inspect_zoom = 1.12
	_inspect_target_zoom = 1.12
	_inspect_hover_norm = Vector2.ZERO
	_inspect_pan = Vector2.ZERO
	if _inspect_viewer_frame:
		_inspect_light_pos = _inspect_viewer_frame.size * 0.5
	if _interact_panel:
		_interact_panel.visible = false
	if _banner_panel:
		_banner_panel.visible = false

	_inspect_title.text = title
	_inspect_subtitle.text = subtitle
	_inspect_subtitle.visible = not subtitle.is_empty()
	_inspect_caption.text = caption
	_inspect_caption.visible = true
	if _inspect_divider:
		_inspect_divider.color = Color(0.92, 0.90, 0.84, 0.78)

	if mode == "prayer":
		_inspect_badge.text = "NOT:"
		_inspect_badge.add_theme_color_override("font_color", Color(0.96, 0.92, 0.82))
		_inspect_picture_rect.visible = false
		if _inspect_picture_arabic_lbl:
			_inspect_picture_arabic_lbl.visible = false
		_inspect_scroll_card.visible = true
		if _parchment_prayer_tex == null:
			_parchment_prayer_tex = _create_aged_parchment_texture(false)
		if _inspect_parchment_tex:
			_inspect_parchment_tex.texture = _parchment_prayer_tex
		if _inspect_thumb_tex:
			_inspect_thumb_tex.texture = _parchment_prayer_tex
			_inspect_thumb_tex.visible = true
		_inspect_arabic_lbl.text = arabic_word
		_inspect_arabic_lbl.add_theme_color_override("font_color", Color(0.18, 0.08, 0.04))
		_inspect_scroll_body.text = "\"%s\"" % caption
		_inspect_scroll_body.add_theme_color_override("font_color", Color(0.12, 0.08, 0.05))
		_inspect_caption.text = "Kadim parşömen mührüyle korunmuş kutsal dua:\n\n\"%s\"" % caption
	elif mode == "spell":
		_inspect_badge.text = "NOT:"
		_inspect_badge.add_theme_color_override("font_color", Color(0.92, 0.84, 0.94))
		_inspect_picture_rect.visible = false
		if _inspect_picture_arabic_lbl:
			_inspect_picture_arabic_lbl.visible = false
		_inspect_scroll_card.visible = true
		if _parchment_spell_tex == null:
			_parchment_spell_tex = _create_aged_parchment_texture(true)
		if _inspect_parchment_tex:
			_inspect_parchment_tex.texture = _parchment_spell_tex
		if _inspect_thumb_tex:
			_inspect_thumb_tex.texture = _parchment_spell_tex
			_inspect_thumb_tex.visible = true
		_inspect_arabic_lbl.text = arabic_word
		_inspect_arabic_lbl.add_theme_color_override("font_color", Color(0.38, 0.03, 0.04))
		_inspect_scroll_body.text = caption
		_inspect_scroll_body.add_theme_color_override("font_color", Color(0.14, 0.04, 0.04))
		_inspect_caption.text = "Deri ciltli kara büyü kitabından koparılmış kadim yazma:\n\n%s" % caption
	elif mode == "book":
		_inspect_badge.text = "NOT:"
		_inspect_badge.add_theme_color_override("font_color", Color(0.95, 0.88, 0.72))
		_inspect_scroll_card.visible = false
		_inspect_picture_rect.visible = true
		_inspect_picture_rect.texture = tex
		_inspect_picture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if _inspect_thumb_tex:
			_inspect_thumb_tex.texture = tex
			_inspect_thumb_tex.visible = tex != null
		if _inspect_picture_arabic_lbl:
			_inspect_picture_arabic_lbl.visible = false
	else:
		_inspect_badge.text = "NOT:"
		_inspect_badge.add_theme_color_override("font_color", Color(0.96, 0.82, 0.76))
		_inspect_scroll_card.visible = false
		_inspect_picture_rect.visible = true
		_inspect_picture_rect.texture = tex
		_inspect_picture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if _inspect_thumb_tex:
			_inspect_thumb_tex.texture = tex
			_inspect_thumb_tex.visible = tex != null
		if _inspect_picture_arabic_lbl:
			_inspect_picture_arabic_lbl.visible = not arabic_word.is_empty()
			_inspect_picture_arabic_lbl.text = arabic_word

	if collect_mode:
		_inspect_primary_btn.text = "AL VE KAPAT [E]"
		_inspect_secondary_btn.visible = true
		_inspect_secondary_btn.text = "BIRAK [ESC]"
	else:
		_inspect_primary_btn.text = "KAPAT [E]"
		_inspect_secondary_btn.visible = false

	_update_inspect_hint()
	_inspect_root.visible = true
	_inspect_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_inspect_root, "modulate:a", 1.0, 0.18)


func _close_inspect(collect_it: bool) -> void:
	if not _inspect_active:
		return
	_inspect_active = false
	_inspect_collect_mode = false
	if _inspect_root:
		_inspect_root.visible = false
	inspect_closed.emit(collect_it)


func set_danger_state(chasing: bool) -> void:
	_is_chasing = chasing


func set_proximity_vignette(prox: float) -> void:
	_proximity = prox


func show_banner(text: String, duration_ms: float = 5600.0) -> void:
	if _banner_panel == null:
		return
	var effective_ms: float = maxf(duration_ms, 5200.0)
	_banner_label.text = text
	if _banner_tween and _banner_tween.is_running():
		_banner_tween.kill()
	_banner_panel.visible = true
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.35)
	_banner_tween.tween_interval(effective_ms / 1000.0)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.65)
	_banner_tween.tween_callback(func(): _banner_panel.visible = false)


func play_wake_from_black(subtitle_text: String, hold_sec: float = 7.6) -> void:
	if _wake_fade_rect != null:
		_wake_fade_rect.visible = true
		_wake_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
		var ftw := create_tween()
		ftw.tween_property(_wake_fade_rect, "color:a", 0.0, 1.65)
		ftw.tween_callback(func():
			if is_instance_valid(_wake_fade_rect):
				_wake_fade_rect.visible = false
		)
	if _wake_sub_panel != null and _wake_sub_label != null:
		_wake_sub_panel.visible = true
		_wake_sub_panel.modulate.a = 0.0
		_wake_sub_label.text = subtitle_text
		_wake_sub_label.visible_ratio = 0.0
		var type_dur: float = clampf(float(subtitle_text.length()) * 0.035, 0.85, 2.4)
		var stw := create_tween()
		stw.tween_interval(0.50)
		stw.tween_property(_wake_sub_panel, "modulate:a", 1.0, 0.40)
		stw.parallel().tween_property(_wake_sub_label, "visible_ratio", 1.0, type_dur)
		stw.tween_interval(hold_sec)
		stw.tween_property(_wake_sub_panel, "modulate:a", 0.0, 0.75)
		stw.tween_callback(func():
			if is_instance_valid(_wake_sub_panel):
				_wake_sub_panel.visible = false
		)


func show_trap_scare(duration: float = 0.65) -> void:
	if _trap_layer == null:
		return
	_trap_timer = duration
	_trap_layer.visible = true


func show_bug_scare(duration: float = 0.92) -> void:
	if _bug_layer == null or _jumpscare_active:
		return
	_bug_timer = duration
	if _bug_rect:
		_bug_rect.modulate.a = 1.0
		_bug_rect.rotation_degrees = 0.0
	_bug_layer.visible = true


func flash_catch_hit() -> void:
	if _hit_flash_rect == null:
		return
	_hit_flash_rect.visible = true
	_hit_flash_rect.color = Color(0.75, 0.02, 0.02, 0.78)
	var tw := create_tween()
	tw.tween_property(_hit_flash_rect, "color:a", 0.18, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func show_catch_jumpscare() -> void:
	_jumpscare_active = true
	_is_chasing = false
	_trap_timer = 0.0
	_bug_timer = 0.0
	if _trap_layer: _trap_layer.visible = false
	if _bug_layer: _bug_layer.visible = false
	if _danger_tint: _danger_tint.visible = false
	if _hit_flash_rect: _hit_flash_rect.visible = false
	if _interact_panel: _interact_panel.visible = false
	if _banner_panel: _banner_panel.visible = false
	if _pause_overlay: _pause_overlay.visible = false
	if _jumpscare_layer: _jumpscare_layer.visible = true


func hide_catch_jumpscare() -> void:
	_jumpscare_active = false
	if _jumpscare_layer:
		_jumpscare_layer.visible = false


func show_game_over(reason: String, stage_label: String, diff_label: String, found_count: int, total_count: int) -> void:
	_jumpscare_active = false
	_is_chasing = false
	_trap_timer = 0.0
	_bug_timer = 0.0
	if _jumpscare_layer: _jumpscare_layer.visible = false
	if _trap_layer: _trap_layer.visible = false
	if _bug_layer: _bug_layer.visible = false
	if _danger_tint: _danger_tint.visible = false
	if _hit_flash_rect: _hit_flash_rect.visible = false
	if _interact_panel: _interact_panel.visible = false
	if _banner_panel: _banner_panel.visible = false
	if _pause_overlay: _pause_overlay.visible = false

	var item_word: String = "Büyü" if GameConfig.current_stage == "library" else "Dua"
	if _game_over_title:
		_game_over_title.text = "YAKALANDIN!"
		_game_over_title.add_theme_color_override("font_color", Color(0.86, 0.12, 0.12))
	if _game_over_desc:
		_game_over_desc.text = "%s içinde varlık seni yakaladı.\nZorluk: %s  ·  Toplanan %s: %d / %d" % [stage_label, diff_label, item_word, found_count, total_count]
	if _game_over_root:
		_game_over_root.visible = true
		_game_over_root.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_game_over_root, "modulate:a", 1.0, 0.35)


func set_pause_visible(is_visible: bool) -> void:
	if _pause_overlay:
		_pause_overlay.visible = is_visible


func start_ending_sequence(notes_count: int, diff_label: String) -> void:
	_ending_active = true
	_ending_time = 0.0
	_ending_final_shown = false
	_is_chasing = false
	if _danger_tint: _danger_tint.visible = false
	if _interact_panel: _interact_panel.visible = false
	if _banner_panel: _banner_panel.visible = false

	_ending_captions = [
		{"t0": 0.4, "t1": 3.8, "text": "Yusuf Hoca son mühür sayfasını okuyup demir kapıyı açtığında, dışarıdan sabah rüzgarı değil… ağır bir kül kokusu geldi.", "color": Color(0.90, 0.86, 0.80)},
		{"t0": 4.1, "t1": 7.6, "text": "Arkasındaki çığlık bıçak gibi kesildi. Taş koridordaki ayak sesleri tamamen sustu…", "color": Color(0.82, 0.78, 0.74)},
		{"t0": 7.9, "t1": 11.4, "text": "Fenerin camına düşen yansımasına baktı. Kapının ardında bekleyen yüz artık kendisine aitti.", "color": Color(0.92, 0.44, 0.38)},
		{"t0": 11.7, "t1": 16.0, "text": "Lanet bozulmadı… Kara Mahzen sadece yeni bekçisini seçti.", "color": Color(0.96, 0.62, 0.46)},
	]

	_ending_final_desc.text = "%d dua ve %d mühür sayfasını (%s) tamamladın… ama demir kapı arkandan kapandı. Artık feneri tutan da, karanlıkta bekleyen de sensin." % [notes_count, notes_count, diff_label]
	_ending_final_box.visible = false
	_ending_skip_btn.visible = true
	_ending_root.visible = true


func start_stage_transition(_next_stage: String, _notes_count: int, _diff_label: String) -> void:
	_transition_active = true
	_transition_timer = 0.0
	_is_chasing = false
	if _danger_tint: _danger_tint.visible = false
	if _interact_panel: _interact_panel.visible = false
	if _banner_panel: _banner_panel.visible = false
	if _transition_root:
		_transition_root.visible = true
		_transition_root.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(_transition_root, "modulate:a", 1.0, 0.35)


func _finish_transition() -> void:
	if not _transition_active:
		return
	_transition_active = false
	transition_finished.emit()


func _show_ending_final() -> void:
	_ending_final_shown = true
	_ending_skip_btn.visible = false
	_ending_final_box.visible = true
	_ending_final_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_ending_final_box, "modulate:a", 1.0, 1.0)


func _make_box(bg: Color, border: Color, bw: int = 1, rad: int = 0, pad_x: int = 16, pad_y: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _make_strip_box(bg: Color, accent: Color, left_w: int = 4, other_w: int = 1, pad_l: int = 16, pad_r: int = 16, pad_y: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = accent
	sb.border_width_left = left_w
	sb.border_width_top = other_w
	sb.border_width_right = other_w
	sb.border_width_bottom = other_w
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_l
	sb.content_margin_right = pad_r
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 0a. Photorealistic Optical Lens / Bodycam Grain & Vignette Shader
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

	# 0. Red danger proximity vignette
	_danger_tint = ColorRect.new()
	_danger_tint.visible = false
	_danger_tint.color = Color(0.75, 0.02, 0.02, 0.0)
	_danger_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_danger_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_danger_tint)

	# 1. Top HUD Bar: Left [Toplanan Dualar + Gaz Lambası] <---> Right [Görev]
	var hud_row := HBoxContainer.new()
	hud_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	hud_row.offset_left = 18
	hud_row.offset_top = 16
	hud_row.offset_right = -18
	hud_row.offset_bottom = 100
	hud_row.add_theme_constant_override("separation", 12)
	hud_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud_row)

	var hud_style := _make_strip_box(Color(0.022, 0.020, 0.025, 0.84), Color(0.42, 0.18, 0.16, 0.82), 3, 1, 14, 14, 9)
	var hud_small_style := _make_strip_box(Color(0.022, 0.020, 0.025, 0.84), Color(0.68, 0.50, 0.24, 0.82), 3, 1, 12, 12, 6)

	# Box 1 (Far Top-Left): Toplanan Dualar
	var box1 := PanelContainer.new()
	box1.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box1.add_theme_stylebox_override("panel", hud_style)
	box1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_row.add_child(box1)
	var v1 := VBoxContainer.new()
	box1.add_child(v1)
	_notes_title_label = Label.new()
	_notes_title_label.text = "TOPLANAN DUALAR"
	_apply_font(_notes_title_label, _ui_font)
	_notes_title_label.add_theme_font_size_override("font_size", 11)
	_notes_title_label.add_theme_color_override("font_color", Color(0.56, 0.52, 0.48))
	v1.add_child(_notes_title_label)
	_notes_label = Label.new()
	_notes_label.text = "0 / 5"
	_apply_font(_notes_label, _display_font)
	_notes_label.add_theme_font_size_override("font_size", 21)
	_notes_label.add_theme_color_override("font_color", Color(0.91, 0.89, 0.85))
	v1.add_child(_notes_label)

	# Box 2 (Next to Box 1 on Top-Left): Gaz Lambası
	var box2 := PanelContainer.new()
	box2.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box2.add_theme_stylebox_override("panel", hud_style)
	box2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_row.add_child(box2)
	var v2 := VBoxContainer.new()
	v2.add_theme_constant_override("separation", 5)
	box2.add_child(v2)

	var t2a := Label.new()
	t2a.text = "GAZ LAMBASI"
	_apply_font(t2a, _ui_font)
	t2a.add_theme_font_size_override("font_size", 11)
	t2a.add_theme_color_override("font_color", Color(0.56, 0.52, 0.48))
	v2.add_child(t2a)

	var bat_bg := ColorRect.new()
	bat_bg.custom_minimum_size = Vector2(150, 10)
	bat_bg.color = Color(0.08, 0.07, 0.08)
	v2.add_child(bat_bg)
	_battery_fill = ColorRect.new()
	_battery_fill.position = Vector2(1, 1)
	_battery_fill.size = Vector2(148, 8)
	_battery_fill.color = Color(0.31, 0.80, 0.64)
	bat_bg.add_child(_battery_fill)

	# Expanding Spacer between left and right HUD pairs
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_row.add_child(spacer)

	# Box 4 (Far Top-Right, Compact Small Box): GÖREV
	var box4 := PanelContainer.new()
	box4.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box4.add_theme_stylebox_override("panel", hud_small_style)
	box4.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_row.add_child(box4)
	var v4 := VBoxContainer.new()
	v4.add_theme_constant_override("separation", 2)
	box4.add_child(v4)
	_mission_title_label = Label.new()
	_mission_title_label.text = "GÖREV"
	_apply_font(_mission_title_label, _ui_font)
	_mission_title_label.add_theme_font_size_override("font_size", 10)
	_mission_title_label.add_theme_color_override("font_color", Color(0.76, 0.58, 0.28))
	v4.add_child(_mission_title_label)
	_status_label = Label.new()
	_status_label.text = "Duaları Bul"
	_apply_font(_status_label, _display_font)
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.90, 0.88, 0.84))
	v4.add_child(_status_label)

	# 1b. Optional minimal FPS counter (top-right)
	_fps_label = Label.new()
	_fps_label.visible = GameConfig.show_fps
	_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_fps_label.offset_left = -110
	_fps_label.offset_top = 18
	_fps_label.offset_right = -24
	_fps_label.offset_bottom = 42
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_fps_label, _ui_font)
	_fps_label.add_theme_font_size_override("font_size", 13)
	_fps_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.66, 0.88))
	_fps_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.90))
	_fps_label.add_theme_constant_override("shadow_offset_x", 1)
	_fps_label.add_theme_constant_override("shadow_offset_y", 1)
	root.add_child(_fps_label)

	# 2. Subtle Neutral Center Reticle (no bright yellow spot)
	var reticle := ColorRect.new()
	reticle.size = Vector2(3, 3)
	reticle.color = Color(0.85, 0.85, 0.88, 0.25)
	reticle.set_anchors_preset(Control.PRESET_CENTER)
	reticle.offset_left = -1.5
	reticle.offset_top = -1.5
	reticle.offset_right = 1.5
	reticle.offset_bottom = 1.5
	reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(reticle)

	# 4. Closet Hint Prompt
	_interact_panel = PanelContainer.new()
	_interact_panel.visible = false
	_interact_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interact_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_interact_panel.offset_left = -175
	_interact_panel.offset_right = 175
	_interact_panel.offset_top = -108
	_interact_panel.offset_bottom = -72
	_interact_panel.add_theme_stylebox_override("panel", _make_strip_box(Color(0.02, 0.035, 0.028, 0.88), Color(0.28, 0.64, 0.48), 4, 1, 14, 14, 6))
	root.add_child(_interact_panel)
	_interact_label = Label.new()
	_interact_label.text = "[E] Dolaba Gir"
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_interact_label, _ui_font)
	_interact_label.add_theme_font_size_override("font_size", 14)
	_interact_label.add_theme_color_override("font_color", Color(0.76, 0.90, 0.82))
	_interact_panel.add_child(_interact_label)

	# 5. Cinematic Bottom Message Subtitles (Warm Ivory/Amber over soft dark scrim, zero boxy border)
	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_banner_panel.offset_left = -430
	_banner_panel.offset_right = 430
	_banner_panel.offset_top = -92
	_banner_panel.offset_bottom = -24
	_banner_panel.add_theme_stylebox_override("panel", _make_box(Color(0.0, 0.0, 0.0, 0.36), Color(0.0, 0.0, 0.0, 0.0), 0, 2, 24, 10))
	root.add_child(_banner_panel)
	_banner_label = Label.new()
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_banner_label, _ui_font)
	_banner_label.add_theme_font_size_override("font_size", 18)
	_banner_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.68))
	_banner_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_banner_label.add_theme_constant_override("shadow_offset_x", 1)
	_banner_label.add_theme_constant_override("shadow_offset_y", 2)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_banner_label.add_theme_constant_override("outline_size", 3)
	_banner_panel.add_child(_banner_label)

	# 5b. Wake-from-Prologue Subtitle & Fade Rect
	_wake_sub_panel = PanelContainer.new()
	_wake_sub_panel.visible = false
	_wake_sub_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wake_sub_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_wake_sub_panel.offset_left = -430
	_wake_sub_panel.offset_right = 430
	_wake_sub_panel.offset_top = -96
	_wake_sub_panel.offset_bottom = -24
	_wake_sub_panel.add_theme_stylebox_override("panel", _make_box(Color(0.0, 0.0, 0.0, 0.40), Color(0.0, 0.0, 0.0, 0.0), 0, 2, 24, 10))
	root.add_child(_wake_sub_panel)

	_wake_sub_label = Label.new()
	_wake_sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wake_sub_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wake_sub_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_wake_sub_label, _ui_font)
	_wake_sub_label.add_theme_font_size_override("font_size", 19)
	_wake_sub_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.72))
	_wake_sub_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.96))
	_wake_sub_label.add_theme_constant_override("shadow_offset_x", 1)
	_wake_sub_label.add_theme_constant_override("shadow_offset_y", 2)
	_wake_sub_label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	_wake_sub_label.add_theme_constant_override("outline_size", 3)
	_wake_sub_panel.add_child(_wake_sub_label)

	_wake_fade_rect = ColorRect.new()
	_wake_fade_rect.visible = false
	_wake_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_wake_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wake_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_wake_fade_rect)

	# 6. Trap Jumpscare Overlay (trapscare.jpg)
	_trap_layer = Control.new()
	_trap_layer.visible = false
	_trap_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trap_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_trap_layer)

	_trap_rect = TextureRect.new()
	_trap_rect.texture = GameConfig.load_texture_2d("res://trapscare.jpg")
	_trap_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trap_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_trap_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trap_layer.add_child(_trap_rect)

	_trap_flash = ColorRect.new()
	_trap_flash.color = Color(0.82, 0.0, 0.0, 0.35)
	_trap_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_trap_layer.add_child(_trap_flash)

	# 6b. Monster Strike Blood Flash
	_hit_flash_rect = ColorRect.new()
	_hit_flash_rect.visible = false
	_hit_flash_rect.color = Color(0.75, 0.02, 0.02, 0.0)
	_hit_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hit_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hit_flash_rect)

	# 7. Catch Jumpscare Overlay (jumpscare.jpg)
	_jumpscare_layer = Control.new()
	_jumpscare_layer.visible = false
	_jumpscare_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_jumpscare_layer)

	_jumpscare_rect = TextureRect.new()
	_jumpscare_rect.texture = GameConfig.load_texture_2d("res://jumpscare.jpg")
	_jumpscare_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jumpscare_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_jumpscare_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_layer.add_child(_jumpscare_rect)

	_jumpscare_flash = ColorRect.new()
	_jumpscare_flash.color = Color(0.82, 0.0, 0.0, 0.35)
	_jumpscare_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_jumpscare_layer.add_child(_jumpscare_flash)

	# 7b. Chest Bug Jumpscare Overlay
	_bug_layer = Control.new()
	_bug_layer.visible = false
	_bug_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bug_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bug_layer)

	_bug_rect = TextureRect.new()
	_bug_rect.texture = _create_bug_scare_texture()
	_bug_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bug_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_bug_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bug_layer.add_child(_bug_rect)

	_bug_flash = ColorRect.new()
	_bug_flash.color = Color(0.65, 0.04, 0.02, 0.25)
	_bug_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bug_layer.add_child(_bug_flash)

	# 8. ESC Pause Menu ("DURAKLATILDI")
	_pause_overlay = ColorRect.new()
	_pause_overlay.visible = false
	_pause_overlay.color = Color(0.0, 0.0, 0.0, 0.78)
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_pause_overlay)

	var p_center := CenterContainer.new()
	p_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	p_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_overlay.add_child(p_center)

	var p_vbox := VBoxContainer.new()
	p_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	p_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_vbox.add_theme_constant_override("separation", 12)
	p_center.add_child(p_vbox)

	var p_title := Label.new()
	p_title.text = "DURAKLATILDI"
	p_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(p_title, _display_font)
	p_title.add_theme_font_size_override("font_size", 38)
	p_title.add_theme_color_override("font_color", Color(0.76, 0.14, 0.12))
	p_vbox.add_child(p_title)

	var btn_specs := [
		["DEVAM ET", Color(0.08, 0.025, 0.025, 0.90), Color(0.76, 0.18, 0.16), func(): resume_requested.emit()],
		["YENİDEN BAŞLA", Color(0.03, 0.03, 0.035, 0.88), Color(0.40, 0.36, 0.32), func(): replay_requested.emit()],
		["ANA MENÜ", Color(0.03, 0.03, 0.035, 0.88), Color(0.40, 0.36, 0.32), func(): main_menu_requested.emit()],
	]
	for b_spec in btn_specs:
		var bg_col := b_spec[1] as Color
		var border_col := b_spec[2] as Color
		var cb := b_spec[3] as Callable
		var b := Button.new()
		b.text = String(b_spec[0])
		b.focus_mode = Control.FOCUS_NONE
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.custom_minimum_size = Vector2(320, 48)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_apply_font(b, _display_font)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
		b.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78))
		b.add_theme_stylebox_override("normal", _make_strip_box(bg_col, border_col, 4, 1, 20, 20, 11))
		b.add_theme_stylebox_override("hover", _make_strip_box(Color(0.18, 0.11, 0.035, 0.92), Color(0.96, 0.78, 0.38), 6, 1, 24, 20, 11))
		b.pressed.connect(cb)
		p_vbox.add_child(b)

	# 8b. In-Game Death / Game Over Overlay ("YAKALANDIN!" / "ŞAFAK SÖKTÜ")
	_game_over_root = ColorRect.new()
	_game_over_root.visible = false
	_game_over_root.color = Color(0.02, 0.0, 0.0, 0.88)
	_game_over_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_game_over_root)

	var go_center := CenterContainer.new()
	go_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	go_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_over_root.add_child(go_center)

	var go_panel := PanelContainer.new()
	go_panel.custom_minimum_size = Vector2(520, 260)
	go_panel.add_theme_stylebox_override("panel", _make_box(Color(0.035, 0.015, 0.015, 0.95), Color(0.68, 0.16, 0.14), 2, 0, 32, 28))
	go_center.add_child(go_panel)

	var go_vbox := VBoxContainer.new()
	go_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	go_vbox.add_theme_constant_override("separation", 18)
	go_panel.add_child(go_vbox)

	_game_over_title = Label.new()
	_game_over_title.text = "YAKALANDIN!"
	_game_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(_game_over_title, _display_font)
	_game_over_title.add_theme_font_size_override("font_size", 42)
	_game_over_title.add_theme_color_override("font_color", Color(0.86, 0.12, 0.12))
	go_vbox.add_child(_game_over_title)

	_game_over_desc = Label.new()
	_game_over_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_game_over_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_game_over_desc, _ui_font)
	_game_over_desc.add_theme_font_size_override("font_size", 16)
	_game_over_desc.add_theme_color_override("font_color", Color(0.88, 0.86, 0.84))
	go_vbox.add_child(_game_over_desc)

	var go_btns := HBoxContainer.new()
	go_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	go_btns.add_theme_constant_override("separation", 16)
	go_vbox.add_child(go_btns)

	var go_retry := Button.new()
	go_retry.text = "TEKRAR BAŞLA"
	go_retry.focus_mode = Control.FOCUS_NONE
	go_retry.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	go_retry.custom_minimum_size = Vector2(200, 48)
	go_retry.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(go_retry, _display_font)
	go_retry.add_theme_font_size_override("font_size", 17)
	go_retry.add_theme_color_override("font_color", Color(0.95, 0.91, 0.85))
	go_retry.add_theme_stylebox_override("normal", _make_strip_box(Color(0.10, 0.025, 0.025, 0.92), Color(0.76, 0.18, 0.16), 4, 1, 20, 20, 10))
	go_retry.add_theme_stylebox_override("hover", _make_strip_box(Color(0.20, 0.12, 0.04, 0.95), Color(0.96, 0.78, 0.38), 6, 1, 22, 20, 10))
	go_retry.pressed.connect(func(): replay_requested.emit())
	go_btns.add_child(go_retry)

	var go_menu := Button.new()
	go_menu.text = "ANA MENÜ"
	go_menu.focus_mode = Control.FOCUS_NONE
	go_menu.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	go_menu.custom_minimum_size = Vector2(165, 48)
	go_menu.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(go_menu, _display_font)
	go_menu.add_theme_font_size_override("font_size", 17)
	go_menu.add_theme_color_override("font_color", Color(0.86, 0.83, 0.78))
	go_menu.add_theme_stylebox_override("normal", _make_strip_box(Color(0.04, 0.04, 0.045, 0.90), Color(0.42, 0.38, 0.34), 3, 1, 20, 20, 10))
	go_menu.add_theme_stylebox_override("hover", _make_strip_box(Color(0.16, 0.10, 0.035, 0.94), Color(0.96, 0.78, 0.38), 5, 1, 22, 20, 10))
	go_menu.pressed.connect(func(): main_menu_requested.emit())
	go_btns.add_child(go_menu)

	# 9. Ending Twist Screen ("MÜHÜR SENDE KALDI")
	_ending_root = Control.new()
	_ending_root.visible = false
	_ending_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_ending_root)

	var end_black := ColorRect.new()
	end_black.color = Color(0.03, 0.025, 0.02, 1.0)
	end_black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_root.add_child(end_black)

	_ending_bg = TextureRect.new()
	_ending_bg.texture = GameConfig.load_texture_2d("res://kosaca_story.jpg")
	_ending_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ending_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_ending_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_root.add_child(_ending_bg)

	_ending_caption = Label.new()
	_ending_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ending_caption.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_ending_caption.offset_top = -120
	_ending_caption.offset_bottom = -50
	_apply_font(_ending_caption, _ui_font)
	_ending_caption.add_theme_font_size_override("font_size", 24)
	_ending_root.add_child(_ending_caption)

	_ending_flash = ColorRect.new()
	_ending_flash.color = Color(0.18, 0.02, 0.02, 1.0)
	_ending_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(_ending_flash)

	_ending_skip_btn = Button.new()
	_ending_skip_btn.text = "GEÇ"
	_ending_skip_btn.focus_mode = Control.FOCUS_NONE
	_ending_skip_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_ending_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_ending_skip_btn.offset_left = -110
	_ending_skip_btn.offset_top = -66
	_ending_skip_btn.offset_right = -24
	_ending_skip_btn.offset_bottom = -24
	_apply_font(_ending_skip_btn, _display_font)
	_ending_skip_btn.add_theme_stylebox_override("normal", _make_strip_box(Color(0.0, 0.0, 0.0, 0.65), Color(0.55, 0.45, 0.30), 3, 1, 14, 14, 6))
	_ending_skip_btn.pressed.connect(_show_ending_final)
	_ending_root.add_child(_ending_skip_btn)

	_ending_final_box = CenterContainer.new()
	_ending_final_box.visible = false
	_ending_final_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ending_final_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ending_root.add_child(_ending_final_box)

	var ef_panel := PanelContainer.new()
	ef_panel.custom_minimum_size = Vector2(600, 260)
	ef_panel.add_theme_stylebox_override("panel", _make_box(Color(0.035, 0.025, 0.018, 0.88), Color(0.84, 0.66, 0.32), 2, 0, 32, 28))
	_ending_final_box.add_child(ef_panel)

	var ef_vbox := VBoxContainer.new()
	ef_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	ef_vbox.add_theme_constant_override("separation", 18)
	ef_panel.add_child(ef_vbox)

	var ef_title := Label.new()
	ef_title.text = "MÜHÜR SENDE KALDI"
	ef_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(ef_title, _display_font)
	ef_title.add_theme_font_size_override("font_size", 40)
	ef_title.add_theme_color_override("font_color", Color(0.92, 0.42, 0.34))
	ef_vbox.add_child(ef_title)

	_ending_final_desc = Label.new()
	_ending_final_desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending_final_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_ending_final_desc, _ui_font)
	_ending_final_desc.add_theme_font_size_override("font_size", 17)
	_ending_final_desc.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78))
	ef_vbox.add_child(_ending_final_desc)

	var ef_btns := HBoxContainer.new()
	ef_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	ef_btns.add_theme_constant_override("separation", 16)
	ef_vbox.add_child(ef_btns)

	var again_btn := Button.new()
	again_btn.text = "YENİDEN OYNA"
	again_btn.focus_mode = Control.FOCUS_NONE
	again_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	again_btn.custom_minimum_size = Vector2(190, 48)
	_apply_font(again_btn, _display_font)
	again_btn.add_theme_font_size_override("font_size", 17)
	again_btn.add_theme_stylebox_override("normal", _make_strip_box(Color(0.18, 0.12, 0.04, 0.90), Color(0.88, 0.68, 0.32), 4, 1, 20, 20, 10))
	again_btn.add_theme_stylebox_override("hover", _make_strip_box(Color(0.28, 0.19, 0.06, 0.95), Color(1.0, 0.84, 0.44), 6, 1, 22, 20, 10))
	again_btn.pressed.connect(func(): replay_requested.emit())
	ef_btns.add_child(again_btn)

	var end_menu_btn := Button.new()
	end_menu_btn.text = "ANA MENÜ"
	end_menu_btn.focus_mode = Control.FOCUS_NONE
	end_menu_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	end_menu_btn.custom_minimum_size = Vector2(160, 48)
	_apply_font(end_menu_btn, _display_font)
	end_menu_btn.add_theme_font_size_override("font_size", 17)
	end_menu_btn.add_theme_stylebox_override("normal", _make_strip_box(Color(0.04, 0.04, 0.045, 0.90), Color(0.42, 0.38, 0.34), 3, 1, 20, 20, 10))
	end_menu_btn.add_theme_stylebox_override("hover", _make_strip_box(Color(0.16, 0.10, 0.035, 0.94), Color(0.96, 0.78, 0.38), 5, 1, 22, 20, 10))
	end_menu_btn.pressed.connect(func(): main_menu_requested.emit())
	ef_btns.add_child(end_menu_btn)

	# 10. Stage 1 -> Stage 2 Pure Black Save Screen + Bottom-Right "Kaydediliyor..." Spinner
	_transition_root = Control.new()
	_transition_root.visible = false
	_transition_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_transition_root)

	var tr_bg := ColorRect.new()
	tr_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	tr_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_root.add_child(tr_bg)

	var save_box := HBoxContainer.new()
	save_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	save_box.offset_left = -250
	save_box.offset_top = -64
	save_box.offset_right = -28
	save_box.offset_bottom = -24
	save_box.alignment = BoxContainer.ALIGNMENT_END
	save_box.add_theme_constant_override("separation", 12)
	_transition_root.add_child(save_box)

	var save_lbl := Label.new()
	save_lbl.text = "Kaydediliyor..."
	save_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_apply_font(save_lbl, _ui_font)
	save_lbl.add_theme_font_size_override("font_size", 18)
	save_lbl.add_theme_color_override("font_color", Color(0.92, 0.92, 0.94))
	save_box.add_child(save_lbl)

	var spinner := SaveSpinner.new()
	spinner.custom_minimum_size = Vector2(30, 30)
	save_box.add_child(spinner)

	# 11. Close-Up Inspection Modal (Left Floating Aged Parchment/Artifact + Top-Right "NOT:" + Bottom-Right Legend)
	_inspect_root = ColorRect.new()
	_inspect_root.visible = false
	_inspect_root.color = Color(0.005, 0.006, 0.009, 0.78)
	_inspect_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_inspect_root)

	var arabic_font: Font = GameConfig.load_font("res://arabic_font.ttf")

	# LEFT HALF: Tilted Physical Document / Parchment / Photo with Pan & Zoom (No boxy frame)
	_inspect_viewer_frame = Control.new()
	_inspect_viewer_frame.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_inspect_viewer_frame.anchor_right = 0.50
	_inspect_viewer_frame.offset_left = 36
	_inspect_viewer_frame.offset_top = 34
	_inspect_viewer_frame.offset_right = -18
	_inspect_viewer_frame.offset_bottom = -34
	_inspect_viewer_frame.clip_contents = true
	_inspect_viewer_frame.mouse_default_cursor_shape = Control.CURSOR_CROSS
	_inspect_root.add_child(_inspect_viewer_frame)

	_inspect_visual_stage = Control.new()
	_inspect_visual_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_visual_stage.rotation_degrees = -1.6
	_inspect_visual_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_viewer_frame.add_child(_inspect_visual_stage)

	_inspect_picture_rect = TextureRect.new()
	_inspect_picture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_picture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_picture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_picture_rect.offset_left = 26
	_inspect_picture_rect.offset_top = 26
	_inspect_picture_rect.offset_right = -26
	_inspect_picture_rect.offset_bottom = -58
	_inspect_picture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_visual_stage.add_child(_inspect_picture_rect)

	_inspect_picture_arabic_lbl = Label.new()
	_inspect_picture_arabic_lbl.visible = false
	_inspect_picture_arabic_lbl.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_inspect_picture_arabic_lbl.offset_left = 20
	_inspect_picture_arabic_lbl.offset_top = 28
	_inspect_picture_arabic_lbl.offset_right = -24
	_inspect_picture_arabic_lbl.offset_bottom = 98
	_inspect_picture_arabic_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inspect_picture_arabic_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	_inspect_picture_arabic_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if arabic_font != null:
		_inspect_picture_arabic_lbl.add_theme_font_override("font", arabic_font)
	_inspect_picture_arabic_lbl.add_theme_font_size_override("font_size", 34)
	_inspect_picture_arabic_lbl.add_theme_color_override("font_color", Color(0.74, 0.08, 0.06, 0.94))
	_inspect_picture_arabic_lbl.add_theme_color_override("font_outline_color", Color(0.04, 0.02, 0.02, 0.90))
	_inspect_picture_arabic_lbl.add_theme_constant_override("outline_size", 4)
	_inspect_picture_rect.add_child(_inspect_picture_arabic_lbl)

	_inspect_scroll_card = Control.new()
	_inspect_scroll_card.visible = false
	_inspect_scroll_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_scroll_card.offset_left = 24
	_inspect_scroll_card.offset_top = 18
	_inspect_scroll_card.offset_right = -24
	_inspect_scroll_card.offset_bottom = -64
	_inspect_scroll_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_visual_stage.add_child(_inspect_scroll_card)

	_inspect_parchment_tex = TextureRect.new()
	_inspect_parchment_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_parchment_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_parchment_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inspect_parchment_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_scroll_card.add_child(_inspect_parchment_tex)

	var sc_margin := CenterContainer.new()
	sc_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_scroll_card.add_child(sc_margin)

	var sc_vbox := VBoxContainer.new()
	sc_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	sc_vbox.custom_minimum_size = Vector2(360, 0)
	sc_vbox.add_theme_constant_override("separation", 22)
	sc_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc_margin.add_child(sc_vbox)

	_inspect_arabic_lbl = Label.new()
	_inspect_arabic_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_arabic_lbl.text_direction = Control.TEXT_DIRECTION_RTL
	if arabic_font != null:
		_inspect_arabic_lbl.add_theme_font_override("font", arabic_font)
	_inspect_arabic_lbl.add_theme_font_size_override("font_size", 44)
	_inspect_arabic_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc_vbox.add_child(_inspect_arabic_lbl)

	_inspect_scroll_body = Label.new()
	_inspect_scroll_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inspect_scroll_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inspect_scroll_body.custom_minimum_size = Vector2(340, 0)
	_apply_font(_inspect_scroll_body, _ui_font)
	_inspect_scroll_body.add_theme_font_size_override("font_size", 22)
	_inspect_scroll_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sc_vbox.add_child(_inspect_scroll_body)

	# Miniature thumbnail badge at bottom-center of left parchment (like reference screenshot)
	var thumb_frame := PanelContainer.new()
	thumb_frame.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	thumb_frame.offset_left = -30
	thumb_frame.offset_right = 30
	thumb_frame.offset_top = -66
	thumb_frame.offset_bottom = -6
	thumb_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.add_theme_stylebox_override("panel", _make_box(Color(0.04, 0.03, 0.025, 0.82), Color(0.92, 0.86, 0.72, 0.88), 2, 0, 3, 3))
	_inspect_viewer_frame.add_child(thumb_frame)

	_inspect_thumb_tex = TextureRect.new()
	_inspect_thumb_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inspect_thumb_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_inspect_thumb_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_frame.add_child(_inspect_thumb_tex)

	_inspect_light_glow = TextureRect.new()
	_inspect_light_glow.texture = _create_inspect_light_texture()
	_inspect_light_glow.custom_minimum_size = Vector2(360, 360)
	_inspect_light_glow.size = Vector2(360, 360)
	_inspect_light_glow.modulate = Color(1.0, 0.86, 0.64, 0.24)
	_inspect_light_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_viewer_frame.add_child(_inspect_light_glow)

	# RIGHT SIDE: Top-Right "NOT:" Header + Horizontal Line + Clean Note & Bottom-Right Action Legend
	var right_col := VBoxContainer.new()
	right_col.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_col.anchor_left = 0.56
	right_col.anchor_bottom = 0.82
	right_col.offset_left = 0
	right_col.offset_top = 48
	right_col.offset_right = -54
	right_col.offset_bottom = 0
	right_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	right_col.add_theme_constant_override("separation", 10)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_root.add_child(right_col)

	_inspect_badge = Label.new()
	_inspect_badge.text = "NOT:"
	_inspect_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_apply_font(_inspect_badge, _display_font)
	_inspect_badge.add_theme_font_size_override("font_size", 22)
	_inspect_badge.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	_inspect_badge.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_inspect_badge.add_theme_constant_override("shadow_offset_y", 2)
	right_col.add_child(_inspect_badge)

	_inspect_divider = ColorRect.new()
	_inspect_divider.custom_minimum_size = Vector2(0, 1)
	_inspect_divider.color = Color(0.92, 0.90, 0.84, 0.78)
	right_col.add_child(_inspect_divider)

	_inspect_title = Label.new()
	_inspect_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_inspect_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_inspect_title, _display_font)
	_inspect_title.add_theme_font_size_override("font_size", 24)
	_inspect_title.add_theme_color_override("font_color", Color(0.94, 0.84, 0.58))
	_inspect_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_inspect_title.add_theme_constant_override("shadow_offset_y", 2)
	right_col.add_child(_inspect_title)

	_inspect_subtitle = Label.new()
	_inspect_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_inspect_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_inspect_subtitle, _ui_font)
	_inspect_subtitle.add_theme_font_size_override("font_size", 14)
	_inspect_subtitle.add_theme_color_override("font_color", Color(0.72, 0.69, 0.64))
	right_col.add_child(_inspect_subtitle)

	_inspect_caption = Label.new()
	_inspect_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_inspect_caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_apply_font(_inspect_caption, _ui_font)
	_inspect_caption.add_theme_font_size_override("font_size", 19)
	_inspect_caption.add_theme_color_override("font_color", Color(0.93, 0.91, 0.87))
	_inspect_caption.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_inspect_caption.add_theme_constant_override("shadow_offset_y", 2)
	right_col.add_child(_inspect_caption)

	var ins_spacer := Control.new()
	ins_spacer.custom_minimum_size = Vector2(0, 18)
	right_col.add_child(ins_spacer)

	var ins_btns := HBoxContainer.new()
	ins_btns.alignment = BoxContainer.ALIGNMENT_BEGIN
	ins_btns.add_theme_constant_override("separation", 22)
	right_col.add_child(ins_btns)

	_inspect_primary_btn = Button.new()
	_inspect_primary_btn.text = "KAPAT [E]"
	_inspect_primary_btn.focus_mode = Control.FOCUS_NONE
	_inspect_primary_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_inspect_primary_btn.custom_minimum_size = Vector2(150, 38)
	_inspect_primary_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(_inspect_primary_btn, _display_font)
	_inspect_primary_btn.add_theme_font_size_override("font_size", 16)
	_inspect_primary_btn.add_theme_color_override("font_color", Color(0.94, 0.91, 0.85))
	_inspect_primary_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.56))
	var sb_btn_t := _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.75, 0.72, 0.66, 0.45), 0, 0, 10, 6)
	sb_btn_t.border_width_bottom = 1
	var sb_btn_h := _make_box(Color(1.0, 1.0, 1.0, 0.06), Color(0.96, 0.82, 0.48, 0.95), 0, 0, 10, 6)
	sb_btn_h.border_width_bottom = 2
	_inspect_primary_btn.add_theme_stylebox_override("normal", sb_btn_t)
	_inspect_primary_btn.add_theme_stylebox_override("hover", sb_btn_h)
	_inspect_primary_btn.add_theme_stylebox_override("pressed", sb_btn_h)
	_inspect_primary_btn.pressed.connect(func(): _close_inspect(_inspect_collect_mode))
	ins_btns.add_child(_inspect_primary_btn)

	_inspect_secondary_btn = Button.new()
	_inspect_secondary_btn.text = "BIRAK [ESC]"
	_inspect_secondary_btn.visible = false
	_inspect_secondary_btn.focus_mode = Control.FOCUS_NONE
	_inspect_secondary_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_inspect_secondary_btn.custom_minimum_size = Vector2(125, 38)
	_inspect_secondary_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(_inspect_secondary_btn, _display_font)
	_inspect_secondary_btn.add_theme_font_size_override("font_size", 16)
	_inspect_secondary_btn.add_theme_color_override("font_color", Color(0.76, 0.74, 0.70))
	_inspect_secondary_btn.add_theme_color_override("font_hover_color", Color(0.95, 0.93, 0.88))
	_inspect_secondary_btn.add_theme_stylebox_override("normal", sb_btn_t)
	_inspect_secondary_btn.add_theme_stylebox_override("hover", sb_btn_h)
	_inspect_secondary_btn.add_theme_stylebox_override("pressed", sb_btn_h)
	_inspect_secondary_btn.pressed.connect(func(): _close_inspect(false))
	ins_btns.add_child(_inspect_secondary_btn)

	# Bottom-Right Minimalist Key Legend (like "[Mouse] Read  [Mouse] Zoom/Pan  [TAB] Close")
	_inspect_hint_lbl = Label.new()
	_inspect_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_inspect_hint_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_inspect_hint_lbl.offset_left = -640
	_inspect_hint_lbl.offset_top = -50
	_inspect_hint_lbl.offset_right = -42
	_inspect_hint_lbl.offset_bottom = -20
	_apply_font(_inspect_hint_lbl, _ui_font)
	_inspect_hint_lbl.add_theme_font_size_override("font_size", 15)
	_inspect_hint_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86, 0.92))
	_inspect_hint_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	_inspect_hint_lbl.add_theme_constant_override("shadow_offset_y", 2)
	_inspect_root.add_child(_inspect_hint_lbl)


func _create_aged_parchment_texture(is_spell: bool) -> ImageTexture:
	var w: int = 384
	var h: int = 512
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var n1 := FastNoiseLite.new()
	n1.seed = 909 if is_spell else 404
	n1.frequency = 0.018
	n1.fractal_octaves = 4
	var n2 := FastNoiseLite.new()
	n2.seed = 1231 if is_spell else 733
	n2.frequency = 0.065
	n2.fractal_octaves = 3

	var c_light: Color = Color(0.76, 0.65, 0.49) if is_spell else Color(0.84, 0.72, 0.52)
	var c_mid: Color = Color(0.56, 0.42, 0.28) if is_spell else Color(0.68, 0.52, 0.32)
	var c_burn: Color = Color(0.18, 0.10, 0.06) if is_spell else Color(0.28, 0.16, 0.08)

	for y in range(h):
		var yn: float = float(y) / float(h)
		for x in range(w):
			var xn: float = float(x) / float(w)
			var edge_jit: float = n2.get_noise_2d(float(x) * 1.4, float(y) * 1.4) * 0.042 + n1.get_noise_2d(float(x), float(y)) * 0.025
			var dist_x: float = minf(xn, 1.0 - xn) + edge_jit
			var dist_y: float = minf(yn, 1.0 - yn) + edge_jit
			var edge: float = minf(dist_x, dist_y)
			if edge < 0.024:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue

			var nv: float = n1.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var fn: float = n2.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var foxing: float = clampf((fn - 0.66) * 2.8, 0.0, 1.0)
			var col: Color = c_light.lerp(c_mid, clampf(nv * 0.85 + foxing * 0.55, 0.0, 1.0))

			# Burnt / tattered dark vignette near edges
			var burn_t: float = clampf(1.0 - (edge - 0.024) / 0.11, 0.0, 1.0)
			col = col.lerp(c_burn, burn_t * 0.88)

			# Subtle horizontal paper fiber crease
			var crease: float = exp(-absf(yn - 0.50 + n2.get_noise_1d(xn * 60.0) * 0.01) * 90.0) * 0.22
			col = col.darkened(crease)

			var a: float = clampf((edge - 0.024) / 0.012, 0.0, 1.0)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_inspect_light_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var al: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.9) * 0.85
			img.set_pixel(x, y, Color(1.0, 0.90, 0.68, al))
	return ImageTexture.create_from_image(img)


func _create_bug_scare_texture() -> ImageTexture:
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.52)
	var draw_dot := func(pt: Vector2, rad: float, col: Color):
		var r_i: int = int(ceil(rad))
		for dy in range(-r_i, r_i + 1):
			for dx in range(-r_i, r_i + 1):
				var px: int = int(pt.x) + dx
				var py: int = int(pt.y) + dy
				if px >= 0 and px < sz and py >= 0 and py < sz:
					var d: float = Vector2(float(dx), float(dy)).length()
					if d <= rad:
						var aa: float = clampf(1.0 - maxf(0.0, d - rad + 1.4) / 1.4, 0.0, 1.0)
						var prev: Color = img.get_pixel(px, py)
						img.set_pixel(px, py, prev.lerp(col, aa * col.a))
	var draw_seg := func(p0: Vector2, p1: Vector2, rad: float, col: Color):
		var steps: int = int(p0.distance_to(p1)) + 4
		for i in range(steps + 1):
			draw_dot.call(p0.lerp(p1, float(i) / float(maxi(steps, 1))), rad, col)

	# 8 long jagged horror legs
	for side_s: float in [-1.0, 1.0]:
		for li in range(4):
			var base_y: float = c.y - 22.0 + float(li) * 20.0
			var root_p: Vector2 = Vector2(c.x + side_s * 18.0, base_y)
			var mid_p: Vector2 = Vector2(c.x + side_s * (62.0 + float(li) * 6.0), base_y - 28.0 + float(li) * 14.0)
			var tip_p: Vector2 = Vector2(c.x + side_s * (92.0 - float(li % 2) * 8.0), base_y + 18.0 + float(li) * 18.0)
			draw_seg.call(root_p, mid_p, 4.5, Color(0.04, 0.03, 0.03, 0.98))
			draw_seg.call(mid_p, tip_p, 2.8, Color(0.02, 0.02, 0.02, 0.98))

	# Antennae + curved pincer mandibles
	for side_s: float in [-1.0, 1.0]:
		draw_seg.call(Vector2(c.x + side_s * 8.0, c.y - 34.0), Vector2(c.x + side_s * 46.0, c.y - 86.0), 2.2, Color(0.05, 0.03, 0.03, 0.95))
		draw_seg.call(Vector2(c.x + side_s * 10.0, c.y - 28.0), Vector2(c.x + side_s * 22.0, c.y - 54.0), 4.0, Color(0.18, 0.04, 0.03, 1.0))
		draw_seg.call(Vector2(c.x + side_s * 22.0, c.y - 54.0), Vector2(c.x + side_s * 5.0, c.y - 62.0), 3.0, Color(0.32, 0.08, 0.05, 1.0))

	# Dark glossy segmented abdomen & thorax
	draw_dot.call(Vector2(c.x, c.y + 30.0), 36.0, Color(0.04, 0.03, 0.035, 1.0))
	draw_dot.call(Vector2(c.x, c.y + 4.0), 28.0, Color(0.06, 0.045, 0.045, 1.0))
	draw_dot.call(Vector2(c.x, c.y - 24.0), 22.0, Color(0.05, 0.04, 0.04, 1.0))
	# Gloss highlight
	draw_dot.call(Vector2(c.x - 10.0, c.y + 18.0), 11.0, Color(0.18, 0.14, 0.12, 0.65))
	# Red glowing insect eyes
	for side_s: float in [-1.0, 1.0]:
		draw_dot.call(Vector2(c.x + side_s * 11.0, c.y - 34.0), 5.5, Color(0.95, 0.12, 0.08, 1.0))
		draw_dot.call(Vector2(c.x + side_s * 11.0, c.y - 34.0), 2.4, Color(1.0, 0.65, 0.40, 1.0))
		draw_dot.call(Vector2(c.x + side_s * 5.5, c.y - 38.0), 3.0, Color(0.90, 0.10, 0.06, 1.0))

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
