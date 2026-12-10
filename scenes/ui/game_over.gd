class_name GameOverScreen
extends CanvasLayer
## Exhibition Booth Game Over Screen for BREACHPOINT: SAIZU (Milestone 5).
## Displays full run summary, highlights NEW RECORD / TOP 10 QUALIFIER, provides
## zero-trap Gamepad Arcade Picker + Keyboard typing Name Entry, updates the
## live Top 10 Leaderboard immediately, and focuses 1-button PLAY AGAIN (< 3s loop).

signal play_again_requested()
signal title_requested()

const CHARSET: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789- "
const SLOT_COUNT: int = 8

@export_group("Input & Feel")
@export_range(0.1, 1.0, 0.05) var open_input_guard_seconds: float = 0.45
@export_range(0.1, 0.6, 0.05) var post_submit_guard_seconds: float = 0.25
@export_range(0.15, 0.6, 0.02) var hold_repeat_initial_delay: float = 0.30
@export_range(0.04, 0.2, 0.01) var hold_repeat_interval: float = 0.085

@onready var header_title_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/HeaderTitleLabel
@onready var banner_panel: PanelContainer = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/BannerPanel
@onready var banner_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/BannerPanel/BannerMargin/BannerLabel

@onready var score_value_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/StatsGrid/ScoreCard/Margin/VBox/ValueLabel
@onready var wave_value_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/StatsGrid/WaveCard/Margin/VBox/ValueLabel
@onready var kills_value_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/StatsGrid/KillsCard/Margin/VBox/ValueLabel
@onready var headshots_value_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/StatsGrid/HeadshotsCard/Margin/VBox/ValueLabel

@onready var name_entry_panel: PanelContainer = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/NameEntryPanel
@onready var slots_row: HBoxContainer = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/NameEntryPanel/Margin/VBox/SlotsRow
@onready var entry_hint_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/NameEntryPanel/Margin/VBox/EntryHintLabel
@onready var submit_button: Button = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/NameEntryPanel/Margin/VBox/EntryButtonsRow/SubmitButton
@onready var skip_button: Button = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/NameEntryPanel/Margin/VBox/EntryButtonsRow/SkipButton

@onready var submitted_status_label: Label = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/SubmittedStatusLabel
@onready var play_again_button: Button = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/ActionButtons/PlayAgainButton
@onready var title_button: Button = $Root/CenterMargin/MainHBox/LeftColumn/SummaryCard/CardMargin/SummaryVBox/ActionButtons/TitleButton

@onready var leaderboard_rows: VBoxContainer = $Root/CenterMargin/MainHBox/RightColumn/LeaderboardCard/CardMargin/CardVBox/RowsContainer
@onready var empty_board_label: Label = $Root/CenterMargin/MainHBox/RightColumn/LeaderboardCard/CardMargin/CardVBox/EmptyBoardLabel

var _run_score: int = 0
var _run_wave: int = 1
var _run_kills: int = 0
var _run_headshots: int = 0

var _is_name_entry_active: bool = false
var _has_submitted: bool = false
var _is_default_untouched: bool = true
var _active_slot: int = 0
var _slot_indices: Array[int] = []
var _slot_buttons: Array[Button] = []
var _slot_up_labels: Array[Label] = []
var _slot_down_labels: Array[Label] = []

var _input_guard_timer: float = 0.0
var _repeat_dir_y: int = 0
var _repeat_dir_x: int = 0
var _repeat_timer_y: float = 0.0
var _repeat_timer_x: float = 0.0
var _stick_was_y: int = 0
var _stick_was_x: int = 0
var _suppress_focus_sfx: bool = false
var _banner_style: StyleBoxFlat = null
var _slot_active_style: StyleBoxFlat = null
var _slot_idle_style: StyleBoxFlat = null
var _pulse_time: float = 0.0
var _highlight_entry_id: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	if banner_panel != null:
		var box: StyleBox = banner_panel.get_theme_stylebox("panel")
		if box is StyleBoxFlat:
			_banner_style = (box as StyleBoxFlat).duplicate() as StyleBoxFlat
			banner_panel.add_theme_stylebox_override("panel", _banner_style)

	_build_arcade_slots()

	if submit_button != null:
		submit_button.pressed.connect(_submit_current_callsign)
	if skip_button != null:
		skip_button.pressed.connect(_skip_name_entry)
	if play_again_button != null:
		play_again_button.pressed.connect(_on_play_again_pressed)
		play_again_button.focus_entered.connect(_on_action_focused)
	if title_button != null:
		title_button.pressed.connect(_on_title_pressed)
		title_button.focus_entered.connect(_on_action_focused)

	if play_again_button != null and title_button != null:
		play_again_button.focus_neighbor_bottom = play_again_button.get_path_to(title_button)
		play_again_button.focus_neighbor_top = play_again_button.get_path_to(title_button)
		title_button.focus_neighbor_top = title_button.get_path_to(play_again_button)
		title_button.focus_neighbor_bottom = title_button.get_path_to(play_again_button)

	Events.leaderboard_updated.connect(_on_leaderboard_updated)
	Events.input_device_changed.connect(_on_input_device_changed)


