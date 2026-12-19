extends Node3D

var _camera: Camera3D
var _monster_root: Node3D
var _visual_root: Node3D
var _head_pivot: Node3D
var _idle_arm: Node3D
var _flash_arm: Node3D
var _flash_aim_pivot: Node3D
var _flash_hand_mount: Node3D
var _mouth_flash_mount: Node3D
var _grip_hand_holder: Node3D
var _flash_open_hand: Node3D
var _is_clapping: bool = false
var _flash_lens_marker: Marker3D
var _hand_spotlight: SpotLight3D
var _lens_mat: StandardMaterial3D

var _spot_glow_rect: TextureRect
var _beam_cone_rect: TextureRect

var _title_label: Label
var _subtitle_label: RichTextLabel
var _new_game_btn: Button
var _continue_btn: Button
var _hover_targets: Array[Button] = []
var _menu_main_box: VBoxContainer
var _diff_select_panel: PanelContainer
var _settings_panel: PanelContainer
var _credits_panel: PanelContainer
var _credits_viewport: Control
var _credits_scroll_box: VBoxContainer
var _credits_scroll_y: float = -110.0
var _sens_val_lbl: Label
var _vol_val_lbl: Label

var _active_hover_btn: Button = null
var _hover_blend: float = 0.0
var _aim_screen_pos: Vector2 = Vector2(900.0, 360.0)
var _anim_time: float = 0.0
var _menu_lantern_light: OmniLight3D
var _menu_lantern_flame: MeshInstance3D
var _menu_lantern_flame_mat: StandardMaterial3D
var _menu_lantern_cycle_timer: float = 1.1
var _menu_lantern_out_timer: float = 0.0
var _menu_lantern_sputter_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _display_font: Font
var _ui_font: Font


func _ready() -> void:
	_rng.randomize()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	GameConfig.load_saved_progress()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(GameConfig.master_volume, 0.001)))
	_display_font = GameConfig.load_font("res://display_font.ttf")
	_ui_font = GameConfig.load_font("res://ui_font.ttf")
	_build_3d_stage()
	_build_menu_monster()
	_build_ui_overlay()
	GameConfig.play_menu_music()
	_apply_outcome_header()


func _process(delta: float) -> void:
	_anim_time += delta
	_update_menu_lantern(delta)

	# Detect whichever visible button on the right-side menu the cursor is currently over
	var found_btn: Button = null
	var m_pos: Vector2 = get_viewport().get_mouse_position()
	for btn in _hover_targets:
		if is_instance_valid(btn) and btn.is_visible_in_tree() and btn.get_global_rect().has_point(m_pos):
			found_btn = btn
			break
	_active_hover_btn = found_btn

	var is_hovering: bool = (_active_hover_btn != null)
	var target_blend: float = 1.0 if is_hovering else 0.0
	_hover_blend = lerpf(_hover_blend, target_blend, clampf(delta * 10.0, 0.0, 1.0))

	if is_hovering:
		var target_center: Vector2 = _active_hover_btn.get_global_rect().get_center()
		_aim_screen_pos = _aim_screen_pos.lerp(target_center, clampf(delta * 14.0, 0.0, 1.0))
	elif _new_game_btn and is_instance_valid(_new_game_btn):
		_aim_screen_pos = _aim_screen_pos.lerp(_new_game_btn.get_global_rect().get_center(), clampf(delta * 4.0, 0.0, 1.0))

	if _is_clapping:
		if _visual_root:
			_visual_root.position.y = absf(sin(_anim_time * 5.8)) * 0.030
			_visual_root.rotation.z = sin(_anim_time * 2.9) * 0.024
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, deg_to_rad(14.0), clampf(delta * 5.5, 0.0, 1.0))

		if _head_pivot:
			var clap_head_y: float = deg_to_rad(-14.0) + sin(_anim_time * 2.4) * 0.07
			var clap_head_x: float = deg_to_rad(4.0) + sin(_anim_time * 5.8) * 0.055
			var clap_head_z: float = sin(_anim_time * 3.1) * 0.045
			_head_pivot.rotation.y = lerp_angle(_head_pivot.rotation.y, clap_head_y, clampf(delta * 8.0, 0.0, 1.0))
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, clap_head_x, clampf(delta * 8.0, 0.0, 1.0))
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, clap_head_z, clampf(delta * 8.0, 0.0, 1.0))

		var clap_hit: float = pow(absf(sin(_anim_time * 5.8)), 1.35)
		var arm_pitch: float = 64.0 + sin(_anim_time * 5.8) * 4.5
		var arm_yaw: float = lerpf(2.5, 20.5, clap_hit)
		if _idle_arm:
			_idle_arm.rotation_degrees.x = lerpf(_idle_arm.rotation_degrees.x, arm_pitch, clampf(delta * 16.0, 0.0, 1.0))
			_idle_arm.rotation_degrees.y = lerpf(_idle_arm.rotation_degrees.y, arm_yaw, clampf(delta * 18.0, 0.0, 1.0))
			_idle_arm.rotation_degrees.z = lerpf(_idle_arm.rotation_degrees.z, -8.0, clampf(delta * 12.0, 0.0, 1.0))
		if _flash_arm:
			_flash_arm.rotation_degrees.x = lerpf(_flash_arm.rotation_degrees.x, arm_pitch, clampf(delta * 16.0, 0.0, 1.0))
			_flash_arm.rotation_degrees.y = lerpf(_flash_arm.rotation_degrees.y, -arm_yaw, clampf(delta * 18.0, 0.0, 1.0))
			_flash_arm.rotation_degrees.z = lerpf(_flash_arm.rotation_degrees.z, 8.0, clampf(delta * 12.0, 0.0, 1.0))

		if _hand_spotlight:
			_hand_spotlight.light_energy = 10.2
		if _lens_mat:
			_lens_mat.emission_energy_multiplier = 5.6
	else:
		# Subtle monster breathing and eerie silhouette sway
		if _visual_root:
			_visual_root.position.y = sin(_anim_time * 1.7) * 0.022
			_visual_root.rotation.z = sin(_anim_time * 0.85) * 0.018

		if _idle_arm:
			_idle_arm.rotation_degrees.x = lerpf(_idle_arm.rotation_degrees.x, sin(_anim_time * 1.35) * 4.5, clampf(delta * 8.0, 0.0, 1.0))
			_idle_arm.rotation_degrees.y = lerpf(_idle_arm.rotation_degrees.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
			_idle_arm.rotation_degrees.z = lerpf(_idle_arm.rotation_degrees.z, -7.0 + cos(_anim_time * 1.05) * 2.5, clampf(delta * 8.0, 0.0, 1.0))

		# Head & glowing milky-white eyes track directly toward whichever button the flashlight illuminates
		if _head_pivot and _visual_root and _camera:
			var look_world: Vector3 = _camera.project_position(_aim_screen_pos, 3.05)
			var local_aim: Vector3 = _visual_root.to_local(look_world)
			var dir_to_btn: Vector3 = (local_aim - _head_pivot.position).normalized()
			var hover_head_y: float = clampf(atan2(-dir_to_btn.x, -dir_to_btn.z), deg_to_rad(-48.0), deg_to_rad(48.0))
			var hover_head_x: float = clampf(asin(clampf(dir_to_btn.y, -0.95, 0.95)), deg_to_rad(-28.0), deg_to_rad(28.0))
			var target_head_y: float = hover_head_y if is_hovering else sin(_anim_time * 0.55) * 0.09
			var target_head_x: float = hover_head_x if is_hovering else (deg_to_rad(4.0) + sin(_anim_time * 0.85) * 0.03)
			var target_head_z: float = clampf(-hover_head_y * 0.08, -0.06, 0.06) if is_hovering else sin(_anim_time * 1.1) * 0.025
			_head_pivot.rotation.y = lerp_angle(_head_pivot.rotation.y, target_head_y, clampf(delta * 8.5, 0.0, 1.0))
			_head_pivot.rotation.x = lerpf(_head_pivot.rotation.x, target_head_x, clampf(delta * 8.5, 0.0, 1.0))
			_head_pivot.rotation.z = lerpf(_head_pivot.rotation.z, target_head_z, clampf(delta * 8.5, 0.0, 1.0))
			var target_body_y: float = hover_head_y * 0.28 if is_hovering else 0.0
			_visual_root.rotation.y = lerp_angle(_visual_root.rotation.y, target_body_y, clampf(delta * 5.0, 0.0, 1.0))

		# Aim monster's flashlight arm in 3D toward hovered button (any button!)
		if _flash_arm and _flash_aim_pivot and _camera:
			var vp_h: float = maxf(get_viewport().get_visible_rect().size.y, 1.0)
			var y_ratio: float = clampf(_aim_screen_pos.y / vp_h, 0.1, 0.9)
			var shoulder_pitch: float = lerpf(-72.0, -44.0, y_ratio)
			_flash_arm.rotation_degrees.x = lerpf(-14.0 + sin(_anim_time * 1.2) * 3.0, shoulder_pitch, _hover_blend)
			_flash_arm.rotation_degrees.y = lerpf(4.0, 22.0, _hover_blend)
			_flash_arm.rotation_degrees.z = lerpf(6.0, -12.0, _hover_blend)

			var idle_target: Vector3 = Vector3(-0.35 + sin(_anim_time * 0.85) * 0.25, 0.32, -0.15)
			var hover_target: Vector3 = _camera.project_position(_aim_screen_pos, 3.05)
			var aim_world: Vector3 = idle_target.lerp(hover_target, _hover_blend)

			var from_pos: Vector3 = _flash_aim_pivot.global_position
			if from_pos.distance_to(aim_world) > 0.05:
				var desired_basis: Basis = Basis.looking_at(aim_world - from_pos, Vector3.UP)
				var current_quat: Quaternion = _flash_aim_pivot.global_transform.basis.get_rotation_quaternion()
				var desired_quat: Quaternion = desired_basis.get_rotation_quaternion()
				var smooth_quat: Quaternion = current_quat.slerp(desired_quat, clampf(delta * 11.0, 0.0, 1.0))
				var g_tf: Transform3D = _flash_aim_pivot.global_transform
				g_tf.basis = Basis(smooth_quat)
				_flash_aim_pivot.global_transform = g_tf

		# Boost flashlight intensity when pointing at any menu button
		if _hand_spotlight:
			_hand_spotlight.light_energy = lerpf(4.8, 12.6, _hover_blend)
		if _lens_mat:
			_lens_mat.emission_energy_multiplier = lerpf(2.6, 6.8, _hover_blend)

	_update_screen_beam()
	_update_credits_scroll(delta)


func _update_credits_scroll(delta: float) -> void:
	if _credits_panel == null or not _credits_panel.visible or _credits_scroll_box == null or _credits_viewport == null:
		return
	var view_h: float = _credits_viewport.size.y
	var box_h: float = maxf(_credits_scroll_box.size.y, _credits_scroll_box.get_combined_minimum_size().y)
	box_h = maxf(box_h, 160.0)
	if view_h <= 10.0:
		return
	_credits_scroll_y += delta * 34.0
	if _credits_scroll_y > view_h + 14.0:
		_credits_scroll_y = -box_h - 10.0
	_credits_scroll_box.position.y = _credits_scroll_y


func _update_screen_beam() -> void:
	if _spot_glow_rect == null or _beam_cone_rect == null or _camera == null or _flash_lens_marker == null:
		return

	if _hover_blend < 0.02 or _active_hover_btn == null or not is_instance_valid(_active_hover_btn):
		_spot_glow_rect.visible = false
		_beam_cone_rect.visible = false
		return

	var rect: Rect2 = _active_hover_btn.get_global_rect()
	var target_center: Vector2 = _aim_screen_pos

	# 1. Bright radial warm spotlight halo right over the hovered button
	_spot_glow_rect.visible = true
	var glow_w: float = maxf(rect.size.x * 1.45, 220.0)
	var glow_h: float = maxf(rect.size.y * 2.55, 115.0)
	_spot_glow_rect.size = Vector2(glow_w, glow_h)
	_spot_glow_rect.position = target_center - Vector2(glow_w * 0.5, glow_h * 0.5)
	_spot_glow_rect.modulate = Color(1.0, 0.88, 0.56, 0.62 * _hover_blend)

	# 2. Soft volumetric flashlight cone from the monster's torch lens to the hovered button
	var lens_world: Vector3 = _flash_lens_marker.global_position
	if not _camera.is_position_behind(lens_world):
		var lens_2d: Vector2 = _camera.unproject_position(lens_world)
		var beam_vec: Vector2 = target_center - lens_2d
		var beam_len: float = beam_vec.length()
		if beam_len > 30.0:
			_beam_cone_rect.visible = true
			var cone_h: float = clampf(rect.size.y * 1.85, 76.0, 148.0)
			_beam_cone_rect.size = Vector2(beam_len + 36.0, cone_h)
			_beam_cone_rect.pivot_offset = Vector2(0.0, cone_h * 0.5)
			_beam_cone_rect.position = lens_2d - Vector2(0.0, cone_h * 0.5)
			_beam_cone_rect.rotation = beam_vec.angle()
			_beam_cone_rect.modulate = Color(1.0, 0.90, 0.64, 0.34 * _hover_blend)
		else:
			_beam_cone_rect.visible = false
	else:
		_beam_cone_rect.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if _diff_select_panel != null and _diff_select_panel.visible:
			if event.keycode == KEY_1 or event.keycode == KEY_KP_1:
				_start_with_difficulty("easy")
			elif event.keycode == KEY_2 or event.keycode == KEY_KP_2:
				_start_with_difficulty("medium")
			elif event.keycode == KEY_3 or event.keycode == KEY_KP_3:
				_start_with_difficulty("hard")
			elif event.keycode == KEY_ESCAPE:
				_on_diff_back_pressed()
		elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
			if _menu_main_box != null and _menu_main_box.visible:
				_on_new_game_pressed()


func _apply_outcome_header() -> void:
	var d: Dictionary = GameConfig.get_diff()
	var notes_needed: int = int(d["notes"])
	match GameConfig.last_outcome:
		"caught":
			_title_label.text = "YAKALANDIN!"
			_title_label.add_theme_color_override("font_color", Color(0.84, 0.14, 0.14))
			var item_word := "Büyüler" if GameConfig.current_stage == "library" else "Dualar"
			_subtitle_label.text = "%s içinde varlık seni yakaladı.\nZorluk: %s  ·  Toplanan %s: [color=#e8d9a8]%d / %d[/color]" % [
				GameConfig.last_stage_label, d["label"], item_word, GameConfig.last_notes_found, notes_needed
			]
		"win":
			_title_label.text = "MÜHÜR SENDE KALDI"
			_title_label.add_theme_color_override("font_color", Color(0.86, 0.42, 0.34))
			_subtitle_label.text = "[color=#e8d9a8]%d[/color] dua ve [color=#e8d9a8]%d[/color] mühür sayfasını (%s) tamamladın… ama Kara Mahzen kapandı. Artık nöbet sende." % [
				notes_needed, notes_needed, d["label"]
			]
		_:
			_title_label.text = "GECE MÜHRÜ"
			_title_label.add_theme_color_override("font_color", Color(0.78, 0.14, 0.14))
			_subtitle_label.text = "Kara Mahzen'de [b][color=#e8d9a8]koruyucu duaları[/color][/b], Unutulan Arşiv'de [b][color=#d9b8ff]mühür sayfalarını[/color][/b] bul — ama arkana bakma."


func _set_credits_monster_mode(enabled: bool) -> void:
	_is_clapping = enabled
	if _flash_aim_pivot != null and _mouth_flash_mount != null and _flash_hand_mount != null:
		var target_parent: Node = _mouth_flash_mount if enabled else _flash_hand_mount
		if _flash_aim_pivot.get_parent() != target_parent:
			_flash_aim_pivot.get_parent().remove_child(_flash_aim_pivot)
			target_parent.add_child(_flash_aim_pivot)
		_flash_aim_pivot.position = Vector3(0.0, 0.0, -0.07) if enabled else Vector3.ZERO
		_flash_aim_pivot.rotation = Vector3.ZERO
	if _grip_hand_holder:
		_grip_hand_holder.visible = not enabled
	if _flash_open_hand:
		_flash_open_hand.visible = enabled


func _on_new_game_pressed() -> void:
	_set_credits_monster_mode(false)
	if _menu_main_box:
		_menu_main_box.visible = false
	if _settings_panel:
		_settings_panel.visible = false
	if _credits_panel:
		_credits_panel.visible = false
	if _diff_select_panel:
		_diff_select_panel.visible = true


func _on_diff_back_pressed() -> void:
	if _diff_select_panel:
		_diff_select_panel.visible = false
	if _menu_main_box:
		_menu_main_box.visible = true


func _start_with_difficulty(key: String) -> void:
	GameConfig.set_difficulty(key)
	GameConfig.last_outcome = "menu"
	GameConfig.current_stage = "maze"
	GameConfig.woke_from_prologue = false
	GameConfig.stop_menu_music()
	get_tree().change_scene_to_file("res://main.tscn")


func _on_continue_pressed() -> void:
	GameConfig.load_saved_progress()
	if not GameConfig.has_saved_game:
		return
	GameConfig.last_outcome = "menu"
	GameConfig.stop_menu_music()
	if GameConfig.saved_stage == "library":
		GameConfig.diff_key = GameConfig.saved_diff_key
		GameConfig.current_stage = "library"
		get_tree().change_scene_to_file("res://library.tscn")
	else:
		GameConfig.current_stage = "maze"
		get_tree().change_scene_to_file("res://main.tscn")


func _on_settings_pressed() -> void:
	_set_credits_monster_mode(false)
	if _menu_main_box and _settings_panel:
		var show_settings: bool = not _settings_panel.visible
		_settings_panel.visible = show_settings
		if _credits_panel:
			_credits_panel.visible = false
		if _diff_select_panel:
			_diff_select_panel.visible = false
		_menu_main_box.visible = not show_settings


func _on_credits_pressed() -> void:
	if _menu_main_box and _credits_panel:
		var show_credits: bool = not _credits_panel.visible
		_credits_panel.visible = show_credits
		_set_credits_monster_mode(show_credits)
		if _settings_panel:
			_settings_panel.visible = false
		if _diff_select_panel:
			_diff_select_panel.visible = false
		_menu_main_box.visible = not show_credits
		if show_credits:
			var box_h: float = 180.0
			if _credits_scroll_box:
				box_h = maxf(_credits_scroll_box.get_combined_minimum_size().y, 160.0)
			_credits_scroll_y = -box_h * 0.72
			if _credits_scroll_box:
				_credits_scroll_box.position.y = _credits_scroll_y


func _on_exit_pressed() -> void:
	get_tree().quit()


func _make_box(bg: Color, border: Color, bw: int = 1, rad: int = 0, pad_x: int = 20, pad_y: int = 12) -> StyleBoxFlat:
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


func _make_strip_box(bg: Color, left_border: Color, lw: int, bw_bottom: int, pad_l: int = 22, pad_r: int = 18, pad_v: int = 12) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = left_border
	sb.border_width_left = lw
	sb.border_width_top = 0
	sb.border_width_right = 0
	sb.border_width_bottom = bw_bottom
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_l
	sb.content_margin_right = pad_r
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


func _apply_font(ctrl: Control, f: Font) -> void:
	if f != null:
		ctrl.add_theme_font_override("font", f)


func _apply_rtl_fonts(rtl: RichTextLabel) -> void:
	if _ui_font != null:
		rtl.add_theme_font_override("normal_font", _ui_font)
	if _display_font != null:
		rtl.add_theme_font_override("bold_font", _display_font)


func _create_stone_pbr_textures(tex_size: int, is_floor: bool) -> Dictionary:
	var n_main := FastNoiseLite.new()
	n_main.seed = 91 if is_floor else 41
	n_main.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_main.frequency = 0.036
	n_main.fractal_octaves = 4

	var n_micro := FastNoiseLite.new()
	n_micro.seed = 313 if is_floor else 421
	n_micro.frequency = 0.14
	n_micro.fractal_octaves = 3

	var n_damp := FastNoiseLite.new()
	n_damp.seed = 607
	n_damp.frequency = 0.024

	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var rgh := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)

	var rows: int = 5 if is_floor else 7
	var cols: int = 5 if is_floor else 4
	var ch: int = tex_size / rows
	var cw: int = tex_size / cols
	var mortar_w: int = 2

	for y in range(tex_size):
		var ay: float = TAU * float(y) / float(tex_size)
		var ri: int = y / ch
		var yi: int = y % ch
		var stagger: int = (cw / 2) if (ri % 2 == 1) else 0
		for x in range(tex_size):
			var ax: float = TAU * float(x) / float(tex_size)
			var sx: int = (x + stagger) % tex_size
			var ci: int = sx / cw
			var xi: int = sx % cw
			var ed: int = mini(mini(xi, cw - 1 - xi), mini(yi, ch - 1 - yi))
			var mortar: bool = (yi < mortar_w) or (xi < mortar_w)
			var bevel: float = clampf(float(ed - mortar_w + 1) / 8.0, 0.0, 1.0)

			# Seamless periodic coordinates so UV borders never show straight grid/seam lines
			var px: float = cos(ax) * 38.0 + sin(ay) * 14.0
			var py: float = sin(ax) * 38.0 + cos(ay) * 38.0
			var nv: float = n_main.get_noise_2d(px, py) * 0.5 + 0.5
			var mv: float = n_micro.get_noise_2d(cos(ax * 2.0) * 52.0, sin(ay * 2.0) * 52.0) * 0.5 + 0.5
			var dv: float = n_damp.get_noise_2d(px * 0.8, py * 0.8) * 0.5 + 0.5
			var bhash: float = fposmod(sin(float(ri * 43 + ci * 89)) * 43758.5453, 1.0)

			var h: float = 0.14 if mortar else (0.26 + bevel * 0.22 + nv * 0.36 + mv * 0.16)
			heights[y * tex_size + x] = h

			var lum: float = 0.048 if mortar else (0.082 + bhash * 0.055 + nv * 0.075 + mv * 0.03)
			var wet: bool = is_floor and dv > 0.58 and not mortar
			var damp_mul: float = 0.65 if wet else 1.0
			alb.set_pixel(x, y, Color(lum * 1.02 * damp_mul, lum * 0.99 * damp_mul, lum * 1.04 * damp_mul))

			var rv: float = 0.92 if mortar else (0.18 if wet else clampf(0.56 + (1.0 - nv) * 0.30, 0.24, 0.92))
			rgh.set_pixel(x, y, Color(rv, rv, rv))

	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var strength: float = 4.6
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var nv: Vector3 = Vector3((heights[y * tex_size + xm] - heights[y * tex_size + xp]) * strength, (heights[ym * tex_size + x] - heights[yp * tex_size + x]) * strength, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))

	alb.generate_mipmaps()
	norm.generate_mipmaps()
	rgh.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(alb),
		"normal": ImageTexture.create_from_image(norm),
		"rough": ImageTexture.create_from_image(rgh),
	}


