class_name EnemyBase
extends CharacterBody3D
## Base animated enemy controller for BREACHPOINT: SAIZU (Milestone 3).
## Supports regular containment constructs and the Wave 5 Armored Containment Brute
## with NavigationAgent3D obstacle avoidance, Mixamo AnimationTree playback,
## bone-tracked Head (Layer 4, 2.5x) & Body (Layer 3) HitboxAreas, hit flash,
## stagger/knockback, spatial 3D audio, and leak-free death despawn.

signal died(enemy: EnemyBase, is_headshot: bool)

enum AIState {
	IDLE,
	CHASE,
	ATTACK,
	DEAD,
}

@export_group("Identity & Scoring")
@export var enemy_name: String = "Containment Construct"
@export var archetype_key: String = "regular"
@export var is_boss: bool = false
@export var body_kill_points: int = 60
@export var headshot_kill_points: int = 100

@export_group("Health & Damage Feedback")
@export_range(20.0, 3000.0, 10.0) var base_max_hp: float = 100.0
@export_range(0.03, 0.35, 0.01) var hit_flash_duration: float = 0.11
@export var body_flash_color: Color = Color(1.0, 1.0, 1.0, 0.95)
@export var headshot_flash_color: Color = Color(1.0, 0.78, 0.2, 1.0)
@export_range(0.0, 10.0, 0.1) var knockback_impulse: float = 3.2
@export_range(0.0, 0.95, 0.05) var knockback_resistance: float = 0.15
@export_range(0.0, 0.6, 0.02) var hit_stagger_duration: float = 0.12
@export_range(0.1, 1.0, 0.05) var stagger_speed_multiplier: float = 0.35

@export_group("Movement & Navigation")
@export_range(0.8, 8.0, 0.1) var walk_speed: float = 1.95
@export_range(1.2, 9.0, 0.1) var jog_speed: float = 3.25
@export_range(2.0, 10.0, 0.1) var sprint_speed: float = 4.65
@export_range(1.0, 16.0, 0.5) var turn_speed: float = 8.5
@export_range(2.0, 20.0, 0.5) var acceleration: float = 9.0
@export_range(0.05, 0.5, 0.01) var path_refresh_interval: float = 0.16
@export_range(0.8, 3.0, 0.05) var gravity_multiplier: float = 1.5

@export_group("Melee Attack")
@export_range(5.0, 100.0, 1.0) var attack_damage: float = 20.0
@export_range(1.0, 4.5, 0.05) var attack_trigger_range: float = 2.05
@export_range(1.2, 5.0, 0.05) var attack_hit_reach: float = 2.45
@export_range(0.15, 1.5, 0.02) var attack_hit_delay: float = 0.52
@export_range(0.4, 3.0, 0.05) var attack_duration: float = 1.45
@export_range(0.3, 3.0, 0.05) var attack_cooldown: float = 1.15
@export_range(0.6, 2.5, 0.05) var attack_anim_speed: float = 1.5

@export_group("Model & Mixamo Assets")
@export var character_scene: PackedScene
@export var anim_idle_scene: PackedScene
@export var anim_walk_scene: PackedScene
@export var anim_run_scene: PackedScene
@export var anim_attack_scene: PackedScene
@export var anim_die_scene: PackedScene
@export var prebaked_anim_library: AnimationLibrary
@export_range(0.5, 2.5, 0.02) var model_scale: float = 0.95
@export var model_yaw_offset_deg: float = 180.0
@export var head_bone_name: String = "mixamorig_Head"
@export var chest_bone_name: String = "mixamorig_Spine2"
@export var head_hitbox_bone_offset: Vector3 = Vector3(0.0, 0.11, -0.02)
@export var body_hitbox_bone_offset: Vector3 = Vector3(0.0, -0.22, 0.0)
@export var core_bone_offset: Vector3 = Vector3(0.0, 0.04, -0.22)

@export_group("Audio & Despawn")
@export var groan_sfx: AudioStream
@export_range(-30.0, 6.0, 0.5) var groan_volume_db: float = -14.0
@export_range(2.0, 15.0, 0.25) var groan_interval_min: float = 5.0
@export_range(4.0, 20.0, 0.25) var groan_interval_max: float = 11.5
@export_range(0.5, 1.5, 0.02) var groan_pitch_min: float = 0.9
@export_range(0.5, 1.5, 0.02) var groan_pitch_max: float = 1.12
@export_range(1.0, 6.0, 0.1) var death_corpse_duration: float = 2.6
@export_range(0.3, 2.5, 0.1) var death_sink_duration: float = 1.0

