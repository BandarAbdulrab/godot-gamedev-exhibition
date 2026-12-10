class_name HUDController
extends CanvasLayer
## Tactical FPS HUD for BREACHPOINT: SAIZU (M1 + M3 + M4).
## Driven strictly by Events autoload signals (zero hardcoded player/weapon node paths).

@export_group("Crosshair")
@export var normal_color: Color = Color(0.95, 0.98, 1.0, 0.9)
@export var target_lock_color: Color = Color(1.0, 0.42, 0.28, 0.95)
@export var head_lock_color: Color = Color(1.0, 0.82, 0.18, 1.0)
@export var body_hit_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var headshot_hit_color: Color = Color(1.0, 0.25, 0.22, 1.0)
@export_range(0.05, 0.4, 0.01) var hitmarker_duration: float = 0.16
@export_range(-12.0, 12.0, 0.5) var player_hurt_volume_db: float = 4.0

@export_group("Health Vignette & Audio")
@export_range(0.2, 0.8, 0.02) var low_health_threshold: float = 0.55
@export_range(1.0, 10.0, 0.25) var low_health_pulse_speed: float = 4.5
@export var low_health_heartbeat_sfx: AudioStream

@export_group("Economy & Wave Banner")
@export var prompt_affordable_color: Color = Color(0.24, 0.94, 0.78, 1.0)
@export var prompt_unaffordable_color: Color = Color(1.0, 0.28, 0.24, 1.0)
@export var banner_normal_color: Color = Color(0.24, 0.86, 1.0, 1.0)
@export var banner_boss_color: Color = Color(1.0, 0.24, 0.2, 1.0)
@export var banner_clear_color: Color = Color(0.28, 1.0, 0.64, 1.0)
@export_range(1.5, 5.0, 0.1) var wave_banner_hold_time: float = 2.6

@onready var damage_vignette: ColorRect = $DamageVignette
@onready var crosshair_control: Control = $CrosshairCanvas
@onready var score_popup_layer: Control = $ScorePopupLayer
@onready var headshot_banner: Label = $HeadshotLabel

@onready var wave_banner_panel: PanelContainer = $WaveBannerPanel
@onready var wave_banner_title: Label = $WaveBannerPanel/MarginContainer/VBox/WaveBannerTitle
@onready var wave_banner_subtitle: Label = $WaveBannerPanel/MarginContainer/VBox/WaveBannerSubtitle

@onready var telemetry_label: Label = $TopLeftPanel/MarginContainer/TelemetryLabel
@onready var credits_value_label: Label = $TopRightEconomyPanel/MarginContainer/VBox/CreditsValueLabel
@onready var score_kills_label: Label = $TopRightEconomyPanel/MarginContainer/VBox/ScoreKillsLabel
@onready var perk_badges_row: HBoxContainer = $TopRightEconomyPanel/MarginContainer/VBox/PerkBadgesRow
@onready var achievement_toast_panel: PanelContainer = $AchievementToastPanel
@onready var achievement_title_label: Label = $AchievementToastPanel/MarginContainer/VBox/AchievementTitleLabel
@onready var achievement_sub_label: Label = $AchievementToastPanel/MarginContainer/VBox/AchievementSubLabel

@onready var interaction_prompt_panel: PanelContainer = $InteractionPromptPanel
@onready var interaction_prompt_label: Label = $InteractionPromptPanel/MarginContainer/InteractionPromptLabel

@onready var vitals_label: Label = $BottomLeftHealthPanel/MarginContainer/VBox/HeaderRow/VitalsLabel
@onready var health_value_label: Label = $BottomLeftHealthPanel/MarginContainer/VBox/HeaderRow/HealthValueLabel
@onready var health_bar: ProgressBar = $BottomLeftHealthPanel/MarginContainer/VBox/HealthBar

@onready var weapon_name_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/WeaponNameLabel
@onready var ammo_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/AmmoLabel
@onready var reload_bar: ProgressBar = $BottomRightPanel/MarginContainer/VBoxContainer/ReloadBar
@onready var slot_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/SlotLabel
@onready var controls_label: Label = $BottomLeftControls

const PLAYER_HURT_SFX: AudioStream = preload("res://assets/audio/sfx/player_hurt.mp3")

var _spread_px: float = 16.0
var _display_spread_px: float = 16.0
var _is_ads: bool = false
var _has_assist_target: bool = false
var _is_head_aligned: bool = false
var _hitmarker_timer: float = 0.0
var _hitmarker_is_headshot: bool = false
var _hitmarker_is_kill: bool = false
var _reload_total: float = 1.0
var _reload_remaining: float = 0.0
var _is_reloading: bool = false
var _is_gamepad: bool = false
var _last_hit_text: String = "NONE"

