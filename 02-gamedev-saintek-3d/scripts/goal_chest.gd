extends Area3D

var _triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered or not body.is_in_group("player"):
		return
	_triggered = true
	var game := get_tree().current_scene
	if game and game.has_method("trigger_victory"):
		game.trigger_victory()