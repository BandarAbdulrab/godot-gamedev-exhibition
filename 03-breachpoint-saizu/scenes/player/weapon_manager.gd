class_name WeaponManager
extends Node3D
## Manages the 3 real weapon viewmodels (Pistol, Rifle, Shotgun), procedural animations
## (sway, bob, recoil kick, ADS zoom, reload tilt), hitscan shooting, muzzle flash, and SFX.

@export_group("Weapons")
@export var weapons: Array[WeaponData] = []
@export var starting_weapon_index: int = 0

@export_group("Procedural Sway & Bob")
@export_range(0.0, 0.08, 0.002) var sway_amount: float = 0.022
@export_range(2.0, 20.0, 0.5) var sway_smoothness: float = 10.0
@export_range(0.0, 0.05, 0.002) var bob_amount_x: float = 0.012
@export_range(0.0, 0.05, 0.002) var bob_amount_y: float = 0.014
@export_range(4.0, 18.0, 0.5) var bob_frequency: float = 9.0
@export_range(4.0, 25.0, 0.5) var recoil_return_speed: float = 14.0

@export_group("Muzzle Flash & Tracers")
@export_range(0.01, 0.15, 0.005) var muzzle_flash_duration: float = 0.045
@export_range(0.5, 10.0, 0.25) var muzzle_light_energy: float = 3.8
@export var show_tracers: bool = true
@export var show_impact_marks: bool = true

@export_group("Hit Audio")
@export var hitmarker_sfx: AudioStream
@export var headshot_impact_sfx: AudioStream
@export var headshot_ding_sfx: AudioStream

@export_group("Collision Mask")
@export_flags_3d_physics var hitscan_mask: int = 13 # Layers 1 (World) + 3 (EnemyBody) + 4 (EnemyHead)

@onready var weapon_pivot: Node3D = $WeaponPivot
@onready var muzzle_light: OmniLight3D = $WeaponPivot/MuzzleLight
@onready var muzzle_flash_mesh: MeshInstance3D = $WeaponPivot/MuzzleLight/MuzzleFlashMesh
@onready var sfx_fire: AudioStreamPlayer = $SfxFire
@onready var sfx_reload: AudioStreamPlayer = $SfxReload
@onready var sfx_hitmarker: AudioStreamPlayer = $SfxHitmarker
@onready var sfx_headshot_impact: AudioStreamPlayer = $SfxHeadshotImpact
@onready var sfx_headshot_ding: AudioStreamPlayer = $SfxHeadshotDing

var current_index: int = 0
var ads_progress: float = 0.0
var is_reloading: bool = false
var is_input_locked: bool = false

var _player: PlayerController = null
var _camera: Camera3D = null
var _weapon_nodes: Array[Node3D] = []
var _mag_ammo: Array[int] = []
var _reserve_ammo: Array[int] = []
var _unlocked: Array[bool] = []

var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _reload_duration_current: float = 1.0
var _swap_timer: float = 0.0
var _muzzle_timer: float = 0.0
var _current_bloom_deg: float = 0.0

var _sway_offset: Vector3 = Vector3.ZERO
var _recoil_pos_offset: Vector3 = Vector3.ZERO
var _recoil_rot_deg: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0
var _was_ads_reported: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

const MAX_ACTIVE_IMPACT_MARKS: int = 36
var _shared_tracer_mesh: CylinderMesh = null
var _shared_impact_mesh: SphereMesh = null
var _active_impact_marks: Array[MeshInstance3D] = []


func _ready() -> void:
	_rng.randomize()
	_camera = get_parent() as Camera3D
	if _camera != null and _camera.get_parent() != null:
		_player = _camera.get_parent().get_parent() as PlayerController

	muzzle_light.visible = false
	muzzle_light.light_energy = 0.0
	muzzle_light.shadow_enabled = false # Exhibition RTX 3050 rule: never shadow-cast muzzle light
	if muzzle_flash_mesh != null:
		muzzle_flash_mesh.visible = false

	_init_shared_fx_meshes()
	_build_weapon_models()
	if weapons.size() > 0:
		equip_weapon(clampi(starting_weapon_index, 0, weapons.size() - 1), true)
		call_deferred("_emit_current_weapon_state")