var _wave_active: bool = false
var _wave_number: int = 0
var _wave_enemies_remaining: int = 0
var _wave_is_intermission: bool = false
var _wave_intermission_secs: float = 0.0
var _wave_is_boss: bool = false

var _current_hp: float = 100.0
var _max_hp: float = 100.0
var _prev_hp: float = 100.0
var _is_regenerating: bool = false
var _last_damage_flash_timer: float = 0.0
var _last_damage_taken: float = 0.0
var _vignette_flash: float = 0.0
var _vignette_pulse_time: float = 0.0
var _vignette_material: ShaderMaterial = null
var _hp_fill_style: StyleBoxFlat = null
var _prompt_style: StyleBoxFlat = null
var _banner_style: StyleBoxFlat = null
var _achievement_style: StyleBoxFlat = null

var _current_slot_index: int = 0
var _unlocked_slots: Array[bool] = [true, true, true]
var _popup_lane_index: int = 0
var _banner_tween: Tween = null
var _credits_tween: Tween = null
var _achievement_tween: Tween = null

var _sfx_player_hurt: AudioStreamPlayer = null
var _sfx_heartbeat: AudioStreamPlayer = null
var _heartbeat_timer: float = 0.0


func _ready() -> void:
	reload_bar.visible = false
	headshot_banner.visible = false
	wave_banner_panel.visible = false
	interaction_prompt_panel.visible = false
	if achievement_toast_panel != null:
		achievement_toast_panel.visible = false
		var a_box: StyleBox = achievement_toast_panel.get_theme_stylebox("panel")
		if a_box is StyleBoxFlat:
			_achievement_style = (a_box as StyleBoxFlat).duplicate() as StyleBoxFlat
			achievement_toast_panel.add_theme_stylebox_override("panel", _achievement_style)

	_vignette_material = damage_vignette.material as ShaderMaterial
	if health_bar != null:
		var fill_box: StyleBox = health_bar.get_theme_stylebox("fill")
		if fill_box is StyleBoxFlat:
			_hp_fill_style = (fill_box as StyleBoxFlat).duplicate() as StyleBoxFlat
			health_bar.add_theme_stylebox_override("fill", _hp_fill_style)
	if interaction_prompt_panel != null:
		var p_box: StyleBox = interaction_prompt_panel.get_theme_stylebox("panel")
		if p_box is StyleBoxFlat:
			_prompt_style = (p_box as StyleBoxFlat).duplicate() as StyleBoxFlat
			interaction_prompt_panel.add_theme_stylebox_override("panel", _prompt_style)
	if wave_banner_panel != null:
		var b_box: StyleBox = wave_banner_panel.get_theme_stylebox("panel")
		if b_box is StyleBoxFlat:
			_banner_style = (b_box as StyleBoxFlat).duplicate() as StyleBoxFlat
			wave_banner_panel.add_theme_stylebox_override("panel", _banner_style)

	# M1 / M3 Signals
	Events.weapon_switched.connect(_on_weapon_switched)
	Events.weapon_ammo_changed.connect(_on_weapon_ammo_changed)
	Events.weapon_reload_started.connect(_on_reload_started)
	Events.weapon_reload_finished.connect(_on_reload_finished)
	Events.weapon_ads_changed.connect(_on_ads_changed)
	Events.crosshair_spread_updated.connect(_on_crosshair_spread_updated)
	Events.hit_registered.connect(_on_hit_registered)
	Events.aim_assist_target_changed.connect(_on_aim_assist_target_changed)
	Events.input_device_changed.connect(_on_input_device_changed)
	Events.wave_status_updated.connect(_on_wave_status_updated)
	Events.player_damaged.connect(_on_player_damaged)

	# M4 Economy, Health, Terminal & Wave Banner Signals
	Events.points_changed.connect(_on_points_changed)
	Events.score_popup_requested.connect(_on_score_popup_requested)
	Events.player_health_changed.connect(_on_player_health_changed)
	Events.player_died.connect(_on_player_died)
	Events.interaction_prompt_changed.connect(_on_interaction_prompt_changed)
	Events.perk_acquired.connect(_on_perk_acquired)
	Events.wave_changed.connect(_on_wave_changed)
	Events.wave_cleared.connect(_on_wave_cleared)
	Events.weapon_loadout_changed.connect(_on_weapon_loadout_changed)
	Events.run_state_reset.connect(_on_run_state_reset)
	Events.leaderboard_record_broken.connect(_on_leaderboard_record_broken)

	_sfx_player_hurt = AudioStreamPlayer.new()
	_sfx_player_hurt.name = "SfxPlayerHurt"
	_sfx_player_hurt.stream = PLAYER_HURT_SFX
	_sfx_player_hurt.volume_db = player_hurt_volume_db
	_sfx_player_hurt.max_polyphony = 3
	add_child(_sfx_player_hurt)

	if low_health_heartbeat_sfx != null:
		_sfx_heartbeat = AudioStreamPlayer.new()
		_sfx_heartbeat.name = "SfxHeartbeat"
		_sfx_heartbeat.stream = low_health_heartbeat_sfx
		_sfx_heartbeat.volume_db = -6.0
		add_child(_sfx_heartbeat)

	_is_gamepad = Input.get_connected_joypads().size() > 0
	_update_controls_hint()
	_refresh_economy_panel()
	_rebuild_perk_badges()
	_update_health_ui()
	crosshair_control.draw.connect(_draw_crosshair)


