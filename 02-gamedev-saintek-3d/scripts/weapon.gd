extends Node3D

@export var fire_cooldown: float = 0.20
@export var projectile_speed: float = 58.0
@export var projectile_damage: int = 1
@export var lock_on_range: float = 36.0
@export var hip_lock_cone_deg: float = 12.0
@export var ads_lock_cone_deg: float = 7.0

var player: CharacterBody3D = null
var camera_rig: Node = null

var _cooldown_timer: float = 0.0
var _aim_turn_timer: float = 0.0
var _recoil_z: float = 0.0
var _recoil_tilt: float = 0.0
var _flash_timer: float = 0.0
var _crosshair_bloom: float = 0.0

var _gun_pivot: Node3D = null
var _muzzle_point: Marker3D = null
var _muzzle_light: OmniLight3D = null
var _muzzle_flash_mesh: MeshInstance3D = null
var _laser_mesh: MeshInstance3D = null
var _laser_mat: StandardMaterial3D = null
var _skin: Node3D = null
var _proj_script: Script = null


func _ready() -> void:
	_proj_script = load("res://scripts/projectile.gd") as Script
	if player != null:
		_skin = player.find_child("SophiaSkin", true, false) as Node3D
	_build_blaster_model()


func _build_blaster_model() -> void:
	_gun_pivot = Node3D.new()
	_gun_pivot.name = "BlasterPivot"
	add_child(_gun_pivot)

	var shell_mat := StandardMaterial3D.new()
	shell_mat.albedo_color = Color(0.93, 0.96, 1.0)
	shell_mat.metallic = 0.4
	shell_mat.roughness = 0.25

	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color(0.14, 0.17, 0.24)
	dark_mat.metallic = 0.55
	dark_mat.roughness = 0.35

	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(1.0, 0.42, 0.10)
	trim_mat.metallic = 0.25
	trim_mat.roughness = 0.30

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(0.18, 0.95, 1.0)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(0.18, 0.95, 1.0)
	glow_mat.emission_energy_multiplier = 3.2

	# Main receiver
	var receiver := MeshInstance3D.new()
	var r_box := BoxMesh.new()
	r_box.size = Vector3(0.20, 0.22, 0.72)
	receiver.mesh = r_box
	receiver.material_override = shell_mat
	_gun_pivot.add_child(receiver)

	# Under-frame grip/core
	var under := MeshInstance3D.new()
	var u_box := BoxMesh.new()
	u_box.size = Vector3(0.15, 0.11, 0.56)
	under.mesh = u_box
	under.position = Vector3(0.0, -0.12, -0.02)
	under.material_override = dark_mat
	_gun_pivot.add_child(under)

	# Orange accent stripe
	var stripe := MeshInstance3D.new()
	var s_box := BoxMesh.new()
	s_box.size = Vector3(0.23, 0.075, 0.48)
	stripe.mesh = s_box
	stripe.position = Vector3(0.0, 0.02, 0.04)
	stripe.material_override = trim_mat
	_gun_pivot.add_child(stripe)

	# Glowing plasma barrel
	var barrel := MeshInstance3D.new()
	var b_cyl := CylinderMesh.new()
	b_cyl.top_radius = 0.062
	b_cyl.bottom_radius = 0.075
	b_cyl.height = 0.44
	barrel.mesh = b_cyl
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	barrel.position = Vector3(0.0, 0.02, -0.52)
	barrel.material_override = glow_mat
	_gun_pivot.add_child(barrel)

	# Muzzle ring
	var ring := MeshInstance3D.new()
	var r_torus := TorusMesh.new()
	r_torus.inner_radius = 0.075
	r_torus.outer_radius = 0.115
	ring.mesh = r_torus
	ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	ring.position = Vector3(0.0, 0.02, -0.72)
	ring.material_override = trim_mat
	_gun_pivot.add_child(ring)

	# Top glowing sight rail
	var rail := MeshInstance3D.new()
	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(0.07, 0.055, 0.50)
	rail.mesh = rail_box
	rail.position = Vector3(0.0, 0.14, -0.04)
	rail.material_override = glow_mat
	_gun_pivot.add_child(rail)

	_muzzle_point = Marker3D.new()
	_muzzle_point.position = Vector3(0.0, 0.02, -0.78)
	_gun_pivot.add_child(_muzzle_point)

	# Visual muzzle flash sphere
	_muzzle_flash_mesh = MeshInstance3D.new()
	var mf_sphere := SphereMesh.new()
	mf_sphere.radius = 0.18
	mf_sphere.height = 0.36
	_muzzle_flash_mesh.mesh = mf_sphere
	var mf_mat := StandardMaterial3D.new()
	mf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf_mat.albedo_color = Color(0.6, 1.0, 1.0)
	_muzzle_flash_mesh.material_override = mf_mat
	_muzzle_flash_mesh.position = Vector3(0.0, 0.02, -0.82)
	_muzzle_flash_mesh.visible = false
	_gun_pivot.add_child(_muzzle_flash_mesh)

	_muzzle_light = OmniLight3D.new()
	_muzzle_light.position = Vector3(0.0, 0.02, -0.86)
	_muzzle_light.light_color = Color(0.25, 0.95, 1.0)
	_muzzle_light.light_energy = 0.0
	_muzzle_light.omni_range = 6.5
	_gun_pivot.add_child(_muzzle_light)

	# Subtle laser sight beam (bright red-orange on target lock)
	_laser_mesh = MeshInstance3D.new()
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.02, 0.02, 1.0)
	_laser_mesh.mesh = l_box
	_laser_mat = StandardMaterial3D.new()
	_laser_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_laser_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_laser_mat.albedo_color = Color(0.2, 0.95, 1.0, 0.38)
	_laser_mesh.material_override = _laser_mat
	_gun_pivot.add_child(_laser_mesh)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return

	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return

	var is_ads: bool = false
	var in_capture_grace: bool = false
	if camera_rig != null:
		is_ads = bool(camera_rig.get("is_aiming"))
		in_capture_grace = float(camera_rig.get("capture_grace")) > 0.0

	var cam_fwd: Vector3 = -cam.global_transform.basis.z
	var flat_fwd := Vector3(cam_fwd.x, 0.0, cam_fwd.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	var cam_right: Vector3 = cam.global_transform.basis.x
	cam_right.y = 0.0
	if cam_right.length_squared() < 0.001:
		cam_right = Vector3.RIGHT
	else:
		cam_right = cam_right.normalized()

	# Smooth hover at Sophia's right side; shifts slightly tighter and forward when ADS
	var speed_bob: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 8.0, 0.0, 1.0)
	var bob_y: float = sin(Time.get_ticks_msec() * 0.007) * (0.03 + speed_bob * 0.035)
	var side_off: float = 0.78 if is_ads else 0.88
	var fwd_off: float = 0.62 if is_ads else 0.42
	var height_off: float = 1.04 if is_ads else 0.98

	var target_pos: Vector3 = player.global_position + Vector3(0.0, height_off + bob_y, 0.0) + cam_right * side_off + flat_fwd * fwd_off
	global_position = global_position.lerp(target_pos, 1.0 - exp(-28.0 * delta))

	# Aim point: exact center crosshair raycast + gentle LOS-verified bat lock-on
	var assist_bonus: float = 4.0 if GameSettings.active_input_mode != "keyboard" else 0.0
	var cone_deg: float = (ads_lock_cone_deg if is_ads else hip_lock_cone_deg) + assist_bonus
	var locked_enemy: Node3D = _find_lock_on_enemy(cam, cone_deg)
	var aim_point: Vector3 = Vector3.ZERO
	if locked_enemy != null:
		aim_point = locked_enemy.global_position + Vector3(0.0, 0.28, 0.0)
		_laser_mat.albedo_color = Color(1.0, 0.28, 0.15, 0.85)
	else:
		aim_point = _get_crosshair_aim_point(cam)
		_laser_mat.albedo_color = Color(0.2, 0.95, 1.0, 0.50 if is_ads else 0.28)

	var look_dir: Vector3 = aim_point - global_position
	if look_dir.length_squared() > 0.01 and absf(look_dir.normalized().dot(Vector3.UP)) < 0.99:
		look_at(aim_point, Vector3.UP)

	# Rotate Sophia's visual model smoothly toward aim when ADS or recently fired
	if is_ads:
		_aim_turn_timer = 0.15
	if _aim_turn_timer > 0.0:
		_aim_turn_timer = maxf(_aim_turn_timer - delta, 0.0)
		if _skin != null and is_instance_valid(_skin):
			var target_skin_yaw: float = atan2(flat_fwd.x, flat_fwd.z)
			_skin.global_rotation.y = lerp_angle(_skin.global_rotation.y, target_skin_yaw, 1.0 - exp(-18.0 * delta))

	# Update laser beam from muzzle to aim point
	var muzzle_pos: Vector3 = _muzzle_point.global_position
	var laser_len: float = clampf(muzzle_pos.distance_to(aim_point), 0.4, 28.0)
	_laser_mesh.scale = Vector3(1.0, 1.0, laser_len)
	_laser_mesh.position = Vector3(0.0, 0.02, -0.78 - laser_len * 0.5)

	# Recoil + muzzle flash + crosshair bloom decay
	_recoil_z = lerpf(_recoil_z, 0.0, 1.0 - exp(-18.0 * delta))
	_recoil_tilt = lerpf(_recoil_tilt, 0.0, 1.0 - exp(-16.0 * delta))
	_gun_pivot.position.z = _recoil_z
	_gun_pivot.rotation.x = _recoil_tilt

	if _flash_timer > 0.0:
		_flash_timer -= delta
		var on: bool = _flash_timer > 0.0
		_muzzle_light.light_energy = 5.0 if on else 0.0
		_muzzle_flash_mesh.visible = on

	_crosshair_bloom = lerpf(_crosshair_bloom, 0.0, 1.0 - exp(-12.0 * delta))
	var game := get_tree().current_scene
	if game and game.has_method("update_crosshair"):
		game.update_crosshair(_crosshair_bloom, locked_enemy != null, is_ads)

	if _cooldown_timer > 0.0:
		_cooldown_timer -= delta

	var want_fire: bool = Input.is_action_pressed("shoot") or GameSettings.touch_shoot_pressed
	if not GameSettings.should_show_touch_controls() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not in_capture_grace:
		if Input.is_action_pressed("left_click") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			want_fire = true

	if want_fire and _cooldown_timer <= 0.0:
		_fire(aim_point, is_ads)