const HIT_FLASH_SHADER: Shader = preload("res://shaders/hit_flash.gdshader")
const MIN_REGULAR_GROAN_GAP_MS: int = 1400

static var _last_regular_groan_time_ms: int = 0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D
@onready var model_pivot: Node3D = $ModelPivot
@onready var body_hitbox: HitboxArea = $BodyHitbox
@onready var head_hitbox: HitboxArea = $HeadHitbox
@onready var audio_groan: AudioStreamPlayer3D = $AudioGroan
@onready var containment_core: Node3D = get_node_or_null("ContainmentCore") as Node3D

var max_hp: float = 100.0
var current_hp: float = 100.0
var move_speed: float = 2.0
var speed_tier: StringName = &"walker"

var _state: AIState = AIState.CHASE
var _is_alive: bool = true
var _player_downed: bool = false
var _target_player: Node3D = null
var _base_gravity: float = 9.8

var _model_instance: Node3D = null
var _skeleton: Skeleton3D = null
var _mesh_instances: Array[MeshInstance3D] = []
var _anim_player: AnimationPlayer = null
var _anim_tree: AnimationTree = null
var _state_playback: AnimationNodeStateMachinePlayback = null
var _current_anim_state: StringName = &""

var _head_attachment: BoneAttachment3D = null
var _chest_attachment: BoneAttachment3D = null

var _flash_material: ShaderMaterial = null
var _flash_timer: float = 0.0
var _flash_active: bool = false

var _knockback_velocity: Vector3 = Vector3.ZERO
var _stagger_timer: float = 0.0
var _flinch_pitch_deg: float = 0.0

var _path_timer: float = 0.0
var _attack_timer: float = 0.0
var _attack_cooldown_timer: float = 0.0
var _attack_hit_applied: bool = false

var _groan_timer: float = 3.0
var _despawn_timer: float = 0.0
var _is_sinking: bool = false
var _core_pulse_time: float = 0.0
var _core_light: OmniLight3D = null
var _core_base_energy: float = 3.2

var _safe_avoidance_velocity: Vector3 = Vector3.ZERO
var _has_avoidance_velocity: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	add_to_group("enemies")
	_base_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

	max_hp = base_max_hp
	current_hp = max_hp
	move_speed = walk_speed

	_flash_material = ShaderMaterial.new()
	_flash_material.shader = HIT_FLASH_SHADER
	_flash_material.set_shader_parameter("flash_amount", 0.0)

	if groan_sfx != null and audio_groan != null:
		audio_groan.stream = groan_sfx
	_groan_timer = _rng.randf_range(1.2, groan_interval_max)
	_path_timer = _rng.randf_range(0.0, path_refresh_interval)

	if containment_core != null:
		_core_light = containment_core.get_node_or_null("CoreLight") as OmniLight3D
		if _core_light != null:
			_core_light.shadow_enabled = false
			_core_base_energy = _core_light.light_energy

	if nav_agent != null:
		nav_agent.max_speed = sprint_speed * 1.25
		if not nav_agent.velocity_computed.is_connected(_on_nav_velocity_computed):
			nav_agent.velocity_computed.connect(_on_nav_velocity_computed)

	_build_character_model()
	_setup_animations()
	_setup_bone_attachments()
	_find_player_target()
	Events.player_died.connect(_on_player_died)


func _exit_tree() -> void:
	if Events != null and Events.player_died.is_connected(_on_player_died):
		Events.player_died.disconnect(_on_player_died)


