extends Node

@export var sensitivity: float = 0.0024
@export var gamepad_sensitivity: float = 2.85
@export var touch_sensitivity: float = 0.0042
@export var ads_sensitivity_mult: float = 0.62
@export var min_pitch_deg: float = -55.0
@export var max_pitch_deg: float = 65.0
@export var rotation_smoothing: float = 34.0

@export var hip_distance: float = 4.8
@export var min_distance: float = 3.0
@export var max_distance: float = 7.5
@export var ads_distance: float = 2.5

@export var hip_shoulder_x: float = 0.78
@export var ads_shoulder_x: float = 0.92
@export var hip_fov: float = 75.0
@export var ads_fov: float = 56.0

var player: CharacterBody3D = null
var is_aiming: bool = false
var capture_grace: float = 0.0

var _pivot: Node3D = null
var _spring_arm: SpringArm3D = null
var _cam: Camera3D = null

var _target_yaw: float = 0.0
var _target_pitch: float = 0.22
var _current_yaw: float = 0.0
var _current_pitch: float = 0.22
var _base_arm_y: float = 0.0
var _recoil_pitch: float = 0.0
var _shake_intensity: float = 0.0


func _ready() -> void:
	if player == null:
		return

	_cam = _find_camera(player)
	if _cam == null:
		push_warning("CameraRig: Could not find Camera3D under Player3DTemplate.")
		return

	var parent_node: Node = _cam.get_parent()
	if parent_node is SpringArm3D:
		_spring_arm = parent_node as SpringArm3D
		if _spring_arm.get_parent() is Node3D and _spring_arm.get_parent() != player:
			_pivot = _spring_arm.get_parent() as Node3D
		else:
			_pivot = _spring_arm
	elif parent_node is Node3D and parent_node != player:
		_pivot = parent_node as Node3D
	else:
		_pivot = _cam

	# Prevent player_3d_template.gd from double-rotating or tightly clamping pitch
	if "mouse_sensitivity" in player:
		player.set("mouse_sensitivity", 0.0)
	if "tilt_lower_limit" in player:
		player.set("tilt_lower_limit", deg_to_rad(min_pitch_deg))
	if "tilt_upper_limit" in player:
		player.set("tilt_upper_limit", deg_to_rad(max_pitch_deg))

	_pivot.rotation_order = EULER_ORDER_YXZ
	_target_yaw = _pivot.rotation.y
	_current_yaw = _target_yaw
	_target_pitch = clampf(_pivot.rotation.x, deg_to_rad(min_pitch_deg), deg_to_rad(max_pitch_deg))
	_current_pitch = _target_pitch

	if _spring_arm != null:
		_base_arm_y = _spring_arm.position.y
		_spring_arm.spring_length = hip_distance
		_spring_arm.margin = 0.25

	_cam.fov = hip_fov
	GameSettings.touch_look_delta.connect(_on_touch_look_delta)
	call_deferred("_sync_initial_mouse_mode")


func _sync_initial_mouse_mode() -> void:
	if get_tree().paused:
		return
	if GameSettings.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_capture_mouse()


func capture_mouse_if_desktop() -> void:
	if GameSettings.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		_capture_mouse()


func _capture_mouse() -> void:
	if not get_tree().paused and not GameSettings.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		capture_grace = 0.18


func _find_camera(node: Node) -> Camera3D:
	if node is Camera3D:
		return node as Camera3D
	for child in node.get_children():
		var found: Camera3D = _find_camera(child)
		if found != null:
			return found
	return null


func _is_active_camera() -> bool:
	if _cam == null or not is_instance_valid(_cam):
		return false
	return get_viewport().get_camera_3d() == _cam


func add_recoil(pitch_kick_rad: float, yaw_jitter_rad: float) -> void:
	_recoil_pitch = maxf(_recoil_pitch - pitch_kick_rad, -0.14)
	_target_yaw += yaw_jitter_rad


func add_shake(amount: float) -> void:
	_shake_intensity = minf(_shake_intensity + amount, 0.25)


