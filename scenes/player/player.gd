class_name PlayerController
extends CharacterBody3D
## First-person controller for BREACHPOINT: SAIZU.
## Gamepad-first (Xbox/PS) with seamless Mouse+Keyboard support, coyote time,
## jump buffering, sprint, crouch, non-inverted camera look, and Aim Assist integration.

@export_group("Movement")
@export_range(2.0, 10.0, 0.1) var walk_speed: float = 5.4
@export_range(4.0, 14.0, 0.1) var sprint_speed: float = 8.2
@export_range(1.5, 6.0, 0.1) var crouch_speed: float = 3.0
@export_range(0.3, 1.0, 0.05) var ads_move_multiplier: float = 0.65
@export_range(4.0, 30.0, 0.5) var ground_accel: float = 14.0
@export_range(4.0, 30.0, 0.5) var ground_decel: float = 16.0
@export_range(1.0, 15.0, 0.5) var air_accel: float = 4.5

@export_group("Jump & Gravity")
@export_range(2.0, 10.0, 0.1) var jump_velocity: float = 5.4
@export_range(0.8, 3.0, 0.05) var gravity_multiplier: float = 1.45
@export_range(0.0, 0.3, 0.01) var coyote_time: float = 0.12
@export_range(0.0, 0.25, 0.01) var jump_buffer_time: float = 0.10

@export_group("Crouch & Head")
@export_range(1.2, 2.0, 0.02) var standing_eye_height: float = 1.62
@export_range(0.7, 1.4, 0.02) var crouch_eye_height: float = 1.05
@export_range(4.0, 20.0, 0.5) var crouch_lerp_speed: float = 10.0
@export_range(0.0, 0.08, 0.005) var head_bob_amplitude: float = 0.032
@export_range(4.0, 16.0, 0.5) var head_bob_frequency: float = 9.5

@export_group("Camera & Look")
@export_range(0.0005, 0.01, 0.0001) var mouse_sensitivity: float = 0.0022
@export_range(0.5, 6.0, 0.1) var look_sensitivity_gamepad: float = 2.6
@export_range(0.2, 1.0, 0.05) var ads_sensitivity_multiplier: float = 0.55
@export_range(0.05, 0.35, 0.01) var right_stick_deadzone: float = 0.16
@export_range(1.0, 3.5, 0.1) var right_stick_response_curve: float = 2.1
@export var invert_y: bool = false
@export_range(-89.0, -45.0, 1.0) var min_pitch_deg: float = -85.0
@export_range(45.0, 89.0, 1.0) var max_pitch_deg: float = 85.0
@export_range(60.0, 100.0, 1.0) var base_fov: float = 75.0
@export_range(0.0, 12.0, 0.5) var sprint_fov_bonus: float = 5.0
@export_range(4.0, 20.0, 0.5) var recoil_recovery_speed: float = 11.0

@export_group("Health & Regeneration")
@export_range(50.0, 300.0, 5.0) var base_max_hp: float = 100.0
@export_range(1.0, 10.0, 0.25) var health_regen_delay: float = 4.0
@export_range(5.0, 60.0, 1.0) var health_regen_rate: float = 22.0
@export_range(0.0, 0.5, 0.02) var damage_invuln_window: float = 0.20

@onready var head: Node3D = $Head
@onready var camera: Camera3D = $Head/Camera3D
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var aim_assist: AimAssist = $AimAssist
@onready var weapon_manager: WeaponManager = $Head/Camera3D/WeaponRig

var is_using_gamepad: bool = false
var is_sprinting: bool = false
var is_crouching: bool = false
var is_ads: bool = false
var last_look_input: Vector2 = Vector2.ZERO
var current_move_ratio: float = 0.0
var max_hp: float = 100.0
var current_hp: float = 100.0
var is_dead: bool = false

var _pitch_rad: float = 0.0
var _recoil_offset_rad: Vector2 = Vector2.ZERO # x = yaw, y = pitch
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _bob_time: float = 0.0
var _sprint_toggled: bool = false
var _standing_capsule_height: float = 1.8
var _base_gravity: float = 9.8
var _mouse_captured: bool = true
var _was_ads_last_frame: bool = false
var _regen_delay_timer: float = 0.0
var _damage_cooldown: float = 0.0
var _death_restart_lockout: float = 0.0
var _is_restarting: bool = false