func _find_lock_on_enemy(cam: Camera3D, cone_deg: float) -> Node3D:
	var cam_pos: Vector3 = cam.global_position
	var cam_fwd: Vector3 = (-cam.global_transform.basis.z).normalized()
	var min_dot: float = cos(deg_to_rad(cone_deg))
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state

	var best_enemy: Node3D = null
	var best_score: float = -1.0

	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		var enemy_center: Vector3 = enemy.global_position + Vector3(0.0, 0.28, 0.0)
		var dist_from_player: float = player.global_position.distance_to(enemy_center)
		if dist_from_player > lock_on_range:
			continue

		var to_enemy_cam: Vector3 = (enemy_center - cam_pos).normalized()
		var alignment: float = cam_fwd.dot(to_enemy_cam)
		if alignment < min_dot:
			continue

		# Line-of-sight check so we never lock onto bats behind islands/walls
		var los_query := PhysicsRayQueryParameters3D.create(_muzzle_point.global_position, enemy_center)
		los_query.collide_with_areas = false
		los_query.collide_with_bodies = true
		los_query.exclude = [player.get_rid()]
		var los_hit: Dictionary = space_state.intersect_ray(los_query)
		if not los_hit.is_empty():
			var col_obj: Object = los_hit["collider"]
			if col_obj != enemy and (col_obj is Node and not (col_obj as Node).is_in_group("enemy")):
				continue

		var score: float = alignment * 2.5 - (dist_from_player / lock_on_range) * 0.5
		if score > best_score:
			best_score = score
			best_enemy = enemy

	return best_enemy


