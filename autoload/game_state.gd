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

var credits: int = 0
var score: int = 0
var current_wave: int = 0
var kills: int = 0
var headshots: int = 0
var is_player_dead: bool = false
var is_using_gamepad: bool = false
var active_perks: Dictionary = {}

var _has_active_interactable: bool = false
var _last_interact_consumed_frame: int = -1


func _ready() -> void:
	is_using_gamepad = Input.get_connected_joypads().size() > 0
	_init_perk_dictionary()

	Events.hit_registered.connect(_on_hit_registered)
	Events.target_eliminated.connect(_on_target_eliminated)
	Events.wave_changed.connect(_on_wave_changed)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.player_died.connect(_on_player_died)
	Events.input_device_changed.connect(_on_input_device_changed)
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)

	reset_run()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo and key_ev.keycode == KEY_F11:
			var is_fs: bool = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_WINDOWED if is_fs else DisplayServer.WINDOW_MODE_FULLSCREEN
			)
			get_viewport().set_input_as_handled()


func reset_run() -> void:
	credits = starting_credits
	score = 0
	current_wave = 0
	kills = 0
	headshots = 0
	is_player_dead = false
	_has_active_interactable = false
	_last_interact_consumed_frame = -1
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


func _on_interaction_prompt_changed(visible: bool, _prompt_text: String, _can_afford: bool) -> void:
	_has_active_interactable = visible