func _ready() -> void:
	add_to_group("player")
	_base_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	if collision_shape.shape is CapsuleShape3D:
		_standing_capsule_height = (collision_shape.shape as CapsuleShape3D).height

	camera.fov = base_fov
	_set_mouse_captured(true)

	# Initialize player health & subscribe to M4 damage / perk signals
	max_hp = base_max_hp + GameState.get_max_hp_bonus()
	current_hp = max_hp
	is_dead = false
	Events.player_damaged.connect(_on_player_damaged)
	Events.perk_acquired.connect(_on_perk_acquired)
	call_deferred("_emit_initial_health")

	# Detect if a controller is already plugged in at launch (or hot-plugged later)
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if Input.get_connected_joypads().size() > 0:
		_set_input_device(true)


func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)
	if Events != null:
		if Events.player_damaged.is_connected(_on_player_damaged):
			Events.player_damaged.disconnect(_on_player_damaged)
		if Events.perk_acquired.is_connected(_on_perk_acquired):
			Events.perk_acquired.disconnect(_on_perk_acquired)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton or event is InputEventMouseMotion:
		if event is InputEventMouseMotion:
			var motion: InputEventMouseMotion = event as InputEventMouseMotion
			if motion.relative.length_squared() > 0.5:
				_set_input_device(false)
		else:
			_set_input_device(false)
	elif event is InputEventJoypadButton:
		_set_input_device(true)
	elif event is InputEventJoypadMotion:
		var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(joy_motion.axis_value) > 0.18:
			_set_input_device(true)

	# Toggle mouse capture with Escape / Pause for easy Inspector calibration
	if event.is_action_pressed("pause"):
		_set_mouse_captured(not _mouse_captured)
		get_viewport().set_input_as_handled()
		return

	# Re-capture mouse on left click if released
	if not _mouse_captured and event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_set_mouse_captured(true)
			get_viewport().set_input_as_handled()
			return

	# Temporary M4 downed restart shortcut (Press A / Start on Gamepad or R / Space on Keyboard)
	if is_dead:
		if _death_restart_lockout <= 0.0 and not _is_restarting:
			var wants_restart: bool = false
			if event.is_action_pressed("jump") or event.is_action_pressed("ui_accept"):
				wants_restart = true
			elif event is InputEventKey:
				var key_ev: InputEventKey = event as InputEventKey
				if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_R:
					wants_restart = true
			elif event is InputEventJoypadButton:
				var joy_ev: InputEventJoypadButton = event as InputEventJoypadButton
				if joy_ev.pressed and (joy_ev.button_index == JOY_BUTTON_A or joy_ev.button_index == JOY_BUTTON_START):
					wants_restart = true
			if wants_restart:
				get_viewport().set_input_as_handled()
				_restart_current_run()
		return

	# Non-inverted mouse look
	if _mouse_captured and event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		var ads_mult: float = ads_sensitivity_multiplier if is_ads else 1.0
		var assist_mult: float = aim_assist.current_sensitivity_multiplier if aim_assist != null else 1.0
		var sens: float = mouse_sensitivity * ads_mult * assist_mult

		var yaw_delta: float = -mouse_motion.relative.x * sens
		var y_sign: float = 1.0 if invert_y else -1.0
		var pitch_delta: float = mouse_motion.relative.y * sens * y_sign

		_apply_look_delta(yaw_delta, pitch_delta)
		last_look_input = Vector2(-mouse_motion.relative.x, -mouse_motion.relative.y) * 0.08

	# Toggle sprint on L3 tap for gamepad comfort
	if event.is_action_pressed("sprint") and is_using_gamepad:
		_sprint_toggled = not _sprint_toggled


func _physics_process(delta: float) -> void:
	if is_dead:
		if _death_restart_lockout > 0.0:
			_death_restart_lockout = maxf(0.0, _death_restart_lockout - delta)
		elif not _is_restarting and (Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("reload")):
			_restart_current_run()
			return
		velocity.x = lerpf(velocity.x, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, 0.0, clampf(10.0 * delta, 0.0, 1.0))
		if not is_on_floor():
			velocity.y -= _base_gravity * gravity_multiplier * delta
		move_and_slide()
		return

	_process_health_regen(delta)

	is_ads = Input.is_action_pressed("ads")
	if is_ads and not _was_ads_last_frame:
		if aim_assist != null:
			aim_assist.trigger_ads_snap(camera, is_using_gamepad)
	elif not is_ads and _was_ads_last_frame:
		if aim_assist != null:
			aim_assist.cancel_ads_snap()
	_was_ads_last_frame = is_ads

	_process_gamepad_look_and_assist(delta)
	_process_movement(delta)
	_process_crouch_and_head_bob(delta)
	_process_recoil_and_fov(delta)

	# Decay mouse look delta used by weapon sway
	if not is_using_gamepad:
		last_look_input = last_look_input.lerp(Vector2.ZERO, clampf(14.0 * delta, 0.0, 1.0))


