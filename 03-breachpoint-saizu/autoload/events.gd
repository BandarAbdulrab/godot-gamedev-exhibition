extends Node
## Global decoupled signal bus for BREACHPOINT: SAIZU.
## Cross-system communication flows through these signals instead of fragile node paths.

# --- Weapon & Combat Signals ---
signal weapon_switched(weapon_name: String, slot_index: int, ammo_in_mag: int, ammo_reserve: int, mag_size: int)
signal weapon_fired(weapon_name: String, ammo_in_mag: int, ammo_reserve: int, spread_kick: float)
signal weapon_ammo_changed(ammo_in_mag: int, ammo_reserve: int, mag_size: int)
signal weapon_reload_started(reload_duration: float)
signal weapon_reload_finished(ammo_in_mag: int, ammo_reserve: int)
signal weapon_ads_changed(is_ads: bool, ads_progress: float)
signal weapon_dry_fire()

# --- Hit Feedback & Scoring Signals ---
signal hit_registered(is_headshot: bool, is_kill: bool, damage: float, world_position: Vector3)
signal target_eliminated(is_headshot: bool, points_awarded: int, world_position: Vector3)

# --- Aim Assist / HUD Feedback ---
signal aim_assist_target_changed(has_target: bool, is_head_aligned: bool)
signal crosshair_spread_updated(spread_pixels: float)
signal input_device_changed(is_gamepad: bool)

# --- Player Health & Economy / Wave Signals (M3-M5) ---
signal player_health_changed(current_hp: float, max_hp: float)
signal player_damaged(amount: float)
signal player_died()
signal points_changed(new_total: int, delta: int)
signal score_popup_requested(points: int, label_text: String, is_special: bool, world_position: Vector3)
signal wave_changed(wave_number: int)
signal wave_cleared(wave_number: int, bonus_points: int)
signal wave_status_updated(wave_number: int, enemies_remaining: int, is_intermission: bool, intermission_seconds: float, is_boss_wave: bool)
signal interaction_prompt_changed(visible: bool, prompt_text: String, can_afford: bool)
signal perk_acquired(perk_id: StringName, perk_display_name: String)
signal weapon_unlocked(weapon_index: int, weapon_name: String)
signal weapon_loadout_changed(unlocked_slots: Array[bool])
signal run_state_reset()

# --- Exhibition Booth, Leaderboard & Settings Signals (M5) ---
signal leaderboard_updated(entries: Array[Dictionary])
signal leaderboard_record_broken(new_rank: int, beaten_name: String, beaten_score: int, is_number_one: bool)
signal game_state_changed(state_name: StringName)
signal sensitivity_settings_changed(gamepad_sensitivity: float, mouse_sensitivity: float)
signal ui_sfx_requested(sfx_name: StringName)
