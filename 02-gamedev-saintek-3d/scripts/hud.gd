extends CanvasLayer

var _margin: MarginContainer
var _hp_label: Label
var _coin_label: Label
var _score_label: Label
var _timer_label: Label
var _hint1_label: Label
var _hint2_label: Label
var _toast_label: Label
var _objective_label: Label
var _damage_flash: ColorRect
var _pause_btn: Button
var _mute_btn: Button

var _crosshair_root: Control
var _ch_top: ColorRect
var _ch_bot: ColorRect
var _ch_left: ColorRect
var _ch_right: ColorRect
var _ch_dot: ColorRect
var _ch_lock_tl: ColorRect
var _ch_lock_tr: ColorRect
var _ch_lock_bl: ColorRect
var _ch_lock_br: ColorRect

var _modal_panel: PanelContainer
var _modal_title: Label
var _modal_badge: Label
var _modal_stats: Label
var _restart_btn: Button

var _pause_panel: PanelContainer
var _resume_btn: Button
var _sens_slider: HSlider
var _sens_val_label: Label
var _invert_y_check: CheckButton
var _bgm_check: CheckButton
var _sfx_check: CheckButton
var _quality_btn: Button
var _touch_mode_btn: Button
var _fullscreen_check: CheckButton

var _toast_timer: float = 0.0
var _flash_alpha: float = 0.0
var _hitmarker_timer: float = 0.0
var _hitmarker_color: Color = Color(1.0, 0.85, 0.2, 1.0)
var _syncing_controls: bool = false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	GameSettings.input_mode_changed.connect(_update_input_hints)
	GameSettings.settings_changed.connect(_sync_settings_ui)
	get_viewport().size_changed.connect(_apply_safe_margins)
	_update_input_hints(GameSettings.active_input_mode)
	_sync_settings_ui()
	call_deferred("_apply_safe_margins")


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.5:
			_toast_label.modulate.a = maxf(_toast_timer / 0.5, 0.0)
	if _flash_alpha > 0.0:
		_flash_alpha = maxf(_flash_alpha - delta * 2.5, 0.0)
		_damage_flash.color = Color(0.95, 0.1, 0.1, _flash_alpha)
	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(_hitmarker_timer - delta, 0.0)


func _apply_safe_margins() -> void:
	if _margin == null:
		return
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var win_size: Vector2i = DisplayServer.window_get_size()
	var left_pad: int = 24
	var top_pad: int = 20
	var right_pad: int = 24
	var bottom_pad: int = 20

	if vp.x > 1.0 and vp.y > 1.0 and win_size.x > 0 and win_size.y > 0:
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		if safe.size.x > 0 and safe.size.y > 0:
			var sx: float = vp.x / float(win_size.x)
			var sy: float = vp.y / float(win_size.y)
			left_pad = maxi(24, int(ceil(float(safe.position.x) * sx)) + 16)
			top_pad = maxi(20, int(ceil(float(safe.position.y) * sy)) + 14)
			right_pad = maxi(24, int(ceil(float(win_size.x - (safe.position.x + safe.size.x)) * sx)) + 16)
			bottom_pad = maxi(20, int(ceil(float(win_size.y - (safe.position.y + safe.size.y)) * sy)) + 14)

	_margin.add_theme_constant_override("margin_left", left_pad)
	_margin.add_theme_constant_override("margin_top", top_pad)
	_margin.add_theme_constant_override("margin_right", right_pad)
	_margin.add_theme_constant_override("margin_bottom", bottom_pad)


