extends Area3D

@export var checkpoint_name: String = "Island Checkpoint"
@export var respawn_offset: Vector3 = Vector3(0.0, 1.2, 0.0)

var _activated: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _activated or not body.is_in_group("player"):
		return
	_activated = true
	var game := get_tree().current_scene
	if game and game.has_method("set_checkpoint"):
		game.set_checkpoint(global_position + respawn_offset, checkpoint_name)
	for c in get_children():
		if c is OmniLight3D:
			var light := c as OmniLight3D
			light.light_color = Color(0.25, 1.0, 0.45)
			light.light_energy = 5.0
			var ltw := create_tween()
			ltw.tween_property(light, "light_energy", 3.0, 0.45)
		elif c is MeshInstance3D:
			var mesh_node := c as MeshInstance3D
			var base_scale: Vector3 = mesh_node.scale
			var mtw := create_tween()
			mtw.tween_property(mesh_node, "scale", base_scale * Vector3(1.18, 1.25, 1.18), 0.14)
			mtw.tween_property(mesh_node, "scale", base_scale, 0.22)