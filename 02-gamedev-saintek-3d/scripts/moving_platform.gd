extends AnimatableBody3D

@export var move_offset: Vector3 = Vector3(10.0, 0.0, 0.0)
@export var travel_time: float = 3.5
@export var pause_time: float = 0.9
@export var phase_offset: float = 0.0

var _start_pos: Vector3
var _elapsed: float = 0.0


func _ready() -> void:
	sync_to_physics = true
	_start_pos = global_position
	_elapsed = phase_offset


func _physics_process(delta: float) -> void:
	_elapsed += delta
	var cycle: float = (travel_time + pause_time) * 2.0
	if cycle <= 0.001:
		return
	var t: float = fmod(_elapsed, cycle)
	var factor: float = 0.0
	if t < pause_time:
		factor = 0.0
	elif t < pause_time + travel_time:
		var u: float = (t - pause_time) / travel_time
		factor = 0.5 - 0.5 * cos(u * PI)
	elif t < pause_time * 2.0 + travel_time:
		factor = 1.0
	else:
		var u: float = (t - (pause_time * 2.0 + travel_time)) / travel_time
		factor = 0.5 + 0.5 * cos(u * PI)

	global_position = _start_pos + move_offset * factor