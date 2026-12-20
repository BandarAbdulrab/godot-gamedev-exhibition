class_name PauseMenu
extends CanvasLayer
## Exhibition Pause Menu for BREACHPOINT: SAIZU (Milestone 5).
## Runs with PROCESS_MODE_WHEN_PAUSED, supports full Gamepad + KBM navigation,
## adjusts PlayerController look sensitivity live, and provides hidden F9 Staff Admin
## leaderboard wipe/reseed with safety confirmation dialog.

signal resume_requested()
signal restart_requested()
signal title_requested()
signal quit_requested()

@export_range(0.05, 0.5, 0.05) var open_input_guard_seconds: float = 0.16

@onready var main_panel: PanelContainer = $Root/CenterContainer/PausePanel
@onready var resume_button: Button = $Root/CenterContainer/PausePanel/Margin/VBox/ResumeButton
@onready var sens_value_label: Label = $Root/CenterContainer/PausePanel/Margin/VBox/SensitivityPanel/Margin/VBox/HeaderRow/SensValueLabel
@onready var sens_slider: HSlider = $Root/CenterContainer/PausePanel/Margin/VBox/SensitivityPanel/Margin/VBox/SensitivitySlider
@onready var sens_reset_button: Button = $Root/CenterContainer/PausePanel/Margin/VBox/SensitivityPanel/Margin/VBox/HeaderRow/ResetSensButton
@onready var restart_button: Button = $Root/CenterContainer/PausePanel/Margin/VBox/RestartButton
@onready var title_button: Button = $Root/CenterContainer/PausePanel/Margin/VBox/TitleButton
@onready var quit_button: Button = $Root/CenterContainer/PausePanel/Margin/VBox/QuitButton
@onready var status_toast_label: Label = $Root/CenterContainer/PausePanel/Margin/VBox/StatusToastLabel

@onready var admin_overlay: ColorRect = $Root/AdminResetOverlay
@onready var wipe_empty_button: Button = $Root/AdminResetOverlay/CenterContainer/AdminPanel/Margin/VBox/WipeEmptyButton
@onready var reseed_demo_button: Button = $Root/AdminResetOverlay/CenterContainer/AdminPanel/Margin/VBox/ReseedDemoButton
@onready var cancel_reset_button: Button = $Root/AdminResetOverlay/CenterContainer/AdminPanel/Margin/VBox/CancelResetButton