func _exit_tree() -> void:
	if Events == null:
		return
	if Events.weapon_switched.is_connected(_on_weapon_switched):
		Events.weapon_switched.disconnect(_on_weapon_switched)
	if Events.weapon_ammo_changed.is_connected(_on_weapon_ammo_changed):
		Events.weapon_ammo_changed.disconnect(_on_weapon_ammo_changed)
	if Events.weapon_reload_started.is_connected(_on_reload_started):
		Events.weapon_reload_started.disconnect(_on_reload_started)
	if Events.weapon_reload_finished.is_connected(_on_reload_finished):
		Events.weapon_reload_finished.disconnect(_on_reload_finished)
	if Events.weapon_ads_changed.is_connected(_on_ads_changed):
		Events.weapon_ads_changed.disconnect(_on_ads_changed)
	if Events.crosshair_spread_updated.is_connected(_on_crosshair_spread_updated):
		Events.crosshair_spread_updated.disconnect(_on_crosshair_spread_updated)
	if Events.hit_registered.is_connected(_on_hit_registered):
		Events.hit_registered.disconnect(_on_hit_registered)
	if Events.aim_assist_target_changed.is_connected(_on_aim_assist_target_changed):
		Events.aim_assist_target_changed.disconnect(_on_aim_assist_target_changed)
	if Events.input_device_changed.is_connected(_on_input_device_changed):
		Events.input_device_changed.disconnect(_on_input_device_changed)
	if Events.wave_status_updated.is_connected(_on_wave_status_updated):
		Events.wave_status_updated.disconnect(_on_wave_status_updated)
	if Events.player_damaged.is_connected(_on_player_damaged):
		Events.player_damaged.disconnect(_on_player_damaged)
	if Events.points_changed.is_connected(_on_points_changed):
		Events.points_changed.disconnect(_on_points_changed)
	if Events.score_popup_requested.is_connected(_on_score_popup_requested):
		Events.score_popup_requested.disconnect(_on_score_popup_requested)
	if Events.player_health_changed.is_connected(_on_player_health_changed):
		Events.player_health_changed.disconnect(_on_player_health_changed)
	if Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)
	if Events.interaction_prompt_changed.is_connected(_on_interaction_prompt_changed):
		Events.interaction_prompt_changed.disconnect(_on_interaction_prompt_changed)
	if Events.perk_acquired.is_connected(_on_perk_acquired):
		Events.perk_acquired.disconnect(_on_perk_acquired)
	if Events.wave_changed.is_connected(_on_wave_changed):
		Events.wave_changed.disconnect(_on_wave_changed)
	if Events.wave_cleared.is_connected(_on_wave_cleared):
		Events.wave_cleared.disconnect(_on_wave_cleared)
	if Events.weapon_loadout_changed.is_connected(_on_weapon_loadout_changed):
		Events.weapon_loadout_changed.disconnect(_on_weapon_loadout_changed)
	if Events.run_state_reset.is_connected(_on_run_state_reset):
		Events.run_state_reset.disconnect(_on_run_state_reset)
	if Events.leaderboard_record_broken.is_connected(_on_leaderboard_record_broken):
		Events.leaderboard_record_broken.disconnect(_on_leaderboard_record_broken)


