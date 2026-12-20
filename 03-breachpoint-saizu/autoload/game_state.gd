extends Node
## Global run-state, CoD Zombies economy, and Overclock Perk manager for BREACHPOINT: SAIZU (Milestone 4).
## Registered as the `GameState` autoload in project.godot and driven strictly through `Events`.

const PERK_RAPID_RELOAD: StringName = &"rapid_reload"
const PERK_OVERDRIVE_SPEED: StringName = &"overdrive_speed"
const PERK_ARMOR_PLATING: StringName = &"armor_plating"

@export_group("Economy Rewards")
@export_range(0, 2000, 50) var starting_credits: int = 0
@export_range(0, 100, 5) var points_per_hit: int = 10
@export_range(10, 250, 10) var points_body_kill: int = 60
@export_range(20, 400, 10) var points_headshot_kill: int = 100
@export_range(100, 1500, 50) var points_brute_kill: int = 500
@export_range(50, 1000, 25) var points_wave_clear_bonus: int = 250

@export_group("Terminal Costs")
@export_range(100, 3000, 50) var rifle_cost: int = 750
@export_range(200, 4000, 50) var shotgun_cost: int = 1200
@export_range(50, 1500, 25) var ammo_refill_cost: int = 300
@export_range(100, 2500, 50) var perk_cost: int = 600

@export_group("Overclock Perks")
@export_range(0.35, 0.95, 0.02) var rapid_reload_time_multiplier: float = 0.62
@export_range(1.05, 1.6, 0.02) var overdrive_speed_multiplier: float = 1.24
@export_range(20.0, 150.0, 5.0) var armor_plating_bonus_hp: float = 50.0

@export_group("Mid-Game Leaderboard Achievements")
@export var announce_every_rank_pass: bool = false
@export var milestone_ranks_to_announce: PackedInt32Array = PackedInt32Array([10, 5, 3, 2, 1])

var credits: int = 0
var score: int = 0
var current_wave: int = 0
var kills: int = 0
var headshots: int = 0
var is_player_dead: bool = false
var is_using_gamepad: bool = false
var active_perks: Dictionary = {}

# Calibrated M1 defaults preserved; updated live when visitors adjust PauseMenu sensitivity slider
const DEFAULT_GAMEPAD_SENSITIVITY: float = 2.6
const DEFAULT_MOUSE_SENSITIVITY: float = 0.0022
var current_gamepad_sensitivity: float = DEFAULT_GAMEPAD_SENSITIVITY
var current_mouse_sensitivity: float = DEFAULT_MOUSE_SENSITIVITY
var has_custom_sensitivity: bool = false

var _has_active_interactable: bool = false
var _last_interact_consumed_frame: int = -1
var _run_board_snapshot: Array[Dictionary] = []
var _best_announced_rank: int = 99
var _announced_empty_board_record: bool = false
var _screenshot_counter: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_gamepad_ui_bindings()
	is_using_gamepad = Input.get_connected_joypads().size() > 0
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_init_perk_dictionary()

	Events.hit_registered.connect(_on_hit_registered)
	Events.target_eliminated.connect(_on_target_eliminated)
	Events.wave_changed.connect(_on_wave_changed)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.player_died.connect(_on_player_died)
	Events.input_device_changed.connect(_on_input_device_changed)
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)

	reset_run()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.keycode == KEY_F12:
			if key_ev.pressed and not key_ev.echo:
				get_viewport().set_input_as_handled()
				call_deferred("capture_pamphlet_screenshot")
			return
		# Staff hotkeys (F9 Admin, F11 Fullscreen) should never flip visitor Gamepad HUD hints to KBM
		if key_ev.keycode == KEY_F11 or key_ev.keycode == KEY_F9:
			return
		_set_input_device(false)
	elif event is InputEventJoypadButton:
		_set_input_device(true)
	elif event is InputEventJoypadMotion:
		var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if absf(joy_motion.axis_value) > 0.22:
			_set_input_device(true)
	elif event is InputEventMouseButton:
		_set_input_device(false)
	elif event is InputEventMouseMotion:
		var mouse_motion: InputEventMouseMotion = event as InputEventMouseMotion
		if mouse_motion.relative.length_squared() > 4.0:
			_set_input_device(false)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_F11:
			var is_fs: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN
			)
			get_viewport().set_input_as_handled()


