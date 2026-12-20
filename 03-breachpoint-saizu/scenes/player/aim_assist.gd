class_name AimAssist
extends Node
## Controller Aim Assist module providing reticle slowdown, gentle rotational magnetism,
## and ADS chest/target snap. All feel parameters are exposed for Inspector calibration.

@export_group("General")
@export var enabled: bool = true
@export var gamepad_only: bool = true
@export_range(5.0, 100.0, 1.0) var max_assist_range: float = 42.0
@export_flags_3d_physics var los_occlusion_mask: int = 1 # Layer 1: World

@export_group("Reticle Slowdown")
@export_range(1.0, 15.0, 0.25) var slowdown_cone_deg: float = 6.5
@export_range(0.15, 1.0, 0.05) var slowdown_factor: float = 0.45
@export_range(2.0, 30.0, 0.5) var slowdown_blend_speed: float = 14.0

@export_group("Magnetism")
@export var magnetism_enabled: bool = true
@export_range(1.0, 12.0, 0.25) var magnetism_cone_deg: float = 5.5
@export_range(0.0, 12.0, 0.25) var magnetism_strength: float = 4.2
@export var require_player_input_for_magnetism: bool = true

@export_group("ADS Snap")
@export var ads_snap_enabled: bool = true
@export_range(2.0, 16.0, 0.5) var ads_snap_cone_deg: float = 8.5
@export_range(0.05, 0.35, 0.01) var ads_snap_duration: float = 0.14
@export_range(0.1, 1.0, 0.05) var ads_snap_strength: float = 0.85

var current_sensitivity_multiplier: float = 1.0
var has_active_target: bool = false
var is_head_aligned: bool = false

var _snap_target: HitboxArea = null
var _snap_time_remaining: float = 0.0
var _last_reported_target: bool = false
var _last_reported_head: bool = false


func trigger_ads_snap(camera: Camera3D, is_gamepad: bool) -> void:
	if not enabled or not ads_snap_enabled:
		return
	if gamepad_only and not is_gamepad:
		return
	if camera == null:
		return

	# Prefer body/chest hitbox for natural CoD-style ADS snap, unless aiming right on head
	var best: Dictionary = _find_best_target(camera, ads_snap_cone_deg, true)
	if best.is_empty():
		_snap_target = null
		_snap_time_remaining = 0.0
		return

	_snap_target = best["hitbox"] as HitboxArea
	_snap_time_remaining = ads_snap_duration


func cancel_ads_snap() -> void:
	_snap_target = null
	_snap_time_remaining = 0.0


func compute_assist(
	delta: float,
	camera: Camera3D,
	is_gamepad: bool,
	has_movement_or_look_input: bool
) -> Dictionary:
	var yaw_delta: float = 0.0
	var pitch_delta: float = 0.0
	var target_slowdown: float = 1.0
	has_active_target = false
	is_head_aligned = false

	var allow_assist: bool = enabled and (not gamepad_only or is_gamepad) and camera != null
	if allow_assist:
		var search_cone: float = maxf(slowdown_cone_deg, magnetism_cone_deg)
		var best: Dictionary = _find_best_target(camera, search_cone, false)

		if not best.is_empty():
			var angle_deg: float = float(best["angle_deg"])
			var hitbox: HitboxArea = best["hitbox"] as HitboxArea
			has_active_target = angle_deg <= slowdown_cone_deg
			is_head_aligned = has_active_target and hitbox.is_headshot_zone

			if angle_deg <= slowdown_cone_deg:
				var proximity: float = 1.0 - clampf(angle_deg / maxf(slowdown_cone_deg, 0.01), 0.0, 1.0)
				# Smooth ramp: strongest slowdown near center of target
				target_slowdown = lerpf(1.0, slowdown_factor, clampf(proximity * 1.45, 0.0, 1.0))

			# Gentle rotational magnetism while actively aiming or strafing
			if magnetism_enabled and angle_deg <= magnetism_cone_deg:
				if not require_player_input_for_magnetism or has_movement_or_look_input:
					var offsets: Vector2 = _compute_angle_offsets(camera, hitbox.get_aim_point())
					var falloff: float = 1.0 - clampf(angle_deg / maxf(magnetism_cone_deg, 0.01), 0.0, 1.0)
					var step_weight: float = clampf(magnetism_strength * falloff * delta, 0.0, 0.35)
					yaw_delta += offsets.x * step_weight
					pitch_delta += offsets.y * step_weight

		# Active ADS snap glide overrides/boosts pull briefly on LT/L2 press
		if _snap_time_remaining > 0.0 and is_instance_valid(_snap_target) and _snap_target.is_target_alive():
			_snap_time_remaining = maxf(0.0, _snap_time_remaining - delta)
			var snap_offsets: Vector2 = _compute_angle_offsets(camera, _snap_target.get_aim_point())
			var snap_rate: float = clampf((ads_snap_strength / maxf(ads_snap_duration, 0.02)) * delta * 2.2, 0.0, 0.55)
			yaw_delta = snap_offsets.x * snap_rate
			pitch_delta = snap_offsets.y * snap_rate
			has_active_target = true
		elif _snap_time_remaining > 0.0:
			cancel_ads_snap()

	current_sensitivity_multiplier = lerpf(
		current_sensitivity_multiplier,
		target_slowdown,
		clampf(slowdown_blend_speed * delta, 0.0, 1.0)
	)

	if has_active_target != _last_reported_target or is_head_aligned != _last_reported_head:
		_last_reported_target = has_active_target
		_last_reported_head = is_head_aligned
		Events.aim_assist_target_changed.emit(has_active_target, is_head_aligned)

	return {
		"sensitivity_multiplier": current_sensitivity_multiplier,
		"yaw_delta": yaw_delta,
		"pitch_delta": pitch_delta,
		"has_target": has_active_target,
	}