func _exit_tree() -> void:
	_active_impact_marks.clear()


func _init_shared_fx_meshes() -> void:
	_shared_tracer_mesh = CylinderMesh.new()
	_shared_tracer_mesh.top_radius = 0.004
	_shared_tracer_mesh.bottom_radius = 0.004
	_shared_tracer_mesh.height = 1.0
	_shared_tracer_mesh.radial_segments = 4
	_shared_tracer_mesh.rings = 1

	_shared_impact_mesh = SphereMesh.new()
	_shared_impact_mesh.radius = 0.03
	_shared_impact_mesh.height = 0.06
	_shared_impact_mesh.radial_segments = 6
	_shared_impact_mesh.rings = 3


func _process(delta: float) -> void:
	if weapons.is_empty():
		return

	_handle_weapon_inputs()
	_update_timers(delta)
	_update_procedural_pose(delta)
	_update_crosshair_spread(delta)


func get_current_weapon() -> WeaponData:
	if weapons.is_empty():
		return null
	return weapons[current_index]


func get_target_fov(base_fov: float, sprint_fov_bonus: float, is_sprinting: bool) -> float:
	var w: WeaponData = get_current_weapon()
	if w == null:
		return base_fov
	var hip_fov: float = base_fov + (sprint_fov_bonus if is_sprinting else 0.0)
	return lerpf(hip_fov, w.ads_fov, ads_progress)


func equip_weapon(index: int, instant: bool = false) -> void:
	if index < 0 or index >= weapons.size():
		return
	if not _unlocked[index]:
		return
	if index == current_index and not instant:
		return

	# Cancel any in-progress reload when switching weapons
	if is_reloading:
		is_reloading = false
		_reload_timer = 0.0
		sfx_reload.stop()

	current_index = index
	for i: int in range(_weapon_nodes.size()):
		if _weapon_nodes[i] != null:
			_weapon_nodes[i].visible = (i == current_index)

	var w: WeaponData = weapons[current_index]
	muzzle_light.position = w.muzzle_offset
	_current_bloom_deg = 0.0
	_swap_timer = 0.0 if instant else 0.24
	_emit_current_weapon_state()


func _emit_current_weapon_state() -> void:
	if weapons.is_empty():
		return
	var w: WeaponData = weapons[current_index]
	Events.weapon_loadout_changed.emit(get_unlocked_slots())
	Events.weapon_switched.emit(
		w.weapon_name,
		current_index,
		_mag_ammo[current_index],
		_reserve_ammo[current_index],
		w.mag_size
	)


func set_input_locked(locked: bool) -> void:
	is_input_locked = locked
	if locked and is_reloading:
		is_reloading = false
		_reload_timer = 0.0
		sfx_reload.stop()


func is_weapon_unlocked(index: int) -> bool:
	if index < 0 or index >= _unlocked.size():
		return false
	return _unlocked[index]


func get_unlocked_slots() -> Array[bool]:
	var slots: Array[bool] = []
	slots.assign(_unlocked)
	return slots


func get_weapon_name(index: int) -> String:
	if index < 0 or index >= weapons.size() or weapons[index] == null:
		return ""
	return weapons[index].weapon_name


func is_current_weapon_ammo_full() -> bool:
	if weapons.is_empty():
		return true
	var w: WeaponData = weapons[current_index]
	return _mag_ammo[current_index] >= w.mag_size and _reserve_ammo[current_index] >= w.max_reserve


func set_arena_pistol_only_loadout() -> void:
	if weapons.is_empty():
		return
	for i: int in range(_unlocked.size()):
		_unlocked[i] = (i == 0)
	equip_weapon(0, true)
	Events.weapon_loadout_changed.emit(get_unlocked_slots())


func refill_current_weapon_ammo() -> void:
	if weapons.is_empty():
		return
	var w: WeaponData = weapons[current_index]
	_mag_ammo[current_index] = w.mag_size
	_reserve_ammo[current_index] = w.max_reserve
	Events.weapon_ammo_changed.emit(_mag_ammo[current_index], _reserve_ammo[current_index], w.mag_size)