func set_look_sensitivity(gamepad_sens: float, mouse_sens: float) -> void:
	current_gamepad_sensitivity = clampf(gamepad_sens, 0.5, 6.0)
	current_mouse_sensitivity = clampf(mouse_sens, 0.0005, 0.01)
	has_custom_sensitivity = true
	Events.sensitivity_settings_changed.emit(current_gamepad_sensitivity, current_mouse_sensitivity)


func get_sensitivity_multiplier() -> float:
	return current_gamepad_sensitivity / DEFAULT_GAMEPAD_SENSITIVITY


func reset_look_sensitivity_to_default() -> void:
	set_look_sensitivity(DEFAULT_GAMEPAD_SENSITIVITY, DEFAULT_MOUSE_SENSITIVITY)
	has_custom_sensitivity = false


func reset_run() -> void:
	credits = starting_credits
	score = 0
	current_wave = 0
	kills = 0
	headshots = 0
	is_player_dead = false
	_has_active_interactable = false
	_last_interact_consumed_frame = -1
	_best_announced_rank = 99
	_announced_empty_board_record = false
	_capture_leaderboard_snapshot()
	_init_perk_dictionary()

	Events.run_state_reset.emit()
	Events.points_changed.emit(credits, 0)
	Events.interaction_prompt_changed.emit(false, "", false)


func add_credits(amount: int, count_toward_score: bool = true) -> void:
	if amount <= 0:
		return
	credits += amount
	if count_toward_score:
		score += amount
		_check_midgame_leaderboard_records()
	Events.points_changed.emit(credits, amount)


func can_afford(cost: int) -> bool:
	return credits >= maxi(cost, 0)


func spend_credits(cost: int) -> bool:
	var safe_cost: int = maxi(cost, 0)
	if credits < safe_cost:
		return false
	credits -= safe_cost
	Events.points_changed.emit(credits, -safe_cost)
	return true


func has_perk(perk_id: StringName) -> bool:
	return bool(active_perks.get(perk_id, false))


func grant_perk(perk_id: StringName) -> bool:
	if has_perk(perk_id):
		return false
	active_perks[perk_id] = true
	Events.perk_acquired.emit(perk_id, get_perk_display_name(perk_id))
	return true


func get_perk_display_name(perk_id: StringName) -> String:
	match perk_id:
		PERK_RAPID_RELOAD:
			return "RAPID RELOAD"
		PERK_OVERDRIVE_SPEED:
			return "OVERDRIVE SPEED"
		PERK_ARMOR_PLATING:
			return "ARMOR PLATING"
		_:
			return String(perk_id).to_upper()


func get_perk_short_description(perk_id: StringName) -> String:
	match perk_id:
		PERK_RAPID_RELOAD:
			return "Faster Reload Speed"
		PERK_OVERDRIVE_SPEED:
			return "Faster Walk & Sprint"
		PERK_ARMOR_PLATING:
			return "+%.0f Max HP" % armor_plating_bonus_hp
		_:
			return ""


func get_reload_time_multiplier() -> float:
	return rapid_reload_time_multiplier if has_perk(PERK_RAPID_RELOAD) else 1.0


func get_move_speed_multiplier() -> float:
	return overdrive_speed_multiplier if has_perk(PERK_OVERDRIVE_SPEED) else 1.0


func get_max_hp_bonus() -> float:
	return armor_plating_bonus_hp if has_perk(PERK_ARMOR_PLATING) else 0.0