func _exit_tree() -> void:
	if Events != null:
		if Events.leaderboard_updated.is_connected(_on_leaderboard_updated):
			Events.leaderboard_updated.disconnect(_on_leaderboard_updated)
		if Events.input_device_changed.is_connected(_on_input_device_changed):
			Events.input_device_changed.disconnect(_on_input_device_changed)


func show_run_summary(score_val: int, wave_val: int, kills_val: int, headshots_val: int) -> void:
	_run_score = maxi(score_val, 0)
	_run_wave = maxi(wave_val, 1)
	_run_kills = maxi(kills_val, 0)
	_run_headshots = maxi(headshots_val, 0)
	_has_submitted = false
	_highlight_entry_id = ""
	_input_guard_timer = open_input_guard_seconds
	_repeat_dir_x = 0
	_repeat_dir_y = 0
	_stick_was_x = 0
	_stick_was_y = 0

	score_value_label.text = "%d" % _run_score
	wave_value_label.text = "WAVE %d" % _run_wave
	kills_value_label.text = "%d" % _run_kills
	var hs_pct: int = int(round((float(_run_headshots) / float(maxi(_run_kills, 1))) * 100.0)) if _run_kills > 0 else 0
	headshots_value_label.text = "%d (%d%%)" % [_run_headshots, hs_pct]

	var is_new_record: bool = LeaderboardManager.is_new_high_score(_run_score)
	var is_qualifier: bool = LeaderboardManager.is_qualifying_score(_run_score)
	var predicted_rank: int = LeaderboardManager.get_predicted_rank(_run_score, _run_wave, _run_headshots)

	if is_new_record:
		header_title_label.text = "NEW RECORD ACHIEVED!"
		header_title_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3, 1.0))
		banner_label.text = "★  NEW #1 HIGH SCORE RECORD!  ★"
		banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0))
		if _banner_style != null:
			_banner_style.bg_color = Color(0.24, 0.17, 0.04, 0.9)
			_banner_style.border_color = Color(1.0, 0.84, 0.24, 0.95)
		Events.ui_sfx_requested.emit(&"highscore")
	elif is_qualifier:
		header_title_label.text = "AGENT DOWNED"
		header_title_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.28, 1.0))
		banner_label.text = "★  TOP 10 QUALIFIER — PROJECTED RANK #%d!  ★" % maxi(predicted_rank, 1)
		banner_label.add_theme_color_override("font_color", Color(0.45, 0.96, 1.0, 1.0))
		if _banner_style != null:
			_banner_style.bg_color = Color(0.05, 0.18, 0.24, 0.9)
			_banner_style.border_color = Color(0.28, 0.9, 1.0, 0.92)
		Events.ui_sfx_requested.emit(&"highscore")
	else:
		header_title_label.text = "CONTAINMENT OVERRUN"
		header_title_label.add_theme_color_override("font_color", Color(1.0, 0.32, 0.26, 1.0))
		banner_label.text = "BEAT #%d (%d PTS) TO CLAIM THE TOP 10 BOARD" % [
			LeaderboardManager.MAX_ENTRIES,
			_get_tenth_place_score(),
		]
		banner_label.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96, 0.92))
		if _banner_style != null:
			_banner_style.bg_color = Color(0.12, 0.06, 0.08, 0.84)
			_banner_style.border_color = Color(0.75, 0.32, 0.3, 0.72)

	_is_name_entry_active = is_qualifier
	name_entry_panel.visible = _is_name_entry_active
	submitted_status_label.visible = false

	if _is_name_entry_active:
		_load_callsign_into_slots(LeaderboardManager.get_default_callsign())
		_is_default_untouched = true
		_active_slot = 0
		_refresh_slot_visuals()
		_set_post_submit_actions_enabled(false)
		# Clear UI button focus while arcade picker owns directional input
		var owner_ctrl: Control = get_viewport().gui_get_focus_owner()
		if owner_ctrl != null:
			owner_ctrl.release_focus()
	else:
		_set_post_submit_actions_enabled(true)
		_focus_play_again()

	_update_input_hints(GameState.is_using_gamepad)
	_refresh_leaderboard(LeaderboardManager.get_top_entries())
	visible = true


