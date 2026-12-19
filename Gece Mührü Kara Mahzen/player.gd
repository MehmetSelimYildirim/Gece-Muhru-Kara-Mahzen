extends CharacterBody3D

signal closet_prompt_changed(prompt_text: String)
signal entered_closet(closet_pos: Vector3)
signal banner_requested(msg: String, duration: float)
signal stats_changed(battery: float, stamina: float, exhausted: bool)

@export var walk_speed: float = 2.65
@export var sprint_speed: float = 4.60
@export var gravity: float = 14.0
@export var mouse_sensitivity: float = 0.0024
@export var base_fov: float = 75.0
@export var sprint_fov: float = 88.0

@onready var body_collision: CollisionShape3D = $CollisionShape3D
@onready var head: Node3D = $Head
@onready var camera_rig: Node3D = $Head/CameraRig
@onready var camera: Camera3D = $Head/CameraRig/Camera3D
@onready var flashlight: SpotLight3D = $Head/CameraRig/Camera3D/Flashlight
@onready var flashlight_outer: SpotLight3D = $Head/CameraRig/Camera3D/FlashlightOuter
@onready var torch_rig: Node3D = $Head/CameraRig/Camera3D/TorchRig
@onready var near_aura: OmniLight3D = $Head/NearAura
@onready var bump_audio: AudioStreamPlayer = $BumpAudioPlayer
@onready var click_audio: AudioStreamPlayer = $ClickAudioPlayer
@onready var step_audio: AudioStreamPlayer = $StepAudioPlayer
@onready var run_step_audio: AudioStreamPlayer = $RunStepAudioPlayer
@onready var breath_audio: AudioStreamPlayer = $BreathAudioPlayer

var _torch_beam_cone: MeshInstance3D
var _torch_lens_mat: StandardMaterial3D
var _lantern_pivot: Node3D
var _lantern_flame: MeshInstance3D
var _player_body_root: Node3D
var _left_foot_pivot: Node3D
var _right_foot_pivot: Node3D
var _left_shoe_root: Node3D
var _right_shoe_root: Node3D
var _left_foot_shadow: MeshInstance3D
var _right_foot_shadow: MeshInstance3D
var _robe_hem: Node3D

var controls_locked: bool = false
var is_hidden: bool = false
var flashlight_on: bool = true
var flash_was_on: bool = true
var battery: float = 100.0
var stamina: float = 100.0
var exhausted: bool = false
var exit_grace: float = 0.0
var is_moving: bool = false
var is_sprinting: bool = false
var god_mode: bool = false
var has_room_key: bool = false

var _battery_drain_rate: float = 2.3
var _stamina_drain_rate: float = 26.0

var _nearby_closets: Array[Node] = []
var _current_closet: Node = null
var _nearby_exit_gates: Array[Node] = []
var _nearby_doors: Array[Node] = []
var _nearby_chests: Array[Node] = []
var _nearby_drawers: Array[Node] = []
var _nearby_loot_cabinets: Array[Node] = []
var _nearby_pickups: Array[Node] = []
var _nearby_pictures: Array[Node] = []
var _closet_animating: bool = false
var _closet_tween: Tween = null
var _door_animating: bool = false
var _door_tween: Tween = null

var _bob_time: float = 0.0
var _prev_step_sign: float = 1.0
var _step_counter: int = 0
var _bob_offset: Vector3 = Vector3.ZERO
var _bob_roll: float = 0.0

var _shake_trauma: float = 0.0
var _shake_decay: float = 1.6
var _shake_time: float = 0.0
var _wall_bump_cooldown: float = 0.0
var _flicker_time: float = 0.0
var _breath_cooldown: float = 0.0

var _jumpscare_cam_active: bool = false
var _catch_grab_active: bool = false
var _catch_grab_lift: float = 0.0
var _noise := FastNoiseLite.new()
var _surface_provider: Node = null
var _stone_walk_stream: AudioStream = null
var _stone_run_stream: AudioStream = null
var _wood_walk_stream: AudioStream = null
var _wood_run_stream: AudioStream = null
var _wood_walk_is_loop: bool = false
var _wood_run_is_loop: bool = false
var _wood_loop_audio: AudioStreamPlayer = null
var _carpet_walk_stream: AudioStreamWAV = null
var _carpet_run_stream: AudioStreamWAV = null


func _enter_tree() -> void:
	_ensure_input_actions()


func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(55.0)
	floor_snap_length = 0.45
	_surface_provider = get_parent().get_node_or_null("LibraryBuilder")
	if _surface_provider == null:
		_surface_provider = get_parent().get_node_or_null("VillageBuilder")
	if _surface_provider == null and get_parent() != null and get_parent().has_method("get_surface_type_at"):
		_surface_provider = get_parent()
	var d: Dictionary = GameConfig.get_diff()
	_battery_drain_rate = float(d["battery_drain"])
	_stamina_drain_rate = float(d["stamina_drain"])
	mouse_sensitivity = GameConfig.mouse_sensitivity
	base_fov = GameConfig.fov
	sprint_fov = base_fov + 9.0

	camera.fov = base_fov
	head.rotation.x = deg_to_rad(-38.0)
	_build_torch_prop()
	_build_player_body_mesh()
	_set_flashlights_visible(flashlight_on)
	_noise.seed = 42
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 3.4
	_build_sounds()
	set_mouse_captured(true)
	stats_changed.emit(battery, stamina, exhausted)


func _ensure_input_actions() -> void:
	var actions := {
		"move_forward": [KEY_W, KEY_UP],
		"move_backward": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"sprint": [KEY_SHIFT],
		"interact": [KEY_E],
		"toggle_flashlight": [KEY_F],
		"pause": [KEY_ESCAPE],
	}
	for action_name in actions:
		if not InputMap.has_action(action_name):
			InputMap.add_action(action_name)
		if InputMap.action_get_events(action_name).is_empty():
			for key_code in actions[action_name]:
				var ev := InputEventKey.new()
				ev.physical_keycode = int(key_code) as Key
				InputMap.action_add_event(action_name, ev)


func _set_flashlights_visible(vis: bool) -> void:
	flashlight.visible = vis
	if flashlight_outer:
		flashlight_outer.visible = vis
	if _torch_beam_cone:
		_torch_beam_cone.visible = false
	if _lantern_flame:
		_lantern_flame.visible = vis
	if _torch_lens_mat:
		_torch_lens_mat.emission_energy_multiplier = 5.4 if vis else 0.0
	_update_near_aura()


func _update_near_aura() -> void:
	if near_aura == null:
		return
	if god_mode:
		near_aura.light_color = Color(0.95, 0.96, 1.0)
		near_aura.light_energy = 2.6
		near_aura.omni_range = 34.0
		near_aura.omni_attenuation = 0.85
	elif _catch_grab_active:
		near_aura.light_color = Color(1.0, 0.60, 0.28)
		near_aura.light_energy = 2.2
		near_aura.omni_range = 3.8
		near_aura.omni_attenuation = 1.15
	elif is_hidden:
		near_aura.light_color = Color(0.62, 0.70, 0.85)
		near_aura.light_energy = 0.55
		near_aura.omni_range = 2.6
		near_aura.omni_attenuation = 1.65
	elif battery <= 0.0:
		near_aura.light_color = Color(0.58, 0.66, 0.82)
		near_aura.light_energy = 0.55
		near_aura.omni_range = 4.2
		near_aura.omni_attenuation = 1.4
	elif not flashlight_on:
		near_aura.light_color = Color(0.58, 0.66, 0.82)
		near_aura.light_energy = 0.50
		near_aura.omni_range = 3.8
		near_aura.omni_attenuation = 1.45
	else:
		near_aura.light_color = Color(1.0, 0.72, 0.38)
		near_aura.light_energy = 2.1
		near_aura.omni_range = 5.5
		near_aura.omni_attenuation = 1.1


func set_mouse_captured(captured: bool) -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func add_battery(amount: float) -> void:
	battery = minf(100.0, battery + amount)
	if not is_hidden:
		flashlight_on = true
		_set_flashlights_visible(true)
	else:
		flash_was_on = true
	stats_changed.emit(battery, stamina, exhausted)


func set_god_mode(enabled: bool) -> void:
	god_mode = enabled
	if god_mode:
		battery = 100.0
		stamina = 100.0
		exhausted = false
	_update_near_aura()
	stats_changed.emit(battery, stamina, exhausted)


func trigger_screen_shake(strength: float, duration: float = 0.45) -> void:
	_shake_trauma = clampf(maxf(_shake_trauma, strength), 0.0, 1.0)
	_shake_decay = 1.0 / maxf(duration, 0.1)


