class_name WaveSpawner
extends Node3D
## Escalating CoD Zombies-style wave spawner for BREACHPOINT: SAIZU (Milestone 3).
## Spawns animated enemies from ArenaCourtyard's 4 perimeter breach gates, enforces
## the RTX 3050 max-alive guardrail (20), plays wave/boss audio cues, and emits
## decoupled Events signals for HUD and future M4/M5 systems.

@export_group("Enemy Scenes")
@export var regular_enemy_scene: PackedScene = preload("res://scenes/enemies/enemy_base.tscn")
@export var brute_enemy_scene: PackedScene = preload("res://scenes/enemies/enemy_brute.tscn")

@export_group("Wave Pacing & RTX 3050 Guardrails")
@export var auto_start: bool = true
@export_range(1, 20, 1) var starting_wave: int = 1
@export_range(4, 24, 1) var max_alive: int = 20
@export_range(1.0, 10.0, 0.5) var initial_start_delay: float = 4.0
@export_range(2.0, 20.0, 0.5) var intermission_duration: float = 8.0
@export_range(0.35, 2.5, 0.05) var min_spawn_interval: float = 0.45
@export_range(3.0, 18.0, 0.5) var min_spawn_distance_from_player: float = 8.0
@export_range(0.0, 2.0, 0.1) var spawn_position_jitter: float = 0.75

@export_group("Difficulty Scaling")
@export_range(0.05, 0.4, 0.01) var hp_scale_per_wave: float = 0.18
@export_range(0.01, 0.15, 0.01) var speed_scale_per_wave: float = 0.05
@export_range(1.1, 1.8, 0.05) var max_speed_scale: float = 1.45
@export_range(1, 4, 1) var wave_5_brute_count: int = 2
@export_range(1, 6, 1) var endless_max_brutes: int = 4

@export_group("Wave Audio")
@export var wave_start_sfx: AudioStream = preload("res://assets/audio/sfx/wave_start.mp3")
@export var boss_alarm_sfx: AudioStream = preload("res://assets/audio/sfx/boss_alarm.mp3")
@export_range(-20.0, 6.0, 0.5) var wave_horn_volume_db: float = -2.0
@export_range(-20.0, 6.0, 0.5) var boss_alarm_volume_db: float = -1.5

var current_wave: int = 0
var is_intermission: bool = false
var intermission_remaining: float = 0.0
var is_boss_wave: bool = false

var _spawn_points: Array[Marker3D] = []
var _enemies_container: Node3D = null
var _player: Node3D = null

var _active_enemies: Array[EnemyBase] = []
var _spawn_queue: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _current_spawn_interval: float = 1.4
var _last_spawn_gate_index: int = -1
var _status_broadcast_timer: float = 0.0
var _paused_on_death: bool = false

var _audio_wave_horn: AudioStreamPlayer = null
var _audio_boss_alarm: AudioStreamPlayer = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_setup_audio_players()
	_resolve_arena_references()
	Events.player_died.connect(_on_player_died)

	# Prewarm regular + boss animation caches once after startup so Wave 5 never hitches
	call_deferred("_prewarm_animation_caches")

	if auto_start:
		current_wave = maxi(starting_wave - 1, 0)
		_begin_intermission(initial_start_delay)
		# Re-broadcast once all sibling nodes (including HUD) finish _ready() so Wave 1 shows on Frame 1
		call_deferred("_broadcast_wave_status")


func _exit_tree() -> void:
	if Events != null and Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


func _process(delta: float) -> void:
	if _paused_on_death:
		return

	if _player == null or not is_instance_valid(_player):
		_find_player()

	_prune_invalid_enemies()

	if is_intermission:
		intermission_remaining = maxf(0.0, intermission_remaining - delta)
		_status_broadcast_timer -= delta
		if _status_broadcast_timer <= 0.0:
			_status_broadcast_timer = 0.1
			_broadcast_wave_status()

		if intermission_remaining <= 0.0:
			_start_next_wave()
		return

	# Active wave spawning (strictly capped at max_alive for 60 FPS RTX 3050 budget)
	if not _spawn_queue.is_empty():
		_spawn_timer -= delta
		if _spawn_timer <= 0.0 and _active_enemies.size() < max_alive:
			var next_entry: Dictionary = _spawn_queue.pop_front() as Dictionary
			_spawn_enemy_entry(next_entry)
			_spawn_timer = _current_spawn_interval * _rng.randf_range(0.82, 1.18)
	elif _active_enemies.is_empty() and current_wave > 0:
		# Wave cleared! Award wave bonus and begin intermission before next wave
		Events.wave_cleared.emit(current_wave, GameState.points_wave_clear_bonus)
		_begin_intermission(intermission_duration)