func _on_touch_look_delta(delta_px: Vector2) -> void:
	if get_tree().paused or not _is_active_camera():
		return
	var eff_sens: float = touch_sensitivity * GameSettings.sensitivity_scale * (ads_sensitivity_mult if is_aiming else 1.0)
	var y_sign: float = -1.0 if GameSettings.invert_y else 1.0
	_target_yaw -= delta_px.x * eff_sens
	_target_pitch = clampf(
		_target_pitch + delta_px.y * eff_sens * y_sign,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused or not _is_active_camera():
		return

	# Sensitivity hotkeys on keyboard
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_BRACKETLEFT or key_ev.keycode == KEY_MINUS:
				GameSettings.sensitivity_scale = clampf(GameSettings.sensitivity_scale - 0.15, 0.3, 2.5)
				GameSettings.notify_settings_changed()
				_notify_sensitivity()
			elif key_ev.keycode == KEY_BRACKETRIGHT or key_ev.keycode == KEY_EQUAL:
				GameSettings.sensitivity_scale = clampf(GameSettings.sensitivity_scale + 0.15, 0.3, 2.5)
				GameSettings.notify_settings_changed()
				_notify_sensitivity()

	# Gamepad shoulder zoom
	if event.is_action_pressed("camera_zoom_in"):
		hip_distance = clampf(hip_distance - 0.65, min_distance, max_distance)
		return
	elif event.is_action_pressed("camera_zoom_out"):
		hip_distance = clampf(hip_distance + 0.65, min_distance, max_distance)
		return

	# Ignore emulated mouse-from-touch events so UI taps & touch camera never conflict
	if GameSettings.should_show_touch_controls():
		return

	# Click to recapture mouse without firing an accidental shot
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.device == -1:
			return
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
				_capture_mouse()
				get_viewport().set_input_as_handled()
				return
			elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
					hip_distance = clampf(hip_distance - 0.45, min_distance, max_distance)
					get_viewport().set_input_as_handled()
				elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					hip_distance = clampf(hip_distance + 0.45, min_distance, max_distance)
					get_viewport().set_input_as_handled()

	# Smooth, resolution-independent mouse look
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if mm.device == -1:
			return
		var delta_vec: Vector2 = mm.screen_relative
		if delta_vec.length_squared() < 0.000001:
			delta_vec = mm.relative

		var eff_sens: float = sensitivity * GameSettings.sensitivity_scale * (ads_sensitivity_mult if is_aiming else 1.0)
		var y_sign: float = -1.0 if GameSettings.invert_y else 1.0
		_target_yaw -= delta_vec.x * eff_sens
		_target_pitch = clampf(
			_target_pitch + delta_vec.y * eff_sens * y_sign,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)
		get_viewport().set_input_as_handled()


func _notify_sensitivity() -> void:
	var game := get_tree().current_scene
	if game and game.has_method("show_hud_toast"):
		game.show_hud_toast("Look Sensitivity: %d%%" % int(round(GameSettings.sensitivity_scale * 100.0)), Color(0.75, 0.92, 1.0))


func _process(delta: float) -> void:
	if capture_grace > 0.0:
		capture_grace = maxf(capture_grace - delta, 0.0)

	if get_tree().paused or _pivot == null or not _is_active_camera():
		is_aiming = false
		return

	# ADS from mouse RMB, gamepad LT, or Android Aim toggle
	var mouse_ads: bool = (
		not GameSettings.should_show_touch_controls()
		and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
		and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	)
	var gamepad_ads: bool = Input.is_action_pressed("aim")
	is_aiming = mouse_ads or gamepad_ads or GameSettings.touch_aim_toggled

	# Gamepad Right-Stick Camera Look (with radial deadzone & exponential curve)
	var stick := Input.get_vector("look_left", "look_right", "look_up", "look_down", 0.14)
	var stick_mag: float = stick.length()
	if stick_mag > 0.001:
		var curved: Vector2 = stick.normalized() * pow(minf(stick_mag, 1.0), 1.65)
		var eff_pad_sens: float = gamepad_sensitivity * GameSettings.sensitivity_scale * (ads_sensitivity_mult if is_aiming else 1.0)
		var y_sign: float = -1.0 if GameSettings.invert_y else 1.0
		_target_yaw -= curved.x * eff_pad_sens * delta
		_target_pitch = clampf(
			_target_pitch + curved.y * eff_pad_sens * delta * y_sign,
			deg_to_rad(min_pitch_deg),
			deg_to_rad(max_pitch_deg)
		)

	# Decay recoil kick & screen shake smoothly
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, 1.0 - exp(-14.0 * delta))
	_shake_intensity = maxf(_shake_intensity - delta * 1.1, 0.0)

	# Ultra-responsive exponential smoothing
	var rot_alpha: float = 1.0 - exp(-rotation_smoothing * delta)
	_current_yaw = lerpf(_current_yaw, _target_yaw, rot_alpha)
	_current_pitch = lerpf(_current_pitch, _target_pitch, rot_alpha)

	_apply_pivot_rotation()

	# Smooth ADS zoom + right-shoulder offset
	var zoom_alpha: float = 1.0 - exp(-12.0 * delta)
	var target_dist: float = ads_distance if is_aiming else hip_distance
	var target_x: float = ads_shoulder_x if is_aiming else hip_shoulder_x
	var target_fov: float = ads_fov if is_aiming else hip_fov

	_cam.fov = lerpf(_cam.fov, target_fov, zoom_alpha)
	if _spring_arm != null:
		_spring_arm.spring_length = lerpf(_spring_arm.spring_length, target_dist, zoom_alpha)
		_spring_arm.position.x = lerpf(_spring_arm.position.x, target_x, zoom_alpha)
		_spring_arm.position.y = lerpf(_spring_arm.position.y, _base_arm_y + (0.18 if is_aiming else 0.12), zoom_alpha)
	else:
		_cam.position.x = lerpf(_cam.position.x, target_x, zoom_alpha)


func _physics_process(_delta: float) -> void:
	if _pivot != null and _is_active_camera():
		_apply_pivot_rotation()


func _apply_pivot_rotation() -> void:
	var shake_x: float = 0.0
	var shake_y: float = 0.0
	if _shake_intensity > 0.001:
		shake_x = randf_range(-_shake_intensity, _shake_intensity) * 0.25
		shake_y = randf_range(-_shake_intensity, _shake_intensity) * 0.25
	var final_pitch: float = clampf(
		_current_pitch + _recoil_pitch + shake_x,
		deg_to_rad(min_pitch_deg),
		deg_to_rad(max_pitch_deg)
	)
	_pivot.rotation = Vector3(final_pitch, _current_yaw + shake_y, 0.0)