func start_catch_grab(face_world_pos: Vector3) -> void:
	controls_locked = true
	_closet_animating = false
	_door_animating = false
	if _closet_tween and _closet_tween.is_running():
		_closet_tween.kill()
	if _door_tween and _door_tween.is_running():
		_door_tween.kill()
	is_hidden = false
	_catch_grab_active = true
	_jumpscare_cam_active = true
	_stop_wood_loop()
	if breath_audio and breath_audio.playing:
		breath_audio.stop()
	if _player_body_root:
		_player_body_root.visible = false
	_set_flashlights_visible(true)
	flashlight.spot_range = 4.5
	flashlight.light_energy = 4.8
	if flashlight_outer:
		flashlight_outer.spot_range = 3.6
		flashlight_outer.light_energy = 1.8
	_update_near_aura()

	var to_face := face_world_pos - head.global_position
	var flat_dir := Vector3(to_face.x, 0.0, to_face.z)
	var target_yaw: float = rotation.y
	if flat_dir.length() > 0.01:
		target_yaw = rotation.y + wrapf(atan2(-flat_dir.x, -flat_dir.z) - rotation.y, -PI, PI)
	var horiz_len := Vector2(to_face.x, to_face.z).length()
	var target_pitch: float = clampf(atan2(to_face.y, maxf(horiz_len, 0.01)), deg_to_rad(-35.0), deg_to_rad(42.0))

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "rotation:y", target_yaw, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(head, "rotation", Vector3(target_pitch, 0.0, 0.0), 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_catch_grab_lift", 0.09, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	trigger_screen_shake(0.55, 0.72)


func on_monster_strike_hit() -> void:
	trigger_screen_shake(1.0, 0.78)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(head, "rotation:z", deg_to_rad(-16.0), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(head, "rotation:x", head.rotation.x + deg_to_rad(10.0), 0.09).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_catch_grab_lift", 0.02, 0.14)


func start_jumpscare_cam(face_world_pos: Vector3) -> void:
	start_catch_grab(face_world_pos)
	trigger_screen_shake(1.0, 1.45)


func _prune_nearby_list(list: Array[Node]) -> void:
	for i in range(list.size() - 1, -1, -1):
		if list[i] == null or not is_instance_valid(list[i]):
			list.remove_at(i)


func _get_nearest_node(list: Array[Node]) -> Node:
	_prune_nearby_list(list)
	var best: Node = null
	var best_d: float = INF
	for n in list:
		if n is Node3D:
			var d: float = global_position.distance_squared_to((n as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = n
	return best


func _get_nearest_interactable_in(list: Array[Node]) -> Node:
	_prune_nearby_list(list)
	var best: Node = null
	var best_d: float = INF
	for item in list:
		if item.has_method("can_interact") and not bool(item.call("can_interact")):
			continue
		if item is Node3D:
			var d: float = global_position.distance_squared_to((item as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = item
	return best


func _get_nearest_pickup() -> Node:
	_prune_nearby_list(_nearby_pickups)
	var best: Node = null
	var best_d: float = INF
	for item in _nearby_pickups:
		if bool(item.get("_is_collected")):
			continue
		if item.has_method("can_interact") and not bool(item.call("can_interact")):
			continue
		if item is Node3D:
			if not (item as Node3D).visible:
				continue
			var d: float = global_position.distance_squared_to((item as Node3D).global_position)
			if d < best_d:
				best_d = d
				best = item
	return best


func register_nearby_closet(closet: Node) -> void:
	if closet != null and not _nearby_closets.has(closet):
		_nearby_closets.append(closet)
	refresh_interact_prompt()


func unregister_nearby_closet(closet: Node) -> void:
	_nearby_closets.erase(closet)
	refresh_interact_prompt()


func register_nearby_exit_gate(gate: Node) -> void:
	if gate != null and not _nearby_exit_gates.has(gate):
		_nearby_exit_gates.append(gate)
	refresh_interact_prompt()


func unregister_nearby_exit_gate(gate: Node) -> void:
	_nearby_exit_gates.erase(gate)
	refresh_interact_prompt()


func register_nearby_door(door: Node) -> void:
	if door != null and not _nearby_doors.has(door):
		_nearby_doors.append(door)
	refresh_interact_prompt()


func unregister_nearby_door(door: Node) -> void:
	_nearby_doors.erase(door)
	refresh_interact_prompt()


func register_nearby_chest(chest: Node) -> void:
	if chest != null and not _nearby_chests.has(chest):
		_nearby_chests.append(chest)
	refresh_interact_prompt()


func unregister_nearby_chest(chest: Node) -> void:
	_nearby_chests.erase(chest)
	refresh_interact_prompt()


func register_nearby_drawer(drawer: Node) -> void:
	if drawer != null and not _nearby_drawers.has(drawer):
		_nearby_drawers.append(drawer)
	refresh_interact_prompt()


func unregister_nearby_drawer(drawer: Node) -> void:
	_nearby_drawers.erase(drawer)
	refresh_interact_prompt()


func register_nearby_loot_cabinet(cab: Node) -> void:
	if cab != null and not _nearby_loot_cabinets.has(cab):
		_nearby_loot_cabinets.append(cab)
	refresh_interact_prompt()


func unregister_nearby_loot_cabinet(cab: Node) -> void:
	_nearby_loot_cabinets.erase(cab)
	refresh_interact_prompt()


func register_nearby_pickup(item: Node) -> void:
	if item != null and not _nearby_pickups.has(item):
		_nearby_pickups.append(item)
	refresh_interact_prompt()


func unregister_nearby_pickup(item: Node) -> void:
	_nearby_pickups.erase(item)
	refresh_interact_prompt()


func register_nearby_picture(pic: Node) -> void:
	if pic != null and not _nearby_pictures.has(pic):
		_nearby_pictures.append(pic)
	refresh_interact_prompt()


func collect_room_key() -> void:
	has_room_key = true
	refresh_interact_prompt()


func _update_picture_highlights(active_pic: Node) -> void:
	for p in _nearby_pictures:
		if p != null and is_instance_valid(p) and p.has_method("set_highlighted"):
			p.call("set_highlighted", p == active_pic)


func unregister_nearby_picture(pic: Node) -> void:
	if pic != null and is_instance_valid(pic) and pic.has_method("set_highlighted"):
		pic.call("set_highlighted", false)
	_nearby_pictures.erase(pic)
	refresh_interact_prompt()


func refresh_exit_gate_prompt() -> void:
	refresh_interact_prompt()


func refresh_interact_prompt() -> void:
	if _closet_animating or _door_animating:
		_update_picture_highlights(null)
		return
	if is_hidden:
		_update_picture_highlights(null)
		closet_prompt_changed.emit("[E] Dolaptan Çık")
		return
	var gate: Node = _get_nearest_node(_nearby_exit_gates)
	if gate != null and not bool(gate.get("is_opened")):
		_update_picture_highlights(null)
		var seal_broken: bool = bool(gate.get("seal_broken"))
		if seal_broken:
			closet_prompt_changed.emit("[E] Çıkış Kapısını Aç")
		else:
			var req_word: String = "Büyüleri" if GameConfig.current_stage == "library" else "Duaları"
			closet_prompt_changed.emit("Kapı Kilitli · Önce %s Topla" % req_word)
		return
	var pickup: Node = _get_nearest_pickup()
	if pickup != null and pickup.has_method("get_interact_prompt"):
		var pp: String = String(pickup.call("get_interact_prompt"))
		if not pp.is_empty():
			_update_picture_highlights(null)
			closet_prompt_changed.emit(pp)
			return
	var pic: Node = _get_nearest_node(_nearby_pictures)
	if pic != null and pic.has_method("get_interact_prompt"):
		var pic_p: String = String(pic.call("get_interact_prompt"))
		if not pic_p.is_empty():
			_update_picture_highlights(pic)
			closet_prompt_changed.emit(pic_p)
			return
	_update_picture_highlights(null)
	var chest: Node = _get_nearest_interactable_in(_nearby_chests)
	if chest != null and chest.has_method("get_interact_prompt"):
		var cp: String = String(chest.call("get_interact_prompt"))
		if not cp.is_empty():
			closet_prompt_changed.emit(cp)
			return
	var drawer: Node = _get_nearest_interactable_in(_nearby_drawers)
	if drawer != null and drawer.has_method("get_interact_prompt"):
		var dp: String = String(drawer.call("get_interact_prompt"))
		if not dp.is_empty():
			closet_prompt_changed.emit(dp)
			return
	var cab: Node = _get_nearest_interactable_in(_nearby_loot_cabinets)
	if cab != null and cab.has_method("get_interact_prompt"):
		var lcp: String = String(cab.call("get_interact_prompt"))
		if not lcp.is_empty():
			closet_prompt_changed.emit(lcp)
			return
	var door: Node = _get_nearest_node(_nearby_doors)
	if door != null and door.has_method("get_interact_prompt"):
		var door_p: String = String(door.call("get_interact_prompt"))
		if not door_p.is_empty():
			closet_prompt_changed.emit(door_p)
			return
	var closet: Node = _get_nearest_node(_nearby_closets)
	if closet != null:
		closet_prompt_changed.emit("[E] Dolaba Gir")
		return
	closet_prompt_changed.emit("")


func start_door_interaction(_door_node: Node3D, _opening: bool, total_dur: float, door_center_world_pos: Vector3) -> void:
	if _door_animating or _closet_animating or controls_locked:
		return
	_door_animating = true
	_stop_wood_loop()
	velocity = Vector3.ZERO
	is_moving = false
	is_sprinting = false
	closet_prompt_changed.emit("")

	var to_c: Vector3 = door_center_world_pos - head.global_position
	var flat_c := Vector3(to_c.x, 0.0, to_c.z)
	var target_yaw: float = rotation.y
	if flat_c.length() > 0.05:
		target_yaw = rotation.y + wrapf(atan2(-flat_c.x, -flat_c.z) - rotation.y, -PI, PI)
	var c_dist: float = Vector2(to_c.x, to_c.z).length()
	var target_pitch: float = clampf(atan2(to_c.y, maxf(c_dist, 0.45)), deg_to_rad(-22.0), deg_to_rad(18.0))

	if _door_tween and _door_tween.is_running():
		_door_tween.kill()

	var look_dur: float = clampf(total_dur * 0.80, 0.14, total_dur)
	var rem_dur: float = maxf(0.04, total_dur - look_dur)

	_door_tween = create_tween()
	_door_tween.set_parallel(true)
	_door_tween.tween_property(self, "rotation:y", target_yaw, look_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_door_tween.tween_property(head, "rotation", Vector3(target_pitch, 0.0, 0.0), look_dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_door_tween.chain().tween_interval(rem_dur)
	_door_tween.tween_callback(func():
		if not is_instance_valid(self):
			return
		_door_animating = false
		refresh_interact_prompt()
	)


func _toggle_closet() -> void:
	if _closet_animating:
		return
	if is_hidden and _current_closet != null:
		_closet_animating = true
		var exit_pos: Vector3 = _current_closet.call("get_exit_position") as Vector3
		var out_dir: Vector3 = (exit_pos - global_position)
		out_dir.y = 0.0
		var exit_yaw: float = atan2(-out_dir.x, -out_dir.z) if out_dir.length() > 0.05 else rotation.y
		var smooth_yaw: float = rotation.y + wrapf(exit_yaw - rotation.y, -PI, PI)

		if _current_closet.has_method("play_exit_doors"):
			_current_closet.call("play_exit_doors")
		if _player_body_root:
			_player_body_root.visible = true
		is_hidden = false
		exit_grace = 1.05
		closet_prompt_changed.emit("")

		if _closet_tween and _closet_tween.is_running():
			_closet_tween.kill()
		_closet_tween = create_tween()
		_closet_tween.tween_interval(0.28)
		_closet_tween.tween_property(self, "global_position", exit_pos, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_closet_tween.parallel().tween_property(self, "rotation:y", smooth_yaw, 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_closet_tween.parallel().tween_property(head, "rotation", Vector3(deg_to_rad(-8.0), 0.0, 0.0), 0.44).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_closet_tween.tween_interval(0.14)
		_closet_tween.tween_callback(func():
			if not is_instance_valid(self):
				return
			camera_rig.position = Vector3.ZERO
			camera.rotation = Vector3.ZERO
			_bob_offset = Vector3.ZERO
			_bob_roll = 0.0
			velocity = Vector3.ZERO
			if _current_closet != null and is_instance_valid(_current_closet):
				_current_closet.call("set_occupied", false, true)
			_current_closet = null
			body_collision.set_deferred("disabled", false)
			flashlight_on = flash_was_on if battery > 0.0 else false
			_set_flashlights_visible(flashlight_on)
			_closet_animating = false
			refresh_interact_prompt()
		)
	elif not is_hidden:
		var target_closet: Node = _get_nearest_node(_nearby_closets)
		if target_closet == null:
			return
		_closet_animating = true
		_current_closet = target_closet
		var hide_tf := _current_closet.call("get_hide_transform") as Transform3D
		var forward := -hide_tf.basis.z
		var target_yaw: float = atan2(-forward.x, -forward.z)
		var smooth_yaw: float = rotation.y + wrapf(target_yaw - rotation.y, -PI, PI)

		_stop_wood_loop()
		is_moving = false
		is_sprinting = false
		velocity = Vector3.ZERO
		body_collision.set_deferred("disabled", true)
		flash_was_on = flashlight_on
		flashlight_on = false
		_set_flashlights_visible(false)
		closet_prompt_changed.emit("")
		if _current_closet.has_method("play_enter_doors"):
			_current_closet.call("play_enter_doors")

		if _closet_tween and _closet_tween.is_running():
			_closet_tween.kill()
		_closet_tween = create_tween()
		_closet_tween.tween_interval(0.42)
		_closet_tween.tween_property(self, "global_position", hide_tf.origin, 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_closet_tween.parallel().tween_property(self, "rotation:y", smooth_yaw, 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_closet_tween.parallel().tween_property(head, "rotation", Vector3.ZERO, 0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_closet_tween.tween_interval(0.44)
		_closet_tween.tween_callback(func():
			if not is_instance_valid(self):
				return
			camera_rig.position = Vector3.ZERO
			camera.rotation = Vector3.ZERO
			_bob_offset = Vector3.ZERO
			_bob_roll = 0.0
			velocity = Vector3.ZERO
			is_hidden = true
			if _player_body_root:
				_player_body_root.visible = false
			if _current_closet != null and is_instance_valid(_current_closet):
				_current_closet.call("set_occupied", true, true)
			_closet_animating = false
			closet_prompt_changed.emit("[E] Dolaptan Çık")
			entered_closet.emit(hide_tf.origin)
		)


func _toggle_flashlight() -> void:
	if is_hidden or _closet_animating or _door_animating:
		return
	if battery <= 0.0:
		flashlight_on = false
		_set_flashlights_visible(false)
		banner_requested.emit("Gaz lambasının yakıtı tamamen bitti!", 2400)
		return
	flashlight_on = not flashlight_on
	_set_flashlights_visible(flashlight_on)
	if click_audio and click_audio.stream:
		click_audio.play()


func _unhandled_input(event: InputEvent) -> void:
	if controls_locked or _closet_animating or _door_animating or get_tree().paused:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("interact"):
			if is_hidden:
				_toggle_closet()
			else:
				var gate: Node = _get_nearest_node(_nearby_exit_gates)
				var pickup: Node = _get_nearest_pickup()
				var pic: Node = _get_nearest_node(_nearby_pictures)
				var chest: Node = _get_nearest_interactable_in(_nearby_chests)
				var drawer: Node = _get_nearest_interactable_in(_nearby_drawers)
				var cab: Node = _get_nearest_interactable_in(_nearby_loot_cabinets)
				var door: Node = _get_nearest_node(_nearby_doors)
				if gate != null and not bool(gate.get("is_opened")) and gate.has_method("try_open"):
					gate.call("try_open", self)
				elif pickup != null and pickup.has_method("interact"):
					pickup.call("interact", self)
				elif pic != null and pic.has_method("interact"):
					pic.call("interact", self)
				elif chest != null and chest.has_method("interact"):
					chest.call("interact", self)
				elif drawer != null and drawer.has_method("interact"):
					drawer.call("interact", self)
				elif cab != null and cab.has_method("interact"):
					cab.call("interact", self)
				elif door != null and door.has_method("interact"):
					door.call("interact", self)
				else:
					_toggle_closet()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("toggle_flashlight"):
			_toggle_flashlight()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			set_mouse_captured(true)
		else:
			_toggle_flashlight()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var y_sign: float = -1.0 if GameConfig.invert_y else 1.0
		if is_hidden:
			head.rotation.y = clampf(head.rotation.y - event.relative.x * mouse_sensitivity, deg_to_rad(-36.0), deg_to_rad(36.0))
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity * y_sign, deg_to_rad(-28.0), deg_to_rad(28.0))
			head.rotation.z = 0.0
		else:
			rotation.y -= event.relative.x * mouse_sensitivity
			rotation.x = 0.0
			rotation.z = 0.0
			head.rotation.y = 0.0
			head.rotation.z = 0.0
			head.rotation.x = clampf(head.rotation.x - event.relative.y * mouse_sensitivity * y_sign, deg_to_rad(-82.0), deg_to_rad(82.0))


func _physics_process(delta: float) -> void:
	if _wall_bump_cooldown > 0.0:
		_wall_bump_cooldown -= delta
	if _breath_cooldown > 0.0:
		_breath_cooldown = maxf(0.0, _breath_cooldown - delta)
	if exit_grace > 0.0:
		exit_grace = maxf(0.0, exit_grace - delta)

	if controls_locked or _closet_animating or _door_animating:
		velocity = Vector3.ZERO
		is_moving = false
		is_sprinting = false
		_update_camera_effects(delta, 0.0, false)
		return

	if exhausted and stamina >= 35.0:
		exhausted = false

	var input_dir := Vector2.ZERO
	if not is_hidden:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")

	is_moving = not is_hidden and input_dir.length() > 0.1
	is_sprinting = is_moving and not exhausted and stamina > 0.0 and Input.is_action_pressed("sprint")

	if god_mode:
		battery = 100.0
		stamina = 100.0
		exhausted = false
	else:
		if is_sprinting:
			stamina = maxf(0.0, stamina - _stamina_drain_rate * delta)
			if stamina <= 0.0:
				exhausted = true
				if breath_audio and breath_audio.stream:
					breath_audio.volume_db = 3.2
					breath_audio.pitch_scale = randf_range(0.95, 1.03)
					breath_audio.play()
					_breath_cooldown = 0.85
		else:
			stamina = minf(100.0, stamina + (10.0 if is_moving else 22.0) * delta)

		if not is_hidden and (exhausted or (stamina < 42.0 and not is_sprinting)) and _breath_cooldown <= 0.0:
			if breath_audio and breath_audio.stream and not breath_audio.playing:
				breath_audio.volume_db = lerpf(-4.5, 3.0, clampf(1.0 - stamina / 45.0, 0.0, 1.0))
				breath_audio.pitch_scale = randf_range(0.94, 1.05)
				breath_audio.play()
				_breath_cooldown = 1.05
		elif stamina >= 74.0 and not exhausted and not is_sprinting and breath_audio and breath_audio.playing:
			breath_audio.stop()

		if flashlight_on and not is_hidden:
			battery = maxf(0.0, battery - _battery_drain_rate * delta)
			if battery <= 0.0:
				flashlight_on = false
				_set_flashlights_visible(false)
				banner_requested.emit("Gaz lambasının yakıtı tükendi!", 2500)

	_flicker_time += delta * 18.0
	if flashlight_on and not is_hidden and not _catch_grab_active:
		var flame_wave: float = sin(_flicker_time * 0.45) * 0.07 + _noise.get_noise_1d(_flicker_time * 0.55) * 0.12
		if battery < 20.0:
			var n := _noise.get_noise_1d(_flicker_time * 3.2)
			var sputter: float = 0.42 if n < -0.22 else (0.95 + flame_wave)
			flashlight.light_energy = 8.5 * sputter
			if flashlight_outer:
				flashlight_outer.light_energy = 2.6 * sputter
			if not god_mode and near_aura:
				near_aura.light_energy = 2.1 * sputter
			if _lantern_flame:
				_lantern_flame.scale = Vector3(0.65, 1.35 * sputter, 0.65)
		else:
			var flicker_mul: float = clampf(1.0 + flame_wave, 0.88, 1.14)
			flashlight.light_energy = 8.5 * flicker_mul
			if flashlight_outer:
				flashlight_outer.light_energy = 2.6 * flicker_mul
			if not god_mode and near_aura:
				near_aura.light_energy = 2.1 * flicker_mul
			if _lantern_flame:
				_lantern_flame.scale = Vector3(0.65, 1.42 * flicker_mul, 0.65)

	stats_changed.emit(battery, stamina, exhausted)

	if is_hidden:
		velocity = Vector3.ZERO
		_update_camera_effects(delta, 0.0, false)
		return

	if not is_on_floor():
		velocity.y -= gravity * delta

	var direction := (transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()
	var target_speed := sprint_speed if is_sprinting else walk_speed

	if direction != Vector3.ZERO:
		velocity.x = lerpf(velocity.x, direction.x * target_speed, clampf(12.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, direction.z * target_speed, clampf(12.0 * delta, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))

	var pre_velocity := velocity
	move_and_slide()

	if _wall_bump_cooldown <= 0.0:
		var pre_horiz := Vector3(pre_velocity.x, 0.0, pre_velocity.z)
		for i in range(get_slide_collision_count()):
			var col := get_slide_collision(i)
			var normal := col.get_normal()
			if absf(normal.y) < 0.45:
				var impact_speed := pre_horiz.dot(-normal)
				if impact_speed > 2.2:
					var strength := clampf(impact_speed * 0.075, 0.40, 0.76)
					trigger_screen_shake(strength, 0.36)
					_play_bump_sound()
					_wall_bump_cooldown = 0.42
					break

	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	_update_camera_effects(delta, horiz_speed, is_sprinting and horiz_speed > walk_speed * 1.1)


func _get_current_surface() -> String:
	if _surface_provider != null and _surface_provider.has_method("get_surface_type_at"):
		return String(_surface_provider.call("get_surface_type_at", global_position))
	return "stone"


func _stop_wood_loop() -> void:
	if _wood_loop_audio and _wood_loop_audio.playing:
		_wood_loop_audio.stop()


func _update_wood_loop_audio(moving_on_ground: bool, sprinting_active: bool) -> void:
	if _wood_loop_audio == null:
		return
	if not moving_on_ground:
		_stop_wood_loop()
		return
	var surf: String = _get_current_surface()
	if surf != "wood":
		_stop_wood_loop()
		return
	var use_run_loop: bool = sprinting_active and _wood_run_is_loop and _wood_run_stream != null
	var use_walk_loop: bool = (not sprinting_active) and _wood_walk_is_loop and _wood_walk_stream != null
	if not use_run_loop and not use_walk_loop:
		_stop_wood_loop()
		return
	var desired: AudioStream = _wood_run_stream if sprinting_active else _wood_walk_stream
	var desired_db: float = 2.5 if sprinting_active else -2.5
	if _wood_loop_audio.stream != desired:
		_wood_loop_audio.stop()
		_wood_loop_audio.stream = desired
		_wood_loop_audio.volume_db = desired_db
		_wood_loop_audio.pitch_scale = 1.0
		_wood_loop_audio.play()
	else:
		_wood_loop_audio.volume_db = desired_db
		if not _wood_loop_audio.playing:
			_wood_loop_audio.pitch_scale = 1.0
			_wood_loop_audio.play()


func _update_camera_effects(delta: float, horiz_speed: float, sprinting_active: bool) -> void:
	var target_fov := 56.0 if _jumpscare_cam_active else (sprint_fov if sprinting_active else base_fov)
	var fov_speed := 16.0 if _jumpscare_cam_active else 7.5
	camera.fov = lerpf(camera.fov, target_fov, clampf(delta * fov_speed, 0.0, 1.0))

	var moving_on_ground: bool = not is_hidden and not controls_locked and not _door_animating and is_on_floor() and horiz_speed > 0.6
	_update_wood_loop_audio(moving_on_ground, sprinting_active)

	var target_bob := Vector3.ZERO
	var target_roll := 0.0
	if moving_on_ground:
		var bob_freq := 10.6 if sprinting_active else 6.4
		var amp_y := 0.12 if sprinting_active else 0.062
		var amp_x := 0.055 if sprinting_active else 0.032
		var amp_roll := 0.024 if sprinting_active else 0.011
		var speed_factor := clampf(horiz_speed / (sprint_speed if sprinting_active else walk_speed), 0.3, 1.1)

		_bob_time += delta * bob_freq
		target_bob.y = sin(_bob_time * 2.0) * amp_y * speed_factor
		target_bob.x = cos(_bob_time) * amp_x * speed_factor
		target_roll = cos(_bob_time) * amp_roll * speed_factor

		var cur_sign := 1.0 if cos(_bob_time) >= 0.0 else -1.0
		if cur_sign != _prev_step_sign:
			_prev_step_sign = cur_sign
			_play_footstep(sprinting_active)

	_bob_offset = _bob_offset.lerp(target_bob, clampf(delta * 12.0, 0.0, 1.0))
	_bob_roll = lerpf(_bob_roll, target_roll, clampf(delta * 10.0, 0.0, 1.0))

	_shake_time += delta * (34.0 if _jumpscare_cam_active else 26.0)
	_shake_trauma = maxf(0.0, _shake_trauma - _shake_decay * delta)

	var continuous_tremor := 0.0
	if moving_on_ground:
		continuous_tremor = 0.040 if sprinting_active else 0.010

	var event_shake := _shake_trauma * _shake_trauma * (0.70 if _jumpscare_cam_active else 0.45)
	var total_shake := continuous_tremor + event_shake

	var nx := _noise.get_noise_1d(_shake_time * 4.1)
	var ny := _noise.get_noise_1d(_shake_time * 4.1 + 137.0)
	var nz := _noise.get_noise_1d(_shake_time * 4.1 + 293.0)

	camera_rig.position = _bob_offset + Vector3(0.0, _catch_grab_lift, 0.0) + Vector3(nx * 0.08, ny * 0.08, 0.0) * total_shake
	camera.rotation = Vector3(nx * 0.10 * total_shake, ny * 0.09 * total_shake, _bob_roll + nz * 0.14 * total_shake)
	if torch_rig:
		torch_rig.position = Vector3(0.25 - _bob_offset.x * 0.30, -0.075 - _bob_offset.y * 0.32, -0.40)
		torch_rig.rotation = Vector3(0.02 - _bob_offset.y * 0.18, 0.08, _bob_roll * 0.60)
	if _lantern_pivot:
		_lantern_pivot.rotation = Vector3(clampf(-_bob_offset.y * 1.15, -0.16, 0.16), 0.0, clampf(_bob_roll * 1.65, -0.18, 0.18))
	if _left_foot_pivot and _right_foot_pivot:
		var stride_a: float = 0.0
		var lift_l: float = 0.0
		var lift_r: float = 0.0
		if moving_on_ground:
			stride_a = sin(_bob_time) * (0.34 if sprinting_active else 0.22)
			lift_l = maxf(0.0, cos(_bob_time)) * (0.065 if sprinting_active else 0.036)
			lift_r = maxf(0.0, -cos(_bob_time)) * (0.065 if sprinting_active else 0.036)
		var l_rot: float = stride_a * 0.48
		var r_rot: float = -stride_a * 0.48
		_left_foot_pivot.rotation.x = lerpf(_left_foot_pivot.rotation.x, l_rot, clampf(delta * 15.0, 0.0, 1.0))
		_right_foot_pivot.rotation.x = lerpf(_right_foot_pivot.rotation.x, r_rot, clampf(delta * 15.0, 0.0, 1.0))
		_left_foot_pivot.position.z = lerpf(_left_foot_pivot.position.z, 0.02 - stride_a * 0.26, clampf(delta * 15.0, 0.0, 1.0))
		_right_foot_pivot.position.z = lerpf(_right_foot_pivot.position.z, 0.02 + stride_a * 0.26, clampf(delta * 15.0, 0.0, 1.0))
		var l_comp_y: float = 0.78 + (1.0 - cos(_left_foot_pivot.rotation.x)) * 0.78 + lift_l
		var r_comp_y: float = 0.78 + (1.0 - cos(_right_foot_pivot.rotation.x)) * 0.78 + lift_r
		_left_foot_pivot.position.y = lerpf(_left_foot_pivot.position.y, l_comp_y, clampf(delta * 18.0, 0.0, 1.0))
		_right_foot_pivot.position.y = lerpf(_right_foot_pivot.position.y, r_comp_y, clampf(delta * 18.0, 0.0, 1.0))
		if _left_shoe_root:
			_left_shoe_root.rotation.x = -_left_foot_pivot.rotation.x * 0.72
		if _right_shoe_root:
			_right_shoe_root.rotation.x = -_right_foot_pivot.rotation.x * 0.72
		if _left_foot_shadow:
			_left_foot_shadow.position = Vector3(-0.102, 0.013, _left_foot_pivot.position.z - 0.095 - sin(_left_foot_pivot.rotation.x) * 0.28)
			var ls_s: float = clampf(1.0 - lift_l * 3.5, 0.72, 1.0)
			_left_foot_shadow.scale = Vector3(ls_s, 1.0, ls_s)
		if _right_foot_shadow:
			_right_foot_shadow.position = Vector3(0.102, 0.013, _right_foot_pivot.position.z - 0.095 - sin(_right_foot_pivot.rotation.x) * 0.28)
			var rs_s: float = clampf(1.0 - lift_r * 3.5, 0.72, 1.0)
			_right_foot_shadow.scale = Vector3(rs_s, 1.0, rs_s)
		if _robe_hem:
			_robe_hem.rotation.z = lerpf(_robe_hem.rotation.z, _bob_roll * 0.55, clampf(delta * 10.0, 0.0, 1.0))
			_robe_hem.rotation.x = lerpf(_robe_hem.rotation.x, absf(stride_a) * 0.08, clampf(delta * 10.0, 0.0, 1.0))


func _play_footstep(sprinting_active: bool) -> void:
	_step_counter += 1
	var surf: String = _get_current_surface()
	var is_wood_loop_active: bool = (surf == "wood") and ((sprinting_active and _wood_run_is_loop) or ((not sprinting_active) and _wood_walk_is_loop))

	if sprinting_active:
		if not is_wood_loop_active and run_step_audio:
			if surf == "carpet" and _carpet_run_stream != null:
				run_step_audio.stream = _carpet_run_stream
				run_step_audio.volume_db = randf_range(-2.5, -0.5)
			elif surf == "wood" and _wood_run_stream != null:
				run_step_audio.stream = _wood_run_stream
				run_step_audio.volume_db = randf_range(0.5, 2.2)
			elif _stone_run_stream != null:
				run_step_audio.stream = _stone_run_stream
				run_step_audio.volume_db = randf_range(0.5, 2.2)
			if run_step_audio.stream:
				var run_alt := 0.96 if (_step_counter % 2 == 0) else 1.04
				run_step_audio.pitch_scale = run_alt * randf_range(0.96, 1.05)
				run_step_audio.play()
		if (_step_counter % 2 == 0) and stamina < 72.0 and _breath_cooldown <= 0.0 and breath_audio and breath_audio.stream and not breath_audio.playing:
			breath_audio.volume_db = lerpf(-9.5, 2.4, clampf(1.0 - stamina / 72.0, 0.0, 1.0))
			breath_audio.pitch_scale = randf_range(0.95, 1.07)
			breath_audio.play()
			_breath_cooldown = 0.85
	else:
		if not is_wood_loop_active and step_audio:
			if surf == "carpet" and _carpet_walk_stream != null:
				step_audio.stream = _carpet_walk_stream
				step_audio.volume_db = randf_range(-10.5, -8.5)
			elif surf == "wood" and _wood_walk_stream != null:
				step_audio.stream = _wood_walk_stream
				step_audio.volume_db = randf_range(-6.5, -4.5)
			elif _stone_walk_stream != null:
				step_audio.stream = _stone_walk_stream
				step_audio.volume_db = randf_range(-7.5, -5.5)
			if step_audio.stream:
				var alt_pitch := 0.95 if (_step_counter % 2 == 0) else 1.04
				step_audio.pitch_scale = alt_pitch * randf_range(0.96, 1.04)
				step_audio.play()


func _play_bump_sound() -> void:
	if bump_audio and bump_audio.stream:
		bump_audio.play()


func _create_human_skin_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 307
	n.frequency = 0.22
	n.fractal_octaves = 4

	var vn := FastNoiseLite.new()
	vn.seed = 503
	vn.frequency = 0.06
	vn.fractal_octaves = 2

	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var p := n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var v := absf(vn.get_noise_2d(float(x), float(y)))
			var vein_hint := clampf((0.12 - v) * 5.0, 0.0, 1.0)
			h[y * sz + x] = p
			var r_c := clampf(0.66 + (p - 0.5) * 0.07 - vein_hint * 0.08, 0.0, 1.0)
			var g_c := clampf(0.50 + (p - 0.5) * 0.06 - vein_hint * 0.02, 0.0, 1.0)
			var b_c := clampf(0.41 + (p - 0.5) * 0.05 + vein_hint * 0.02, 0.0, 1.0)
			alb.set_pixel(x, y, Color(r_c, g_c, b_c))

	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var h_l: float = h[y * sz + xm]
			var h_r: float = h[y * sz + xp]
			var h_u: float = h[ym * sz + x]
			var h_d: float = h[yp * sz + x]
			var nv := Vector3((h_l - h_r) * 1.8, (h_u - h_d) * 1.8, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))

	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _add_hand_part(parent_node: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	parent_node.add_child(mi)
	return mi


func _add_limb_segment(parent_node: Node3D, p_a: Vector3, p_b: Vector3, r_a: float, r_b: float, mat: Material, use_capsule: bool = false) -> MeshInstance3D:
	var dir: Vector3 = p_b - p_a
	var seg_len: float = maxf(dir.length(), 0.004)
	var y_axis: Vector3 = dir / seg_len
	var ref: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.UP)) > 0.94 else Vector3.UP
	var x_axis: Vector3 = ref.cross(y_axis).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()

	var mi := MeshInstance3D.new()
	if use_capsule:
		var cap := CapsuleMesh.new()
		cap.radius = (r_a + r_b) * 0.5
		cap.height = seg_len + (r_a + r_b)
		mi.mesh = cap
	else:
		var cyl := CylinderMesh.new()
		cyl.bottom_radius = r_a
		cyl.top_radius = r_b
		cyl.height = seg_len
		mi.mesh = cyl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(x_axis, y_axis, z_axis), (p_a + p_b) * 0.5)
	parent_node.add_child(mi)
	return mi


func _build_torch_prop() -> void:
	if torch_rig == null:
		return

	# Vintage Brass & Glass Hurricane Gas Lamp (Gaz Lambası) held by its top grip handle
	var mat_brass := StandardMaterial3D.new()
	mat_brass.albedo_color = Color(0.56, 0.40, 0.16)
	mat_brass.metallic = 0.84
	mat_brass.roughness = 0.32

	var mat_dark_brass := StandardMaterial3D.new()
	mat_dark_brass.albedo_color = Color(0.18, 0.13, 0.07)
	mat_dark_brass.metallic = 0.78
	mat_dark_brass.roughness = 0.44

	var mat_glass := StandardMaterial3D.new()
	mat_glass.albedo_color = Color(1.0, 0.90, 0.72, 0.24)
	mat_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_glass.roughness = 0.08
	mat_glass.metallic = 0.08
	mat_glass.metallic_specular = 0.9

	_torch_lens_mat = StandardMaterial3D.new()
	_torch_lens_mat.albedo_color = Color(1.0, 0.78, 0.32)
	_torch_lens_mat.emission_enabled = true
	_torch_lens_mat.emission = Color(1.0, 0.56, 0.14)
	_torch_lens_mat.emission_energy_multiplier = 5.4

	# Top bail handle gripped cleanly by the human hand at (0, 0, 0)
	var grip_bar := MeshInstance3D.new()
	var gb_m := CylinderMesh.new()
	gb_m.top_radius = 0.0085
	gb_m.bottom_radius = 0.0085
	gb_m.height = 0.105
	grip_bar.mesh = gb_m
	grip_bar.material_override = mat_dark_brass
	grip_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grip_bar.rotation_degrees.x = 90.0
	grip_bar.position = Vector3(0.0, 0.0, 0.0)
	torch_rig.add_child(grip_bar)

	_lantern_pivot = Node3D.new()
	_lantern_pivot.position = Vector3(0.0, -0.006, 0.0)
	torch_rig.add_child(_lantern_pivot)

	# Curved side bail struts going from the grip down to the lantern shoulders
	for sz_side in [-1.0, 1.0]:
		_add_limb_segment(_lantern_pivot, Vector3(0.0, 0.004, sz_side * 0.045), Vector3(0.0, -0.095, sz_side * 0.056), 0.0035, 0.0035, mat_dark_brass, false)

	# Lantern top cap & vented chimney hood
	var top_ring := MeshInstance3D.new()
	var tr_m := TorusMesh.new()
	tr_m.inner_radius = 0.011
	tr_m.outer_radius = 0.018
	top_ring.mesh = tr_m
	top_ring.material_override = mat_brass
	top_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_ring.position = Vector3(0.0, -0.020, 0.0)
	top_ring.rotation_degrees.y = 90.0
	_lantern_pivot.add_child(top_ring)

	var chimney_top := MeshInstance3D.new()
	var ct_m := CylinderMesh.new()
	ct_m.top_radius = 0.016
	ct_m.bottom_radius = 0.036
	ct_m.height = 0.036
	chimney_top.mesh = ct_m
	chimney_top.material_override = mat_brass
	chimney_top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chimney_top.position = Vector3(0.0, -0.044, 0.0)
	_lantern_pivot.add_child(chimney_top)

	var hood_brim := MeshInstance3D.new()
	var hb_m := CylinderMesh.new()
	hb_m.top_radius = 0.042
	hb_m.bottom_radius = 0.058
	hb_m.height = 0.018
	hood_brim.mesh = hb_m
	hood_brim.material_override = mat_dark_brass
	hood_brim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hood_brim.position = Vector3(0.0, -0.068, 0.0)
	_lantern_pivot.add_child(hood_brim)

	# Glass globe chimney
	var glass_globe := MeshInstance3D.new()
	var gg_m := SphereMesh.new()
	gg_m.radius = 0.048
	gg_m.height = 0.112
	glass_globe.mesh = gg_m
	glass_globe.material_override = mat_glass
	glass_globe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass_globe.position = Vector3(0.0, -0.125, 0.0)
	_lantern_pivot.add_child(glass_globe)

	# Inner flickering warm gas flame
	_lantern_flame = MeshInstance3D.new()
	var fl_m := SphereMesh.new()
	fl_m.radius = 0.017
	fl_m.height = 0.036
	_lantern_flame.mesh = fl_m
	_lantern_flame.material_override = _torch_lens_mat
	_lantern_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lantern_flame.scale = Vector3(0.65, 1.42, 0.65)
	_lantern_flame.position = Vector3(0.0, -0.132, 0.0)
	_lantern_pivot.add_child(_lantern_flame)

	# Wick burner collar
	var burner := MeshInstance3D.new()
	var br_m := CylinderMesh.new()
	br_m.top_radius = 0.014
	br_m.bottom_radius = 0.022
	br_m.height = 0.018
	burner.mesh = br_m
	burner.material_override = mat_brass
	burner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	burner.position = Vector3(0.0, -0.166, 0.0)
	_lantern_pivot.add_child(burner)

	# 4 protective vertical brass guard wires + middle wire ring
	for gi in range(4):
		var ang: float = float(gi) * PI * 0.5 + PI * 0.25
		var gx: float = cos(ang) * 0.052
		var gz: float = sin(ang) * 0.052
		_add_limb_segment(_lantern_pivot, Vector3(gx, -0.074, gz), Vector3(gx, -0.178, gz), 0.0024, 0.0024, mat_brass, false)

	var wire_ring := MeshInstance3D.new()
	var wr_m := TorusMesh.new()
	wr_m.inner_radius = 0.050
	wr_m.outer_radius = 0.054
	wire_ring.mesh = wr_m
	wire_ring.material_override = mat_brass
	wire_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wire_ring.position = Vector3(0.0, -0.125, 0.0)
	_lantern_pivot.add_child(wire_ring)

	# Brass oil reservoir tank base
	var tank := MeshInstance3D.new()
	var tk_m := CylinderMesh.new()
	tk_m.top_radius = 0.048
	tk_m.bottom_radius = 0.062
	tk_m.height = 0.048
	tank.mesh = tk_m
	tank.material_override = mat_brass
	tank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tank.position = Vector3(0.0, -0.198, 0.0)
	_lantern_pivot.add_child(tank)

	var tank_base := MeshInstance3D.new()
	var tb_m := CylinderMesh.new()
	tb_m.top_radius = 0.064
	tb_m.bottom_radius = 0.066
	tb_m.height = 0.014
	tank_base.mesh = tb_m
	tank_base.material_override = mat_dark_brass
	tank_base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tank_base.position = Vector3(0.0, -0.226, 0.0)
	_lantern_pivot.add_child(tank_base)

	var fuel_cap := MeshInstance3D.new()
	var fc_m := CylinderMesh.new()
	fc_m.top_radius = 0.009
	fc_m.bottom_radius = 0.009
	fc_m.height = 0.012
	fuel_cap.mesh = fc_m
	fuel_cap.material_override = mat_dark_brass
	fuel_cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fuel_cap.position = Vector3(-0.042, -0.175, -0.022)
	_lantern_pivot.add_child(fuel_cap)

	# --- Anatomically Aligned Right Human Hand, Fingers, Wrist & Sleeve Gripping Top Handle ---
	var skin_tex := _create_human_skin_textures()
	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_texture = skin_tex["albedo"] as Texture2D
	mat_skin.normal_enabled = true
	mat_skin.normal_texture = skin_tex["normal"] as Texture2D
	mat_skin.normal_scale = 0.72
	mat_skin.roughness = 0.56
	mat_skin.metallic = 0.02
	mat_skin.uv1_triplanar = true
	mat_skin.uv1_scale = Vector3(6.0, 6.0, 6.0)

	var mat_nail := StandardMaterial3D.new()
	mat_nail.albedo_color = Color(0.78, 0.67, 0.61)
	mat_nail.roughness = 0.34

	var mat_sleeve := StandardMaterial3D.new()
	mat_sleeve.albedo_color = Color(0.86, 0.84, 0.79)
	mat_sleeve.roughness = 0.86
	mat_sleeve.normal_enabled = true
	mat_sleeve.normal_texture = skin_tex["normal"] as Texture2D
	mat_sleeve.normal_scale = 0.75

	var hand_root := Node3D.new()
	torch_rig.add_child(hand_root)

	var p_elbow := Vector3(0.165, -0.080, 0.340)
	var p_cuff := Vector3(0.092, -0.032, 0.210)
	var p_wrist := Vector3(0.045, -0.006, 0.102)
	var p_palm_end := Vector3(0.020, 0.002, 0.016)

	_add_limb_segment(hand_root, p_elbow, p_cuff, 0.056, 0.044, mat_sleeve, false)
	_add_limb_segment(hand_root, p_cuff, p_wrist, 0.035, 0.026, mat_skin, false)
	_add_limb_segment(hand_root, p_wrist, p_palm_end, 0.026, 0.023, mat_skin, true)

	var palm_m := SphereMesh.new()
	palm_m.radius = 0.028
	palm_m.height = 0.076
	_add_hand_part(hand_root, palm_m, mat_skin, Vector3(0.018, -0.002, 0.022), Vector3(-84.0, 14.0, -14.0), Vector3(0.72, 1.04, 0.84))

	var finger_specs := [
		{"z": -0.024, "rad": 0.0080, "drop": 0.002},
		{"z": -0.004, "rad": 0.0084, "drop": 0.000},
		{"z": 0.016,  "rad": 0.0079, "drop": -0.001},
		{"z": 0.035,  "rad": 0.0071, "drop": -0.003},
	]
	for fs in finger_specs:
		var fz: float = float(fs["z"])
		var fr: float = float(fs["rad"])
		var fd: float = float(fs["drop"])

		var k_pos := Vector3(0.018, 0.008 + fd, fz)
		var j1_pos := Vector3(0.001, 0.020 + fd, fz - 0.002)
		var j2_pos := Vector3(-0.016, 0.007 + fd, fz - 0.002)
		var tip_pos := Vector3(-0.011, -0.012 + fd, fz - 0.002)

		_add_limb_segment(hand_root, k_pos, j1_pos, fr * 1.02, fr * 0.94, mat_skin, true)
		_add_limb_segment(hand_root, j1_pos, j2_pos, fr * 0.92, fr * 0.84, mat_skin, true)
		_add_limb_segment(hand_root, j2_pos, tip_pos, fr * 0.82, fr * 0.72, mat_skin, true)

		for jp in [k_pos, j1_pos, j2_pos]:
			var js := SphereMesh.new()
			js.radius = fr * 0.96
			js.height = fr * 1.92
			_add_hand_part(hand_root, js, mat_skin, jp)

		var nail_m := BoxMesh.new()
		nail_m.size = Vector3(0.003, fr * 0.90, fr * 0.90)
		_add_hand_part(hand_root, nail_m, mat_nail, Vector3(tip_pos.x - fr * 0.60, tip_pos.y + 0.002, tip_pos.z), Vector3(0.0, 0.0, -14.0))

	var th_base := Vector3(0.020, -0.004, 0.062)
	var th_knk := Vector3(0.013, 0.014, 0.022)
	var th_tip := Vector3(0.001, 0.017, -0.010)
	_add_limb_segment(hand_root, th_base, th_knk, 0.0108, 0.0095, mat_skin, true)
	_add_limb_segment(hand_root, th_knk, th_tip, 0.0092, 0.0078, mat_skin, true)

	var th_joint := SphereMesh.new()
	th_joint.radius = 0.0096
	th_joint.height = 0.0192
	_add_hand_part(hand_root, th_joint, mat_skin, th_knk)

	var th_nail := BoxMesh.new()
	th_nail.size = Vector3(0.009, 0.003, 0.010)
	_add_hand_part(hand_root, th_nail, mat_nail, Vector3(th_tip.x, th_tip.y + 0.0068, th_tip.z + 0.002), Vector3(-6.0, 20.0, 0.0))


func _create_linen_fabric_textures() -> Dictionary:
	var n := FastNoiseLite.new()
	n.seed = 911
	n.frequency = 0.35
	n.fractal_octaves = 3
	var sz: int = 128
	var h := PackedFloat32Array()
	h.resize(sz * sz)
	var alb := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		for x in range(sz):
			var weave: float = (sin(float(x) * 1.4) * 0.5 + sin(float(y) * 1.4) * 0.5) * 0.035
			var fold: float = n.get_noise_2d(float(x) * 0.35, float(y) * 0.12) * 0.075
			var lum: float = clampf(0.86 + weave + fold, 0.72, 0.96)
			h[y * sz + x] = lum
			alb.set_pixel(x, y, Color(lum, lum * 0.98, lum * 0.93))
	var norm := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	for y in range(sz):
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in range(sz):
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var h_l: float = h[y * sz + xm]
			var h_r: float = h[y * sz + xp]
			var h_u: float = h[ym * sz + x]
			var h_d: float = h[yp * sz + x]
			var nv := Vector3((h_l - h_r) * 2.4, (h_u - h_d) * 2.4, 1.0).normalized()
			norm.set_pixel(x, y, Color(nv.x * 0.5 + 0.5, nv.y * 0.5 + 0.5, nv.z * 0.5 + 0.5))
	alb.generate_mipmaps()
	norm.generate_mipmaps()
	return {"albedo": ImageTexture.create_from_image(alb), "normal": ImageTexture.create_from_image(norm)}


func _create_curved_robe_skirt_mesh(top_y: float, bot_y: float, top_r: float, bot_r: float, open_half_deg: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var start_a: float = deg_to_rad(open_half_deg)
	var end_a: float = TAU - deg_to_rad(open_half_deg)
	var segs: int = 20
	var rings: int = 5
	for ri in range(rings):
		var t0: float = float(ri) / float(rings)
		var t1: float = float(ri + 1) / float(rings)
		var y0: float = lerpf(top_y, bot_y, t0)
		var y1: float = lerpf(top_y, bot_y, t1)
		var r0: float = lerpf(top_r, bot_r, pow(t0, 0.85))
		var r1: float = lerpf(top_r, bot_r, pow(t1, 0.85))
		for si in range(segs):
			var u0: float = float(si) / float(segs)
			var u1: float = float(si + 1) / float(segs)
			var a0: float = lerpf(start_a, end_a, u0)
			var a1: float = lerpf(start_a, end_a, u1)
			var pleat0: float = sin(u0 * PI * 6.0) * 0.012 * t0
			var pleat1: float = sin(u1 * PI * 6.0) * 0.012 * t0
			var pleat0b: float = sin(u0 * PI * 6.0) * 0.014 * t1
			var pleat1b: float = sin(u1 * PI * 6.0) * 0.014 * t1
			# Angle 0 faces -Z (front opening)
			var p00 := Vector3(sin(a0) * (r0 + pleat0), y0, -cos(a0) * (r0 + pleat0) * 0.82)
			var p10 := Vector3(sin(a1) * (r0 + pleat1), y0, -cos(a1) * (r0 + pleat1) * 0.82)
			var p01 := Vector3(sin(a0) * (r1 + pleat0b), y1, -cos(a0) * (r1 + pleat0b) * 0.82)
			var p11 := Vector3(sin(a1) * (r1 + pleat1b), y1, -cos(a1) * (r1 + pleat1b) * 0.82)
			st.set_uv(Vector2(u0, t0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, t0))
			st.add_vertex(p10)
			st.set_uv(Vector2(u1, t1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, t0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, t1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u0, t1))
			st.add_vertex(p01)
	st.generate_normals()
	return st.commit()


func _create_foot_shadow_texture() -> ImageTexture:
	var sz: int = 64
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var half: float = float(sz) * 0.5
	for y in range(sz):
		var dy: float = (float(y) - half) / half
		for x in range(sz):
			var dx: float = (float(x) - half) / half
			var d: float = sqrt(dx * dx + dy * dy)
			var al: float = pow(clampf(1.0 - d, 0.0, 1.0), 1.8) * 0.62
			img.set_pixel(x, y, Color(0.0, 0.0, 0.0, al))
	return ImageTexture.create_from_image(img)


func _build_player_body_mesh() -> void:
	_player_body_root = Node3D.new()
	_player_body_root.name = "FirstPersonBody"
	add_child(_player_body_root)

	var cloth_tex := _create_linen_fabric_textures()

	var mat_cubbe := StandardMaterial3D.new()
	mat_cubbe.albedo_texture = cloth_tex["albedo"] as Texture2D
	mat_cubbe.normal_enabled = true
	mat_cubbe.normal_texture = cloth_tex["normal"] as Texture2D
	mat_cubbe.normal_scale = 0.85
	mat_cubbe.roughness = 0.86
	mat_cubbe.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_cubbe.uv1_triplanar = true
	mat_cubbe.uv1_scale = Vector3(1.6, 1.6, 1.6)

	var mat_inner := StandardMaterial3D.new()
	mat_inner.albedo_texture = cloth_tex["albedo"] as Texture2D
	mat_inner.albedo_color = Color(0.84, 0.82, 0.77)
	mat_inner.roughness = 0.90
	mat_inner.uv1_triplanar = true
	mat_inner.uv1_scale = Vector3(1.8, 1.8, 1.8)

	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.70, 0.56, 0.28)
	mat_trim.roughness = 0.48
	mat_trim.metallic = 0.22

	var mat_sash := StandardMaterial3D.new()
	mat_sash.albedo_color = Color(0.64, 0.52, 0.34)
	mat_sash.roughness = 0.82

	var mat_shoe := StandardMaterial3D.new()
	mat_shoe.albedo_color = Color(0.18, 0.11, 0.065)
	mat_shoe.roughness = 0.48
	mat_shoe.metallic = 0.08

	var mat_sole := StandardMaterial3D.new()
	mat_sole.albedo_color = Color(0.06, 0.04, 0.025)
	mat_sole.roughness = 0.78

	var mat_shadow := StandardMaterial3D.new()
	mat_shadow.albedo_texture = _create_foot_shadow_texture()
	mat_shadow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_shadow.roughness = 1.0
	mat_shadow.no_depth_test = false

	# Smooth inner cream-white tunic torso slightly behind camera eye so looking straight down
	# shows realistic curved torso + open front cübbe draped naturally down past knees
	var tunic := MeshInstance3D.new()
	var tn_m := CylinderMesh.new()
	tn_m.top_radius = 0.145
	tn_m.bottom_radius = 0.175
	tn_m.height = 0.50
	tunic.mesh = tn_m
	tunic.material_override = mat_inner
	tunic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tunic.scale = Vector3(1.16, 1.0, 0.78)
	tunic.position = Vector3(0.0, 0.98, 0.085)
	_player_body_root.add_child(tunic)

	# Curved cloth waist sash / kuşak hugging tunic smoothly
	var sash := MeshInstance3D.new()
	var sa_m := TorusMesh.new()
	sa_m.inner_radius = 0.145
	sa_m.outer_radius = 0.182
	sash.mesh = sa_m
	sash.material_override = mat_sash
	sash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sash.scale = Vector3(1.16, 0.72, 0.80)
	sash.position = Vector3(0.0, 0.83, 0.085)
	_player_body_root.add_child(sash)

	# Upper rounded shoulders framing the open white cübbe
	for s_side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		var sm := CapsuleMesh.new()
		sm.radius = 0.072
		sm.height = 0.25
		shoulder.mesh = sm
		shoulder.material_override = mat_cubbe
		shoulder.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoulder.position = Vector3(float(s_side) * 0.15, 1.20, 0.11)
		shoulder.rotation_degrees = Vector3(68.0, float(s_side) * 12.0, float(s_side) * 16.0)
		_player_body_root.add_child(shoulder)

	# Curved open-front pleated white cübbe mantle wrapping smoothly from shoulders to mid-shin
	_robe_hem = Node3D.new()
	_robe_hem.position = Vector3(0.0, 0.0, 0.085)
	_player_body_root.add_child(_robe_hem)

	var skirt := MeshInstance3D.new()
	skirt.mesh = _create_curved_robe_skirt_mesh(1.22, 0.30, 0.175, 0.285, 44.0)
	skirt.material_override = mat_cubbe
	skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_robe_hem.add_child(skirt)

	# Smooth curved vertical gold-embroidered front edges along the open cübbe slit
	var open_rad: float = deg_to_rad(44.0)
	for sx_sign: float in [-1.0, 1.0]:
		var p_top: Vector3 = Vector3(sin(open_rad) * sx_sign * 0.175, 1.21, -cos(open_rad) * 0.175 * 0.82)
		var p_bot: Vector3 = Vector3(sin(open_rad) * sx_sign * 0.285, 0.31, -cos(open_rad) * 0.285 * 0.82)
		_add_limb_segment(_robe_hem, p_top, p_bot, 0.013, 0.015, mat_trim, false)

	# Grounded hip-to-shoe white şalvar legs + leather yemeni/shoes + floor contact shadows
	for side_idx in range(2):
		var sx: float = -0.102 if side_idx == 0 else 0.102
		var pivot := Node3D.new()
		pivot.position = Vector3(sx, 0.78, 0.02)
		_player_body_root.add_child(pivot)

		# Draped şalvar upper thigh
		var thigh := MeshInstance3D.new()
		var th_m := CylinderMesh.new()
		th_m.top_radius = 0.088
		th_m.bottom_radius = 0.068
		th_m.height = 0.36
		thigh.mesh = th_m
		thigh.material_override = mat_inner
		thigh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		thigh.position = Vector3(0.0, -0.18, 0.0)
		pivot.add_child(thigh)

		var knee := MeshInstance3D.new()
		var kn_m := SphereMesh.new()
		kn_m.radius = 0.066
		kn_m.height = 0.12
		knee.mesh = kn_m
		knee.material_override = mat_inner
		knee.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		knee.position = Vector3(0.0, -0.36, -0.01)
		pivot.add_child(knee)

		# Tapered şalvar lower calf down to ankle cuff
		var shin := MeshInstance3D.new()
		var sh_m := CylinderMesh.new()
		sh_m.top_radius = 0.064
		sh_m.bottom_radius = 0.044
		sh_m.height = 0.36
		shin.mesh = sh_m
		shin.material_override = mat_inner
		shin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shin.position = Vector3(0.0, -0.54, -0.015)
		pivot.add_child(shin)

		var cuff := MeshInstance3D.new()
		var cf_m := CylinderMesh.new()
		cf_m.top_radius = 0.046
		cf_m.bottom_radius = 0.042
		cf_m.height = 0.045
		cuff.mesh = cf_m
		cuff.material_override = mat_sash
		cuff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cuff.position = Vector3(0.0, -0.71, -0.02)
		pivot.add_child(cuff)

		# Sculpted leather shoe anchored strictly so sole bottom sits at world y = 0.000
		var shoe_root := Node3D.new()
		shoe_root.position = Vector3(0.0, -0.745, -0.095)
		shoe_root.rotation_degrees.y = -3.5 if side_idx == 0 else 3.5
		pivot.add_child(shoe_root)

		var shoe_sole := MeshInstance3D.new()
		var sl_m := BoxMesh.new()
		sl_m.size = Vector3(0.094, 0.018, 0.250)
		shoe_sole.mesh = sl_m
		shoe_sole.material_override = mat_sole
		shoe_sole.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoe_sole.position = Vector3(0.0, -0.026, 0.0)
		shoe_root.add_child(shoe_sole)

		var shoe_heel := MeshInstance3D.new()
		var shl_m := BoxMesh.new()
		shl_m.size = Vector3(0.088, 0.064, 0.135)
		shoe_heel.mesh = shl_m
		shoe_heel.material_override = mat_shoe
		shoe_heel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoe_heel.position = Vector3(0.0, 0.012, 0.045)
		shoe_root.add_child(shoe_heel)

		var shoe_vamp := MeshInstance3D.new()
		var sv_m := CapsuleMesh.new()
		sv_m.radius = 0.042
		sv_m.height = 0.185
		shoe_vamp.mesh = sv_m
		shoe_vamp.material_override = mat_shoe
		shoe_vamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shoe_vamp.scale = Vector3(1.06, 0.74, 1.0)
		shoe_vamp.rotation_degrees.x = 90.0
		shoe_vamp.position = Vector3(0.0, 0.005, -0.040)
		shoe_root.add_child(shoe_vamp)

		var shadow_disc := MeshInstance3D.new()
		var sd_m := PlaneMesh.new()
		sd_m.size = Vector2(0.18, 0.34)
		shadow_disc.mesh = sd_m
		shadow_disc.material_override = mat_shadow
		shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadow_disc.position = Vector3(sx, 0.013, -0.075)
		_player_body_root.add_child(shadow_disc)

		if side_idx == 0:
			_left_foot_pivot = pivot
			_left_shoe_root = shoe_root
			_left_foot_shadow = shadow_disc
		else:
			_right_foot_pivot = pivot
			_right_shoe_root = shoe_root
			_right_foot_shadow = shadow_disc


func _build_sounds() -> void:
	var sr := 22050

	# 1. Wall bump thud
	var dur := 0.16
	var num_samples := int(sr * dur)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	for i in range(num_samples):
		var t := float(i) / float(sr)
		var env := exp(-t * 24.0)
		var wave := sin(TAU * (92.0 - t * 180.0) * t) * 0.6 + sin(TAU * 48.0 * t) * 0.4
		data.encode_s16(i * 2, int(clampf(wave * env * 0.55, -1.0, 1.0) * 32767.0))
	var bump_wav := AudioStreamWAV.new()
	bump_wav.format = AudioStreamWAV.FORMAT_16_BITS
	bump_wav.mix_rate = sr
	bump_wav.data = data
	bump_audio.stream = bump_wav

	# 2. Flashlight switch click
	var c_dur := 0.05
	var c_samples := int(sr * c_dur)
	var c_data := PackedByteArray()
	c_data.resize(c_samples * 2)
	for i in range(c_samples):
		var t := float(i) / float(sr)
		var env := exp(-t * 95.0)
		var wave := sin(TAU * 1350.0 * t) * 0.7 + sin(TAU * 2400.0 * t) * 0.3
		c_data.encode_s16(i * 2, int(clampf(wave * env * 0.5, -1.0, 1.0) * 32767.0))
	var click_wav := AudioStreamWAV.new()
	click_wav.format = AudioStreamWAV.FORMAT_16_BITS
	click_wav.mix_rate = sr
	click_wav.data = c_data
	click_audio.stream = click_wav

	# 3. Walk footstep: real recorded indoor/stone footstep with procedural fallback
	var real_walk: AudioStream = GameConfig.load_audio_stream("res://walk_step.ogg")
	if real_walk != null:
		step_audio.stream = real_walk
	else:
		var w_dur := 0.13
		var w_samples := int(sr * w_dur)
		var w_data := PackedByteArray()
		w_data.resize(w_samples * 2)
		var w_rng := RandomNumberGenerator.new()
		w_rng.seed = 8123
		var w_lp1 := 0.0
		var w_lp2 := 0.0
		for i in range(w_samples):
			var t := float(i) / float(sr)
			var raw_noise := w_rng.randf_range(-1.0, 1.0)
			w_lp1 = lerpf(w_lp1, raw_noise, 0.28)
			w_lp2 = lerpf(w_lp2, w_lp1, 0.16)
			var stone_grit := (w_lp1 - w_lp2) * 0.78
			var heel_body := sin(TAU * lerpf(112.0, 46.0, minf(t / 0.034, 1.0)) * t) * exp(-t * 48.0) * 0.56
			var slab_tap := (sin(TAU * 285.0 * t) * 0.22 + stone_grit * 0.65) * exp(-t * 62.0)
			var t_fore := maxf(0.0, t - 0.042)
			var fore_env := exp(-t_fore * 46.0) if t >= 0.042 else 0.0
			var fore_step := (sin(TAU * 84.0 * t_fore) * 0.34 + stone_grit * 0.42) * fore_env
			var val := clampf((heel_body + slab_tap + fore_step * 0.70) * 0.82, -1.0, 1.0)
			w_data.encode_s16(i * 2, int(val * 32767.0))
		var step_wav := AudioStreamWAV.new()
		step_wav.format = AudioStreamWAV.FORMAT_16_BITS
		step_wav.mix_rate = sr
		step_wav.data = w_data
		step_audio.stream = step_wav

	# 4. Sprint / Running Sound: crisp boot sprint steps across stone, wood & carpet
	var sprint_stone_wav: AudioStreamWAV = _make_sprint_step_wav(sr, "stone")
	run_step_audio.stream = sprint_stone_wav

	# 5. Exhausted heavy panting breath (uploaded MP3 with procedural fallback)
	var real_breath := GameConfig.load_audio_stream("res://exhausted_breath.mp3")
	if real_breath != null:
		breath_audio.stream = real_breath
	else:
		breath_audio.stream = _make_exhausted_breath_wav(sr)

	_stone_walk_stream = step_audio.stream
	_stone_run_stream = sprint_stone_wav

	# 6. Library Wooden Plank footsteps
	_wood_loop_audio = AudioStreamPlayer.new()
	_wood_loop_audio.name = "WoodLoopAudioPlayer"
	add_child(_wood_loop_audio)

	var real_ww: AudioStream = GameConfig.load_audio_stream("res://wood_walk.mp3")
	if real_ww != null:
		if real_ww is AudioStreamMP3:
			(real_ww as AudioStreamMP3).loop = true
			_wood_walk_is_loop = true
		_wood_walk_stream = real_ww
	else:
		_wood_walk_stream = _make_wood_step_wav(sr, false)
		_wood_walk_is_loop = false

	_wood_run_stream = _make_sprint_step_wav(sr, "wood")
	_wood_run_is_loop = false

	# 7. Library Ottoman Carpet footsteps
	_carpet_walk_stream = _make_carpet_step_wav(sr, false)
	_carpet_run_stream = _make_sprint_step_wav(sr, "carpet")


func _make_sprint_step_wav(sr: int, surf: String) -> AudioStreamWAV:
	var dur: float = 0.145
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 6103 if surf == "stone" else (6203 if surf == "wood" else 6303)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var raw: float = rng.randf_range(-1.0, 1.0)
		if surf == "wood":
			lp1 = lerpf(lp1, raw, 0.34)
			lp2 = lerpf(lp2, lp1, 0.14)
			var grit: float = lp1 - lp2
			var board_knock: float = sin(TAU * lerpf(155.0, 68.0, minf(t / 0.028, 1.0)) * t) * exp(-t * 42.0) * 0.72
			var heel_snap: float = grit * exp(-t * 46.0) * 0.92
			var t_toe: float = maxf(0.0, t - 0.036)
			var toe_env: float = exp(-t_toe * 50.0) if t >= 0.036 else 0.0
			var toe_knock: float = (sin(TAU * lerpf(132.0, 74.0, minf(t_toe / 0.024, 1.0)) * t_toe) * 0.56 + grit * 0.65) * toe_env
			var val: float = tanh((board_knock + heel_snap + toe_knock * 0.78) * 1.15)
			data.encode_s16(i * 2, int(clampf(val, -1.0, 1.0) * 32767.0))
		elif surf == "carpet":
			lp1 = lerpf(lp1, raw, 0.16)
			lp2 = lerpf(lp2, lp1, 0.08)
			var wool: float = (lp1 - lp2) * exp(-t * 28.0) * 0.78
			var thump: float = sin(TAU * lerpf(78.0, 32.0, minf(t / 0.042, 1.0)) * t) * exp(-t * 34.0) * 0.85
			var val: float = tanh((thump + wool) * 1.08)
			data.encode_s16(i * 2, int(clampf(val, -1.0, 1.0) * 32767.0))
		else:
			lp1 = lerpf(lp1, raw, 0.44)
			lp2 = lerpf(lp2, lp1, 0.22)
			var grit_bp: float = lp1 - lp2
			var boot_heel: float = sin(TAU * lerpf(145.0, 44.0, minf(t / 0.030, 1.0)) * t) * exp(-t * 44.0) * 0.78
			var stone_slap: float = grit_bp * exp(-t * 38.0) * 1.05
			var t_fore: float = maxf(0.0, t - 0.034)
			var fore_env: float = exp(-t_fore * 52.0) if t >= 0.034 else 0.0
			var fore_hit: float = (sin(TAU * 104.0 * t_fore) * 0.44 + grit_bp * 0.85) * fore_env
			var val: float = tanh((boot_heel + stone_slap + fore_hit * 0.78) * 1.12)
			data.encode_s16(i * 2, int(clampf(val, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_exhausted_breath_wav(sr: int) -> AudioStreamWAV:
	var dur: float = 0.82
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7077
	var lp1: float = 0.0
	var lp2: float = 0.0
	for i in range(n):
		var t: float = float(i) / float(sr)
		var raw: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw, 0.22)
		lp2 = lerpf(lp2, lp1, 0.11)
		var air: float = (lp1 - lp2) * 2.4
		# Sharp gasp in (0.00..0.30s) then heavy ragged exhale (0.32..0.82s)
		var env: float = 0.0
		var voice: float = 0.0
		if t < 0.30:
			var u: float = t / 0.30
			env = sin(PI * u) * 0.82
			voice = sin(TAU * lerpf(210.0, 290.0, u) * t) * 0.12
		elif t >= 0.32:
			var t2: float = t - 0.32
			var u2: float = clampf(t2 / 0.50, 0.0, 1.0)
			env = sin(PI * u2) * exp(-t2 * 1.6) * 1.05
			voice = sin(TAU * lerpf(165.0, 120.0, u2) * t2) * 0.16
		var val: float = tanh((air + voice) * env * 1.45)
		data.encode_s16(i * 2, int(clampf(val, -1.0, 1.0) * 32767.0))
	var breath_wav := AudioStreamWAV.new()
	breath_wav.format = AudioStreamWAV.FORMAT_16_BITS
	breath_wav.mix_rate = sr
	breath_wav.data = data
	return breath_wav


func _make_wood_step_wav(sr: int, is_run: bool) -> AudioStreamWAV:
	var dur: float = 0.14 if is_run else 0.165
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2029 if is_run else 1029
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw, 0.26)
		lp2 = lerpf(lp2, lp1, 0.10)
		var wood_knock := (lp1 - lp2) * exp(-t * 48.0) * 0.95
		var sub_thud := sin(TAU * lerpf(118.0, 48.0, minf(t / 0.032, 1.0)) * t) * exp(-t * 44.0) * 0.72
		var t_toe := maxf(0.0, t - 0.048)
		var toe_env := exp(-t_toe * 52.0) if t >= 0.048 else 0.0
		var toe_tap := (lp1 * 0.45 + sin(TAU * lerpf(96.0, 52.0, minf(t_toe / 0.025, 1.0)) * t_toe) * 0.55) * toe_env * 0.58
		var amp := 0.92 if is_run else 0.68
		data.encode_s16(i * 2, int(clampf(tanh((wood_knock + sub_thud + toe_tap) * amp), -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w


func _make_carpet_step_wav(sr: int, is_run: bool) -> AudioStreamWAV:
	var dur: float = 0.13 if is_run else 0.15
	var n: int = int(sr * dur)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3049 if is_run else 4049
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(n):
		var t := float(i) / float(sr)
		var raw := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, raw, 0.12)
		lp2 = lerpf(lp2, lp1, 0.07)
		var wool_brush := (lp1 - lp2) * exp(-t * 28.0) * 0.62
		var deep_thud := sin(TAU * lerpf(64.0, 28.0, minf(t / 0.045, 1.0)) * t) * exp(-t * 36.0) * 0.64
		var amp := 0.82 if is_run else 0.56
		data.encode_s16(i * 2, int(clampf((deep_thud + wool_brush) * amp, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = sr
	w.data = data
	return w
