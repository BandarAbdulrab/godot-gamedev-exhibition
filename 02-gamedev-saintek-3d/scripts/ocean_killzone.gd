extends Area3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.is_in_group("player"):
		var game := get_tree().current_scene
		if game and game.has_method("on_player_fell_in_ocean"):
			game.on_player_fell_in_ocean()