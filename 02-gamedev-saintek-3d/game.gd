extends Node

const MAX_HP := 5
const HURT_COOLDOWN := 1.2

var hp: int = MAX_HP
var score: int = 0
var coins_collected: int = 0
var total_coins: int = 0
var enemies_defeated: int = 0
var elapsed_time: float = 0.0
var is_ended: bool = false
var is_paused: bool = false

var _hurt_timer: float = 0.0
var _hud_timer_accum: float = 0.0
var _stats_dirty: bool = true
var _checkpoint_pos: Vector3 = Vector3(0.0, 4.0, 58.0)
var _player: CharacterBody3D = null
var _hud: CanvasLayer = null
var _audio: Node = null
var _camera_rig: Node = null
var _touch_controls: CanvasLayer = null

var _ocean_mesh: MeshInstance3D = null
var _ocean_mat_high: Material = null
var _ocean_mat_fast: ShaderMaterial = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = false
	GameSettings.reset_touch_inputs()

	_player = find_child("Player3DTemplate", true, false) as CharacterBody3D
	if _player:
		_player.add_to_group("player")
		_checkpoint_pos = _player.global_position

	_hud = find_child("HUD", true, false) as CanvasLayer
	total_coins = get_tree().get_nodes_in_group("coin").size()

	# 1. AudioManager (BGM + pooled SFX)
	_audio = Node.new()
	_audio.name = "AudioManager"
	_audio.set_script(load("res://scripts/audio_manager.gd") as Script)
	add_child(_audio)

	# 2. Over-the-shoulder Mouse + Gamepad + Touch Camera Rig
	if _player:
		_camera_rig = Node.new()
		_camera_rig.name = "CameraRig"
		_camera_rig.set_script(load("res://scripts/camera_rig.gd") as Script)
		_camera_rig.set("player", _player)
		add_child(_camera_rig)

		# 3. 3D Blaster Weapon linked to Player + CameraRig
		var weapon := Node3D.new()
		weapon.name = "PlayerWeapon"
		weapon.set_script(load("res://scripts/weapon.gd") as Script)
		weapon.set("player", _player)
		weapon.set("camera_rig", _camera_rig)
		add_child(weapon)
		weapon.global_position = _player.global_position + Vector3(0.8, 1.0, 0.0)

	# 4. Android / Touch Controls Overlay
	_touch_controls = CanvasLayer.new()
	_touch_controls.name = "TouchControls"
	_touch_controls.set_script(load("res://scripts/touch_controls.gd") as Script)
	add_child(_touch_controls)

	# 5. Ocean & Rendering Quality Setup
	_setup_ocean_quality()
	_apply_graphics_quality()
	GameSettings.settings_changed.connect(_apply_graphics_quality)

	_refresh_hud(true)
	_show_startup_hint()


func _show_startup_hint() -> void:
	match GameSettings.active_input_mode:
		"touch":
			show_hud_toast("Drag Left: Move | Drag Right: Look | AIM toggles zoom", Color(0.55, 0.92, 1.0))
		"gamepad":
			show_hud_toast("RT/X: Shoot | LT: Aim | A: Jump | Start: Pause", Color(0.55, 0.92, 1.0))
		_:
			show_hud_toast("LMB/F: Shoot | Hold RMB: Aim | Esc: Pause & Settings", Color(0.55, 0.92, 1.0))


func _setup_ocean_quality() -> void:
	_ocean_mesh = find_child("OceanMesh", true, false) as MeshInstance3D
	if _ocean_mesh == null:
		return
	_ocean_mat_high = _ocean_mesh.material_override

	var fast_shader := load("res://ocean_mobile.gdshader") as Shader
	if fast_shader != null:
		_ocean_mat_fast = ShaderMaterial.new()
		_ocean_mat_fast.shader = fast_shader
		if _ocean_mat_high is ShaderMaterial:
			var src := _ocean_mat_high as ShaderMaterial
			for param in [
				"DEEP_COL", "SHALLOW_COL", "FOAM_COL", "SSS_COL",
				"wave_a", "wave_b", "wave_c", "wave_speed", "choppiness",
				"normal_scale", "normal_strength", "roughness",
				"foam_scale", "crest_foam_threshold", "crest_foam_strength",
				"sss_height_range", "sss_strength",
			]:
				var val: Variant = src.get_shader_parameter(param)
				if val != null:
					_ocean_mat_fast.set_shader_parameter(param, val)