func close_screen() -> void:
	visible = false
	_is_name_entry_active = false


func _process(delta: float) -> void:
	if not visible:
		return

	if _input_guard_timer > 0.0:
		_input_guard_timer = maxf(0.0, _input_guard_timer - delta)

	_pulse_time += delta * 4.0

	if _is_name_entry_active and _input_guard_timer <= 0.0:
		_process_gamepad_arcade_polling(delta)
	elif not _is_name_entry_active and get_viewport().gui_get_focus_owner() == null:
		if Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("ui_down"):
			_focus_play_again()


func _input(event: InputEvent) -> void:
	if not visible:
		return

	if _input_guard_timer > 0.0:
		# Swallow stray jump/fire/start/back presses right after dying so Name Entry isn't accidentally skipped
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("jump") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton:
			var jb_guard: InputEventJoypadButton = event as InputEventJoypadButton
			if jb_guard.pressed and jb_guard.button_index in [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_START]:
				get_viewport().set_input_as_handled()
		return

	if _is_name_entry_active:
		_handle_name_entry_input(event)
		return

	# Post-submit / non-qualifier: recover focus safely if focus was ever lost (prevents booth soft-lock)
	if get_viewport().gui_get_focus_owner() == null:
		if event.is_action_pressed("ui_accept"):
			_focus_play_again()
			get_viewport().set_input_as_handled()
			_on_play_again_pressed()
			return
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			_focus_play_again()
			get_viewport().set_input_as_handled()
			return

	# Post-submit / non-qualifier quick Start shortcut -> instant Play Again
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			_on_play_again_pressed()


func _handle_name_entry_input(event: InputEvent) -> void:
	# 1. Direct Keyboard Typing Support (seamless for KBM players!)
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if not key_ev.pressed:
			return

		match key_ev.keycode:
			KEY_ENTER, KEY_KP_ENTER:
				if not key_ev.echo:
					get_viewport().set_input_as_handled()
					_submit_current_callsign()
				return
			KEY_ESCAPE:
				if not key_ev.echo:
					get_viewport().set_input_as_handled()
					_skip_name_entry()
				return
			KEY_BACKSPACE:
				get_viewport().set_input_as_handled()
				_backspace_slot()
				return
			KEY_LEFT:
				get_viewport().set_input_as_handled()
				_move_active_slot(-1)
				return
			KEY_RIGHT:
				get_viewport().set_input_as_handled()
				_move_active_slot(1)
				return
			KEY_UP:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(1)
				return
			KEY_DOWN:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(-1)
				return

		if key_ev.unicode > 0:
			var typed: String = String.chr(key_ev.unicode).to_upper()
			var idx: int = CHARSET.find(typed)
			if idx != -1:
				get_viewport().set_input_as_handled()
				_type_character_into_slots(idx)
				return

	# 2. Gamepad Arcade Picker Buttons
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if not jb.pressed:
			return
		match jb.button_index:
			JOY_BUTTON_DPAD_UP:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(1)
				_repeat_dir_y = 1
				_repeat_timer_y = hold_repeat_initial_delay
				return
			JOY_BUTTON_DPAD_DOWN:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(-1)
				_repeat_dir_y = -1
				_repeat_timer_y = hold_repeat_initial_delay
				return
			JOY_BUTTON_DPAD_LEFT:
				get_viewport().set_input_as_handled()
				_move_active_slot(-1)
				_repeat_dir_x = -1
				_repeat_timer_x = hold_repeat_initial_delay
				return
			JOY_BUTTON_DPAD_RIGHT:
				get_viewport().set_input_as_handled()
				_move_active_slot(1)
				_repeat_dir_x = 1
				_repeat_timer_x = hold_repeat_initial_delay
				return
			JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(-6)
				return
			JOY_BUTTON_RIGHT_SHOULDER:
				get_viewport().set_input_as_handled()
				_cycle_active_slot_char(6)
				return
			JOY_BUTTON_X:
				get_viewport().set_input_as_handled()
				_clear_active_slot()
				return
			JOY_BUTTON_A, JOY_BUTTON_START:
				get_viewport().set_input_as_handled()
				_submit_current_callsign()
				return
			JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				_skip_name_entry()
				return


