class_name TitleScreen
extends CanvasLayer
## Exhibition Booth Title Screen for BREACHPOINT: SAIZU (Milestone 5).
## Overlays the live Attract Mode 3D arena camera with UIN Saizu branding,
## live Top 10 Leaderboard, visual Controller Guide, and instant Gamepad A/Start launch.

signal play_requested()
signal range_requested()
signal quit_requested()

@export_group("Exhibition Polish")
@export_range(0.05, 0.8, 0.05) var open_input_guard_seconds: float = 0.25
@export_range(0.5, 5.0, 0.1) var cta_pulse_speed: float = 2.6

@onready var root_control: Control = $Root
@onready var play_button: Button = $Root/MainMargin/MainHBox/LeftColumn/ActionButtons/PlayButton
@onready var range_button: Button = $Root/MainMargin/MainHBox/LeftColumn/ActionButtons/RangeButton
@onready var quit_button: Button = $Root/MainMargin/MainHBox/LeftColumn/ActionButtons/QuitButton
@onready var leaderboard_rows: VBoxContainer = $Root/MainMargin/MainHBox/RightColumn/LeaderboardCard/CardMargin/CardVBox/RowsContainer
@onready var empty_board_label: Label = $Root/MainMargin/MainHBox/RightColumn/LeaderboardCard/CardMargin/CardVBox/EmptyBoardLabel
@onready var controller_guide_label: Label = $Root/FooterBar/FooterMargin/FooterHBox/ControllerGuideLabel

var _input_guard_timer: float = 0.0
var _pulse_time: float = 0.0
var _play_focus_style: StyleBoxFlat = null
var _suppress_focus_sfx: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	if play_button != null:
		play_button.pressed.connect(_on_play_pressed)
		play_button.focus_entered.connect(_on_button_focused)
		var focus_box: StyleBox = play_button.get_theme_stylebox("focus")
		if focus_box is StyleBoxFlat:
			_play_focus_style = (focus_box as StyleBoxFlat).duplicate() as StyleBoxFlat
			play_button.add_theme_stylebox_override("focus", _play_focus_style)

	if range_button != null:
		range_button.pressed.connect(_on_range_pressed)
		range_button.focus_entered.connect(_on_button_focused)

	if quit_button != null:
		quit_button.pressed.connect(_on_quit_pressed)
		quit_button.focus_entered.connect(_on_button_focused)

	if play_button != null and range_button != null and quit_button != null:
		play_button.focus_neighbor_top = play_button.get_path_to(quit_button)
		play_button.focus_neighbor_bottom = play_button.get_path_to(range_button)
		range_button.focus_neighbor_top = range_button.get_path_to(play_button)
		range_button.focus_neighbor_bottom = range_button.get_path_to(quit_button)
		quit_button.focus_neighbor_top = quit_button.get_path_to(range_button)
		quit_button.focus_neighbor_bottom = quit_button.get_path_to(play_button)
	elif play_button != null and range_button != null:
		play_button.focus_neighbor_bottom = play_button.get_path_to(range_button)
		play_button.focus_neighbor_top = play_button.get_path_to(range_button)
		range_button.focus_neighbor_top = range_button.get_path_to(play_button)
		range_button.focus_neighbor_bottom = range_button.get_path_to(play_button)

	Events.leaderboard_updated.connect(_on_leaderboard_updated)
	Events.input_device_changed.connect(_on_input_device_changed)

	_refresh_leaderboard(LeaderboardManager.get_top_entries())
	_update_input_hints(GameState.is_using_gamepad)


func _exit_tree() -> void:
	if Events != null:
		if Events.leaderboard_updated.is_connected(_on_leaderboard_updated):
			Events.leaderboard_updated.disconnect(_on_leaderboard_updated)
		if Events.input_device_changed.is_connected(_on_input_device_changed):
			Events.input_device_changed.disconnect(_on_input_device_changed)


func open_screen() -> void:
	visible = true
	_input_guard_timer = open_input_guard_seconds
	_refresh_leaderboard(LeaderboardManager.get_top_entries())
	_update_input_hints(GameState.is_using_gamepad)
	_focus_primary_button()
	call_deferred("_focus_primary_button")


func close_screen() -> void:
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	if _input_guard_timer > 0.0:
		_input_guard_timer = maxf(0.0, _input_guard_timer - delta)

	_pulse_time += delta * cta_pulse_speed
	if _play_focus_style != null and play_button != null and play_button.has_focus():
		var glow: float = 0.72 + 0.28 * sin(_pulse_time)
		_play_focus_style.border_color = Color(0.24, 0.94, 0.86, glow)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or _input_guard_timer > 0.0:
		return

	# Allow instant booth launch with Gamepad Start button, and handle A/Accept cleanly
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_START:
			get_viewport().set_input_as_handled()
			_on_play_pressed()
			return

	# If focus was ever lost (e.g. clicking background), restore focus cleanly on directional/A input
	if get_viewport().gui_get_focus_owner() == null:
		if event.is_action_pressed("ui_accept"):
			_focus_primary_button()
			get_viewport().set_input_as_handled()
			_on_play_pressed()
			return
		if event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
			_focus_primary_button()
			get_viewport().set_input_as_handled()


func _focus_primary_button() -> void:
	if play_button == null:
		return
	_suppress_focus_sfx = true
	play_button.grab_focus()
	_suppress_focus_sfx = false


