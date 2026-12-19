extends CharacterBody3D

signal chase_state_changed(is_chasing: bool)
signal catch_grab_started(face_world_pos: Vector3)
signal catch_strike_hit
signal caught_player
signal banner_requested(msg: String, duration: float)

enum State { PATROL, INVESTIGATE, CHASE, FLEE }

@export var catch_distance: float = 2.05

@onready var eye_light: OmniLight3D = $EyeLight
@onready var catch_zone: Area3D = $CatchZone
@onready var scare_audio: AudioStreamPlayer = $ScareAudio
@onready var growl_audio: AudioStreamPlayer3D = $GrowlAudio

var base_speed: float = 2.55
var chase_speed: float = 3.65
var investigate_speed: float = 3.15
var boost_max: float = 0.25
var sight_lit: float = 22.0
var sight_dark: float = 12.0
var hear_range: float = 16.0
var hear_walk: float = 0.0
var alert_time: float = 4.0
var hunt_chance: float = 0.0

var scare_freeze: float = 0.0
var flee_timer: float = 0.0
var removed: bool = false

var _state: State = State.PATROL
var _village: Node
var _player: CharacterBody3D

var _patrol_target: Vector3 = Vector3.ZERO
var _investigate_pos: Vector3 = Vector3.ZERO
var _last_known_pos: Vector3 = Vector3.ZERO
var _next_waypoint: Vector3 = Vector3.ZERO

var _repath_timer: float = 0.0
var _alert_timer: float = 0.0
var _investigate_timer: float = 0.0
var _boost: float = 0.0
var _roar_cd: float = 0.0
var _growl_timer: float = 1.5
var _stuck_timer: float = 0.0
var _stuck_strikes: int = 0
var _steer_nudge: Vector3 = Vector3.ZERO
var _steer_nudge_timer: float = 0.0
var _anim_time: float = 0.0
var _is_frozen: bool = false
var _has_caught: bool = false

var _visual_root: Node3D
var _head_pivot: Node3D
var _left_arm: Node3D
var _right_arm: Node3D
var _left_leg: Node3D
var _right_leg: Node3D
var _jumpscare_stream: AudioStream
var _stinger_stream: AudioStreamWAV
var _strike_impact_stream: AudioStreamWAV
var _hear_banner_cd: float = 0.0


func _ready() -> void:
	add_to_group("monster")
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.35
	var d: Dictionary = GameConfig.get_diff()
	base_speed = float(d["base_speed"])
	chase_speed = float(d["chase_speed"])
	investigate_speed = float(d["investigate_speed"])
	boost_max = float(d["boost_max"])
	sight_lit = float(d["sight_lit"])
	sight_dark = float(d["sight_dark"])
	hear_range = float(d["hear_range"])
	hear_walk = float(d["hear_walk"])
	alert_time = float(d["alert_time"])
	hunt_chance = float(d["hunt"])

	_build_monster_geometry()
	_build_sounds()
	_village = get_parent().get_node_or_null("VillageBuilder")
	if _village == null:
		_village = get_parent().get_node_or_null("LibraryBuilder")
	if _village == null:
		_village = get_tree().current_scene.get_node_or_null("VillageBuilder")
	if _village == null:
		_village = get_tree().current_scene.get_node_or_null("LibraryBuilder")
	_player = get_tree().get_first_node_in_group("player") as CharacterBody3D
	catch_zone.body_entered.connect(_on_catch_zone_body_entered)
	_pick_new_patrol_target()


func freeze_monster() -> void:
	_is_frozen = true
	velocity = Vector3.ZERO


func alert_monster(world_pos: Vector3) -> void:
	if removed or flee_timer > 0.0:
		return
	if _state != State.CHASE:
		_state = State.INVESTIGATE
		_investigate_pos = world_pos
		_investigate_timer = 0.0
		_repath_timer = 0.0
		chase_state_changed.emit(false)


func start_flee(far_world_pos: Vector3) -> void:
	flee_timer = 3.0
	_state = State.FLEE
	_investigate_pos = far_world_pos
	_investigate_timer = 0.0
	_alert_timer = 0.0
	_boost = 0.0
	scare_freeze = 0.0
	_repath_timer = 0.0
	chase_state_changed.emit(false)
	eye_light.light_energy = 0.8


func on_player_entered_closet(closet_pos: Vector3) -> void:
	if removed or flee_timer > 0.0:
		return
	if _can_see_player_pos(closet_pos):
		_state = State.CHASE
		_alert_timer = alert_time
		_last_known_pos = closet_pos
		banner_requested.emit("Varlık dolaba girdiğini gördü!", 2500)
	else:
		banner_requested.emit("Dolaptasın. Nefesini tut...", 2000)