func _update_menu_lantern(delta: float) -> void:
	if _menu_lantern_light == null:
		return
	var energy: float = 0.0
	var flame_vis: bool = true
	if _menu_lantern_out_timer > 0.0:
		_menu_lantern_out_timer -= delta
		energy = 0.0
		flame_vis = false
		if _menu_lantern_out_timer <= 0.0:
			_menu_lantern_sputter_timer = 0.45
			_menu_lantern_cycle_timer = _rng.randf_range(2.2, 4.0)
	elif _menu_lantern_sputter_timer > 0.0:
		_menu_lantern_sputter_timer -= delta
		var sp: float = 1.0 if sin(_anim_time * 48.0) > -0.15 else 0.08
		energy = 1.15 * sp
		flame_vis = sp > 0.25
		if _menu_lantern_sputter_timer <= 0.0 and _menu_lantern_cycle_timer <= 0.0:
			_menu_lantern_out_timer = _rng.randf_range(1.6, 3.0)
	else:
		_menu_lantern_cycle_timer -= delta
		var breathe: float = sin(_anim_time * 6.4) * 0.14 + sin(_anim_time * 15.8) * 0.09 + sin(_anim_time * 29.0) * 0.04
		energy = maxf(0.55, 1.28 + breathe)
		if _menu_lantern_cycle_timer <= 0.0:
			_menu_lantern_sputter_timer = 0.45

	_menu_lantern_light.light_energy = energy
	if _menu_lantern_flame:
		_menu_lantern_flame.visible = flame_vis
		if flame_vis:
			var s_mul: float = clampf(energy / 1.25, 0.5, 1.25)
			_menu_lantern_flame.scale = Vector3(0.85, s_mul * 1.15, 0.85)
	if _menu_lantern_flame_mat:
		_menu_lantern_flame_mat.emission_energy_multiplier = 4.2 * (energy / 1.25) if flame_vis else 0.0