func _process_gamepad_arcade_polling(delta: float) -> void:
	# Left Stick + D-pad hold-to-repeat for smooth rapid letter spinning
	var joy_ids: PackedInt32Array = Input.get_connected_joypads()
	if joy_ids.is_empty():
		return

	var dpad_y: int = 0
	var dpad_x: int = 0
	var stick_y: int = 0
	var stick_x: int = 0

	for dev: int in joy_ids:
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP):
			dpad_y = 1
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN):
			dpad_y = -1
		if Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT):
			dpad_x = 1
		elif Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT):
			dpad_x = -1

		var ax_y: float = Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y)
		var ax_x: float = Input.get_joy_axis(dev, JOY_AXIS_LEFT_X)
		if ax_y < -0.55:
			stick_y = 1
		elif ax_y > 0.55:
			stick_y = -1
		if ax_x > 0.55:
			stick_x = 1
		elif ax_x < -0.55:
			stick_x = -1

	# Fresh Left-Stick flick triggers immediately
	if stick_y != 0 and _stick_was_y == 0:
		_cycle_active_slot_char(stick_y)
		_repeat_dir_y = stick_y
		_repeat_timer_y = hold_repeat_initial_delay
	elif stick_x != 0 and _stick_was_x == 0:
		_move_active_slot(stick_x)
		_repeat_dir_x = stick_x
		_repeat_timer_x = hold_repeat_initial_delay

	_stick_was_y = stick_y
	_stick_was_x = stick_x

	var held_y: int = dpad_y if dpad_y != 0 else stick_y
	if held_y != 0 and held_y == _repeat_dir_y:
		_repeat_timer_y -= delta
		if _repeat_timer_y <= 0.0:
			_repeat_timer_y = hold_repeat_interval
			_cycle_active_slot_char(held_y)
	elif held_y == 0:
		_repeat_dir_y = 0

	var held_x: int = dpad_x if dpad_x != 0 else stick_x
	if held_x != 0 and held_x == _repeat_dir_x:
		_repeat_timer_x -= delta
		if _repeat_timer_x <= 0.0:
			_repeat_timer_x = hold_repeat_interval * 1.6
			_move_active_slot(held_x)
	elif held_x == 0:
		_repeat_dir_x = 0


func _build_arcade_slots() -> void:
	_slot_indices.clear()
	_slot_buttons.clear()
	_slot_up_labels.clear()
	_slot_down_labels.clear()

	_slot_active_style = StyleBoxFlat.new()
	_slot_active_style.set_corner_radius_all(6)
	_slot_active_style.bg_color = Color(0.08, 0.28, 0.32, 0.96)
	_slot_active_style.border_color = Color(0.32, 1.0, 0.88, 1.0)
	_slot_active_style.set_border_width_all(3)

	_slot_idle_style = StyleBoxFlat.new()
	_slot_idle_style.set_corner_radius_all(6)
	_slot_idle_style.bg_color = Color(0.05, 0.08, 0.14, 0.9)
	_slot_idle_style.border_color = Color(0.28, 0.44, 0.6, 0.6)
	_slot_idle_style.set_border_width_all(1)

	if slots_row == null:
		return
	for child: Node in slots_row.get_children():
		child.queue_free()

	for i: int in range(SLOT_COUNT):
		_slot_indices.append(0)

		var col_box: VBoxContainer = VBoxContainer.new()
		col_box.alignment = BoxContainer.ALIGNMENT_CENTER
		col_box.add_theme_constant_override("separation", 2)

		var up_lbl: Label = Label.new()
		up_lbl.text = "▲"
		up_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		up_lbl.add_theme_font_size_override("font_size", 13)
		up_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.88, 1.0))
		col_box.add_child(up_lbl)
		_slot_up_labels.append(up_lbl)

		var btn: Button = Button.new()
		btn.custom_minimum_size = Vector2(60.0, 68.0)
		btn.focus_mode = Control.FOCUS_NONE
		btn.text = "A"
		btn.add_theme_font_size_override("font_size", 32)
		btn.pressed.connect(_on_slot_clicked.bind(i))
		col_box.add_child(btn)
		_slot_buttons.append(btn)

		var down_lbl: Label = Label.new()
		down_lbl.text = "▼"
		down_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		down_lbl.add_theme_font_size_override("font_size", 13)
		down_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.88, 1.0))
		col_box.add_child(down_lbl)
		_slot_down_labels.append(down_lbl)

		slots_row.add_child(col_box)