func unlock_weapon(index: int, auto_equip: bool = true) -> void:
	if index < 0 or index >= weapons.size():
		return
	_unlocked[index] = true
	var w: WeaponData = weapons[index]
	_mag_ammo[index] = w.mag_size
	_reserve_ammo[index] = w.max_reserve
	Events.weapon_loadout_changed.emit(get_unlocked_slots())
	Events.weapon_unlocked.emit(index, w.weapon_name)
	if auto_equip:
		equip_weapon(index, false)


func _build_weapon_models() -> void:
	_weapon_nodes.clear()
	_mag_ammo.clear()
	_reserve_ammo.clear()
	_unlocked.clear()

	for i: int in range(weapons.size()):
		var w: WeaponData = weapons[i]
		_mag_ammo.append(w.mag_size)
		_reserve_ammo.append(w.starting_reserve)
		_unlocked.append(w.unlocked_by_default)

		var holder: Node3D = Node3D.new()
		holder.name = "WeaponModel_%d_%s" % [i, w.weapon_name.replace(" ", "_")]
		weapon_pivot.add_child(holder)

		if w.model_scene != null:
			var raw_instance: Node = w.model_scene.instantiate()
			var final_node: Node3D = null

			if not w.isolate_node_name.is_empty():
				var found: Node = raw_instance.find_child(w.isolate_node_name, true, false)
				if found is Node3D:
					var parent_node: Node = found.get_parent()
					if parent_node != null:
						parent_node.remove_child(found)
					final_node = found as Node3D
					if w.reset_isolated_transform:
						final_node.transform = Transform3D.IDENTITY
					raw_instance.free()
				else:
					final_node = raw_instance as Node3D
			else:
				final_node = raw_instance as Node3D

			if final_node != null:
				holder.add_child(final_node)
				_clean_viewmodel_subtree(final_node, w.hide_node_keywords)

		holder.scale = w.model_scale
		holder.rotation_degrees = w.model_rotation_deg
		holder.visible = false
		_weapon_nodes.append(holder)


