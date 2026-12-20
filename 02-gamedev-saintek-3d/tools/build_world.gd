@tool
extends EditorScript

const MAP_SIZE := 200.0
const HALF_MAP := 100.0

var _mesh_cache: Dictionary = {}
var _root: Node = null


func _run() -> void:
	_root = EditorInterface.get_edited_scene_root()
	if _root == null or _root.name != "Game":
		push_error("Open game.tscn first, then press Ctrl+Shift+X!")
		return

	print("=== Building 200x200 3-Island Challenge World ===")

	var existing_ocean_mat: Material = _grab_existing_ocean_material()

	var keep_names := ["Player3DTemplate", "FreelookCamera3D"]
	for child in _root.get_children():
		if not keep_names.has(child.name):
			_root.remove_child(child)
			child.queue_free()

	_build_environment()
	_build_ocean(existing_ocean_mat)
	_build_world_bounds()

	var islands_root := Node3D.new()
	islands_root.name = "Islands"
	_root.add_child(islands_root)

	var nav1 := _create_nav_region(islands_root, "Island1_Nav", 1)
	var nav2 := _create_nav_region(islands_root, "Island2_Nav", 2)
	var nav3 := _create_nav_region(islands_root, "Island3_Nav", 3)

	_build_island_1(nav1)
	_build_island_2(nav2)
	_build_island_3(nav3)

	var platforms_root := Node3D.new()
	platforms_root.name = "MovingPlatforms"
	_root.add_child(platforms_root)
	_build_moving_platforms(platforms_root)

	var hazards_root := Node3D.new()
	hazards_root.name = "Hazards"
	_root.add_child(hazards_root)
	_build_hazards(hazards_root)

	var pickups_root := Node3D.new()
	pickups_root.name = "Pickups"
	_root.add_child(pickups_root)
	_build_pickups(pickups_root)

	var cp_root := Node3D.new()
	cp_root.name = "Checkpoints"
	_root.add_child(cp_root)
	_build_checkpoints(cp_root)
	_build_goal()

	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.set_script(load("res://scripts/hud.gd"))
	_root.add_child(hud)

	var player := _root.get_node_or_null("Player3DTemplate") as Node3D
	if player:
		player.position = Vector3(0.0, 3.6, 58.0)
		player.rotation = Vector3.ZERO

	_spawn_mob(nav1, "Mob_Island1", Vector3(0.0, 3.8, 39.0), 1, 7.0, player)
	_spawn_mob(nav2, "Mob_Island2_A", Vector3(-48.0, 5.8, -12.0), 2, 7.0, player)
	_spawn_mob(nav2, "Mob_Island2_B", Vector3(-36.0, 5.8, -24.0), 2, 6.5, player)
	_spawn_mob(nav3, "Mob_Island3_A", Vector3(40.0, 8.8, -42.0), 3, 7.0, player)
	_spawn_mob(nav3, "Mob_Island3_B", Vector3(44.0, 8.8, -54.0), 3, 6.5, player)

	for child in _root.get_children():
		if not keep_names.has(child.name):
			_set_owner_recursive(child, _root)

	nav1.bake_navigation_mesh(false)
	nav2.bake_navigation_mesh(false)
	nav3.bake_navigation_mesh(false)

	print("=== DONE! Press Ctrl+S to save game.tscn, then F5 to play! ===")