func get_active_perk_ids() -> Array[StringName]:
	var owned: Array[StringName] = []
	for perk_id: StringName in [PERK_RAPID_RELOAD, PERK_OVERDRIVE_SPEED, PERK_ARMOR_PLATING]:
		if has_perk(perk_id):
			owned.append(perk_id)
	return owned


func has_active_interactable() -> bool:
	return _has_active_interactable


func mark_interact_consumed() -> void:
	_last_interact_consumed_frame = Engine.get_process_frames()


func was_interact_consumed_this_frame() -> bool:
	return _last_interact_consumed_frame == Engine.get_process_frames()


func _init_perk_dictionary() -> void:
	active_perks = {
		PERK_RAPID_RELOAD: false,
		PERK_OVERDRIVE_SPEED: false,
		PERK_ARMOR_PLATING: false,
	}


func _on_hit_registered(_is_headshot: bool, is_kill: bool, _damage: float, world_position: Vector3) -> void:
	if is_player_dead or points_per_hit <= 0:
		return
	add_credits(points_per_hit, true)
	# Skip spawning a duplicate +10 popup on the exact kill shot so the kill popup stays crisp
	if not is_kill:
		Events.score_popup_requested.emit(points_per_hit, "", false, world_position)


func _on_target_eliminated(is_headshot: bool, points_awarded: int, world_position: Vector3) -> void:
	if is_player_dead:
		return
	kills += 1
	if is_headshot:
		headshots += 1

	var is_brute: bool = points_awarded >= points_brute_kill
	var final_points: int = points_awarded
	var label_text: String = ""
	var is_special: bool = false

	if is_brute:
		final_points = maxi(points_awarded, points_brute_kill)
		label_text = "BRUTE HEADSHOT" if is_headshot else "BRUTE"
		is_special = true
	elif is_headshot:
		final_points = points_headshot_kill
		label_text = "HEADSHOT"
		is_special = true
	else:
		final_points = points_body_kill
		label_text = ""
		is_special = false

	add_credits(final_points, true)
	Events.score_popup_requested.emit(final_points, label_text, is_special, world_position)


func _on_wave_changed(wave_number: int) -> void:
	current_wave = wave_number


func _on_wave_cleared(_wave_number: int, bonus_points: int) -> void:
	if is_player_dead:
		return
	var award: int = bonus_points if bonus_points > 0 else points_wave_clear_bonus
	add_credits(award, true)
	Events.score_popup_requested.emit(award, "WAVE CLEAR", true, Vector3.ZERO)


func _on_player_died() -> void:
	is_player_dead = true


func _on_input_device_changed(is_gamepad: bool) -> void:
	is_using_gamepad = is_gamepad


func _set_input_device(is_gamepad: bool) -> void:
	if is_using_gamepad != is_gamepad:
		is_using_gamepad = is_gamepad
		Events.input_device_changed.emit(is_gamepad)


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if connected:
		_set_input_device(true)


func _ensure_gamepad_ui_bindings() -> void:
	# Guarantee Xbox/PlayStation A (Cross) & B (Circle) always drive UI buttons/menus
	_ensure_joy_button_in_action(&"ui_accept", JOY_BUTTON_A)
	_ensure_joy_button_in_action(&"ui_cancel", JOY_BUTTON_B)


func _ensure_joy_button_in_action(action_name: StringName, button_idx: JoyButton) -> void:
	if not InputMap.has_action(action_name):
		return
	for existing: InputEvent in InputMap.action_get_events(action_name):
		if existing is InputEventJoypadButton:
			if (existing as InputEventJoypadButton).button_index == button_idx:
				return
	var ev: InputEventJoypadButton = InputEventJoypadButton.new()
	ev.button_index = button_idx
	InputMap.action_add_event(action_name, ev)


func sync_leaderboard_snapshot_after_admin_reset() -> void:
	_best_announced_rank = 99
	_announced_empty_board_record = false
	_capture_leaderboard_snapshot()


