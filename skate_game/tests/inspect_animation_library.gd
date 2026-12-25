extends SceneTree

var glb_paths: Array[String] = []

func _initialize() -> void:
	call_deferred("_run_test")

func _collect_glb_files(directory_path: String) -> void:
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return
	for file_name in directory.get_files():
		if file_name.to_lower().ends_with(".glb"):
			glb_paths.append(directory_path.path_join(file_name))
	for subdirectory in directory.get_directories():
		_collect_glb_files(directory_path.path_join(subdirectory))

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _dump_recovery_tree(node: Node, depth: int = 0) -> void:
	if depth > 16:
		return
	print("RECOVERY_TREE ", " ".repeat(depth), node.name, " [", node.get_class(), "]")
	for child in node.get_children():
		_dump_recovery_tree(child, depth + 1)

func _run_test() -> void:
	_collect_glb_files("res://assets/animations/kinemiq")
	if glb_paths.is_empty():
		push_error("Animation library test: no GLB assets found in the imported CC0 animation pack")
		quit(1)
		return

	var clip_count := 0
	var skeleton_count := 0
	var largest_skeleton := 0
	var invalid_scenes: Array[String] = []
	for asset_path in glb_paths:
		var instance: Node3D
		if asset_path.ends_with("Move_get_up_from_the_ground.glb"):
			# Blender authors this file and ships it as a raw GLB source asset.
			var document := GLTFDocument.new()
			var state := GLTFState.new()
			var parse_error := document.append_from_file(asset_path, state)
			if parse_error == OK:
				instance = document.generate_scene(state)
		else:
			var packed := load(asset_path) as PackedScene
			if packed != null:
				instance = packed.instantiate() as Node3D
		if instance == null:
			invalid_scenes.append(asset_path)
			continue
		root.add_child(instance)
		await process_frame
		if asset_path.ends_with("Move_get_up_from_the_ground.glb"):
			_dump_recovery_tree(instance)
			print("RECOVERY_SKELETON_COUNT ", instance.find_children("*", "Skeleton3D", true, false).size())
		var source_skeleton: Skeleton3D
		for node in instance.find_children("*", "Skeleton3D", true, false):
			var skeleton := node as Skeleton3D
			skeleton_count += 1
			largest_skeleton = maxi(largest_skeleton, skeleton.get_bone_count())
			if asset_path.ends_with("Move_get_up_from_the_ground.glb"):
				source_skeleton = skeleton
		for node in instance.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			for animation_name in player.get_animation_list():
				if str(animation_name).to_upper() == "RESET":
					continue
				var animation := player.get_animation(animation_name)
				if animation != null and animation.get_track_count() > 0:
					clip_count += 1
					if asset_path.ends_with("Move_get_up_from_the_ground.glb"):
						print("RECOVERY_SOURCE_PLAYER root=", player.root_node, " clips=", player.get_animation_list())
						print("RECOVERY_CLIP name=", animation_name, " length=", animation.length, " tracks=", animation.get_track_count())
						for track_index in range(animation.get_track_count()):
							print("RECOVERY_TRACK ", track_index, " path=", animation.track_get_path(track_index), " type=", animation.track_get_type(track_index))
		if asset_path.ends_with("Move_get_up_from_the_ground.glb") and source_skeleton != null:
			print("RECOVERY_SOURCE_SKELETON bones=", source_skeleton.get_bone_count())
			for bone_index in range(source_skeleton.get_bone_count()):
				print("RECOVERY_BONE ", bone_index, " ", source_skeleton.get_bone_name(bone_index), " parent=", source_skeleton.get_bone_parent(bone_index))
		instance.queue_free()
		await process_frame

	var mannequin_packed := load("res://assets/animations/kinemiq/KinemIQ_Mannequin.glb") as PackedScene
	if mannequin_packed != null:
		var mannequin := mannequin_packed.instantiate()
		root.add_child(mannequin)
		await process_frame
		var mannequin_skeleton := _find_skeleton(mannequin)
		if mannequin_skeleton != null:
			print("RECOVERY_MANNEQUIN_SKELETON bones=", mannequin_skeleton.get_bone_count())
			for bone_index in range(mannequin_skeleton.get_bone_count()):
				print("RECOVERY_MANNEQUIN_BONE ", bone_index, " ", mannequin_skeleton.get_bone_name(bone_index), " parent=", mannequin_skeleton.get_bone_parent(bone_index))
		_dump_recovery_tree(mannequin)
		mannequin.queue_free()
		await process_frame

	if not invalid_scenes.is_empty():
		push_error("Animation library test: invalid GLB scenes: " + str(invalid_scenes))
		quit(1)
		return
	if skeleton_count == 0 or largest_skeleton < 50:
		push_error("Animation library test: expected a humanoid source rig with at least 50 bones; found skeletons=" + str(skeleton_count) + " largest=" + str(largest_skeleton))
		quit(1)
		return
	if clip_count < 25:
		push_error("Animation library test: expected at least 25 imported clips; found " + str(clip_count))
		quit(1)
		return

	print("Animation library test passed: files=", glb_paths.size(), " skeletons=", skeleton_count, " max_bones=", largest_skeleton, " clips=", clip_count)
	quit(0)