func configure_for_wave(
	hp_multiplier: float,
	tier: StringName,
	speed_multiplier: float,
	player_ref: Node3D = null
) -> void:
	max_hp = maxf(25.0, base_max_hp * hp_multiplier)
	current_hp = max_hp
	speed_tier = tier

	var base_tier_speed: float = walk_speed
	match tier:
		&"walker":
			base_tier_speed = walk_speed
		&"jogger":
			base_tier_speed = jog_speed
		&"sprinter":
			base_tier_speed = sprint_speed
		&"brute":
			base_tier_speed = jog_speed
		_:
			base_tier_speed = walk_speed

	# Slight per-enemy speed variance (+/- 8%) prevents robotic single-file stacking
	var variance: float = _rng.randf_range(0.92, 1.08)
	move_speed = base_tier_speed * speed_multiplier * variance

	if nav_agent != null:
		nav_agent.max_speed = maxf(move_speed * 1.15, 2.0)

	if player_ref != null:
		_target_player = player_ref


func is_alive() -> bool:
	return _is_alive


func apply_hit(
	damage: float,
	is_headshot: bool,
	_hit_position: Vector3,
	hit_normal: Vector3
) -> Dictionary:
	if not _is_alive:
		return { "is_kill": false }

	current_hp = maxf(0.0, current_hp - damage)
	_trigger_hit_flash(is_headshot)

	# Knockback push + brief stagger flinch
	var push_dir: Vector3 = -hit_normal
	if _target_player != null and is_instance_valid(_target_player):
		var from_player: Vector3 = global_position - _target_player.global_position
		from_player.y = 0.0
		if from_player.length_squared() > 0.001:
			push_dir = from_player.normalized()
	push_dir.y = 0.0
	if push_dir.length_squared() > 0.001:
		push_dir = push_dir.normalized()

	var effective_kb: float = knockback_impulse * (1.0 - knockback_resistance)
	if is_headshot:
		effective_kb *= 1.35
	_knockback_velocity = push_dir * effective_kb

	var stagger_scale: float = 0.55 if is_boss else 1.0
	_stagger_timer = maxf(_stagger_timer, hit_stagger_duration * (1.45 if is_headshot else 1.0) * stagger_scale)
	_flinch_pitch_deg = (-11.0 if is_headshot else -6.5) * stagger_scale

	var is_kill: bool = current_hp <= 0.0
	if is_kill:
		_enter_death_state(is_headshot)

	return { "is_kill": is_kill }


func _physics_process(delta: float) -> void:
	_update_hit_flash(delta)
	_update_flinch_and_core(delta)

	if not _is_alive:
		_process_dead_state(delta)
		return

	_update_groan_audio(delta)

	if _target_player == null or not is_instance_valid(_target_player):
		_find_player_target()

	if _stagger_timer > 0.0:
		_stagger_timer = maxf(0.0, _stagger_timer - delta)
	if _attack_cooldown_timer > 0.0:
		_attack_cooldown_timer = maxf(0.0, _attack_cooldown_timer - delta)

	# Decay horizontal knockback smoothly
	_knockback_velocity = _knockback_velocity.move_toward(Vector3.ZERO, 16.0 * delta)

	# Gravity
	if not is_on_floor():
		velocity.y -= _base_gravity * gravity_multiplier * delta
	elif velocity.y < 0.0:
		velocity.y = -0.25

	match _state:
		AIState.IDLE:
			_process_idle_state(delta)
		AIState.CHASE:
			_process_chase_state(delta)
		AIState.ATTACK:
			_process_attack_state(delta)
		AIState.DEAD:
			pass

	_sync_bone_tracked_nodes()


