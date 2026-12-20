extends Node
## Persistent Top 10 Exhibition Booth Leaderboard for BREACHPOINT: SAIZU (Milestone 5).
## Registered as the `LeaderboardManager` autoload in project.godot.
## Persists entries (`name`, `score`, `wave`, `headshots`, `kills`) to `user://leaderboard.json`.

const SAVE_PATH: String = "user://leaderboard.json"
const MAX_ENTRIES: int = 10
const MAX_NAME_LENGTH: int = 10
const DEFAULT_CALLSIGN_PREFIX: String = "AEGIS-"

@export var seed_placeholder_scores_on_first_run: bool = true

var _entries: Array[Dictionary] = []
var _last_submitted_entry_id: String = ""
var _guest_counter: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_leaderboard()


func get_top_entries() -> Array[Dictionary]:
	var copy: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		copy.append(entry.duplicate(true))
	return copy


func get_high_score() -> int:
	if _entries.is_empty():
		return 0
	return int(_entries[0].get("score", 0))


func is_new_high_score(score_value: int) -> bool:
	if score_value <= 0:
		return false
	if _entries.is_empty():
		return true
	return score_value > int(_entries[0].get("score", 0))


func is_qualifying_score(score_value: int) -> bool:
	if score_value <= 0:
		return false
	if _entries.size() < MAX_ENTRIES:
		return true
	return score_value > int(_entries[MAX_ENTRIES - 1].get("score", 0))


func get_predicted_rank(score_value: int, wave_value: int = 1, headshots_value: int = 0) -> int:
	if not is_qualifying_score(score_value):
		return -1
	var rank: int = 1
	for entry: Dictionary in _entries:
		var e_score: int = int(entry.get("score", 0))
		var e_wave: int = int(entry.get("wave", 1))
		var e_hs: int = int(entry.get("headshots", 0))
		if score_value > e_score:
			return rank
		if score_value == e_score and wave_value > e_wave:
			return rank
		if score_value == e_score and wave_value == e_wave and headshots_value > e_hs:
			return rank
		rank += 1
	return rank if rank <= MAX_ENTRIES else -1


func get_default_callsign() -> String:
	return "%s%02d" % [DEFAULT_CALLSIGN_PREFIX, _guest_counter]


func get_last_submitted_entry_id() -> String:
	return _last_submitted_entry_id


func submit_score(
	player_name: String,
	score_value: int,
	wave_value: int,
	headshots_value: int,
	kills_value: int
) -> int:
	var clean_name: String = sanitize_callsign(player_name)
	if clean_name.is_empty():
		clean_name = get_default_callsign()
		_guest_counter = (_guest_counter % 99) + 1

	var entry_id: String = "%d_%d" % [Time.get_ticks_usec(), randi()]
	var new_entry: Dictionary = {
		"id": entry_id,
		"name": clean_name,
		"score": maxi(score_value, 0),
		"wave": maxi(wave_value, 1),
		"headshots": maxi(headshots_value, 0),
		"kills": maxi(kills_value, 0),
	}

	_entries.append(new_entry)
	_sort_and_trim()

	var placed_rank: int = -1
	for i: int in range(_entries.size()):
		if str(_entries[i].get("id", "")) == entry_id:
			placed_rank = i + 1
			break

	_last_submitted_entry_id = entry_id if placed_rank > 0 else ""
	save_leaderboard()
	Events.leaderboard_updated.emit(get_top_entries())
	return placed_rank


func clear_and_reseed_leaderboard(reseed_defaults: bool = true) -> void:
	_entries.clear()
	_last_submitted_entry_id = ""
	_guest_counter = 1
	if reseed_defaults:
		_entries = _build_seed_entries()
		_sort_and_trim()
	save_leaderboard()
	Events.leaderboard_updated.emit(get_top_entries())


func sanitize_callsign(raw_name: String) -> String:
	var upper: String = raw_name.strip_edges().to_upper()
	var filtered: String = ""
	for i: int in range(upper.length()):
		var ch: String = upper.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_upper_alpha: bool = code >= 65 and code <= 90
		var is_digit: bool = code >= 48 and code <= 57
		var is_allowed_punct: bool = ch == "-" or ch == "_" or ch == " "
		if is_upper_alpha or is_digit or is_allowed_punct:
			filtered += ch
	filtered = filtered.strip_edges()
	if filtered.length() > MAX_NAME_LENGTH:
		filtered = filtered.substr(0, MAX_NAME_LENGTH).strip_edges()
	return filtered


