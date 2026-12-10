class_name MainSceneManager
extends Node
## Root Exhibition Scene Manager for BREACHPOINT: SAIZU (Milestone 5).
## Orchestrates clean leak-free transitions across TITLE_ATTRACT, PLAYING, PAUSED,
## GAME_OVER, and optional TEST_RANGE while driving the cinematic Attract Mode camera,
## smooth looping BGM crossfades, UI SFX, and Master bus anti-clipping protection.

enum AppState {
	TITLE_ATTRACT,
	PLAYING,
	PAUSED,
	GAME_OVER,
	TEST_RANGE,
}

const ARENA_SCENE: PackedScene = preload("res://scenes/arena/arena_courtyard.tscn")
const TEST_RANGE_SCENE: PackedScene = preload("res://scenes/main/test_range.tscn")

const BGM_MENU_STREAM: AudioStream = preload("res://assets/audio/bgm/menu_tension.mp3")
const BGM_COMBAT_STREAM: AudioStream = preload("res://assets/audio/bgm/combat_loop.mp3")
const SFX_UI_CLICK: AudioStream = preload("res://assets/audio/sfx/weapon_click.mp3")
const SFX_UI_CONFIRM: AudioStream = preload("res://assets/audio/sfx/ui_buy.mp3")
const SFX_UI_HIGHSCORE: AudioStream = preload("res://assets/audio/sfx/ui_highscore.mp3")

const SILENT_DB: float = -48.0

@export_group("Attract Mode Camera")
@export_range(0.02, 0.5, 0.01) var attract_orbit_speed: float = 0.13
@export_range(6.0, 14.0, 0.25) var attract_radius_x: float = 11.2
@export_range(8.0, 17.0, 0.25) var attract_radius_z: float = 14.2
@export_range(3.5, 8.0, 0.1) var attract_base_height: float = 5.45
@export_range(0.0, 2.0, 0.05) var attract_height_bob: float = 0.85
@export_range(45.0, 80.0, 1.0) var attract_camera_fov: float = 62.0

@export_group("Audio Mix (Anti-Clipping)")
@export_range(-24.0, 6.0, 0.5) var menu_bgm_volume_db: float = -1.5
@export_range(-24.0, 6.0, 0.5) var combat_bgm_volume_db: float = -2.5
@export_range(-16.0, -2.0, 0.5) var paused_bgm_duck_db: float = -6.0
@export_range(0.2, 3.0, 0.1) var bgm_crossfade_duration: float = 1.15
@export_range(-24.0, 6.0, 0.5) var ui_focus_volume_db: float = -14.0
@export_range(-18.0, 6.0, 0.5) var ui_confirm_volume_db: float = -6.0
@export_range(-12.0, 6.0, 0.5) var ui_highscore_volume_db: float = 0.0

@export_group("Transitions")
@export_range(0.1, 1.5, 0.05) var game_over_reveal_delay: float = 0.65

@onready var world_container: Node3D = $WorldContainer
@onready var attract_camera: Camera3D = $AttractCamera
@onready var bgm_menu: AudioStreamPlayer = $AudioManager/BgmMenu
@onready var bgm_combat: AudioStreamPlayer = $AudioManager/BgmCombat
@onready var sfx_ui_focus: AudioStreamPlayer = $AudioManager/SfxUiFocus
@onready var sfx_ui_confirm: AudioStreamPlayer = $AudioManager/SfxUiConfirm
@onready var sfx_ui_highscore: AudioStreamPlayer = $AudioManager/SfxUiHighscore

@onready var title_screen: TitleScreen = $TitleScreen
@onready var game_over_screen: GameOverScreen = $GameOverScreen
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var transition_fade: ColorRect = $TransitionLayer/FadeRect

var current_state: AppState = AppState.TITLE_ATTRACT
var _pre_pause_state: AppState = AppState.PLAYING
var _attract_angle: float = 0.55
var _bgm_tween: Tween = null
var _fade_tween: Tween = null
var _pending_game_over_timer: float = -1.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("scene_manager")

	_ensure_master_bus_limiter()
	_setup_audio_players()
	_connect_ui_signals()

	Events.player_died.connect(_on_player_died)
	Events.ui_sfx_requested.connect(_on_ui_sfx_requested)

	if attract_camera != null:
		attract_camera.fov = attract_camera_fov
		attract_camera.current = false

	if transition_fade != null:
		transition_fade.color = Color(0.0, 0.0, 0.0, 1.0)
		transition_fade.visible = true

	_enter_title_attract(false)
	_play_fade_in(0.45)