func play_jumpscare_scream() -> void:
	_is_frozen = true
	_has_caught = true
	velocity = Vector3.ZERO
	if growl_audio and growl_audio.playing:
		growl_audio.stop()
	if scare_audio and _jumpscare_stream:
		scare_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		scare_audio.stream = _jumpscare_stream
		scare_audio.volume_db = 4.5
		scare_audio.pitch_scale = 1.0
		scare_audio.play()


func play_trap_stinger() -> void:
	if scare_audio and _stinger_stream:
		scare_audio.stream = _stinger_stream
		scare_audio.volume_db = 1.0
		scare_audio.play()


func get_jumpscare_duration() -> float:
	return 1.0


func get_proximity_to_player() -> float:
	if _player == null or removed:
		return 0.0
	var dist := Vector2(global_position.x - _player.global_position.x, global_position.z - _player.global_position.z).length()
	var max_dist := 32.0
	return clampf(1.0 - dist / max_dist, 0.0, 1.0)


func is_chasing() -> bool:
	return _state == State.CHASE


func get_boost() -> float:
	return _boost


func _on_catch_zone_body_entered(body: Node3D) -> void:
	if _has_caught or _is_frozen or removed or scare_freeze > 0.0 or flee_timer > 0.0:
		return
	if body.is_in_group("player"):
		if _can_catch_player():
			_trigger_catch()


func _has_clear_catch_los() -> bool:
	if _player == null:
		return false
	if absf(global_position.y - _player.global_position.y) >= 2.1:
		return false
	var from_p := global_position + Vector3(0.0, 1.45, 0.0)
	var to_p := _player.global_position + Vector3(0.0, 1.25, 0.0)
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
	query.exclude = [get_rid(), _player.get_rid()]
	var hit := space.intersect_ray(query)
	return hit.is_empty()


func _can_catch_player() -> bool:
	if _player == null:
		return false
	if _player.get("is_hidden") or _player.get("controls_locked") or _player.get("god_mode"):
		return false
	if float(_player.get("exit_grace")) > 0.0:
		return false
	if not _has_clear_catch_los():
		return false
	return true