func _process(delta: float) -> void:
	_display_spread_px = lerpf(_display_spread_px, _spread_px, clampf(20.0 * delta, 0.0, 1.0))

	if _hitmarker_timer > 0.0:
		_hitmarker_timer = maxf(0.0, _hitmarker_timer - delta)
		if _hitmarker_timer <= 0.0:
			headshot_banner.visible = false

	if _is_reloading:
		_reload_remaining = maxf(0.0, _reload_remaining - delta)
		var pct: float = 1.0 - (_reload_remaining / maxf(_reload_total, 0.05))
		reload_bar.value = clampf(pct * 100.0, 0.0, 100.0)

	if _last_damage_flash_timer > 0.0:
		_last_damage_flash_timer = maxf(0.0, _last_damage_flash_timer - delta)

	_update_damage_vignette(delta)

	var fps: int = Engine.get_frames_per_second()
	var mode_str: String = "GAMEPAD" if _is_gamepad else "MOUSE + KB"
	var assist_str: String = "HEAD LOCK" if _is_head_aligned else ("TARGET LOCK" if _has_assist_target else "READY")
	var header_line: String = "BREACHPOINT: SAIZU — CALIBRATION RANGE" if get_parent() != null and get_parent().name == "TestRange" else "BREACHPOINT: SAIZU — SECTOR LOCKDOWN"
	if _wave_active:
		var boss_tag: String = " [BOSS]" if _wave_is_boss else ""
		if _wave_is_intermission:
			header_line = "BREACHPOINT: SAIZU — WAVE %d%s IN %.1fs" % [_wave_number, boss_tag, _wave_intermission_secs]
		else:
			header_line = "BREACHPOINT: SAIZU — WAVE %d%s  |  HOSTILES: %d" % [_wave_number, boss_tag, _wave_enemies_remaining]
	var hit_status: String = _last_hit_text
	if _last_damage_flash_timer > 0.0:
		hit_status = "MELEE HIT (-%.0f HP)" % _last_damage_taken
	telemetry_label.text = "%s\nFPS: %d  |  INPUT: %s\nAIM ASSIST: %s  |  STATUS: %s" % [
		header_line, fps, mode_str, assist_str, hit_status
	]

	crosshair_control.queue_redraw()


func _draw_crosshair() -> void:
	if GameState.is_player_dead or get_tree().paused:
		return

	var center: Vector2 = crosshair_control.size * 0.5
	var col: Color = normal_color
	if _is_head_aligned:
		col = head_lock_color
	elif _has_assist_target:
		col = target_lock_color

	# Center dot (always crisp, stays visible during ADS)
	crosshair_control.draw_circle(center, 2.2, col)

	# 4 outer crosshair ticks (tighten and fade subtly on full ADS)
	var tick_alpha: float = 0.28 if _is_ads else col.a
	var tick_col: Color = Color(col.r, col.g, col.b, tick_alpha)
	var gap: float = _display_spread_px
	var tick_len: float = 10.0
	var width: float = 2.0

	crosshair_control.draw_line(center + Vector2(0.0, -gap), center + Vector2(0.0, -(gap + tick_len)), tick_col, width)
	crosshair_control.draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + tick_len), tick_col, width)
	crosshair_control.draw_line(center + Vector2(-gap, 0.0), center + Vector2(-(gap + tick_len), 0.0), tick_col, width)
	crosshair_control.draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + tick_len, 0.0), tick_col, width)

	# X-shaped Hitmarker flash
	if _hitmarker_timer > 0.0:
		var t: float = clampf(_hitmarker_timer / maxf(hitmarker_duration, 0.01), 0.0, 1.0)
		var base_hm: Color = headshot_hit_color if (_hitmarker_is_headshot or _hitmarker_is_kill) else body_hit_color
		var hm_col: Color = Color(base_hm.r, base_hm.g, base_hm.b, t)
		var inner: float = 7.0
		var outer: float = 19.0 if _hitmarker_is_headshot else 15.0
		var hm_width: float = 3.2 if _hitmarker_is_headshot else 2.4

		crosshair_control.draw_line(center + Vector2(-outer, -outer), center + Vector2(-inner, -inner), hm_col, hm_width)
		crosshair_control.draw_line(center + Vector2(outer, -outer), center + Vector2(inner, -inner), hm_col, hm_width)
		crosshair_control.draw_line(center + Vector2(-outer, outer), center + Vector2(-inner, inner), hm_col, hm_width)
		crosshair_control.draw_line(center + Vector2(outer, outer), center + Vector2(inner, inner), hm_col, hm_width)


func _update_damage_vignette(delta: float) -> void:
	_vignette_flash = maxf(0.0, _vignette_flash - delta * 2.4)

	var hp_ratio: float = clampf(_current_hp / maxf(_max_hp, 1.0), 0.0, 1.0)
	var low_intensity: float = 0.0

	if hp_ratio < low_health_threshold:
		var severity: float = clampf((low_health_threshold - hp_ratio) / maxf(low_health_threshold, 0.05), 0.0, 1.0)
		var pulse_speed: float = lerpf(low_health_pulse_speed * 0.7, low_health_pulse_speed * 1.45, severity)
		_vignette_pulse_time += delta * pulse_speed
		var pulse: float = 0.72 + 0.28 * sin(_vignette_pulse_time)
		low_intensity = severity * pulse

		if _sfx_heartbeat != null and not GameState.is_player_dead and hp_ratio < 0.35:
			_heartbeat_timer -= delta
			if _heartbeat_timer <= 0.0:
				_heartbeat_timer = lerpf(0.95, 0.55, severity)
				_sfx_heartbeat.play()
	else:
		_vignette_pulse_time = 0.0
		_heartbeat_timer = 0.0

	if GameState.is_player_dead:
		low_intensity = 0.92

	if _vignette_material != null:
		_vignette_material.set_shader_parameter("intensity", low_intensity)
		_vignette_material.set_shader_parameter("flash_amount", _vignette_flash)

	# Pulse low-HP bar subtly when critical
	if _hp_fill_style != null and hp_ratio < 0.32 and not GameState.is_player_dead:
		var pulse_red: float = 0.72 + 0.28 * sin(_vignette_pulse_time * 1.2)
		_hp_fill_style.bg_color = Color(1.0, 0.18 * pulse_red, 0.16 * pulse_red, 1.0)


