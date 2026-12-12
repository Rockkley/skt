extends SceneTree

func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("3D smoke test: main scene did not load")
		quit(1)
		return
	var main := packed.instantiate()
	root.add_child(main)
	await process_frame
	if not main is Node3D:
		push_error("3D smoke test: root is not Node3D")
		quit(1)
		return
	main.call("_start_level", 0)
	await process_frame
	var found_skater := main.get_node_or_null("Skater")
	var found_camera: Camera3D
	for camera_node in main.find_children("*", "Camera3D", true, false):
		if camera_node is Camera3D:
			found_camera = camera_node as Camera3D
			break
	if found_camera == null:
		for child in main.get_children():
			print("3D smoke child: ", child.name, " / ", child.get_class())
	var found_level := main.get_node_or_null("Level")
	if found_skater == null or not found_skater is CharacterBody3D:
		push_error("3D smoke test: CharacterBody3D skater missing")
		quit(1)
		return
	if found_camera == null or not found_camera is Camera3D:
		push_error("3D smoke test: Camera3D missing")
		quit(1)
		return
	if found_level == null or found_level.get_child_count() < 10:
		push_error("3D smoke test: generated skate spot is incomplete")
		quit(1)
		return
	if found_skater.get_node_or_null("Skateboard/Imported textured skateboard") == null:
		push_error("3D smoke test: imported textured skateboard missing")
		quit(1)
		return
	var imported_character := found_skater.get_node_or_null("Skater model/Skater character mesh")
	if imported_character == null:
		push_error("3D smoke test: imported hero character missing")
		quit(1)
		return
	var visual_root := found_skater.get_node_or_null("Skater model") as Node3D
	if visual_root == null or absf(visual_root.position.y - 0.205) > 0.01:
		push_error("3D smoke test: skater feet are not aligned to the skateboard deck")
		quit(1)
		return
	var hero_skeleton := _find_skeleton(imported_character)
	if hero_skeleton == null or hero_skeleton.get_bone_count() < 15:
		push_error("3D smoke test: imported skater skeleton is missing or incomplete")
		quit(1)
		return
	print("3D smoke test passed: third-person scene, skater, board, camera and skate spot instantiated")
	quit(0)