func _grab_existing_ocean_material() -> Material:
	var old_mi := _root.get_node_or_null("NavigationRegion3D/MeshInstance3D") as MeshInstance3D
	if old_mi and old_mi.material_override:
		return old_mi.material_override.duplicate()
	var old_ocean := _root.get_node_or_null("Ocean/OceanMesh") as MeshInstance3D
	if old_ocean and old_ocean.material_override:
		return old_ocean.material_override.duplicate()

	var mat := ShaderMaterial.new()
	mat.shader = load("res://ocean.gdshader")
	mat.set_shader_parameter("DEEP_COL", Color(0.01, 0.09, 0.2, 1.0))
	mat.set_shader_parameter("SHALLOW_COL", Color(0.06, 0.52, 0.58, 1.0))
	mat.set_shader_parameter("FOAM_COL", Color(0.93, 0.97, 0.98, 1.0))
	mat.set_shader_parameter("SSS_COL", Color(0.1, 0.75, 0.55, 1.0))
	mat.set_shader_parameter("wave_a", Vector4(1, 0.25, 0.15, 50))
	mat.set_shader_parameter("wave_b", Vector4(0.6, 1, 0.12, 28))
	mat.set_shader_parameter("wave_c", Vector4(-0.4, 0.9, 0.1, 15))
	mat.set_shader_parameter("wave_d", Vector4(0.9, -0.5, 0.08, 7))
	mat.set_shader_parameter("wave_speed", 1.0)
	mat.set_shader_parameter("choppiness", 1.0)
	mat.set_shader_parameter("normal_scale", 0.35)
	mat.set_shader_parameter("normal_strength", 0.25)
	mat.set_shader_parameter("roughness", 0.04)
	return mat


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	env_node.name = "WorldEnv"
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.22, 0.52, 0.88)
	sky_mat.sky_horizon_color = Color(0.68, 0.84, 0.96)
	sky_mat.ground_bottom_color = Color(0.05, 0.14, 0.24)
	sky_mat.ground_horizon_color = Color(0.55, 0.75, 0.88)
	sky.sky_material = sky_mat
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.7, 0.85, 0.95)
	env.fog_density = 0.0022
	env_node.environment = env
	_root.add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation_degrees = Vector3(-48.0, -35.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	_root.add_child(sun)


func _build_ocean(ocean_mat: Material) -> void:
	var ocean_root := Node3D.new()
	ocean_root.name = "Ocean"
	_root.add_child(ocean_root)

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "OceanMesh"
	var plane := PlaneMesh.new()
	plane.size = Vector2(MAP_SIZE, MAP_SIZE)
	plane.subdivide_width = 64
	plane.subdivide_depth = 64
	mesh_inst.mesh = plane
	mesh_inst.material_override = ocean_mat
	ocean_root.add_child(mesh_inst)

	var kill_zone := Area3D.new()
	kill_zone.name = "OceanKillZone"
	kill_zone.position = Vector3(0.0, -1.0, 0.0)
	kill_zone.set_script(load("res://scripts/ocean_killzone.gd"))
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(MAP_SIZE + 40.0, 2.0, MAP_SIZE + 40.0)
	col.shape = box
	kill_zone.add_child(col)
	ocean_root.add_child(kill_zone)

	var rock_spots := [
		Vector3(-80, 0, 72), Vector3(76, 0, 78), Vector3(-82, 0, -74),
		Vector3(82, 0, -76), Vector3(68, 0, 12), Vector3(-76, 0, 24),
	]
	for i in range(rock_spots.size()):
		_add_prop(ocean_root, "SeaRock_%d" % i, "res://OBJ format/rocks.obj", rock_spots[i], 0.0, Vector3(12, 7, 12), false)


func _build_world_bounds() -> void:
	var bounds := StaticBody3D.new()
	bounds.name = "WorldBounds"
	_root.add_child(bounds)
	var walls := [
		[Vector3(0, 25, -HALF_MAP), Vector3(MAP_SIZE, 60, 2)],
		[Vector3(0, 25, HALF_MAP), Vector3(MAP_SIZE, 60, 2)],
		[Vector3(-HALF_MAP, 25, 0), Vector3(2, 60, MAP_SIZE)],
		[Vector3(HALF_MAP, 25, 0), Vector3(2, 60, MAP_SIZE)],
	]
	for i in range(walls.size()):
		var col := CollisionShape3D.new()
		col.name = "Wall_%d" % i
		col.position = walls[i][0]
		var box := BoxShape3D.new()
		box.size = walls[i][1]
		col.shape = box
		bounds.add_child(col)


func _create_nav_region(parent: Node, reg_name: String, layer_idx: int) -> NavigationRegion3D:
	var region := NavigationRegion3D.new()
	region.name = reg_name
	region.navigation_layers = 1 << (layer_idx - 1)
	var nav_mesh := NavigationMesh.new()
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.agent_radius = 0.65
	nav_mesh.agent_height = 1.8
	nav_mesh.agent_max_climb = 0.6
	nav_mesh.agent_max_slope = 45.0
	nav_mesh.cell_size = 0.25
	nav_mesh.cell_height = 0.25
	region.navigation_mesh = nav_mesh
	parent.add_child(region)
	return region


func _build_island_1(nav: NavigationRegion3D) -> void:
	var idx := 0
	for gx in [-12.0, -4.0, 4.0, 12.0]:
		for gz in [36.0, 44.0, 52.0, 60.0]:
			_add_solid_block(nav, "I1_Grass_%d" % idx, "res://OBJ format/block-grass-large.obj", Vector2(gx, gz), 3.0, Vector3(8.0, 4.0, 8.0))
			idx += 1

	_add_solid_block(nav, "I1_Dock", "res://OBJ format/platform-fortified.obj", Vector2(0.0, 29.0), 3.0, Vector3(6.0, 4.0, 6.0))
	_add_solid_block(nav, "I1_Step", "res://OBJ format/platform.obj", Vector2(12.0, 54.0), 3.9, Vector3(4.0, 1.0, 4.0))
	_add_solid_block(nav, "I1_Overlook", "res://OBJ format/platform-fortified.obj", Vector2(12.0, 47.0), 4.8, Vector3(6.0, 2.0, 6.0))

	_add_prop(nav, "I1_Tree_1", "res://OBJ format/tree.obj", Vector3(-13, 0, 59), 3.0, Vector3(3.2, 4.2, 3.2), true)
	_add_prop(nav, "I1_Tree_2", "res://OBJ format/tree-pine.obj", Vector3(-13, 0, 38), 3.0, Vector3(3.0, 4.6, 3.0), true)
	_add_prop(nav, "I1_Tree_3", "res://OBJ format/tree.obj", Vector3(13, 0, 37), 3.0, Vector3(3.0, 4.0, 3.0), true)
	_add_prop(nav, "I1_Sign", "res://OBJ format/sign.obj", Vector3(3.2, 0, 31.0), 3.0, Vector3(1.4, 1.8, 1.4), false)
	_add_prop(nav, "I1_Crate_1", "res://OBJ format/crate.obj", Vector3(-8.5, 0, 56.0), 3.0, Vector3(1.6, 1.6, 1.6), true)
	_add_prop(nav, "I1_Flowers_1", "res://OBJ format/flowers-tall.obj", Vector3(-6.0, 0, 60.0), 3.0, Vector3(1.8, 1.4, 1.8), false)
	_add_prop(nav, "I1_Flowers_2", "res://OBJ format/flowers.obj", Vector3(6.5, 0, 59.0), 3.0, Vector3(1.8, 1.2, 1.8), false)
	_add_prop(nav, "I1_Rocks", "res://OBJ format/rocks.obj", Vector3(-12.5, 0, 48.0), 3.0, Vector3(2.8, 1.8, 2.8), true)


func _build_island_2(nav: NavigationRegion3D) -> void:
	var idx := 0
	for gx in [-56.0, -48.0, -40.0, -32.0]:
		for gz in [-30.0, -22.0, -14.0, -6.0]:
			_add_solid_block(nav, "I2_Snow_%d" % idx, "res://OBJ format/block-snow-large.obj", Vector2(gx, gz), 5.0, Vector3(8.0, 6.0, 8.0))
			idx += 1

	_add_solid_block(nav, "I2_SouthDock", "res://OBJ format/platform-fortified.obj", Vector2(-38.0, -2.0), 5.0, Vector3(6.0, 6.0, 6.0))
	_add_solid_block(nav, "I2_EastDock", "res://OBJ format/platform-fortified.obj", Vector2(-25.0, -22.0), 5.0, Vector3(6.0, 6.0, 6.0))

	var t_idx := 0
	for tx in [-55.0, -49.0]:
		for tz in [-29.0, -23.0]:
			_add_solid_block(nav, "I2_Terrace_%d" % t_idx, "res://OBJ format/block-snow.obj", Vector2(tx, tz), 8.0, Vector3(6.0, 3.0, 6.0))
			t_idx += 1

	_add_prop(nav, "I2_Tree_1", "res://OBJ format/tree-snow.obj", Vector3(-57, 0, -5), 5.0, Vector3(3.2, 4.5, 3.2), true)
	_add_prop(nav, "I2_Tree_2", "res://OBJ format/tree-pine-snow.obj", Vector3(-31, 0, -6), 5.0, Vector3(3.0, 4.8, 3.0), true)
	_add_prop(nav, "I2_Tree_3", "res://OBJ format/tree-pine-snow-small.obj", Vector3(-56, 0, -30), 8.0, Vector3(2.4, 3.4, 2.4), true)
	_add_prop(nav, "I2_Crate", "res://OBJ format/crate-strong.obj", Vector3(-31, 0, -31), 5.0, Vector3(1.8, 1.8, 1.8), true)
	_add_prop(nav, "I2_Rocks", "res://OBJ format/rocks.obj", Vector3(-57, 0, -16), 5.0, Vector3(3.0, 2.0, 3.0), true)


func _build_island_3(nav: NavigationRegion3D) -> void:
	var idx := 0
	for gx in [32.0, 40.0, 48.0, 56.0]:
		for gz in [-60.0, -52.0, -44.0, -36.0]:
			_add_solid_block(nav, "I3_Block_%d" % idx, "res://OBJ format/block-grass-large.obj", Vector2(gx, gz), 8.0, Vector3(8.0, 9.0, 8.0))
			idx += 1

	_add_solid_block(nav, "I3_WestDock", "res://OBJ format/platform-fortified.obj", Vector2(27.0, -40.0), 8.0, Vector3(6.0, 9.0, 6.0))

	var d_idx := 0
	for dx in [51.5, 56.5]:
		for dz in [-58.5, -53.5]:
			_add_solid_block(nav, "I3_Dais_%d" % d_idx, "res://OBJ format/platform-fortified.obj", Vector2(dx, dz), 11.0, Vector3(5.0, 3.0, 5.0))
			d_idx += 1

	_add_prop(nav, "I3_Tree_1", "res://OBJ format/tree-pine.obj", Vector3(31, 0, -61), 8.0, Vector3(3.2, 5.0, 3.2), true)
	_add_prop(nav, "I3_Tree_2", "res://OBJ format/tree-pine.obj", Vector3(57, 0, -35), 8.0, Vector3(3.2, 5.0, 3.2), true)
	_add_prop(nav, "I3_Barrel_1", "res://OBJ format/barrel.obj", Vector3(33, 0, -35), 8.0, Vector3(1.5, 1.8, 1.5), true)
	_add_prop(nav, "I3_Barrel_2", "res://OBJ format/barrel.obj", Vector3(35, 0, -35.5), 8.0, Vector3(1.5, 1.8, 1.5), true)
	_add_prop(nav, "I3_Crate", "res://OBJ format/crate-item-strong.obj", Vector3(45, 0, -35), 8.0, Vector3(1.8, 1.8, 1.8), true)
	_add_prop(nav, "I3_Flag_Goal", "res://OBJ format/flag.obj", Vector3(57.2, 0, -58.5), 11.0, Vector3(2.2, 3.8, 2.2), false)


func _build_moving_platforms(parent: Node3D) -> void:
	_add_moving_platform(parent, "MP_1A", "res://OBJ format/block-moving.obj", Vector3(0.0, 3.0, 22.8), Vector3(-16.0, 1.0, -9.2), Vector3(4.8, 0.9, 4.8), 3.6, 1.0, 0.0)
	_add_solid_block(parent, "SeaPillar_1", "res://OBJ format/platform-fortified.obj", Vector2(-21.5, 11.0), 4.0, Vector3(6.0, 5.0, 6.0))
	_add_moving_platform(parent, "MP_1B", "res://OBJ format/block-moving-blue.obj", Vector3(-27.2, 4.0, 8.8), Vector3(-10.8, 1.0, -5.0), Vector3(4.8, 0.9, 4.8), 3.2, 1.0, 1.2)

	_add_moving_platform(parent, "MP_I2_Elevator", "res://OBJ format/block-moving-blue.obj", Vector3(-43.5, 5.05, -26.0), Vector3(0.0, 3.0, 0.0), Vector3(4.2, 0.8, 4.2), 2.5, 1.1, 0.0)

	_add_moving_platform(parent, "MP_2A", "res://OBJ format/block-moving.obj", Vector3(-18.8, 5.1, -22.0), Vector3(13.2, 1.4, -6.5), Vector3(4.8, 0.9, 4.8), 3.8, 1.0, 0.5)
	_add_solid_block(parent, "SeaPillar_2", "res://OBJ format/platform-fortified.obj", Vector2(0.0, -30.0), 6.5, Vector3(6.5, 7.5, 6.5))
	_add_moving_platform(parent, "MP_2B", "res://OBJ format/block-moving-blue.obj", Vector3(6.2, 6.6, -32.2), Vector3(14.6, 1.4, -7.8), Vector3(4.8, 0.9, 4.8), 3.8, 1.0, 1.6)

	_add_moving_platform(parent, "MP_I3_Lift", "res://OBJ format/block-moving.obj", Vector3(46.2, 8.05, -56.0), Vector3(0.0, 3.0, 0.0), Vector3(4.2, 0.8, 4.2), 2.4, 1.1, 0.4)


func _build_hazards(parent: Node3D) -> void:
	_add_spike(parent, "Spike_I1_1", Vector3(-4.0, 3.0, 46.0))
	_add_spike(parent, "Spike_I1_2", Vector3(4.0, 3.0, 46.0))

	_add_spike(parent, "Spike_I2_1", Vector3(-42.0, 5.0, -10.0))
	_add_spike(parent, "Spike_I2_2", Vector3(-42.0, 5.0, -18.0))
	_add_spike(parent, "Spike_I2_3", Vector3(-34.0, 5.0, -16.0))
	_add_saw(parent, "Saw_I2_1", Vector3(-46.0, 5.4, -15.0), Vector3(12.0, 0.0, 0.0), 2.4, 0.0)
	_add_saw(parent, "Saw_I2_2", Vector3(-32.0, 5.4, -22.0), Vector3(-10.0, 0.0, 0.0), 2.2, 1.1)

	_add_spike(parent, "Spike_I3_1", Vector3(36.0, 8.0, -46.0))
	_add_spike(parent, "Spike_I3_2", Vector3(42.0, 8.0, -50.0))
	_add_spike(parent, "Spike_I3_3", Vector3(48.0, 8.0, -44.0))
	_add_saw(parent, "Saw_I3_1", Vector3(34.0, 8.4, -50.0), Vector3(14.0, 0.0, 0.0), 2.1, 0.0)
	_add_saw(parent, "Saw_I3_2", Vector3(46.0, 8.4, -38.0), Vector3(0.0, 0.0, -14.0), 2.5, 0.8)


func _build_pickups(parent: Node3D) -> void:
	var coin_positions := [
		Vector3(0, 4.0, 52), Vector3(-6, 4.0, 44), Vector3(6, 4.0, 38), Vector3(0, 4.0, 29),
		Vector3(-21.5, 5.0, 11.0),
		Vector3(-38, 6.0, -9), Vector3(-48, 6.0, -18), Vector3(-34, 6.0, -26), Vector3(-25, 6.0, -22),
		Vector3(-52, 9.0, -24),
		Vector3(0.0, 7.5, -30.0),
		Vector3(33, 9.0, -40), Vector3(40, 9.0, -48), Vector3(52, 9.0, -40),
		Vector3(52, 12.0, -53), Vector3(56, 12.0, -53),
	]
	for i in range(coin_positions.size()):
		_add_collectible(parent, "Coin_%02d" % (i + 1), "res://OBJ format/coin-gold.obj", "coin", 10, coin_positions[i], 1.5)

	_add_collectible(parent, "Jewel_I1", "res://OBJ format/jewel.obj", "jewel", 50, Vector3(12.0, 5.8, 47.0), 1.6)
	_add_collectible(parent, "Jewel_I2", "res://OBJ format/jewel.obj", "jewel", 50, Vector3(-52.0, 9.0, -28.0), 1.6)

	_add_collectible(parent, "Heart_I2", "res://OBJ format/heart.obj", "heart", 25, Vector3(-49.0, 9.0, -26.0), 1.6)
	_add_collectible(parent, "Heart_Mid", "res://OBJ format/heart.obj", "heart", 25, Vector3(1.5, 7.5, -31.0), 1.6)


func _build_checkpoints(parent: Node3D) -> void:
	_add_checkpoint(parent, "Checkpoint_Island2", Vector3(-38.0, 5.0, -2.5), "Island 2 - Frost Gauntlet")
	_add_checkpoint(parent, "Checkpoint_Island3", Vector3(28.0, 8.0, -40.0), "Island 3 - Sky Fortress")


func _build_goal() -> void:
	var goal := Area3D.new()
	goal.name = "Goal"
	goal.position = Vector3(54.0, 11.0, -56.0)
	goal.set_script(load("res://scripts/goal_chest.gd"))

	var mesh := _load_mesh("res://OBJ format/chest.obj")
	var mi := MeshInstance3D.new()
	mi.name = "TreasureChest"
	mi.mesh = mesh
	var aabb := mesh.get_aabb()
	var s: float = 2.4 / maxf(aabb.size.x, 0.001)
	mi.scale = Vector3(s, s, s)
	mi.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s)
	goal.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.2, 3.0, 3.2)
	col.shape = box
	col.position = Vector3(0.0, 1.5, 0.0)
	goal.add_child(col)

	var beacon := OmniLight3D.new()
	beacon.name = "GoalBeacon"
	beacon.position = Vector3(0.0, 3.2, 0.0)
	beacon.light_color = Color(1.0, 0.85, 0.3)
	beacon.light_energy = 4.5
	beacon.omni_range = 18.0
	goal.add_child(beacon)

	_root.add_child(goal)


