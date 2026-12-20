extends Node

const SFX_POOL_SIZE := 10

var _bgm_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_pool_idx: int = 0
var _sfx_map: Dictionary = {}
var _bgm_active: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS

	_bgm_player = AudioStreamPlayer.new()
	_bgm_player.name = "BGMPlayer"
	_bgm_player.volume_db = -80.0 if GameSettings.bgm_muted else -10.0
	_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_player)
	_bgm_player.finished.connect(_on_bgm_finished)

	for i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.name = "SFXPool_%d" % i
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_sfx_pool.append(p)

	# Supports dropping your own bgm.ogg or bgm.mp3 into res://audio/ later!
	var bgm_stream: AudioStream = _load_first_existing([
		"res://audio/bgm.ogg",
		"res://audio/bgm.mp3",
		"res://audio/bgm.wav",
	])
	if bgm_stream != null:
		if bgm_stream is AudioStreamWAV:
			var wav: AudioStreamWAV = bgm_stream as AudioStreamWAV
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			var bps: int = 4 if wav.stereo else 2
			wav.loop_end = int(wav.data.size() / bps)
		_bgm_player.stream = bgm_stream
		_bgm_player.play()

	_register_sfx("shoot", "res://audio/shoot.wav")
	_register_sfx("coin", "res://audio/coin.wav")
	_register_sfx("jewel", "res://audio/jewel.wav")
	_register_sfx("heart", "res://audio/heart.wav")
	_register_sfx("checkpoint", "res://audio/checkpoint.wav")
	_register_sfx("victory", "res://audio/victory.wav")
	_register_sfx("gameover", "res://audio/gameover.wav")
	_register_sfx("hurt", "res://mob/mob_take_damage.wav")
	_register_sfx("enemy_hit", "res://mob/mob_take_damage.wav")
	_register_sfx("enemy_ko", "res://mob/mob_ko.wav")

	GameSettings.settings_changed.connect(_sync_audio_settings)


func _sync_audio_settings() -> void:
	if _bgm_player:
		_bgm_player.volume_db = -80.0 if GameSettings.bgm_muted else -10.0


func _load_first_existing(paths: Array[String]) -> AudioStream:
	for p in paths:
		if ResourceLoader.exists(p):
			var res: Resource = load(p)
			if res is AudioStream:
				return res as AudioStream
	return null


func _register_sfx(key: String, path: String) -> void:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is AudioStream:
			_sfx_map[key] = res


func _on_bgm_finished() -> void:
	if _bgm_active and not GameSettings.bgm_muted and _bgm_player.stream != null:
		_bgm_player.play()


func stop_bgm() -> void:
	_bgm_active = false
	if _bgm_player:
		_bgm_player.stop()


func toggle_bgm_mute() -> bool:
	GameSettings.bgm_muted = not GameSettings.bgm_muted
	GameSettings.notify_settings_changed()
	return GameSettings.bgm_muted


func play_sfx(key: String, volume_db: float = -4.0, pitch_jitter: float = 0.05) -> void:
	if GameSettings.sfx_muted or not _sfx_map.has(key) or _sfx_pool.is_empty():
		return
	var stream: AudioStream = _sfx_map[key] as AudioStream
	if stream == null:
		return

	# Pick first idle player in pool, or round-robin steal oldest
	var p: AudioStreamPlayer = null
	for candidate in _sfx_pool:
		if not candidate.playing:
			p = candidate
			break
	if p == null:
		p = _sfx_pool[_sfx_pool_idx]
		_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()

	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter) if pitch_jitter > 0.0 else 1.0
	p.play()