func _apply_graphics_quality() -> void:
	var high_quality: bool = GameSettings.graphics_quality >= 1
	var vp := get_viewport()
	if vp != null:
		if high_quality:
			vp.msaa_3d = Viewport.MSAA_2X if GameSettings.is_mobile_platform() else Viewport.MSAA_4X
		else:
			vp.msaa_3d = Viewport.MSAA_DISABLED

	if _ocean_mesh != null:
		if high_quality and _ocean_mat_high != null:
			_ocean_mesh.material_override = _ocean_mat_high
		elif not high_quality and _ocean_mat_fast != null:
			_ocean_mesh.material_override = _ocean_mat_fast

		if _ocean_mesh.mesh is PlaneMesh:
			var pm := _ocean_mesh.mesh as PlaneMesh
			var subdivs: int = 64 if high_quality else 32
			if pm.subdivide_width != subdivs:
				pm.subdivide_width = subdivs
				pm.subdivide_depth = subdivs

	var sun := find_child("SunLight", true, false) as DirectionalLight3D
	if sun != null:
		sun.directional_shadow_max_distance = 130.0 if high_quality else 75.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if not is_ended:
			toggle_pause()


func _process(delta: float) -> void:
	if is_ended or is_paused:
		return
	elapsed_time += delta
	if _hurt_timer > 0.0:
		_hurt_timer -= delta
	_hud_timer_accum += delta
	if _stats_dirty or _hud_timer_accum >= 0.1:
		_hud_timer_accum = 0.0
		_refresh_hud(_stats_dirty)
		_stats_dirty = false


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("pause") and not is_ended:
		toggle_pause()
		get_viewport().set_input_as_handled()
		return

	# Allow Gamepad B to close Pause Menu smoothly
	if is_paused and not is_ended and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed and jb.button_index == JOY_BUTTON_B:
			set_paused(false)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("restart"):
		restart_game()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("mute") and _audio and _audio.has_method("toggle_bgm_mute"):
		var muted: bool = _audio.toggle_bgm_mute()
		show_hud_toast("Music: Muted" if muted else "Music: On", Color(0.8, 0.9, 1.0))
		get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	var win := get_window()
	if win == null:
		return
	if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
		win.mode = Window.MODE_WINDOWED
		var screen_idx: int = DisplayServer.window_get_current_screen()
		var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
		if usable.size.x > 0 and usable.size.y > 0:
			var target_w: int = int(round(usable.size.x * 0.82))
			var target_h: int = int(round(usable.size.y * 0.82))
			win.size = Vector2i(target_w, target_h)
			win.position = usable.position + (usable.size - win.size) / 2
	else:
		win.mode = Window.MODE_FULLSCREEN


func toggle_pause() -> void:
	set_paused(not is_paused)


func set_paused(paused: bool) -> void:
	if is_ended or is_paused == paused:
		return
	is_paused = paused
	get_tree().paused = is_paused
	if is_paused:
		GameSettings.reset_touch_inputs()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		if _camera_rig != null and _camera_rig.has_method("capture_mouse_if_desktop"):
			_camera_rig.capture_mouse_if_desktop()
	if _hud != null and _hud.has_method("set_pause_visible"):
		_hud.set_pause_visible(is_paused)


func toggle_bgm_mute_from_ui() -> void:
	if _audio and _audio.has_method("toggle_bgm_mute"):
		var muted: bool = _audio.toggle_bgm_mute()
		show_hud_toast("Music: Muted" if muted else "Music: On", Color(0.8, 0.9, 1.0))


func show_hud_toast(msg: String, color: Color = Color(0.45, 1.0, 0.65)) -> void:
	if _hud and _hud.has_method("show_toast"):
		_hud.show_toast(msg, color)


func update_crosshair(bloom: float, locked: bool, aiming: bool) -> void:
	if _hud and _hud.has_method("set_crosshair_state"):
		_hud.set_crosshair_state(bloom, locked, aiming)


func play_sfx(key: String, volume_db: float = -4.0, pitch_jitter: float = 0.05) -> void:
	if _audio and _audio.has_method("play_sfx"):
		_audio.play_sfx(key, volume_db, pitch_jitter)


func on_weapon_hit_enemy(was_fatal: bool = false) -> void:
	if _hud and _hud.has_method("flash_hitmarker"):
		_hud.flash_hitmarker(was_fatal)
	GameSettings.rumble(0.28, 0.55 if was_fatal else 0.14, 0.13 if was_fatal else 0.06)
	if was_fatal and _camera_rig and _camera_rig.has_method("add_shake"):
		_camera_rig.add_shake(0.08)


