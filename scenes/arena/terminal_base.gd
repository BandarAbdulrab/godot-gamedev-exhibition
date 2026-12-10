class_name TerminalBase
extends Node3D
## Reusable glowing 3D sci-fi economy kiosk for BREACHPOINT: SAIZU (Milestone 4).
## Uses a Layer 5 (`Interactable`) proximity Area3D, dynamic Gamepad `[X]` / Keyboard `[E]`
## prompts via Events, diegetic 3D status display, non-shadow status OmniLight3D,
## and `ui_buy.mp3` / `weapon_click.mp3` purchase audio feedback.

enum TerminalMode {
	ARMORY_WALL_BUY,
	AMMO_CRATE,
	OVERCLOCK_PERK,
}

@export_group("Terminal Configuration")
@export var terminal_mode: TerminalMode = TerminalMode.ARMORY_WALL_BUY
@export var terminal_title: String = "ARMORY WALL-BUY"
@export var accent_color: Color = Color(0.18, 0.86, 1.0, 1.0)
@export var denied_color: Color = Color(1.0, 0.22, 0.18, 1.0)
@export var success_color: Color = Color(0.35, 1.0, 0.65, 1.0)

@export_group("Economy Prices (0 = Use GameState Default)")
@export_range(0, 3000, 50) var rifle_price_override: int = 0
@export_range(0, 4000, 50) var shotgun_price_override: int = 0
@export_range(0, 1500, 25) var ammo_price_override: int = 0
@export_range(0, 2500, 50) var perk_price_override: int = 0

@export_group("Lighting & Feedback")
@export_range(0.5, 8.0, 0.1) var status_light_base_energy: float = 2.6
@export_range(0.0, 2.0, 0.05) var status_light_pulse_amp: float = 0.45
@export_range(0.5, 6.0, 0.1) var status_light_pulse_speed: float = 2.4
@export var buy_sfx: AudioStream = preload("res://assets/audio/sfx/ui_buy.mp3")
@export var deny_sfx: AudioStream = preload("res://assets/audio/sfx/weapon_click.mp3")

const PERK_ORDER: Array[StringName] = [
	&"rapid_reload",
	&"overdrive_speed",
	&"armor_plating",
]

static var _active_terminal: TerminalBase = null

@onready var interaction_zone: Area3D = $InteractionZone
@onready var status_light: OmniLight3D = $Visuals/StatusLight
@onready var title_label: Label3D = $Visuals/TitleLabel3D
@onready var item_label: Label3D = $Visuals/ItemLabel3D
@onready var price_label: Label3D = $Visuals/PriceLabel3D
@onready var sub_status_label: Label3D = $Visuals/SubStatusLabel3D
@onready var sfx_buy: AudioStreamPlayer = $SfxBuy
@onready var sfx_deny: AudioStreamPlayer = $SfxDeny

var _player_in_range: PlayerController = null
var _accent_material: StandardMaterial3D = null
var _pulse_time: float = 0.0
var _flash_timer: float = 0.0
var _flash_color: Color = Color.WHITE
var _interact_cooldown: float = 0.0


func _ready() -> void:
	_setup_visual_materials()
	_setup_audio()

	if interaction_zone != null:
		interaction_zone.body_entered.connect(_on_body_entered)
		interaction_zone.body_exited.connect(_on_body_exited)

	Events.points_changed.connect(_on_economy_or_state_changed)
	Events.weapon_switched.connect(_on_weapon_switched)
	Events.weapon_ammo_changed.connect(_on_weapon_ammo_changed)
	Events.weapon_unlocked.connect(_on_weapon_unlocked)
	Events.weapon_loadout_changed.connect(_on_weapon_loadout_changed)
	Events.perk_acquired.connect(_on_perk_acquired)
	Events.input_device_changed.connect(_on_input_device_changed)
	Events.player_died.connect(_on_player_died)
	Events.run_state_reset.connect(_on_run_state_reset)

	call_deferred("_refresh_diegetic_display")