func get_enemies_remaining() -> int:
	return _active_enemies.size() + _spawn_queue.size()


func get_active_enemy_count() -> int:
	return _active_enemies.size()


func _begin_intermission(duration: float) -> void:
	is_intermission = true
	intermission_remaining = duration
	is_boss_wave = _is_wave_boss(current_wave + 1)
	_status_broadcast_timer = 0.0
	_broadcast_wave_status()


func _start_next_wave() -> void:
	is_intermission = false
	intermission_remaining = 0.0
	current_wave += 1
	is_boss_wave = _is_wave_boss(current_wave)

	_build_wave_spawn_queue(current_wave)
	_spawn_timer = 0.35

	Events.wave_changed.emit(current_wave)
	_broadcast_wave_status()
	_play_wave_audio(_should_play_boss_alarm(current_wave))


func _is_wave_boss(wave_num: int) -> bool:
	return wave_num >= 5


func _should_play_boss_alarm(wave_num: int) -> bool:
	return wave_num == 5 or (wave_num > 5 and (wave_num % 2 == 0 or wave_num % 5 == 0))


func _build_wave_spawn_queue(wave_num: int) -> void:
	_spawn_queue.clear()

	var hp_mult: float = 1.0 + float(wave_num - 1) * hp_scale_per_wave
	var speed_mult: float = minf(max_speed_scale, 1.0 + float(wave_num - 1) * speed_scale_per_wave)

	var regular_count: int = 6
	var brute_count: int = 0
	var walker_weight: float = 1.0
	var jogger_weight: float = 0.0

	match wave_num:
		1:
			# Wave 1 (Confidence Builder): 6 slow walkers
			regular_count = 6
			walker_weight = 1.0
			jogger_weight = 0.0
			speed_mult = 0.95
			_current_spawn_interval = 1.55
		2:
			# Wave 2: 10 walkers + joggers
			regular_count = 10
			walker_weight = 0.55
			jogger_weight = 0.45
			_current_spawn_interval = 1.3
		3:
			# Wave 3: 14 enemies with first fast sprinters
			regular_count = 14
			walker_weight = 0.30
			jogger_weight = 0.45
			_current_spawn_interval = 1.12
		4:
			# Wave 4: 18 enemies with heavier sprinter pressure
			regular_count = 18
			walker_weight = 0.15
			jogger_weight = 0.40
			_current_spawn_interval = 0.92
		5:
			# Wave 5 (First Boss Wave): 14 escort enemies + Brutes
			regular_count = 14
			brute_count = wave_5_brute_count
			walker_weight = 0.05
			jogger_weight = 0.40
			_current_spawn_interval = 0.85
		_:
			# Wave 6+: Relentless endless escalation (Brutes persist & scale up, mostly sprinters,
			# stronger HP & speed scaling, faster spawns while max_alive stays capped at 20)
			var endless_tier: int = wave_num - 5
			regular_count = 18 + endless_tier * 5
			brute_count = mini(wave_5_brute_count + int(endless_tier / 2), endless_max_brutes)
			hp_mult = 1.0 + float(wave_num - 1) * hp_scale_per_wave + float(endless_tier) * 0.08
			walker_weight = 0.0
			jogger_weight = maxf(0.10, 0.32 - float(endless_tier) * 0.06)
			_current_spawn_interval = maxf(min_spawn_interval, 0.80 - float(endless_tier) * 0.07)

	for _i: int in range(regular_count):
		var roll: float = _rng.randf()
		var tier: StringName = &"sprinter"
		if roll < walker_weight:
			tier = &"walker"
		elif roll < walker_weight + jogger_weight:
			tier = &"jogger"

		_spawn_queue.append({
			"is_boss": false,
			"tier": tier,
			"hp_mult": hp_mult,
			"speed_mult": speed_mult,
		})

	# Interleave Boss Brutes dramatically (1st Brute near wave start, additional mid-wave)
	if brute_count > 0:
		var boss_hp_mult: float = 1.0 + float(maxi(wave_num - 5, 0)) * (hp_scale_per_wave * 1.1)
		var boss_speed_mult: float = minf(1.32, 1.0 + float(maxi(wave_num - 5, 0)) * 0.04)
		for b_idx: int in range(brute_count):
			var boss_entry: Dictionary = {
				"is_boss": true,
				"tier": &"brute",
				"hp_mult": boss_hp_mult,
				"speed_mult": boss_speed_mult,
			}
			var insert_pos: int = mini(2 + b_idx * 6, _spawn_queue.size())
			_spawn_queue.insert(insert_pos, boss_entry)


