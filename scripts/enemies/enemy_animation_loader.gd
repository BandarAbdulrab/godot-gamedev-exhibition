class_name EnemyAnimationLoader
extends RefCounted
## Extracts, retargets, configures looping, and caches Mixamo FBX animations
## into a reusable AnimationLibrary per enemy archetype so spawning 20+ enemies
## never re-instantiates heavy FBX scenes or leaks VRAM.

static var _library_cache: Dictionary = {}


static func get_or_build_library(
	cache_key: String,
	target_skeleton: Skeleton3D,
	anim_root: Node,
	anim_scenes: Dictionary
) -> AnimationLibrary:
	if target_skeleton == null or anim_root == null:
		return AnimationLibrary.new()

	var target_skel_path: String = String(anim_root.get_path_to(target_skeleton))
	if target_skel_path.is_empty():
		target_skel_path = "."
	var full_key: String = "%s|%s" % [cache_key, target_skel_path]
	if _library_cache.has(full_key):
		return _library_cache[full_key] as AnimationLibrary

	var bone_lookup: Dictionary = _build_bone_lookup(target_skeleton)
	var library: AnimationLibrary = AnimationLibrary.new()

	for clip_name_variant: Variant in anim_scenes.keys():
		var clip_name: String = String(clip_name_variant)
		var packed: PackedScene = anim_scenes[clip_name] as PackedScene
		if packed == null:
			continue

		var should_loop: bool = clip_name in ["idle", "walk", "run"]
		var extracted: Animation = _extract_animation_from_scene(
			packed, target_skel_path, target_skeleton, bone_lookup, should_loop
		)
		if extracted != null:
			library.add_animation(StringName(clip_name), extracted)

	_library_cache[full_key] = library
	return library


static func clear_cache() -> void:
	_library_cache.clear()


static func _build_bone_lookup(skeleton: Skeleton3D) -> Dictionary:
	var lookup: Dictionary = {}
	for bone_idx: int in range(skeleton.get_bone_count()):
		var bone_name: String = skeleton.get_bone_name(bone_idx)
		lookup[bone_name] = bone_name
		lookup[_normalize_bone_key(bone_name)] = bone_name
	return lookup


static func _normalize_bone_key(raw_name: String) -> String:
	var s: String = raw_name.to_lower()
	s = s.replace("mixamorig:", "")
	s = s.replace("mixamorig_", "")
	s = s.replace(":", "_")
	s = s.replace(" ", "_")
	return s


static func _extract_animation_from_scene(
	packed: PackedScene,
	target_skel_path: String,
	target_skeleton: Skeleton3D,
	bone_lookup: Dictionary,
	should_loop: bool
) -> Animation:
	var temp_instance: Node = packed.instantiate()
	if temp_instance == null:
		return null

	var src_player: AnimationPlayer = _find_animation_player(temp_instance)
	var result: Animation = null

	if src_player != null:
		var chosen_name: String = ""
		var anim_list: PackedStringArray = src_player.get_animation_list()
		for anim_name: String in anim_list:
			if anim_name == "RESET":
				continue
			chosen_name = anim_name
			break
		if chosen_name.is_empty() and anim_list.size() > 0:
			chosen_name = anim_list[0]

		if not chosen_name.is_empty():
			var raw_anim: Animation = src_player.get_animation(chosen_name)
			if raw_anim != null:
				result = _retarget_animation(raw_anim, target_skel_path, target_skeleton, bone_lookup, should_loop)

	temp_instance.free()
	return result


static func _find_animation_player(root: Node) -> AnimationPlayer:
	if root is AnimationPlayer:
		return root as AnimationPlayer
	for child: Node in root.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


static func _retarget_animation(
	src_anim: Animation,
	target_skel_path: String,
	target_skeleton: Skeleton3D,
	bone_lookup: Dictionary,
	should_loop: bool
) -> Animation:
	var anim: Animation = src_anim.duplicate(true) as Animation
	anim.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE

	var tracks_to_remove: Array[int] = []
	for i: int in range(anim.get_track_count()):
		var track_path: NodePath = anim.track_get_path(i)
		var subnames: String = track_path.get_concatenated_subnames()
		if subnames.is_empty():
			tracks_to_remove.append(i)
			continue

		var matched_bone: String = ""
		if target_skeleton.find_bone(subnames) != -1:
			matched_bone = subnames
		else:
			var norm_key: String = _normalize_bone_key(subnames)
			if bone_lookup.has(norm_key):
				matched_bone = String(bone_lookup[norm_key])

		if matched_bone.is_empty():
			tracks_to_remove.append(i)
			continue

		anim.track_set_path(i, NodePath("%s:%s" % [target_skel_path, matched_bone]))

		# Safety guard: if any looping Mixamo locomotion clip has unintended root-motion drift
		# on Hips X/Z, subtract the linear drift while keeping natural sway & vertical bob.
		if should_loop and anim.track_get_type(i) == Animation.TYPE_POSITION_3D:
			var low_bone: String = matched_bone.to_lower()
			if low_bone.ends_with("hips"):
				_strip_linear_xz_drift(anim, i)

	for idx: int in range(tracks_to_remove.size() - 1, -1, -1):
		anim.remove_track(tracks_to_remove[idx])

	return anim


static func _strip_linear_xz_drift(anim: Animation, track_idx: int) -> void:
	var key_count: int = anim.track_get_key_count(track_idx)
	if key_count < 2:
		return
	var first_pos: Vector3 = anim.track_get_key_value(track_idx, 0) as Vector3
	var last_pos: Vector3 = anim.track_get_key_value(track_idx, key_count - 1) as Vector3
	var drift: Vector2 = Vector2(last_pos.x - first_pos.x, last_pos.z - first_pos.z)
	if drift.length() < 0.15:
		return

	var first_time: float = anim.track_get_key_time(track_idx, 0)
	var last_time: float = anim.track_get_key_time(track_idx, key_count - 1)
	var span: float = maxf(last_time - first_time, 0.001)
	for k: int in range(key_count):
		var t_norm: float = (anim.track_get_key_time(track_idx, k) - first_time) / span
		var pos: Vector3 = anim.track_get_key_value(track_idx, k) as Vector3
		pos.x -= drift.x * t_norm
		pos.z -= drift.y * t_norm
		anim.track_set_key_value(track_idx, k, pos)
