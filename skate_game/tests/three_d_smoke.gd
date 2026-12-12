extends SceneTree

func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _count_visible_meshes(root_node: Node) -> int:
	var count := 0
	for node in root_node.find_children("*", "VisualInstance3D", true, false):
		if node is VisualInstance3D and (node as VisualInstance3D).visible:
			count += 1
	return count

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
	var found_level := main.get_node_or_null("Level")
	var found_camera: Camera3D
	for camera_node in main.find_children("*", "Camera3D", true, false):
		if camera_node is Camera3D:
			found_camera = camera_node as Camera3D
			break
	if found_skater == null or not found_skater is CharacterBody3D:
		push_error("3D smoke test: CharacterBody3D skater missing")
		quit(1)
		return
	if found_camera == null:
		push_error("3D smoke test: Camera3D missing")
		quit(1)
		return
	if found_camera.global_position.distance_to(found_skater.global_position) > 4.2:
		push_error("3D smoke test: third-person camera is still too far from the skater")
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

	var character := found_skater.get_node_or_null("Skater model/Skater character mesh")
	if character == null or not character is Node3D or not (character as Node3D).visible:
		push_error("3D smoke test: imported hero character missing or hidden")
		quit(1)
		return
	if _count_visible_meshes(character) < 1:
		push_error("3D smoke test: imported skater has no visible renderable mesh")
		quit(1)
		return
	var unwanted_prop := character.find_child("skateboarder_prop", true, false) as VisualInstance3D
	var unwanted_outline := character.find_child("skateboarder_outline", true, false) as VisualInstance3D
	if unwanted_prop == null or unwanted_prop.visible or unwanted_outline == null or unwanted_outline.visible:
		push_error("3D smoke test: hand-held board mesh or its duplicate outline is still visible")
		quit(1)
		return
	var hero_skeleton := _find_skeleton(character)
	if hero_skeleton == null or hero_skeleton.get_bone_count() < 15:
		push_error("3D smoke test: imported skater skeleton missing")
		quit(1)
		return
	var bone_map: Dictionary = found_skater.get("hero_bones")
	if not bone_map.has("leftarm") or not bone_map.has("rightarm") or not bone_map.has("hips"):
		push_error("3D smoke test: Mixamo bone-name normalization did not map the skater rig")
		quit(1)
		return
	found_skater.call("_update_hero_bones", 0.15, true, 0.18, 0.0, false)
	var left_arm_pose := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftarm"]))
	var right_arm_pose := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightarm"]))
	if left_arm_pose.get_angle() < 0.55 or right_arm_pose.get_angle() < 0.55:
		push_error("3D smoke test: imported skater arms remain in a T-pose")
		quit(1)
		return
	var left_knee_index := int(bone_map["leftleg"])
	var right_knee_index := int(bone_map["rightleg"])
	var left_knee_x := hero_skeleton.get_bone_pose_rotation(left_knee_index).get_euler().x
	var right_knee_x := hero_skeleton.get_bone_pose_rotation(right_knee_index).get_euler().x
	if left_knee_x < 0.25 or right_knee_x < 0.25 or absf(left_knee_x - right_knee_x) > 0.18:
		push_error("3D smoke test: skate stance knees are not symmetrically loaded")
		quit(1)
		return
	var elbow_left := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftforearm"]))
	var elbow_right := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightforearm"]))
	if elbow_left.get_angle() < 0.45 or elbow_right.get_angle() < 0.45:
		push_error("3D smoke test: elbow balance pose is missing")
		quit(1)
		return
	found_skater.set("push_side", 1.0)
	found_skater.set("push_cycle", 0.5)
	found_skater.set("longitudinal_speed", 8.0)
	found_skater.call("_update_hero_bones", 0.15, true, 0.18, 0.0, true)
	var left_thigh_x := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftupleg"])).get_euler().x
	var right_thigh_x := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightupleg"])).get_euler().x
	if right_thigh_x > left_thigh_x - 0.25:
		push_error("3D smoke test: active pushing leg does not extend behind the stance foot")
		quit(1)
		return
	var visual_root := found_skater.get_node_or_null("Skater model") as Node3D
	if visual_root == null or not visual_root.visible or absf(visual_root.position.y - 0.205) > 0.01:
		push_error("3D smoke test: skater feet are not aligned to the skateboard deck")
		quit(1)
		return

	var ground := found_level.get_node_or_null("Ground slab") as StaticBody3D
	var ground_mesh := ground.get_child(0) as MeshInstance3D if ground != null and ground.get_child_count() > 0 else null
	if ground_mesh == null or not ground_mesh.mesh is BoxMesh or (ground_mesh.mesh as BoxMesh).size.x < 150.0:
		push_error("3D smoke test: skate area is still a narrow corridor")
		quit(1)
		return
	if found_level.get_node_or_null("Left boundary") != null or found_level.get_node_or_null("Right boundary") != null:
		push_error("3D smoke test: lateral corridor walls are still present")
		quit(1)
		return
	if found_level.get_node_or_null("West launch bank") == null or found_level.get_node_or_null("East quarter transition") == null:
		push_error("3D smoke test: open side skate zones are missing")
		quit(1)
		return
	var cross_rail: Dictionary = found_level.call("get_rail_near", Vector3(-24.0, 0.7, -26.0), 1.25)
	if cross_rail.is_empty() or str(cross_rail.get("orientation", "")) != "x":
		push_error("3D smoke test: crosswise rail is not available for grinding")
		quit(1)
		return
	var wind_nodes: Array = found_level.get("wind_nodes")
	if wind_nodes.size() < 6:
		push_error("3D smoke test: level foliage is not registered for wind animation")
		quit(1)
		return
	var water := found_level.find_child("Animated ocean surface", true, false) as MeshInstance3D
	if water == null or not water.material_override is ShaderMaterial:
		push_error("3D smoke test: animated water material missing")
		quit(1)
		return

	# Exercise each newly added trick profile and verify its timing window.
	var combo_names: Array = found_skater.get("combo_names")
	var trick_specs := [
		{"name": "HEELFLIP", "points": 460, "flip": -1.0, "shove": 0.0, "spin": 0.0, "max": 0.50},
		{"name": "VARIAL FLIP", "points": 620, "flip": 1.0, "shove": 1.0, "spin": 0.0, "max": 0.55},
		{"name": "HARDFLIP", "points": 680, "flip": -1.0, "shove": 1.0, "spin": 0.0, "max": 0.55},
		{"name": "360 FLIP", "points": 820, "flip": 1.0, "shove": 2.0, "spin": 0.0, "max": 0.60},
		{"name": "FS 180", "points": 500, "flip": 0.0, "shove": 0.0, "spin": -1.0, "max": 0.58}
	]
	for spec in trick_specs:
		combo_names.clear()
		found_skater.set("trick_active", false)
		found_skater.call("_start_trick", spec.name, spec.points, spec.flip, spec.shove, spec.spin)
		if float(found_skater.get("trick_duration")) > float(spec.max):
			push_error("3D smoke test: trick timing too slow for " + str(spec.name))
			quit(1)
			return

	combo_names.clear()
	found_skater.set("trick_active", false)
	main.call("_toggle_pause")
	if not paused:
		push_error("3D smoke test: pause did not pause the scene tree")
		quit(1)
		return
	main.call("_resume_game")
	if paused:
		push_error("3D smoke test: resume did not unpause the scene tree")
		quit(1)
		return

	found_skater.call("_start_trick", "KICKFLIP", 420, 1.0, 0.0, 0.0)
	if float(found_skater.get("trick_duration")) > 0.55:
		push_error("3D smoke test: kickflip timing is too slow")
		quit(1)
		return
	found_skater.set("trick_active", false)
	found_skater.call("_start_trick", "POP SHOVE-IT", 360, 0.0, 1.0, 0.0)
	if float(found_skater.get("trick_duration")) > 0.50:
		push_error("3D smoke test: shove-it timing is too slow")
		quit(1)
		return
	found_skater.set("trick_active", false)

	found_skater.call("_trigger_bail", "SMOKE TEST FALL", Vector3(0.0, 0.0, -8.0))
	var simulator: PhysicalBoneSimulator3D
	var physical_nodes: Array[Node] = []
	var mapped_count := 0
	# Wait for real bone IDs, not just the existence of PhysicalBone3D nodes.
	for wait_frame in range(20):
		await process_frame
		simulator = found_skater.get("ragdoll_simulator") as PhysicalBoneSimulator3D
		if simulator != null and simulator.is_inside_tree():
			physical_nodes = simulator.find_children("*", "PhysicalBone3D", true, false)
			mapped_count = 0
			for physical_node in physical_nodes:
				if (physical_node as PhysicalBone3D).get_bone_id() >= 0:
					mapped_count += 1
			if mapped_count >= 10:
				break
	if simulator == null or not simulator.is_inside_tree():
		push_error("3D smoke test: PhysicalBoneSimulator3D was not created")
		quit(1)
		return
	if physical_nodes.size() < 10 or mapped_count < 10:
		push_error("3D smoke test: ragdoll bones not mapped: nodes=" + str(physical_nodes.size()) + " mapped=" + str(mapped_count))
		quit(1)
		return
	# IDs can appear shortly before the ragdoll coroutine enables simulation.
	for active_wait in range(8):
		if simulator.active:
			break
		await process_frame
	if not simulator.active:
		push_error("3D smoke test: PhysicalBoneSimulator3D never activated after bone mapping")
		quit(1)
		return
	var active_physical_bones: Array = found_skater.get("ragdoll_physical_bones")
	if active_physical_bones.size() < 10:
		push_error("3D smoke test: active ragdoll bone list is incomplete")
		quit(1)
		return
	var ragdoll_root := found_skater.get("ragdoll_instance") as Node3D
	if ragdoll_root == null or visual_root.get_parent() != ragdoll_root:
		push_error("3D smoke test: original skinned mesh is not attached to ragdoll")
		quit(1)
		return

	found_skater.call("_respawn")
	await physics_frame
	if visual_root.get_parent() != found_skater:
		push_error("3D smoke test: skater mesh did not return to board")
		quit(1)
		return
	if bool(found_skater.get("bailed_state")):
		push_error("3D smoke test: skater stayed in ragdoll state after respawn")
		quit(1)
		return

	print("3D smoke test passed: imported skater, board, camera and full skinned ragdoll/respawn")
	quit(0)
