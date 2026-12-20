extends Node

signal input_mode_changed(mode: String)
signal settings_changed
signal touch_look_delta(delta: Vector2)

const SAVE_PATH := "user://save.cfg"

# Input mode: "keyboard", "gamepad", or "touch"
var active_input_mode: String = "keyboard"

# Live touch control state (driven by scripts/touch_controls.gd)
var touch_move_vector: Vector2 = Vector2.ZERO
var touch_shoot_pressed: bool = false
var touch_aim_toggled: bool = false
var _touch_jump_pending: bool = false

# Persisted user settings
var sensitivity_scale: float = 1.0
var invert_y: bool = false
var graphics_quality: int = 1 # 0 = Performance, 1 = High
var touch_controls_mode: int = 0 # 0 = Auto, 1 = Always On, 2 = Off
var bgm_muted: bool = false
var sfx_muted: bool = false

# Persisted records
var best_score: int = 0
var best_time: float = 0.0 # 0.0 means no victory recorded yet


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if is_mobile_platform():
		graphics_quality = 0
		active_input_mode = "touch"
	load_data()


func is_mobile_platform() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.is_touchscreen_available()


func should_show_touch_controls() -> bool:
	match touch_controls_mode:
		1:
			return true
		2:
			return false
		_:
			return is_mobile_platform() or active_input_mode == "touch"


func set_input_mode(mode: String) -> void:
	if active_input_mode == mode:
		return
	active_input_mode = mode
	input_mode_changed.emit(mode)


func queue_touch_jump() -> void:
	_touch_jump_pending = true


func consume_touch_jump() -> bool:
	if _touch_jump_pending:
		_touch_jump_pending = false
		return true
	return false


func emit_touch_look(delta: Vector2) -> void:
	set_input_mode("touch")
	touch_look_delta.emit(delta)


func reset_touch_inputs() -> void:
	touch_move_vector = Vector2.ZERO
	touch_shoot_pressed = false
	touch_aim_toggled = false
	_touch_jump_pending = false


func rumble(weak: float, strong: float, duration: float) -> void:
	if active_input_mode != "gamepad":
		return
	var pads := Input.get_connected_joypads()
	if pads.is_empty():
		return
	Input.start_joy_vibration(pads[0], weak, strong, duration)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		set_input_mode("touch")
	elif event is InputEventJoypadButton and event.pressed:
		set_input_mode("gamepad")
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		set_input_mode("gamepad")
	elif event is InputEventKey and event.pressed:
		set_input_mode("keyboard")
	elif event is InputEventMouseButton and event.pressed:
		if event.device != -1:
			set_input_mode("keyboard")
	elif event is InputEventMouseMotion:
		if event.device != -1 and event.relative.length_squared() > 4.0:
			set_input_mode("keyboard")


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	sensitivity_scale = clampf(float(cfg.get_value("settings", "sensitivity_scale", sensitivity_scale)), 0.3, 2.5)
	invert_y = bool(cfg.get_value("settings", "invert_y", invert_y))
	graphics_quality = clampi(int(cfg.get_value("settings", "graphics_quality", graphics_quality)), 0, 1)
	touch_controls_mode = clampi(int(cfg.get_value("settings", "touch_controls_mode", touch_controls_mode)), 0, 2)
	bgm_muted = bool(cfg.get_value("settings", "bgm_muted", bgm_muted))
	sfx_muted = bool(cfg.get_value("settings", "sfx_muted", sfx_muted))
	best_score = maxi(int(cfg.get_value("records", "best_score", 0)), 0)
	best_time = maxf(float(cfg.get_value("records", "best_time", 0.0)), 0.0)


func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("settings", "sensitivity_scale", sensitivity_scale)
	cfg.set_value("settings", "invert_y", invert_y)
	cfg.set_value("settings", "graphics_quality", graphics_quality)
	cfg.set_value("settings", "touch_controls_mode", touch_controls_mode)
	cfg.set_value("settings", "bgm_muted", bgm_muted)
	cfg.set_value("settings", "sfx_muted", sfx_muted)
	cfg.set_value("records", "best_score", best_score)
	cfg.set_value("records", "best_time", best_time)
	cfg.save(SAVE_PATH)


func notify_settings_changed() -> void:
	save_data()
	settings_changed.emit()


func record_run(victory: bool, score: int, elapsed: float) -> Dictionary:
	var new_best_score: bool = false
	var new_best_time: bool = false
	if score > best_score:
		best_score = score
		new_best_score = true
	if victory and (best_time <= 0.0 or elapsed < best_time):
		best_time = elapsed
		new_best_time = true
	if new_best_score or new_best_time:
		save_data()
	return {
		"new_best_score": new_best_score,
		"new_best_time": new_best_time,
		"best_score": best_score,
		"best_time": best_time,
	}
