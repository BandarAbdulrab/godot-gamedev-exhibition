extends Node3D

static var _core_mesh: CapsuleMesh = null
static var _core_mat: StandardMaterial3D = null
static var _aura_mesh: CapsuleMesh = null
static var _aura_mat: StandardMaterial3D = null
static var _spark_mesh: SphereMesh = null

var velocity: Vector3 = Vector3.ZERO
var damage: int = 1
var max_lifetime: float = 1.8
var shooter_rid: RID

var _age: float = 0.0


static func _ensure_shared_resources() -> void:
	if _core_mesh != null:
		return

	_core_mat = StandardMaterial3D.new()
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(0.85, 1.0, 1.0)
	_core_mesh = CapsuleMesh.new()
	_core_mesh.radius = 0.08
	_core_mesh.height = 1.15
	_core_mesh.radial_segments = 8
	_core_mesh.rings = 3

	_aura_mat = StandardMaterial3D.new()
	_aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_aura_mat.albedo_color = Color(0.15, 0.9, 1.0, 0.45)
	_aura_mesh = CapsuleMesh.new()
	_aura_mesh.radius = 0.17
	_aura_mesh.height = 1.35
	_aura_mesh.radial_segments = 8
	_aura_mesh.rings = 3

	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 0.28
	_spark_mesh.height = 0.56
	_spark_mesh.radial_segments = 10
	_spark_mesh.rings = 6


func _ready() -> void:
	_ensure_shared_resources()
	_build_visual()


func _build_visual() -> void:
	var core := MeshInstance3D.new()
	core.mesh = _core_mesh
	core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	core.material_override = _core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)

	var aura := MeshInstance3D.new()
	aura.mesh = _aura_mesh
	aura.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	aura.material_override = _aura_mat
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(aura)

	# Only attach per-bolt dynamic OmniLight on High quality (saves mobile light slots)
	if GameSettings.graphics_quality >= 1:
		var light := OmniLight3D.new()
		light.light_color = Color(0.2, 0.95, 1.0)
		light.light_energy = 2.6
		light.omni_range = 5.0
		add_child(light)


func _physics_process(delta: float) -> void:
	_age += delta
	if _age >= max_lifetime:
		queue_free()
		return

	var from_pos: Vector3 = global_position
	var next_pos: Vector3 = from_pos + velocity * delta

	# 1. Swept-sphere enemy check (matches full bat wingspan reliably)
	var hit_enemy: Node3D = _check_enemy_hit(from_pos, next_pos, 1.2)
	if hit_enemy != null:
		_apply_enemy_hit(hit_enemy, hit_enemy.global_position + Vector3(0.0, 0.25, 0.0))
		queue_free()
		return

	# 2. Solid world / terrain collision
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(from_pos, next_pos)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if shooter_rid.is_valid():
		query.exclude = [shooter_rid]

	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		var collider: Object = hit["collider"]
		var hit_pos: Vector3 = hit["position"] as Vector3
		if collider is Node:
			var node := collider as Node
			if node.is_in_group("enemy"):
				_apply_enemy_hit(node as Node3D, hit_pos)
			elif node.is_in_group("player"):
				global_position = next_pos
				return
			else:
				_spawn_impact(hit_pos, Color(0.25, 0.95, 1.0))
		queue_free()
		return

	global_position = next_pos


func _apply_enemy_hit(enemy: Node3D, impact_pos: Vector3) -> void:
	var was_fatal: bool = false
	if "hp" in enemy:
		was_fatal = int(enemy.get("hp")) <= damage
	if enemy.has_method("take_damage"):
		enemy.take_damage(damage, velocity.normalized())
	_spawn_impact(impact_pos, Color(1.0, 0.55, 0.2) if was_fatal else Color(1.0, 0.9, 0.3))
	var game := get_tree().current_scene
	if game and game.has_method("on_weapon_hit_enemy"):
		game.on_weapon_hit_enemy(was_fatal)


func _spawn_impact(pos: Vector3, col: Color) -> void:
	var spark := MeshInstance3D.new()
	spark.mesh = _spark_mesh
	spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	spark.material_override = mat

	var scene_root := get_tree().current_scene
	if scene_root == null:
		return
	scene_root.add_child(spark)
	spark.global_position = pos

	var tw := spark.create_tween()
	tw.set_parallel(true)
	tw.tween_property(spark, "scale", Vector3.ONE * 2.4, 0.14)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.14)
	tw.chain().tween_callback(spark.queue_free)


func _check_enemy_hit(a: Vector3, b: Vector3, hit_radius: float) -> Node3D:
	var ab: Vector3 = b - a
	var ab_len_sq: float = ab.length_squared()
	var radius_sq: float = hit_radius * hit_radius

	for node in get_tree().get_nodes_in_group("enemy"):
		if not (node is Node3D) or not is_instance_valid(node):
			continue
		var enemy: Node3D = node as Node3D
		var center: Vector3 = enemy.global_position + Vector3(0.0, 0.28, 0.0)
		var t: float = 0.0
		if ab_len_sq > 0.0001:
			t = clampf((center - a).dot(ab) / ab_len_sq, 0.0, 1.0)
		var closest: Vector3 = a + ab * t
		if closest.distance_squared_to(center) <= radius_sq:
			return enemy
	return null