func apply_camera_recoil(pitch_deg: float, yaw_deg: float) -> void:
	var pitch_rad: float = deg_to_rad(pitch_deg)
	var yaw_rad: float = deg_to_rad(yaw_deg)
	# Kick upward (+X pitch in Godot) and slight horizontal jitter
	_recoil_offset_rad.y += pitch_rad
	_recoil_offset_rad.x += yaw_rad
	_apply_look_delta(yaw_rad * 0.45, pitch_rad * 0.55)


func get_horizontal_speed_ratio() -> float:
	return current_move_ratio


func _process_gamepad_look_and_assist(delta: float) -> void:
	var raw_stick: Vector2 = Input.get_vector(
		"look_left", "look_right", "look_up", "look_down", right_stick_deadzone
	)
	var move_stick: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_forward", "move_back", 0.16
	)

	var has_active_input: bool = raw_stick.length() > 0.02 or move_stick.length() > 0.12
	var assist_result: Dictionary = {
		"sensitivity_multiplier": 1.0,
		"yaw_delta": 0.0,
		"pitch_delta": 0.0,
	}
	if aim_assist != null:
		assist_result = aim_assist.compute_assist(delta, camera, is_using_gamepad, has_active_input)

	var yaw_delta: float = float(assist_result.get("yaw_delta", 0.0))
	var pitch_delta: float = float(assist_result.get("pitch_delta", 0.0))

	if raw_stick.length_squared() > 0.0001:
		var mag: float = clampf(raw_stick.length(), 0.0, 1.0)
		var curved_mag: float = pow(mag, right_stick_response_curve)
		var shaped: Vector2 = raw_stick.normalized() * curved_mag

		var ads_mult: float = ads_sensitivity_multiplier if is_ads else 1.0
		var assist_mult: float = float(assist_result.get("sensitivity_multiplier", 1.0))
		var speed: float = look_sensitivity_gamepad * ads_mult * assist_mult

		# Non-inverted: right stick right (+X) turns right (-yaw); right stick up (-Y) looks up (+pitch)
		yaw_delta += -shaped.x * speed * delta
		var y_sign: float = 1.0 if invert_y else -1.0
		pitch_delta += shaped.y * speed * y_sign * delta
		last_look_input = Vector2(-shaped.x, -shaped.y)
	elif is_using_gamepad:
		last_look_input = last_look_input.lerp(Vector2.ZERO, clampf(12.0 * delta, 0.0, 1.0))

	if absf(yaw_delta) > 0.000001 or absf(pitch_delta) > 0.000001:
		_apply_look_delta(yaw_delta, pitch_delta)


func _process_movement(delta: float) -> void:
	# Coyote time & jump buffer
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(0.0, _coyote_timer - delta)
		velocity.y -= _base_gravity * gravity_multiplier * delta

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(0.0, _jump_buffer_timer - delta)

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		is_crouching = false

	var move_input: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.16)
	var wish_dir: Vector3 = (global_basis * Vector3(move_input.x, 0.0, move_input.y))
	wish_dir.y = 0.0
	if wish_dir.length_squared() > 0.0001:
		wish_dir = wish_dir.normalized()

	# Crouch & Sprint states
	is_crouching = Input.is_action_pressed("crouch")
	var forward_moving: bool = move_input.y < -0.25
	if is_using_gamepad:
		if not forward_moving or is_ads or is_crouching:
			_sprint_toggled = false
		is_sprinting = _sprint_toggled and forward_moving and not is_ads and not is_crouching
	else:
		is_sprinting = Input.is_action_pressed("sprint") and forward_moving and not is_ads and not is_crouching

	var speed_mult: float = GameState.get_move_speed_multiplier()
	var target_speed: float = walk_speed
	if is_crouching:
		target_speed = crouch_speed
	elif is_sprinting:
		target_speed = sprint_speed
	target_speed *= speed_mult
	if is_ads:
		target_speed *= ads_move_multiplier

	var target_vel_x: float = wish_dir.x * target_speed
	var target_vel_z: float = wish_dir.z * target_speed

	var accel: float = ground_accel if is_on_floor() else air_accel
	if wish_dir.length_squared() < 0.001 and is_on_floor():
		accel = ground_decel

	velocity.x = lerpf(velocity.x, target_vel_x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_vel_z, clampf(accel * delta, 0.0, 1.0))

	move_and_slide()

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	current_move_ratio = clampf(horiz_speed / maxf(sprint_speed * speed_mult, 0.1), 0.0, 1.0)