func _build_ui() -> void:
	_damage_flash = ColorRect.new()
	_damage_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_damage_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_flash.color = Color(0.95, 0.1, 0.1, 0.0)
	add_child(_damage_flash)

	# Dynamic Center Crosshair + Lock-on Brackets
	var ch_center := CenterContainer.new()
	ch_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ch_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ch_center)

	_crosshair_root = Control.new()
	_crosshair_root.custom_minimum_size = Vector2(48, 48)
	_crosshair_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ch_center.add_child(_crosshair_root)

	_ch_top = _make_ch_bar(Vector2(2, 9))
	_ch_bot = _make_ch_bar(Vector2(2, 9))
	_ch_left = _make_ch_bar(Vector2(9, 2))
	_ch_right = _make_ch_bar(Vector2(9, 2))
	_ch_dot = _make_ch_bar(Vector2(3, 3))
	_ch_dot.position = Vector2(22.5, 22.5)

	_ch_lock_tl = _make_ch_bar(Vector2(5, 5))
	_ch_lock_tr = _make_ch_bar(Vector2(5, 5))
	_ch_lock_bl = _make_ch_bar(Vector2(5, 5))
	_ch_lock_br = _make_ch_bar(Vector2(5, 5))
	set_crosshair_state(0.0, false, false)

	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	var top_bar := HBoxContainer.new()
	top_bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_margin.add_child(top_bar)

	var left_panel := _make_card()
	left_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(left_panel)
	var left_box := VBoxContainer.new()
	left_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_panel.add_child(left_box)

	_hp_label = _make_label("HP: 5 / 5", 28, Color(0.45, 1.0, 0.55))
	_coin_label = _make_label("Coins: 0 / 0", 24, Color(1.0, 0.86, 0.3))
	_score_label = _make_label("Score: 0", 22, Color(0.92, 0.96, 1.0))
	left_box.add_child(_hp_label)
	left_box.add_child(_coin_label)
	left_box.add_child(_score_label)

	var center_box := VBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(center_box)

	_objective_label = _make_label("Goal: Cross the 3 Islands & reach the Treasure Chest!", 23, Color(1, 1, 1))
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(_objective_label)

	_toast_label = _make_label("", 25, Color(0.45, 1.0, 0.65))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.modulate.a = 0.0
	center_box.add_child(_toast_label)

	var right_panel := _make_card()
	top_bar.add_child(right_panel)
	var right_box := VBoxContainer.new()
	right_box.add_theme_constant_override("separation", 6)
	right_panel.add_child(right_box)

	var timer_row := HBoxContainer.new()
	timer_row.add_theme_constant_override("separation", 10)
	timer_row.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_child(timer_row)

	_timer_label = _make_label("00:00.0", 28, Color(0.85, 0.95, 1.0))
	_timer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_row.add_child(_timer_label)

	_mute_btn = _make_icon_button("BGM", Vector2(78, 44))
	_mute_btn.pressed.connect(_on_top_mute_pressed)
	timer_row.add_child(_mute_btn)

	_pause_btn = _make_icon_button("PAUSE", Vector2(96, 44))
	_pause_btn.pressed.connect(_on_top_pause_pressed)
	timer_row.add_child(_pause_btn)

	_hint1_label = _make_label("", 16, Color(0.78, 0.86, 0.95))
	_hint2_label = _make_label("", 16, Color(0.70, 0.78, 0.88))
	right_box.add_child(_hint1_label)
	right_box.add_child(_hint2_label)

	# Centered Modal Container (shared wrap for End Screen & Pause/Settings)
	var center_wrap := CenterContainer.new()
	center_wrap.set_anchors_preset(Control.PRESET_FULL_RECT)
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_wrap)

	_build_end_modal(center_wrap)
	_build_pause_modal(center_wrap)


func _build_end_modal(parent: Control) -> void:
	_modal_panel = _make_card()
	_modal_panel.custom_minimum_size = Vector2(520, 320)
	_modal_panel.visible = false
	parent.add_child(_modal_panel)

	var modal_box := VBoxContainer.new()
	modal_box.alignment = BoxContainer.ALIGNMENT_CENTER
	modal_box.add_theme_constant_override("separation", 14)
	_modal_panel.add_child(modal_box)

	_modal_title = _make_label("VICTORY!", 38, Color(1.0, 0.88, 0.3))
	_modal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_box.add_child(_modal_title)

	_modal_badge = _make_label("", 20, Color(0.45, 1.0, 0.65))
	_modal_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modal_badge.visible = false
	modal_box.add_child(_modal_badge)

	_modal_stats = _make_label("", 20, Color(0.95, 0.97, 1.0))
	_modal_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	modal_box.add_child(_modal_stats)

	_restart_btn = _make_menu_button("Play Again")
	_restart_btn.pressed.connect(_on_restart_pressed)
	modal_box.add_child(_restart_btn)