func _spawn_enemy_entry(entry: Dictionary) -> void:
	var spawn_boss: bool = bool(entry.get("is_boss", false))
	var packed: PackedScene = brute_enemy_scene if spawn_boss else regular_enemy_scene
	if packed == null or _spawn_points.is_empty():
		return

	var inst: Node = packed.instantiate()
	if not (inst is EnemyBase):
		inst.free()
		return

	var enemy: EnemyBase = inst as EnemyBase
	var gate: Marker3D = _choose_spawn_gate()
	var container: Node = _enemies_container if _enemies_container != null else get_parent()
	container.add_child(enemy)

	# Position inside the chosen breach gate with minor horizontal jitter
	var jitter_x: float = _rng.randf_range(-spawn_position_jitter, spawn_position_jitter)
	var jitter_z: float = _rng.randf_range(-spawn_position_jitter, spawn_position_jitter)
	var spawn_pos: Vector3 = gate.global_position + Vector3(jitter_x, 0.05, jitter_z)
	enemy.global_position = spawn_pos

	# Face toward arena center on spawn so enemies walk cleanly out of breach gates
	var to_center: Vector3 = Vector3(0.0, spawn_pos.y, 0.0) - spawn_pos
	to_center.y = 0.0
	if to_center.length_squared() > 0.01:
		enemy.rotation.y = atan2(-to_center.x, -to_center.z)

	enemy.configure_for_wave(
		float(entry.get("hp_mult", 1.0)),
		entry.get("tier", &"walker") as StringName,
		float(entry.get("speed_mult", 1.0)),
		_player
	)

	enemy.died.connect(_on_enemy_died)
	enemy.tree_exited.connect(_on_enemy_tree_exited.bind(enemy))
	_active_enemies.append(enemy)
	_broadcast_wave_status()


func _choose_spawn_gate() -> Marker3D:
	var candidate_indices: Array[int] = []
	for i: int in range(_spawn_points.size()):
		if _player != null and is_instance_valid(_player):
			var dist: float = _spawn_points[i].global_position.distance_to(_player.global_position)
			if dist < min_spawn_distance_from_player:
				continue
		candidate_indices.append(i)

	if candidate_indices.is_empty():
		for i: int in range(_spawn_points.size()):
			candidate_indices.append(i)

	# Avoid spawning consecutively at the exact same gate when alternatives exist
	if candidate_indices.size() > 1 and candidate_indices.has(_last_spawn_gate_index):
		candidate_indices.erase(_last_spawn_gate_index)

	var chosen_idx: int = candidate_indices[_rng.randi_range(0, candidate_indices.size() - 1)]
	_last_spawn_gate_index = chosen_idx
	return _spawn_points[chosen_idx]


func _on_enemy_died(enemy: EnemyBase, _is_headshot: bool) -> void:
	_active_enemies.erase(enemy)
	_broadcast_wave_status()


func _on_enemy_tree_exited(enemy: EnemyBase) -> void:
	if not is_inside_tree():
		return
	if _active_enemies.has(enemy):
		_active_enemies.erase(enemy)
		_broadcast_wave_status()