func capture_pamphlet_screenshot() -> String:
	## Zero-overhead F12 lossless PNG capture helper for Day 6-7 pamphlet screenshots.
	## Saves to `docs/screenshots/` in the Godot Editor, or `user://screenshots/` in exported `.exe`.
	var viewport: Viewport = get_viewport()
	if viewport == null or viewport.get_texture() == null:
		return ""

	var img: Image = viewport.get_texture().get_image()
	if img == null or img.is_empty():
		return ""

	var target_dir_virtual: String = "res://docs/screenshots" if OS.has_feature("editor") else "user://screenshots"
	var target_dir_abs: String = ProjectSettings.globalize_path(target_dir_virtual)
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(target_dir_abs)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		push_warning("GameState: Could not create screenshot folder %s (error %d)." % [target_dir_abs, mk_err])
		return ""

	_screenshot_counter += 1
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var filename: String = "saizu_%s_%02d.png" % [stamp, _screenshot_counter]
	var full_path: String = target_dir_abs.path_join(filename)

	var save_err: Error = img.save_png(full_path)
	if save_err != OK:
		push_warning("GameState: Failed to save screenshot %s (error %d)." % [full_path, save_err])
		return ""

	print("BREACHPOINT: SAIZU — Saved %dx%d screenshot -> %s" % [img.get_width(), img.get_height(), full_path])
	Events.ui_sfx_requested.emit(&"focus")
	return full_path


func _capture_leaderboard_snapshot() -> void:
	_run_board_snapshot.clear()
	var lb: Node = get_node_or_null("/root/LeaderboardManager")
	if lb != null and lb.has_method("get_top_entries"):
		var raw_entries: Variant = lb.call("get_top_entries")
		if raw_entries is Array:
			for item: Variant in (raw_entries as Array):
				if item is Dictionary:
					_run_board_snapshot.append((item as Dictionary).duplicate(true))


func _check_midgame_leaderboard_records() -> void:
	if is_player_dead or score <= 0:
		return

	# If board was wiped empty before opening the booth, celebrate the first record once
	if _run_board_snapshot.is_empty():
		if not _announced_empty_board_record and score >= 100:
			_announced_empty_board_record = true
			_best_announced_rank = 1
			Events.leaderboard_record_broken.emit(1, "", 0, true)
		return

	# Determine the highest rank (1 = #1) the player has strictly beaten in the snapshot
	var beaten_index: int = -1
	for i: int in range(_run_board_snapshot.size()):
		var entry_score: int = int(_run_board_snapshot[i].get("score", 0))
		if score > entry_score:
			beaten_index = i
			break

	if beaten_index == -1:
		return

	var new_rank: int = beaten_index + 1
	if new_rank >= _best_announced_rank:
		return

	# Decide whether this rank jump should pop a subtle mid-game achievement toast
	var should_announce: bool = announce_every_rank_pass
	if not should_announce:
		# Announce if we crossed into or past any milestone rank (e.g. #10, #5, #3, #2, #1)
		for milestone_rank: int in milestone_ranks_to_announce:
			if new_rank <= milestone_rank and _best_announced_rank > milestone_rank:
				should_announce = true
				break
		# Also announce entering the board when board has fewer than 10 entries
		if not should_announce and _best_announced_rank == 99 and new_rank <= _run_board_snapshot.size():
			should_announce = true

	if not should_announce:
		return

	_best_announced_rank = new_rank
	var beaten_entry: Dictionary = _run_board_snapshot[beaten_index]
	var beaten_name: String = str(beaten_entry.get("name", "AGENT"))
	var beaten_score: int = int(beaten_entry.get("score", 0))
	Events.leaderboard_record_broken.emit(new_rank, beaten_name, beaten_score, new_rank == 1)


func _on_interaction_prompt_changed(visible: bool, _prompt_text: String, _can_afford: bool) -> void:
	_has_active_interactable = visible