func _clean_viewmodel_subtree(root: Node, hide_keywords: PackedStringArray) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var current: Node = stack.pop_back()
		var lower_name: String = current.name.to_lower()

		var should_hide: bool = false
		for kw: String in hide_keywords:
			if not kw.is_empty() and lower_name.contains(kw.to_lower()):
				should_hide = true
				break

		if should_hide and current is Node3D:
			(current as Node3D).visible = false
			continue

		if current is GeometryInstance3D:
			# Prevent viewmodel from casting giant face shadows or clipping artifacts
			(current as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		for child: Node in current.get_children():
			stack.append(child)


func _handle_weapon_inputs() -> void:
	if is_input_locked:
		return

	# Direct slot keys / D-pad
	if Input.is_action_just_pressed("weapon_slot_1"):
		equip_weapon(0)
	elif Input.is_action_just_pressed("weapon_slot_2"):
		equip_weapon(1)
	elif Input.is_action_just_pressed("weapon_slot_3"):
		equip_weapon(2)
	elif Input.is_action_just_pressed("weapon_next"):
		_cycle_weapon(1)
	elif Input.is_action_just_pressed("weapon_prev"):
		_cycle_weapon(-1)

	if Input.is_action_just_pressed("reload"):
		# On Gamepad, [X] / [Square] is shared between Interact and Reload:
		# prioritize nearby terminal interaction so buying never accidentally starts a reload.
		var gamepad_interacting: bool = (
			_player != null
			and _player.is_using_gamepad
			and (GameState.has_active_interactable() or GameState.was_interact_consumed_this_frame())
		)
		if not gamepad_interacting:
			_try_start_reload()

	var w: WeaponData = get_current_weapon()
	if w == null:
		return

	var wants_fire: bool = Input.is_action_pressed("fire") if w.is_automatic else Input.is_action_just_pressed("fire")
	if wants_fire and _fire_cooldown <= 0.0 and not is_reloading and _swap_timer <= 0.0:
		_try_fire()


func _cycle_weapon(direction: int) -> void:
	if weapons.size() <= 1:
		return
	for step: int in range(1, weapons.size()):
		var candidate: int = (current_index + direction * step) % weapons.size()
		if candidate < 0:
			candidate += weapons.size()
		if _unlocked[candidate]:
			equip_weapon(candidate)
			return


func _try_fire() -> void:
	var w: WeaponData = get_current_weapon()
	if w == null:
		return

	if _mag_ammo[current_index] <= 0:
		_fire_cooldown = 0.22
		if w.dry_fire_sfx != null:
			sfx_fire.stream = w.dry_fire_sfx
			sfx_fire.pitch_scale = 1.0
			sfx_fire.volume_db = -4.0
			sfx_fire.play()
		Events.weapon_dry_fire.emit()
		if _reserve_ammo[current_index] > 0:
			_try_start_reload()
		return

	_mag_ammo[current_index] -= 1
	_fire_cooldown = 60.0 / maxf(w.fire_rate_rpm, 1.0)

	# Play weapon shot SFX with subtle random pitch variation
	if w.fire_sfx != null:
		sfx_fire.stream = w.fire_sfx
		sfx_fire.pitch_scale = _rng.randf_range(w.fire_pitch_min, w.fire_pitch_max)
		sfx_fire.volume_db = w.fire_volume_db
		sfx_fire.play()

	# Trigger muzzle flash OmniLight3D + star mesh
	_trigger_muzzle_flash()

	# Perform hitscan raycast(s)
	_fire_hitscan_pellets(w)

	# Apply procedural recoil kick to viewmodel + camera
	var ads_mult: float = lerpf(1.0, w.ads_recoil_multiplier, ads_progress)
	_recoil_pos_offset.z += w.model_kick_back * ads_mult
	_recoil_pos_offset.y += w.model_kick_back * 0.18 * ads_mult
	_recoil_rot_deg.x += w.model_kick_up_deg * ads_mult
	_recoil_rot_deg.z += _rng.randf_range(-1.8, 1.8) * ads_mult

	if _player != null:
		var yaw_kick: float = _rng.randf_range(-w.recoil_yaw_deg, w.recoil_yaw_deg) * ads_mult
		_player.apply_camera_recoil(w.recoil_pitch_deg * ads_mult, yaw_kick)

	_current_bloom_deg = minf(w.max_bloom_deg, _current_bloom_deg + w.spread_per_shot_deg)

	Events.weapon_fired.emit(w.weapon_name, _mag_ammo[current_index], _reserve_ammo[current_index], w.spread_per_shot_deg)
	Events.weapon_ammo_changed.emit(_mag_ammo[current_index], _reserve_ammo[current_index], w.mag_size)

	# Auto-reload when magazine hits 0 (smooth arcade feel)
	if _mag_ammo[current_index] <= 0 and _reserve_ammo[current_index] > 0:
		_try_start_reload()


func _fire_hitscan_pellets(w: WeaponData) -> void:
	if _camera == null:
		return

	var space_state: PhysicsDirectSpaceState3D = _camera.get_world_3d().direct_space_state
	var origin: Vector3 = _camera.global_position
	var forward: Vector3 = -_camera.global_basis.z
	var right: Vector3 = _camera.global_basis.x
	var up: Vector3 = _camera.global_basis.y

	var base_spread: float = lerpf(w.hip_spread_deg, w.ads_spread_deg, ads_progress)
	var total_spread_deg: float = base_spread + _current_bloom_deg * lerpf(1.0, 0.45, ads_progress)

	var any_hit: bool = false
	var any_headshot: bool = false
	var any_kill: bool = false
	var accumulated_damage: float = 0.0
	var primary_hit_pos: Vector3 = origin + forward * 15.0

	var exclude_rids: Array[RID] = []
	if _player != null:
		exclude_rids.append(_player.get_rid())

	var muzzle_world: Vector3 = muzzle_light.global_position

	for pellet_idx: int in range(w.pellets_per_shot):
		var spread_rad: float = deg_to_rad(total_spread_deg)
		var angle: float = _rng.randf_range(0.0, TAU)
		var radius: float = sqrt(_rng.randf()) * spread_rad
		# Keep first pellet tighter when aiming down sights on single-shot weapons
		if w.pellets_per_shot == 1 and ads_progress > 0.85:
			radius *= 0.35

		var dir: Vector3 = (forward + right * (cos(angle) * tan(radius)) + up * (sin(angle) * tan(radius))).normalized()
		var target_end: Vector3 = origin + dir * w.range_meters

		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(origin, target_end, hitscan_mask)
		query.collide_with_areas = true
		query.collide_with_bodies = true
		query.exclude = exclude_rids

		var result: Dictionary = space_state.intersect_ray(query)
		if result.is_empty():
			if show_tracers:
				_spawn_tracer(muzzle_world, origin + dir * minf(w.range_meters, 45.0))
			continue

		var hit_pos: Vector3 = result["position"] as Vector3
		var hit_normal: Vector3 = result["normal"] as Vector3
		var collider: Object = result["collider"]

		if show_tracers:
			_spawn_tracer(muzzle_world, hit_pos)

		if collider is HitboxArea:
			var hitbox: HitboxArea = collider as HitboxArea
			var hit_info: Dictionary = hitbox.receive_hit(
				w.damage_per_pellet, hit_pos, hit_normal, w.headshot_multiplier
			)
			any_hit = true
			accumulated_damage += float(hit_info.get("damage", w.damage_per_pellet))
			if bool(hit_info.get("is_headshot", false)):
				any_headshot = true
			if bool(hit_info.get("is_kill", false)):
				any_kill = true
			primary_hit_pos = hit_pos
		elif show_impact_marks:
			_spawn_world_impact(hit_pos, hit_normal)

	if any_hit:
		_play_hit_feedback_sfx(any_headshot)
		Events.hit_registered.emit(any_headshot, any_kill, accumulated_damage, primary_hit_pos)


func _play_hit_feedback_sfx(is_headshot: bool) -> void:
	if is_headshot:
		if headshot_impact_sfx != null:
			sfx_headshot_impact.stream = headshot_impact_sfx
			sfx_headshot_impact.pitch_scale = _rng.randf_range(0.96, 1.04)
			sfx_headshot_impact.play()
		if headshot_ding_sfx != null:
			sfx_headshot_ding.stream = headshot_ding_sfx
			sfx_headshot_ding.pitch_scale = _rng.randf_range(0.98, 1.03)
			sfx_headshot_ding.play()
	else:
		if hitmarker_sfx != null:
			sfx_hitmarker.stream = hitmarker_sfx
			sfx_hitmarker.pitch_scale = _rng.randf_range(0.95, 1.05)
			sfx_hitmarker.play()


func _try_start_reload() -> void:
	if is_reloading or _swap_timer > 0.0:
		return
	var w: WeaponData = get_current_weapon()
	if w == null:
		return
	if _mag_ammo[current_index] >= w.mag_size or _reserve_ammo[current_index] <= 0:
		return

	is_reloading = true
	var reload_mult: float = GameState.get_reload_time_multiplier()
	_reload_duration_current = maxf(0.25, w.reload_time * reload_mult)
	_reload_timer = _reload_duration_current
	if w.reload_sfx != null:
		sfx_reload.stream = w.reload_sfx
		sfx_reload.pitch_scale = clampf(1.0 / maxf(reload_mult, 0.5), 1.0, 1.45)
		sfx_reload.play()

	Events.weapon_reload_started.emit(_reload_duration_current)


func _finish_reload() -> void:
	var w: WeaponData = get_current_weapon()
	is_reloading = false
	if w == null:
		return

	var needed: int = w.mag_size - _mag_ammo[current_index]
	var taken: int = mini(needed, _reserve_ammo[current_index])
	_mag_ammo[current_index] += taken
	_reserve_ammo[current_index] -= taken

	Events.weapon_reload_finished.emit(_mag_ammo[current_index], _reserve_ammo[current_index])
	Events.weapon_ammo_changed.emit(_mag_ammo[current_index], _reserve_ammo[current_index], w.mag_size)


func _trigger_muzzle_flash() -> void:
	_muzzle_timer = muzzle_flash_duration
	muzzle_light.visible = true
	muzzle_light.light_energy = muzzle_light_energy
	if muzzle_flash_mesh != null:
		muzzle_flash_mesh.visible = true
		muzzle_flash_mesh.rotation.z = _rng.randf_range(0.0, TAU)
		var flash_scale: float = _rng.randf_range(0.85, 1.3)
		muzzle_flash_mesh.scale = Vector3.ONE * flash_scale


func _update_timers(delta: float) -> void:
	if _fire_cooldown > 0.0:
		_fire_cooldown = maxf(0.0, _fire_cooldown - delta)

	if _swap_timer > 0.0:
		_swap_timer = maxf(0.0, _swap_timer - delta)

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			_finish_reload()

	if _muzzle_timer > 0.0:
		_muzzle_timer -= delta
		if _muzzle_timer <= 0.0:
			muzzle_light.visible = false
			muzzle_light.light_energy = 0.0
			if muzzle_flash_mesh != null:
				muzzle_flash_mesh.visible = false

	var w: WeaponData = get_current_weapon()
	if w != null and _current_bloom_deg > 0.0:
		_current_bloom_deg = maxf(0.0, _current_bloom_deg - w.bloom_recovery_speed * delta)


func _update_procedural_pose(delta: float) -> void:
	var w: WeaponData = get_current_weapon()
	if w == null:
		return

	var wants_ads: bool = not is_input_locked and Input.is_action_pressed("ads") and not is_reloading and _swap_timer <= 0.0
	var target_ads: float = 1.0 if wants_ads else 0.0
	ads_progress = lerpf(ads_progress, target_ads, clampf(w.ads_speed * delta, 0.0, 1.0))

	if wants_ads != _was_ads_reported:
		_was_ads_reported = wants_ads
		Events.weapon_ads_changed.emit(wants_ads, ads_progress)

	# Weapon sway from camera look input
	var look_delta: Vector2 = _player.last_look_input if _player != null else Vector2.ZERO
	var sway_scale: float = lerpf(1.0, 0.22, ads_progress)
	var target_sway: Vector3 = Vector3(
		clampf(look_delta.x * sway_amount * sway_scale, -0.05, 0.05),
		clampf(look_delta.y * sway_amount * sway_scale, -0.04, 0.04),
		0.0
	)
	_sway_offset = _sway_offset.lerp(target_sway, clampf(sway_smoothness * delta, 0.0, 1.0))

	# Movement figure-8 weapon bob
	var move_ratio: float = _player.get_horizontal_speed_ratio() if _player != null else 0.0
	var is_on_floor: bool = _player.is_on_floor() if _player != null else true
	var bob_offset: Vector3 = Vector3.ZERO
	if is_on_floor and move_ratio > 0.08:
		var bob_mult: float = lerpf(1.0, 0.18, ads_progress)
		_bob_phase += delta * bob_frequency * (0.75 + move_ratio * 0.85)
		bob_offset.x = cos(_bob_phase * 0.5) * bob_amount_x * move_ratio * bob_mult
		bob_offset.y = absf(sin(_bob_phase)) * bob_amount_y * move_ratio * bob_mult
	else:
		_bob_phase = lerpf(_bob_phase, 0.0, clampf(6.0 * delta, 0.0, 1.0))

	# Tactical sprint tilt
	var sprint_pos: Vector3 = Vector3.ZERO
	var sprint_rot: Vector3 = Vector3.ZERO
	if _player != null and _player.is_sprinting and not is_reloading:
		sprint_pos = Vector3(-0.04, -0.06, 0.03)
		sprint_rot = Vector3(-12.0, 26.0, 14.0)

	# Reload tilt animation (dip down-left smoothly and recover before finish)
	var reload_pos: Vector3 = Vector3.ZERO
	var reload_rot: Vector3 = Vector3.ZERO
	if is_reloading:
		var t_norm: float = 1.0 - clampf(_reload_timer / maxf(_reload_duration_current, 0.05), 0.0, 1.0)
		var curve: float = sin(t_norm * PI)
		reload_pos = Vector3(-0.06 * curve, -0.16 * curve, 0.04 * curve)
		reload_rot = Vector3(-28.0 * curve, 18.0 * curve, 36.0 * curve)

	# Swap dip animation
	var swap_pos: Vector3 = Vector3.ZERO
	var swap_rot: Vector3 = Vector3.ZERO
	if _swap_timer > 0.0:
		var swap_norm: float = clampf(_swap_timer / 0.24, 0.0, 1.0)
		swap_pos = Vector3(0.0, -0.24 * swap_norm, 0.06 * swap_norm)
		swap_rot = Vector3(-35.0 * swap_norm, 0.0, 0.0)

	# Spring recoil back toward rest
	var recoil_weight: float = clampf(recoil_return_speed * delta, 0.0, 1.0)
	_recoil_pos_offset = _recoil_pos_offset.lerp(Vector3.ZERO, recoil_weight)
	_recoil_rot_deg = _recoil_rot_deg.lerp(Vector3.ZERO, recoil_weight)

	# Combine base hip/ADS position with all procedural offsets
	var base_pos: Vector3 = w.hip_position.lerp(w.ads_position, ads_progress)
	var final_pos: Vector3 = base_pos + _sway_offset + bob_offset + _recoil_pos_offset + sprint_pos + reload_pos + swap_pos
	var final_rot_deg: Vector3 = _recoil_rot_deg + sprint_rot + reload_rot + swap_rot

	weapon_pivot.position = weapon_pivot.position.lerp(final_pos, clampf(24.0 * delta, 0.0, 1.0))
	weapon_pivot.rotation_degrees = weapon_pivot.rotation_degrees.lerp(final_rot_deg, clampf(22.0 * delta, 0.0, 1.0))


func _update_crosshair_spread(delta: float) -> void:
	var w: WeaponData = get_current_weapon()
	if w == null:
		return
	var base_spread: float = lerpf(w.hip_spread_deg, w.ads_spread_deg, ads_progress)
	var move_bonus: float = (_player.get_horizontal_speed_ratio() * 1.4 if _player != null else 0.0) * (1.0 - ads_progress)
	var spread_deg: float = base_spread + _current_bloom_deg + move_bonus
	var spread_px: float = clampf(spread_deg * 8.5, 4.0, 95.0)
	Events.crosshair_spread_updated.emit(spread_px)


func _spawn_tracer(start_pos: Vector3, end_pos: Vector3) -> void:
	var dist: float = start_pos.distance_to(end_pos)
	if dist < 0.6 or _shared_tracer_mesh == null:
		return

	var scene_root: Node = _player.get_parent() if (_player != null and _player.get_parent() != null) else get_tree().current_scene
	if scene_root == null:
		return

	var tracer: MeshInstance3D = MeshInstance3D.new()
	tracer.mesh = _shared_tracer_mesh
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.88, 0.55, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tracer.set_surface_override_material(0, mat)

	scene_root.add_child(tracer)

	var mid: Vector3 = start_pos.lerp(end_pos, 0.5)
	tracer.global_position = mid
	var dir: Vector3 = (end_pos - start_pos).normalized()
	if absf(dir.dot(Vector3.UP)) > 0.99:
		tracer.look_at(end_pos, Vector3.RIGHT)
	else:
		tracer.look_at(end_pos, Vector3.UP)
	tracer.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	tracer.scale = Vector3(1.0, minf(dist, 28.0), 1.0)

	var tween: Tween = tracer.create_tween()
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.06)
	tween.tween_callback(tracer.queue_free)