func _exit_tree() -> void:
	if _active_terminal == self:
		_active_terminal = null
		if Events != null:
			Events.interaction_prompt_changed.emit(false, "", false)

	if Events != null:
		if Events.points_changed.is_connected(_on_economy_or_state_changed):
			Events.points_changed.disconnect(_on_economy_or_state_changed)
		if Events.weapon_switched.is_connected(_on_weapon_switched):
			Events.weapon_switched.disconnect(_on_weapon_switched)
		if Events.weapon_ammo_changed.is_connected(_on_weapon_ammo_changed):
			Events.weapon_ammo_changed.disconnect(_on_weapon_ammo_changed)
		if Events.weapon_unlocked.is_connected(_on_weapon_unlocked):
			Events.weapon_unlocked.disconnect(_on_weapon_unlocked)
		if Events.weapon_loadout_changed.is_connected(_on_weapon_loadout_changed):
			Events.weapon_loadout_changed.disconnect(_on_weapon_loadout_changed)
		if Events.perk_acquired.is_connected(_on_perk_acquired):
			Events.perk_acquired.disconnect(_on_perk_acquired)
		if Events.input_device_changed.is_connected(_on_input_device_changed):
			Events.input_device_changed.disconnect(_on_input_device_changed)
		if Events.player_died.is_connected(_on_player_died):
			Events.player_died.disconnect(_on_player_died)
		if Events.run_state_reset.is_connected(_on_run_state_reset):
			Events.run_state_reset.disconnect(_on_run_state_reset)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _interact_cooldown > 0.0:
		_interact_cooldown = maxf(0.0, _interact_cooldown - delta)

	var current_col: Color = accent_color
	var energy: float = status_light_base_energy + sin(_pulse_time * status_light_pulse_speed) * status_light_pulse_amp
	var emissive_mult: float = 2.8 + sin(_pulse_time * status_light_pulse_speed) * 0.45

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		var t: float = clampf(_flash_timer / 0.32, 0.0, 1.0)
		current_col = accent_color.lerp(_flash_color, t)
		energy += t * 3.2
		emissive_mult += t * 3.0

	if status_light != null:
		status_light.light_color = current_col
		status_light.light_energy = energy

	if _accent_material != null:
		_accent_material.albedo_color = current_col
		_accent_material.emission = current_col
		_accent_material.emission_energy_multiplier = emissive_mult


func _unhandled_input(event: InputEvent) -> void:
	if _player_in_range == null or _active_terminal != self:
		return
	if GameState.is_player_dead or _interact_cooldown > 0.0:
		return

	if event.is_action_pressed("interact"):
		GameState.mark_interact_consumed()
		get_viewport().set_input_as_handled()
		_attempt_purchase()


func _setup_visual_materials() -> void:
	_accent_material = StandardMaterial3D.new()
	_accent_material.albedo_color = accent_color
	_accent_material.roughness = 0.25
	_accent_material.emission_enabled = true
	_accent_material.emission = accent_color
	_accent_material.emission_energy_multiplier = 3.0

	var strip_names: Array[String] = [
		"Visuals/AccentStripTop",
		"Visuals/AccentStripLeft",
		"Visuals/AccentStripRight",
		"Visuals/ConsoleLightStrip",
	]
	for path_str: String in strip_names:
		var mesh_inst: MeshInstance3D = get_node_or_null(path_str) as MeshInstance3D
		if mesh_inst != null:
			mesh_inst.set_surface_override_material(0, _accent_material)

	if status_light != null:
		status_light.shadow_enabled = false
		status_light.light_color = accent_color
		status_light.light_energy = status_light_base_energy

	if title_label != null:
		title_label.text = terminal_title
		title_label.modulate = accent_color


func _setup_audio() -> void:
	if sfx_buy != null and buy_sfx != null:
		sfx_buy.stream = buy_sfx
	if sfx_deny != null and deny_sfx != null:
		sfx_deny.stream = deny_sfx


func _get_rifle_cost() -> int:
	return rifle_price_override if rifle_price_override > 0 else GameState.rifle_cost


func _get_shotgun_cost() -> int:
	return shotgun_price_override if shotgun_price_override > 0 else GameState.shotgun_cost


func _get_ammo_cost() -> int:
	return ammo_price_override if ammo_price_override > 0 else GameState.ammo_refill_cost


func _get_perk_cost() -> int:
	return perk_price_override if perk_price_override > 0 else GameState.perk_cost


func _get_active_weapon_manager() -> WeaponManager:
	if _player_in_range != null and is_instance_valid(_player_in_range):
		return _player_in_range.weapon_manager
	if not is_inside_tree():
		return null
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var players: Array[Node] = tree.get_nodes_in_group("player")
	if not players.is_empty() and players[0] is PlayerController:
		return (players[0] as PlayerController).weapon_manager
	return null


func _get_next_unowned_perk() -> StringName:
	for perk_id: StringName in PERK_ORDER:
		if not GameState.has_perk(perk_id):
			return perk_id
	return &""