func _on_player_died() -> void:
	_paused_on_death = true


func _prune_invalid_enemies() -> void:
	for i: int in range(_active_enemies.size() - 1, -1, -1):
		var e: EnemyBase = _active_enemies[i]
		if not is_instance_valid(e) or not e.is_alive():
			_active_enemies.remove_at(i)


func _broadcast_wave_status() -> void:
	if not is_inside_tree():
		return
	var display_wave: int = (current_wave + 1) if is_intermission else current_wave
	Events.wave_status_updated.emit(
		display_wave,
		get_enemies_remaining(),
		is_intermission,
		intermission_remaining,
		is_boss_wave
	)


func _setup_audio_players() -> void:
	_audio_wave_horn = AudioStreamPlayer.new()
	_audio_wave_horn.name = "WaveHornAudio"
	_audio_wave_horn.volume_db = wave_horn_volume_db
	add_child(_audio_wave_horn)

	_audio_boss_alarm = AudioStreamPlayer.new()
	_audio_boss_alarm.name = "BossAlarmAudio"
	_audio_boss_alarm.volume_db = boss_alarm_volume_db
	add_child(_audio_boss_alarm)


func _play_wave_audio(play_boss_alarm: bool) -> void:
	if wave_start_sfx != null and _audio_wave_horn != null:
		_audio_wave_horn.stream = wave_start_sfx
		_audio_wave_horn.play()

	if play_boss_alarm and boss_alarm_sfx != null and _audio_boss_alarm != null:
		_audio_boss_alarm.stream = boss_alarm_sfx
		_audio_boss_alarm.play()


func _resolve_arena_references() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.has_method("get_enemy_spawn_points"):
		var raw_points: Variant = parent_node.call("get_enemy_spawn_points")
		if raw_points is Array:
			for item: Variant in raw_points:
				if item is Marker3D:
					_spawn_points.append(item as Marker3D)

	if _spawn_points.is_empty() and parent_node != null:
		var sp_root: Node = parent_node.get_node_or_null("SpawnPoints")
		if sp_root != null:
			for child: Node in sp_root.get_children():
				if child is Marker3D:
					_spawn_points.append(child as Marker3D)

	if parent_node != null:
		_enemies_container = parent_node.get_node_or_null("Enemies") as Node3D
		if _enemies_container == null:
			_enemies_container = Node3D.new()
			_enemies_container.name = "Enemies"
			parent_node.add_child.call_deferred(_enemies_container)

	_find_player()


func _find_player() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		_player = players[0] as Node3D


func _prewarm_animation_caches() -> void:
	if not is_inside_tree():
		return
	for scene: PackedScene in [regular_enemy_scene, brute_enemy_scene]:
		if scene == null:
			continue
		var temp: Node = scene.instantiate()
		if temp is EnemyBase:
			var e: EnemyBase = temp as EnemyBase
			if e.character_scene != null:
				var char_inst: Node = e.character_scene.instantiate()
				var skel: Skeleton3D = _find_skeleton(char_inst)
				var ap: AnimationPlayer = _find_anim_player(char_inst)
				if skel != null:
					var anim_root: Node = char_inst
					if ap != null:
						var maybe_root: Node = ap.get_node_or_null(ap.root_node)
						if maybe_root != null:
							anim_root = maybe_root
					var scene_map: Dictionary = {}
					if e.anim_idle_scene != null:
						scene_map["idle"] = e.anim_idle_scene
					if e.anim_walk_scene != null:
						scene_map["walk"] = e.anim_walk_scene
					if e.anim_run_scene != null:
						scene_map["run"] = e.anim_run_scene
					if e.anim_attack_scene != null:
						scene_map["attack"] = e.anim_attack_scene
					if e.anim_die_scene != null:
						scene_map["death"] = e.anim_die_scene
					EnemyAnimationLoader.get_or_build_library(e.archetype_key, skel, anim_root, scene_map)
				char_inst.free()
		temp.free()


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child: Node in root.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _find_anim_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child: Node in root.get_children():
		var found: AnimationPlayer = _find_anim_player(child)
		if found != null:
			return found
	return null
