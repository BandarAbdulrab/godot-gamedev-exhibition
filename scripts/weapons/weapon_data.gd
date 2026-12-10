class_name WeaponData
extends Resource
## Modular weapon configuration resource. All stats, model offsets, recoil,
## and audio clips are Inspector-tunable without touching code.

@export_group("Identity")
@export var weapon_name: String = "Pulse-9"
@export var slot_index: int = 0
@export var is_automatic: bool = false
@export var unlocked_by_default: bool = true

@export_group("Ballistics & Damage")
@export_range(5.0, 200.0, 1.0) var damage_per_pellet: float = 34.0
@export_range(1.0, 5.0, 0.1) var headshot_multiplier: float = 2.5
@export_range(1, 16, 1) var pellets_per_shot: int = 1
@export_range(30.0, 1200.0, 5.0) var fire_rate_rpm: float = 420.0
@export_range(10.0, 200.0, 1.0) var range_meters: float = 80.0
@export_range(0.0, 12.0, 0.1) var hip_spread_deg: float = 1.6
@export_range(0.0, 8.0, 0.05) var ads_spread_deg: float = 0.35
@export_range(0.0, 4.0, 0.05) var spread_per_shot_deg: float = 0.65
@export_range(0.5, 15.0, 0.25) var max_bloom_deg: float = 4.5
@export_range(2.0, 30.0, 0.5) var bloom_recovery_speed: float = 12.0

@export_group("Ammo & Reload")
@export_range(1, 100, 1) var mag_size: int = 15
@export_range(0, 600, 1) var starting_reserve: int = 120
@export_range(0, 600, 1) var max_reserve: int = 150
@export_range(0.4, 5.0, 0.05) var reload_time: float = 1.35

@export_group("Recoil & Procedural Feel")
@export_range(0.0, 10.0, 0.1) var recoil_pitch_deg: float = 1.4
@export_range(0.0, 5.0, 0.05) var recoil_yaw_deg: float = 0.45
@export_range(0.2, 1.0, 0.05) var ads_recoil_multiplier: float = 0.65
@export_range(0.0, 0.2, 0.005) var model_kick_back: float = 0.045
@export_range(0.0, 25.0, 0.5) var model_kick_up_deg: float = 7.5
@export_range(35.0, 75.0, 1.0) var ads_fov: float = 62.0
@export_range(4.0, 25.0, 0.5) var ads_speed: float = 11.0

@export_group("3D Model & Transform")
@export var model_scene: PackedScene
@export var isolate_node_name: String = ""
@export var reset_isolated_transform: bool = false
@export var hide_node_keywords: PackedStringArray = PackedStringArray()
@export var model_scale: Vector3 = Vector3.ONE
@export var model_rotation_deg: Vector3 = Vector3.ZERO
@export var hip_position: Vector3 = Vector3(0.20, -0.25, -0.40)
@export var ads_position: Vector3 = Vector3(0.0, -0.18, -0.32)
@export var muzzle_offset: Vector3 = Vector3(0.0, 0.08, -0.35)

@export_group("Audio")
@export var fire_sfx: AudioStream
@export var reload_sfx: AudioStream
@export var dry_fire_sfx: AudioStream
@export_range(0.8, 1.0, 0.01) var fire_pitch_min: float = 0.94
@export_range(1.0, 1.2, 0.01) var fire_pitch_max: float = 1.06
@export_range(-24.0, 6.0, 0.5) var fire_volume_db: float = -3.0
