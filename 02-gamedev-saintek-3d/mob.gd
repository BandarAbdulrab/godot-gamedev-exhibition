extends CharacterBody3D

const SPEED := 3.8
const PATROL_SPEED := 2.0
const TURN_SPEED := 8.0
const GRAVITY := 18.0

@export var player_path: NodePath
@export var nav_layer: int = 1
@export var chase_range: float = 20.0
@export var patrol_radius: float = 6.0
@export var max_hp: int = 2

@onready var nav_agent: NavigationAgent3D = $NavigationAgent3D

var player: Node3D = null
var hp: int = 2
var _home_pos: Vector3
var _patrol_target: Vector3
var _patrol_wait: float = 0.0
var _hit_stun: float = 0.0
var _nav_update_timer: float = 0.0
var _nav_ready: bool = false
var _is_dead: bool = false
var _smoke_scene: PackedScene = null
var _hp_label: Label3D = null
var _bat_meshes: Array[MeshInstance3D] = []
var _flash_mat: StandardMaterial3D = null


func _ready() -> void:
	add_to_group("enemy")
	hp = max_hp
	_home_pos = global_position
	_patrol_target = _home_pos

	nav_agent.navigation_layers = 1 << clampi(nav_layer - 1, 0, 31)
	nav_agent.path_desired_distance = 0.75
	nav_agent.target_desired_distance = 0.9

	if not player_path.is_empty() and has_node(player_path):
		player = get_node(player_path) as Node3D
	else:
		player = get_tree().current_scene.find_child("Player3DTemplate", true, false) as Node3D

	if ResourceLoader.exists("res://mob/smoke_puff/smoke_puff.tscn"):
		_smoke_scene = load("res://mob/smoke_puff/smoke_puff.tscn") as PackedScene

	_setup_hitbox()
	_setup_hp_label()
	_collect_meshes(self)
	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.albedo_color = Color(1.0, 0.92, 0.72)

	await get_tree().physics_frame
	await get_tree().physics_frame
	_nav_ready = true


func _collect_meshes(node: Node) -> void:
	if node is MeshInstance3D:
		_bat_meshes.append(node as MeshInstance3D)
	for c in node.get_children():
		_collect_meshes(c)


func _flash_hit_visual() -> void:
	if _flash_mat == null or _bat_meshes.is_empty():
		return
	for m in _bat_meshes:
		if is_instance_valid(m):
			m.material_override = _flash_mat
	var tw := create_tween()
	tw.tween_interval(0.09)
	tw.tween_callback(func() -> void:
		for m in _bat_meshes:
			if is_instance_valid(m):
				m.material_override = null
	)


func _setup_hitbox() -> void:
	var area := Area3D.new()
	area.name = "Hitbox"
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.95
	shape.shape = sphere
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_hitbox_body_entered)


func _setup_hp_label() -> void:
	_hp_label = Label3D.new()
	_hp_label.position = Vector3(0.0, 1.35, 0.0)
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.font_size = 44
	_hp_label.outline_size = 10
	_hp_label.modulate = Color(1.0, 0.35, 0.35)
	add_child(_hp_label)
	_update_hp_label()


func _update_hp_label() -> void:
	if _hp_label:
		_hp_label.text = "HP %d/%d" % [hp, max_hp]
		var ratio := float(hp) / float(maxi(max_hp, 1))
		_hp_label.modulate = Color(1.0, 0.32, 0.25) if ratio <= 0.5 else Color(1.0, 0.72, 0.35)