func _get_crosshair_aim_point(cam: Camera3D) -> Vector3:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	var center: Vector2 = vp_size * 0.5
	var ray_origin: Vector3 = cam.project_ray_origin(center)
	var ray_dir: Vector3 = cam.project_ray_normal(center)
	var ray_end: Vector3 = ray_origin + ray_dir * 100.0

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if player != null:
		query.exclude = [player.get_rid()]

	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"] as Vector3
		# Ignore hits behind the muzzle (e.g. geometry right next to the camera)
		if hit_pos.distance_to(cam.global_position) > 2.2:
			return hit_pos
	return ray_end


func _fire(aim_point: Vector3, is_ads: bool) -> void:
	_cooldown_timer = fire_cooldown
	_aim_turn_timer = 0.55
	_recoil_z = 0.18
	_recoil_tilt = 0.16
	_flash_timer = 0.055
	_crosshair_bloom = 6.0 if is_ads else 9.0

	_muzzle_light.light_energy = 5.0
	_muzzle_flash_mesh.visible = true
	_muzzle_flash_mesh.scale = Vector3.ONE * randf_range(0.85, 1.25)

	if camera_rig != null and camera_rig.has_method("add_recoil"):
		var kick: float = 0.012 if is_ads else 0.018
		camera_rig.add_recoil(kick, randf_range(-0.005, 0.005))
	GameSettings.rumble(0.18, 0.0, 0.06)

	var spawn_pos: Vector3 = _muzzle_point.global_position
	var dir: Vector3 = (aim_point - spawn_pos).normalized()

	var proj := Node3D.new()
	proj.name = "EnergyBolt"
	proj.set_script(_proj_script)
	get_tree().current_scene.add_child(proj)
	proj.global_position = spawn_pos
	if absf(dir.dot(Vector3.UP)) < 0.99:
		proj.look_at(spawn_pos + dir, Vector3.UP)
	proj.set("velocity", dir * projectile_speed)
	proj.set("damage", projectile_damage)
	if player != null:
		proj.set("shooter_rid", player.get_rid())

	var game := get_tree().current_scene
	if game and game.has_method("play_sfx"):
		game.play_sfx("shoot", -6.0, 0.08)