func _on_button_focused() -> void:
	if not visible or _suppress_focus_sfx:
		return
	Events.ui_sfx_requested.emit(&"focus")


func _on_play_pressed() -> void:
	if not visible or _input_guard_timer > 0.0:
		return
	Events.ui_sfx_requested.emit(&"confirm")
	play_requested.emit()


func _on_range_pressed() -> void:
	if not visible or _input_guard_timer > 0.0:
		return
	Events.ui_sfx_requested.emit(&"confirm")
	range_requested.emit()


func _on_quit_pressed() -> void:
	if not visible or _input_guard_timer > 0.0:
		return
	Events.ui_sfx_requested.emit(&"back")
	quit_requested.emit()


func _on_leaderboard_updated(entries: Array[Dictionary]) -> void:
	_refresh_leaderboard(entries)


func _on_input_device_changed(is_gamepad: bool) -> void:
	_update_input_hints(is_gamepad)


func _update_input_hints(is_gamepad: bool) -> void:
	if play_button != null:
		play_button.text = (
			"▶   PLAY  —  PRESS [A] OR [START]"
			if is_gamepad
			else "▶   PLAY  —  PRESS [A] / CLICK"
		)
	if controller_guide_label != null:
		if is_gamepad:
			controller_guide_label.text = "[LS] Move   •   [L3] Sprint   •   [RS] Aim   •   [LT] ADS   •   [RT] Fire   •   [X] Reload / Buy   •   [Y] Swap   •   [A] Jump   •   [START] Pause"
		else:
			controller_guide_label.text = "GAMEPAD: [LS] Move • [RS] Aim • [LT/RT] ADS/Fire • [X] Reload/Buy • [Y] Swap   |   KBM: [WASD] • [LMB/RMB] • [R] Reload • [E] Buy • [ESC] Pause"


func _refresh_leaderboard(entries: Array[Dictionary]) -> void:
	if leaderboard_rows == null:
		return

	for child: Node in leaderboard_rows.get_children():
		child.queue_free()

	if empty_board_label != null:
		empty_board_label.visible = entries.is_empty()

	var highlight_id: String = LeaderboardManager.get_last_submitted_entry_id()
	for i: int in range(entries.size()):
		var entry: Dictionary = entries[i]
		var rank: int = i + 1
		var is_recent: bool = not highlight_id.is_empty() and str(entry.get("id", "")) == highlight_id
		leaderboard_rows.add_child(_create_leaderboard_row(rank, entry, is_recent))


func _create_leaderboard_row(rank: int, entry: Dictionary, is_highlighted: bool) -> PanelContainer:
	var row_panel: PanelContainer = PanelContainer.new()
	row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.set_corner_radius_all(5)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0

	if is_highlighted:
		style.bg_color = Color(0.08, 0.28, 0.24, 0.88)
		style.border_color = Color(0.3, 1.0, 0.76, 0.95)
		style.set_border_width_all(2)
	elif rank == 1:
		style.bg_color = Color(0.18, 0.14, 0.04, 0.72)
		style.border_color = Color(1.0, 0.82, 0.24, 0.82)
		style.border_width_left = 3
		style.border_width_top = 1
		style.border_width_right = 1
		style.border_width_bottom = 1
	elif rank == 2:
		style.bg_color = Color(0.1, 0.13, 0.18, 0.68)
		style.border_color = Color(0.76, 0.84, 0.94, 0.55)
		style.border_width_left = 3
	elif rank == 3:
		style.bg_color = Color(0.14, 0.1, 0.08, 0.68)
		style.border_color = Color(0.86, 0.54, 0.28, 0.55)
		style.border_width_left = 3
	else:
		style.bg_color = Color(0.05, 0.08, 0.13, 0.58 if rank % 2 == 0 else 0.44)
		style.border_color = Color(0.2, 0.32, 0.45, 0.25)
		style.border_width_bottom = 1

	row_panel.add_theme_stylebox_override("panel", style)

	var hbox: HBoxContainer = HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	row_panel.add_child(hbox)

	var rank_color: Color = Color(0.74, 0.84, 0.94, 0.9)
	if rank == 1:
		rank_color = Color(1.0, 0.86, 0.28, 1.0)
	elif rank == 2:
		rank_color = Color(0.84, 0.9, 0.98, 1.0)
	elif rank == 3:
		rank_color = Color(0.94, 0.62, 0.34, 1.0)

	hbox.add_child(_make_cell("#%02d" % rank, 54.0, HORIZONTAL_ALIGNMENT_LEFT, rank_color, 19))
	hbox.add_child(_make_cell(str(entry.get("name", "AEGIS")), 0.0, HORIZONTAL_ALIGNMENT_LEFT, Color(0.95, 0.98, 1.0, 1.0), 19, true))
	hbox.add_child(_make_cell("W%d" % int(entry.get("wave", 1)), 68.0, HORIZONTAL_ALIGNMENT_CENTER, Color(0.55, 0.88, 1.0, 0.95), 18))
	hbox.add_child(_make_cell("%d" % int(entry.get("headshots", 0)), 66.0, HORIZONTAL_ALIGNMENT_CENTER, Color(0.96, 0.72, 0.42, 0.95), 18))
	hbox.add_child(_make_cell("%d" % int(entry.get("score", 0)), 118.0, HORIZONTAL_ALIGNMENT_RIGHT, Color(1.0, 0.9, 0.42, 1.0) if rank == 1 else Color(0.94, 0.98, 1.0, 1.0), 20))

	return row_panel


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