func _refresh_economy_panel() -> void:
	credits_value_label.text = "%d PTS" % GameState.credits
	score_kills_label.text = "SCORE: %d   |   KILLS: %d" % [GameState.score, GameState.kills]


func _rebuild_perk_badges() -> void:
	for child: Node in perk_badges_row.get_children():
		child.queue_free()

	var owned_perks: Array[StringName] = GameState.get_active_perk_ids()
	for perk_id: StringName in owned_perks:
		var badge: PanelContainer = PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.bg_color = Color(0.06, 0.22, 0.17, 0.9)
		style.border_color = Color(0.26, 1.0, 0.7, 0.92)
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		style.content_margin_left = 8.0
		style.content_margin_right = 8.0
		style.content_margin_top = 3.0
		style.content_margin_bottom = 3.0
		badge.add_theme_stylebox_override("panel", style)

		var lbl: Label = Label.new()
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", Color(0.68, 1.0, 0.86, 1.0))
		match perk_id:
			GameState.PERK_RAPID_RELOAD:
				lbl.text = "RAPID RELOAD"
			GameState.PERK_OVERDRIVE_SPEED:
				lbl.text = "OVERDRIVE"
			GameState.PERK_ARMOR_PLATING:
				lbl.text = "ARMOR +50"
			_:
				lbl.text = GameState.get_perk_display_name(perk_id)

		badge.add_child(lbl)
		perk_badges_row.add_child(badge)


func _update_health_ui() -> void:
	health_bar.max_value = maxf(_max_hp, 1.0)
	health_bar.value = clampf(_current_hp, 0.0, _max_hp)
	var hp_ratio: float = clampf(_current_hp / maxf(_max_hp, 1.0), 0.0, 1.0)

	var regen_tag: String = "  [REGEN]" if _is_regenerating else ""
	vitals_label.text = "AEGIS VITALS%s" % regen_tag
	health_value_label.text = "%.0f / %.0f HP" % [ceilf(_current_hp), _max_hp]

	if _hp_fill_style != null:
		if hp_ratio < 0.32:
			_hp_fill_style.bg_color = Color(1.0, 0.22, 0.18, 1.0)
		elif hp_ratio < low_health_threshold:
			_hp_fill_style.bg_color = Color(1.0, 0.72, 0.22, 1.0)
		elif GameState.has_perk(GameState.PERK_ARMOR_PLATING):
			_hp_fill_style.bg_color = Color(0.28, 0.94, 1.0, 1.0)
		else:
			_hp_fill_style.bg_color = Color(0.22, 0.88, 0.72, 1.0)


func _update_slot_label() -> void:
	var labels: Array[String] = ["PISTOL", "RIFLE", "SHOTGUN"]
	var parts: Array[String] = []
	for i: int in range(labels.size()):
		var unlocked: bool = i < _unlocked_slots.size() and _unlocked_slots[i]
		if not unlocked:
			parts.append("[%d] LOCKED" % (i + 1))
		elif i == _current_slot_index:
			parts.append("▶ [%d] %s" % [i + 1, labels[i]])
		else:
			parts.append("[%d] %s" % [i + 1, labels[i]])
	slot_label.text = "   ".join(parts)