func _find_best_target(camera: Camera3D, max_cone_deg: float, prefer_body_on_snap: bool) -> Dictionary:
	var targets: Array[Node] = get_tree().get_nodes_in_group("aim_assist_targets")
	if targets.is_empty():
		return {}

	var cam_pos: Vector3 = camera.global_position
	var cam_forward: Vector3 = -camera.global_basis.z.normalized()
	var best_score: float = INF
	var best_result: Dictionary = {}

	var space_state: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state

	for node: Node in targets:
		if not (node is HitboxArea):
			continue
		var hitbox: HitboxArea = node as HitboxArea
		if not is_instance_valid(hitbox) or not hitbox.is_visible_in_tree():
			continue
		if not hitbox.is_target_alive():
			continue

		var aim_point: Vector3 = hitbox.get_aim_point()
		var to_target: Vector3 = aim_point - cam_pos
		var distance: float = to_target.length()
		if distance < 0.75 or distance > max_assist_range:
			continue

		var dir: Vector3 = to_target / distance
		var dot_val: float = clampf(cam_forward.dot(dir), -1.0, 1.0)
		var angle_deg: float = rad_to_deg(acos(dot_val))
		if angle_deg > max_cone_deg:
			continue

		# Check line of sight against World geometry only so we never track through walls
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(cam_pos, aim_point, los_occlusion_mask)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var occlusion_hit: Dictionary = space_state.intersect_ray(query)
		if not occlusion_hit.is_empty():
			var hit_dist: float = cam_pos.distance_to(occlusion_hit["position"] as Vector3)
			if hit_dist < distance - 0.35:
				continue

		# Score: lower is better (primarily angular closeness, weighted by priority)
		var priority_bias: float = maxf(hitbox.aim_assist_priority, 0.1)
		if prefer_body_on_snap and not hitbox.is_headshot_zone:
			priority_bias *= 1.25
		var score: float = angle_deg / priority_bias

		if score < best_score:
			best_score = score
			best_result = {
				"hitbox": hitbox,
				"angle_deg": angle_deg,
				"distance": distance,
			}

	return best_result


func _compute_angle_offsets(camera: Camera3D, target_world_pos: Vector3) -> Vector2:
	# Convert world target point into camera-local space (-Z is straight ahead, +X is right, +Y is up)
	var local_dir: Vector3 = camera.to_local(target_world_pos).normalized()
	# Positive yaw_delta rotates player left (+Y), negative rotates right (-Y)
	var yaw_needed: float = atan2(-local_dir.x, -local_dir.z)
	# Positive pitch_delta tilts camera up (+X), negative tilts down (-X)
	var horiz: float = sqrt(local_dir.x * local_dir.x + local_dir.z * local_dir.z)
	var pitch_needed: float = atan2(local_dir.y, maxf(horiz, 0.0001))
	return Vector2(yaw_needed, pitch_needed)
