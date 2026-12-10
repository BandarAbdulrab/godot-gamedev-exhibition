class_name TargetDummy
extends Node3D
## Shooting range target dummy with distinct Body (Layer 3) and Head (Layer 4) HitboxAreas,
## hit flash feedback, knockback wobble, auto-reset after elimination, and optional strafing patrol.

@export_group("Health & Reset")
@export_range(20.0, 500.0, 5.0) var max_hp: float = 100.0
@export_range(0.5, 6.0, 0.1) var respawn_delay: float = 2.0

@export_group("Patrol (Aim Assist Tracking Test)")
@export var enable_patrol: bool = false
@export_range(0.5, 10.0, 0.25) var patrol_distance: float = 3.5
@export_range(0.5, 6.0, 0.1) var patrol_speed: float = 1.8

@onready var pivot: Node3D = $Pivot
@onready var body_mesh: MeshInstance3D = $Pivot/BodyMesh
@onready var head_mesh: MeshInstance3D = $Pivot/HeadMesh
@onready var hp_label: Label3D = $Pivot/HpLabel

var current_hp: float = 100.0
var _is_alive: bool = true
var _origin_pos: Vector3 = Vector3.ZERO
var _patrol_time: float = 0.0
var _respawn_timer: float = 0.0
var _wobble_deg: float = 0.0
var _flash_timer: float = 0.0

var _body_mat: StandardMaterial3D = null
var _head_mat: StandardMaterial3D = null
var _body_base_color: Color = Color(0.18, 0.48, 0.62)
var _head_base_color: Color = Color(0.95, 0.34, 0.2)


func _ready() -> void:
	_origin_pos = position
	current_hp = max_hp

	# Duplicate materials per dummy so hit flashes never affect other dummies
	if body_mesh.get_active_material(0) is StandardMaterial3D:
		_body_mat = (body_mesh.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		body_mesh.set_surface_override_material(0, _body_mat)
		_body_base_color = _body_mat.albedo_color
	if head_mesh.get_active_material(0) is StandardMaterial3D:
		_head_mat = (head_mesh.get_active_material(0) as StandardMaterial3D).duplicate() as StandardMaterial3D
		head_mesh.set_surface_override_material(0, _head_mat)
		_head_base_color = _head_mat.albedo_color

	_update_hp_label()


func _process(delta: float) -> void:
	if enable_patrol and _is_alive:
		_patrol_time += delta * patrol_speed
		position.x = _origin_pos.x + sin(_patrol_time) * patrol_distance

	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		if _flash_timer <= 0.0:
			_restore_materials()

	if _is_alive:
		_wobble_deg = lerpf(_wobble_deg, 0.0, clampf(12.0 * delta, 0.0, 1.0))
		pivot.rotation_degrees.x = lerpf(pivot.rotation_degrees.x, _wobble_deg, clampf(18.0 * delta, 0.0, 1.0))
	else:
		# Tip backward cleanly when eliminated
		pivot.rotation_degrees.x = lerpf(pivot.rotation_degrees.x, -86.0, clampf(10.0 * delta, 0.0, 1.0))
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_reset_dummy()


func is_alive() -> bool:
	return _is_alive


func apply_hit(damage: float, is_headshot: bool, hit_position: Vector3, _hit_normal: Vector3) -> Dictionary:
	if not _is_alive:
		return { "is_kill": false }

	current_hp = maxf(0.0, current_hp - damage)
	_wobble_deg = -16.0 if is_headshot else -9.0
	_trigger_hit_flash(is_headshot)
	_spawn_damage_popup(damage, is_headshot, hit_position)

	var is_kill: bool = current_hp <= 0.0
	if is_kill:
		_is_alive = false
		_respawn_timer = respawn_delay
		hp_label.text = "ELIMINATED"
		hp_label.modulate = Color(1.0, 0.35, 0.25)
		Events.target_eliminated.emit(is_headshot, 100 if is_headshot else 60, global_position)
	else:
		_update_hp_label()

	return { "is_kill": is_kill }


func _trigger_hit_flash(is_headshot: bool) -> void:
	_flash_timer = 0.09
	var flash_col: Color = Color(1.0, 0.92, 0.35) if is_headshot else Color(1.0, 1.0, 1.0)
	if _body_mat != null:
		_body_mat.albedo_color = flash_col
		_body_mat.emission_enabled = true
		_body_mat.emission = flash_col
		_body_mat.emission_energy_multiplier = 1.6
	if _head_mat != null:
		_head_mat.albedo_color = flash_col
		_head_mat.emission_enabled = true
		_head_mat.emission = flash_col
		_head_mat.emission_energy_multiplier = 2.0


func _restore_materials() -> void:
	if _body_mat != null:
		_body_mat.albedo_color = _body_base_color
		_body_mat.emission_enabled = false
	if _head_mat != null:
		_head_mat.albedo_color = _head_base_color
		_head_mat.emission_enabled = true
		_head_mat.emission = Color(1.0, 0.3, 0.15)
		_head_mat.emission_energy_multiplier = 0.5


func _reset_dummy() -> void:
	_is_alive = true
	current_hp = max_hp
	_wobble_deg = 0.0
	_restore_materials()
	_update_hp_label()


func _update_hp_label() -> void:
	hp_label.text = "HP %.0f" % current_hp
	hp_label.modulate = Color(0.85, 0.96, 1.0)


func _spawn_damage_popup(damage: float, is_headshot: bool, world_pos: Vector3) -> void:
	var scene_root: Node = get_parent() if get_parent() != null else get_tree().current_scene
	if scene_root == null:
		return

	var popup: Label3D = Label3D.new()
	popup.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	popup.no_depth_test = true
	popup.font_size = 56 if is_headshot else 40
	popup.outline_size = 10
	popup.text = "%.0f HEADSHOT!" % damage if is_headshot else "%.0f" % damage
	popup.modulate = Color(1.0, 0.85, 0.18) if is_headshot else Color(1.0, 1.0, 1.0)

	scene_root.add_child(popup)
	popup.global_position = world_pos + Vector3(0.0, 0.25, 0.0)

	var tween: Tween = popup.create_tween()
	tween.set_parallel(true)
	tween.tween_property(popup, "global_position:y", popup.global_position.y + 0.65, 0.55)
	tween.tween_property(popup, "modulate:a", 0.0, 0.55)
	tween.chain().tween_callback(popup.queue_free)