func _refresh_hud(full_stats: bool = true) -> void:
	if _hud == null:
		return
	if full_stats and _hud.has_method("update_stats"):
		_hud.update_stats(hp, MAX_HP, coins_collected, total_coins, score, elapsed_time)
	elif _hud.has_method("update_timer"):
		_hud.update_timer(elapsed_time)


func on_collectible_picked(item_type: String, value: int) -> void:
	if is_ended:
		return
	match item_type:
		"coin":
			coins_collected += 1
			score += value
			play_sfx("coin", -5.0, 0.06)
			GameSettings.rumble(0.12, 0.0, 0.05)
		"jewel":
			score += value
			play_sfx("jewel", -3.0, 0.04)
			GameSettings.rumble(0.25, 0.15, 0.10)
			show_hud_toast("Rare Jewel! +%d Score" % value, Color(0.4, 0.9, 1.0))
		"heart":
			hp = mini(hp + 1, MAX_HP)
			score += value
			play_sfx("heart", -3.0, 0.04)
			GameSettings.rumble(0.20, 0.10, 0.10)
			show_hud_toast("Heart Collected! +1 HP", Color(1.0, 0.45, 0.55))
	_stats_dirty = true
	_refresh_hud(true)


func on_enemy_defeated() -> void:
	if is_ended:
		return
	enemies_defeated += 1
	score += 50
	show_hud_toast("Enemy Defeated! +50 Score", Color(1.0, 0.85, 0.35))
	_stats_dirty = true
	_refresh_hud(true)


func set_checkpoint(pos: Vector3, label: String) -> void:
	_checkpoint_pos = pos
	play_sfx("checkpoint", -3.0, 0.0)
	GameSettings.rumble(0.30, 0.25, 0.15)
	show_hud_toast("Checkpoint Reached: " + label, Color(0.4, 1.0, 0.55))


func damage_player(amount: int, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if is_ended or _hurt_timer > 0.0:
		return
	_hurt_timer = HURT_COOLDOWN
	hp = maxi(hp - amount, 0)
	play_sfx("hurt", -2.0, 0.08)
	GameSettings.rumble(0.45, 0.75, 0.25)
	if _camera_rig and _camera_rig.has_method("add_shake"):
		_camera_rig.add_shake(0.16)
	if _hud:
		_hud.flash_damage()
	if _player and knockback_dir.length_squared() > 0.001:
		_player.velocity.x = knockback_dir.x * 8.0
		_player.velocity.z = knockback_dir.z * 8.0
		_player.velocity.y = 6.0
	_stats_dirty = true
	_refresh_hud(true)
	if hp <= 0:
		_end_game(false)


func on_player_fell_in_ocean() -> void:
	if is_ended:
		return
	hp = maxi(hp - 1, 0)
	play_sfx("hurt", -2.0, 0.08)
	GameSettings.rumble(0.40, 0.70, 0.25)
	if _camera_rig and _camera_rig.has_method("add_shake"):
		_camera_rig.add_shake(0.14)
	if _hud:
		_hud.flash_damage()
	_stats_dirty = true
	_refresh_hud(true)
	if hp <= 0:
		_end_game(false)
		return
	if _player:
		_player.global_position = _checkpoint_pos
		_player.velocity = Vector3.ZERO
	show_hud_toast("Splash! Returned to last checkpoint.", Color(1.0, 0.65, 0.35))


func trigger_victory() -> void:
	if is_ended:
		return
	score += 200
	_end_game(true)


func _end_game(victory: bool) -> void:
	is_ended = true
	is_paused = false
	GameSettings.reset_touch_inputs()
	_refresh_hud(true)
	if _audio and _audio.has_method("stop_bgm"):
		_audio.stop_bgm()
	play_sfx("victory" if victory else "gameover", -2.0, 0.0)
	var records: Dictionary = GameSettings.record_run(victory, score, elapsed_time)
	if _hud and _hud.has_method("show_end_screen"):
		_hud.show_end_screen(victory, coins_collected, total_coins, score, enemies_defeated, elapsed_time, records)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true


func restart_game() -> void:
	get_tree().paused = false
	GameSettings.reset_touch_inputs()
	if GameSettings.should_show_touch_controls():
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()