func _build_pause_modal(parent: Control) -> void:
	_pause_panel = _make_card()
	_pause_panel.custom_minimum_size = Vector2(540, 480)
	_pause_panel.visible = false
	parent.add_child(_pause_panel)

	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(box)

	var title := _make_label("PAUSED & SETTINGS", 32, Color(0.65, 0.92, 1.0))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	# Sensitivity row
	var sens_row := HBoxContainer.new()
	sens_row.add_theme_constant_override("separation", 12)
	box.add_child(sens_row)
	var sens_lbl := _make_label("Look Sensitivity", 18, Color(0.92, 0.96, 1.0))
	sens_lbl.custom_minimum_size = Vector2(180, 0)
	sens_row.add_child(sens_lbl)

	_sens_slider = HSlider.new()
	_sens_slider.min_value = 0.3
	_sens_slider.max_value = 2.5
	_sens_slider.step = 0.05
	_sens_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sens_slider.custom_minimum_size = Vector2(200, 32)
	_sens_slider.value_changed.connect(_on_sensitivity_changed)
	sens_row.add_child(_sens_slider)

	_sens_val_label = _make_label("100%", 18, Color(0.6, 0.92, 1.0))
	_sens_val_label.custom_minimum_size = Vector2(64, 0)
	_sens_val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sens_row.add_child(_sens_val_label)

	# Invert Y
	_invert_y_check = _make_check_row(box, "Invert Look Y")
	_invert_y_check.toggled.connect(_on_invert_y_toggled)

	# Music & SFX toggles
	_bgm_check = _make_check_row(box, "Background Music")
	_bgm_check.toggled.connect(_on_bgm_toggled)

	_sfx_check = _make_check_row(box, "Sound Effects")
	_sfx_check.toggled.connect(_on_sfx_toggled)

	# Graphics Quality toggle
	var q_row := HBoxContainer.new()
	q_row.add_theme_constant_override("separation", 12)
	box.add_child(q_row)
	var q_lbl := _make_label("Graphics Quality", 18, Color(0.92, 0.96, 1.0))
	q_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	q_row.add_child(q_lbl)
	_quality_btn = _make_icon_button("High", Vector2(180, 42))
	_quality_btn.pressed.connect(_on_quality_pressed)
	q_row.add_child(_quality_btn)

	# Touch Controls toggle
	var t_row := HBoxContainer.new()
	t_row.add_theme_constant_override("separation", 12)
	box.add_child(t_row)
	var t_lbl := _make_label("Touch Controls", 18, Color(0.92, 0.96, 1.0))
	t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t_row.add_child(t_lbl)
	_touch_mode_btn = _make_icon_button("Auto", Vector2(180, 42))
	_touch_mode_btn.pressed.connect(_on_touch_mode_pressed)
	t_row.add_child(_touch_mode_btn)

	# Fullscreen toggle (Desktop only)
	if not GameSettings.is_mobile_platform():
		_fullscreen_check = _make_check_row(box, "Fullscreen (F11)")
		_fullscreen_check.toggled.connect(_on_fullscreen_toggled)

	var sep := HSeparator.new()
	box.add_child(sep)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 14)
	box.add_child(btn_row)

	_resume_btn = _make_menu_button("Resume", Vector2(150, 48))
	_resume_btn.pressed.connect(_on_resume_pressed)
	btn_row.add_child(_resume_btn)

	var pause_restart_btn := _make_menu_button("Restart", Vector2(150, 48))
	pause_restart_btn.pressed.connect(_on_restart_pressed)
	btn_row.add_child(pause_restart_btn)

	var quit_btn := _make_menu_button("Quit", Vector2(120, 48))
	quit_btn.pressed.connect(_on_quit_pressed)
	btn_row.add_child(quit_btn)