func _physics_process(delta: float) -> void:
	if _is_dead or not _nav_ready:
		return

	if player == null:
		player = get_tree().current_scene.find_child("Player3DTemplate", true, false) as Node3D

	if not is_on_floor():
		velocity.y -= GRAVITY * delta
	else:
		velocity.y = 0.0

	if _hit_stun > 0.0:
		_hit_stun -= delta
		velocity.x = move_toward(velocity.x, 0.0, 14.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 14.0 * delta)
		move_and_slide()
		return

	var move_speed := PATROL_SPEED
	var chasing := false
	_nav_update_timer -= delta

	if player != null:
		var dist: float = global_position.distance_to(player.global_position)
		if dist <= chase_range:
			if _nav_update_timer <= 0.0:
				nav_agent.target_position = player.global_position
				_nav_update_timer = 0.14
			if nav_agent.is_target_reachable():
				chasing = true
				move_speed = SPEED

	if not chasing:
		if _patrol_wait > 0.0:
			_patrol_wait -= delta
			velocity.x = move_toward(velocity.x, 0.0, 10.0 * delta)
			velocity.z = move_toward(velocity.z, 0.0, 10.0 * delta)
			move_and_slide()
			return

		if _nav_update_timer <= 0.0:
			nav_agent.target_position = _patrol_target
			_nav_update_timer = 0.22
		if nav_agent.is_navigation_finished() or not nav_agent.is_target_reachable():
			var angle := randf() * TAU
			var radius := randf_range(2.0, patrol_radius)
			_patrol_target = _home_pos + Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
			_patrol_wait = randf_range(0.6, 1.5)
			_nav_update_timer = 0.0
			return

	if not nav_agent.is_navigation_finished():
		var next_point := nav_agent.get_next_path_position()
		var direction := next_point - global_position
		direction.y = 0.0
		if direction.length() > 0.05:
			direction = direction.normalized()
			velocity.x = direction.x * move_speed
			velocity.z = direction.z * move_speed
			var target_angle := atan2(direction.x, direction.z)
			rotation.y = lerp_angle(rotation.y, target_angle, TURN_SPEED * delta)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()

	if global_position.y < _home_pos.y - 3.0:
		global_position = _home_pos
		velocity = Vector3.ZERO


func take_damage(amount: int, knockback_dir: Vector3 = Vector3.ZERO) -> void:
	if _is_dead:
		return
	hp -= amount
	_update_hp_label()
	var game := get_tree().current_scene
	if hp <= 0:
		_die(null)
		return

	_hit_stun = 0.22
	if knockback_dir.length_squared() > 0.001:
		var kb := Vector3(knockback_dir.x, 0.0, knockback_dir.z).normalized()
		velocity.x = kb.x * 6.0
		velocity.z = kb.z * 6.0
		velocity.y = 3.5

	if game and game.has_method("play_sfx"):
		game.play_sfx("enemy_hit", -3.0, 0.1)

	_flash_hit_visual()
	var tw := create_tween()
	scale = Vector3(1.25, 0.78, 1.25)
	tw.tween_property(self, "scale", Vector3.ONE, 0.18)


func _on_hitbox_body_entered(body: Node3D) -> void:
	if _is_dead or not body.is_in_group("player"):
		return
	var game := get_tree().current_scene

	var is_stomping := (body.global_position.y > global_position.y + 0.45)
	if body is CharacterBody3D and body.velocity.y < -0.2 and is_stomping:
		_die(body as CharacterBody3D)
		return

	if game and game.has_method("damage_player"):
		var dir := body.global_position - global_position
		dir.y = 0.0
		if dir.length_squared() < 0.001:
			dir = Vector3.BACK
		game.damage_player(1, dir.normalized())


func _die(stomper: CharacterBody3D = null) -> void:
	_is_dead = true
	if stomper != null:
		stomper.velocity.y = 10.5

	if _smoke_scene:
		var puff: Node3D = _smoke_scene.instantiate() as Node3D
		if puff:
			get_tree().current_scene.add_child(puff)
			puff.global_position = global_position

	var game := get_tree().current_scene
	if game and game.has_method("play_sfx"):
		game.play_sfx("enemy_ko", -2.0, 0.08)
	if game and game.has_method("on_enemy_defeated"):
		game.on_enemy_defeated()

	queue_free()