func _on_slot_clicked(slot_idx: int) -> void:
	if not _is_name_entry_active:
		return
	_active_slot = clampi(slot_idx, 0, SLOT_COUNT - 1)
	_is_default_untouched = false
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"focus")


func _load_callsign_into_slots(callsign: String) -> void:
	var upper: String = callsign.to_upper()
	var space_idx: int = CHARSET.find(" ")
	for i: int in range(SLOT_COUNT):
		if i < upper.length():
			var found: int = CHARSET.find(upper.substr(i, 1))
			_slot_indices[i] = found if found != -1 else 0
		else:
			_slot_indices[i] = space_idx


func _move_active_slot(delta_slot: int) -> void:
	_active_slot = (_active_slot + delta_slot) % SLOT_COUNT
	if _active_slot < 0:
		_active_slot += SLOT_COUNT
	_is_default_untouched = false
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"focus")


func _cycle_active_slot_char(step: int) -> void:
	var count: int = CHARSET.length()
	var next_idx: int = (_slot_indices[_active_slot] + step) % count
	if next_idx < 0:
		next_idx += count
	_slot_indices[_active_slot] = next_idx
	_is_default_untouched = false
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"focus")


func _clear_active_slot() -> void:
	_slot_indices[_active_slot] = CHARSET.find(" ")
	_is_default_untouched = false
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"back")


func _type_character_into_slots(char_index: int) -> void:
	if _is_default_untouched:
		var space_idx: int = CHARSET.find(" ")
		for i: int in range(SLOT_COUNT):
			_slot_indices[i] = space_idx
		_active_slot = 0
		_is_default_untouched = false

	_slot_indices[_active_slot] = char_index
	if _active_slot < SLOT_COUNT - 1:
		_active_slot += 1
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"focus")


func _backspace_slot() -> void:
	var space_idx: int = CHARSET.find(" ")
	if _is_default_untouched:
		for i: int in range(SLOT_COUNT):
			_slot_indices[i] = space_idx
		_active_slot = 0
		_is_default_untouched = false
	else:
		if _slot_indices[_active_slot] != space_idx:
			_slot_indices[_active_slot] = space_idx
		elif _active_slot > 0:
			_active_slot -= 1
			_slot_indices[_active_slot] = space_idx
	_refresh_slot_visuals()
	Events.ui_sfx_requested.emit(&"back")


func _get_composed_callsign() -> String:
	var raw: String = ""
	for idx: int in _slot_indices:
		raw += CHARSET.substr(clampi(idx, 0, CHARSET.length() - 1), 1)
	return LeaderboardManager.sanitize_callsign(raw)


func _refresh_slot_visuals() -> void:
	for i: int in range(SLOT_COUNT):
		var ch: String = CHARSET.substr(_slot_indices[i], 1)
		var is_active: bool = (i == _active_slot)
		var btn: Button = _slot_buttons[i]
		btn.text = "_" if ch == " " else ch

		var style: StyleBoxFlat = _slot_active_style if is_active else _slot_idle_style
		btn.add_theme_color_override(
			"font_color",
			Color(1.0, 0.96, 0.52, 1.0) if is_active else Color(0.92, 0.96, 1.0, 0.94)
		)
		if style != null:
			btn.add_theme_stylebox_override("normal", style)
			btn.add_theme_stylebox_override("hover", style)
			btn.add_theme_stylebox_override("pressed", style)

		_slot_up_labels[i].modulate.a = 1.0 if is_active else 0.15
		_slot_down_labels[i].modulate.a = 1.0 if is_active else 0.15


