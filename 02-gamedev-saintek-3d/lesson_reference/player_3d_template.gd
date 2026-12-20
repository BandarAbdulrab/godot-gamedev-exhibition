extends CharacterBody3D

@export_group("Movement")
## Character maximum run speed on the ground in meters per second.
@export var move_speed := 8.0
## Ground movement acceleration in meters per second squared.
@export var acceleration := 20.0
## When the player is on the ground and presses the jump button, the vertical
## velocity is set to this value.
@export var jump_impulse := 12.0
## Player model rotation speed in arbitrary units. Controls how fast the
## character skin orients to the movement or camera direction.
@export var rotation_speed := 12.0
## Minimum horizontal speed on the ground. This controls when the character skin's
## animation tree changes between the idle and running states.
@export var stopping_speed := 1.0
## Grace period (seconds) to still jump right after walking off a ledge.
@export var coyote_time := 0.12
## Pre-land buffer (seconds) so pressing jump slightly early still fires on landing.
@export var jump_buffer_time := 0.12

@export_group("Camera")
@export_range(0.0, 1.0) var mouse_sensitivity := 0.25
@export var tilt_upper_limit := PI / 3.0
@export var tilt_lower_limit := -PI / 8.0

## Each frame, we find the height of the ground below the player and store it here.
## The camera uses this to keep a fixed height while the player jumps, for example.
var ground_height := 0.0

var _gravity := -30.0
var _was_on_floor_last_frame := true
var _camera_input_direction := Vector2.ZERO
var _coyote_timer := 0.0
var _jump_buffer_timer := 0.0
var _step_timer := 0.0
var _step_streams: Array[AudioStream] = []
var _step_player: AudioStreamPlayer3D = null

## The last movement or aim direction input by the player. We use this to orient
## the character model.
@onready var _last_input_direction := global_basis.z
# We store the initial position of the player to reset to it when the player falls off the map.
@onready var _start_position := global_position

@onready var _camera_pivot: Node3D = %CameraPivot
@onready var _camera: Camera3D = %Camera3D
@onready var _skin: SophiaSkin = %SophiaSkin
@onready var _landing_sound: AudioStreamPlayer3D = %LandingSound
@onready var _jump_sound: AudioStreamPlayer3D = %JumpSound
@onready var _dust_particles: GPUParticles3D = %DustParticles


func _ready() -> void:
	_setup_footsteps()
	Events.kill_plane_touched.connect(func on_kill_plane_touched() -> void:
		global_position = _start_position
		velocity = Vector3.ZERO
		_skin.idle()
		set_physics_process(true)
	)
	Events.flag_reached.connect(func on_flag_reached() -> void:
		set_physics_process(false)
		_skin.idle()
		_dust_particles.emitting = false
	)


func _setup_footsteps() -> void:
	for i in range(1, 6):
		var path := "res://player/sounds/robot_step_%02d.wav" % i
		if ResourceLoader.exists(path):
			var stream := load(path) as AudioStream
			if stream != null:
				_step_streams.append(stream)
	if not _step_streams.is_empty():
		_step_player = AudioStreamPlayer3D.new()
		_step_player.name = "FootstepSound"
		_step_player.volume_db = -7.0
		_step_player.max_distance = 18.0
		add_child(_step_player)


func _unhandled_input(event: InputEvent) -> void:
	if mouse_sensitivity <= 0.0:
		return
	var player_is_using_mouse := (
		event is InputEventMouseMotion
		and event.device != -1
		and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	)
	if player_is_using_mouse:
		_camera_input_direction.x = -event.relative.x * mouse_sensitivity
		_camera_input_direction.y = -event.relative.y * mouse_sensitivity


func _physics_process(delta: float) -> void:
	if mouse_sensitivity > 0.0:
		_camera_pivot.rotation.x += _camera_input_direction.y * delta
		_camera_pivot.rotation.x = clamp(_camera_pivot.rotation.x, tilt_lower_limit, tilt_upper_limit)
		_camera_pivot.rotation.y += _camera_input_direction.x * delta
	_camera_input_direction = Vector2.ZERO

	# Combine keyboard/gamepad stick with touch virtual joystick
	var raw_input := Input.get_vector("move_left", "move_right", "move_up", "move_down", 0.15)
	if GameSettings.touch_move_vector.length_squared() > raw_input.length_squared():
		raw_input = GameSettings.touch_move_vector
	var input_strength := minf(raw_input.length(), 1.0)

	# Project movement onto ground plane aligned with camera
	var forward := _camera.global_basis.z
	var right := _camera.global_basis.x
	forward.y = 0.0
	right.y = 0.0
	if forward.length_squared() > 0.0001:
		forward = forward.normalized()
	if right.length_squared() > 0.0001:
		right = right.normalized()

	var move_direction := forward * raw_input.y + right * raw_input.x
	if move_direction.length_squared() > 0.0001:
		move_direction = move_direction.normalized()
	else:
		move_direction = Vector3.ZERO

	# Orient character smoothly toward movement direction
	if input_strength > 0.15 and move_direction.length_squared() > 0.0001:
		_last_input_direction = move_direction
	var target_angle := Vector3.BACK.signed_angle_to(_last_input_direction, Vector3.UP)
	_skin.global_rotation.y = lerp_angle(_skin.global_rotation.y, target_angle, rotation_speed * delta)

	# Horizontal acceleration preserving analog stick magnitude
	var y_velocity := velocity.y
	velocity.y = 0.0
	var target_velocity := move_direction * (move_speed * input_strength)
	velocity = velocity.move_toward(target_velocity, acceleration * delta)
	if input_strength < 0.05 and velocity.length_squared() < stopping_speed:
		velocity = Vector3.ZERO
	velocity.y = y_velocity + _gravity * delta

	# Coyote time & jump buffering (supports keyboard, gamepad, and touch jump)
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	var jump_pressed := Input.is_action_just_pressed("jump") or GameSettings.consume_touch_jump()
	if jump_pressed:
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	var ground_speed := Vector2(velocity.x, velocity.z).length()
	var did_jump := false
	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_impulse
		_coyote_timer = 0.0
		_jump_buffer_timer = 0.0
		did_jump = true
		_skin.jump()
		if not GameSettings.sfx_muted:
			_jump_sound.play()
	elif not is_on_floor() and velocity.y < 0.0:
		_skin.fall()
	elif is_on_floor():
		if ground_speed > 0.25:
			_skin.move()
		else:
			_skin.idle()

	_dust_particles.emitting = is_on_floor() and ground_speed > 0.5

	# Randomized footsteps while running on ground
	if is_on_floor() and ground_speed > 1.2 and not did_jump:
		_step_timer -= delta * clampf(ground_speed / move_speed, 0.45, 1.2)
		if _step_timer <= 0.0:
			_step_timer = 0.34
			if _step_player != null and not GameSettings.sfx_muted and not _step_streams.is_empty():
				_step_player.stream = _step_streams[randi() % _step_streams.size()]
				_step_player.pitch_scale = randf_range(0.92, 1.08)
				_step_player.play()
	else:
		_step_timer = 0.08

	if is_on_floor() and not _was_on_floor_last_frame:
		if not GameSettings.sfx_muted:
			_landing_sound.play()

	_was_on_floor_last_frame = is_on_floor()
	move_and_slide()