func _load_mesh(path: String) -> Mesh:
	if not _mesh_cache.has(path):
		_mesh_cache[path] = load(path)
	return _mesh_cache[path]


func _add_solid_block(parent: Node, node_name: String, mesh_path: String, center_xz: Vector2, top_y: float, target_size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = Vector3(center_xz.x, top_y - target_size.y * 0.5, center_xz.y)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = target_size
	col.shape = box
	body.add_child(col)

	var mesh := _load_mesh(mesh_path)
	var aabb := mesh.get_aabb()
	var sc := Vector3(
		target_size.x / maxf(aabb.size.x, 0.001),
		target_size.y / maxf(aabb.size.y, 0.001),
		target_size.z / maxf(aabb.size.z, 0.001)
	)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = sc
	var center_off := aabb.get_center() * sc
	var top_off := (aabb.position.y + aabb.size.y) * sc.y
	mi.position = Vector3(-center_off.x, target_size.y * 0.5 - top_off, -center_off.z)
	body.add_child(mi)

	parent.add_child(body)
	return body


func _add_moving_platform(parent: Node, node_name: String, mesh_path: String, top_center: Vector3, offset: Vector3, target_size: Vector3, t_time: float, p_time: float, phase: float) -> void:
	var body := AnimatableBody3D.new()
	body.name = node_name
	body.sync_to_physics = true
	body.position = Vector3(top_center.x, top_center.y - target_size.y * 0.5, top_center.z)
	body.set_script(load("res://scripts/moving_platform.gd"))
	body.set("move_offset", offset)
	body.set("travel_time", t_time)
	body.set("pause_time", p_time)
	body.set("phase_offset", phase)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = target_size
	col.shape = box
	body.add_child(col)

	var mesh := _load_mesh(mesh_path)
	var aabb := mesh.get_aabb()
	var sc := Vector3(
		target_size.x / maxf(aabb.size.x, 0.001),
		target_size.y / maxf(aabb.size.y, 0.001),
		target_size.z / maxf(aabb.size.z, 0.001)
	)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = sc
	var center_off := aabb.get_center() * sc
	var top_off := (aabb.position.y + aabb.size.y) * sc.y
	mi.position = Vector3(-center_off.x, target_size.y * 0.5 - top_off, -center_off.z)
	body.add_child(mi)

	parent.add_child(body)


func _add_prop(parent: Node, node_name: String, mesh_path: String, xz_pos: Vector3, floor_y: float, target_size: Vector3, solid: bool) -> void:
	var mesh := _load_mesh(mesh_path)
	var aabb := mesh.get_aabb()
	var sc := Vector3(
		target_size.x / maxf(aabb.size.x, 0.001),
		target_size.y / maxf(aabb.size.y, 0.001),
		target_size.z / maxf(aabb.size.z, 0.001)
	)
	var center_off := aabb.get_center() * sc
	var bottom_off := aabb.position.y * sc.y

	if solid:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = Vector3(xz_pos.x, floor_y + target_size.y * 0.5, xz_pos.z)
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(target_size.x * 0.65, target_size.y, target_size.z * 0.65)
		col.shape = box
		body.add_child(col)

		var mi := MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = mesh
		mi.scale = sc
		mi.position = Vector3(-center_off.x, -target_size.y * 0.5 - bottom_off, -center_off.z)
		body.add_child(mi)
		parent.add_child(body)
	else:
		var mi := MeshInstance3D.new()
		mi.name = node_name
		mi.mesh = mesh
		mi.scale = sc
		mi.position = Vector3(xz_pos.x - center_off.x, floor_y - bottom_off, xz_pos.z - center_off.z)
		parent.add_child(mi)


func _add_spike(parent: Node, node_name: String, floor_pos: Vector3) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = floor_pos
	area.set_script(load("res://scripts/hazard.gd"))
	area.set("damage", 1)
	area.set("is_saw", false)

	var mesh := _load_mesh("res://OBJ format/trap-spikes-large.obj")
	var aabb := mesh.get_aabb()
	var s: float = 2.4 / maxf(aabb.size.x, 0.001)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = Vector3(s, s, s)
	mi.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s)
	area.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 0.9, 2.1)
	col.shape = box
	col.position = Vector3(0.0, 0.45, 0.0)
	area.add_child(col)
	parent.add_child(area)