func _exit_tree() -> void:
	if Events != null:
		if Events.player_died.is_connected(_on_player_died):
			Events.player_died.disconnect(_on_player_died)
		if Events.ui_sfx_requested.is_connected(_on_ui_sfx_requested):
			Events.ui_sfx_requested.disconnect(_on_ui_sfx_requested)


func _process(delta: float) -> void:
	if current_state == AppState.TITLE_ATTRACT and attract_camera != null and attract_camera.current:
		_update_attract_camera(delta)

	if _pending_game_over_timer > 0.0:
		_pending_game_over_timer -= delta
		if _pending_game_over_timer <= 0.0:
			_pending_game_over_timer = -1.0
			if current_state == AppState.PLAYING and GameState.is_player_dead:
				_enter_game_over()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if current_state == AppState.PLAYING or current_state == AppState.TEST_RANGE:
			if not GameState.is_player_dead:
				get_viewport().set_input_as_handled()
				_enter_paused()


func _enter_title_attract(use_fade: bool = true) -> void:
	_pending_game_over_timer = -1.0
	get_tree().paused = false
	current_state = AppState.TITLE_ATTRACT

	pause_menu.close_menu()
	game_over_screen.close_screen()
	_clear_world()

	var arena_inst: Node = ARENA_SCENE.instantiate()
	if arena_inst is ArenaCourtyard:
		(arena_inst as ArenaCourtyard).prepare_attract_mode()
	world_container.add_child(arena_inst)

	_attract_angle = 0.55
	_update_attract_camera(0.0)
	if attract_camera != null:
		attract_camera.current = true

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	title_screen.open_screen()
	_crossfade_bgm(true, false)
	Events.game_state_changed.emit(&"title_attract")

	if use_fade:
		_play_fade_in(0.28)


func _start_arena_run() -> void:
	_pending_game_over_timer = -1.0
	get_tree().paused = false
	current_state = AppState.PLAYING

	title_screen.close_screen()
	pause_menu.close_menu()
	game_over_screen.close_screen()

	if attract_camera != null:
		attract_camera.current = false

	_clear_world()
	GameState.reset_run()

	var arena_inst: Node = ARENA_SCENE.instantiate()
	world_container.add_child(arena_inst)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_crossfade_bgm(false, false)
	Events.game_state_changed.emit(&"playing")
	_play_fade_in(0.22)


func _start_calibration_range() -> void:
	_pending_game_over_timer = -1.0
	get_tree().paused = false
	current_state = AppState.TEST_RANGE

	title_screen.close_screen()
	pause_menu.close_menu()
	game_over_screen.close_screen()

	if attract_camera != null:
		attract_camera.current = false

	_clear_world()
	GameState.reset_run()

	var range_inst: Node = TEST_RANGE_SCENE.instantiate()
	world_container.add_child(range_inst)

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_crossfade_bgm(true, false)
	Events.game_state_changed.emit(&"test_range")
	_play_fade_in(0.22)


func _enter_paused() -> void:
	_pre_pause_state = current_state
	current_state = AppState.PAUSED
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync_player_mouse_capture(false)
	pause_menu.open_menu()
	_crossfade_bgm(_pre_pause_state == AppState.TEST_RANGE, true)
	Events.game_state_changed.emit(&"paused")


func _resume_from_pause() -> void:
	if current_state != AppState.PAUSED:
		return
	pause_menu.close_menu()
	get_tree().paused = false
	current_state = _pre_pause_state
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_sync_player_mouse_capture(true)
	_crossfade_bgm(current_state == AppState.TEST_RANGE, false)
	Events.game_state_changed.emit(&"playing" if current_state == AppState.PLAYING else &"test_range")


