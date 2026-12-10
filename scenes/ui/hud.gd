class_name HUDController
extends CanvasLayer
## M1 Tactical HUD for BREACHPOINT: SAIZU.
## Driven strictly by Events autoload signals (zero hardcoded player/weapon node paths).

@export_group("Crosshair")
@export var normal_color: Color = Color(0.95, 0.98, 1.0, 0.9)
@export var target_lock_color: Color = Color(1.0, 0.42, 0.28, 0.95)
@export var head_lock_color: Color = Color(1.0, 0.82, 0.18, 1.0)
@export var body_hit_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var headshot_hit_color: Color = Color(1.0, 0.25, 0.22, 1.0)
@export_range(0.05, 0.4, 0.01) var hitmarker_duration: float = 0.16
@export_range(-12.0, 12.0, 0.5) var player_hurt_volume_db: float = 4.0

@onready var crosshair_control: Control = $CrosshairCanvas
@onready var weapon_name_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/WeaponNameLabel
@onready var ammo_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/AmmoLabel
@onready var reload_bar: ProgressBar = $BottomRightPanel/MarginContainer/VBoxContainer/ReloadBar
@onready var slot_label: Label = $BottomRightPanel/MarginContainer/VBoxContainer/SlotLabel
@onready var headshot_banner: Label = $HeadshotLabel
@onready var telemetry_label: Label = $TopLeftPanel/MarginContainer/TelemetryLabel
@onready var controls_label: Label = $BottomLeftControls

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
var _last_damage_flash_timer: float = 0.0
var _last_damage_taken: float = 0.0
var _sfx_player_hurt: AudioStreamPlayer = null

const PLAYER_HURT_SFX: AudioStream = preload("res://assets/audio/sfx/player_hurt.mp3")


func _ready() -> void:
	reload_bar.visible = false
	headshot_banner.visible = false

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

	_sfx_player_hurt = AudioStreamPlayer.new()
	_sfx_player_hurt.name = "SfxPlayerHurt"
	_sfx_player_hurt.stream = PLAYER_HURT_SFX
	_sfx_player_hurt.volume_db = player_hurt_volume_db
	_sfx_player_hurt.max_polyphony = 3
	add_child(_sfx_player_hurt)

	_is_gamepad = Input.get_connected_joypads().size() > 0
	_update_controls_hint()
	crosshair_control.draw.connect(_draw_crosshair)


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

	var fps: int = Engine.get_frames_per_second()
	var mode_str: String = "GAMEPAD" if _is_gamepad else "MOUSE + KB"
	var assist_str: String = "HEAD LOCK" if _is_head_aligned else ("TARGET LOCK" if _has_assist_target else "READY")
	var header_line: String = "BREACHPOINT: SAIZU — M1 RANGE"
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


func _on_weapon_switched(weapon_name: String, slot_index: int, ammo_in_mag: int, ammo_reserve: int, _mag_size: int) -> void:
	weapon_name_label.text = weapon_name
	ammo_label.text = "%02d / %03d" % [ammo_in_mag, ammo_reserve]
	_is_reloading = false
	reload_bar.visible = false

	var p1: String = "[1] PISTOL" if slot_index != 0 else "▶ [1] PISTOL"
	var p2: String = "[2] RIFLE" if slot_index != 1 else "▶ [2] RIFLE"
	var p3: String = "[3] SHOTGUN" if slot_index != 2 else "▶ [3] SHOTGUN"
	slot_label.text = "%s   %s   %s" % [p1, p2, p3]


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


func _on_player_damaged(amount: float) -> void:
	_last_damage_taken = amount
	_last_damage_flash_timer = 0.85
	if _sfx_player_hurt != null:
		_sfx_player_hurt.volume_db = player_hurt_volume_db
		_sfx_player_hurt.pitch_scale = randf_range(0.94, 1.06)
		_sfx_player_hurt.play()


func _update_controls_hint() -> void:
	if _is_gamepad:
		controls_label.text = "LS: Move | L3: Sprint | RS: Aim | LT: ADS | RT: Fire | X: Reload | Y / LB / RB: Swap | A: Jump | B: Crouch"
	else:
		controls_label.text = "WASD: Move | Shift: Sprint | RMB: ADS | LMB: Fire | R: Reload | 1-3 / Q / Wheel: Swap | Space: Jump | Ctrl: Crouch | ESC: Cursor"