func _evaluate_offer() -> Dictionary:
	var key_hint: String = "[X]" if GameState.is_using_gamepad else "[E]"
	var wm: WeaponManager = _get_active_weapon_manager()

	match terminal_mode:
		TerminalMode.ARMORY_WALL_BUY:
			var has_rifle: bool = wm != null and wm.is_weapon_unlocked(1)
			var has_shotgun: bool = wm != null and wm.is_weapon_unlocked(2)

			if not has_rifle:
				var cost: int = _get_rifle_cost()
				var affordable: bool = GameState.can_afford(cost)
				var prompt: String = (
					"%s Buy VX-47 Carbine — %d PTS" % [key_hint, cost]
					if affordable
					else "NEED %d PTS — VX-47 Carbine" % cost
				)
				return {
					"actionable": true,
					"action": &"buy_rifle",
					"cost": cost,
					"can_afford": affordable,
					"prompt_text": prompt,
					"screen_item": "VX-47 CARBINE",
					"screen_price": "%d PTS" % cost,
					"screen_sub": "AUTO RIFLE  //  SLOT 2",
				}
			elif not has_shotgun:
				var cost: int = _get_shotgun_cost()
				var affordable: bool = GameState.can_afford(cost)
				var prompt: String = (
					"%s Buy Breacher-12 Shotgun — %d PTS" % [key_hint, cost]
					if affordable
					else "NEED %d PTS — Breacher-12 Shotgun" % cost
				)
				return {
					"actionable": true,
					"action": &"buy_shotgun",
					"cost": cost,
					"can_afford": affordable,
					"prompt_text": prompt,
					"screen_item": "BREACHER-12",
					"screen_price": "%d PTS" % cost,
					"screen_sub": "TACTICAL SHOTGUN  //  SLOT 3",
				}
			else:
				return {
					"actionable": false,
					"action": &"none",
					"cost": 0,
					"can_afford": true,
					"prompt_text": "ALL WEAPONS OWNED",
					"screen_item": "ARSENAL COMPLETE",
					"screen_price": "ALL OWNED",
					"screen_sub": "USE AMMO CRATE TO RESUPPLY",
				}

		TerminalMode.AMMO_CRATE:
			var weapon_name: String = "ACTIVE WEAPON"
			var is_full: bool = false
			if wm != null and wm.get_current_weapon() != null:
				weapon_name = wm.get_current_weapon().weapon_name
				is_full = wm.is_current_weapon_ammo_full()

			var cost: int = _get_ammo_cost()
			if is_full:
				return {
					"actionable": false,
					"action": &"none",
					"cost": 0,
					"can_afford": true,
					"prompt_text": "AMMO FULL — %s" % weapon_name,
					"screen_item": weapon_name,
					"screen_price": "MAX AMMO",
					"screen_sub": "REFILL: %d PTS WHEN NEEDED" % cost,
				}

			var affordable: bool = GameState.can_afford(cost)
			var prompt: String = (
				"%s Refill %s Ammo — %d PTS" % [key_hint, weapon_name, cost]
				if affordable
				else "NEED %d PTS — Refill %s" % [cost, weapon_name]
			)
			return {
				"actionable": true,
				"action": &"refill_ammo",
				"cost": cost,
				"can_afford": affordable,
				"prompt_text": prompt,
				"screen_item": "AMMO RESUPPLY",
				"screen_price": "%d PTS" % cost,
				"screen_sub": "FULL MAG + MAX RESERVE",
			}

		TerminalMode.OVERCLOCK_PERK:
			var next_perk: StringName = _get_next_unowned_perk()
			if next_perk == &"":
				return {
					"actionable": false,
					"action": &"none",
					"cost": 0,
					"can_afford": true,
					"prompt_text": "ALL OVERCLOCKS ACTIVE",
					"screen_item": "MAX OVERCLOCK",
					"screen_price": "3 / 3 ACTIVE",
					"screen_sub": "ALL SYSTEMS ENHANCED",
				}

			var cost: int = _get_perk_cost()
			var perk_name: String = GameState.get_perk_display_name(next_perk)
			var perk_desc: String = GameState.get_perk_short_description(next_perk)
			var affordable: bool = GameState.can_afford(cost)
			var prompt: String = (
				"%s Buy %s (%s) — %d PTS" % [key_hint, perk_name, perk_desc, cost]
				if affordable
				else "NEED %d PTS — %s" % [cost, perk_name]
			)
			return {
				"actionable": true,
				"action": &"buy_perk",
				"perk_id": next_perk,
				"cost": cost,
				"can_afford": affordable,
				"prompt_text": prompt,
				"screen_item": perk_name,
				"screen_price": "%d PTS" % cost,
				"screen_sub": perk_desc.to_upper(),
			}

	return {
		"actionable": false,
		"action": &"none",
		"cost": 0,
		"can_afford": false,
		"prompt_text": "",
		"screen_item": "OFFLINE",
		"screen_price": "---",
		"screen_sub": "",
	}