func _enter_game_over() -> void:
	current_state = AppState.GAME_OVER
	get_tree().paused = false
	pause_menu.close_menu()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_sync_player_mouse_capture(false)
	_crossfade_bgm(true, false)

	game_over_screen.show_run_summary(
		GameState.score,
		maxi(GameState.current_wave, 1),
		GameState.kills,
		GameState.headshots
	)
	Events.game_state_changed.emit(&"game_over")


func _clear_world() -> void:
	if world_container == null:
		return
	for child: Node in world_container.get_children():
		world_container.remove_child(child)
		child.queue_free()


func _sync_player_mouse_capture(captured: bool) -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	for node: Node in players:
		if node is PlayerController:
			(node as PlayerController).set_mouse_captured(captured)


func _update_attract_camera(delta: float) -> void:
	_attract_angle += delta * attract_orbit_speed
	var cam_x: float = sin(_attract_angle) * attract_radius_x
	var cam_z: float = cos(_attract_angle) * attract_radius_z
	var cam_y: float = attract_base_height + sin(_attract_angle * 2.0) * attract_height_bob
	attract_camera.global_position = Vector3(cam_x, cam_y, cam_z)

	# Smoothly showcase central UIN Saizu pillar decals, glowing terminal bays, and Perk hologram
	var target: Vector3 = Vector3(
		sin(_attract_angle * 0.5) * 2.6,
		2.35 + cos(_attract_angle * 0.7) * 0.35,
		-2.2 + cos(_attract_angle * 0.5) * 2.4
	)
	attract_camera.look_at(target, Vector3.UP)


func _setup_audio_players() -> void:
	_configure_looping_bgm(bgm_menu, BGM_MENU_STREAM)
	_configure_looping_bgm(bgm_combat, BGM_COMBAT_STREAM)

	bgm_menu.volume_db = SILENT_DB
	bgm_combat.volume_db = SILENT_DB

	if sfx_ui_focus != null:
		sfx_ui_focus.stream = SFX_UI_CLICK
		sfx_ui_focus.volume_db = ui_focus_volume_db
		sfx_ui_focus.max_polyphony = 4

	if sfx_ui_confirm != null:
		sfx_ui_confirm.stream = SFX_UI_CONFIRM
		sfx_ui_confirm.volume_db = ui_confirm_volume_db
		sfx_ui_confirm.max_polyphony = 3

	if sfx_ui_highscore != null:
		sfx_ui_highscore.stream = SFX_UI_HIGHSCORE
		sfx_ui_highscore.volume_db = ui_highscore_volume_db
		sfx_ui_highscore.max_polyphony = 2


func _configure_looping_bgm(player: AudioStreamPlayer, stream: AudioStream) -> void:
	if player == null or stream == null:
		return
	# Never call .duplicate() on an imported AudioStreamMP3 (Godot 4 shallow-copy drops MP3 buffer data)
	if stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	player.stream = stream
	if not player.finished.is_connected(_on_bgm_finished.bind(player)):
		player.finished.connect(_on_bgm_finished.bind(player))


func _on_bgm_finished(player: AudioStreamPlayer) -> void:
	# Redundant safety loop in case a stream resource ignores its loop flag
	if is_inside_tree() and player != null and player.volume_db > SILENT_DB + 2.0:
		player.play()


func _crossfade_bgm(use_menu_track: bool, is_paused_duck: bool) -> void:
	if bgm_menu == null or bgm_combat == null:
		return

	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()

	var duck: float = paused_bgm_duck_db if is_paused_duck else 0.0
	var target_menu_db: float = (menu_bgm_volume_db + duck) if use_menu_track else SILENT_DB
	var target_combat_db: float = (combat_bgm_volume_db + duck) if not use_menu_track else SILENT_DB

	if use_menu_track and not bgm_menu.playing:
		bgm_menu.volume_db = -24.0
		bgm_menu.play()
	if not use_menu_track and not bgm_combat.playing:
		bgm_combat.volume_db = -24.0
		bgm_combat.play()

	var duration: float = 0.32 if is_paused_duck else bgm_crossfade_duration
	_bgm_tween = create_tween()
	_bgm_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_bgm_tween.set_parallel(true)
	_bgm_tween.tween_property(bgm_menu, "volume_db", target_menu_db, duration).set_ease(Tween.EASE_IN_OUT)
	_bgm_tween.tween_property(bgm_combat, "volume_db", target_combat_db, duration).set_ease(Tween.EASE_IN_OUT)
	_bgm_tween.set_parallel(false)
	_bgm_tween.tween_callback(func() -> void:
		if not use_menu_track and bgm_menu.playing and bgm_menu.volume_db <= SILENT_DB + 0.5:
			bgm_menu.stop()
		if use_menu_track and bgm_combat.playing and bgm_combat.volume_db <= SILENT_DB + 0.5:
			bgm_combat.stop()
	)


