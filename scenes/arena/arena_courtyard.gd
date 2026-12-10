class_name ArenaCourtyard
extends Node3D
## Arena controller for BREACHPOINT: SAIZU (Milestone 2).
## Handles subtle ambient sci-fi motion (Perk hologram float, reactor/beacon pulse)
## and exposes clean spawn/terminal anchors for Milestone 3 and Milestone 4.

@export_group("Ambient Atmosphere")
@export var animate_hologram: bool = true
@export_range(0.0, 0.35, 0.01) var hologram_bob_amplitude: float = 0.12
@export_range(0.2, 4.0, 0.1) var hologram_bob_speed: float = 1.6
@export_range(0.0, 20.0, 0.5) var hologram_sway_degrees: float = 7.0

@export_group("Lighting Pulse")
@export var pulse_reactor_light: bool = true
@export_range(0.5, 12.0, 0.1) var reactor_base_energy: float = 6.0
@export_range(0.0, 2.5, 0.05) var reactor_pulse_amplitude: float = 0.75
@export_range(0.2, 5.0, 0.1) var reactor_pulse_speed: float = 1.8

@export var pulse_breach_beacons: bool = true
@export_range(0.5, 12.0, 0.1) var beacon_base_energy: float = 5.5
@export_range(0.0, 2.5, 0.05) var beacon_pulse_amplitude: float = 1.0
@export_range(0.5, 6.0, 0.1) var beacon_pulse_speed: float = 2.4

@export_group("Arena Progression")
@export var start_with_pistol_only: bool = true
@export var attract_mode: bool = false

@onready var _perk_hologram: MeshInstance3D = get_node_or_null("DiegeticBranding/PerkHologramBanner/HologramQuad") as MeshInstance3D
@onready var _reactor_light: OmniLight3D = get_node_or_null("LightingAndAtmosphere/AccentLights/ReactorGlowLight") as OmniLight3D
@onready var _spawn_points_root: Node3D = get_node_or_null("SpawnPoints") as Node3D
@onready var _terminal_anchors_root: Node3D = get_node_or_null("TerminalAnchors") as Node3D

var _hologram_base_pos: Vector3 = Vector3.ZERO
var _hologram_base_rot_y: float = 0.0
var _beacon_lights: Array[OmniLight3D] = []
var _elapsed: float = 0.0


func prepare_attract_mode() -> void:
	## Call BEFORE adding ArenaCourtyard to the SceneTree to run it purely as an
	## atmospheric Attract Mode backdrop without Player, HUD, or WaveSpawner,
	## while keeping baked LightmapGI, ReflectionProbe, hologram, and terminals intact.
	attract_mode = true
	for node_name: String in ["Player", "HUD", "WaveSpawner"]:
		var child: Node = get_node_or_null(node_name)
		if child != null:
			remove_child(child)
			child.free()


func _ready() -> void:
	if not attract_mode:
		GameState.reset_run()

	if _perk_hologram != null:
		_hologram_base_pos = _perk_hologram.position
		_hologram_base_rot_y = _perk_hologram.rotation.y

	var accent_root: Node = get_node_or_null("LightingAndAtmosphere/AccentLights")
	if accent_root != null:
		for child: Node in accent_root.get_children():
			if child is OmniLight3D and child.name.begins_with("GateLight_"):
				_beacon_lights.append(child as OmniLight3D)

	_align_terminals_to_anchors()
	if not attract_mode and start_with_pistol_only:
		call_deferred("_apply_arena_starting_loadout")


func _process(delta: float) -> void:
	_elapsed += delta

	if animate_hologram and _perk_hologram != null:
		var bob: float = sin(_elapsed * hologram_bob_speed) * hologram_bob_amplitude
		var sway: float = sin(_elapsed * hologram_bob_speed * 0.65) * deg_to_rad(hologram_sway_degrees)
		_perk_hologram.position.y = _hologram_base_pos.y + bob
		_perk_hologram.rotation.y = _hologram_base_rot_y + sway

	if pulse_reactor_light and _reactor_light != null:
		_reactor_light.light_energy = reactor_base_energy + sin(_elapsed * reactor_pulse_speed) * reactor_pulse_amplitude

	if pulse_breach_beacons and not _beacon_lights.is_empty():
		for i: int in range(_beacon_lights.size()):
			var phase: float = float(i) * 1.1
			_beacon_lights[i].light_energy = beacon_base_energy + sin(_elapsed * beacon_pulse_speed + phase) * beacon_pulse_amplitude


func get_enemy_spawn_points() -> Array[Marker3D]:
	var points: Array[Marker3D] = []
	if _spawn_points_root == null:
		return points
	for child: Node in _spawn_points_root.get_children():
		if child is Marker3D:
			points.append(child as Marker3D)
	return points


func get_terminal_anchors() -> Dictionary:
	var anchors: Dictionary = {}
	if _terminal_anchors_root == null:
		return anchors
	for child: Node in _terminal_anchors_root.get_children():
		if child is Marker3D:
			anchors[child.name] = child
	return anchors


func _align_terminals_to_anchors() -> void:
	var anchors: Dictionary = get_terminal_anchors()
	var terminals_root: Node = get_node_or_null("Terminals")
	if terminals_root == null or anchors.is_empty():
		return

	var mapping: Dictionary = {
		"Terminal_WeaponWallBuy": "Anchor_WeaponWallBuy",
		"Terminal_AmmoCrate": "Anchor_AmmoCrate",
		"Terminal_OverclockPerk": "Anchor_OverclockPerk",
	}
	for terminal_name: String in mapping.keys():
		var anchor_name: String = str(mapping[terminal_name])
		var term_node: Node3D = terminals_root.get_node_or_null(terminal_name) as Node3D
		var anchor_node: Marker3D = anchors.get(anchor_name, null) as Marker3D
		if term_node != null and anchor_node != null:
			term_node.global_transform = anchor_node.global_transform


func _apply_arena_starting_loadout() -> void:
	var players: Array[Node] = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		return
	var player: PlayerController = players[0] as PlayerController
	if player != null and player.weapon_manager != null:
		player.weapon_manager.set_arena_pistol_only_loadout()
