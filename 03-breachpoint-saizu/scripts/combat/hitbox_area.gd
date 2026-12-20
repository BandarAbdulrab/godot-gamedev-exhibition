class_name HitboxArea
extends Area3D
## Reusable damage & aim-assist hitbox for Target Dummies (M1) and Enemies (M3+).

@export var is_headshot_zone: bool = false
@export var damage_multiplier: float = 1.0
@export var aim_assist_enabled: bool = true
@export var aim_assist_priority: float = 1.0
@export var target_owner_path: NodePath = NodePath("..")

var _target_owner: Node = null


func _ready() -> void:
	if not target_owner_path.is_empty():
		_target_owner = get_node_or_null(target_owner_path)
	if _target_owner == null:
		_target_owner = get_parent()

	if aim_assist_enabled:
		add_to_group("aim_assist_targets")
	if is_headshot_zone:
		add_to_group("head_hitboxes")


func is_target_alive() -> bool:
	if _target_owner == null:
		return false
	if _target_owner.has_method("is_alive"):
		return bool(_target_owner.call("is_alive"))
	return true


func get_aim_point() -> Vector3:
	return global_position


func receive_hit(base_damage: float, hit_position: Vector3, hit_normal: Vector3, headshot_mult_override: float = -1.0) -> Dictionary:
	var effective_mult: float = damage_multiplier
	if is_headshot_zone and headshot_mult_override > 0.0:
		effective_mult = headshot_mult_override

	var final_damage: float = base_damage * effective_mult
	var is_kill: bool = false

	if _target_owner != null and _target_owner.has_method("apply_hit"):
		var owner_result: Variant = _target_owner.call("apply_hit", final_damage, is_headshot_zone, hit_position, hit_normal)
		if owner_result is Dictionary:
			is_kill = bool(owner_result.get("is_kill", false))

	return {
		"hit": true,
		"damage": final_damage,
		"is_headshot": is_headshot_zone,
		"is_kill": is_kill,
		"hit_position": hit_position,
	}