func _spawn_world_impact(hit_pos: Vector3, hit_normal: Vector3) -> void:
	if _shared_impact_mesh == null:
		return
	var scene_root: Node = _player.get_parent() if (_player != null and _player.get_parent() != null) else get_tree().current_scene
	if scene_root == null:
		return

	# Prune freed entries and cap concurrent impact marks for 6-hour Wave 8+ stability
	for i: int in range(_active_impact_marks.size() - 1, -1, -1):
		if not is_instance_valid(_active_impact_marks[i]):
			_active_impact_marks.remove_at(i)
	while _active_impact_marks.size() >= MAX_ACTIVE_IMPACT_MARKS:
		var oldest: MeshInstance3D = _active_impact_marks.pop_front() as MeshInstance3D
		if is_instance_valid(oldest):
			oldest.queue_free()

	var mark: MeshInstance3D = MeshInstance3D.new()
	mark.mesh = _shared_impact_mesh
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.14, 0.14, 0.95)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.25)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mark.set_surface_override_material(0, mat)

	scene_root.add_child(mark)
	mark.global_position = hit_pos + hit_normal * 0.01
	_active_impact_marks.append(mark)

	# Cool down glow quickly, then fade out and free (zero memory leak!)
	var tween: Tween = mark.create_tween()
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, 0.18)
	tween.tween_interval(2.5)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tween.tween_callback(mark.queue_free)