func _create_menu_wood_textures(tex_size: int) -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 409
	n.frequency = 0.045
	n.fractal_octaves = 4
	var heights := PackedFloat32Array()
	heights.resize(tex_size * tex_size)
	var alb := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	var plank_w: int = tex_size / 6
	for y in range(tex_size):
		for x in range(tex_size):
			var p_idx: int = x / plank_w
			var x_in: int = x % plank_w
			var seam: bool = (x_in < 2)
			var grain: float = sin(float(x) * 0.44 + n.get_noise_2d(float(x) * 1.4, float(y) * 0.14) * 7.2) * 0.5 + 0.5
			var p_shade: float = 0.86 + fposmod(sin(float(p_idx * 71)) * 43758.5, 1.0) * 0.28
			heights[y * tex_size + x] = 0.05 if seam else (0.28 + grain * 0.55)
			var v: float = 0.025 if seam else ((0.068 + grain * 0.075) * p_shade)
			alb.set_pixel(x, y, Color(v * 1.18, v * 0.72, v * 0.42))
	var norm := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		var ym: int = (y - 1 + tex_size) % tex_size
		var yp: int = (y + 1) % tex_size
		for x in range(tex_size):
			var xm: int = (x - 1 + tex_size) % tex_size
			var xp: int = (x + 1) % tex_size
			var nv: Vector3 = Vector3((heights[y * tex_size + xm] - heights[y * tex_size + xp]) * 3.2, (heights[ym * tex_size + x] - heights[yp * tex_size + x]) * 1.6, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _create_menu_carpet_texture(tex_size: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 719
	n.frequency = 0.14
	var img := Image.create(tex_size, tex_size, false, Image.FORMAT_RGB8)
	for y in range(tex_size):
		for x in range(tex_size):
			var u: float = float(x) / float(tex_size)
			var border: bool = (u < 0.09 or u > 0.91)
			var inner_stripe: bool = (absf(u - 0.14) < 0.02 or absf(u - 0.86) < 0.02)
			var diamond: float = absf(sin(u * PI * 6.0) * cos(float(y) / float(tex_size) * PI * 6.0))
			var weave: float = n.get_noise_2d(float(x), float(y)) * 0.04
			if border:
				img.set_pixel(x, y, Color(0.16 + weave, 0.09 + weave * 0.5, 0.04))
			elif inner_stripe or diamond > 0.72:
				img.set_pixel(x, y, Color(0.28 + weave, 0.18 + weave * 0.6, 0.07))
			else:
				img.set_pixel(x, y, Color(0.18 + weave, 0.025, 0.032))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_star_sigil_texture(star_type: int, tint: Color) -> ImageTexture:
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz * 0.5, sz * 0.5)
	var pts: Array[Vector2] = []
	var add_line := func(a: Vector2, b: Vector2, rad: float):
		var steps := int(a.distance_to(b)) + 2
		for si in range(steps + 1):
			var p := a.lerp(b, float(si) / float(maxi(steps, 1)))
			for dy in range(-int(ceil(rad)), int(ceil(rad)) + 1):
				for dx in range(-int(ceil(rad)), int(ceil(rad)) + 1):
					var d := Vector2(dx, dy).length()
					if d <= rad:
						var px := int(p.x) + dx
						var py := int(p.y) + dy
						if px >= 0 and px < sz and py >= 0 and py < sz:
							var al := clampf(1.0 - d / (rad + 0.3), 0.0, 1.0) * tint.a
							var cur := img.get_pixel(px, py)
							img.set_pixel(px, py, Color(tint.r, tint.g, tint.b, maxf(cur.a, al)))

	# Outer occult rings
	for deg in range(360):
		var a0 := deg_to_rad(float(deg))
		var a1 := deg_to_rad(float(deg + 1))
		add_line.call(c + Vector2(cos(a0), sin(a0)) * 112.0, c + Vector2(cos(a1), sin(a1)) * 112.0, 2.1)
		if deg % 2 == 0:
			add_line.call(c + Vector2(cos(a0), sin(a0)) * 98.0, c + Vector2(cos(a1), sin(a1)) * 98.0, 1.4)

	if star_type == 0:
		# 8-pointed Rub el Hizb star (2 rotated squares) + inner ring
		for sq in range(2):
			var off: float = float(sq) * PI * 0.25
			for k in range(4):
				var p0 := c + Vector2(cos(off + k * PI * 0.5), sin(off + k * PI * 0.5)) * 92.0
				var p1 := c + Vector2(cos(off + (k + 1) * PI * 0.5), sin(off + (k + 1) * PI * 0.5)) * 92.0
				add_line.call(p0, p1, 2.3)
		for k in range(8):
			var ang := float(k) * PI * 0.25
			add_line.call(c + Vector2(cos(ang), sin(ang)) * 34.0, c + Vector2(cos(ang), sin(ang)) * 92.0, 1.3)
	elif star_type == 1:
		# 6-pointed Seal of Solomon star (2 interlocking triangles)
		for tri in range(2):
			var off := float(tri) * PI / 3.0 - PI * 0.5
			for k in range(3):
				var p0 := c + Vector2(cos(off + k * TAU / 3.0), sin(off + k * TAU / 3.0)) * 94.0
				var p1 := c + Vector2(cos(off + (k + 1) * TAU / 3.0), sin(off + (k + 1) * TAU / 3.0)) * 94.0
				add_line.call(p0, p1, 2.3)
	else:
		# 5-pointed esoteric star
		pts.clear()
		for k in range(5):
			var a := -PI * 0.5 + float(k) * TAU / 5.0
			pts.append(c + Vector2(cos(a), sin(a)) * 94.0)
		for k in range(5):
			add_line.call(pts[k], pts[(k + 2) % 5], 2.4)

	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_menu_occult_markings(is_lib_bg: bool) -> void:
	# Mystical star sigils on the back wall & floor
	var sigil_specs := [
		{"type": 0, "pos": Vector3(-0.35, 1.95, -3.26), "size": 1.45, "rot_z": 0.14, "col": Color(0.58, 0.12, 0.10, 0.72), "em": Color(0.45, 0.08, 0.06), "em_e": 0.45},
		{"type": 1, "pos": Vector3(1.85, 2.45, -3.26), "size": 0.92, "rot_z": -0.22, "col": Color(0.68, 0.48, 0.18, 0.65) if is_lib_bg else Color(0.46, 0.10, 0.10, 0.62), "em": Color(0.40, 0.24, 0.08), "em_e": 0.35},
		{"type": 2, "pos": Vector3(-2.35, 1.35, -3.26), "size": 0.85, "rot_z": 0.32, "col": Color(0.48, 0.09, 0.10, 0.65), "em": Color(0.35, 0.06, 0.06), "em_e": 0.30},
	]
	for sp: Dictionary in sigil_specs:
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = _create_star_sigil_texture(int(sp["type"]), sp["col"] as Color)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.emission_enabled = true
		mat.emission = sp["em"] as Color
		mat.emission_energy_multiplier = float(sp["em_e"])
		mat.roughness = 0.8
		var decal := MeshInstance3D.new()
		var q := QuadMesh.new()
		var s: float = float(sp["size"])
		q.size = Vector2(s, s)
		decal.mesh = q
		decal.material_override = mat
		decal.position = sp["pos"] as Vector3
		decal.rotation.z = float(sp["rot_z"])
		add_child(decal)

	# Uneven weathered Arabic letters & words across the background wall
	var arabic_font := GameConfig.load_font("res://arabic_font.ttf")
	if arabic_font == null:
		return
	var word_specs := [
		{"text": "ظل", "pos": Vector3(-2.55, 2.55, -3.24), "px": 0.0085, "rot": -9.0},
		{"text": "حرف", "pos": Vector3(0.85, 2.95, -3.24), "px": 0.0052, "rot": 7.0},
		{"text": "ليل", "pos": Vector3(2.40, 1.35, -3.24), "px": 0.0092, "rot": -5.0},
		{"text": "ن", "pos": Vector3(-0.75, 3.05, -3.24), "px": 0.0040, "rot": 14.0},
		{"text": "ق", "pos": Vector3(0.42, 1.05, -3.24), "px": 0.0068, "rot": -11.0},
		{"text": "كتاب" if is_lib_bg else "باب", "pos": Vector3(-1.95, 0.72, -3.24), "px": 0.0048, "rot": 5.0},
		{"text": "م", "pos": Vector3(1.45, 1.85, -3.24), "px": 0.0036, "rot": -8.0},
	]
	for ws in word_specs:
		var lbl := Label3D.new()
		lbl.text = String(ws["text"])
		lbl.font = arabic_font
		lbl.font_size = 86
		lbl.pixel_size = float(ws["px"])
		lbl.text_direction = TextServer.DIRECTION_RTL
		lbl.modulate = Color(0.56, 0.14, 0.12, 0.74) if not is_lib_bg else Color(0.72, 0.56, 0.34, 0.76)
		lbl.outline_modulate = Color(0.03, 0.02, 0.02, 0.7)
		lbl.outline_size = 4
		lbl.shaded = true
		lbl.position = ws["pos"] as Vector3
		lbl.rotation.z = deg_to_rad(float(ws["rot"]))
		add_child(lbl)


func _build_3d_stage() -> void:
	var is_lib_bg: bool = GameConfig.has_saved_game and GameConfig.saved_stage == "library"

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.010, 0.009, 0.014)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.055, 0.042, 0.036) if is_lib_bg else Color(0.04, 0.04, 0.055)
	env.ambient_light_energy = 0.48
	env.fog_enabled = true
	env.fog_light_color = Color(0.018, 0.014, 0.020)
	env.fog_density = 0.055

	var rendering_method: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
	if rendering_method == "gl_compatibility":
		env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		env.tonemap_exposure = 1.08
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.10
		env.ssao_enabled = true
		env.ssao_radius = 1.2
		env.ssao_intensity = 1.85
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.04
	env.adjustment_contrast = 1.16
	env.adjustment_saturation = 0.88
	env.glow_enabled = true
	env.glow_intensity = 0.54
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 1.15

	GameConfig.apply_env_settings(env)
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	world_env.environment = env
	add_child(world_env)

	_camera = Camera3D.new()
	_camera.position = Vector3(0.0, 1.55, 2.75)
	_camera.fov = 45.0
	_camera.current = true
	add_child(_camera)
	_camera.look_at(Vector3(0.0, 1.38, -1.2), Vector3.UP)

	var rim := OmniLight3D.new()
	rim.position = Vector3(-2.1, 2.9, -2.5)
	rim.light_color = Color(0.55, 0.44, 0.72) if is_lib_bg else Color(0.42, 0.50, 0.78)
	rim.light_energy = 1.65
	rim.omni_range = 7.5
	add_child(rim)

	var crimson_fill := OmniLight3D.new()
	crimson_fill.position = Vector3(-0.9, 0.9, -0.4)
	crimson_fill.light_color = Color(0.75, 0.14, 0.12)
	crimson_fill.light_energy = 0.38
	crimson_fill.omni_range = 4.2
	add_child(crimson_fill)

	var cold_floor_fill := OmniLight3D.new()
	cold_floor_fill.position = Vector3(-1.2, 0.38, -0.25)
	cold_floor_fill.light_color = Color(0.58, 0.68, 0.66)
	cold_floor_fill.light_energy = 0.48
	cold_floor_fill.omni_range = 2.8
	add_child(cold_floor_fill)

	var wall_pbr: Dictionary = _create_stone_pbr_textures(256, false)
	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_texture = wall_pbr["albedo"] as Texture2D
	wall_mat.normal_enabled = true
	wall_mat.normal_texture = wall_pbr["normal"] as Texture2D
	wall_mat.normal_scale = 2.1
	wall_mat.roughness_texture = wall_pbr["rough"] as Texture2D
	wall_mat.metallic = 0.08
	wall_mat.uv1_triplanar = true
	wall_mat.uv1_scale = Vector3(0.45, 0.45, 0.45)

	var floor_mat := StandardMaterial3D.new()
	if is_lib_bg:
		var wood_pbr := _create_menu_wood_textures(256)
		floor_mat.albedo_texture = wood_pbr["albedo"] as Texture2D
		floor_mat.normal_enabled = true
		floor_mat.normal_texture = wood_pbr["normal"] as Texture2D
		floor_mat.normal_scale = 1.8
		floor_mat.roughness = 0.62
		floor_mat.uv1_scale = Vector3(4.5, 4.0, 1.0)
	else:
		var floor_pbr: Dictionary = _create_stone_pbr_textures(256, true)
		floor_mat.albedo_texture = floor_pbr["albedo"] as Texture2D
		floor_mat.normal_enabled = true
		floor_mat.normal_texture = floor_pbr["normal"] as Texture2D
		floor_mat.normal_scale = 2.05
		floor_mat.roughness_texture = floor_pbr["rough"] as Texture2D
		floor_mat.metallic = 0.06
		floor_mat.metallic_specular = 0.65
		floor_mat.uv1_scale = Vector3(5.0, 4.0, 1.0)

	var floor_mesh := MeshInstance3D.new()
	var f_plane := PlaneMesh.new()
	f_plane.size = Vector2(20.0, 16.0)
	floor_mesh.mesh = f_plane
	floor_mesh.material_override = floor_mat
	floor_mesh.position = Vector3(0.0, 0.0, -1.5)
	add_child(floor_mesh)

	var back_wall := MeshInstance3D.new()
	var bw_box := BoxMesh.new()
	bw_box.size = Vector3(20.0, 8.0, 0.4)
	back_wall.mesh = bw_box
	back_wall.material_override = wall_mat
	back_wall.position = Vector3(0.0, 4.0, -3.5)
	add_child(back_wall)

	for sx in [-5.2, 5.2]:
		var side_wall := MeshInstance3D.new()
		var sw_box := BoxMesh.new()
		sw_box.size = Vector3(0.4, 8.0, 12.0)
		side_wall.mesh = sw_box
		side_wall.material_override = wall_mat
		side_wall.position = Vector3(float(sx), 4.0, -0.5)
		add_child(side_wall)

	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.065, 0.044, 0.032) if is_lib_bg else Color(0.045, 0.036, 0.032)
	beam_mat.roughness = 0.88

	var ceiling_mesh := MeshInstance3D.new()
	var c_box := BoxMesh.new()
	c_box.size = Vector3(14.0, 0.3, 14.0)
	ceiling_mesh.mesh = c_box
	ceiling_mesh.material_override = beam_mat
	ceiling_mesh.position = Vector3(0.0, 4.45, -0.5)
	add_child(ceiling_mesh)

	for px in [-3.4, 3.1]:
		var pillar := MeshInstance3D.new()
		var p_box := BoxMesh.new()
		p_box.size = Vector3(0.46, 4.6, 0.48)
		pillar.mesh = p_box
		pillar.material_override = beam_mat if is_lib_bg else wall_mat
		pillar.position = Vector3(float(px), 2.3, -3.22)
		add_child(pillar)

	var plinth := MeshInstance3D.new()
	var pl_box := BoxMesh.new()
	pl_box.size = Vector3(12.0, 0.22, 0.34)
	plinth.mesh = pl_box
	plinth.material_override = beam_mat if is_lib_bg else wall_mat
	plinth.position = Vector3(0.0, 0.11, -3.26)
	add_child(plinth)

	# If saved in Library stage, furnish the menu background with library bookshelves & crimson carpet
	if is_lib_bg:
		var rug_mat := StandardMaterial3D.new()
		rug_mat.albedo_texture = _create_menu_carpet_texture(128)
		rug_mat.roughness = 0.94
		var rug := MeshInstance3D.new()
		var rug_p := PlaneMesh.new()
		rug_p.size = Vector2(2.2, 8.5)
		rug.mesh = rug_p
		rug.material_override = rug_mat
		rug.position = Vector3(-0.8, 0.01, -0.5)
		add_child(rug)

		var shelf_mat := StandardMaterial3D.new()
		shelf_mat.albedo_color = Color(0.16, 0.10, 0.06)
		shelf_mat.roughness = 0.72

		var book_transforms: Array[Transform3D] = []
		var book_colors: Array[Color] = []
		var palette := [
			Color(0.11, 0.21, 0.34), Color(0.22, 0.29, 0.20),
			Color(0.29, 0.14, 0.15), Color(0.11, 0.12, 0.15),
			Color(0.82, 0.78, 0.71), Color(0.18, 0.34, 0.39)
		]
		var shelf_xs := [-2.35, -0.45, 1.45, 3.35]
		for si in range(shelf_xs.size()):
			var sx_pos: float = float(shelf_xs[si])
			var bay := Node3D.new()
			bay.position = Vector3(sx_pos, 0.0, -3.05)
			add_child(bay)
			for side_x in [-0.72, 0.72]:
				var post := MeshInstance3D.new()
				var pm := BoxMesh.new()
				pm.size = Vector3(0.08, 3.2, 0.34)
				post.mesh = pm
				post.material_override = shelf_mat
				post.position = Vector3(float(side_x), 1.6, 0.0)
				bay.add_child(post)
			for sy: float in [0.22, 0.86, 1.50, 2.14, 2.78]:
				var plank := MeshInstance3D.new()
				var plm := BoxMesh.new()
				plm.size = Vector3(1.42, 0.055, 0.32)
				plank.mesh = plm
				plank.material_override = shelf_mat
				plank.position = Vector3(0.0, sy, 0.0)
				bay.add_child(plank)
				var bx: float = -0.60
				var bi: int = 0
				while bx < 0.58:
					var bw: float = 0.055 + float((si + bi) % 3) * 0.016
					var bh: float = 0.36 + float((si * 3 + bi * 5) % 4) * 0.04
					var xf: Transform3D = Transform3D(Basis().scaled(Vector3(bw, bh, 0.22)), Vector3(sx_pos + bx, sy + 0.03 + bh * 0.5, -3.03))
					book_transforms.append(xf)
					book_colors.append(palette[(si + bi + int(sy * 3.0)) % palette.size()])
					bx += bw + 0.014
					bi += 1

		if not book_transforms.is_empty():
			var b_mm := MultiMesh.new()
			b_mm.transform_format = MultiMesh.TRANSFORM_3D
			b_mm.use_colors = true
			var b_box := BoxMesh.new()
			b_box.size = Vector3.ONE
			b_mm.mesh = b_box
			b_mm.instance_count = book_transforms.size()
			for i in range(book_transforms.size()):
				b_mm.set_instance_transform(i, book_transforms[i])
				b_mm.set_instance_color(i, book_colors[i])
			var b_mmi := MultiMeshInstance3D.new()
			var b_mat := StandardMaterial3D.new()
			b_mat.vertex_color_use_as_albedo = true
			b_mat.roughness = 0.74
			b_mmi.multimesh = b_mm
			b_mmi.material_override = b_mat
			add_child(b_mmi)

	# Mystical stars & Arabic markings on wall
	_build_menu_occult_markings(is_lib_bg)

	# Realistic wrought-iron + brass + glass wall oil lantern on left pillar (sputters & goes out periodically)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.07, 0.065, 0.06)
	iron_mat.metallic = 0.88
	iron_mat.roughness = 0.36

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.55, 0.38, 0.14)
	brass_mat.metallic = 0.85
	brass_mat.roughness = 0.30

	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(1.0, 0.90, 0.72, 0.28)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.06

	_menu_lantern_flame_mat = StandardMaterial3D.new()
	_menu_lantern_flame_mat.albedo_color = Color(1.0, 0.74, 0.32)
	_menu_lantern_flame_mat.emission_enabled = true
	_menu_lantern_flame_mat.emission = Color(1.0, 0.52, 0.14)
	_menu_lantern_flame_mat.emission_energy_multiplier = 4.2

	var lx: float = -3.38
	var lz: float = -2.84
	var l_bracket := MeshInstance3D.new()
	var lb_m := BoxMesh.new()
	lb_m.size = Vector3(0.04, 0.045, 0.28)
	l_bracket.mesh = lb_m
	l_bracket.material_override = iron_mat
	l_bracket.position = Vector3(lx, 2.52, lz - 0.08)
	add_child(l_bracket)

	var l_brace := MeshInstance3D.new()
	var lbr_m := BoxMesh.new()
	lbr_m.size = Vector3(0.03, 0.03, 0.24)
	l_brace.mesh = lbr_m
	l_brace.material_override = iron_mat
	l_brace.position = Vector3(lx, 2.43, lz - 0.11)
	l_brace.rotation_degrees.x = 38.0
	add_child(l_brace)

	var l_hood := MeshInstance3D.new()
	var lh_m := CylinderMesh.new()
	lh_m.top_radius = 0.022
	lh_m.bottom_radius = 0.082
	lh_m.height = 0.065
	l_hood.mesh = lh_m
	l_hood.material_override = brass_mat
	l_hood.position = Vector3(lx, 2.42, lz)
	add_child(l_hood)

	var l_glass := MeshInstance3D.new()
	var lg_m := CylinderMesh.new()
	lg_m.top_radius = 0.056
	lg_m.bottom_radius = 0.064
	lg_m.height = 0.16
	l_glass.mesh = lg_m
	l_glass.material_override = glass_mat
	l_glass.position = Vector3(lx, 2.31, lz)
	add_child(l_glass)

	var l_tank := MeshInstance3D.new()
	var lt_m := CylinderMesh.new()
	lt_m.top_radius = 0.072
	lt_m.bottom_radius = 0.088
	lt_m.height = 0.065
	l_tank.mesh = lt_m
	l_tank.material_override = brass_mat
	l_tank.position = Vector3(lx, 2.20, lz)
	add_child(l_tank)

	_menu_lantern_flame = MeshInstance3D.new()
	var lf_m := SphereMesh.new()
	lf_m.radius = 0.028
	lf_m.height = 0.065
	_menu_lantern_flame.mesh = lf_m
	_menu_lantern_flame.material_override = _menu_lantern_flame_mat
	_menu_lantern_flame.position = Vector3(lx, 2.30, lz)
	add_child(_menu_lantern_flame)

	_menu_lantern_light = OmniLight3D.new()
	_menu_lantern_light.position = Vector3(lx + 0.10, 2.30, lz + 0.18)
	_menu_lantern_light.light_color = Color(1.0, 0.56, 0.22)
	_menu_lantern_light.light_energy = 1.28
	_menu_lantern_light.omni_range = 7.2
	_menu_lantern_light.omni_attenuation = 1.35
	add_child(_menu_lantern_light)

	# Airborne dust particles drifting in the dark air
	var mat_dust := StandardMaterial3D.new()
	mat_dust.albedo_color = Color(0.75, 0.72, 0.68, 0.28)
	mat_dust.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mote := SphereMesh.new()
	mote.radius = 0.012
	mote.height = 0.024
	mote.radial_segments = 4
	mote.rings = 2
	mote.material = mat_dust

	var dust := CPUParticles3D.new()
	dust.position = Vector3(-0.3, 1.5, -1.0)
	dust.amount = 34
	dust.lifetime = 4.5
	dust.preprocess = 1.5
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(3.2, 1.4, 2.0)
	dust.gravity = Vector3(0.0, -0.01, 0.0)
	dust.initial_velocity_min = 0.03
	dust.initial_velocity_max = 0.10
	dust.spread = 180.0
	dust.mesh = mote
	add_child(dust)