func _ensure_master_bus_limiter() -> void:
	# Prevents audio clipping even during peak Wave 5+ combat (shotgun + Brutes + alarms + BGM)
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	for i: int in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
			return
	var limiter: AudioEffectLimiter = AudioEffectLimiter.new()
	limiter.ceiling_db = -0.5
	limiter.threshold_db = -2.0
	limiter.soft_clip_db = 1.5
	AudioServer.add_bus_effect(master_idx, limiter)


func _play_fade_in(duration: float) -> void:
	if transition_fade == null:
		return
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	transition_fade.visible = true
	transition_fade.color = Color(0.0, 0.0, 0.0, 0.85)
	_fade_tween = create_tween()
	_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_fade_tween.tween_property(transition_fade, "color:a", 0.0, duration).set_ease(Tween.EASE_OUT)
	_fade_tween.tween_callback(func() -> void: transition_fade.visible = false)


func _connect_ui_signals() -> void:
	if title_screen != null:
		title_screen.play_requested.connect(_start_arena_run)
		title_screen.range_requested.connect(_start_calibration_range)
		title_screen.quit_requested.connect(_quit_game)
	if game_over_screen != null:
		game_over_screen.play_again_requested.connect(_start_arena_run)
		game_over_screen.title_requested.connect(_enter_title_attract)
	if pause_menu != null:
		pause_menu.resume_requested.connect(_resume_from_pause)
		pause_menu.restart_requested.connect(_on_pause_restart_requested)
		pause_menu.title_requested.connect(_enter_title_attract)
		pause_menu.quit_requested.connect(_quit_game)


func _quit_game() -> void:
	get_tree().paused = false
	_clear_world()
	get_tree().quit()


func _on_pause_restart_requested() -> void:
	if _pre_pause_state == AppState.TEST_RANGE:
		_start_calibration_range()
	else:
		_start_arena_run()


func _on_player_died() -> void:
	if current_state != AppState.PLAYING:
		return
	_pending_game_over_timer = game_over_reveal_delay


func _on_ui_sfx_requested(sfx_name: StringName) -> void:
	match sfx_name:
		&"focus":
			if sfx_ui_focus != null:
				sfx_ui_focus.volume_db = ui_focus_volume_db
				sfx_ui_focus.pitch_scale = _rng.randf_range(1.32, 1.44)
				sfx_ui_focus.play()
		&"back":
			if sfx_ui_focus != null:
				sfx_ui_focus.volume_db = ui_focus_volume_db + 3.0
				sfx_ui_focus.pitch_scale = 0.84
				sfx_ui_focus.play()
		&"confirm":
			if sfx_ui_confirm != null:
				sfx_ui_confirm.volume_db = ui_confirm_volume_db
				sfx_ui_confirm.pitch_scale = _rng.randf_range(0.99, 1.05)
				sfx_ui_confirm.play()
		&"highscore":
			if sfx_ui_highscore != null:
				sfx_ui_highscore.volume_db = ui_highscore_volume_db
				sfx_ui_highscore.pitch_scale = 1.0
				sfx_ui_highscore.play()
		&"record_broken_major":
			if sfx_ui_highscore != null:
				sfx_ui_highscore.volume_db = ui_highscore_volume_db + 1.5
				sfx_ui_highscore.pitch_scale = 1.0
				sfx_ui_highscore.play()
		&"record_broken_minor":
			if sfx_ui_highscore != null:
				sfx_ui_highscore.volume_db = ui_highscore_volume_db - 1.0
				sfx_ui_highscore.pitch_scale = 1.12
				sfx_ui_highscore.play()
