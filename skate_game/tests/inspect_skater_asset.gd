extends SceneTree

func _initialize() -> void:
	call_deferred("_inspect")

func _inspect() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var parse_error := document.append_from_file("res://assets/skateboarder.glb", state)
	if parse_error != OK:
		push_error("ASSET_INSPECT: could not parse Blender skateboarder.glb, error=" + str(parse_error))
		quit(1)
		return
	var instance := document.generate_scene(state)
	if instance == null:
		push_error("ASSET_INSPECT: skateboarder.glb did not generate a scene")
		quit(1)
		return
	root.add_child(instance)
	await process_frame
	_dump_tree(instance, 0)
	var skeleton := _find_skeleton(instance)
	if skeleton != null:
		print("ASSET_SKELETON count=", skeleton.get_bone_count())
		for index in range(skeleton.get_bone_count()):
			print("ASSET_BONE ", index, " ", skeleton.get_bone_name(index), " parent=", skeleton.get_bone_parent(index), " rest=", skeleton.get_bone_rest(index))
	var players := instance.find_children("*", "AnimationPlayer", true, false)
	print("ASSET_ANIMATION_PLAYERS ", players.size())
	for player_node in players:
		var player := player_node as AnimationPlayer
		print("ASSET_ANIMATIONS ", player.get_path(), " ", player.get_animation_list())
	var trees := instance.find_children("*", "AnimationTree", true, false)
	print("ASSET_ANIMATION_TREES ", trees.size())
	quit(0)

func _dump_tree(node: Node, depth: int) -> void:
	var prefix := " ".repeat(mini(depth, 20))
	var detail := ""
	if node is VisualInstance3D:
		var visual := node as VisualInstance3D
		detail = " visible=" + str(visual.visible) + " layers=" + str(visual.layers) + " aabb=" + str(visual.get_aabb())
	if node is Node3D:
		detail += " pos=" + str((node as Node3D).position) + " rot=" + str((node as Node3D).rotation)
	print("ASSET_NODE ", prefix, node.name, " [", node.get_class(), "]", detail)
	for child in node.get_children():
		_dump_tree(child, depth + 1)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