func _create_organic_normal_tex(seed_val: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = seed_val
	n.frequency = 0.20
	n.fractal_octaves = 4
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	for y in range(sz):
		for x in range(sz):
			h[y * sz + x] = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var nv: Vector3 = Vector3((h[y * sz + xm] - h[y * sz + xp]) * 3.6, (h[ym * sz + x] - h[yp * sz + x]) * 3.6, 1.0).normalized()
			img.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_possessed_skin_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 419
	n.frequency = 0.18
	n.fractal_octaves = 4
	var n_blood := FastNoiseLite.new()
	n_blood.seed = 881
	n_blood.frequency = 0.12
	n_blood.fractal_octaves = 3
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 907
	for y in range(sz):
		for x in range(sz):
			var v: float = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var b_v: float = n_blood.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var grime: float = clampf((v - 0.50) * 1.45, 0.0, 0.40)
			var blood_patch: float = clampf((b_v - 0.66) * 3.1, 0.0, 1.0)
			var spatter: float = 0.76 if rng.randf() < 0.028 else 0.0
			var blood: float = maxf(blood_patch * 0.72, spatter)
			var r: float = clampf(0.42 + v * 0.10 - grime * 0.16, 0.08, 0.76)
			var g: float = clampf(0.49 + v * 0.10 - grime * 0.17, 0.08, 0.79)
			var b: float = clampf(0.45 + v * 0.09 - grime * 0.16, 0.08, 0.76)
			r = lerpf(r, 0.22, blood)
			g = lerpf(g, 0.032, blood)
			b = lerpf(b, 0.028, blood)
			img.set_pixel(x, y, Color(r, g, b))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_face_albedo_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 419
	n.frequency = 0.15
	n.fractal_octaves = 4
	var sz: int = 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1453
	for py in range(sz):
		var v: float = float(py) / float(sz - 1)
		for px in range(sz):
			var u: float = float(px) / float(sz - 1)
			var nv: float = n.get_noise_2d(float(px), float(py)) * 0.5 + 0.5
			var grime: float = clampf((nv - 0.48) * 1.35, 0.0, 0.34)
			var r: float = 0.44 + nv * 0.11 - grime * 0.18
			var g: float = 0.53 + nv * 0.11 - grime * 0.19
			var b: float = 0.48 + nv * 0.10 - grime * 0.18

			var dx_c: float = u - 0.5
			var side_hair: float = smoothstep(0.19, 0.26, absf(dx_c))
			var top_hair: float = 1.0 - smoothstep(0.16, 0.25, v)
			var temple_dip: float = exp(-pow((absf(dx_c) - 0.13) / 0.045, 2.0)) * (1.0 - smoothstep(0.24, 0.38, v))
			var hair_mask: float = maxf(maxf(side_hair, top_hair), temple_dip * 0.85)
			r = lerpf(r, 0.015, hair_mask)
			g = lerpf(g, 0.018, hair_mask)
			b = lerpf(b, 0.018, hair_mask)

			for ex_s in [-1.0, 1.0]:
				var ex: float = 0.5 + ex_s * 0.056
				var ey: float = 0.435
				var ed: float = sqrt(pow((u - ex) / 0.040, 2.0) + pow((v - ey) / 0.042, 2.0))
				var sock_sh: float = clampf(1.0 - ed, 0.0, 1.0)
				sock_sh = sock_sh * sock_sh * 0.94
				r = lerpf(r, 0.022, sock_sh)
				g = lerpf(g, 0.026, sock_sh)
				b = lerpf(b, 0.025, sock_sh)

				var bx_dist: float = (u - 0.5) * ex_s
				if bx_dist >= 0.012 and bx_dist <= 0.088:
					var brow_y: float = 0.372 - (bx_dist - 0.012) * 0.42
					var brow_w: float = 0.011
					var brow_a: float = clampf(1.0 - absf(v - brow_y) / brow_w, 0.0, 1.0)
					r = lerpf(r, 0.014, brow_a * 0.92)
					g = lerpf(g, 0.016, brow_a * 0.92)
					b = lerpf(b, 0.015, brow_a * 0.92)

				var hx: float = 0.5 + ex_s * 0.072
				var hy: float = 0.61
				var hd: float = sqrt(pow((u - hx) / 0.042, 2.0) + pow((v - hy) / 0.070, 2.0))
				var hol_sh: float = clampf(1.0 - hd, 0.0, 1.0) * 0.42
				r = lerpf(r, 0.14, hol_sh)
				g = lerpf(g, 0.17, hol_sh)
				b = lerpf(b, 0.16, hol_sh)

				var nx: float = 0.5 + ex_s * 0.014
				var nd: float = sqrt(pow((u - nx) / 0.010, 2.0) + pow((v - 0.598) / 0.012, 2.0))
				var nos_sh: float = clampf(1.0 - nd, 0.0, 1.0) * 0.85
				r = lerpf(r, 0.05, nos_sh)
				g = lerpf(g, 0.05, nos_sh)
				b = lerpf(b, 0.05, nos_sh)

			if absf(dx_c) < 0.076:
				var corner_up: float = pow(absf(dx_c) / 0.074, 2.0) * 0.028
				var mouth_y: float = 0.728 - corner_up
				var mouth_half_h: float = 0.015 * (1.0 - pow(absf(dx_c) / 0.078, 2.0))
				var dist_m: float = absf(v - mouth_y)
				if dist_m < mouth_half_h + 0.014:
					if dist_m < mouth_half_h:
						var is_tooth: bool = (v < mouth_y + mouth_half_h * 0.20) and (absf(dx_c) < 0.048) and (fmod(absf(dx_c) * 180.0, 1.0) < 0.74)
						if is_tooth:
							r = 0.62
							g = 0.60
							b = 0.54
						else:
							r = 0.025
							g = 0.014
							b = 0.016
					else:
						var lip_f: float = 1.0 - clampf((dist_m - mouth_half_h) / 0.014, 0.0, 1.0)
						r = lerpf(r, 0.14, lip_f * 0.88)
						g = lerpf(g, 0.04, lip_f * 0.88)
						b = lerpf(b, 0.045, lip_f * 0.88)

			if hair_mask < 0.35 and rng.randf() < 0.018:
				r = lerpf(r, 0.22, 0.45)
				g = lerpf(g, 0.05, 0.45)
				b = lerpf(b, 0.04, 0.45)

			img.set_pixel(px, py, Color(clampf(r, 0.0, 1.0), clampf(g, 0.0, 1.0), clampf(b, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_eye_iris_texture() -> ImageTexture:
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var col := Color(0.84, 0.92, 0.88)
			if d < 0.18:
				col = Color(0.22, 0.32, 0.30)
			elif d < 0.48:
				var streak: float = sin(atan2(dy, dx) * 18.0) * 0.06
				col = Color(0.70 + streak, 0.86 + streak, 0.82 + streak)
			elif d < 0.56:
				col = Color(0.28, 0.38, 0.36)
			img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _create_tattered_gown_texture() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 337
	n.frequency = 0.16
	n.fractal_octaves = 4
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var v_norm: float = float(y) / float(sz - 1)
		for x in range(sz):
			var u_norm: float = float(x) / float(sz - 1)
			var pleat: float = sin(u_norm * TAU * 18.0) * 0.5 + 0.5
			var grime: float = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var mud: float = clampf((v_norm - 0.56) * 1.9, 0.0, 0.78) * clampf(grime * 1.25, 0.0, 1.0)
			var blood_spot: float = clampf((grime - 0.70) * 3.8, 0.0, 0.82)
			var base: float = 0.012 + pleat * 0.026 + grime * 0.012
			var r: float = base + mud * 0.072 + blood_spot * 0.14
			var g: float = base + mud * 0.058 + blood_spot * 0.014
			var b: float = base + mud * 0.042 + blood_spot * 0.014
			img.set_pixel(x, y, Color(r, g, b))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_lofted_grid_mesh(rings: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var v_count: int = rings.size()
	if v_count < 2:
		return st.commit()
	var u_count: int = (rings[0] as Array).size()
	for j in range(v_count - 1):
		var v0: float = float(j) / float(v_count - 1)
		var v1: float = float(j + 1) / float(v_count - 1)
		var row0: Array = rings[j] as Array
		var row1: Array = rings[j + 1] as Array
		for i in range(u_count - 1):
			var u0: float = float(i) / float(u_count - 1)
			var u1: float = float(i + 1) / float(u_count - 1)
			var p00: Vector3 = row0[i] as Vector3
			var p10: Vector3 = row1[i] as Vector3
			var p11: Vector3 = row1[i + 1] as Vector3
			var p01: Vector3 = row0[i + 1] as Vector3
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _create_sculpted_head_mesh() -> ArrayMesh:
	var v_segs: int = 26
	var u_segs: int = 36
	var rings: Array = []
	for j in range(v_segs + 1):
		var v: float = float(j) / float(v_segs)
		var theta: float = lerpf(0.06, PI - 0.14, v)
		var sin_t: float = sin(theta)
		var cos_t: float = cos(theta)
		var base_y: float = cos_t * 0.155
		var jaw_taper: float = 1.0 - smoothstep(0.50, 0.98, v) * 0.42
		var base_rx: float = 0.106 * sin_t * jaw_taper
		var base_rz: float = 0.122 * sin_t * (1.0 - smoothstep(0.62, 1.0, v) * 0.24)
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var sx: float = sin(ang)
			var cz: float = cos(ang)
			var px: float = sx * base_rx
			var py: float = base_y
			var pz: float = cz * base_rz
			if cz < 0.0:
				var f_weight: float = clampf(-cz, 0.0, 1.0)
				var brow_push: float = exp(-pow((v - 0.34) / 0.065, 2.0)) * exp(-pow(px / 0.060, 2.0)) * 0.011
				pz -= brow_push * f_weight
				for ex_s in [-1.0, 1.0]:
					var sock_d: float = pow((px - ex_s * 0.037) / 0.022, 2.0) + pow((v - 0.44) / 0.065, 2.0)
					pz += exp(-sock_d) * 0.020 * f_weight
					var chk_d: float = pow((px - ex_s * 0.050) / 0.024, 2.0) + pow((v - 0.54) / 0.060, 2.0)
					pz -= exp(-chk_d) * 0.011 * f_weight
					var hol_d: float = pow((px - ex_s * 0.042) / 0.024, 2.0) + pow((v - 0.66) / 0.085, 2.0)
					pz += exp(-hol_d) * 0.015 * f_weight
				if v >= 0.35 and v <= 0.64:
					var nose_t: float = clampf((v - 0.36) / 0.23, 0.0, 1.0)
					var nose_w: float = lerpf(0.011, 0.016, nose_t)
					var nose_prof: float = sin(nose_t * PI * 0.68) * 0.026
					var nose_g: float = exp(-pow(px / nose_w, 2.0)) * (1.0 - smoothstep(0.58, 0.64, v))
					pz -= nose_prof * nose_g * f_weight
				var muz_g: float = exp(-pow(px / 0.044, 2.0)) * exp(-pow((v - 0.74) / 0.095, 2.0))
				pz -= 0.010 * muz_g * f_weight
				var corner_lift: float = pow(clampf(absf(px) / 0.042, 0.0, 1.0), 2.0) * 0.052
				var grin_v: float = 0.735 - corner_lift
				var grin_g: float = exp(-pow((v - grin_v) / 0.026, 2.0)) * (1.0 - smoothstep(0.032, 0.048, absf(px)))
				pz += 0.014 * grin_g * f_weight
				var chin_g: float = exp(-pow(px / 0.030, 2.0)) * exp(-pow((v - 0.87) / 0.070, 2.0))
				pz -= 0.013 * chin_g * f_weight
				py -= 0.010 * chin_g
			row.append(Vector3(px, py, pz))
		rings.append(row)
	return _build_lofted_grid_mesh(rings)


func _create_hair_ribbon_mesh(pts: Array, half_w_top: float, half_w_bot: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cnt: int = pts.size()
	if cnt < 2:
		return st.commit()
	for j in range(cnt - 1):
		var t0: float = float(j) / float(cnt - 1)
		var t1: float = float(j + 1) / float(cnt - 1)
		var p0: Vector3 = pts[j] as Vector3
		var p1: Vector3 = pts[j + 1] as Vector3
		var w0: float = lerpf(half_w_top, half_w_bot, t0)
		var w1: float = lerpf(half_w_top, half_w_bot, t1)
		var dir: Vector3 = (p1 - p0).normalized()
		var side: Vector3 = dir.cross(Vector3(0.0, 0.0, -1.0))
		if side.length() < 0.05:
			side = dir.cross(Vector3(1.0, 0.0, 0.0))
		side = side.normalized()
		var a: Vector3 = p0 - side * w0
		var b: Vector3 = p1 - side * w1
		var c: Vector3 = p1 + side * w1
		var d: Vector3 = p0 + side * w0
		st.set_uv(Vector2(0.0, t0))
		st.add_vertex(a)
		st.set_uv(Vector2(0.0, t1))
		st.add_vertex(b)
		st.set_uv(Vector2(1.0, t1))
		st.add_vertex(c)
		st.set_uv(Vector2(0.0, t0))
		st.add_vertex(a)
		st.set_uv(Vector2(1.0, t1))
		st.add_vertex(c)
		st.set_uv(Vector2(1.0, t0))
		st.add_vertex(d)
	st.generate_normals()
	return st.commit()


func _create_sculpted_bodice_mesh() -> ArrayMesh:
	var v_segs: int = 10
	var u_segs: int = 40
	var rings: Array = []
	for j in range(v_segs + 1):
		var v: float = float(j) / float(v_segs)
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var frontness: float = maxf(-cos(ang), 0.0)
			var y_top: float = lerpf(1.66, 1.50, pow(frontness, 1.5))
			var y_bot: float = lerpf(1.24, 1.07, pow(frontness, 2.2))
			var py: float = lerpf(y_top, y_bot, v)
			var bust_bump: float = sin(clampf(v / 0.58, 0.0, 1.0) * PI) * 0.022 * pow(frontness, 1.6)
			var waist_curve: float = 1.0 - sin(clampf((v - 0.15) / 0.85, 0.0, 1.0) * PI * 0.65) * 0.28
			var rx: float = lerpf(0.185, 0.128, v) * (0.94 + 0.06 * waist_curve)
			var rz: float = lerpf(0.112, 0.088, v) + bust_bump
			var px: float = sin(ang) * rx
			var pz: float = cos(ang) * rz - 0.010
			row.append(Vector3(px, py, pz))
		rings.append(row)
	return _build_lofted_grid_mesh(rings)


func _create_tattered_skirt_mesh() -> ArrayMesh:
	var v_segs: int = 16
	var u_segs: int = 64
	var rings: Array = []
	for j in range(v_segs + 1):
		var v: float = float(j) / float(v_segs)
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var frontness: float = maxf(-cos(ang), 0.0)
			var y_top: float = lerpf(1.25, 1.08, pow(frontness, 2.2))
			var tatter_wave: float = absf(sin(u * TAU * 7.5 + 0.6)) * 0.19 + absf(sin(u * TAU * 13.0)) * 0.09
			var front_slit: float = smoothstep(0.76, 0.98, frontness) * 0.46
			var y_bot: float = clampf(0.03 + tatter_wave + front_slit, 0.02, 0.72)
			var py: float = lerpf(y_top, y_bot, v)
			var flare_rx: float = lerpf(0.132, 0.375, pow(v, 0.85))
			var flare_rz: float = lerpf(0.090, 0.305, pow(v, 0.85))
			var pleat_amp: float = lerpf(0.004, 0.030, v)
			var pleat: float = sin(u * TAU * 18.0) * pleat_amp
			var slit_flare: float = smoothstep(0.68, 0.94, frontness) * v * 0.045
			var px: float = sin(ang) * (flare_rx + pleat + slit_flare)
			var back_sweep: float = maxf(cos(ang), 0.0) * pow(v, 1.6) * 0.14
			var pz: float = cos(ang) * (flare_rz + pleat * 0.75) + back_sweep - 0.01
			row.append(Vector3(px, py, pz))
		rings.append(row)
	return _build_lofted_grid_mesh(rings)


func _create_sculpted_shin_mesh(l_side: float) -> ArrayMesh:
	var v_segs: int = 12
	var u_segs: int = 18
	var rings: Array = []
	for j in range(v_segs + 1):
		var v: float = float(j) / float(v_segs)
		var py: float = lerpf(0.0, -0.66, v)
		var calf_swell: float = exp(-pow((v - 0.28) / 0.22, 2.0)) * 0.012
		var rx: float = lerpf(0.052, 0.030, v) + calf_swell
		var rz: float = lerpf(0.056, 0.034, v) + calf_swell * 1.15
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var z_off: float = calf_swell * 0.6 if cos(ang) > 0.0 else 0.0
			row.append(Vector3(sin(ang) * rx + l_side * 0.002 * sin(v * PI), py, cos(ang) * rz + z_off))
		rings.append(row)
	return _build_lofted_grid_mesh(rings)


func _create_sculpted_foot_mesh(l_side: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u_segs: int = 16
	var z_steps: int = 12
	var rings: Array = []
	for j in range(z_steps + 1):
		var t: float = float(j) / float(z_steps)
		var pz: float = lerpf(0.042, -0.142, t)
		var width_curve: float = 0.026 + sin(clampf(t / 0.86, 0.0, 1.0) * PI) * 0.016
		if t > 0.72:
			width_curve = lerpf(0.040, 0.026, (t - 0.72) / 0.28)
		var height_curve: float = lerpf(0.036, 0.012, pow(t, 0.75))
		var arch_lift: float = exp(-pow((t - 0.38) / 0.16, 2.0)) * 0.008
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var cx: float = sin(ang) * width_curve - l_side * t * 0.008
			var cy: float = maxf(cos(ang) * height_curve, -height_curve * 0.45) + arch_lift
			if cy < 0.002:
				cy = 0.002
			row.append(Vector3(cx, cy, pz))
		rings.append(row)
	for j in range(z_steps):
		var v0: float = float(j) / float(z_steps)
		var v1: float = float(j + 1) / float(z_steps)
		var row0: Array = rings[j] as Array
		var row1: Array = rings[j + 1] as Array
		for i in range(u_segs):
			var u0: float = float(i) / float(u_segs)
			var u1: float = float(i + 1) / float(u_segs)
			var p00: Vector3 = row0[i] as Vector3
			var p10: Vector3 = row1[i] as Vector3
			var p11: Vector3 = row1[i + 1] as Vector3
			var p01: Vector3 = row0[i + 1] as Vector3
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _create_sculpted_sleeve_mesh(side: float) -> ArrayMesh:
	var v_segs: int = 12
	var u_segs: int = 20
	var rings: Array = []
	for j in range(v_segs + 1):
		var v: float = float(j) / float(v_segs)
		var row: Array = []
		for i in range(u_segs + 1):
			var u: float = float(i) / float(u_segs)
			var ang: float = u * TAU
			var jagged_cuff: float = absf(sin(u * TAU * 4.5 + side)) * 0.075
			var py: float = lerpf(0.02, -0.50 - jagged_cuff, v)
			var rx: float = lerpf(0.068, 0.044, v) + (0.008 if v > 0.82 else 0.0)
			var rz: float = lerpf(0.064, 0.042, v)
			var px: float = sin(ang) * rx + side * lerpf(0.0, 0.028, v)
			var pz: float = cos(ang) * rz - lerpf(0.0, 0.025, v)
			row.append(Vector3(px, py, pz))
		rings.append(row)
	return _build_lofted_grid_mesh(rings)


func _build_menu_monster() -> void:
	_monster_root = Node3D.new()
	_monster_root.position = Vector3(-1.35, 0.0, -1.25)
	add_child(_monster_root)
	_monster_root.look_at(Vector3(0.15, 0.0, 2.7), Vector3.UP)

	_visual_root = Node3D.new()
	_monster_root.add_child(_visual_root)

	var cloak_norm := _create_organic_normal_tex(55)
	var skin_norm := _create_organic_normal_tex(77)
	var skin_alb := _create_possessed_skin_texture()
	var face_alb := _create_face_albedo_texture()
	var eye_tex := _create_eye_iris_texture()
	var gown_alb := _create_tattered_gown_texture()

	var mat_robe := StandardMaterial3D.new()
	mat_robe.albedo_texture = gown_alb
	mat_robe.albedo_color = Color(0.95, 0.95, 0.96)
	mat_robe.roughness = 0.93
	mat_robe.normal_enabled = true
	mat_robe.normal_texture = cloak_norm
	mat_robe.normal_scale = 1.9
	mat_robe.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_texture = skin_alb
	mat_skin.albedo_color = Color(0.96, 0.98, 0.96)
	mat_skin.roughness = 0.64
	mat_skin.normal_enabled = true
	mat_skin.normal_texture = skin_norm
	mat_skin.normal_scale = 1.35

	var mat_face := StandardMaterial3D.new()
	mat_face.albedo_texture = face_alb
	mat_face.albedo_color = Color(0.98, 0.99, 0.98)
	mat_face.roughness = 0.60
	mat_face.normal_enabled = true
	mat_face.normal_texture = skin_norm
	mat_face.normal_scale = 1.10

	var mat_blood := StandardMaterial3D.new()
	mat_blood.albedo_color = Color(0.20, 0.024, 0.020)
	mat_blood.roughness = 0.40

	var mat_hair := StandardMaterial3D.new()
	mat_hair.albedo_color = Color(0.010, 0.012, 0.012)
	mat_hair.roughness = 0.78
	mat_hair.normal_enabled = true
	mat_hair.normal_texture = cloak_norm
	mat_hair.normal_scale = 1.4
	mat_hair.cull_mode = BaseMaterial3D.CULL_DISABLED

	var mat_eye := StandardMaterial3D.new()
	mat_eye.albedo_texture = eye_tex
	mat_eye.albedo_color = Color(0.92, 0.97, 0.95)
	mat_eye.emission_enabled = true
	mat_eye.emission = Color(0.76, 0.88, 0.84)
	mat_eye.emission_texture = eye_tex
	mat_eye.emission_energy_multiplier = 4.2

	var mat_claw := StandardMaterial3D.new()
	mat_claw.albedo_color = Color(0.08, 0.055, 0.050)
	mat_claw.roughness = 0.38

	# 1. Sculpted bare lower legs & anatomical 5-toed bare feet peeking out of front skirt slit
	for l_side in [-1.0, 1.0]:
		var leg_pivot := Node3D.new()
		leg_pivot.position = Vector3(l_side * 0.102, 0.72, 0.0)
		_visual_root.add_child(leg_pivot)

		var z_stance: float = -0.025 if l_side < 0.0 else 0.018
		var shin := MeshInstance3D.new()
		shin.mesh = _create_sculpted_shin_mesh(l_side)
		shin.material_override = mat_skin
		shin.position = Vector3(0.0, 0.0, z_stance)
		leg_pivot.add_child(shin)

		var ankle := MeshInstance3D.new()
		var ak_m := SphereMesh.new()
		ak_m.radius = 0.028
		ak_m.height = 0.062
		ankle.mesh = ak_m
		ankle.material_override = mat_skin
		ankle.position = Vector3(0.0, -0.66, z_stance)
		leg_pivot.add_child(ankle)

		var foot_holder := Node3D.new()
		foot_holder.position = Vector3(0.0, -0.715, z_stance)
		foot_holder.rotation_degrees.y = -l_side * 6.0
		leg_pivot.add_child(foot_holder)

		var foot := MeshInstance3D.new()
		foot.mesh = _create_sculpted_foot_mesh(l_side)
		foot.material_override = mat_skin
		foot_holder.add_child(foot)

		for ti_f in range(5):
			var tx_f: float = (float(ti_f) - 2.0) * 0.0115
			var toe_len: float = 0.036 - absf(float(ti_f) - 1.5) * 0.004
			var toe := MeshInstance3D.new()
			var toe_m := CapsuleMesh.new()
			toe_m.radius = 0.0056
			toe_m.height = toe_len
			toe.mesh = toe_m
			toe.material_override = mat_skin
			toe.position = Vector3(tx_f, 0.007, -0.145 - (0.006 if ti_f == 1 else 0.0))
			toe.rotation_degrees.x = 84.0
			foot_holder.add_child(toe)

			var t_nail := MeshInstance3D.new()
			var tn_m := SphereMesh.new()
			tn_m.radius = 0.0042
			tn_m.height = 0.012
			t_nail.mesh = tn_m
			t_nail.material_override = mat_claw
			t_nail.position = Vector3(tx_f, 0.008, -0.162 - (0.006 if ti_f == 1 else 0.0))
			t_nail.rotation_degrees.x = 80.0
			foot_holder.add_child(t_nail)

	# 2. Continuous pleated tattered black Victorian gown skirt with V-slit in front
	var skirt := MeshInstance3D.new()
	skirt.mesh = _create_tattered_skirt_mesh()
	skirt.material_override = mat_robe
	_visual_root.add_child(skirt)

	# 3. Exposed upper pale dirty chest + collarbones + continuous sculpted bodice with chest rip & blood
	var upper_chest := MeshInstance3D.new()
	var uc_m := CylinderMesh.new()
	uc_m.top_radius = 0.128
	uc_m.bottom_radius = 0.145
	uc_m.height = 0.24
	upper_chest.mesh = uc_m
	upper_chest.material_override = mat_skin
	upper_chest.scale = Vector3(1.16, 1.0, 0.62)
	upper_chest.position = Vector3(0.0, 1.62, -0.015)
	_visual_root.add_child(upper_chest)

	for cl_side in [-1.0, 1.0]:
		var clavicle := MeshInstance3D.new()
		var cl_m := CapsuleMesh.new()
		cl_m.radius = 0.012
		cl_m.height = 0.135
		clavicle.mesh = cl_m
		clavicle.material_override = mat_skin
		clavicle.position = Vector3(cl_side * 0.078, 1.685, -0.082)
		clavicle.rotation_degrees = Vector3(0.0, -cl_side * 12.0, 90.0 - cl_side * 10.0)
		_visual_root.add_child(clavicle)

	var bodice := MeshInstance3D.new()
	bodice.mesh = _create_sculpted_bodice_mesh()
	bodice.material_override = mat_robe
	_visual_root.add_child(bodice)

	var chest_rip := MeshInstance3D.new()
	var cr_m := BoxMesh.new()
	cr_m.size = Vector3(0.068, 0.032, 0.014)
	chest_rip.mesh = cr_m
	chest_rip.material_override = mat_skin
	chest_rip.position = Vector3(-0.042, 1.48, -0.102)
	chest_rip.rotation_degrees = Vector3(-12.0, -14.0, -24.0)
	_visual_root.add_child(chest_rip)

	var bodice_blood := MeshInstance3D.new()
	var bb_m := BoxMesh.new()
	bb_m.size = Vector3(0.088, 0.115, 0.012)
	bodice_blood.mesh = bb_m
	bodice_blood.material_override = mat_blood
	bodice_blood.position = Vector3(-0.022, 1.36, -0.098)
	bodice_blood.rotation_degrees = Vector3(0.0, -6.0, 14.0)
	_visual_root.add_child(bodice_blood)

	for s_side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		var sh_m := SphereMesh.new()
		sh_m.radius = 0.072
		sh_m.height = 0.14
		shoulder.mesh = sh_m
		shoulder.material_override = mat_robe
		shoulder.scale = Vector3(1.12, 0.90, 0.88)
		shoulder.position = Vector3(s_side * 0.185, 1.635, -0.012)
		_visual_root.add_child(shoulder)

	# 4. Sculpted anatomical head + UV-mapped painted horror face + piercing ghostly eyes + cascading dark hair ribbons
	_head_pivot = Node3D.new()
	_head_pivot.position = Vector3(0.0, 1.90, -0.022)
	_visual_root.add_child(_head_pivot)

	var neck := MeshInstance3D.new()
	var neck_m := CylinderMesh.new()
	neck_m.top_radius = 0.042
	neck_m.bottom_radius = 0.056
	neck_m.height = 0.22
	neck.mesh = neck_m
	neck.material_override = mat_skin
	neck.position = Vector3(0.0, -0.16, 0.014)
	_head_pivot.add_child(neck)

	var head_mesh_inst := MeshInstance3D.new()
	head_mesh_inst.mesh = _create_sculpted_head_mesh()
	head_mesh_inst.material_override = mat_face
	_head_pivot.add_child(head_mesh_inst)

	for ex_sign in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var eye_mesh := SphereMesh.new()
		eye_mesh.radius = 0.0175
		eye_mesh.height = 0.026
		eye.mesh = eye_mesh
		eye.material_override = mat_eye
		eye.scale = Vector3(1.12, 0.72, 0.76)
		eye.position = Vector3(ex_sign * 0.036, 0.019, -0.114)
		eye.rotation_degrees = Vector3(0.0, -ex_sign * 10.0, ex_sign * 6.0)
		_head_pivot.add_child(eye)

	var eye_light := OmniLight3D.new()
	eye_light.position = Vector3(0.0, 0.04, -0.34)
	eye_light.light_color = Color(0.80, 0.90, 0.87)
	eye_light.light_energy = 1.45
	eye_light.omni_range = 2.6
	_head_pivot.add_child(eye_light)

	_mouth_flash_mount = Node3D.new()
	_mouth_flash_mount.position = Vector3(0.0, -0.072, -0.132)
	_mouth_flash_mount.rotation_degrees = Vector3(-4.0, 0.0, 0.0)
	_head_pivot.add_child(_mouth_flash_mount)

	var ribbon_specs := [
		[Vector3(-0.020, 0.145, -0.020), Vector3(-0.075, 0.105, -0.082), Vector3(-0.108, 0.010, -0.088), Vector3(-0.128, -0.18, -0.068), Vector3(-0.145, -0.44, -0.035), 0.024, 0.004],
		[Vector3(0.020, 0.145, -0.020), Vector3(0.075, 0.105, -0.082), Vector3(0.108, 0.010, -0.088), Vector3(0.128, -0.18, -0.068), Vector3(0.145, -0.44, -0.035), 0.024, 0.004],
		[Vector3(-0.012, 0.148, -0.045), Vector3(-0.056, 0.090, -0.108), Vector3(-0.076, -0.010, -0.115), Vector3(-0.095, -0.16, -0.095), Vector3(-0.110, -0.34, -0.075), 0.009, 0.002],
		[Vector3(0.012, 0.148, -0.045), Vector3(0.056, 0.090, -0.108), Vector3(0.076, -0.010, -0.115), Vector3(0.095, -0.16, -0.095), Vector3(0.110, -0.34, -0.075), 0.009, 0.002],
		[Vector3(-0.050, 0.138, 0.020), Vector3(-0.116, 0.060, -0.005), Vector3(-0.145, -0.10, 0.015), Vector3(-0.165, -0.32, 0.025), Vector3(-0.175, -0.58, 0.015), 0.046, 0.010],
		[Vector3(0.050, 0.138, 0.020), Vector3(0.116, 0.060, -0.005), Vector3(0.145, -0.10, 0.015), Vector3(0.165, -0.32, 0.025), Vector3(0.175, -0.58, 0.015), 0.046, 0.010],
	]
	for rs in ribbon_specs:
		var rib := MeshInstance3D.new()
		rib.mesh = _create_hair_ribbon_mesh([rs[0], rs[1], rs[2], rs[3], rs[4]], float(rs[5]), float(rs[6]))
		rib.material_override = mat_hair
		_head_pivot.add_child(rib)

	for bhi in range(7):
		var bx: float = (float(bhi) - 3.0) * 0.044
		var b_len: float = -0.62 - float(bhi % 2) * 0.09
		var b_rib := MeshInstance3D.new()
		b_rib.mesh = _create_hair_ribbon_mesh([
			Vector3(bx * 0.45, 0.135, 0.035),
			Vector3(bx * 0.85, 0.040, 0.118),
			Vector3(bx * 1.05, -0.16, 0.130),
			Vector3(bx * 1.15, -0.38, 0.125),
			Vector3(bx * 1.25, b_len, 0.115),
		], 0.044, 0.012)
		b_rib.material_override = mat_hair
		_head_pivot.add_child(b_rib)

	_idle_arm = _create_arm_mesh(mat_robe, mat_skin, mat_claw, 1.0, true)
	_idle_arm.position = Vector3(0.215, 1.63, -0.012)
	_visual_root.add_child(_idle_arm)

	_flash_arm = _create_arm_mesh(mat_robe, mat_skin, mat_claw, -1.0, false)
	_flash_arm.position = Vector3(-0.215, 1.63, -0.012)
	_visual_root.add_child(_flash_arm)

	_flash_hand_mount = Node3D.new()
	_flash_hand_mount.position = Vector3(-0.028, -0.79, -0.098)
	_flash_arm.add_child(_flash_hand_mount)

	_flash_open_hand = Node3D.new()
	_flash_open_hand.position = Vector3(-0.030, -0.84, -0.108)
	_flash_open_hand.visible = false
	_flash_arm.add_child(_flash_open_hand)

	var open_palm := MeshInstance3D.new()
	var oph_m := SphereMesh.new()
	oph_m.radius = 0.038
	oph_m.height = 0.095
	open_palm.mesh = oph_m
	open_palm.material_override = mat_skin
	open_palm.scale = Vector3(0.82, 1.15, 0.56)
	_flash_open_hand.add_child(open_palm)

	for ci_o in [-0.028, -0.014, 0.0, 0.014, 0.028]:
		var f_o := MeshInstance3D.new()
		var fo_m := CapsuleMesh.new()
		fo_m.radius = 0.0058
		fo_m.height = 0.115 if absf(float(ci_o)) < 0.020 else 0.088
		f_o.mesh = fo_m
		f_o.material_override = mat_skin
		f_o.position = Vector3(float(ci_o), -0.08, -0.018)
		f_o.rotation_degrees = Vector3(24.0, 0.0, float(ci_o) * 280.0)
		_flash_open_hand.add_child(f_o)

		var claw_o := MeshInstance3D.new()
		var clo_m := CylinderMesh.new()
		clo_m.top_radius = 0.0046
		clo_m.bottom_radius = 0.0010
		clo_m.height = 0.042
		claw_o.mesh = clo_m
		claw_o.material_override = mat_claw
		claw_o.position = Vector3(float(ci_o) * 1.18, -0.145, -0.038)
		claw_o.rotation_degrees = Vector3(32.0, 0.0, float(ci_o) * 320.0)
		_flash_open_hand.add_child(claw_o)

	_flash_aim_pivot = Node3D.new()
	_flash_hand_mount.add_child(_flash_aim_pivot)

	_grip_hand_holder = Node3D.new()
	_flash_aim_pivot.add_child(_grip_hand_holder)
	_attach_grip_hand(_grip_hand_holder, mat_skin, mat_claw)

	var mat_metal := StandardMaterial3D.new()
	mat_metal.albedo_color = Color(0.14, 0.15, 0.18)
	mat_metal.metallic = 0.82
	mat_metal.roughness = 0.32

	var mat_bezel := StandardMaterial3D.new()
	mat_bezel.albedo_color = Color(0.24, 0.25, 0.28)
	mat_bezel.metallic = 0.88
	mat_bezel.roughness = 0.24

	var torch_body := MeshInstance3D.new()
	var tb_mesh := CylinderMesh.new()
	tb_mesh.top_radius = 0.042
	tb_mesh.bottom_radius = 0.036
	tb_mesh.height = 0.34
	torch_body.mesh = tb_mesh
	torch_body.material_override = mat_metal
	torch_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch_body.rotation_degrees.x = 90.0
	torch_body.position = Vector3(0.0, 0.0, -0.04)
	_flash_aim_pivot.add_child(torch_body)

	var torch_head := MeshInstance3D.new()
	var th_mesh := CylinderMesh.new()
	th_mesh.top_radius = 0.068
	th_mesh.bottom_radius = 0.044
	th_mesh.height = 0.11
	torch_head.mesh = th_mesh
	torch_head.material_override = mat_bezel
	torch_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	torch_head.rotation_degrees.x = -90.0
	torch_head.position = Vector3(0.0, 0.0, -0.22)
	_flash_aim_pivot.add_child(torch_head)

	_lens_mat = StandardMaterial3D.new()
	_lens_mat.albedo_color = Color(1.0, 0.94, 0.76)
	_lens_mat.emission_enabled = true
	_lens_mat.emission = Color(1.0, 0.90, 0.65)
	_lens_mat.emission_energy_multiplier = 2.6

	var lens := MeshInstance3D.new()
	var lens_mesh := CylinderMesh.new()
	lens_mesh.top_radius = 0.056
	lens_mesh.bottom_radius = 0.056
	lens_mesh.height = 0.02
	lens.mesh = lens_mesh
	lens.material_override = _lens_mat
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lens.rotation_degrees.x = 90.0
	lens.position = Vector3(0.0, 0.0, -0.275)
	_flash_aim_pivot.add_child(lens)

	_flash_lens_marker = Marker3D.new()
	_flash_lens_marker.position = Vector3(0.0, 0.0, -0.29)
	_flash_aim_pivot.add_child(_flash_lens_marker)

	_hand_spotlight = SpotLight3D.new()
	_hand_spotlight.position = Vector3(0.0, 0.0, -0.30)
	_hand_spotlight.light_color = Color(1.0, 0.93, 0.78)
	_hand_spotlight.light_energy = 4.8
	_hand_spotlight.spot_range = 14.0
	_hand_spotlight.spot_angle = 26.0
	_hand_spotlight.spot_attenuation = 1.15
	_hand_spotlight.shadow_enabled = true
	_flash_aim_pivot.add_child(_hand_spotlight)

	var mat_smoke := StandardMaterial3D.new()
	mat_smoke.albedo_color = Color(0.008, 0.010, 0.010, 0.32)
	mat_smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.11
	smoke_mesh.height = 0.22
	smoke_mesh.radial_segments = 6
	smoke_mesh.rings = 3
	smoke_mesh.material = mat_smoke

	var wisps := CPUParticles3D.new()
	wisps.position = Vector3(0.0, 1.05, 0.0)
	wisps.amount = 14
	wisps.lifetime = 1.4
	wisps.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	wisps.emission_sphere_radius = 0.52
	wisps.gravity = Vector3(0.0, 0.42, 0.0)
	wisps.initial_velocity_min = 0.1
	wisps.initial_velocity_max = 0.32
	wisps.mesh = smoke_mesh
	_visual_root.add_child(wisps)


func _attach_grip_hand(pivot: Node3D, mat_skin: Material, mat_claw: Material) -> void:
	var hand := MeshInstance3D.new()
	var hand_mesh := SphereMesh.new()
	hand_mesh.radius = 0.038
	hand_mesh.height = 0.095
	hand.mesh = hand_mesh
	hand.material_override = mat_skin
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hand.scale = Vector3(0.82, 0.92, 1.08)
	hand.position = Vector3(-0.020, -0.010, -0.01)
	pivot.add_child(hand)

	for ci in range(4):
		var z_off: float = -0.042 + float(ci) * 0.026
		var claw := MeshInstance3D.new()
		var claw_mesh := CylinderMesh.new()
		claw_mesh.top_radius = 0.0056
		claw_mesh.bottom_radius = 0.0014
		claw_mesh.height = 0.088
		claw.mesh = claw_mesh
		claw.material_override = mat_claw
		claw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		claw.position = Vector3(0.010, 0.020, z_off)
		claw.rotation_degrees = Vector3(0.0, 0.0, -72.0)
		pivot.add_child(claw)


func _create_arm_mesh(mat_robe: Material, mat_skin: Material, mat_claw: Material, side: float, include_hand: bool = true) -> Node3D:
	var arm_pivot := Node3D.new()

	var sleeve := MeshInstance3D.new()
	sleeve.mesh = _create_sculpted_sleeve_mesh(side)
	sleeve.material_override = mat_robe
	arm_pivot.add_child(sleeve)

	var sleeve_rip := MeshInstance3D.new()
	var sr_m := SphereMesh.new()
	sr_m.radius = 0.032
	sr_m.height = 0.070
	sleeve_rip.mesh = sr_m
	sleeve_rip.material_override = mat_skin
	sleeve_rip.scale = Vector3(0.75, 1.0, 0.72)
	sleeve_rip.position = Vector3(side * 0.042, -0.24, -0.018)
	arm_pivot.add_child(sleeve_rip)

	var forearm := MeshInstance3D.new()
	var fa_m := CylinderMesh.new()
	fa_m.top_radius = 0.032
	fa_m.bottom_radius = 0.020
	fa_m.height = 0.34
	forearm.mesh = fa_m
	forearm.material_override = mat_skin
	forearm.position = Vector3(side * 0.028, -0.65, -0.050)
	forearm.rotation_degrees.x = 15.0
	arm_pivot.add_child(forearm)

	if include_hand:
		var hand := MeshInstance3D.new()
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.038
		hand_mesh.height = 0.095
		hand.mesh = hand_mesh
		hand.material_override = mat_skin
		hand.scale = Vector3(0.82, 1.15, 0.56)
		hand.position = Vector3(side * 0.030, -0.84, -0.108)
		arm_pivot.add_child(hand)

		for ci in [-0.028, -0.014, 0.0, 0.014, 0.028]:
			var finger := MeshInstance3D.new()
			var f_m := CapsuleMesh.new()
			f_m.radius = 0.0058
			f_m.height = 0.115 if absf(float(ci)) < 0.020 else 0.088
			finger.mesh = f_m
			finger.material_override = mat_skin
			finger.position = Vector3(side * 0.030 + float(ci), -0.92, -0.125)
			finger.rotation_degrees = Vector3(24.0, 0.0, float(ci) * 280.0)
			arm_pivot.add_child(finger)

			var claw := MeshInstance3D.new()
			var claw_mesh := CylinderMesh.new()
			claw_mesh.top_radius = 0.0046
			claw_mesh.bottom_radius = 0.0010
			claw_mesh.height = 0.042
			claw.mesh = claw_mesh
			claw.material_override = mat_claw
			claw.position = Vector3(side * 0.030 + float(ci) * 1.18, -0.985, -0.145)
			claw.rotation_degrees = Vector3(32.0, 0.0, float(ci) * 320.0)
			arm_pivot.add_child(claw)

	return arm_pivot


func _create_radial_glow_texture() -> ImageTexture:
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var falloff: float = pow(clampf(1.0 - d, 0.0, 1.0), 2.15)
			img.set_pixel(x, y, Color(1.0, 0.92, 0.68, falloff))
	return ImageTexture.create_from_image(img)


func _create_beam_cone_texture() -> ImageTexture:
	var w: int = 128
	var h: int = 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var ny: float = (float(y) / float(h - 1)) * 2.0 - 1.0
		for x in range(w):
			var nx: float = float(x) / float(w - 1)
			var half_width: float = lerpf(0.10, 0.92, nx)
			var radial: float = clampf(1.0 - absf(ny) / half_width, 0.0, 1.0)
			radial = radial * radial * (3.0 - 2.0 * radial)
			var length_fade: float = smoothstep(0.0, 0.14, nx) * (1.0 - smoothstep(0.72, 1.0, nx))
			var alpha: float = radial * length_fade
			img.set_pixel(x, y, Color(1.0, 0.92, 0.66, alpha))
	return ImageTexture.create_from_image(img)


func _build_ui_overlay() -> void:
	var ui_layer := CanvasLayer.new()
	add_child(ui_layer)

	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	# Top-right Minimal Version Tag
	var ver_panel := PanelContainer.new()
	ver_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	ver_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	ver_panel.offset_left = -120
	ver_panel.offset_top = 18
	ver_panel.offset_right = -24
	ver_panel.offset_bottom = 46
	ver_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ver_panel.add_theme_stylebox_override("panel", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 10, 4))
	ui_layer.add_child(ver_panel)

	var ver_lbl := Label.new()
	ver_lbl.text = GameConfig.GAME_VERSION.to_upper()
	ver_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ver_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(ver_lbl, _ui_font)
	ver_lbl.add_theme_font_size_override("font_size", 12)
	ver_lbl.add_theme_color_override("font_color", Color(0.74, 0.70, 0.65))
	ver_panel.add_child(ver_lbl)

	# Right-Side Menu Anchor
	var right_anchor := Control.new()
	right_anchor.anchor_left = 0.48
	right_anchor.anchor_top = 0.0
	right_anchor.anchor_right = 1.0
	right_anchor.anchor_bottom = 1.0
	right_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(right_anchor)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_anchor.add_child(center)

	_menu_main_box = VBoxContainer.new()
	_menu_main_box.custom_minimum_size = Vector2(440, 0)
	_menu_main_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_main_box.add_theme_constant_override("separation", 10)
	_menu_main_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_menu_main_box)

	# Editorial Kicker above Title
	var kicker_lbl := Label.new()
	kicker_lbl.text = "ORDU · ULUBEY  /  LANETLİ KÖY"
	kicker_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	kicker_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(kicker_lbl, _ui_font)
	kicker_lbl.add_theme_font_size_override("font_size", 11)
	kicker_lbl.add_theme_color_override("font_color", Color(0.68, 0.24, 0.20, 0.92))
	_menu_main_box.add_child(kicker_lbl)

	# Title
	_title_label = Label.new()
	_title_label.text = "GECE MÜHRÜ"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(_title_label, _display_font)
	_title_label.add_theme_font_size_override("font_size", 42)
	_title_label.add_theme_color_override("font_color", Color(0.86, 0.16, 0.14))
	_title_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.92))
	_title_label.add_theme_constant_override("shadow_offset_x", 2)
	_title_label.add_theme_constant_override("shadow_offset_y", 3)
	_title_label.add_theme_constant_override("shadow_outline_size", 10)
	_menu_main_box.add_child(_title_label)

	var title_rule := ColorRect.new()
	title_rule.custom_minimum_size = Vector2(360, 1)
	title_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_rule.color = Color(0.48, 0.16, 0.14, 0.85)
	title_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_main_box.add_child(title_rule)

	# Subtitle
	_subtitle_label = RichTextLabel.new()
	_subtitle_label.bbcode_enabled = true
	_subtitle_label.fit_content = true
	_subtitle_label.scroll_active = false
	_subtitle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subtitle_label.custom_minimum_size = Vector2(430, 42)
	_apply_rtl_fonts(_subtitle_label)
	_subtitle_label.add_theme_font_size_override("normal_font_size", 14)
	_subtitle_label.add_theme_font_size_override("bold_font_size", 14)
	_subtitle_label.add_theme_color_override("default_color", Color(0.70, 0.67, 0.63))
	_menu_main_box.add_child(_subtitle_label)

	var nav_gap := Control.new()
	nav_gap.custom_minimum_size = Vector2(0, 4)
	nav_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_main_box.add_child(nav_gap)

	# Sharp Left-Bladed Editorial Horror Navigation Strips (no bubbly AI cards)
	var btns_vbox := VBoxContainer.new()
	btns_vbox.add_theme_constant_override("separation", 7)
	btns_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_menu_main_box.add_child(btns_vbox)

	# 1. YENİ OYUN (Primary Blood-Blade Strip)
	_new_game_btn = Button.new()
	_new_game_btn.text = "YENİ OYUN"
	_new_game_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_new_game_btn.focus_mode = Control.FOCUS_NONE
	_new_game_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_new_game_btn.custom_minimum_size = Vector2(360, 54)
	_new_game_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(_new_game_btn, _display_font)
	_new_game_btn.add_theme_font_size_override("font_size", 22)
	_new_game_btn.add_theme_color_override("font_color", Color(0.92, 0.88, 0.82))
	_new_game_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.78))
	_new_game_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 18, 12))
	_new_game_btn.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.98, 0.80, 0.40, 0.96), 2, 0, 18, 12))
	_new_game_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.36, 0.28, 0.98), 2, 0, 18, 12))
	_new_game_btn.pressed.connect(_on_new_game_pressed)
	btns_vbox.add_child(_new_game_btn)
	_hover_targets.append(_new_game_btn)

	# 2. DEVAM ET, 3. AYARLAR, 4. EMEĞİ GEÇENLER, 5. ÇIKIŞ
	GameConfig.load_saved_progress()
	var has_lib_save: bool = GameConfig.has_saved_game and GameConfig.saved_stage == "library"
	var has_any_save: bool = GameConfig.has_saved_game
	var continue_label: String = "DEVAM ET  ·  KÜTÜPHANE" if has_lib_save else "DEVAM ET"
	var other_specs := [
		{"label": continue_label, "cb": Callable(self, "_on_continue_pressed"), "exit": false, "is_continue": true},
		{"label": "AYARLAR", "cb": Callable(self, "_on_settings_pressed"), "exit": false, "is_continue": false},
		{"label": "EMEĞİ GEÇENLER", "cb": Callable(self, "_on_credits_pressed"), "exit": false, "is_continue": false},
		{"label": "ÇIKIŞ", "cb": Callable(self, "_on_exit_pressed"), "exit": true, "is_continue": false}
	]
	for spec_item in other_specs:
		var lbl_text: String = String(spec_item["label"])
		var is_exit: bool = bool(spec_item["exit"])
		var is_cont: bool = bool(spec_item["is_continue"])
		var is_disabled_cont: bool = is_cont and not has_any_save
		var cb: Callable = spec_item["cb"] as Callable
		var s_btn := Button.new()
		s_btn.text = lbl_text
		s_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		s_btn.custom_minimum_size = Vector2(360, 44)
		s_btn.focus_mode = Control.FOCUS_NONE
		s_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		s_btn.disabled = is_disabled_cont
		s_btn.mouse_default_cursor_shape = Control.CURSOR_ARROW if is_disabled_cont else Control.CURSOR_POINTING_HAND
		_apply_font(s_btn, _display_font)
		s_btn.add_theme_font_size_override("font_size", 18)
		if is_disabled_cont:
			s_btn.add_theme_color_override("font_disabled_color", Color(0.36, 0.34, 0.32, 0.55))
			s_btn.add_theme_stylebox_override("disabled", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 18, 9))
		else:
			s_btn.add_theme_color_override("font_color", Color(0.94, 0.84, 0.62) if (is_cont and has_lib_save) else (Color(0.86, 0.83, 0.78) if not is_exit else Color(0.76, 0.58, 0.54)))
			s_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
			s_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 18, 9))
			s_btn.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.96, 0.78, 0.38, 0.96), 2, 0, 18, 9))
			s_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.40, 0.30, 0.98), 2, 0, 18, 9))
			_hover_targets.append(s_btn)
		s_btn.pressed.connect(cb)
		btns_vbox.add_child(s_btn)
		if is_cont:
			_continue_btn = s_btn

	# Controls hint
	var hint := Label.new()
	hint.text = "W A S D: YÜRÜ · SHIFT: KOŞ · F: LAMBA · E: ETKİLEŞİM · ESC: DURAKLAT"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_apply_font(hint, _ui_font)
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.46, 0.43, 0.40))
	_menu_main_box.add_child(hint)

	# Difficulty Selection Panel (opened by YENİ OYUN)
	_diff_select_panel = PanelContainer.new()
	_diff_select_panel.visible = false
	_diff_select_panel.custom_minimum_size = Vector2(410, 0)
	_diff_select_panel.add_theme_stylebox_override("panel", _make_box(Color(0.01, 0.01, 0.014, 0.62), Color(0.38, 0.16, 0.14, 0.76), 1, 0, 26, 22))
	center.add_child(_diff_select_panel)

	var ds_vbox := VBoxContainer.new()
	ds_vbox.add_theme_constant_override("separation", 10)
	_diff_select_panel.add_child(ds_vbox)

	var ds_top_bar := ColorRect.new()
	ds_top_bar.custom_minimum_size = Vector2(0, 2)
	ds_top_bar.color = Color(0.68, 0.16, 0.14, 0.92)
	ds_vbox.add_child(ds_top_bar)

	var ds_title := Label.new()
	ds_title.text = "ZORLUK SEÇİMİ"
	_apply_font(ds_title, _display_font)
	ds_title.add_theme_font_size_override("font_size", 26)
	ds_title.add_theme_color_override("font_color", Color(0.88, 0.82, 0.74))
	ds_vbox.add_child(ds_title)

	var ds_sub := Label.new()
	ds_sub.text = "Karanlığa hangi koşulda gireceğini belirle:"
	_apply_font(ds_sub, _ui_font)
	ds_sub.add_theme_font_size_override("font_size", 13)
	ds_sub.add_theme_color_override("font_color", Color(0.58, 0.55, 0.52))
	ds_vbox.add_child(ds_sub)

	var modal_diffs := [
		{"key": "easy", "title": "KOLAY  —  2 Dua · 2 Büyü (8 Dolap)", "col": Color(0.82, 0.80, 0.74), "bd": Color(0.46, 0.56, 0.44)},
		{"key": "medium", "title": "NORMAL  —  5 Dua · 5 Büyü (5 Dolap)", "col": Color(0.90, 0.78, 0.54), "bd": Color(0.72, 0.52, 0.24)},
		{"key": "hard", "title": "ZOR  —  10 Dua · 10 Büyü (3 Dolap)", "col": Color(0.88, 0.40, 0.36), "bd": Color(0.72, 0.16, 0.14)},
	]
	for md in modal_diffs:
		var m_key: String = String(md["key"])
		var m_col: Color = md["col"] as Color
		var m_btn := Button.new()
		m_btn.text = String(md["title"])
		m_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		m_btn.focus_mode = Control.FOCUS_NONE
		m_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		m_btn.custom_minimum_size = Vector2(354, 48)
		m_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_apply_font(m_btn, _ui_font)
		m_btn.add_theme_font_size_override("font_size", 15)
		m_btn.add_theme_color_override("font_color", m_col)
		m_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.96, 0.82))
		m_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14, 10))
		m_btn.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.98, 0.80, 0.42, 0.98), 2, 0, 14, 10))
		m_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.40, 0.30, 0.98), 2, 0, 14, 10))
		m_btn.pressed.connect(_start_with_difficulty.bind(m_key))
		ds_vbox.add_child(m_btn)
		_hover_targets.append(m_btn)

	var ds_back := Button.new()
	ds_back.text = "GERİ DÖN"
	ds_back.alignment = HORIZONTAL_ALIGNMENT_LEFT
	ds_back.focus_mode = Control.FOCUS_NONE
	ds_back.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	ds_back.custom_minimum_size = Vector2(160, 40)
	ds_back.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(ds_back, _display_font)
	ds_back.add_theme_font_size_override("font_size", 15)
	ds_back.add_theme_color_override("font_color", Color(0.84, 0.80, 0.76))
	ds_back.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	ds_back.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14, 8))
	ds_back.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.98, 0.80, 0.42, 0.98), 2, 0, 14, 8))
	ds_back.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.40, 0.30, 0.98), 2, 0, 14, 8))
	ds_back.pressed.connect(_on_diff_back_pressed)
	ds_vbox.add_child(ds_back)
	_hover_targets.append(ds_back)

	# Inline Settings Panel (toggled by AYARLAR)
	_settings_panel = PanelContainer.new()
	_settings_panel.visible = false
	_settings_panel.custom_minimum_size = Vector2(420, 0)
	_settings_panel.add_theme_stylebox_override("panel", _make_box(Color(0.01, 0.01, 0.014, 0.68), Color(0.38, 0.16, 0.14, 0.78), 1, 0, 26, 20))
	center.add_child(_settings_panel)

	var st_outer := VBoxContainer.new()
	st_outer.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(st_outer)

	var st_top_bar := ColorRect.new()
	st_top_bar.custom_minimum_size = Vector2(0, 2)
	st_top_bar.color = Color(0.68, 0.16, 0.14, 0.92)
	st_outer.add_child(st_top_bar)

	var st_title := Label.new()
	st_title.text = "AYARLAR"
	_apply_font(st_title, _display_font)
	st_title.add_theme_font_size_override("font_size", 24)
	st_title.add_theme_color_override("font_color", Color(0.88, 0.82, 0.74))
	st_outer.add_child(st_title)

	var st_scroll := ScrollContainer.new()
	st_scroll.custom_minimum_size = Vector2(368, 370)
	st_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	st_outer.add_child(st_scroll)

	var st_vbox := VBoxContainer.new()
	st_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	st_vbox.add_theme_constant_override("separation", 10)
	st_scroll.add_child(st_vbox)

	var make_toggle_btn := func(label_txt: String, is_on: bool) -> Button:
		var tb := Button.new()
		tb.focus_mode = Control.FOCUS_NONE
		tb.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		tb.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tb.custom_minimum_size = Vector2(0, 36)
		tb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tb.text = "%s: %s" % [label_txt, ("AÇIK" if is_on else "KAPALI")]
		_apply_font(tb, _ui_font)
		tb.add_theme_font_size_override("font_size", 14)
		tb.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if is_on else Color(0.72, 0.68, 0.64))
		tb.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
		tb.add_theme_stylebox_override("normal", _make_box(Color(0.06, 0.04, 0.04, 0.55), Color(0.42, 0.22, 0.18, 0.65), 1, 0, 12, 6))
		tb.add_theme_stylebox_override("hover", _make_box(Color(0.14, 0.07, 0.05, 0.72), Color(0.94, 0.74, 0.36, 0.92), 1, 0, 12, 6))
		return tb

	# Fullscreen toggle
	var fs_btn: Button = make_toggle_btn.call("Tam Ekran", GameConfig.fullscreen)
	fs_btn.pressed.connect(func():
		GameConfig.fullscreen = not GameConfig.fullscreen
		GameConfig.apply_display_settings()
		GameConfig.save_settings()
		fs_btn.text = "Tam Ekran: %s" % ("AÇIK" if GameConfig.fullscreen else "KAPALI")
		fs_btn.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if GameConfig.fullscreen else Color(0.72, 0.68, 0.64))
	)
	st_vbox.add_child(fs_btn)

	# VSync toggle
	var vsync_btn: Button = make_toggle_btn.call("VSync", GameConfig.vsync_enabled)
	vsync_btn.pressed.connect(func():
		GameConfig.vsync_enabled = not GameConfig.vsync_enabled
		GameConfig.apply_display_settings()
		GameConfig.save_settings()
		vsync_btn.text = "VSync: %s" % ("AÇIK" if GameConfig.vsync_enabled else "KAPALI")
		vsync_btn.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if GameConfig.vsync_enabled else Color(0.72, 0.68, 0.64))
	)
	st_vbox.add_child(vsync_btn)

	# Graphics Quality selector
	var gfx_btn := Button.new()
	gfx_btn.focus_mode = Control.FOCUS_NONE
	gfx_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	gfx_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	gfx_btn.custom_minimum_size = Vector2(0, 36)
	gfx_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	gfx_btn.text = "Grafik Kalitesi: %s" % GameConfig.get_graphics_quality_label()
	_apply_font(gfx_btn, _ui_font)
	gfx_btn.add_theme_font_size_override("font_size", 14)
	gfx_btn.add_theme_color_override("font_color", Color(0.92, 0.84, 0.68))
	gfx_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	gfx_btn.add_theme_stylebox_override("normal", _make_box(Color(0.06, 0.04, 0.04, 0.55), Color(0.42, 0.22, 0.18, 0.65), 1, 0, 12, 6))
	gfx_btn.add_theme_stylebox_override("hover", _make_box(Color(0.14, 0.07, 0.05, 0.72), Color(0.94, 0.74, 0.36, 0.92), 1, 0, 12, 6))
	gfx_btn.pressed.connect(func():
		var order := ["low", "medium", "high"]
		var next_idx: int = (order.find(GameConfig.graphics_quality) + 1) % order.size()
		GameConfig.graphics_quality = String(order[next_idx])
		GameConfig.save_settings()
		gfx_btn.text = "Grafik Kalitesi: %s" % GameConfig.get_graphics_quality_label()
		var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we and we.environment:
			GameConfig.apply_env_settings(we.environment)
	)
	st_vbox.add_child(gfx_btn)

	# Brightness slider
	var bright_lbl := Label.new()
	bright_lbl.text = "Parlaklık: %d%%" % int(round(GameConfig.brightness * 100.0))
	_apply_font(bright_lbl, _ui_font)
	bright_lbl.add_theme_font_size_override("font_size", 14)
	bright_lbl.add_theme_color_override("font_color", Color(0.76, 0.73, 0.68))
	st_vbox.add_child(bright_lbl)

	var bright_slider := HSlider.new()
	bright_slider.min_value = 0.75
	bright_slider.max_value = 1.50
	bright_slider.step = 0.05
	bright_slider.value = GameConfig.brightness
	bright_slider.value_changed.connect(func(v: float):
		GameConfig.brightness = v
		GameConfig.save_settings()
		bright_lbl.text = "Parlaklık: %d%%" % int(round(v * 100.0))
		var we := get_node_or_null("WorldEnvironment") as WorldEnvironment
		if we and we.environment:
			GameConfig.apply_env_settings(we.environment)
	)
	st_vbox.add_child(bright_slider)

	# FOV slider
	var fov_lbl := Label.new()
	fov_lbl.text = "Bakış Açısı (FOV): %d°" % int(round(GameConfig.fov))
	_apply_font(fov_lbl, _ui_font)
	fov_lbl.add_theme_font_size_override("font_size", 14)
	fov_lbl.add_theme_color_override("font_color", Color(0.76, 0.73, 0.68))
	st_vbox.add_child(fov_lbl)

	var fov_slider := HSlider.new()
	fov_slider.min_value = 60.0
	fov_slider.max_value = 95.0
	fov_slider.step = 1.0
	fov_slider.value = GameConfig.fov
	fov_slider.value_changed.connect(func(v: float):
		GameConfig.fov = v
		GameConfig.save_settings()
		fov_lbl.text = "Bakış Açısı (FOV): %d°" % int(round(v))
	)
	st_vbox.add_child(fov_slider)

	# Mouse sensitivity slider
	_sens_val_lbl = Label.new()
	_sens_val_lbl.text = "Fare Hassasiyeti: %.1fx" % (GameConfig.mouse_sensitivity / 0.0024)
	_apply_font(_sens_val_lbl, _ui_font)
	_sens_val_lbl.add_theme_font_size_override("font_size", 14)
	_sens_val_lbl.add_theme_color_override("font_color", Color(0.76, 0.73, 0.68))
	st_vbox.add_child(_sens_val_lbl)

	var sens_slider := HSlider.new()
	sens_slider.min_value = 0.0010
	sens_slider.max_value = 0.0055
	sens_slider.step = 0.0002
	sens_slider.value = GameConfig.mouse_sensitivity
	sens_slider.value_changed.connect(func(v: float):
		GameConfig.mouse_sensitivity = v
		GameConfig.save_settings()
		_sens_val_lbl.text = "Fare Hassasiyeti: %.1fx" % (v / 0.0024)
	)
	st_vbox.add_child(sens_slider)

	# Invert Y toggle
	var inv_btn: Button = make_toggle_btn.call("Y-Eksenini Ters Çevir", GameConfig.invert_y)
	inv_btn.pressed.connect(func():
		GameConfig.invert_y = not GameConfig.invert_y
		GameConfig.save_settings()
		inv_btn.text = "Y-Eksenini Ters Çevir: %s" % ("AÇIK" if GameConfig.invert_y else "KAPALI")
		inv_btn.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if GameConfig.invert_y else Color(0.72, 0.68, 0.64))
	)
	st_vbox.add_child(inv_btn)

	# Volume slider
	_vol_val_lbl = Label.new()
	_vol_val_lbl.text = "Ses Düzeyi: %d%%" % int(round(GameConfig.master_volume * 100.0))
	_apply_font(_vol_val_lbl, _ui_font)
	_vol_val_lbl.add_theme_font_size_override("font_size", 14)
	_vol_val_lbl.add_theme_color_override("font_color", Color(0.76, 0.73, 0.68))
	st_vbox.add_child(_vol_val_lbl)

	var vol_slider := HSlider.new()
	vol_slider.min_value = 0.0
	vol_slider.max_value = 1.25
	vol_slider.step = 0.05
	vol_slider.value = GameConfig.master_volume
	vol_slider.value_changed.connect(func(v: float):
		GameConfig.master_volume = v
		GameConfig.save_settings()
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(v, 0.001)))
		_vol_val_lbl.text = "Ses Düzeyi: %d%%" % int(round(v * 100.0))
	)
	st_vbox.add_child(vol_slider)

	# FPS counter toggle
	var fps_btn: Button = make_toggle_btn.call("FPS Sayacı", GameConfig.show_fps)
	fps_btn.pressed.connect(func():
		GameConfig.show_fps = not GameConfig.show_fps
		GameConfig.save_settings()
		fps_btn.text = "FPS Sayacı: %s" % ("AÇIK" if GameConfig.show_fps else "KAPALI")
		fps_btn.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72) if GameConfig.show_fps else Color(0.72, 0.68, 0.64))
	)
	st_vbox.add_child(fps_btn)

	# Bottom buttons row
	var st_btn_row := HBoxContainer.new()
	st_btn_row.add_theme_constant_override("separation", 12)
	st_outer.add_child(st_btn_row)

	var back_btn := Button.new()
	back_btn.text = "GERİ DÖN"
	back_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	back_btn.custom_minimum_size = Vector2(150, 40)
	back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(back_btn, _display_font)
	back_btn.add_theme_font_size_override("font_size", 15)
	back_btn.add_theme_color_override("font_color", Color(0.86, 0.82, 0.76))
	back_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	back_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14, 8))
	back_btn.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.98, 0.80, 0.42, 0.98), 2, 0, 14, 8))
	back_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.40, 0.30, 0.98), 2, 0, 14, 8))
	back_btn.pressed.connect(_on_settings_pressed)
	st_btn_row.add_child(back_btn)
	_hover_targets.append(back_btn)

	var reset_btn := Button.new()
	reset_btn.text = "SIFIRLA"
	reset_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	reset_btn.custom_minimum_size = Vector2(120, 40)
	reset_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(reset_btn, _ui_font)
	reset_btn.add_theme_font_size_override("font_size", 13)
	reset_btn.add_theme_color_override("font_color", Color(0.76, 0.56, 0.52))
	reset_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.82, 0.72))
	reset_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.42, 0.18, 0.16, 0.55), 1, 0, 12, 8))
	reset_btn.add_theme_stylebox_override("hover", _make_box(Color(0.14, 0.04, 0.04, 0.65), Color(0.92, 0.42, 0.34, 0.95), 1, 0, 12, 8))
	reset_btn.pressed.connect(func():
		GameConfig.reset_settings()
		fs_btn.text = "Tam Ekran: KAPALI"
		fs_btn.add_theme_color_override("font_color", Color(0.72, 0.68, 0.64))
		vsync_btn.text = "VSync: AÇIK"
		vsync_btn.add_theme_color_override("font_color", Color(0.92, 0.86, 0.72))
		gfx_btn.text = "Grafik Kalitesi: ORTA"
		bright_slider.value = GameConfig.brightness
		fov_slider.value = GameConfig.fov
		sens_slider.value = GameConfig.mouse_sensitivity
		vol_slider.value = GameConfig.master_volume
		inv_btn.text = "Y-Eksenini Ters Çevir: KAPALI"
		inv_btn.add_theme_color_override("font_color", Color(0.72, 0.68, 0.64))
		fps_btn.text = "FPS Sayacı: KAPALI"
		fps_btn.add_theme_color_override("font_color", Color(0.72, 0.68, 0.64))
	)
	st_btn_row.add_child(reset_btn)

	# Inline Scrolling Credits Panel (toggled by EMEĞİ GEÇENLER)
	_credits_panel = PanelContainer.new()
	_credits_panel.visible = false
	_credits_panel.custom_minimum_size = Vector2(400, 0)
	_credits_panel.add_theme_stylebox_override("panel", _make_box(Color(0.01, 0.01, 0.014, 0.62), Color(0.38, 0.16, 0.14, 0.76), 1, 0, 26, 22))
	center.add_child(_credits_panel)

	var cr_vbox := VBoxContainer.new()
	cr_vbox.add_theme_constant_override("separation", 12)
	_credits_panel.add_child(cr_vbox)

	var cr_top_bar := ColorRect.new()
	cr_top_bar.custom_minimum_size = Vector2(0, 2)
	cr_top_bar.color = Color(0.68, 0.16, 0.14, 0.92)
	cr_vbox.add_child(cr_top_bar)

	var cr_title := Label.new()
	cr_title.text = "EMEĞİ GEÇENLER"
	cr_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(cr_title, _display_font)
	cr_title.add_theme_font_size_override("font_size", 24)
	cr_title.add_theme_color_override("font_color", Color(0.88, 0.82, 0.74))
	cr_vbox.add_child(cr_title)

	_credits_viewport = Control.new()
	_credits_viewport.custom_minimum_size = Vector2(348, 230)
	_credits_viewport.clip_contents = true
	_credits_viewport.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cr_vbox.add_child(_credits_viewport)

	_credits_scroll_box = VBoxContainer.new()
	_credits_scroll_box.custom_minimum_size = Vector2(348, 0)
	_credits_scroll_box.position = Vector2(0.0, 14.0)
	_credits_scroll_box.add_theme_constant_override("separation", 10)
	_credits_scroll_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_credits_viewport.add_child(_credits_scroll_box)

	var credit_entries := [
		{"role": "KURUCU", "names": ["Mehmet Selim Yıldırım"]},
		{"role": "SES", "names": ["Mehmet Selim Yıldırım"]},
	]
	for ce in credit_entries:
		var r_lbl := Label.new()
		r_lbl.text = String(ce["role"])
		r_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_apply_font(r_lbl, _ui_font)
		r_lbl.add_theme_font_size_override("font_size", 12)
		r_lbl.add_theme_color_override("font_color", Color(0.76, 0.56, 0.28))
		_credits_scroll_box.add_child(r_lbl)

		for nm_str in (ce["names"] as Array):
			var n_lbl := Label.new()
			n_lbl.text = String(nm_str)
			n_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_apply_font(n_lbl, _display_font)
			n_lbl.add_theme_font_size_override("font_size", 20)
			n_lbl.add_theme_color_override("font_color", Color(0.92, 0.89, 0.84))
			_credits_scroll_box.add_child(n_lbl)

		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		_credits_scroll_box.add_child(gap)

	var cr_footer := Label.new()
	cr_footer.text = "GECE MÜHRÜ: KARA MAHZEN"
	cr_footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_apply_font(cr_footer, _ui_font)
	cr_footer.add_theme_font_size_override("font_size", 12)
	cr_footer.add_theme_color_override("font_color", Color(0.50, 0.48, 0.45))
	_credits_scroll_box.add_child(cr_footer)

	var cr_back_btn := Button.new()
	cr_back_btn.text = "GERİ DÖN"
	cr_back_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cr_back_btn.focus_mode = Control.FOCUS_NONE
	cr_back_btn.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	cr_back_btn.custom_minimum_size = Vector2(160, 42)
	cr_back_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_apply_font(cr_back_btn, _display_font)
	cr_back_btn.add_theme_font_size_override("font_size", 15)
	cr_back_btn.add_theme_color_override("font_color", Color(0.86, 0.82, 0.76))
	cr_back_btn.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.80))
	cr_back_btn.add_theme_stylebox_override("normal", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0, 0, 14, 9))
	cr_back_btn.add_theme_stylebox_override("hover", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(0.98, 0.80, 0.42, 0.98), 2, 0, 14, 9))
	cr_back_btn.add_theme_stylebox_override("pressed", _make_box(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.40, 0.30, 0.98), 2, 0, 14, 9))
	cr_back_btn.pressed.connect(_on_credits_pressed)
	cr_vbox.add_child(cr_back_btn)
	_hover_targets.append(cr_back_btn)

	# Additive Flashlight Beam Cone & Button Spotlight Glow rendered OVER the buttons
	_beam_cone_rect = TextureRect.new()
	_beam_cone_rect.texture = _create_beam_cone_texture()
	_beam_cone_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_beam_cone_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_beam_cone_rect.material = add_mat
	_beam_cone_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_beam_cone_rect.visible = false
	ui_layer.add_child(_beam_cone_rect)

	_spot_glow_rect = TextureRect.new()
	_spot_glow_rect.texture = _create_radial_glow_texture()
	_spot_glow_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_spot_glow_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_spot_glow_rect.material = add_mat
	_spot_glow_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spot_glow_rect.visible = false
	ui_layer.add_child(_spot_glow_rect)