func _add_saw(parent: Node, node_name: String, start_pos: Vector3, offset: Vector3, p_time: float, phase: float) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = start_pos
	area.set_script(load("res://scripts/hazard.gd"))
	area.set("damage", 1)
	area.set("is_saw", true)
	area.set("patrol_offset", offset)
	area.set("patrol_time", p_time)
	area.set("phase_offset", phase)

	var mesh := _load_mesh("res://OBJ format/saw.obj")
	var aabb := mesh.get_aabb()
	var s: float = 2.6 / maxf(maxf(aabb.size.x, aabb.size.z), 0.001)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = Vector3(s, s, s)
	mi.position = Vector3(-aabb.get_center().x * s, -aabb.get_center().y * s, -aabb.get_center().z * s)
	area.add_child(mi)

	var col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 1.25
	cyl.height = 0.8
	col.shape = cyl
	area.add_child(col)
	parent.add_child(area)


func _add_collectible(parent: Node, node_name: String, mesh_path: String, kind: String, val: int, pos: Vector3, desired_size: float) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = pos
	area.set_script(load("res://scripts/collectible.gd"))
	area.set("item_type", kind)
	area.set("score_value", val)

	var mesh := _load_mesh(mesh_path)
	var aabb := mesh.get_aabb()
	var max_dim: float = maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
	var s: float = desired_size / maxf(max_dim, 0.001)
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.scale = Vector3(s, s, s)
	mi.position = -aabb.get_center() * s
	area.add_child(mi)

	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.95
	col.shape = sphere
	area.add_child(col)
	parent.add_child(area)