func _make_check_row(parent: VBoxContainer, label_text: String) -> CheckButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var lbl := _make_label(label_text, 18, Color(0.92, 0.96, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)
	var cb := CheckButton.new()
	cb.custom_minimum_size = Vector2(72, 36)
	row.add_child(cb)
	return cb


func _make_icon_button(text_val: String, min_sz: Vector2) -> Button:
	var b := Button.new()
	b.text = text_val
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", 16)
	b.focus_mode = Control.FOCUS_ALL
	return b


func _make_menu_button(text_val: String, min_sz: Vector2 = Vector2(210, 50)) -> Button:
	var b := Button.new()
	b.text = text_val
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", 20)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.focus_mode = Control.FOCUS_ALL
	return b


func _make_ch_bar(sz: Vector2) -> ColorRect:
	var cr := ColorRect.new()
	cr.size = sz
	cr.color = Color(0.95, 0.98, 1.0, 0.88)
	cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_root.add_child(cr)
	return cr


func set_crosshair_state(bloom: float, locked: bool, aiming: bool) -> void:
	var cx: float = 24.0
	var cy: float = 24.0
	var base_gap: float = 4.0 if aiming else 7.0
	var gap: float = base_gap + bloom
	_ch_top.position = Vector2(cx - 1.0, cy - 1.0 - gap - 9.0)
	_ch_bot.position = Vector2(cx - 1.0, cy + 1.0 + gap)
	_ch_left.position = Vector2(cx - 1.0 - gap - 9.0, cy - 1.0)
	_ch_right.position = Vector2(cx + 1.0 + gap, cy - 1.0)

	var col := Color(0.95, 0.98, 1.0, 0.88)
	if _hitmarker_timer > 0.0:
		col = _hitmarker_color
	elif locked:
		col = Color(1.0, 0.32, 0.22, 0.96)
	elif aiming:
		col = Color(0.35, 0.95, 1.0, 0.96)

	_ch_top.color = col
	_ch_bot.color = col
	_ch_left.color = col
	_ch_right.color = col
	_ch_dot.color = col

	# Extra corner dots make enemy lock-on unmistakable on mobile & controller
	var lock_offset: float = gap + 7.0
	_ch_lock_tl.visible = locked
	_ch_lock_tr.visible = locked
	_ch_lock_bl.visible = locked
	_ch_lock_br.visible = locked
	if locked:
		_ch_lock_tl.position = Vector2(cx - lock_offset - 2.5, cy - lock_offset - 2.5)
		_ch_lock_tr.position = Vector2(cx + lock_offset - 2.5, cy - lock_offset - 2.5)
		_ch_lock_bl.position = Vector2(cx - lock_offset - 2.5, cy + lock_offset - 2.5)
		_ch_lock_br.position = Vector2(cx + lock_offset - 2.5, cy + lock_offset - 2.5)
		_ch_lock_tl.color = col
		_ch_lock_tr.color = col
		_ch_lock_bl.color = col
		_ch_lock_br.color = col


func _update_input_hints(mode: String) -> void:
	match mode:
		"touch":
			_hint1_label.visible = false
			_hint2_label.visible = false
		"gamepad":
			_hint1_label.visible = true
			_hint2_label.visible = true
			_hint1_label.text = "L-Stick: Move | R-Stick: Look | A: Jump | RT/X: Shoot | LT: Aim"
			_hint2_label.text = "LB/RB: Zoom | D-Up: Mute | Start: Pause | Back: Restart"
		_:
			_hint1_label.visible = true
			_hint2_label.visible = true
			_hint1_label.text = "WASD: Move | Space: Jump | LMB/F: Shoot | RMB: Aim"
			_hint2_label.text = "Scroll: Zoom | [ ]: Sens | M: Mute | Esc: Pause | R: Restart"


func _sync_settings_ui() -> void:
	_syncing_controls = true
	if _sens_slider:
		_sens_slider.value = GameSettings.sensitivity_scale
	if _sens_val_label:
		_sens_val_label.text = "%d%%" % int(round(GameSettings.sensitivity_scale * 100.0))
	if _invert_y_check:
		_invert_y_check.button_pressed = GameSettings.invert_y
	if _bgm_check:
		_bgm_check.button_pressed = not GameSettings.bgm_muted
	if _sfx_check:
		_sfx_check.button_pressed = not GameSettings.sfx_muted
	if _mute_btn:
		_mute_btn.text = "MUTE" if GameSettings.bgm_muted else "BGM"
	if _quality_btn:
		_quality_btn.text = "High" if GameSettings.graphics_quality >= 1 else "Performance"
	if _touch_mode_btn:
		match GameSettings.touch_controls_mode:
			1:
				_touch_mode_btn.text = "Always On"
			2:
				_touch_mode_btn.text = "Off"
			_:
				_touch_mode_btn.text = "Auto"
	if _fullscreen_check:
		var win := get_window()
		_fullscreen_check.button_pressed = win != null and (win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN)
	_syncing_controls = false


func set_pause_visible(show_pause: bool) -> void:
	_pause_panel.visible = show_pause
	_crosshair_root.visible = not show_pause and not _modal_panel.visible
	if show_pause:
		_sync_settings_ui()
		_resume_btn.call_deferred("grab_focus")


func _on_top_pause_pressed() -> void:
	var game := get_tree().current_scene
	if game and game.has_method("toggle_pause"):
		game.toggle_pause()


func _on_top_mute_pressed() -> void:
	var game := get_tree().current_scene
	if game and game.has_method("toggle_bgm_mute_from_ui"):
		game.toggle_bgm_mute_from_ui()


func _on_resume_pressed() -> void:
	var game := get_tree().current_scene
	if game and game.has_method("set_paused"):
		game.set_paused(false)


func _on_restart_pressed() -> void:
	var game := get_tree().current_scene
	if game and game.has_method("restart_game"):
		game.restart_game()


func _on_quit_pressed() -> void:
	get_tree().quit()


func _on_sensitivity_changed(val: float) -> void:
	if _syncing_controls:
		return
	GameSettings.sensitivity_scale = val
	_sens_val_label.text = "%d%%" % int(round(val * 100.0))
	GameSettings.notify_settings_changed()


func _on_invert_y_toggled(pressed: bool) -> void:
	if _syncing_controls:
		return
	GameSettings.invert_y = pressed
	GameSettings.notify_settings_changed()


func _on_bgm_toggled(pressed: bool) -> void:
	if _syncing_controls:
		return
	GameSettings.bgm_muted = not pressed
	GameSettings.notify_settings_changed()


func _on_sfx_toggled(pressed: bool) -> void:
	if _syncing_controls:
		return
	GameSettings.sfx_muted = not pressed
	GameSettings.notify_settings_changed()


func _on_quality_pressed() -> void:
	GameSettings.graphics_quality = 0 if GameSettings.graphics_quality >= 1 else 1
	GameSettings.notify_settings_changed()


func _on_touch_mode_pressed() -> void:
	GameSettings.touch_controls_mode = (GameSettings.touch_controls_mode + 1) % 3
	GameSettings.notify_settings_changed()


func _on_fullscreen_toggled(_pressed: bool) -> void:
	if _syncing_controls:
		return
	var game := get_tree().current_scene
	if game and game.has_method("toggle_fullscreen"):
		game.toggle_fullscreen()


func _make_card() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.09, 0.14, 0.80)
	style.border_color = Color(0.3, 0.6, 0.9, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _make_label(text_val: String, size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	lbl.add_theme_constant_override("outline_size", 4)
	return lbl


func update_stats(hp: int, max_hp: int, coins: int, total_coins: int, score: int, elapsed: float) -> void:
	_hp_label.text = "HP: %d / %d" % [hp, max_hp]
	if hp <= 1:
		_hp_label.add_theme_color_override("font_color", Color(1.0, 0.25, 0.25))
	elif hp <= 3:
		_hp_label.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	else:
		_hp_label.add_theme_color_override("font_color", Color(0.45, 1.0, 0.55))

	_coin_label.text = "Coins: %d / %d" % [coins, total_coins]
	_score_label.text = "Score: %d" % score
	update_timer(elapsed)


func update_timer(elapsed: float) -> void:
	var mins := int(elapsed / 60.0)
	var secs := fmod(elapsed, 60.0)
	_timer_label.text = "%02d:%04.1f" % [mins, secs]


func show_toast(msg: String, color: Color = Color(0.45, 1.0, 0.65)) -> void:
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", color)
	_toast_label.modulate.a = 1.0
	_toast_timer = 3.0


func flash_damage() -> void:
	_flash_alpha = 0.45


func flash_hitmarker(is_kill: bool = false) -> void:
	_hitmarker_timer = 0.18 if is_kill else 0.12
	_hitmarker_color = Color(1.0, 0.35, 0.15, 1.0) if is_kill else Color(1.0, 0.88, 0.22, 1.0)


func show_end_screen(victory: bool, coins: int, total_coins: int, score: int, kills: int, elapsed: float, records: Dictionary = {}) -> void:
	_crosshair_root.visible = false
	_pause_panel.visible = false
	_modal_panel.visible = true
	if victory:
		_modal_title.text = "TREASURE FOUND!"
		_modal_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	else:
		_modal_title.text = "GAME OVER"
		_modal_title.add_theme_color_override("font_color", Color(1.0, 0.35, 0.35))

	var new_best_score: bool = bool(records.get("new_best_score", false))
	var new_best_time: bool = bool(records.get("new_best_time", false))
	var best_score_val: int = int(records.get("best_score", score))
	var best_time_val: float = float(records.get("best_time", 0.0))

	if new_best_score and new_best_time:
		_modal_badge.text = "NEW BEST SCORE & FASTEST TIME!"
		_modal_badge.visible = true
	elif new_best_time:
		_modal_badge.text = "NEW FASTEST TIME!"
		_modal_badge.visible = true
	elif new_best_score:
		_modal_badge.text = "NEW HIGH SCORE!"
		_modal_badge.visible = true
	else:
		_modal_badge.visible = false

	var mins := int(elapsed / 60.0)
	var secs := fmod(elapsed, 60.0)
	var best_time_str := "--:--.-"
	if best_time_val > 0.0:
		best_time_str = "%02d:%04.1f" % [int(best_time_val / 60.0), fmod(best_time_val, 60.0)]

	_modal_stats.text = "Time: %02d:%04.1f  (Best: %s)\nCoins: %d / %d\nEnemies KO: %d\nFinal Score: %d  (Best: %d)" % [
		mins, secs, best_time_str, coins, total_coins, kills, score, best_score_val
	]
	_restart_btn.call_deferred("grab_focus")
