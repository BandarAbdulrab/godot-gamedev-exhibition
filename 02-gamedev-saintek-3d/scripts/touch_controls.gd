extends CanvasLayer

class TouchPadSurface extends Control:
	const JOY_BASE_RADIUS := 105.0
	const JOY_KNOB_RADIUS := 46.0
	const FIRE_RADIUS := 78.0
	const JUMP_RADIUS := 66.0
	const AIM_RADIUS := 58.0

	var _joy_rest_pos: Vector2 = Vector2(210.0, 860.0)
	var _joy_origin: Vector2 = Vector2(210.0, 860.0)
	var _joy_knob: Vector2 = Vector2(210.0, 860.0)
	var _fire_pos: Vector2 = Vector2(1700.0, 830.0)
	var _jump_pos: Vector2 = Vector2(1525.0, 910.0)
	var _aim_pos: Vector2 = Vector2(1545.0, 715.0)

	var _joy_touch_idx: int = -1
	var _look_touch_idx: int = -1
	var _fire_touch_idx: int = -1
	var _jump_touch_idx: int = -1
	var _aim_touch_idx: int = -1
	var _jump_flash: float = 0.0
	var _safe_left: float = 0.0
	var _safe_right: float = 0.0
	var _safe_bottom: float = 0.0
	var _safe_top: float = 0.0

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		resized.connect(_recompute_layout)
		call_deferred("_recompute_layout")

	func _process(delta: float) -> void:
		if _jump_flash > 0.0:
			_jump_flash = maxf(_jump_flash - delta * 4.5, 0.0)
			queue_redraw()

	func _recompute_layout() -> void:
		var vp: Vector2 = get_viewport_rect().size
		if vp.x <= 1.0 or vp.y <= 1.0:
			return
		_compute_safe_margins(vp)

		var pad_x: float = maxf(60.0, _safe_left + 32.0)
		var pad_r: float = maxf(60.0, _safe_right + 32.0)
		var pad_b: float = maxf(54.0, _safe_bottom + 24.0)

		_joy_rest_pos = Vector2(pad_x + 150.0, vp.y - pad_b - 150.0)
		if _joy_touch_idx == -1:
			_joy_origin = _joy_rest_pos
			_joy_knob = _joy_rest_pos

		_fire_pos = Vector2(vp.x - pad_r - 135.0, vp.y - pad_b - 185.0)
		_jump_pos = Vector2(vp.x - pad_r - 300.0, vp.y - pad_b - 105.0)
		_aim_pos = Vector2(vp.x - pad_r - 285.0, vp.y - pad_b - 300.0)
		queue_redraw()

	func _compute_safe_margins(vp: Vector2) -> void:
		_safe_left = 0.0
		_safe_right = 0.0
		_safe_top = 0.0
		_safe_bottom = 0.0
		var win_size: Vector2i = DisplayServer.window_get_size()
		if win_size.x <= 0 or win_size.y <= 0:
			return
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if safe.size.x <= 0 or safe.size.y <= 0:
			return
		var sx: float = vp.x / float(win_size.x)
		var sy: float = vp.y / float(win_size.y)
		_safe_left = maxf(0.0, float(safe.position.x) * sx)
		_safe_top = maxf(0.0, float(safe.position.y) * sy)
		_safe_right = maxf(0.0, float(win_size.x - (safe.position.x + safe.size.x)) * sx)
		_safe_bottom = maxf(0.0, float(win_size.y - (safe.position.y + safe.size.y)) * sy)

	func reset_touches() -> void:
		_joy_touch_idx = -1
		_look_touch_idx = -1
		_fire_touch_idx = -1
		_jump_touch_idx = -1
		_aim_touch_idx = -1
		_joy_origin = _joy_rest_pos
		_joy_knob = _joy_rest_pos
		GameSettings.touch_move_vector = Vector2.ZERO
		GameSettings.touch_shoot_pressed = false
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if get_tree().paused:
			return

		if event is InputEventScreenTouch:
			var st: InputEventScreenTouch = event as InputEventScreenTouch
			if st.pressed:
				_handle_touch_down(st.index, st.position)
			else:
				_handle_touch_up(st.index)
			accept_event()
		elif event is InputEventScreenDrag:
			var sd: InputEventScreenDrag = event as InputEventScreenDrag
			_handle_touch_drag(sd.index, sd.position, sd.relative)
			accept_event()
		elif event is InputEventMouseButton and GameSettings.touch_controls_mode == 1 and not GameSettings.is_mobile_platform():
			# Allows testing the touch overlay on desktop when Touch Controls = Always On
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_handle_touch_down(99, mb.position)
				else:
					_handle_touch_up(99)
				accept_event()
		elif event is InputEventMouseMotion and GameSettings.touch_controls_mode == 1 and not GameSettings.is_mobile_platform():
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if mm.button_mask & MOUSE_BUTTON_MASK_LEFT:
				_handle_touch_drag(99, mm.position, mm.relative)
				accept_event()

	func _handle_touch_down(idx: int, pos: Vector2) -> void:
		GameSettings.set_input_mode("touch")
		var vp: Vector2 = get_viewport_rect().size

		# 1. Action buttons (generous hit radii for ergonomic thumbs)
		if _fire_touch_idx == -1 and pos.distance_to(_fire_pos) <= FIRE_RADIUS * 1.25:
			_fire_touch_idx = idx
			GameSettings.touch_shoot_pressed = true
			queue_redraw()
			return

		if _jump_touch_idx == -1 and pos.distance_to(_jump_pos) <= JUMP_RADIUS * 1.25:
			_jump_touch_idx = idx
			_jump_flash = 1.0
			GameSettings.queue_touch_jump()
			queue_redraw()
			return

		if _aim_touch_idx == -1 and pos.distance_to(_aim_pos) <= AIM_RADIUS * 1.3:
			_aim_touch_idx = idx
			GameSettings.touch_aim_toggled = not GameSettings.touch_aim_toggled
			queue_redraw()
			return

		# 2. Left half (below top HUD bar) -> Floating Virtual Joystick
		if _joy_touch_idx == -1 and pos.x < vp.x * 0.44 and pos.y > vp.y * 0.22:
			_joy_touch_idx = idx
			var min_x: float = maxf(_safe_left + JOY_BASE_RADIUS + 18.0, 125.0)
			var max_x: float = vp.x * 0.36
			var min_y: float = vp.y * 0.42
			var max_y: float = vp.y - maxf(_safe_bottom + JOY_BASE_RADIUS + 18.0, 125.0)
			_joy_origin = Vector2(clampf(pos.x, min_x, max_x), clampf(pos.y, min_y, max_y))
			_update_joystick(pos)
			queue_redraw()
			return

		# 3. Remaining area -> Camera drag-to-look
		if _look_touch_idx == -1 and pos.y > vp.y * 0.14:
			_look_touch_idx = idx

	func _handle_touch_drag(idx: int, pos: Vector2, rel: Vector2) -> void:
		if idx == _joy_touch_idx:
			_update_joystick(pos)
			queue_redraw()
		elif idx == _look_touch_idx:
			GameSettings.emit_touch_look(rel)
		elif idx == _fire_touch_idx:
			# Allow tracking targets while holding Fire with the same thumb
			if rel.length_squared() > 0.25:
				GameSettings.emit_touch_look(rel * 0.85)

	func _handle_touch_up(idx: int) -> void:
		if idx == _joy_touch_idx:
			_joy_touch_idx = -1
			_joy_origin = _joy_rest_pos
			_joy_knob = _joy_rest_pos
			GameSettings.touch_move_vector = Vector2.ZERO
			queue_redraw()
		elif idx == _fire_touch_idx:
			_fire_touch_idx = -1
			GameSettings.touch_shoot_pressed = false
			queue_redraw()
		elif idx == _jump_touch_idx:
			_jump_touch_idx = -1
			queue_redraw()
		elif idx == _aim_touch_idx:
			_aim_touch_idx = -1
			queue_redraw()
		elif idx == _look_touch_idx:
			_look_touch_idx = -1

	func _update_joystick(pos: Vector2) -> void:
		var offset: Vector2 = pos - _joy_origin
		var dist: float = offset.length()
		var max_r: float = JOY_BASE_RADIUS
		if dist > max_r:
			offset = offset.normalized() * max_r
		_joy_knob = _joy_origin + offset
		var norm: Vector2 = offset / max_r
		if norm.length() < 0.12:
			GameSettings.touch_move_vector = Vector2.ZERO
		else:
			GameSettings.touch_move_vector = norm

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font

		# Virtual Joystick base + knob
		var joy_active: bool = _joy_touch_idx != -1
		var base_fill := Color(0.08, 0.13, 0.22, 0.42 if joy_active else 0.26)
		var base_ring := Color(0.45, 0.82, 1.0, 0.72 if joy_active else 0.40)
		draw_circle(_joy_origin, JOY_BASE_RADIUS, base_fill)
		draw_arc(_joy_origin, JOY_BASE_RADIUS, 0.0, TAU, 48, base_ring, 3.5, true)
		var knob_fill := Color(0.55, 0.90, 1.0, 0.85 if joy_active else 0.48)
		draw_circle(_joy_knob, JOY_KNOB_RADIUS, knob_fill)
		draw_arc(_joy_knob, JOY_KNOB_RADIUS, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.75), 2.5, true)

		# FIRE button (hold + drag to track)
		var fire_on: bool = _fire_touch_idx != -1
		_draw_action_button(
			_fire_pos,
			FIRE_RADIUS,
			"FIRE",
			24,
			Color(1.0, 0.40, 0.16, 0.78 if fire_on else 0.36),
			Color(1.0, 0.72, 0.35, 0.95 if fire_on else 0.65),
			font
		)

		# JUMP button
		var jump_on: bool = _jump_touch_idx != -1 or _jump_flash > 0.1
		_draw_action_button(
			_jump_pos,
			JUMP_RADIUS,
			"JUMP",
			22,
			Color(0.24, 0.85, 0.52, 0.72 if jump_on else 0.34),
			Color(0.55, 1.0, 0.72, 0.95 if jump_on else 0.60),
			font
		)

		# AIM (ADS Toggle) button
		var aim_on: bool = GameSettings.touch_aim_toggled
		_draw_action_button(
			_aim_pos,
			AIM_RADIUS,
			"AIM\nON" if aim_on else "AIM",
			18,
			Color(0.16, 0.78, 1.0, 0.76 if aim_on else 0.30),
			Color(0.55, 0.98, 1.0, 0.98 if aim_on else 0.58),
			font
		)

	func _draw_action_button(center: Vector2, radius: float, label_text: String, font_size: int, fill: Color, ring: Color, font: Font) -> void:
		draw_circle(center, radius, fill)
		draw_arc(center, radius, 0.0, TAU, 44, ring, 3.5, true)
		var lines := label_text.split("\n")
		var line_h: float = float(font_size) * 1.15
		var start_y: float = center.y - (float(lines.size() - 1) * line_h * 0.5) + float(font_size) * 0.35
		for i in range(lines.size()):
			var line: String = lines[i]
			var sz: Vector2 = font.get_string_size(line, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size)
			var draw_pos := Vector2(center.x - sz.x * 0.5, start_y + float(i) * line_h)
			draw_string(font, draw_pos + Vector2(1.5, 1.5), line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(0, 0, 0, 0.75))
			draw_string(font, draw_pos, line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1, 1, 1, 0.96))


var _surface: TouchPadSurface = null


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	_surface = TouchPadSurface.new()
	_surface.name = "TouchPadSurface"
	add_child(_surface)

	GameSettings.input_mode_changed.connect(_sync_visibility)
	GameSettings.settings_changed.connect(_sync_visibility)
	_sync_visibility()


func _process(_delta: float) -> void:
	var should_be_visible: bool = GameSettings.should_show_touch_controls() and not get_tree().paused
	var game := get_tree().current_scene
	if game != null and "is_ended" in game and bool(game.get("is_ended")):
		should_be_visible = false
	if visible != should_be_visible:
		visible = should_be_visible
		if not visible and _surface != null:
			_surface.reset_touches()


func _sync_visibility(_unused: Variant = null) -> void:
	var show_now: bool = GameSettings.should_show_touch_controls() and not get_tree().paused
	visible = show_now
	if not visible and _surface != null:
		_surface.reset_touches()