func _add_checkpoint(parent: Node, node_name: String, floor_pos: Vector3, label: String) -> void:
	var area := Area3D.new()
	area.name = node_name
	area.position = floor_pos
	area.set_script(load("res://scripts/checkpoint.gd"))
	area.set("checkpoint_name", label)

	var mesh := _load_mesh("res://OBJ format/flag.obj")
	var aabb := mesh.get_aabb()
	var s: float = 2.8 / maxf(aabb.size.y, 0.001)
	var mi := MeshInstance3D.new()
	mi.name = "FlagMesh"
	mi.mesh = mesh
	mi.scale = Vector3(s, s, s)
	mi.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s, -aabb.get_center().z * s)
	area.add_child(mi)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(4.0, 3.0, 4.0)
	col.shape = box
	col.position = Vector3(0.0, 1.5, 0.0)
	area.add_child(col)

	var light := OmniLight3D.new()
	light.position = Vector3(0.0, 2.5, 0.0)
	light.light_color = Color(0.3, 0.7, 1.0)
	light.light_energy = 1.8
	light.omni_range = 8.0
	area.add_child(light)

	parent.add_child(area)


func _spawn_mob(nav_parent: NavigationRegion3D, mob_name: String, pos: Vector3, layer_idx: int, patrol_r: float, player: Node) -> void:
	var mob_scene: PackedScene = load("res://mob.tscn")
	var mob := mob_scene.instantiate()
	mob.name = mob_name
	mob.position = pos
	nav_parent.add_child(mob)
	mob.set("nav_layer", layer_idx)
	mob.set("patrol_radius", patrol_r)
	if player:
		mob.set("player_path", mob.get_path_to(player))


func _set_owner_recursive(node: Node, scene_root: Node) -> void:
	node.owner = scene_root
	if not node.scene_file_path.is_empty():
		return
	for child in node.get_children():
		_set_owner_recursive(child, scene_root)
