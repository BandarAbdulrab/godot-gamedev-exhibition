extends Area3D

@export var damage: int = 1
@export var is_saw: bool = false
@export var spin_speed: float = 9.0
@export var patrol_offset: Vector3 = Vector3.ZERO
@export var patrol_time: float = 2.4
@export var phase_offset: float = 0.0

var _start_pos: Vector3
var _elapsed: float = 0.0
var _mesh_child: Node3D = null
var _overlapping_player: Node3D = null


func _ready() -> void:
	_start_pos = global_position
	_elapsed = phase_offset
	for c in get_children():
		if c is MeshInstance3D:
			_mesh_child = c
			break
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	set_physics_process(is_saw)


func _physics_process(delta: float) -> void:
	if is_saw:
		_elapsed += delta
		if _mesh_child:
			_mesh_child.rotate_y(spin_speed * delta)
		if patrol_offset.length_squared() > 0.001 and patrol_time > 0.01:
			var factor: float = 0.5 - 0.5 * cos((_elapsed / patrol_time) * PI)
			global_position = _start_pos + patrol_offset * factor

	if _overlapping_player != null and is_instance_valid(_overlapping_player):
		_hit_player(_overlapping_player)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		_overlapping_player = body
		set_physics_process(true)
		_hit_player(body)


func _on_body_exited(body: Node3D) -> void:
	if body == _overlapping_player:
		_overlapping_player = null
		if not is_saw:
			set_physics_process(false)


func _hit_player(player: Node3D) -> void:
	var game := get_tree().current_scene
	if game and game.has_method("damage_player"):
		var dir: Vector3 = (player.global_position - global_position)
		dir.y = 0.0
		if dir.length_squared() < 0.001:
			dir = Vector3.BACK
		game.damage_player(damage, dir.normalized())