var _input_guard_timer: float = 0.0
var _toast_timer: float = 0.0
var _suppress_focus_sfx: bool = false
var _syncing_slider: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	visible = false
	if admin_overlay != null:
		admin_overlay.visible = false
	if status_toast_label != null:
		status_toast_label.visible = false

	resume_button.pressed.connect(_on_resume_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	title_button.pressed.connect(_on_title_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	sens_slider.value_changed.connect(_on_sensitivity_slider_changed)
	sens_reset_button.pressed.connect(_on_reset_sensitivity_pressed)

	wipe_empty_button.pressed.connect(_on_wipe_empty_pressed)
	reseed_demo_button.pressed.connect(_on_reseed_demo_pressed)
	cancel_reset_button.pressed.connect(_close_admin_dialog)

	for ctrl: Control in [resume_button, sens_slider, restart_button, title_button, quit_button, wipe_empty_button, reseed_demo_button, cancel_reset_button]:
		ctrl.focus_entered.connect(_on_control_focused)

	# Explicit clean vertical Gamepad focus loop
	resume_button.focus_neighbor_top = resume_button.get_path_to(quit_button)
	resume_button.focus_neighbor_bottom = resume_button.get_path_to(sens_slider)

	sens_slider.focus_neighbor_top = sens_slider.get_path_to(resume_button)
	sens_slider.focus_neighbor_bottom = sens_slider.get_path_to(restart_button)

	restart_button.focus_neighbor_top = restart_button.get_path_to(sens_slider)
	restart_button.focus_neighbor_bottom = restart_button.get_path_to(title_button)

	title_button.focus_neighbor_top = title_button.get_path_to(restart_button)
	title_button.focus_neighbor_bottom = title_button.get_path_to(quit_button)

	quit_button.focus_neighbor_top = quit_button.get_path_to(title_button)
	quit_button.focus_neighbor_bottom = quit_button.get_path_to(resume_button)

	# Admin confirmation modal focus loop
	cancel_reset_button.focus_neighbor_top = cancel_reset_button.get_path_to(reseed_demo_button)
	cancel_reset_button.focus_neighbor_bottom = cancel_reset_button.get_path_to(wipe_empty_button)
	wipe_empty_button.focus_neighbor_top = wipe_empty_button.get_path_to(cancel_reset_button)
	wipe_empty_button.focus_neighbor_bottom = wipe_empty_button.get_path_to(reseed_demo_button)
	reseed_demo_button.focus_neighbor_top = reseed_demo_button.get_path_to(wipe_empty_button)
	reseed_demo_button.focus_neighbor_bottom = reseed_demo_button.get_path_to(cancel_reset_button)


func open_menu() -> void:
	visible = true
	if admin_overlay != null:
		admin_overlay.visible = false
	_input_guard_timer = open_input_guard_seconds
	_sync_slider_from_game_state()
	_focus_control(resume_button)
	call_deferred("_focus_control", resume_button)
	Events.ui_sfx_requested.emit(&"focus")


func close_menu() -> void:
	if admin_overlay != null:
		admin_overlay.visible = false
	visible = false


func is_admin_dialog_open() -> bool:
	return admin_overlay != null and admin_overlay.visible


func _process(delta: float) -> void:
	if not visible:
		return
	if _input_guard_timer > 0.0:
		_input_guard_timer = maxf(0.0, _input_guard_timer - delta)
	if _toast_timer > 0.0:
		_toast_timer = maxf(0.0, _toast_timer - delta)
		if _toast_timer <= 0.0 and status_toast_label != null:
			status_toast_label.visible = false


func _input(event: InputEvent) -> void:
	if not visible or _input_guard_timer > 0.0:
		return

	# Hidden Staff Admin Reset Shortcut (F9)
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_F9:
			get_viewport().set_input_as_handled()
			if is_admin_dialog_open():
				_close_admin_dialog()
			else:
				_open_admin_dialog()
			return

	# B / Esc closes Admin Dialog first, or resumes gameplay cleanly
	var pressed_joy_b: bool = false
	if event is InputEventJoypadButton:
		var jb_cancel: InputEventJoypadButton = event as InputEventJoypadButton
		pressed_joy_b = jb_cancel.pressed and jb_cancel.button_index == JOY_BUTTON_B

	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause") or pressed_joy_b:
		get_viewport().set_input_as_handled()
		if is_admin_dialog_open():
			_close_admin_dialog()
		else:
			_on_resume_pressed()
		return

	# Quick Gamepad [Y] resets sensitivity to calibrated default while slider is focused
	if not is_admin_dialog_open() and sens_slider.has_focus() and event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_Y:
			get_viewport().set_input_as_handled()
			_on_reset_sensitivity_pressed()
			return

	# Recover focus gracefully if clicked outside
	if get_viewport().gui_get_focus_owner() == null:
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			_focus_control(cancel_reset_button if is_admin_dialog_open() else resume_button)
			get_viewport().set_input_as_handled()


func _sync_slider_from_game_state() -> void:
	_syncing_slider = true
	var mult: float = clampf(GameState.get_sensitivity_multiplier(), sens_slider.min_value, sens_slider.max_value)
	sens_slider.value = snappedf(mult, sens_slider.step)
	_update_sensitivity_label()
	_syncing_slider = false


func _update_sensitivity_label() -> void:
	var pct: int = int(round(sens_slider.value * 100.0))
	var pad_val: float = GameState.DEFAULT_GAMEPAD_SENSITIVITY * sens_slider.value
	var mouse_val: float = GameState.DEFAULT_MOUSE_SENSITIVITY * sens_slider.value
	sens_value_label.text = "%d%%   (PAD %.2f  |  MOUSE %.4f)" % [pct, pad_val, mouse_val]


func _on_sensitivity_slider_changed(new_mult: float) -> void:
	_update_sensitivity_label()
	if _syncing_slider:
		return
	var pad_val: float = GameState.DEFAULT_GAMEPAD_SENSITIVITY * new_mult
	var mouse_val: float = GameState.DEFAULT_MOUSE_SENSITIVITY * new_mult
	GameState.set_look_sensitivity(pad_val, mouse_val)
	Events.ui_sfx_requested.emit(&"focus")


func _on_reset_sensitivity_pressed() -> void:
	GameState.reset_look_sensitivity_to_default()
	_sync_slider_from_game_state()
	Events.ui_sfx_requested.emit(&"confirm")
	_show_toast("LOOK SENSITIVITY RESET TO CALIBRATED DEFAULT (100%)", Color(0.42, 0.94, 1.0, 1.0))


func _open_admin_dialog() -> void:
	if admin_overlay == null:
		return
	admin_overlay.visible = true
	_focus_control(cancel_reset_button)
	Events.ui_sfx_requested.emit(&"focus")


func _close_admin_dialog() -> void:
	if admin_overlay == null:
		return
	admin_overlay.visible = false
	_focus_control(resume_button)
	Events.ui_sfx_requested.emit(&"back")


func _on_wipe_empty_pressed() -> void:
	LeaderboardManager.clear_and_reseed_leaderboard(false)
	GameState.sync_leaderboard_snapshot_after_admin_reset()
	admin_overlay.visible = false
	_focus_control(resume_button)
	Events.ui_sfx_requested.emit(&"confirm")
	_show_toast("✓ ADMIN: LEADERBOARD WIPED CLEAN (0 ENTRIES)", Color(1.0, 0.78, 0.32, 1.0))


func _on_reseed_demo_pressed() -> void:
	LeaderboardManager.clear_and_reseed_leaderboard(true)
	GameState.sync_leaderboard_snapshot_after_admin_reset()
	admin_overlay.visible = false
	_focus_control(resume_button)
	Events.ui_sfx_requested.emit(&"confirm")
	_show_toast("✓ ADMIN: DEMO BOOTH SCORES RESTORED (10 ENTRIES)", Color(0.36, 1.0, 0.76, 1.0))


func _show_toast(message: String, col: Color) -> void:
	if status_toast_label == null:
		return
	status_toast_label.text = message
	status_toast_label.add_theme_color_override("font_color", col)
	status_toast_label.visible = true
	_toast_timer = 3.2


func _focus_control(ctrl: Control) -> void:
	if ctrl == null:
		return
	_suppress_focus_sfx = true
	ctrl.grab_focus()
	_suppress_focus_sfx = false


func _on_control_focused() -> void:
	if not visible or _suppress_focus_sfx:
		return
	Events.ui_sfx_requested.emit(&"focus")


func _on_resume_pressed() -> void:
	if not visible or is_admin_dialog_open():
		return
	Events.ui_sfx_requested.emit(&"confirm")
	resume_requested.emit()


func _on_restart_pressed() -> void:
	if not visible or is_admin_dialog_open():
		return
	Events.ui_sfx_requested.emit(&"confirm")
	restart_requested.emit()


func _on_title_pressed() -> void:
	if not visible or is_admin_dialog_open():
		return
	Events.ui_sfx_requested.emit(&"back")
	title_requested.emit()


func _on_quit_pressed() -> void:
	if not visible or is_admin_dialog_open():
		return
	Events.ui_sfx_requested.emit(&"back")
	quit_requested.emit()