func _submit_current_callsign() -> void:
	if _has_submitted:
		return
	_has_submitted = true
	_is_name_entry_active = false
	_input_guard_timer = post_submit_guard_seconds

	var chosen_name: String = _get_composed_callsign()
	var placed_rank: int = LeaderboardManager.submit_score(
		chosen_name, _run_score, _run_wave, _run_headshots, _run_kills
	)
	_highlight_entry_id = LeaderboardManager.get_last_submitted_entry_id()
	var saved_entries: Array[Dictionary] = LeaderboardManager.get_top_entries()
	var display_name: String = chosen_name
	for entry: Dictionary in saved_entries:
		if not _highlight_entry_id.is_empty() and str(entry.get("id", "")) == _highlight_entry_id:
			display_name = str(entry.get("name", display_name))
			break
	if display_name.is_empty():
		display_name = "AGENT"

	name_entry_panel.visible = false
	submitted_status_label.visible = true
	if placed_rank == 1:
		submitted_status_label.text = "★  SAVED AS #1 ON THE BOARD — %s (%d PTS)  ★" % [
			display_name,
			_run_score,
		]
		submitted_status_label.add_theme_color_override("font_color", Color(1.0, 0.9, 0.34, 1.0))
	elif placed_rank > 0:
		submitted_status_label.text = "✓  RECORDED AT RANK #%d — %s (%d PTS)" % [
			placed_rank,
			display_name,
			_run_score,
		]
		submitted_status_label.add_theme_color_override("font_color", Color(0.36, 1.0, 0.78, 1.0))
	else:
		submitted_status_label.text = "RUN COMPLETE"

	Events.ui_sfx_requested.emit(&"confirm")
	_set_post_submit_actions_enabled(true)
	_refresh_leaderboard(saved_entries)
	_focus_play_again()


func _skip_name_entry() -> void:
	if _has_submitted:
		return
	# Submitting blank records the clean default callsign (e.g. AEGIS-01) so qualifying runs still count!
	_load_callsign_into_slots(LeaderboardManager.get_default_callsign())
	_submit_current_callsign()


func _set_post_submit_actions_enabled(enabled: bool) -> void:
	if play_again_button != null:
		play_again_button.disabled = not enabled
		play_again_button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	if title_button != null:
		title_button.disabled = not enabled
		title_button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE


func _focus_play_again() -> void:
	if play_again_button == null or play_again_button.disabled:
		return
	_suppress_focus_sfx = true
	play_again_button.grab_focus()
	call_deferred("_deferred_focus_play_again")
	_suppress_focus_sfx = false


func _deferred_focus_play_again() -> void:
	if visible and not _is_name_entry_active and play_again_button != null and not play_again_button.disabled:
		_suppress_focus_sfx = true
		play_again_button.grab_focus()
		_suppress_focus_sfx = false


func _on_action_focused() -> void:
	if not visible or _suppress_focus_sfx:
		return
	Events.ui_sfx_requested.emit(&"focus")


func _on_play_again_pressed() -> void:
	if not visible or _is_name_entry_active or _input_guard_timer > 0.0:
		return
	Events.ui_sfx_requested.emit(&"confirm")
	play_again_requested.emit()


func _on_title_pressed() -> void:
	if not visible or _is_name_entry_active or _input_guard_timer > 0.0:
		return
	Events.ui_sfx_requested.emit(&"back")
	title_requested.emit()


func _on_leaderboard_updated(entries: Array[Dictionary]) -> void:
	if visible:
		_refresh_leaderboard(entries)


func _on_input_device_changed(is_gamepad: bool) -> void:
	_update_input_hints(is_gamepad)


func _update_input_hints(is_gamepad: bool) -> void:
	if entry_hint_label != null:
		if is_gamepad:
			entry_hint_label.text = "[↑/↓] Letter  •  [←/→] Slot  •  [LB/RB] Jump  •  [X] Clear  •  [A / START] Save"
		else:
			entry_hint_label.text = "Type Callsign  •  [←/→] Slot  •  [Backspace] Delete  •  [Enter] Save  (Gamepad Ready)"
	if submit_button != null:
		submit_button.text = "✓  SAVE SCORE  [A]" if is_gamepad else "✓  SAVE SCORE  [ENTER]"
	if skip_button != null:
		skip_button.text = "USE DEFAULT  [B]" if is_gamepad else "USE DEFAULT  [ESC]"
	if play_again_button != null:
		play_again_button.text = "▶   PLAY AGAIN   [A]" if is_gamepad else "▶   PLAY AGAIN   [A] / CLICK"