func _process_crouch_and_head_bob(delta: float) -> void:
	var target_eye_y: float = crouch_eye_height if is_crouching else standing_eye_height

	# Adjust capsule height smoothly
	if collision_shape.shape is CapsuleShape3D:
		var capsule: CapsuleShape3D = collision_shape.shape as CapsuleShape3D
		var target_h: float = _standing_capsule_height * (0.68 if is_crouching else 1.0)
		capsule.height = lerpf(capsule.height, target_h, clampf(crouch_lerp_speed * delta, 0.0, 1.0))
		collision_shape.position.y = capsule.height * 0.5

	# Subtle head bob when walking on ground
	var bob_offset_y: float = 0.0
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.4:
		var bob_scale: float = 0.3 if is_ads else (1.25 if is_sprinting else 1.0)
		_bob_time += delta * head_bob_frequency * clampf(horiz_speed / walk_speed, 0.5, 1.6)
		bob_offset_y = sin(_bob_time) * head_bob_amplitude * bob_scale
	else:
		_bob_time = 0.0

	head.position.y = lerpf(head.position.y, target_eye_y + bob_offset_y, clampf(crouch_lerp_speed * delta, 0.0, 1.0))


func _process_recoil_and_fov(delta: float) -> void:
	# Smooth recoil spring back toward zero
	_recoil_offset_rad = _recoil_offset_rad.lerp(Vector2.ZERO, clampf(recoil_recovery_speed * delta, 0.0, 1.0))

	# Combine base pitch + visual recoil punch
	var final_pitch: float = clampf(
		_pitch_rad + _recoil_offset_rad.y,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	head.rotation.x = final_pitch
	head.rotation.y = _recoil_offset_rad.x

	# Smooth FOV interpolation (ADS overrides sprint FOV)
	var target_fov: float = base_fov
	if weapon_manager != null and weapon_manager.has_method("get_target_fov"):
		target_fov = float(weapon_manager.call("get_target_fov", base_fov, sprint_fov_bonus, is_sprinting))
	elif is_sprinting:
		target_fov = base_fov + sprint_fov_bonus

	camera.fov = lerpf(camera.fov, target_fov, clampf(11.0 * delta, 0.0, 1.0))


func _apply_look_delta(yaw_rad: float, pitch_rad: float) -> void:
	rotate_y(yaw_rad)
	_pitch_rad = clampf(_pitch_rad + pitch_rad, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))


func _set_mouse_captured(captured: bool) -> void:
	_mouse_captured = captured
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


func _set_input_device(gamepad: bool) -> void:
	if is_using_gamepad != gamepad:
		is_using_gamepad = gamepad
		Events.input_device_changed.emit(gamepad)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected:
		_set_input_device(true)


func _emit_initial_health() -> void:
	if not is_inside_tree():
		return
	Events.player_health_changed.emit(current_hp, max_hp)


func _on_player_damaged(amount: float) -> void:
	if is_dead or amount <= 0.0 or _damage_cooldown > 0.0:
		return

	_damage_cooldown = damage_invuln_window
	current_hp = maxf(0.0, current_hp - amount)
	_regen_delay_timer = health_regen_delay
	Events.player_health_changed.emit(current_hp, max_hp)

	if current_hp <= 0.0:
		_handle_player_death()


func _process_health_regen(delta: float) -> void:
	if _damage_cooldown > 0.0:
		_damage_cooldown = maxf(0.0, _damage_cooldown - delta)

	if current_hp >= max_hp:
		return

	if _regen_delay_timer > 0.0:
		_regen_delay_timer = maxf(0.0, _regen_delay_timer - delta)
		return

	current_hp = minf(max_hp, current_hp + health_regen_rate * delta)
	Events.player_health_changed.emit(current_hp, max_hp)


func _on_perk_acquired(perk_id: StringName, _perk_display_name: String) -> void:
	if is_dead:
		return
	if perk_id == GameState.PERK_ARMOR_PLATING:
		var old_max: float = max_hp
		max_hp = base_max_hp + GameState.get_max_hp_bonus()
		var hp_gain: float = maxf(max_hp - old_max, GameState.armor_plating_bonus_hp)
		current_hp = minf(max_hp, current_hp + hp_gain)
		Events.player_health_changed.emit(current_hp, max_hp)


func _handle_player_death() -> void:
	is_dead = true
	is_ads = false
	is_sprinting = false
	_sprint_toggled = false
	_death_restart_lockout = 0.85
	velocity = Vector3.ZERO

	if aim_assist != null:
		aim_assist.cancel_ads_snap()
	if weapon_manager != null:
		weapon_manager.set_input_locked(true)

	Events.interaction_prompt_changed.emit(false, "", false)
	Events.player_died.emit()


func _restart_current_run() -> void:
	if _is_restarting or not is_inside_tree():
		return
	_is_restarting = true
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	GameState.reset_run()
	tree.call_deferred("reload_current_scene")
