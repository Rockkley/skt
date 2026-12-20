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

func _count_menu_cards(root_node: Node) -> int:
	var count := 0
	for child in root_node.get_children():
		if child is PanelContainer and child.name.begins_with("MenuLevelCard_"):
			count += 1
		count += _count_menu_cards(child)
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
	# The title screen must render a real level preview and supplied skater art.
	if main.get_node_or_null("MenuPreviewLevel") == null or main.get_node_or_null("MenuPreviewCamera") == null:
		push_error("3D smoke test: live menu level preview/camera is missing")
		quit(1)
		return
	var menu_title_found := false
	var menu_hero_found := false
	var menu_cards_found := 0
	for menu_node in main.find_children("*", "", true, false):
		if menu_node is Label and "NEON" in (menu_node as Label).text:
			menu_title_found = true
		if menu_node is TextureRect and (menu_node as TextureRect).texture != null:
			menu_hero_found = true
	menu_cards_found = _count_menu_cards(main)
	print("MENU_SMOKE title=", menu_title_found, " hero=", menu_hero_found, " cards=", menu_cards_found)
	if not menu_title_found or not menu_hero_found or menu_cards_found != 4:
		push_error("3D smoke test: menu branding, skater art or four level cards are missing")
		quit(1)
		return
	main.call("_start_level", 0)
	await process_frame
	await physics_frame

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
	if found_skater.get_node_or_null("BoardTrail3D") == null:
		push_error("3D smoke test: skateboard trail controller scene missing")
		quit(1)
		return
	if found_camera == null:
		push_error("3D smoke test: Camera3D missing")
		quit(1)
		return
	var movement_tuning: Dictionary = found_skater.call("get_movement_tuning")
	var max_speed := float(movement_tuning["max_speed"])
	var ollie_impulse := float(movement_tuning["ollie_impulse"])
	var gravity := float(movement_tuning["gravity"])
	if max_speed > 12.0 or max_speed < 9.0:
		push_error("3D smoke test: skate top speed is outside the intended 9-12 m/s range: " + str(max_speed))
		quit(1)
		return
	var ollie_height := float(movement_tuning["ollie_height"])
	var max_ollie_height := float(movement_tuning["max_ollie_height"])
	if ollie_impulse > 6.65 or ollie_impulse < 6.35 or ollie_height < 0.94 or max_ollie_height > 1.02:
		push_error("3D smoke test: enhanced ollie height is outside the intended trickable 0.94-1.02 m range")
		quit(1)
		return

	var joystick := main.find_child("TrickJoystick", true, false) as Control
	if joystick == null:
		push_error("3D smoke test: context-aware trick joystick missing")
		quit(1)
		return
	# Both virtual controls must be larger than the previous 222 px pad and
	# stay anchored to their respective lower corners.
	var movement_joystick := main.find_child("MovementJoystick", true, false) as Control
	if movement_joystick == null:
		push_error("3D smoke test: left movement joystick missing")
		quit(1)
		return
	if joystick.size.x < 270.0 or joystick.size.y < 270.0 or movement_joystick.size.x < 270.0 or movement_joystick.size.y < 270.0:
		push_error("3D smoke test: dual virtual joysticks are not larger than the previous control")
		quit(1)
		return
	if movement_joystick.anchor_left != 0.0 or movement_joystick.anchor_right != 0.0 or joystick.anchor_left != 1.0 or joystick.anchor_right != 1.0:
		push_error("3D smoke test: movement/trick controls are not anchored to left/right sides")
		quit(1)
		return
	if found_skater.is_on_floor() == false:
		push_error("3D smoke test: fresh level spawn did not settle on the ground")
		quit(1)
		return
	# Validate the ground-only manual immediately after spawn, before the
	# later rig/camera probes intentionally pause and advance physics frames.
	found_skater.call("set_trick_stick_input", Vector2(-0.82, 0.0))
	if not bool(found_skater.get("manual_stick_active")):
		push_error("3D smoke test: right stick did not hold manual stance at grounded spawn")
		quit(1)
		return
	found_skater.call("set_trick_stick_input", Vector2.ZERO)
	if bool(found_skater.get("manual_stick_active")):
		push_error("3D smoke test: right stick manual did not release")
		quit(1)
		return
	var initial_animation_player := found_skater.get("authored_animation_player") as AnimationPlayer
	if initial_animation_player == null or initial_animation_player.current_animation != "skate-stand":
		push_error("3D smoke test: new run did not begin in the planted skate stance")
		quit(1)
		return
	# Test the left pad as a true analog movement control.
	var movement_center := movement_joystick.size * 0.5
	var movement_radius := float(movement_joystick.call("_stick_radius"))
	for movement_test in [
		{"offset": Vector2(0.0, -movement_radius), "expected": Vector2(0.0, 1.0)},
		{"offset": Vector2(0.0, movement_radius), "expected": Vector2(0.0, -1.0)},
		{"offset": Vector2(-movement_radius, 0.0), "expected": Vector2.LEFT},
		{"offset": Vector2(movement_radius, 0.0), "expected": Vector2.RIGHT}
	]:
		movement_joystick.call("_release_stick")
		movement_joystick.call("_update_from_pointer", movement_center + movement_test.offset)
		var movement_axis: Vector2 = movement_joystick.get("axis_value")
		if movement_axis.dot(movement_test.expected) < 0.84:
			push_error("3D smoke test: left movement joystick misread a direction: " + str(movement_axis))
			quit(1)
			return
	movement_joystick.call("_release_stick")
	# The right stick remains the context-aware trick/action controller.
	var stick_center := joystick.size * 0.5
	var stick_radius := float(joystick.call("_stick_radius"))
	var stick_layout: Dictionary = joystick.call("_get_layout_metrics")
	var bottom_label_y := float(stick_layout["bottom_label_y"])
	var preview_y := float(stick_layout["preview_y"])
	var preview_x := float(stick_layout["preview_x"])
	var preview_width := float(stick_layout["preview_width"])
	if preview_y - bottom_label_y < 14.0:
		push_error("3D smoke test: joystick preview overlaps its bottom direction label")
		quit(1)
		return
	if preview_y > joystick.size.y - 5.0 or preview_x < 0.0 or preview_x + preview_width > joystick.size.x:
		push_error("3D smoke test: joystick preview is clipped by its control bounds")
		quit(1)
		return
	if float(stick_layout["top_label_y"]) < 0.0 or bottom_label_y >= preview_y:
		push_error("3D smoke test: joystick direction labels are outside their reserved layout")
		quit(1)
		return
	var stick_tests := [
		{"offset": Vector2(-stick_radius, 0.0), "expected": Vector2.LEFT},
		{"offset": Vector2(stick_radius, 0.0), "expected": Vector2.RIGHT},
		{"offset": Vector2(0.0, -stick_radius), "expected": Vector2(0.0, 1.0)},
		{"offset": Vector2(0.0, stick_radius), "expected": Vector2(0.0, -1.0)},
		{"offset": Vector2(-stick_radius * 0.72, -stick_radius * 0.72), "expected": Vector2(-1.0, 1.0).normalized()},
		{"offset": Vector2(stick_radius * 0.72, stick_radius * 0.72), "expected": Vector2(1.0, -1.0).normalized()}
	]
	for stick_test in stick_tests:
		joystick.call("_release_stick")
		joystick.call("_update_from_pointer", stick_center + stick_test.offset)
		var actual_axis: Vector2 = joystick.get("axis_value")
		if actual_axis.dot(stick_test.expected) < 0.84:
			push_error("3D smoke test: local joystick pointer was misread. Expected " + str(stick_test.expected) + " got " + str(actual_axis))
			quit(1)
			return
	joystick.call("_release_stick")
	for obsolete_action in ["push", "brake", "manual", "grind", "steer_left", "steer_right", "ollie", "flip", "shove", "heel", "varial", "tre_flip", "spin"]:
		if main.find_child("TouchAction_" + obsolete_action, true, false) != null:
			push_error("3D smoke test: obsolete gameplay button remains: " + obsolete_action)
			quit(1)
			return
	if found_camera.global_position.distance_to(found_skater.global_position) > 4.2:
		push_error("3D smoke test: third-person camera is still too far from the skater")
		quit(1)
		return
	if not found_camera.current:
		push_error("3D smoke test: spawned camera is not the active viewport camera")
		quit(1)
		return
	var camera_focus: Vector3 = found_skater.global_position + Vector3.UP * 1.02
	var camera_to_focus: Vector3 = (camera_focus - found_camera.global_position).normalized()
	var camera_forward: Vector3 = -found_camera.global_transform.basis.z.normalized()
	if camera_forward.dot(camera_to_focus) < 0.96:
		push_error("3D smoke test: spawned camera is not aimed at the skater")
		quit(1)
		return
	# Simulate a slow Android frame after level load with a large follow error.
	# The camera must recover instead of exploding due to an unstable Euler step.
	found_camera.global_position += Vector3(12.0, 8.0, -10.0)
	main.set("camera_follow_velocity", Vector3(70.0, -50.0, 60.0))
	main.call("_process", 0.25)
	var recovered_distance := found_camera.global_position.distance_to(found_skater.global_position)
	camera_focus = found_skater.global_position + Vector3.UP * 1.02
	camera_to_focus = (camera_focus - found_camera.global_position).normalized()
	camera_forward = -found_camera.global_transform.basis.z.normalized()
	if recovered_distance > 5.0 or camera_forward.dot(camera_to_focus) < 0.96:
		push_error("3D smoke test: camera became unstable after a long frame; distance=" + str(recovered_distance))
		quit(1)
		return
	if found_level == null or found_level.get_child_count() < 10:
		push_error("3D smoke test: generated skate spot is incomplete")
		quit(1)
		return
	var ramp := found_level.get_node_or_null("Promenade spine kicker") as StaticBody3D
	if ramp == null or not bool(ramp.get_meta("ramp_entry_from_positive_z", false)):
		push_error("3D smoke test: ramp does not expose the intended +Z approach")
		quit(1)
		return
	var ramp_collision := ramp.get_node_or_null("Inclined wedge collision") as CollisionShape3D
	var ramp_visual := ramp.get_node_or_null("Ramp riding surface") as MeshInstance3D
	if ramp_collision == null or not ramp_collision.shape is ConvexPolygonShape3D or ramp_visual == null or ramp_visual.mesh == null:
		push_error("3D smoke test: ramp collision and visible riding surface do not match")
		quit(1)
		return
	if float(ramp.get_meta("ramp_height", 0.0)) < 1.0:
		push_error("3D smoke test: launch ramp remains too shallow")
		quit(1)
		return
	var stairs := found_level.get_node_or_null("Boardwalk access stairs") as Node3D
	if stairs == null or int(stairs.get_meta("step_count", 0)) < 8 or stairs.get_child_count() < 9:
		push_error("3D smoke test: collidable stair set is missing")
		quit(1)
		return
	var backdrop_count := int(found_level.get("panorama_building_count"))
	var skyline_count := int(found_level.get("panorama_skyline_count"))
	if backdrop_count < 16 or skyline_count < 15:
		push_error("3D smoke test: venue panorama is incomplete; buildings=" + str(backdrop_count) + " skyline=" + str(skyline_count))
		quit(1)
		return
	var board_trail := found_skater.get_node_or_null("BoardTrail3D") as GPUParticles3D
	if board_trail == null:
		push_error("3D smoke test: BoardTrail3D node is missing")
		quit(1)
		return
	print("TRAIL_DIAGNOSTIC visible=", board_trail.visible, " visible_in_tree=", board_trail.is_visible_in_tree(), " emitting=", board_trail.emitting, " script=", board_trail.get_script(), " parent_visible=", board_trail.get_parent().is_visible_in_tree())
	if board_trail.visible or board_trail.emitting:
		push_error("3D smoke test: unwanted trailing ribbon is still active")

		quit(1)
		return
	for button_name in ["PauseButton", "MenuButton"]:
		var touch_button := main.find_child(button_name, true, false) as Button
		if touch_button == null or touch_button.mouse_filter != Control.MOUSE_FILTER_STOP or touch_button.process_mode != Node.PROCESS_MODE_ALWAYS:
			push_error("3D smoke test: top-right touch button is missing or blocked: " + button_name)
			quit(1)
			return
		if touch_button.offset_right - touch_button.offset_left < 130.0 or touch_button.offset_bottom - touch_button.offset_top < 68.0:
			push_error("3D smoke test: top-right touch button is too small: " + button_name)
			quit(1)
			return

	if found_level.get_node_or_null("Promenade spine kicker") == null or int(found_level.get("spectator_count")) < 2:
		push_error("3D smoke test: updated venue obstacle line or animated spectators are missing")
		quit(1)
		return
	var finish_arch := found_level.get_node_or_null("Finish arch top") as MeshInstance3D
	var level_finish_z := float(found_level.get("finish_z"))
	var skater_finish_z := float(found_skater.get("finish_z"))
	if finish_arch == null or not is_equal_approx(finish_arch.position.z, level_finish_z) or not is_equal_approx(skater_finish_z, level_finish_z):
		push_error("3D smoke test: visible finish arch and skater finish trigger are not aligned")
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
	var board_pivot := found_skater.get_node_or_null("Skateboard") as Node3D
	var imported_board := found_skater.get_node_or_null("Skateboard/Imported textured skateboard") as Node3D
	if board_pivot == null or imported_board == null:
		push_error("3D smoke test: board pivot model missing")
		quit(1)
		return
	var board_bounds: AABB = found_skater.call("_get_visual_bounds", board_pivot)
	if board_bounds.get_center().length() > 0.035:
		push_error("3D smoke test: skateboard geometry is not centred on its rotating parent pivot: " + str(board_bounds.get_center()))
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
	if not bool(found_skater.get("authored_animation_ready")):
		push_error("3D smoke test: authored Kenney skate animation bridge is not ready")
		quit(1)
		return
	var authored_player := found_skater.get("authored_animation_player") as AnimationPlayer
	var source_skeleton := found_skater.get("authored_animation_skeleton") as Skeleton3D
	if authored_player == null or source_skeleton == null or source_skeleton.get_bone_count() != 7:
		push_error("3D smoke test: hidden Kenney 7-bone source rig or AnimationPlayer is missing")
		quit(1)
		return
	for clip_name in ["drive", "skate", "skate-air", "skate-grab", "skate-stand", "jump", "fall"]:
		if not authored_player.has_animation(clip_name):
			push_error("3D smoke test: required authored skate clip is missing: " + clip_name)
			quit(1)
			return
	# The actual clip selector must use the push cycle while accelerating and the
	# planted stance while coasting, even when residual board speed is non-zero.
	if str(found_skater.call("_get_authored_skate_clip", true, true, false)) != "skate":
		push_error("3D smoke test: acceleration is not mapped to the one-foot push animation")
		quit(1)
		return
	if str(found_skater.call("_get_authored_skate_clip", true, false, false)) != "skate-stand":
		push_error("3D smoke test: coasting is not mapped to the planted skate stance")
		quit(1)
		return
	if str(found_skater.call("_get_authored_skate_clip", false, false, false)) != "jump":
		push_error("3D smoke test: real airtime is not mapped to the jump transition")
		quit(1)
		return
	# Play the one-foot push cycle and verify that its skeleton motion reaches
	# the higher-detail hero mesh through the rest-compensated rig bridge.
	for target_bone_name in ["hips", "spine1", "spine2", "leftupleg", "rightupleg", "leftarm", "rightarm"]:
		hero_skeleton.reset_bone_pose(int(bone_map[target_bone_name]))
	# Freeze the gameplay state machine during this isolated animation test so
	# its airborne/grounded selection cannot override the test clip mid-frame.
	found_skater.set("bailed_state", true)
	found_skater.set("bail_clock", 10.0)
	found_skater.call("_play_authored_skate_animation", "skate", 0.0, 0.88)
	await process_frame
	await process_frame
	found_skater.call("_apply_authored_skate_animation_pose")
	var driven_bones := 0
	for target_bone_name in ["hips", "spine1", "spine2", "leftupleg", "rightupleg", "leftarm", "rightarm"]:
		var target_index := int(bone_map[target_bone_name])
		if hero_skeleton.get_bone_pose_rotation(target_index).get_angle() > 0.015:
			driven_bones += 1
	if driven_bones < 2:
		push_error("3D smoke test: authored push clip did not retarget enough hero bones; animated targets=" + str(driven_bones))
		quit(1)
		return
	found_skater.call("_play_authored_skate_animation", "skate-stand", 0.0, 1.0)
	await process_frame
	await process_frame
	if authored_player.current_animation != "skate-stand":
		push_error("3D smoke test: coasting did not switch from the push clip to planted skate stance; current=" + authored_player.current_animation)
		quit(1)
		return
	found_skater.set("bailed_state", false)
	found_skater.set("velocity", Vector3.ZERO)
	found_skater.set("global_position", Vector3(0.0, 0.0, 7.0))
	found_skater.call("apply_floor_snap")
	await physics_frame
	if not found_skater.is_on_floor():
		push_error("3D smoke test: could not re-establish ground contact for the authored push pose")
		quit(1)
		return
	# Freeze the physics state machine while checking the production retarget
	# path; otherwise its no-input frame can clear pushing_requested mid-test.
	found_skater.set("bailed_state", true)
	found_skater.set("recovery_active", false)
	found_skater.set("pushing_requested", true)
	found_skater.set("push_side", 1.0)
	found_skater.set("push_cycle", 0.50)
	found_skater.call("_play_authored_skate_animation", "skate", 0.0, 0.88)
	await process_frame
	await process_frame
	found_skater.call("_apply_authored_skate_animation_pose")
	var authored_left_thigh := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftupleg"])).get_euler()
	var authored_right_thigh := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightupleg"])).get_euler()
	if authored_right_thigh.x > authored_left_thigh.x - 0.25 or absf(authored_right_thigh.y - authored_left_thigh.y) < 0.12:
		push_error("3D smoke test: retargeted push clip still reads as a two-leg walk instead of a one-foot drive; floor=" + str(found_skater.is_on_floor()) + " left=" + str(authored_left_thigh) + " right=" + str(authored_right_thigh))
		quit(1)
		return
	found_skater.set("push_cycle", 0.76)
	found_skater.call("_apply_authored_skate_animation_pose")
	var authored_recovery_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightleg"])).get_euler().x
	var authored_support_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftleg"])).get_euler().x
	if authored_recovery_knee < authored_support_knee + 0.40:
		push_error("3D smoke test: retargeted push foot does not fold and recover onto the deck")
		quit(1)
		return
	found_skater.set("pushing_requested", false)
	found_skater.set("bailed_state", false)
	found_skater.set("bail_clock", 0.0)
	found_skater.call("_play_authored_skate_animation", "skate-stand", 0.0, 1.0)
	await process_frame
	await process_frame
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
	found_skater.set("push_cycle", 0.50)
	found_skater.set("longitudinal_speed", 8.0)
	found_skater.call("_update_hero_bones", 0.15, true, 0.18, 0.0, true)
	var left_thigh_pose := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftupleg"])).get_euler()
	var right_thigh_pose := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightupleg"])).get_euler()
	if right_thigh_pose.x > left_thigh_pose.x - 0.25:
		push_error("3D smoke test: active pushing leg does not drive backwards against the ground")
		quit(1)
		return
	if absf(right_thigh_pose.y - left_thigh_pose.y) < 0.12:
		push_error("3D smoke test: push leg does not step out of the skateboard stance")
		quit(1)
		return
	found_skater.set("push_cycle", 0.76)
	found_skater.call("_update_hero_bones", 0.15, true, 0.18, 0.0, true)
	var right_recovery_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightleg"])).get_euler().x
	var left_stance_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftleg"])).get_euler().x
	if right_recovery_knee < left_stance_knee + 0.40:
		push_error("3D smoke test: pushing foot does not fold and recover back onto the deck")
		quit(1)
		return

	# The rolling pose stays in a turned skate stance. Ground contact is driven
	# by an explicit push action, not by alternating the legs like a walk cycle.
	var ride_visual := found_skater.get_node_or_null("Skater model") as Node3D
	found_skater.call("_update_pose", 0.16, true)
	var ride_yaw := ride_visual.rotation.y if ride_visual != null else 0.0
	if absf(ride_yaw) < 0.30 or absf(ride_yaw) > 0.70:
		push_error("3D smoke test: rolling pose is not a sideways skate stance: " + str(ride_yaw))
		quit(1)
		return

	# Compare one airborne pose with and without a kickflip. Both the lead and
	# rear knees must visibly react during the flick/catch window.
	found_skater.set("air_time", 0.20)
	found_skater.set("air_duration_estimate", 0.68)
	found_skater.set("trick_active", false)
	found_skater.call("_update_hero_bones", 0.15, false, 0.18, 0.0, false)
	var baseline_left_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftleg"])).get_euler().x
	var baseline_right_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightleg"])).get_euler().x
	found_skater.set("trick_active", true)
	found_skater.set("trick_name", "KICKFLIP")
	found_skater.set("trick_flip", 1.0)
	found_skater.set("trick_shove", 0.0)
	found_skater.set("trick_clock", float(found_skater.get("trick_duration")) * 0.5)
	found_skater.call("_update_hero_bones", 0.15, false, 0.18, 0.0, false)
	var trick_left_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftleg"])).get_euler().x
	var trick_right_knee := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightleg"])).get_euler().x
	if trick_left_knee < baseline_left_knee + 0.18 or trick_right_knee < baseline_right_knee + 0.10:
		push_error("3D smoke test: kickflip lead/rear leg articulation is too subtle")
		quit(1)
		return

	# Both flip tricks use the same front-left shoe in regular stance, but the
	# ankle and toe-base articulation must distinguish toe flick from heel flick.
	found_skater.set("trick_duration", 1.0)
	found_skater.set("trick_clock", 0.36)
	found_skater.set("trick_flip", 1.0)
	found_skater.set("trick_shove", 0.0)
	hero_skeleton.reset_bone_poses()
	found_skater.call("_apply_air_trick_pose")
	var kick_front_foot := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftfoot"])).get_euler().x
	var kick_front_toe := hero_skeleton.get_bone_pose_rotation(int(bone_map["lefttoebase"])).get_euler().x
	var kick_rear_foot := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightfoot"])).get_euler().x
	found_skater.set("trick_flip", -1.0)
	hero_skeleton.reset_bone_poses()
	found_skater.call("_apply_air_trick_pose")
	var heel_front_foot := hero_skeleton.get_bone_pose_rotation(int(bone_map["leftfoot"])).get_euler().x
	var heel_front_toe := hero_skeleton.get_bone_pose_rotation(int(bone_map["lefttoebase"])).get_euler().x
	var heel_rear_foot := hero_skeleton.get_bone_pose_rotation(int(bone_map["rightfoot"])).get_euler().x
	if kick_front_foot <= heel_front_foot + 0.25 or kick_front_toe <= heel_front_toe + 0.20 or absf(kick_rear_foot - heel_rear_foot) > 0.08:
		push_error("3D smoke test: kickflip and heelflip do not use distinct toe/heel flicks on the same front foot")
		quit(1)
		return
	found_skater.set("trick_active", false)
	found_skater.set("trick_flip", 0.0)
	hero_skeleton.reset_bone_poses()
	# The same stick sector has different effects depending on grounded/air state.
	var grind_styles := {
		Vector2(1.0, 0.0): "50-50 GRIND",
		Vector2(1.0, 1.0): "CROOKED GRIND",
		Vector2(1.0, -1.0): "NOSEGRIND",
		Vector2(-1.0, -1.0): "BLUNTSLIDE"
	}
	for direction in grind_styles.keys():
		var style := str(found_skater.call("get_grind_preview", direction))
		if style != str(grind_styles[direction]):
			push_error("3D smoke test: mobile grind flick did not select expected style: " + style)
			quit(1)
			return
	var trick_expectations := [
		[Vector2(-1.0, 0.0), "KICKFLIP", 1.0, 0.0],
		[Vector2(1.0, 0.0), "HEELFLIP", -1.0, 0.0],
		[Vector2(0.0, -1.0), "POP SHOVE-IT", 0.0, 0.5],
		[Vector2(-1.0, 1.0), "VARIAL KICKFLIP", 1.0, 0.5],
		[Vector2(-1.0, -1.0), "360 FLIP", 1.0, 1.0],
		[Vector2(1.0, 1.0), "VARIAL HEELFLIP", -1.0, 0.5],
		[Vector2(1.0, -1.0), "INWARD 360 FLIP", -1.0, 1.0]
	]
	for expectation in trick_expectations:
		var resolved: Dictionary = found_skater.call("_resolve_air_trick", expectation[0])
		if resolved.is_empty() or str(resolved.name) != str(expectation[1]) or not is_equal_approx(float(resolved.flip), float(expectation[2])) or not is_equal_approx(float(resolved.shove), float(expectation[3])):
			push_error("3D smoke test: incorrect air trick mapping for " + str(expectation[0]) + ": " + str(resolved))
			quit(1)
			return

	found_skater.call("set_movement_input", Vector2(-0.82, 0.0))
	var stored_stick: Vector2 = found_skater.get("movement_input")
	if not is_equal_approx(stored_stick.x, -0.82):
		push_error("3D smoke test: left movement stick input was not stored")
		quit(1)
		return
	# No acceleration while the rear shoe swings toward the pavement.
	found_skater.set("longitudinal_speed", 0.0)
	found_skater.set("acceleration_state", 0.0)
	found_skater.set("pushing_requested", true)
	found_skater.set("push_cycle", 0.08)
	found_skater.call("_update_longitudinal_speed", 1.0 / 60.0, 1.0, 0.0, true)
	if absf(float(found_skater.get("longitudinal_speed"))) > 0.001:
		push_error("3D smoke test: board accelerates before the rear shoe is planted")
		quit(1)
		return
	# Acceleration ramps up only while the rear shoe is planted and driving back.
	found_skater.set("longitudinal_speed", 0.0)
	found_skater.set("acceleration_state", 0.0)
	found_skater.set("push_cycle", 0.30)
	found_skater.call("_update_longitudinal_speed", 1.0 / 60.0, 1.0, 0.0, true)
	var first_speed_step := float(found_skater.get("longitudinal_speed"))
	if first_speed_step <= 0.0 or first_speed_step > 0.10:
		push_error("3D smoke test: acceleration response is still abrupt on its first frame: " + str(first_speed_step))
		quit(1)
		return
	for acceleration_frame in range(30):
		found_skater.call("_update_longitudinal_speed", 1.0 / 60.0, 1.0, 0.0, true)
	var built_speed := float(found_skater.get("longitudinal_speed"))
	if built_speed < 1.2:
		push_error("3D smoke test: smooth acceleration did not build usable speed")
		quit(1)
		return
	var speed_before_release := built_speed
	found_skater.set("pushing_requested", false)
	found_skater.set("push_cycle", 0.0)
	found_skater.call("_update_longitudinal_speed", 1.0 / 60.0, 0.0, 0.0, true)
	var release_delta := absf(float(found_skater.get("longitudinal_speed")) - speed_before_release)
	if release_delta > 0.20:
		push_error("3D smoke test: releasing throttle causes a speed jerk: " + str(release_delta))
		quit(1)
		return
	# Ollie and nollie must be available with zero horizontal speed.
	found_skater.set("longitudinal_speed", 0.0)
	found_skater.set("velocity", Vector3.ZERO)
	found_skater.set("queued_jump_type", "OLLIE")
	found_skater.set("coyote_clock", 0.12)
	found_skater.call("_consume_ground_jump_request")
	if float(found_skater.velocity.y) < 6.38 or float(found_skater.velocity.y) > 6.58:
		push_error("3D smoke test: enhanced stationary ollie pop is outside the tuned range")
		quit(1)
		return
	found_skater.set("velocity", Vector3.ZERO)
	found_skater.set("queued_jump_type", "NOLLIE")
	found_skater.set("coyote_clock", 0.12)
	found_skater.call("_consume_ground_jump_request")
	if float(found_skater.velocity.y) < 6.12 or float(found_skater.velocity.y) > 6.32:
		push_error("3D smoke test: enhanced stationary nollie pop is outside the controlled range")
		quit(1)
		return
	found_skater.set("velocity", Vector3.ZERO)
	found_skater.set("longitudinal_speed", 8.0)
	found_skater.set("coyote_clock", 0.12)
	found_skater.call("handle_joystick_flick", Vector2(0.0, -1.0))
	if str(found_skater.get("queued_jump_type")) != "OLLIE":
		push_error("3D smoke test: downward ground flick did not queue ollie")
		quit(1)
		return
	found_skater.set("queued_jump_type", "")
	found_skater.call("handle_joystick_flick", Vector2(0.0, 1.0))
	if str(found_skater.get("queued_jump_type")) != "NOLLIE":
		push_error("3D smoke test: upward ground flick did not queue nollie")
		quit(1)
		return
	found_skater.set("queued_jump_type", "")
	found_skater.set("grinding", true)
	found_skater.call("handle_joystick_flick", Vector2(0.0, -1.0))
	if str(found_skater.get("queued_jump_type")) != "OLLIE":
		push_error("3D smoke test: ollie flick no longer exits a grind")
		quit(1)
		return
	found_skater.set("queued_jump_type", "")
	found_skater.set("grinding", false)
	found_skater.set("coyote_clock", 0.0)
	found_skater.set("velocity", Vector3(0.0, 4.5, -8.0))
	found_skater.call("move_and_slide")
	if found_skater.is_on_floor():
		push_error("3D smoke test: could not establish airborne state for trick-stick test")
		quit(1)
		return
	found_skater.set("air_time", 0.20)
	found_skater.call("handle_joystick_flick", Vector2(-1.0, -1.0))
	var queued_trick: Dictionary = found_skater.get("queued_air_trick")
	if str(queued_trick.get("name", "")) != "360 FLIP":
		push_error("3D smoke test: diagonal air flick did not queue 360 flip")
		quit(1)
		return
	found_skater.set("queued_air_trick", {})

	var visual_root := found_skater.get_node_or_null("Skater model") as Node3D
	if visual_root == null or not visual_root.visible or absf(visual_root.position.y - 0.205) > 0.01:
		push_error("3D smoke test: skater feet are not aligned to the skateboard deck")
		quit(1)
		return

	var launch_ramp := found_level.find_child("Entry launch bank", true, false) as StaticBody3D
	var launch_shape := launch_ramp.get_node_or_null("Inclined wedge collision") as CollisionShape3D if launch_ramp != null else null
	if launch_shape == null or not launch_shape.shape is ConvexPolygonShape3D or (launch_shape.shape as ConvexPolygonShape3D).points.size() != 6:
		push_error("3D smoke test: gameplay ramp is still a block instead of an inclined wedge")
		quit(1)
		return

	var ground := found_level.get_node_or_null("Ground slab") as StaticBody3D
	var ground_mesh := ground.get_child(0) as MeshInstance3D if ground != null and ground.get_child_count() > 0 else null
	if ground_mesh == null or not ground_mesh.mesh is BoxMesh or (ground_mesh.mesh as BoxMesh).size.x < 100.0:
		push_error("3D smoke test: playable level footprint is too narrow")
		quit(1)
		return
	if found_level.get_node_or_null("Left boundary") != null or found_level.get_node_or_null("Right boundary") != null:
		push_error("3D smoke test: lateral corridor walls are still present")
		quit(1)
		return
	if found_level.get_node_or_null("West launch bank") == null or found_level.get_node_or_null("East quarter transition") == null:
		push_error("3D smoke test: separated coastline skate spots are missing")
		quit(1)
		return
	var cross_rail: Dictionary = found_level.call("get_rail_near", Vector3(-27.0, 0.7, -51.0), 1.25)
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

	# Build all four level layouts and verify their registered skate spots remain
	# separated instead of overlapping one another.
	var level_script := load("res://scripts/level_3d.gd") as Script
	if level_script == null:
		push_error("3D smoke test: level layout script failed to load")
		quit(1)
		return
	for level_index in range(4):
		var layout_probe := level_script.new() as Node3D
		root.add_child(layout_probe)
		layout_probe.call("configure", level_index)
		var zones: Array = layout_probe.get("spot_zones")
		var diagnostics: Dictionary = layout_probe.call("get_level_diagnostics")
		if zones.size() < 5 or int(diagnostics.get("sections", 0)) < 5:
			push_error("3D smoke test: level " + str(level_index) + " does not contain five complete playable sections")
			quit(1)
			return
		if int(diagnostics.get("rails", 0)) < 4 or int(diagnostics.get("mesh_details", 0)) < 60 or int(diagnostics.get("functional_ramps", 0)) < 7 or int(diagnostics.get("signature_assets", 0)) < 4 or not bool(diagnostics.get("has_finish_gate", false)):
			push_error("3D smoke test: level " + str(level_index) + " lacks obstacles, environmental detail or a finish gate: " + str(diagnostics))
			quit(1)
			return
		if int(diagnostics.get("kenney_visuals", 0)) < 12:
			push_error("3D smoke test: level " + str(level_index) + " is still using too many primitive-only obstacles; imported Kenney models=" + str(diagnostics.get("kenney_visuals", 0)))
			quit(1)
			return
		if int(diagnostics.get("themed_details", 0)) < 5:
			push_error("3D smoke test: level " + str(level_index) + " lacks venue-specific visual setpieces: " + str(diagnostics))
			quit(1)
			return
		if level_index == 0 and int(diagnostics.get("animated_setpieces", 0)) < 4:
			push_error("3D smoke test: coast buoys are not registered for ambient motion: " + str(diagnostics))
			quit(1)
			return
		if level_index == 3 and int(diagnostics.get("animated_setpieces", 0)) < 2:
			push_error("3D smoke test: hillside turbines are not registered for rotation: " + str(diagnostics))
			quit(1)
			return
		var course_line_names: Array = diagnostics.get("course_line_names", [])
		if int(diagnostics.get("course_lines", 0)) < 3 or course_line_names.size() < 3:
			push_error("3D smoke test: level " + str(level_index) + " does not expose three intentionally designed skate lines: " + str(diagnostics))
			quit(1)
			return
		var unique_line_names: Dictionary = {}
		for line_name in course_line_names:
			unique_line_names[str(line_name)] = true
		if unique_line_names.size() != course_line_names.size():
			push_error("3D smoke test: level " + str(level_index) + " contains duplicate skate-line identities")
			quit(1)
			return
			quit(1)
			return
		for zone_index in range(zones.size()):
			var zone_a: Dictionary = zones[zone_index]
			var bounds_a: Rect2 = zone_a["bounds"]
			for other_index in range(zone_index + 1, zones.size()):
				var zone_b: Dictionary = zones[other_index]
				var bounds_b: Rect2 = zone_b["bounds"]
				if bounds_a.grow(1.5).intersects(bounds_b.grow(1.5)):
					push_error("3D smoke test: overlapping skate zones in level " + str(level_index) + ": " + str(zone_a["name"]) + " / " + str(zone_b["name"]))
					quit(1)
					return
		layout_probe.queue_free()

	# All seven gestures should complete within one fast, readable board flick.
	var combo_names: Array = found_skater.get("combo_names")
	var trick_specs := [
		{"name": "KICKFLIP", "points": 420, "flip": 1.0, "shove": 0.0, "spin": 0.0, "max": 0.36},
		{"name": "HEELFLIP", "points": 460, "flip": -1.0, "shove": 0.0, "spin": 0.0, "max": 0.36},
		{"name": "POP SHOVE-IT", "points": 360, "flip": 0.0, "shove": 0.5, "spin": 0.0, "max": 0.33},
		{"name": "VARIAL KICKFLIP", "points": 620, "flip": 1.0, "shove": 0.5, "spin": 0.0, "max": 0.40},
		{"name": "360 FLIP", "points": 820, "flip": 1.0, "shove": 1.0, "spin": 0.0, "max": 0.44},
		{"name": "VARIAL HEELFLIP", "points": 650, "flip": -1.0, "shove": 0.5, "spin": 0.0, "max": 0.40},
		{"name": "INWARD 360 FLIP", "points": 880, "flip": -1.0, "shove": 1.0, "spin": 0.0, "max": 0.44}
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
	await process_frame
	if visual_root.get_parent() != found_skater:
		push_error("3D smoke test: wipeout detached the skinned hero from the player root")
		quit(1)
		return
	if found_skater.get("ragdoll_simulator") != null or found_skater.get("ragdoll_instance") != null:
		push_error("3D smoke test: gameplay wipeout unexpectedly created a loose ragdoll")
		quit(1)
		return
	var visible_skater := found_skater.get("skater_visual") as Node3D
	if not bool(found_skater.get("bailed_state")) or visible_skater == null or not visible_skater.visible:
		push_error("3D smoke test: stable wipeout did not preserve the visible intact skater")
		quit(1)
		return
	if authored_player.current_animation != "fall":
		push_error("3D smoke test: authored fall animation did not remain on the skinned character")
		quit(1)
		return
	found_skater.call("_respawn")
	await physics_frame
	if visual_root.get_parent() != found_skater:
		push_error("3D smoke test: skater mesh did not remain attached after respawn")
		quit(1)
		return
	if bool(found_skater.get("bailed_state")):
		push_error("3D smoke test: skater stayed in wipeout state after respawn")
		quit(1)
		return
	if not bool(found_skater.get("recovery_animation_ready")) or not bool(found_skater.get("recovery_active")):
		push_error("3D smoke test: authored ground-get-up recovery did not start after wipeout respawn")
		quit(1)
		return
	var recovery_player := found_skater.get("recovery_animation_player") as AnimationPlayer
	if recovery_player == null or recovery_player.current_animation != "Move_get_up_from_the_ground":
		push_error("3D smoke test: ground-get-up AnimationPlayer is not playing the expected clip")
		quit(1)
		return
	var hip_recovery_index := int(bone_map["hips"])
	var recovery_rest_pose := hero_skeleton.get_bone_pose_rotation(hip_recovery_index)
	for recovery_frame in range(14):
		await physics_frame
	found_skater.call("_apply_ground_getup_animation_pose")
	var recovery_hip_pose := hero_skeleton.get_bone_pose_rotation(hip_recovery_index)
	if (recovery_hip_pose * recovery_rest_pose.inverse()).get_angle() < 0.05:
		push_error("3D smoke test: get-up clip did not retarget visible hip motion to the hero skeleton")
		quit(1)
		return
	var recovery_frames := int(ceil(float(found_skater.get("recovery_duration")) * 60.0)) + 8
	for recovery_frame in range(recovery_frames):
		await physics_frame
	if bool(found_skater.get("recovery_active")):
		push_error("3D smoke test: get-up recovery state did not finish")
		quit(1)
		return
	if authored_player.current_animation != "skate-stand":
		push_error("3D smoke test: recovery did not transition back to the authored skate-stand pose; current=" + authored_player.current_animation)
		quit(1)
		return

	print("3D smoke test passed: ramps, panorama, stairs, touch controls, stable wipeout and recovery")
	quit(0)