func _get_tenth_place_score() -> int:
	var entries: Array[Dictionary] = LeaderboardManager.get_top_entries()
	if entries.size() < LeaderboardManager.MAX_ENTRIES:
		return 0
	return int(entries[LeaderboardManager.MAX_ENTRIES - 1].get("score", 0))


func _refresh_leaderboard(entries: Array[Dictionary]) -> void:
	if leaderboard_rows == null:
		return
	for child: Node in leaderboard_rows.get_children():
		child.queue_free()

	if empty_board_label != null:
		empty_board_label.visible = entries.is_empty()

	for i: int in range(entries.size()):
		var entry: Dictionary = entries[i]
		var rank: int = i + 1
		var is_new: bool = not _highlight_entry_id.is_empty() and str(entry.get("id", "")) == _highlight_entry_id
		leaderboard_rows.add_child(_create_row(rank, entry, is_new))


func _create_row(rank: int, entry: Dictionary, is_new: bool) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(5)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0

	if is_new:
		style.bg_color = Color(0.08, 0.3, 0.24, 0.94)
		style.border_color = Color(0.32, 1.0, 0.76, 1.0)
		style.set_border_width_all(2)
	elif rank == 1:
		style.bg_color = Color(0.18, 0.14, 0.04, 0.78)
		style.border_color = Color(1.0, 0.84, 0.28, 0.85)
		style.border_width_left = 3
	elif rank == 2:
		style.bg_color = Color(0.1, 0.13, 0.18, 0.7)
		style.border_color = Color(0.78, 0.86, 0.96, 0.6)
		style.border_width_left = 3
	elif rank == 3:
		style.bg_color = Color(0.14, 0.1, 0.08, 0.7)
		style.border_color = Color(0.88, 0.56, 0.28, 0.6)
		style.border_width_left = 3
	else:
		style.bg_color = Color(0.05, 0.08, 0.13, 0.62 if rank % 2 == 0 else 0.46)
		style.border_color = Color(0.2, 0.32, 0.45, 0.24)
		style.border_width_bottom = 1

	panel.add_theme_stylebox_override("panel", style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	panel.add_child(hbox)

	var rank_col: Color = Color(0.38, 1.0, 0.8, 1.0) if is_new else (Color(1.0, 0.86, 0.3, 1.0) if rank == 1 else Color(0.76, 0.84, 0.94, 0.92))
	var name_col: Color = Color(1.0, 0.96, 0.64, 1.0) if is_new else Color(0.95, 0.98, 1.0, 1.0)

	hbox.add_child(_make_cell("#%02d" % rank, 54.0, HORIZONTAL_ALIGNMENT_LEFT, rank_col, 19))
	hbox.add_child(_make_cell(str(entry.get("name", "AEGIS")), 0.0, HORIZONTAL_ALIGNMENT_LEFT, name_col, 19, true))
	hbox.add_child(_make_cell("W%d" % int(entry.get("wave", 1)), 66.0, HORIZONTAL_ALIGNMENT_CENTER, Color(0.55, 0.88, 1.0, 0.95), 18))
	hbox.add_child(_make_cell("%d" % int(entry.get("headshots", 0)), 62.0, HORIZONTAL_ALIGNMENT_CENTER, Color(0.96, 0.72, 0.42, 0.95), 18))
	hbox.add_child(_make_cell("%d" % int(entry.get("score", 0)), 118.0, HORIZONTAL_ALIGNMENT_RIGHT, Color(1.0, 0.9, 0.42, 1.0) if (rank == 1 or is_new) else Color(0.95, 0.98, 1.0, 1.0), 20))

	return panel


func _make_cell(
	text_val: String,
	min_width: float,
	align: HorizontalAlignment,
	color_val: Color,
	font_size: int,
	expand: bool = false
) -> Label:
	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = text_val
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color_val)
	if expand:
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
	else:
		lbl.custom_minimum_size = Vector2(min_width, 0.0)
	return lbl