func _process_idle_state(delta: float) -> void:
	velocity.x = lerpf(velocity.x, _knockback_velocity.x, clampf(acceleration * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, _knockback_velocity.z, clampf(acceleration * delta, 0.0, 1.0))
	move_and_slide()
	_travel_anim(&"idle", 1.0)

	if not _player_downed and _target_player != null and is_instance_valid(_target_player):
		_state = AIState.CHASE


func _process_chase_state(delta: float) -> void:
	if _target_player == null or not is_instance_valid(_target_player):
		_state = AIState.IDLE
		return

	var to_player: Vector3 = _target_player.global_position - global_position
	var flat_dist: float = Vector2(to_player.x, to_player.z).length()
	var vert_diff: float = absf(to_player.y)

	# Enter melee attack if close horizontally and on roughly the same elevation
	if flat_dist <= attack_trigger_range and vert_diff <= 1.65 and _attack_cooldown_timer <= 0.0:
		_begin_attack()
		return

	# Refresh NavMesh path on a throttled interval for RTX 3050 CPU headroom
	_path_timer -= delta
	if _path_timer <= 0.0:
		_path_timer = path_refresh_interval
		if nav_agent != null:
			nav_agent.target_position = _target_player.global_position

	var desired_dir: Vector3 = Vector3.ZERO
	var nav_ready: bool = (
		nav_agent != null
		and NavigationServer3D.map_get_iteration_id(nav_agent.get_navigation_map()) > 0
	)

	if nav_ready and not nav_agent.is_navigation_finished():
		var next_pos: Vector3 = nav_agent.get_next_path_position()
		var to_next: Vector3 = next_pos - global_position
		to_next.y = 0.0
		if to_next.length_squared() > 0.0025:
			desired_dir = to_next.normalized()
	elif flat_dist > 0.2:
		desired_dir = Vector3(to_player.x, 0.0, to_player.z).normalized()

	var current_speed: float = move_speed
	if _stagger_timer > 0.0:
		current_speed *= stagger_speed_multiplier

	var desired_vel: Vector3 = desired_dir * current_speed

	if nav_ready and nav_agent.avoidance_enabled:
		nav_agent.set_velocity(desired_vel)
		var chosen_vel: Vector3 = _safe_avoidance_velocity if _has_avoidance_velocity else desired_vel
		velocity.x = lerpf(velocity.x, chosen_vel.x + _knockback_velocity.x, clampf(acceleration * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, chosen_vel.z + _knockback_velocity.z, clampf(acceleration * delta, 0.0, 1.0))
	else:
		velocity.x = lerpf(velocity.x, desired_vel.x + _knockback_velocity.x, clampf(acceleration * delta, 0.0, 1.0))
		velocity.z = lerpf(velocity.z, desired_vel.z + _knockback_velocity.z, clampf(acceleration * delta, 0.0, 1.0))

	move_and_slide()

	# Smoothly rotate to face movement direction (or directly at player when very close)
	var look_vec: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	if flat_dist < 3.2 or look_vec.length_squared() < 0.04:
		look_vec = Vector3(to_player.x, 0.0, to_player.z)
	if look_vec.length_squared() > 0.001:
		var target_yaw: float = atan2(-look_vec.x, -look_vec.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * delta, 0.0, 1.0))

	# Drive Walk vs Run animation smoothly matched to ground velocity
	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	if horiz_speed < 0.25:
		_travel_anim(&"idle", 1.0)
	elif speed_tier == &"sprinter" or horiz_speed >= (walk_speed + jog_speed) * 0.52:
		var run_scale: float = clampf(horiz_speed / maxf(sprint_speed * 0.78, 1.0), 0.78, 1.45)
		_travel_anim(&"run", run_scale)
	else:
		var walk_scale: float = clampf(horiz_speed / maxf(walk_speed, 0.8), 0.75, 1.55)
		_travel_anim(&"walk", walk_scale)


func _begin_attack() -> void:
	_state = AIState.ATTACK
	_attack_timer = 0.0
	_attack_hit_applied = false
	if _current_anim_state == &"attack" and _state_playback != null:
		_state_playback.start(&"attack")
	_travel_anim(&"attack", attack_anim_speed)
	_play_groan(groan_volume_db + 1.5, 1.08)


func _process_attack_state(delta: float) -> void:
	_attack_timer += delta

	# Keep facing the player during wind-up so swings feel intentional
	if _target_player != null and is_instance_valid(_target_player):
		var to_player: Vector3 = _target_player.global_position - global_position
		var flat_to: Vector3 = Vector3(to_player.x, 0.0, to_player.z)
		if flat_to.length_squared() > 0.001:
			var target_yaw: float = atan2(-flat_to.x, -flat_to.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(turn_speed * 1.2 * delta, 0.0, 1.0))

	# Brake smoothly into the swing while still honoring knockback
	velocity.x = lerpf(velocity.x, _knockback_velocity.x, clampf(12.0 * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, _knockback_velocity.z, clampf(12.0 * delta, 0.0, 1.0))
	if nav_agent != null and nav_agent.avoidance_enabled:
		nav_agent.set_velocity(Vector3.ZERO)
	move_and_slide()

	# Apply melee hit at the impact frame if player didn't dodge out of reach
	if not _attack_hit_applied and _attack_timer >= attack_hit_delay:
		_attack_hit_applied = true
		if not _player_downed and _target_player != null and is_instance_valid(_target_player):
			var dist: float = global_position.distance_to(_target_player.global_position)
			if dist <= attack_hit_reach:
				Events.player_damaged.emit(attack_damage)

	if _attack_timer >= attack_duration:
		_attack_cooldown_timer = attack_cooldown
		_state = AIState.CHASE


func _enter_death_state(is_headshot: bool) -> void:
	_is_alive = false
	_state = AIState.DEAD
	_despawn_timer = 0.0
	_is_sinking = false
	velocity = Vector3.ZERO

	# Disable hitboxes immediately so bullets & Aim Assist never snag on corpses
	_disable_hitbox(body_hitbox)
	_disable_hitbox(head_hitbox)

	if collision_shape != null:
		collision_shape.set_deferred("disabled", true)
	if nav_agent != null:
		nav_agent.avoidance_enabled = false

	_travel_anim(&"death", 1.15)
	_play_groan(groan_volume_db - 2.0, 0.76)

	var awarded: int = headshot_kill_points if is_headshot else body_kill_points
	Events.target_eliminated.emit(is_headshot, awarded, global_position + Vector3(0.0, 1.45 * model_scale, 0.0))
	died.emit(self, is_headshot)


func _process_dead_state(delta: float) -> void:
	_despawn_timer += delta
	if _core_light != null:
		_core_light.light_energy = maxf(0.0, _core_light.light_energy - delta * 4.5)

	if _despawn_timer >= death_corpse_duration:
		_is_sinking = true
		var sink_t: float = clampf((_despawn_timer - death_corpse_duration) / maxf(death_sink_duration, 0.1), 0.0, 1.0)
		model_pivot.position.y = lerpf(0.0, -1.65 * model_scale, sink_t)
		if containment_core != null:
			containment_core.visible = false
		if sink_t >= 1.0:
			queue_free()


func _disable_hitbox(area: HitboxArea) -> void:
	if area == null:
		return
	area.set_deferred("monitorable", false)
	area.set_deferred("monitoring", false)
	area.remove_from_group("aim_assist_targets")
	area.remove_from_group("head_hitboxes")
	for child: Node in area.get_children():
		if child is CollisionShape3D:
			(child as CollisionShape3D).set_deferred("disabled", true)


func _on_nav_velocity_computed(safe_velocity: Vector3) -> void:
	_safe_avoidance_velocity = safe_velocity
	_has_avoidance_velocity = true


func _build_character_model() -> void:
	if model_pivot == null:
		return
	model_pivot.rotation_degrees = Vector3(0.0, model_yaw_offset_deg, 0.0)
	model_pivot.scale = Vector3.ONE * model_scale

	if character_scene != null:
		var inst: Node = character_scene.instantiate()
		if inst is Node3D:
			_model_instance = inst as Node3D
			model_pivot.add_child(_model_instance)
			_collect_model_components(_model_instance)

	# Optimize shadow casting & disable lightmap baking on dynamic enemy meshes
	for mesh_inst: MeshInstance3D in _mesh_instances:
		mesh_inst.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _collect_model_components(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is Skeleton3D and _skeleton == null:
			_skeleton = node as Skeleton3D
		elif node is AnimationPlayer and _anim_player == null:
			_anim_player = node as AnimationPlayer
		elif node is MeshInstance3D:
			_mesh_instances.append(node as MeshInstance3D)
		for child: Node in node.get_children():
			stack.append(child)


func _setup_animations() -> void:
	if _model_instance == null or _skeleton == null:
		return

	if _anim_player == null:
		_anim_player = AnimationPlayer.new()
		_anim_player.name = "EnemyAnimationPlayer"
		_model_instance.add_child(_anim_player)

	var anim_root: Node = _anim_player.get_node_or_null(_anim_player.root_node)
	if anim_root == null:
		anim_root = _model_instance
		_anim_player.root_node = _anim_player.get_path_to(_model_instance)

	var lib: AnimationLibrary = prebaked_anim_library
	if lib == null:
		var scene_map: Dictionary = {}
		if anim_idle_scene != null:
			scene_map["idle"] = anim_idle_scene
		if anim_walk_scene != null:
			scene_map["walk"] = anim_walk_scene
		if anim_run_scene != null:
			scene_map["run"] = anim_run_scene
		if anim_attack_scene != null:
			scene_map["attack"] = anim_attack_scene
		if anim_die_scene != null:
			scene_map["death"] = anim_die_scene
		lib = EnemyAnimationLoader.get_or_build_library(archetype_key, _skeleton, anim_root, scene_map)

	if lib == null or lib.get_animation_list().is_empty():
		return

	if _anim_player.has_animation_library(&""):
		_anim_player.remove_animation_library(&"")
	_anim_player.add_animation_library(&"", lib)

	# Build AnimationTree with BlendTree (StateMachine -> TimeScale -> Output)
	_anim_tree = AnimationTree.new()
	_anim_tree.name = "EnemyAnimationTree"
	_model_instance.add_child(_anim_tree)

	var sm: AnimationNodeStateMachine = AnimationNodeStateMachine.new()
	var clip_names: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"death"]
	var positions: Dictionary = {
		&"idle": Vector2(180, 120),
		&"walk": Vector2(380, 40),
		&"run": Vector2(380, 200),
		&"attack": Vector2(600, 120),
		&"death": Vector2(820, 120),
	}

	var fallback_clip: StringName = lib.get_animation_list()[0]
	for state_name: StringName in clip_names:
		var anim_node: AnimationNodeAnimation = AnimationNodeAnimation.new()
		anim_node.animation = state_name if lib.has_animation(state_name) else fallback_clip
		sm.add_node(state_name, anim_node, positions[state_name] as Vector2)

	var start_trans: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
	start_trans.advance_mode = AnimationNodeStateMachineTransition.ADVANCE_MODE_AUTO
	sm.add_transition(&"Start", &"idle", start_trans)

	# Connect smooth cross-fade transitions across all combat states
	var live_states: Array[StringName] = [&"idle", &"walk", &"run", &"attack"]
	for from_s: StringName in live_states:
		for to_s: StringName in live_states:
			if from_s == to_s:
				continue
			var trans: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
			trans.xfade_time = 0.12 if (to_s == &"attack" or from_s == &"attack") else 0.18
			sm.add_transition(from_s, to_s, trans)

		var death_trans: AnimationNodeStateMachineTransition = AnimationNodeStateMachineTransition.new()
		death_trans.xfade_time = 0.10
		sm.add_transition(from_s, &"death", death_trans)

	var blend_tree: AnimationNodeBlendTree = AnimationNodeBlendTree.new()
	var time_scale: AnimationNodeTimeScale = AnimationNodeTimeScale.new()
	blend_tree.add_node(&"StateMachine", sm, Vector2(0, 0))
	blend_tree.add_node(&"TimeScale", time_scale, Vector2(260, 0))
	blend_tree.connect_node(&"TimeScale", 0, &"StateMachine")
	blend_tree.connect_node(&"output", 0, &"TimeScale")

	_anim_tree.tree_root = blend_tree
	_anim_tree.anim_player = _anim_tree.get_path_to(_anim_player)
	_anim_tree.active = true
	_state_playback = _anim_tree.get("parameters/StateMachine/playback") as AnimationNodeStateMachinePlayback
	if _state_playback != null:
		_state_playback.start(&"idle")
		_current_anim_state = &"idle"


func _travel_anim(target_state: StringName, speed_scale: float) -> void:
	if _anim_tree == null or _state_playback == null:
		return
	_anim_tree.set("parameters/TimeScale/scale", speed_scale)
	if _current_anim_state != target_state:
		_current_anim_state = target_state
		_state_playback.travel(target_state)


func _setup_bone_attachments() -> void:
	if _skeleton == null:
		return

	var resolved_head: String = _find_matching_bone(head_bone_name, ["head"])
	if not resolved_head.is_empty():
		_head_attachment = BoneAttachment3D.new()
		_head_attachment.name = "HeadBoneTracker"
		_head_attachment.bone_name = resolved_head
		_skeleton.add_child(_head_attachment)

	var resolved_chest: String = _find_matching_bone(chest_bone_name, ["spine2", "spine1", "spine"])
	if not resolved_chest.is_empty():
		_chest_attachment = BoneAttachment3D.new()
		_chest_attachment.name = "ChestBoneTracker"
		_chest_attachment.bone_name = resolved_chest
		_skeleton.add_child(_chest_attachment)


func _find_matching_bone(preferred: String, fallback_tokens: Array[String]) -> String:
	if _skeleton == null:
		return ""
	if _skeleton.find_bone(preferred) != -1:
		return preferred
	for bone_idx: int in range(_skeleton.get_bone_count()):
		var bname: String = _skeleton.get_bone_name(bone_idx)
		var low: String = bname.to_lower()
		for token: String in fallback_tokens:
			if low.ends_with(token) or low.contains("_" + token) or low.contains(":" + token):
				return bname
	return ""


func _sync_bone_tracked_nodes() -> void:
	if _head_attachment != null and head_hitbox != null and _is_alive:
		head_hitbox.global_position = _head_attachment.global_position + (global_basis * (head_hitbox_bone_offset * model_scale))

	if _chest_attachment != null:
		if body_hitbox != null and _is_alive:
			body_hitbox.global_position = _chest_attachment.global_position + (global_basis * (body_hitbox_bone_offset * model_scale))
		if containment_core != null and containment_core.visible:
			containment_core.global_position = _chest_attachment.global_position + (global_basis * (core_bone_offset * model_scale))


func _trigger_hit_flash(is_headshot: bool) -> void:
	_flash_timer = hit_flash_duration
	if _flash_material == null:
		return
	var col: Color = headshot_flash_color if is_headshot else body_flash_color
	_flash_material.set_shader_parameter("flash_color", col)
	_flash_material.set_shader_parameter("flash_amount", 1.0)
	if not _flash_active:
		_flash_active = true
		for mesh_inst: MeshInstance3D in _mesh_instances:
			mesh_inst.material_overlay = _flash_material


func _update_hit_flash(delta: float) -> void:
	if not _flash_active:
		return
	_flash_timer = maxf(0.0, _flash_timer - delta)
	var ratio: float = clampf(_flash_timer / maxf(hit_flash_duration, 0.01), 0.0, 1.0)
	if _flash_material != null:
		_flash_material.set_shader_parameter("flash_amount", ratio)
	if _flash_timer <= 0.0:
		_flash_active = false
		for mesh_inst: MeshInstance3D in _mesh_instances:
			mesh_inst.material_overlay = null


func _update_flinch_and_core(delta: float) -> void:
	if model_pivot != null and _is_alive:
		_flinch_pitch_deg = lerpf(_flinch_pitch_deg, 0.0, clampf(14.0 * delta, 0.0, 1.0))
		model_pivot.rotation_degrees.x = _flinch_pitch_deg

	if containment_core != null and _is_alive:
		_core_pulse_time += delta * 4.2
		var pulse: float = 0.85 + sin(_core_pulse_time) * 0.25
		if _core_light != null:
			_core_light.light_energy = _core_base_energy * pulse


func _update_groan_audio(delta: float) -> void:
	if audio_groan == null or groan_sfx == null:
		return
	_groan_timer -= delta
	if _groan_timer <= 0.0:
		_groan_timer = _rng.randf_range(groan_interval_min, groan_interval_max)
		if not audio_groan.playing:
			if not is_boss:
				var now_ms: int = Time.get_ticks_msec()
				if now_ms - _last_regular_groan_time_ms < MIN_REGULAR_GROAN_GAP_MS:
					return
				_last_regular_groan_time_ms = now_ms
			_play_groan(groan_volume_db, _rng.randf_range(groan_pitch_min, groan_pitch_max))


func _play_groan(volume_db_val: float, pitch_val: float) -> void:
	if audio_groan == null or groan_sfx == null:
		return
	audio_groan.volume_db = volume_db_val
	audio_groan.pitch_scale = pitch_val
	audio_groan.play()


func _find_player_target() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if not players.is_empty() and players[0] is Node3D:
		_target_player = players[0] as Node3D


func _on_player_died() -> void:
	_player_downed = true
	if _is_alive:
		_state = AIState.IDLE
		_attack_hit_applied = true
		velocity.x = 0.0
		velocity.z = 0.0
		if nav_agent != null and nav_agent.avoidance_enabled:
			nav_agent.set_velocity(Vector3.ZERO)
