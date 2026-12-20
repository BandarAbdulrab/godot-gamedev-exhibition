extends Area3D

@export_enum("coin", "jewel", "heart") var item_type: String = "coin"
@export var score_value: int = 10
@export var spin_speed: float = 2.2
@export var bob_height: float = 0.2
@export var bob_speed: float = 2.8

var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false


func _ready() -> void:
	_base_y = position.y
	_time = randf() * TAU
	if item_type == "coin":
		add_to_group("coin")
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	rotate_y(spin_speed * delta)
	position.y = _base_y + sin(_time * bob_speed) * bob_height


func _on_body_entered(body: Node3D) -> void:
	if _collected or not body.is_in_group("player"):
		return
	_collected = true
	var game := get_tree().current_scene
	if game and game.has_method("on_collectible_picked"):
		game.on_collectible_picked(item_type, score_value)
	queue_free()