func _trigger_catch() -> void:
	if _has_caught:
		return
	_has_caught = true
	_is_frozen = true
	velocity = Vector3.ZERO
	if growl_audio and growl_audio.playing:
		growl_audio.stop()
	if _player == null or not is_instance_valid(_player):
		play_jumpscare_scream()
		caught_player.emit()
		return

	# Place monster directly in front of player (safe along LOS so no wall clipping)
	var to_monster := global_position - _player.global_position
	to_monster.y = 0.0
	if to_monster.length() < 0.05:
		to_monster = -_player.global_transform.basis.z
		to_monster.y = 0.0
	var stand_dir: Vector3 = to_monster.normalized()
	global_position = Vector3(_player.global_position.x + stand_dir.x * 0.90, _player.global_position.y, _player.global_position.z + stand_dir.z * 0.90)
	var face_player_dir: Vector3 = _player.global_position - global_position
	face_player_dir.y = 0.0
	if face_player_dir.length() > 0.01:
		rotation = Vector3(0.0, atan2(-face_player_dir.x, -face_player_dir.z), 0.0)

	if _visual_root:
		_visual_root.position = Vector3(0.0, -0.14, 0.0)
		_visual_root.rotation = Vector3(deg_to_rad(9.0), 0.0, 0.0)
	if _head_pivot:
		_head_pivot.rotation = Vector3(deg_to_rad(-6.0), 0.0, 0.0)
	eye_light.light_energy = 5.4

	if scare_audio and _stinger_stream:
		scare_audio.process_mode = Node.PROCESS_MODE_ALWAYS
		scare_audio.stream = _stinger_stream
		scare_audio.volume_db = 2.0
		scare_audio.pitch_scale = 0.88
		scare_audio.play()

	var face_pos: Vector3 = _head_pivot.global_position if _head_pivot else (global_position + Vector3(0.0, 1.85, 0.0))
	catch_grab_started.emit(face_pos)

	var grab_tw := create_tween()
	if _left_arm and _right_arm:
		grab_tw.set_parallel(true)
		grab_tw.tween_property(_left_arm, "rotation_degrees", Vector3(-92.0, -14.0, 18.0), 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		grab_tw.tween_property(_right_arm, "rotation_degrees", Vector3(-92.0, 14.0, -18.0), 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		if _head_pivot:
			grab_tw.tween_property(_head_pivot, "rotation", Vector3(deg_to_rad(-4.0), 0.0, deg_to_rad(9.0)), 0.22)
		grab_tw.chain().tween_interval(0.24)
		grab_tw.chain().set_parallel(true)
		grab_tw.tween_property(_left_arm, "rotation_degrees", Vector3(-88.0, -14.0, 16.0), 0.24)
		grab_tw.tween_property(_right_arm, "rotation_degrees", Vector3(-22.0, -42.0, -34.0), 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		if _visual_root:
			grab_tw.tween_property(_visual_root, "rotation:y", deg_to_rad(-16.0), 0.24)
		grab_tw.chain().set_parallel(true)
		grab_tw.tween_property(_right_arm, "rotation_degrees", Vector3(-106.0, 16.0, 14.0), 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		if _visual_root:
			grab_tw.tween_property(_visual_root, "rotation:y", deg_to_rad(10.0), 0.11).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
		grab_tw.chain().tween_callback(func():
			if not is_inside_tree():
				return
			if scare_audio and _strike_impact_stream:
				scare_audio.stream = _strike_impact_stream
				scare_audio.volume_db = 5.0
				scare_audio.pitch_scale = 1.0
				scare_audio.play()
			catch_strike_hit.emit()
		)
		grab_tw.chain().tween_interval(0.28)
	else:
		grab_tw.tween_interval(0.95)
	grab_tw.chain().tween_callback(func():
		if not is_inside_tree():
			return
		play_jumpscare_scream()
		caught_player.emit()
	)


func _physics_process(delta: float) -> void:
	if _is_frozen or _has_caught or removed or _player == null or _village == null:
		return

	if not is_on_floor():
		velocity.y -= 14.0 * delta

	if flee_timer > 0.0:
		flee_timer -= delta
		if flee_timer <= 0.0:
			flee_timer = 0.0
			_state = State.INVESTIGATE
			_investigate_pos = _player.global_position
			_investigate_timer = 0.0
			_repath_timer = 0.0
			banner_requested.emit("Cin geri geliyor...", 2500)

	if scare_freeze > 0.0:
		scare_freeze = maxf(0.0, scare_freeze - delta)
		velocity.x = 0.0
		velocity.z = 0.0
		_update_animation_and_audio(delta)
		return

	# Proactively open any closed doorway near the monster so it never blocks or breaks chase
	_open_nearby_doors()

	# Continuous catch check
	if flee_timer <= 0.0 and _can_catch_player():
		var dist_to_p := Vector2(global_position.x - _player.global_position.x, global_position.z - _player.global_position.z).length()
		if dist_to_p <= catch_distance and absf(global_position.y - _player.global_position.y) < 2.2:
			_trigger_catch()
			return

	var dist_player := global_position.distance_to(_player.global_position)
	var player_hidden := bool(_player.get("is_hidden"))
	var player_sprinting := bool(_player.get("is_sprinting"))
	var player_moving := bool(_player.get("is_moving"))

	var can_see := (flee_timer <= 0.0) and not player_hidden and not bool(_player.get("controls_locked")) and _can_see_player_pos(_player.global_position)
	var can_hear := (flee_timer <= 0.0) and not player_hidden and ((player_sprinting and dist_player <= hear_range) or (player_moving and hear_walk > 0.0 and dist_player <= hear_walk))

	_roar_cd = maxf(0.0, _roar_cd - delta)
	_hear_banner_cd = maxf(0.0, _hear_banner_cd - delta)

	if flee_timer <= 0.0:
		if can_see or (can_hear and (_state == State.CHASE or dist_player <= 7.5)):
			if _state != State.CHASE:
				_boost = maxf(_boost, 0.58 if can_see else 0.35)
				if _roar_cd <= 0.0 and can_see:
					_enter_chase_audio_and_shake()
					_roar_cd = 6.0
				chase_state_changed.emit(true)
			elif can_see:
				_boost = maxf(_boost, 0.50)
			_state = State.CHASE
			_alert_timer = alert_time
			_last_known_pos = _player.global_position
			eye_light.light_energy = 3.4
		elif can_hear:
			if _state == State.PATROL and _hear_banner_cd <= 0.0:
				banner_requested.emit("Koşma sesini duydu! Sese doğru geliyor...", 2400)
				_hear_banner_cd = 7.0
			_state = State.INVESTIGATE
			_investigate_pos = _player.global_position
			_investigate_timer = 0.0
			_repath_timer = 0.0
			eye_light.light_energy = 2.6
		elif _state == State.CHASE:
			var dist_last := Vector2(global_position.x - _last_known_pos.x, global_position.z - _last_known_pos.z).length()
			_alert_timer -= delta * (2.6 if dist_last < 1.0 else 1.0)
			if _alert_timer <= 0.0 or (dist_last < 0.95 and not player_hidden):
				_state = State.PATROL
				chase_state_changed.emit(false)
				eye_light.light_energy = 1.6
				_pick_new_patrol_target()

	if can_see:
		_boost = minf(1.0, _boost + delta * 1.15)
	else:
		_boost = maxf(0.0, _boost - delta * 0.30)

	var move_target := _patrol_target
	var move_speed := base_speed

	if _state == State.FLEE:
		move_target = _investigate_pos
		move_speed = chase_speed * 1.25
	elif _state == State.CHASE:
		move_target = _last_known_pos if player_hidden else (_player.global_position if can_see else _last_known_pos)
		move_speed = chase_speed * (1.0 + boost_max * _boost)
	elif _state == State.INVESTIGATE:
		move_target = _investigate_pos
		move_speed = maxf(investigate_speed, chase_speed * 0.92) if player_sprinting else investigate_speed

	var direct_chase: bool = (_state == State.CHASE and can_see and not player_hidden and _has_same_floor_direct_path(_player.global_position))
	if direct_chase:
		_next_waypoint = _player.global_position
		_steer_nudge_timer = 0.0
		_repath_timer = 0.08
	else:
		_repath_timer -= delta
		var dist_to_wp := Vector2(global_position.x - _next_waypoint.x, global_position.z - _next_waypoint.z).length()
		if _repath_timer <= 0.0 or dist_to_wp < 0.55:
			_repath_timer = 0.18 if _state != State.PATROL else 0.45
			if _village.has_method("get_bfs_next_world"):
				_next_waypoint = _village.call("get_bfs_next_world", global_position, move_target) as Vector3
			else:
				_next_waypoint = move_target

	if _state == State.PATROL:
		var dist_to_patrol := Vector2(global_position.x - _patrol_target.x, global_position.z - _patrol_target.z).length()
		if dist_to_patrol < 1.2:
			_pick_new_patrol_target()
	elif _state == State.INVESTIGATE:
		var dist_to_inv := Vector2(global_position.x - _investigate_pos.x, global_position.z - _investigate_pos.z).length()
		if dist_to_inv < 1.3:
			_investigate_timer += delta
			if _investigate_timer > 3.5:
				_state = State.PATROL
				_investigate_timer = 0.0
				_pick_new_patrol_target()
	elif _state == State.FLEE:
		var dist_to_flee := Vector2(global_position.x - _investigate_pos.x, global_position.z - _investigate_pos.z).length()
		if dist_to_flee < 1.4 and _village.has_method("get_farthest_walkable_world"):
			_investigate_pos = _village.call("get_farthest_walkable_world", _player.global_position) as Vector3

	if _steer_nudge_timer > 0.0 and not can_see:
		_steer_nudge_timer -= delta
		velocity.x = _steer_nudge.x * move_speed
		velocity.z = _steer_nudge.z * move_speed
	else:
		_steer_nudge_timer = 0.0
		var dir := Vector3(_next_waypoint.x - global_position.x, 0.0, _next_waypoint.z - global_position.z)
		if dir.length() > 0.12:
			dir = dir.normalized()
			velocity.x = dir.x * move_speed
			velocity.z = dir.z * move_speed
			var target_yaw := atan2(-dir.x, -dir.z)
			var yaw_rate: float = 14.0 if _state == State.CHASE else 9.0
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(delta * yaw_rate, 0.0, 1.0))
		else:
			velocity.x = 0.0
			velocity.z = 0.0

	var pre_pos := global_position
	move_and_slide()

	if Vector2(global_position.x - pre_pos.x, global_position.z - pre_pos.z).length() < 0.25 * delta:
		_open_nearby_doors()
		_stuck_timer += delta
		if _stuck_timer > 0.28:
			_stuck_strikes += 1
			_stuck_timer = 0.0
			if _stuck_strikes >= 2 and not direct_chase:
				var forward_flat := Vector3(-sin(rotation.y), 0.0, -cos(rotation.y))
				var side_sign: float = 1.0 if (_stuck_strikes % 2 == 0) else -1.0
				var tangent := Vector3(-forward_flat.z * side_sign, 0.0, forward_flat.x * side_sign).normalized()
				if _state == State.CHASE:
					_steer_nudge = (tangent * 0.72 + forward_flat * 0.28).normalized()
					_steer_nudge_timer = 0.28
				else:
					_steer_nudge = tangent
					_steer_nudge_timer = 0.40
				if _state == State.PATROL:
					_pick_new_patrol_target()
				elif _state == State.INVESTIGATE:
					_state = State.PATROL
					_pick_new_patrol_target()
			elif _village.has_method("snap_world_to_cell_center") and not direct_chase:
				_next_waypoint = _village.call("snap_world_to_cell_center", global_position) as Vector3
			elif _village.has_method("world_to_grid") and not direct_chase:
				var g := _village.call("world_to_grid", global_position) as Vector2i
				_next_waypoint = _village.call("grid_to_world", g.x, g.y) as Vector3
	else:
		_stuck_timer = 0.0
		_stuck_strikes = 0

	_update_animation_and_audio(delta)


func _open_nearby_doors() -> void:
	for d in get_tree().get_nodes_in_group("room_doors"):
		if not (d is Node3D):
			continue
		var dn := d as Node3D
		if bool(dn.get("is_open")) or bool(dn.get("is_locked")):
			continue
		if absf(dn.global_position.y - global_position.y) > 1.8:
			continue
		var hd: float = Vector2(dn.global_position.x - global_position.x, dn.global_position.z - global_position.z).length()
		if hd <= 2.75 and dn.has_method("open_by_monster"):
			dn.call("open_by_monster")


func _enter_chase_audio_and_shake() -> void:
	if scare_audio and _stinger_stream:
		scare_audio.stream = _stinger_stream
		scare_audio.volume_db = -3.0
		scare_audio.play()
	if _player and _player.has_method("trigger_screen_shake"):
		_player.call("trigger_screen_shake", 0.62, 0.42)


func _has_same_floor_direct_path(target_world: Vector3) -> bool:
	if _player == null or absf(global_position.y - target_world.y) > 1.15:
		return false
	var flat := Vector3(target_world.x - global_position.x, 0.0, target_world.z - global_position.z)
	var dist_f := flat.length()
	if dist_f < 0.25:
		return true
	if dist_f > 28.0:
		return false
	var side := Vector3(-flat.z, 0.0, flat.x).normalized() * 0.36
	var space := get_world_3d().direct_space_state
	var offsets: Array[Vector3] = [Vector3.ZERO, side, -side]
	var heights: Array[float] = [0.55, 1.25]
	for lat: Vector3 in offsets:
		for h_off: float in heights:
			var from_p: Vector3 = global_position + Vector3(0.0, h_off, 0.0) + lat
			var to_p: Vector3 = target_world + Vector3(0.0, h_off, 0.0) + lat
			var query := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
			query.exclude = [get_rid(), _player.get_rid()]
			if not space.intersect_ray(query).is_empty():
				return false
	return true


func _can_see_player_pos(target_world: Vector3) -> bool:
	if _player == null:
		return false
	var monster_eye := global_position + Vector3(0.0, 1.72, 0.0)
	var player_head := target_world + Vector3(0.0, 1.48, 0.0)
	var dist := monster_eye.distance_to(player_head)
	var max_sight := sight_lit if bool(_player.get("flashlight_on")) else sight_dark
	if dist > max_sight:
		return false

	var space := get_world_3d().direct_space_state
	var q_high := PhysicsRayQueryParameters3D.create(monster_eye, player_head, 1)
	q_high.exclude = [get_rid(), _player.get_rid()]
	if space.intersect_ray(q_high).is_empty():
		return true

	var q_mid := PhysicsRayQueryParameters3D.create(global_position + Vector3(0.0, 1.15, 0.0), target_world + Vector3(0.0, 1.10, 0.0), 1)
	q_mid.exclude = [get_rid(), _player.get_rid()]
	return space.intersect_ray(q_mid).is_empty()


func _pick_new_patrol_target() -> void:
	if _village == null:
		return
	if hunt_chance > 0.0 and _player != null and not bool(_player.get("is_hidden")) and randf() < hunt_chance:
		_patrol_target = _player.global_position
	elif _village.has_method("get_random_walkable_world"):
		_patrol_target = _village.call("get_random_walkable_world", global_position, 3) as Vector3
	if _village.has_method("get_bfs_next_world"):
		_next_waypoint = _village.call("get_bfs_next_world", global_position, _patrol_target) as Vector3


func _update_animation_and_audio(delta: float) -> void:
	var is_chasing := _state == State.CHASE or _state == State.FLEE
	var speed_mult := 10.5 if is_chasing else 4.8
	_anim_time += delta * speed_mult

	if _visual_root:
		_visual_root.position.y = absf(sin(_anim_time)) * (0.095 if is_chasing else 0.04)
		_visual_root.rotation.z = sin(_anim_time * 0.5) * (0.055 if is_chasing else 0.025)
		_visual_root.rotation.x = deg_to_rad(7.0 if is_chasing else 2.0)

	if _head_pivot:
		var tremor: float = sin(_anim_time * 3.4) * (0.032 if is_chasing else 0.012)
		_head_pivot.rotation.z = sin(_anim_time * 0.65) * (0.045 if is_chasing else 0.018) + tremor
		_head_pivot.rotation.x = deg_to_rad(4.5 if is_chasing else 2.0) + cos(_anim_time * 1.1) * 0.035

	if _left_arm and _right_arm:
		if is_chasing:
			_left_arm.rotation_degrees.x = -72.0 + sin(_anim_time) * 24.0
			_right_arm.rotation_degrees.x = -72.0 - sin(_anim_time) * 24.0
		else:
			_left_arm.rotation_degrees.x = -8.0 + sin(_anim_time) * 10.0
			_right_arm.rotation_degrees.x = -8.0 - sin(_anim_time) * 10.0

	if _left_leg and _right_leg:
		var leg_amp: float = 16.0 if is_chasing else 7.0
		_left_leg.rotation_degrees.x = -sin(_anim_time) * leg_amp
		_right_leg.rotation_degrees.x = sin(_anim_time) * leg_amp

	_growl_timer -= delta
	if _growl_timer <= 0.0:
		_growl_timer = 0.70 if is_chasing else 2.0
		if growl_audio and growl_audio.stream and not growl_audio.playing and scare_freeze <= 0.0:
			growl_audio.pitch_scale = 1.18 if is_chasing else 0.85
			growl_audio.play()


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
			# Dark hair shadow framing sides, back & top forehead
			var side_hair: float = smoothstep(0.19, 0.26, absf(dx_c))
			var top_hair: float = 1.0 - smoothstep(0.16, 0.25, v)
			var temple_dip: float = exp(-pow((absf(dx_c) - 0.13) / 0.045, 2.0)) * (1.0 - smoothstep(0.24, 0.38, v))
			var hair_mask: float = maxf(maxf(side_hair, top_hair), temple_dip * 0.85)
			r = lerpf(r, 0.015, hair_mask)
			g = lerpf(g, 0.018, hair_mask)
			b = lerpf(b, 0.018, hair_mask)

			# Deep dark sunken eye sockets + menacing lower lash grime
			for ex_s in [-1.0, 1.0]:
				var ex: float = 0.5 + ex_s * 0.056
				var ey: float = 0.435
				var ed: float = sqrt(pow((u - ex) / 0.040, 2.0) + pow((v - ey) / 0.042, 2.0))
				var sock_sh: float = clampf(1.0 - ed, 0.0, 1.0)
				sock_sh = sock_sh * sock_sh * 0.94
				r = lerpf(r, 0.022, sock_sh)
				g = lerpf(g, 0.026, sock_sh)
				b = lerpf(b, 0.025, sock_sh)

				# Furrowed angry eyebrows angled inward toward nose bridge
				var bx_dist: float = (u - 0.5) * ex_s
				if bx_dist >= 0.012 and bx_dist <= 0.088:
					var brow_y: float = 0.372 - (bx_dist - 0.012) * 0.42
					var brow_w: float = 0.011
					var brow_a: float = clampf(1.0 - absf(v - brow_y) / brow_w, 0.0, 1.0)
					r = lerpf(r, 0.014, brow_a * 0.92)
					g = lerpf(g, 0.016, brow_a * 0.92)
					b = lerpf(b, 0.015, brow_a * 0.92)

				# Hollow gaunt cheekbones shading
				var hx: float = 0.5 + ex_s * 0.072
				var hy: float = 0.61
				var hd: float = sqrt(pow((u - hx) / 0.042, 2.0) + pow((v - hy) / 0.070, 2.0))
				var hol_sh: float = clampf(1.0 - hd, 0.0, 1.0) * 0.42
				r = lerpf(r, 0.14, hol_sh)
				g = lerpf(g, 0.17, hol_sh)
				b = lerpf(b, 0.16, hol_sh)

				# Nostril dark shadows
				var nx: float = 0.5 + ex_s * 0.014
				var nd: float = sqrt(pow((u - nx) / 0.010, 2.0) + pow((v - 0.598) / 0.012, 2.0))
				var nos_sh: float = clampf(1.0 - nd, 0.0, 1.0) * 0.85
				r = lerpf(r, 0.05, nos_sh)
				g = lerpf(g, 0.05, nos_sh)
				b = lerpf(b, 0.05, nos_sh)

			# Sinister wide curved grin with dark lips & pale teeth inside mouth opening
			if absf(dx_c) < 0.076:
				var corner_up: float = pow(absf(dx_c) / 0.074, 2.0) * 0.028
				var mouth_y: float = 0.728 - corner_up
				var mouth_half_h: float = 0.015 * (1.0 - pow(absf(dx_c) / 0.078, 2.0))
				var dist_m: float = absf(v - mouth_y)
				if dist_m < mouth_half_h + 0.014:
					if dist_m < mouth_half_h:
						# Inside dark mouth cavity + pale upper teeth bar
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
						# Dark plum-blood lip outline
						var lip_f: float = 1.0 - clampf((dist_m - mouth_half_h) / 0.014, 0.0, 1.0)
						r = lerpf(r, 0.14, lip_f * 0.88)
						g = lerpf(g, 0.04, lip_f * 0.88)
						b = lerpf(b, 0.045, lip_f * 0.88)

			# Fine grime speckles & subtle blood flecks on forehead/cheeks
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
		# Taper lower half cleanly toward pointed chin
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
				# Brow ridge
				var brow_push: float = exp(-pow((v - 0.34) / 0.065, 2.0)) * exp(-pow(px / 0.060, 2.0)) * 0.011
				pz -= brow_push * f_weight
				# Deep eye sockets
				for ex_s in [-1.0, 1.0]:
					var sock_d: float = pow((px - ex_s * 0.037) / 0.022, 2.0) + pow((v - 0.44) / 0.065, 2.0)
					pz += exp(-sock_d) * 0.020 * f_weight
					# High gaunt cheekbones
					var chk_d: float = pow((px - ex_s * 0.050) / 0.024, 2.0) + pow((v - 0.54) / 0.060, 2.0)
					pz -= exp(-chk_d) * 0.011 * f_weight
					# Hollow sunken cheeks
					var hol_d: float = pow((px - ex_s * 0.042) / 0.024, 2.0) + pow((v - 0.66) / 0.085, 2.0)
					pz += exp(-hol_d) * 0.015 * f_weight
				# Sculpted triangular nose bridge & tip
				if v >= 0.35 and v <= 0.64:
					var nose_t: float = clampf((v - 0.36) / 0.23, 0.0, 1.0)
					var nose_w: float = lerpf(0.011, 0.016, nose_t)
					var nose_prof: float = sin(nose_t * PI * 0.68) * 0.026
					var nose_g: float = exp(-pow(px / nose_w, 2.0)) * (1.0 - smoothstep(0.58, 0.64, v))
					pz -= nose_prof * nose_g * f_weight
				# Muzzle + sinister carved grin crease + pointed chin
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
			# Low scooped neckline in front; sharp V-pointed waist drop at bottom center
			var y_top: float = lerpf(1.66, 1.50, pow(frontness, 1.5))
			var y_bot: float = lerpf(1.24, 1.07, pow(frontness, 2.2))
			var py: float = lerpf(y_top, y_bot, v)
			# Hourglass female torso tapering sharply to narrow waist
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
			# Jagged ragged triangular hem + dramatic open front V-slit revealing bare shins & feet
			var tatter_wave: float = absf(sin(u * TAU * 7.5 + 0.6)) * 0.19 + absf(sin(u * TAU * 13.0)) * 0.09
			var front_slit: float = smoothstep(0.76, 0.98, frontness) * 0.46
			var y_bot: float = clampf(0.03 + tatter_wave + front_slit, 0.02, 0.72)
			var py: float = lerpf(y_top, y_bot, v)
			var flare_rx: float = lerpf(0.132, 0.375, pow(v, 0.85))
			var flare_rz: float = lerpf(0.090, 0.305, pow(v, 0.85))
			var pleat_amp: float = lerpf(0.004, 0.030, v)
			var pleat: float = sin(u * TAU * 18.0) * pleat_amp
			# Open the front slit edges outward slightly to frame the bare legs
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
		# Taper from rounded heel -> narrow arch -> wider forefoot -> rounded toe base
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
	# Connect lengthwise along -Z cleanly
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


func _build_monster_geometry() -> void:
	_visual_root = Node3D.new()
	add_child(_visual_root)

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

		if l_side < 0.0:
			_left_leg = leg_pivot
		else:
			_right_leg = leg_pivot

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

	# Cascading wavy hair ribbons framing temples, cheekbones, shoulders & back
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

	# 5. Sculpted tattered black sleeves + pale bloodied forearms + long clawed 5-fingered hands
	for side in [-1.0, 1.0]:
		var arm_pivot := Node3D.new()
		arm_pivot.position = Vector3(side * 0.215, 1.63, -0.012)
		_visual_root.add_child(arm_pivot)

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

		if side < 0.0:
			_left_arm = arm_pivot
		else:
			_right_arm = arm_pivot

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


func _build_sounds() -> void:
	var sr := 22050

	var dur := 0.55
	var samples := int(sr * dur)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / float(sr)
		var env := minf(t / 0.015, 1.0) * exp(-t * 4.2)
		var wave := sin(TAU * 155.0 * t) * 0.35 + sin(TAU * 233.0 * t) * 0.35 + sin(TAU * 622.0 * t) * 0.30
		data.encode_s16(i * 2, int(clampf(wave * env * 0.65, -1.0, 1.0) * 32767.0))
	_stinger_stream = AudioStreamWAV.new()
	_stinger_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_stinger_stream.mix_rate = sr
	_stinger_stream.data = data
	scare_audio.stream = _stinger_stream

	_jumpscare_stream = GameConfig.load_audio_stream("res://catch_scream.ogg")
	if _jumpscare_stream == null:
		var j_dur := 1.95
		var j_samples := int(sr * j_dur)
		var j_data := PackedByteArray()
		j_data.resize(j_samples * 2)
		var rng := RandomNumberGenerator.new()
		rng.seed = 666
		var j_lp1 := 0.0
		var j_lp2 := 0.0
		var phase_hi := 0.0
		var phase_mid := 0.0
		var phase_sub := 0.0
		for i in range(j_samples):
			var t := float(i) / float(sr)
			var env := minf(t / 0.012, 1.0) * exp(-t * 0.95)
			var raw_n := rng.randf_range(-1.0, 1.0)
			j_lp1 = lerpf(j_lp1, raw_n, 0.45)
			j_lp2 = lerpf(j_lp2, j_lp1, 0.18)
			var rasp := j_lp1 - j_lp2

			var freq_hi := lerpf(1180.0, 610.0, clampf(t / 1.4, 0.0, 1.0)) + sin(TAU * 36.0 * t) * 140.0 + raw_n * 65.0
			var freq_mid := freq_hi * 0.52 + sin(TAU * 23.0 * t) * 45.0
			var freq_sub := lerpf(132.0, 74.0, clampf(t / 1.5, 0.0, 1.0))

			phase_hi += TAU * freq_hi / float(sr)
			phase_mid += TAU * freq_mid / float(sr)
			phase_sub += TAU * freq_sub / float(sr)

			var vocal := sin(phase_hi) * 0.55 + sin(phase_hi * 2.0) * 0.30 + sin(phase_mid) * 0.50 + sin(phase_sub) * 0.45
			var distorted := tanh((vocal + rasp * 0.65) * 2.4)
			var burst := sin(TAU * 185.0 * t) * exp(-t * 14.0) * 0.40
			var final_s := clampf((distorted * 0.85 + burst) * env, -1.0, 1.0)
			j_data.encode_s16(i * 2, int(final_s * 32767.0))
		var fallback_wav := AudioStreamWAV.new()
		fallback_wav.format = AudioStreamWAV.FORMAT_16_BITS
		fallback_wav.mix_rate = sr
		fallback_wav.data = j_data
		_jumpscare_stream = fallback_wav

	var g_dur := 0.65
	var g_samples := int(sr * g_dur)
	var g_data := PackedByteArray()
	g_data.resize(g_samples * 2)
	for i in range(g_samples):
		var t := float(i) / float(sr)
		var env := sin(PI * (t / g_dur))
		var wave := sin(TAU * 58.0 * t) * 0.55 + sin(TAU * 63.0 * t) * 0.45
		g_data.encode_s16(i * 2, int(clampf(wave * env * 0.5, -1.0, 1.0) * 32767.0))
	var growl_wav := AudioStreamWAV.new()
	growl_wav.format = AudioStreamWAV.FORMAT_16_BITS
	growl_wav.mix_rate = sr
	growl_wav.data = g_data
	growl_audio.stream = growl_wav

	var imp_dur := 0.34
	var imp_samples := int(sr * imp_dur)
	var imp_data := PackedByteArray()
	imp_data.resize(imp_samples * 2)
	var imp_rng := RandomNumberGenerator.new()
	imp_rng.seed = 909
	var imp_lp := 0.0
	for i in range(imp_samples):
		var t := float(i) / float(sr)
		imp_lp = lerpf(imp_lp, imp_rng.randf_range(-1.0, 1.0), 0.35)
		var punch := sin(TAU * lerpf(165.0, 42.0, minf(t / 0.11, 1.0)) * t) * exp(-t * 14.0) * 0.92
		var crack := imp_lp * exp(-t * 28.0) * 0.85
		var mix := clampf(tanh((punch + crack) * 1.45), -1.0, 1.0)
		imp_data.encode_s16(i * 2, int(mix * 32767.0))
	_strike_impact_stream = AudioStreamWAV.new()
	_strike_impact_stream.format = AudioStreamWAV.FORMAT_16_BITS
	_strike_impact_stream.mix_rate = sr
	_strike_impact_stream.data = imp_data