func _spawn_score_popup(points: int, label_text: String, is_special: bool) -> void:
	if not is_inside_tree() or score_popup_layer == null:
		return

	# Cap concurrent floating score popups during intense Wave 8+ multi-kills
	while score_popup_layer.get_child_count() >= 24:
		var oldest_popup: Node = score_popup_layer.get_child(0)
		score_popup_layer.remove_child(oldest_popup)
		oldest_popup.queue_free()

	var lbl: Label = Label.new()
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.text = "+%d %s" % [points, label_text] if not label_text.is_empty() else "+%d" % points

	var font_sz: int = 24 if is_special else (20 if points >= 60 else 16)
	lbl.add_theme_font_size_override("font_size", font_sz)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))

	var col: Color = Color(0.95, 0.98, 1.0, 0.95)
	if label_text.contains("BRUTE"):
		col = Color(1.0, 0.36, 0.24, 1.0)
	elif label_text.contains("HEADSHOT"):
		col = Color(1.0, 0.84, 0.22, 1.0)
	elif label_text.contains("WAVE"):
		col = Color(0.32, 1.0, 0.68, 1.0)
	elif points >= 60:
		col = Color(1.0, 0.94, 0.58, 1.0)
	lbl.add_theme_color_override("font_color", col)

	score_popup_layer.add_child(lbl)

	# Stagger across 4 clean vertical lanes to the right of the crosshair so rapid hits never stack unreadably
	var viewport_size: Vector2 = score_popup_layer.size
	var lane: int = _popup_lane_index % 4
	_popup_lane_index += 1
	var start_pos: Vector2 = Vector2(
		viewport_size.x * 0.5 + 78.0 + float(lane % 2) * 14.0,
		viewport_size.y * 0.5 - 32.0 + float(lane) * 24.0
	)
	lbl.position = start_pos
	lbl.scale = Vector2(1.22, 1.22) if is_special else Vector2(1.06, 1.06)

	var duration: float = 1.05 if is_special else 0.72
	var tween: Tween = lbl.create_tween()
	tween.set_parallel(true)
	tween.tween_property(lbl, "position:y", start_pos.y - (58.0 if is_special else 38.0), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(lbl, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT)
	tween.tween_property(lbl, "modulate:a", 0.0, duration * 0.45).set_delay(duration * 0.55)
	tween.chain().tween_callback(lbl.queue_free)


func _show_wave_banner(title_text: String, subtitle_text: String, accent: Color) -> void:
	if not is_inside_tree():
		return
	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()

	wave_banner_title.text = title_text
	wave_banner_subtitle.text = subtitle_text
	wave_banner_subtitle.add_theme_color_override("font_color", accent)
	if _banner_style != null:
		_banner_style.border_color = accent

	wave_banner_panel.visible = true
	wave_banner_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	wave_banner_panel.position.y = 8.0

	_banner_tween = create_tween()
	_banner_tween.set_parallel(true)
	_banner_tween.tween_property(wave_banner_panel, "modulate:a", 1.0, 0.28).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_property(wave_banner_panel, "position:y", 28.0, 0.32).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_banner_tween.set_parallel(false)
	_banner_tween.tween_interval(wave_banner_hold_time)
	_banner_tween.tween_property(wave_banner_panel, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	_banner_tween.tween_callback(func() -> void: wave_banner_panel.visible = false)


func _get_wave_banner_copy(wave_num: int) -> Dictionary:
	match wave_num:
		1:
			return {
				"title": "WAVE 1 — CONTAINMENT BREACH",
				"subtitle": "NEUTRALIZE HOSTILES TO EARN ENERGY CREDITS",
				"accent": banner_normal_color,
			}
		2:
			return {
				"title": "WAVE 2 — ESCALATION",
				"subtitle": "FASTER CONSTRUCTS DETECTED  //  UPGRADE AT ARMORY BAY",
				"accent": banner_normal_color,
			}
		3:
			return {
				"title": "WAVE 3 — CONTAINMENT FAILING",
				"subtitle": "SPRINTERS INBOUND  //  OVERCLOCK STATION ONLINE",
				"accent": Color(1.0, 0.78, 0.26, 1.0),
			}
		4:
			return {
				"title": "WAVE 4 — SWARM SURGE",
				"subtitle": "HOLD THE COURTYARD PERIMETER",
				"accent": Color(1.0, 0.56, 0.22, 1.0),
			}
		5:
			return {
				"title": "WAVE 5 — ARMORED BRUTE DETECTED",
				"subtitle": "HIGH-THREAT BOSS UNIT  //  AIM FOR THE HEAD (+500 PTS)",
				"accent": banner_boss_color,
			}
		_:
			return {
				"title": "WAVE %d — ENDLESS BREACH" % wave_num,
				"subtitle": "ARMORED BRUTES & SPRINTERS ACTIVE  //  SURVIVE",
				"accent": banner_boss_color,
			}


func _on_weapon_switched(weapon_name: String, slot_index: int, ammo_in_mag: int, ammo_reserve: int, _mag_size: int) -> void:
	_current_slot_index = slot_index
	weapon_name_label.text = weapon_name
	ammo_label.text = "%02d / %03d" % [ammo_in_mag, ammo_reserve]
	_is_reloading = false
	reload_bar.visible = false
	_update_slot_label()


func _on_weapon_loadout_changed(unlocked_slots: Array[bool]) -> void:
	_unlocked_slots.clear()
	_unlocked_slots.assign(unlocked_slots)
	_update_slot_label()


func _on_weapon_ammo_changed(ammo_in_mag: int, ammo_reserve: int, _mag_size: int) -> void:
	ammo_label.text = "%02d / %03d" % [ammo_in_mag, ammo_reserve]


func _on_reload_started(reload_duration: float) -> void:
	_is_reloading = true
	_reload_total = reload_duration
	_reload_remaining = reload_duration
	reload_bar.value = 0.0
	reload_bar.visible = true


func _on_reload_finished(ammo_in_mag: int, ammo_reserve: int) -> void:
	_is_reloading = false
	reload_bar.visible = false
	ammo_label.text = "%02d / %03d" % [ammo_in_mag, ammo_reserve]


func _on_ads_changed(is_ads: bool, _ads_progress: float) -> void:
	_is_ads = is_ads


func _on_crosshair_spread_updated(spread_pixels: float) -> void:
	_spread_px = spread_pixels


func _on_hit_registered(is_headshot: bool, is_kill: bool, damage: float, _world_position: Vector3) -> void:
	_hitmarker_is_headshot = is_headshot
	_hitmarker_is_kill = is_kill
	_hitmarker_timer = hitmarker_duration * (1.45 if is_headshot else 1.0)

	if is_headshot:
		_last_hit_text = "HEADSHOT %.0f DMG%s" % [damage, " (KO)" if is_kill else ""]
		headshot_banner.text = "HEADSHOT!  +%.0f" % damage
		headshot_banner.modulate = headshot_hit_color
		headshot_banner.visible = true
	else:
		_last_hit_text = "BODY %.0f DMG%s" % [damage, " (KO)" if is_kill else ""]


func _on_aim_assist_target_changed(has_target: bool, is_head_aligned: bool) -> void:
	_has_assist_target = has_target
	_is_head_aligned = is_head_aligned


func _on_input_device_changed(is_gamepad: bool) -> void:
	_is_gamepad = is_gamepad
	_update_controls_hint()


func _on_wave_status_updated(
	wave_number: int,
	enemies_remaining: int,
	is_intermission: bool,
	intermission_seconds: float,
	is_boss_wave: bool
) -> void:
	_wave_active = true
	_wave_number = wave_number
	_wave_enemies_remaining = enemies_remaining
	_wave_is_intermission = is_intermission
	_wave_intermission_secs = intermission_seconds
	_wave_is_boss = is_boss_wave


func _on_wave_changed(wave_number: int) -> void:
	var copy: Dictionary = _get_wave_banner_copy(wave_number)
	_show_wave_banner(
		str(copy["title"]),
		str(copy["subtitle"]),
		copy["accent"] as Color
	)


func _on_wave_cleared(wave_number: int, bonus_points: int) -> void:
	_show_wave_banner(
		"WAVE %d CLEARED  +%d PTS" % [wave_number, bonus_points],
		"REARM AT TERMINALS BEFORE NEXT BREACH",
		banner_clear_color
	)


func _on_points_changed(_new_total: int, delta: int) -> void:
	if not is_inside_tree():
		return
	_refresh_economy_panel()
	if delta == 0:
		return

	if _credits_tween != null and _credits_tween.is_valid():
		_credits_tween.kill()

	var flash_col: Color = Color(0.42, 1.0, 0.72, 1.0) if delta > 0 else Color(1.0, 0.48, 0.32, 1.0)
	credits_value_label.add_theme_color_override("font_color", flash_col)
	_credits_tween = create_tween()
	_credits_tween.tween_method(
		func(c: Color) -> void: credits_value_label.add_theme_color_override("font_color", c),
		flash_col,
		Color(1.0, 0.88, 0.34, 1.0),
		0.32
	)


func _on_score_popup_requested(points: int, label_text: String, is_special: bool, _world_position: Vector3) -> void:
	_spawn_score_popup(points, label_text, is_special)


func _on_perk_acquired(_perk_id: StringName, perk_display_name: String) -> void:
	_rebuild_perk_badges()
	_update_health_ui()
	_show_wave_banner(
		"OVERCLOCK ONLINE — %s" % perk_display_name,
		"SYSTEM ENHANCEMENT ACTIVE",
		banner_clear_color
	)


func _on_player_damaged(amount: float) -> void:
	_last_damage_taken = amount
	_last_damage_flash_timer = 0.85
	_vignette_flash = 1.0
	if _sfx_player_hurt != null:
		_sfx_player_hurt.volume_db = player_hurt_volume_db
		_sfx_player_hurt.pitch_scale = randf_range(0.94, 1.06)
		_sfx_player_hurt.play()


func _on_player_health_changed(current_hp: float, max_hp: float) -> void:
	_is_regenerating = current_hp > _prev_hp + 0.01 and current_hp < max_hp
	_prev_hp = current_hp
	_current_hp = current_hp
	_max_hp = max_hp
	_update_health_ui()


func _on_player_died() -> void:
	interaction_prompt_panel.visible = false
	headshot_banner.visible = false
	wave_banner_panel.visible = false
	if achievement_toast_panel != null:
		achievement_toast_panel.visible = false
	reload_bar.visible = false
	controls_label.visible = false


func _on_interaction_prompt_changed(is_visible: bool, prompt_text: String, can_afford: bool) -> void:
	interaction_prompt_panel.visible = is_visible and not GameState.is_player_dead
	if not is_visible:
		return

	interaction_prompt_label.text = prompt_text
	var accent: Color = prompt_affordable_color if can_afford else prompt_unaffordable_color
	var text_col: Color = Color(0.94, 0.99, 1.0, 1.0) if can_afford else Color(1.0, 0.42, 0.36, 1.0)
	interaction_prompt_label.add_theme_color_override("font_color", text_col)
	if _prompt_style != null:
		_prompt_style.border_color = accent


func _on_run_state_reset() -> void:
	controls_label.visible = true
	interaction_prompt_panel.visible = false
	if achievement_toast_panel != null:
		achievement_toast_panel.visible = false
	_vignette_flash = 0.0
	_is_regenerating = false
	_refresh_economy_panel()
	_rebuild_perk_badges()


func _on_leaderboard_record_broken(
	new_rank: int,
	beaten_name: String,
	beaten_score: int,
	is_number_one: bool
) -> void:
	if not is_inside_tree() or achievement_toast_panel == null or GameState.is_player_dead:
		return

	if _achievement_tween != null and _achievement_tween.is_valid():
		_achievement_tween.kill()

	var accent: Color = Color(1.0, 0.9, 0.32, 1.0) if is_number_one else Color(0.32, 0.98, 0.88, 1.0)
	var bg_col: Color = Color(0.24, 0.16, 0.03, 0.95) if is_number_one else Color(0.05, 0.16, 0.22, 0.94)

	if is_number_one:
		achievement_title_label.text = "★  NEW #1 HIGH SCORE RECORD!"
		if beaten_name.is_empty():
			achievement_sub_label.text = "Leading the Sector Saizu Leaderboard!"
		else:
			achievement_sub_label.text = "Surpassed %s (%d PTS)" % [beaten_name, beaten_score]
		Events.ui_sfx_requested.emit(&"record_broken_major")
	elif new_rank <= 3:
		achievement_title_label.text = "★  TOP 3 PODIUM — RANK #%d!" % new_rank
		achievement_sub_label.text = "Surpassed %s (%d PTS)" % [beaten_name, beaten_score]
		Events.ui_sfx_requested.emit(&"record_broken_minor")
	elif new_rank <= 5:
		achievement_title_label.text = "★  TOP 5 RECORD — RANK #%d!" % new_rank
		achievement_sub_label.text = "Surpassed %s (%d PTS)" % [beaten_name, beaten_score]
		Events.ui_sfx_requested.emit(&"record_broken_minor")
	else:
		achievement_title_label.text = "★  TOP 10 QUALIFIED — RANK #%d!" % new_rank
		achievement_sub_label.text = "Surpassed %s (%d PTS)" % [beaten_name, beaten_score]
		Events.ui_sfx_requested.emit(&"record_broken_minor")

	achievement_title_label.add_theme_color_override("font_color", accent)
	if _achievement_style != null:
		_achievement_style.bg_color = bg_col
		_achievement_style.border_color = accent

	achievement_toast_panel.visible = true
	achievement_toast_panel.pivot_offset = Vector2(achievement_toast_panel.size.x, 0.0)
	achievement_toast_panel.modulate = Color(1.0, 1.0, 1.0, 0.0)
	achievement_toast_panel.scale = Vector2(1.08, 1.08)
	achievement_toast_panel.offset_left = -436.0
	achievement_toast_panel.offset_right = 12.0
	achievement_toast_panel.offset_top = 158.0
	achievement_toast_panel.offset_bottom = 238.0

	var hold_secs: float = 3.8 if is_number_one else 3.0
	_achievement_tween = create_tween()
	_achievement_tween.set_parallel(true)
	_achievement_tween.tween_property(achievement_toast_panel, "modulate:a", 1.0, 0.22).set_ease(Tween.EASE_OUT)
	_achievement_tween.tween_property(achievement_toast_panel, "scale", Vector2.ONE, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_achievement_tween.tween_property(achievement_toast_panel, "offset_left", -476.0, 0.30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_achievement_tween.tween_property(achievement_toast_panel, "offset_right", -28.0, 0.30).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_achievement_tween.set_parallel(false)
	_achievement_tween.tween_interval(hold_secs)
	_achievement_tween.tween_property(achievement_toast_panel, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	_achievement_tween.tween_callback(func() -> void: achievement_toast_panel.visible = false)


func _update_controls_hint() -> void:
	if _is_gamepad:
		controls_label.text = "LS: Move | L3: Sprint | RS: Aim | LT: ADS | RT: Fire | X: Reload/Buy | Y/LB/RB: Swap | A: Jump | B: Crouch | Start: Pause"
	else:
		controls_label.text = "WASD: Move | Shift: Sprint | RMB: ADS | LMB: Fire | R: Reload | E: Buy/Interact | 1-3/Q/Wheel: Swap | Space: Jump | Ctrl: Crouch | Esc: Pause"
