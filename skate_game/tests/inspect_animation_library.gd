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
		var packed := load(asset_path) as PackedScene
		if packed == null:
			invalid_scenes.append(asset_path)
			continue
		var instance := packed.instantiate()
		root.add_child(instance)
		await process_frame
		for node in instance.find_children("*", "Skeleton3D", true, false):
			var skeleton := node as Skeleton3D
			skeleton_count += 1
			largest_skeleton = maxi(largest_skeleton, skeleton.get_bone_count())
		for node in instance.find_children("*", "AnimationPlayer", true, false):
			var player := node as AnimationPlayer
			for animation_name in player.get_animation_list():
				if str(animation_name).to_upper() == "RESET":
					continue
				var animation := player.get_animation(animation_name)
				if animation != null and animation.get_track_count() > 0:
					clip_count += 1
		instance.queue_free()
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
