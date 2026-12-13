extends SceneTree

const MODEL_ROOT := "res://assets/kenney_mini_skate/Models/GLB format"
const REQUIRED_MODELS := [
	"bowl-corner-inner.glb", "bowl-corner-outer.glb", "bowl-side.glb",
	"character-skate-boy.glb", "character-skate-girl.glb",
	"floor-concrete.glb", "floor-wood.glb", "half-pipe.glb",
	"obstacle-box.glb", "obstacle-end.glb", "obstacle-middle.glb",
	"pallet.glb", "rail-curve.glb", "rail-high.glb", "rail-low.glb",
	"rail-slope.glb", "skateboard.glb", "steps.glb",
	"structure-platform.glb", "structure-wood.glb"
]

func _initialize() -> void:
	call_deferred("_run_test")

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _run_test() -> void:
	var missing: Array[String] = []
	for model_name in REQUIRED_MODELS:
		var asset_path := MODEL_ROOT.path_join(model_name)
		var packed := load(asset_path) as PackedScene
		if packed == null:
			missing.append(model_name)
			continue
		var instance := packed.instantiate()
		root.add_child(instance)
		await process_frame
		var mesh_count := instance.find_children("*", "MeshInstance3D", true, false).size()
		var combined := AABB()
		var has_bounds := false
		for node in instance.find_children("*", "VisualInstance3D", true, false):
			if not node is VisualInstance3D:
				continue
			var visual := node as VisualInstance3D
			var bounds := visual.transform * visual.get_aabb()
			if has_bounds:
				combined = combined.merge(bounds)
			else:
				combined = bounds
				has_bounds = true
		print("KENNEY_ASSET ", model_name,
			" meshes=", mesh_count,
			" bounds=", combined.size if has_bounds else Vector3.ZERO)
		if model_name in ["character-skate-boy.glb", "character-skate-girl.glb"]:
			var skeleton := _find_skeleton(instance)
			if skeleton == null:
				push_error("Kenney character is missing Skeleton3D: " + model_name)
				quit(1)
				return
			print("KENNEY_CHARACTER ", model_name, " bones=", skeleton.get_bone_count())
			for index in range(skeleton.get_bone_count()):
				print("KENNEY_BONE ", model_name, " ", index, " ",
					skeleton.get_bone_name(index), " parent=", skeleton.get_bone_parent(index))
			var players := instance.find_children("*", "AnimationPlayer", true, false)
			var total_clips := 0
			for player_node in players:
				var player := player_node as AnimationPlayer
				print("KENNEY_ANIMATION_PLAYER ", model_name,
					" root=", player.root_node, " clips=", player.get_animation_list())
				for animation_name in player.get_animation_list():
					var animation := player.get_animation(animation_name)
					if animation == null or str(animation_name).to_upper() == "RESET":
						continue
					total_clips += 1
					print("KENNEY_CLIP ", model_name, " ", animation_name,
						" duration=", animation.length, " tracks=", animation.get_track_count())
					for track_index in range(mini(animation.get_track_count(), 20)):
						print("KENNEY_TRACK ", model_name, " ",
							animation.track_get_path(track_index),
							" type=", animation.track_get_type(track_index))
			print("KENNEY_ANIMATION_TOTAL ", model_name,
				" players=", players.size(), " clips=", total_clips)
		instance.queue_free()
		await process_frame

	if not missing.is_empty():
		push_error("Kenney Mini Skate assets could not be loaded: " + str(missing))
		quit(1)
		return
	if not FileAccess.file_exists("res://assets/kenney_mini_skate/License.txt"):
		push_error("Kenney Mini Skate CC0 license file is missing")
		quit(1)
		return
	print("KENNEY_ASSET_TEST_OK models=", REQUIRED_MODELS.size())
	quit(0)