func _attempt_purchase() -> void:
	_interact_cooldown = 0.22
	var offer: Dictionary = _evaluate_offer()
	var actionable: bool = bool(offer.get("actionable", false))
	var cost: int = int(offer.get("cost", 0))

	if not actionable:
		_play_deny(false)
		return

	if not GameState.can_afford(cost):
		_play_deny(true)
		return

	var wm: WeaponManager = _get_active_weapon_manager()
	var action_name: StringName = offer.get("action", &"none") as StringName
	var purchase_ok: bool = false

	match action_name:
		&"buy_rifle":
			if wm != null and GameState.spend_credits(cost):
				wm.unlock_weapon(1, true)
				purchase_ok = true
		&"buy_shotgun":
			if wm != null and GameState.spend_credits(cost):
				wm.unlock_weapon(2, true)
				purchase_ok = true
		&"refill_ammo":
			if wm != null and GameState.spend_credits(cost):
				wm.refill_current_weapon_ammo()
				purchase_ok = true
		&"buy_perk":
			var perk_id: StringName = offer.get("perk_id", &"") as StringName
			if perk_id != &"" and GameState.spend_credits(cost):
				GameState.grant_perk(perk_id)
				purchase_ok = true

	if purchase_ok:
		_play_success()
		_refresh_diegetic_display()
		_emit_prompt_if_active()
	else:
		_play_deny(true)


func _play_success() -> void:
	_flash_color = success_color
	_flash_timer = 0.32
	if sfx_buy != null and sfx_buy.stream != null:
		sfx_buy.pitch_scale = randf_range(0.97, 1.03)
		sfx_buy.play()


func _play_deny(flash_red: bool) -> void:
	if flash_red:
		_flash_color = denied_color
		_flash_timer = 0.26
	if sfx_deny != null and sfx_deny.stream != null:
		sfx_deny.pitch_scale = randf_range(0.92, 1.02)
		sfx_deny.play()


func _refresh_diegetic_display() -> void:
	if not is_inside_tree():
		return
	var offer: Dictionary = _evaluate_offer()
	if title_label != null:
		title_label.text = terminal_title
	if item_label != null:
		item_label.text = str(offer.get("screen_item", ""))
	if price_label != null:
		price_label.text = str(offer.get("screen_price", ""))
		var affordable: bool = bool(offer.get("can_afford", true))
		var actionable: bool = bool(offer.get("actionable", false))
		if not actionable:
			price_label.modulate = success_color
		elif affordable:
			price_label.modulate = Color(1.0, 0.92, 0.45, 1.0)
		else:
			price_label.modulate = denied_color
	if sub_status_label != null:
		sub_status_label.text = str(offer.get("screen_sub", ""))


func _emit_prompt_if_active() -> void:
	if not is_inside_tree() or _player_in_range == null or _active_terminal != self or GameState.is_player_dead:
		return
	var offer: Dictionary = _evaluate_offer()
	var prompt_text: String = str(offer.get("prompt_text", ""))
	var can_afford: bool = bool(offer.get("can_afford", false))
	Events.interaction_prompt_changed.emit(not prompt_text.is_empty(), prompt_text, can_afford)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		_player_in_range = body as PlayerController
		_active_terminal = self
		_refresh_diegetic_display()
		_emit_prompt_if_active()


func _on_body_exited(body: Node3D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		if _active_terminal == self:
			_active_terminal = null
			Events.interaction_prompt_changed.emit(false, "", false)


func _on_economy_or_state_changed(_new_total: int, _delta: int) -> void:
	_refresh_diegetic_display()
	_emit_prompt_if_active()


func _on_weapon_switched(_weapon_name: String, _slot_index: int, _ammo_in_mag: int, _ammo_reserve: int, _mag_size: int) -> void:
	_refresh_diegetic_display()
	_emit_prompt_if_active()


func _on_weapon_ammo_changed(_ammo_in_mag: int, _ammo_reserve: int, _mag_size: int) -> void:
	if terminal_mode == TerminalMode.AMMO_CRATE:
		_refresh_diegetic_display()
		_emit_prompt_if_active()


func _on_weapon_unlocked(_weapon_index: int, _weapon_name: String) -> void:
	if terminal_mode == TerminalMode.ARMORY_WALL_BUY:
		_refresh_diegetic_display()
		_emit_prompt_if_active()


func _on_weapon_loadout_changed(_unlocked_slots: Array[bool]) -> void:
	if terminal_mode == TerminalMode.ARMORY_WALL_BUY:
		_refresh_diegetic_display()
		_emit_prompt_if_active()


func _on_perk_acquired(_perk_id: StringName, _perk_display_name: String) -> void:
	if terminal_mode == TerminalMode.OVERCLOCK_PERK:
		_refresh_diegetic_display()
		_emit_prompt_if_active()


func _on_input_device_changed(_is_gamepad: bool) -> void:
	_emit_prompt_if_active()


func _on_player_died() -> void:
	if _active_terminal == self:
		_active_terminal = null
		Events.interaction_prompt_changed.emit(false, "", false)


func _on_run_state_reset() -> void:
	call_deferred("_refresh_diegetic_display")
	call_deferred("_emit_prompt_if_active")