func load_leaderboard() -> void:
	_entries.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		if seed_placeholder_scores_on_first_run:
			_entries = _build_seed_entries()
			_sort_and_trim()
		save_leaderboard()
		Events.leaderboard_updated.emit(get_top_entries())
		return

	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_warning("LeaderboardManager: Failed to open %s for reading." % SAVE_PATH)
		if seed_placeholder_scores_on_first_run:
			_entries = _build_seed_entries()
			_sort_and_trim()
		return

	var raw_text: String = file.get_as_text()
	file.close()

	var parsed: Variant = JSON.parse_string(raw_text)
	if parsed is Dictionary:
		var data: Dictionary = parsed as Dictionary
		_guest_counter = maxi(1, int(data.get("guest_counter", 1)))
		var raw_list: Variant = data.get("entries", [])
		if raw_list is Array:
			for item: Variant in (raw_list as Array):
				if item is Dictionary:
					var d: Dictionary = item as Dictionary
					var clean_name: String = sanitize_callsign(str(d.get("name", "")))
					if clean_name.is_empty():
						clean_name = "AEGIS-01"
					_entries.append({
						"id": str(d.get("id", "")),
						"name": clean_name,
						"score": maxi(int(d.get("score", 0)), 0),
						"wave": maxi(int(d.get("wave", 1)), 1),
						"headshots": maxi(int(d.get("headshots", 0)), 0),
						"kills": maxi(int(d.get("kills", 0)), 0),
					})
	elif seed_placeholder_scores_on_first_run:
		_entries = _build_seed_entries()

	_sort_and_trim()
	Events.leaderboard_updated.emit(get_top_entries())


func save_leaderboard() -> void:
	var user_dir_abs: String = ProjectSettings.globalize_path("user://")
	if not user_dir_abs.is_empty():
		DirAccess.make_dir_recursive_absolute(user_dir_abs)

	var payload: Dictionary = {
		"version": 1,
		"guest_counter": _guest_counter,
		"entries": _entries,
	}
	var json_text: String = JSON.stringify(payload, "\t")
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("LeaderboardManager: Failed to write %s (error %d)." % [SAVE_PATH, FileAccess.get_open_error()])
		return
	file.store_string(json_text)
	file.close()


func _sort_and_trim() -> void:
	_entries.sort_custom(_compare_entries)
	if _entries.size() > MAX_ENTRIES:
		_entries.resize(MAX_ENTRIES)


func _compare_entries(a: Dictionary, b: Dictionary) -> bool:
	var score_a: int = int(a.get("score", 0))
	var score_b: int = int(b.get("score", 0))
	if score_a != score_b:
		return score_a > score_b

	var wave_a: int = int(a.get("wave", 1))
	var wave_b: int = int(b.get("wave", 1))
	if wave_a != wave_b:
		return wave_a > wave_b

	var hs_a: int = int(a.get("headshots", 0))
	var hs_b: int = int(b.get("headshots", 0))
	if hs_a != hs_b:
		return hs_a > hs_b

	return int(a.get("kills", 0)) > int(b.get("kills", 0))


func _build_seed_entries() -> Array[Dictionary]:
	# Balanced booth target scores spanning Waves 1-5 so first-time visitors can
	# crack the Top 10 early while skilled players chase #1 past the Wave 5 Brute!
	return [
		{ "id": "seed_1", "name": "SAIZU-ACE", "score": 9850, "wave": 5, "headshots": 38, "kills": 64 },
		{ "id": "seed_2", "name": "AEGIS-07",  "score": 7620, "wave": 4, "headshots": 29, "kills": 51 },
		{ "id": "seed_3", "name": "NOVA-K9",   "score": 6140, "wave": 4, "headshots": 22, "kills": 43 },
		{ "id": "seed_4", "name": "CYBER-404", "score": 4890, "wave": 3, "headshots": 18, "kills": 34 },
		{ "id": "seed_5", "name": "VORTEX-X",  "score": 3760, "wave": 3, "headshots": 14, "kills": 28 },
		{ "id": "seed_6", "name": "PULSE-11",  "score": 2840, "wave": 2, "headshots": 11, "kills": 21 },
		{ "id": "seed_7", "name": "SECTOR-09", "score": 2150, "wave": 2, "headshots": 8,  "kills": 16 },
		{ "id": "seed_8", "name": "GHOST-22",  "score": 1580, "wave": 2, "headshots": 6,  "kills": 12 },
		{ "id": "seed_9", "name": "ROOKIE-3",  "score": 1120, "wave": 1, "headshots": 4,  "kills": 8  },
		{ "id": "seed_10", "name": "CADET-01", "score": 780,  "wave": 1, "headshots": 2,  "kills": 6  },
	]
