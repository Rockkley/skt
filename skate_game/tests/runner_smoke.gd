extends SceneTree

func _initialize() -> void:
	call_deferred("_run_runner_smoke")

func _run_runner_smoke() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("RUNNER_SMOKE_FAILED: main scene did not load")
		quit(1)
		return
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_error("RUNNER_SMOKE_FAILED: main scene root is not Node3D")
		quit(1)
		return
	root.add_child(instance)
	await process_frame

	if str(instance.get("game_state")) != "TITLE":
		push_error("RUNNER_SMOKE_FAILED: title state did not initialize")
		quit(1)
		return
	var skater := instance.get("skater") as CharacterBody3D
	if skater == null or not skater.is_processing():
		push_error("RUNNER_SMOKE_FAILED: skater animation retargeting process is disabled")
		quit(1)
		return
	var hud := instance.get("hud_root") as Control
	if hud == null or hud.find_children("*", "Button", true, false).size() != 1:
		push_error("RUNNER_SMOKE_FAILED: gameplay HUD still contains bottom control buttons")
		quit(1)
		return

	var world := instance.get("world") as Node3D
	if world == null:
		push_error("RUNNER_SMOKE_FAILED: endless street was not created")
		quit(1)
		return
	var obstacle_records: Array = world.call("get_obstacle_records")
	var coin_records: Array = world.call("get_coin_records")
	var chunks: Array = world.get("chunks")

	if int(instance.get("next_super_jump_score")) != 20000:
		push_error("RUNNER_SMOKE_FAILED: traversal cadence did not reset to 20000 on a new run")
		quit(1)
		return
	var grandma_preview := Node3D.new()
	instance.add_child(grandma_preview)
	world.call("_build_grandma_pedestrian", grandma_preview)
	var grandma_meshes := grandma_preview.find_children("*", "MeshInstance3D", true, false)
	if grandma_meshes.size() < 28 or grandma_preview.get_node_or_null("WalkLeftLeg") == null or grandma_preview.get_node_or_null("WalkRightArm") == null:
		push_error("RUNNER_SMOKE_FAILED: detailed walking grandmother model is incomplete")
		quit(1)
		return
	grandma_preview.queue_free()
	if chunks.size() < 7:
		push_error("RUNNER_SMOKE_FAILED: road chunk count is too low to hide recycling")
		quit(1)
		return
	if obstacle_records.size() < 8 or coin_records.size() < 12:
		push_error("RUNNER_SMOKE_FAILED: generated street lacks obstacles or coins")
		quit(1)
		return

	instance.call("_start_run")
	if int(instance.get("next_super_jump_score")) != 20000:
		push_error("RUNNER_SMOKE_FAILED: first stair/pit event is not scheduled at 20000 points")
		quit(1)
		return
	instance.set("score", 19999)
	instance.call("_process", 0.001)
	if bool(world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: traversal feature spawned before 20000 points")
		quit(1)
		return
	instance.set("score", 20000)
	instance.call("_process", 0.001)
	if not bool(world.get("super_jump_pending")) or int(instance.get("next_super_jump_score")) != 40000:
		push_error("RUNNER_SMOKE_FAILED: first traversal feature did not spawn at 20000 and schedule the next at 40000")
		quit(1)
		return
	instance.call("_start_run")

	# Full-frame regression for the original ordinary Ollie. Run the actual
	# runner update order so jump height, skater root, and visible rig all move.
	instance.call("_request_jump")
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "" or absf(float(instance.get("active_jump_duration")) - 0.72) > 0.001 or absf(float(instance.get("active_jump_height")) - 0.94) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: ordinary Ollie did not use the original 0.72s / 0.94m jump")
		quit(1)
		return
	instance.call("_process", 0.18)
	var regular_ollie_peak_sample := float(instance.get("jump_height"))
	var skater_world_y := skater.global_position.y
	var visible_rig_world_y := (instance.get("skater_visual") as Node3D).global_position.y
	if not bool(instance.get("jump_active")) or regular_ollie_peak_sample < 0.60 or skater_world_y < 0.60 or visible_rig_world_y < 0.75:
		push_error("RUNNER_SMOKE_FAILED: original Ollie input did not visibly raise the complete skater rig")
		quit(1)
		return
	instance.call("_start_run")
	var first_run_seed := int(world.get("run_seed"))
	var nearest_initial_obstacle := -INF
	for record in world.call("get_obstacle_records"):
		if str(record.get("kind", "")) == "super_jump":
			continue
		var obstacle_node := record.get("node") as Node3D
		if is_instance_valid(obstacle_node):
			nearest_initial_obstacle = maxf(nearest_initial_obstacle, obstacle_node.global_position.z)
	if nearest_initial_obstacle > -35.0:
		push_error("RUNNER_SMOKE_FAILED: the first three seconds are not obstacle-free")
		quit(1)
		return
	var initial_surface := str(world.call("get_current_surface_type"))
	if initial_surface not in ["concrete", "pavers", "plaza", "skatepark"]:
		push_error("RUNNER_SMOKE_FAILED: the player path has no valid district surface")
		quit(1)
		return
	var hero_skeleton := skater.get("hero_skeleton") as Skeleton3D
	var hero_bones: Dictionary = skater.get("hero_bones")
	if hero_skeleton == null or not hero_bones.has("hips") or not hero_bones.has("leftfoot") or not hero_bones.has("rightfoot"):
		push_error("RUNNER_SMOKE_FAILED: runner skeletal pose bones are unavailable")
		quit(1)
		return

	if not hero_bones.has("leftarm") or not hero_bones.has("rightarm"):
		push_error("RUNNER_SMOKE_FAILED: runner arm bones are unavailable")
		quit(1)
		return
	skater.set("runner_grounded", true)
	skater.call("_apply_runner_compact_arm_pose")
	var left_arm_index := int(hero_bones["leftarm"])
	var right_arm_index := int(hero_bones["rightarm"])
	var left_arm_rest := hero_skeleton.get_bone_rest(left_arm_index).basis.get_rotation_quaternion()
	var right_arm_rest := hero_skeleton.get_bone_rest(right_arm_index).basis.get_rotation_quaternion()
	var left_arm_expected := left_arm_rest * Quaternion.from_euler(Vector3(-0.06, -0.025, -1.24))
	var right_arm_expected := right_arm_rest * Quaternion.from_euler(Vector3(-0.06, 0.025, 1.24))
	if hero_skeleton.get_bone_pose_rotation(left_arm_index).dot(left_arm_expected) < 0.999 or hero_skeleton.get_bone_pose_rotation(right_arm_index).dot(right_arm_expected) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: compact skating arm pose was not applied after animation retargeting")
		quit(1)
		return
	var hips_index := int(hero_bones["hips"])
	var hips_rest_y := hero_skeleton.get_bone_rest(hips_index).origin.y
	skater.set("runner_grounded", true)
	skater.set("runner_crouch", 1.0)
	skater.set("pushing_requested", false)
	for pose_frame in range(18):
		skater.call("_apply_runner_skate_overlays")
	var crouched_hips_y := hero_skeleton.get_bone_pose_position(hips_index).y
	if crouched_hips_y > hips_rest_y - 0.12:
		push_error("RUNNER_SMOKE_FAILED: crouch did not physically lower the pelvis")
		quit(1)
		return
	skater.set("runner_crouch", 0.0)
	skater.set("pushing_requested", true)
	skater.set("push_cycle", 0.42)
	for pose_frame in range(6):
		skater.call("_apply_runner_skate_overlays")
	var left_foot_index := int(hero_bones["leftfoot"])
	var right_foot_index := int(hero_bones["rightfoot"])
	var left_foot_pose := hero_skeleton.get_bone_pose_position(left_foot_index)
	var left_foot_rest := hero_skeleton.get_bone_rest(left_foot_index).origin
	var right_foot_pose := hero_skeleton.get_bone_pose_position(right_foot_index)
	var right_foot_rest := hero_skeleton.get_bone_rest(right_foot_index).origin
	if left_foot_pose.y > left_foot_rest.y - 0.04 or left_foot_pose.z < left_foot_rest.z + 0.06:
		push_error("RUNNER_SMOKE_FAILED: left push foot does not extend down and behind the deck")
		quit(1)
		return
	if right_foot_pose.distance_to(right_foot_rest) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: right stance foot is not planted")
		quit(1)
		return
	skater.set("pushing_requested", false)
	var textured_mesh_count := 0
	for chunk in chunks:
		for mesh_node in chunk.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance.material_override is StandardMaterial3D:
				var standard_material := mesh_instance.material_override as StandardMaterial3D
				if standard_material.albedo_texture == null:
					push_error("RUNNER_SMOKE_FAILED: a generated world object has no material texture: " + mesh_node.name)
					quit(1)
					return
				textured_mesh_count += 1
	if textured_mesh_count < 40:
		push_error("RUNNER_SMOKE_FAILED: generated district has too few textured meshes")
		quit(1)
		return
	var staircase_world := world
	staircase_world.call("spawn_super_jump", 0, "ramp")
	if not bool(staircase_world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: score-triggered staircase did not spawn")
		quit(1)
		return
	var staircase := staircase_world.get("super_jump_root") as Node3D
	if staircase == null:
		push_error("RUNNER_SMOKE_FAILED: staircase mesh set is missing")
		quit(1)
		return
	var stair_trigger := staircase.get_node_or_null("SuperJumpTrigger") as Node3D
	var assist_lane := int(staircase.get_meta("stair_alternative_lane", -1))
	if assist_lane != 0 or str(staircase.get_meta("stair_alternative_kind", "")) != "ramp" or staircase.get_node_or_null("StairAssistRamp") == null or staircase.get_node_or_null("StairGrindRail") != null:
		push_error("RUNNER_SMOKE_FAILED: first staircase did not create its single lane-specific kicker option")
		quit(1)
		return
	var ramp_record_count := 0
	for assist_record in staircase_world.call("get_obstacle_records"):
		if str(assist_record.get("kind", "")) == "stair_ramp":
			ramp_record_count += 1
			if int(assist_record.get("lane", -1)) != assist_lane:
				push_error("RUNNER_SMOKE_FAILED: staircase kicker is not on its assigned lane")
				quit(1)
				return
	if ramp_record_count != 1:
		push_error("RUNNER_SMOKE_FAILED: staircase does not have exactly one kicker record")
		quit(1)
		return
	if stair_trigger == null:
		push_error("RUNNER_SMOKE_FAILED: staircase collision marker is missing")
		quit(1)
		return
	if str(staircase.get_meta("stair_direction", "")) != "down":
		push_error("RUNNER_SMOKE_FAILED: super-jump staircase is not descending")
		quit(1)
		return
	var entry_height := float(staircase.get_meta("stair_entry_height"))
	var exit_height := float(staircase.get_meta("stair_exit_height"))
	var entry_edge_z := float(staircase.get_meta("stair_entry_edge_z"))
	var stair_run_length := float(staircase.get_meta("stair_run_length"))
	var bottom_z := float(staircase.get_meta("stair_bottom_z"))
	if absf(entry_height) > 0.01 or absf(exit_height + 1.76) > 0.01:
		push_error("RUNNER_SMOKE_FAILED: stair entry is not flush with the upper road or lower landing is not recessed")
		quit(1)
		return
	var collision_after_lip := float(staircase.get_meta("collision_after_lip"))
	if absf(collision_after_lip) > 0.01 or absf(stair_trigger.position.z - entry_edge_z) > 0.01:
		push_error("RUNNER_SMOKE_FAILED: collision plane is not delayed until the skater has entered the steps")
		quit(1)
		return
	var first_stair_top := INF
	var previous_stair_top := INF
	var stair_step_count := 0
	for stair_child in staircase.get_children():
		if not stair_child.has_meta("stair_step_top"):
			continue
		var stair_top := float(stair_child.get_meta("stair_step_top"))
		if stair_step_count == 0:
			first_stair_top = stair_top
		if stair_top >= previous_stair_top:
			push_error("RUNNER_SMOKE_FAILED: staircase treads do not descend in the direction of travel")
			quit(1)
			return
		previous_stair_top = stair_top
		stair_step_count += 1
	if stair_step_count != 8 or absf(first_stair_top + 0.22) > 0.01 or absf(previous_stair_top + 1.76) > 0.01:
		push_error("RUNNER_SMOKE_FAILED: descending staircase geometry is incomplete or does not meet the lower road")
		quit(1)
		return

	if str(staircase_world.get("next_traversal_kind")) != "pit":
		push_error("RUNNER_SMOKE_FAILED: staircase event did not schedule a pit as the next special feature")
		quit(1)
		return
	var drop_content := staircase.get_parent() as Node3D
	var carrier := drop_content.get_parent() as Node3D
	var old_road := drop_content.get_node_or_null("MainRoadSurface") as MeshInstance3D
	var lower_road := drop_content.get_node_or_null("LowerRoadSurface") as MeshInstance3D
	if old_road == null or old_road.visible:
		push_error("RUNNER_SMOKE_FAILED: original upper road surface was not cut away")
		quit(1)
		return
	var ground_underlay := drop_content.get_node_or_null("GroundUnderlay") as MeshInstance3D
	var road_details := drop_content.get_node_or_null("RoadSurfaceDetails") as Node3D
	if ground_underlay == null or ground_underlay.visible or road_details == null or road_details.visible:
		push_error("RUNNER_SMOKE_FAILED: ground slab or road decals still cover the stair aperture")
		quit(1)
		return
	var side_ground_count := 0
	for drop_child in drop_content.get_children():
		if str(drop_child.name).begins_with("StairDropGroundShoulder"):
			side_ground_count += 1
	if side_ground_count != 2:
		push_error("RUNNER_SMOKE_FAILED: separated side ground support strips are missing")
		quit(1)
		return
	if lower_road == null:
		push_error("RUNNER_SMOKE_FAILED: permanent lower road continuation is missing")
		quit(1)
		return
	var lower_road_mesh := lower_road.mesh as BoxMesh
	var bottom_chunk_z := staircase.position.z + bottom_z
	if lower_road_mesh == null or lower_road.position.z + lower_road_mesh.size.z * 0.5 > bottom_chunk_z + 0.02:
		push_error("RUNNER_SMOKE_FAILED: lower road does not start flush with the last stair tread")
		quit(1)
		return
	if drop_content.get_node_or_null("StairDropExitRamp") != null:
		push_error("RUNNER_SMOKE_FAILED: road incorrectly rises back to the original elevation after the drop")
		quit(1)
		return

	var chunks_array: Array = staircase_world.get("chunks")
	var lower_chunk_count := 0
	for future_chunk in chunks_array:
		if future_chunk != carrier and (future_chunk as Node3D).position.z < carrier.position.z:
			var future_node := future_chunk as Node3D
			if int(future_node.get_meta("terrain_level", -1)) != 1 or absf(future_node.position.y + 1.76) > 0.02:
				push_error("RUNNER_SMOKE_FAILED: future city chunk was not lowered with the staircase")
				quit(1)
				return
			lower_chunk_count += 1
	if lower_chunk_count == 0:
		push_error("RUNNER_SMOKE_FAILED: no future district chunks were moved to the lower level")
		quit(1)
		return

	# Move the ollie marker into its approach window. The stair lip is still
	# farther ahead, so the jump starts before the rider reaches the edge.
	var root_global := staircase.global_position
	root_global.z = -5.5 - stair_trigger.position.z
	staircase.global_position = root_global
	if not bool(staircase_world.call("is_super_jump_approaching")):
		push_error("RUNNER_SMOKE_FAILED: ollie timing window is not reachable before the stair lip")
		quit(1)
		return
	instance.call("_request_jump")
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "stairs" or absf(float(instance.get("active_jump_duration")) - 1.38) > 0.001 or absf(float(instance.get("active_jump_height")) - 0.94) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: stair Ollie did not use its extended 1.38s, normal-height arc")
		quit(1)
		return
	if not bool(staircase_world.call("begin_super_jump_descent", stair_trigger)):
		push_error("RUNNER_SMOKE_FAILED: valid super ollie did not enter the stair descent")
		quit(1)
		return

	# The tread-contact region starts after the lip, not above the staircase.
	root_global = staircase.global_position
	root_global.z = -4.40
	staircase.global_position = root_global
	if bool(staircase_world.call("is_player_on_stair_steps")):
		push_error("RUNNER_SMOKE_FAILED: step-contact region begins before the first tread")
		quit(1)
		return
	instance.set("jump_active", false)
	instance.set("jump_height", 0.0)
	instance.set("active_traversal_kind", "")
	instance.set("lane_index", 0)
	instance.set("grind_timer", 0.0)
	instance.set("grind_exit_timer", 0.0)
	instance.set("slide_pose", 0.0)
	instance.call("_check_obstacles")
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "stairs" or absf(float(instance.get("active_jump_height")) - 0.94) > 0.001 or absf(float(instance.get("active_jump_duration")) - 1.38) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: staircase kicker did not launch the regular-height stair Ollie")
		quit(1)
		return
	# Force a landing mid-flight and verify exactly one hit on the actual treads.
	instance.set("jump_active", false)
	instance.set("jump_height", 0.0)
	instance.set("stair_drop_bonus_pending", false)
	root_global = staircase.global_position
	root_global.z = -(entry_edge_z - stair_run_length * 0.5)
	staircase.global_position = root_global
	if not bool(staircase_world.call("is_player_on_stair_steps")):
		push_error("RUNNER_SMOKE_FAILED: player is not recognized as standing over the actual stair treads")
		quit(1)
		return
	instance.set("lane_index", 1)
	instance.set("invulnerability_timer", 0.0)
	var lives_before_stair_landing := int(instance.get("lives"))
	instance.set("stair_jump_landing_armed", false)
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_stair_landing:
		push_error("RUNNER_SMOKE_FAILED: simply rolling onto stairs caused damage without landing from a jump")
		quit(1)
		return
	instance.set("stair_jump_landing_armed", true)
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_stair_landing - 1:
		push_error("RUNNER_SMOKE_FAILED: landing on actual stair treads did not cause one hit")
		quit(1)
		return
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_stair_landing - 1:
		push_error("RUNNER_SMOKE_FAILED: a single stair landing was counted as multiple hits")
		quit(1)
		return

	root_global = staircase.global_position
	root_global.z = -(entry_edge_z - stair_run_length * 0.5)
	staircase.global_position = root_global
	var middle_stair_height := float(staircase_world.call("get_super_jump_ground_height"))
	if middle_stair_height > -0.75 or middle_stair_height < -1.05:
		push_error("RUNNER_SMOKE_FAILED: ground height does not descend through the stair flight")
		quit(1)
		return

	# Once the rear wheels have cleared the final tread, the new baseline is
	# permanent; there is no visual pop back to the original street height.
	root_global = staircase.global_position
	root_global.z = -(bottom_z - 0.65)
	staircase.global_position = root_global
	var first_landing_height := float(staircase_world.call("get_super_jump_ground_height"))
	if absf(first_landing_height + 1.76) > 0.02 or bool(staircase_world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: first drop did not commit the lower city elevation")
		quit(1)
		return
	if absf(float(staircase_world.call("get_player_ground_height")) + 1.76) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: player baseline is not continuous after the first drop")
		quit(1)
		return
	if absf(float(staircase_world.call("consume_origin_rebase_delta"))) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: origin rebased before the configured vertical window")
		quit(1)
		return

	# Simulate the carrier chunk cycling out and being generated as a normal
	# section of the now-lower city before a second staircase event.
	carrier.position.z = -37.0
	staircase_world.call("_build_chunk", carrier, 0.0)
	if int(carrier.get_meta("terrain_level", -1)) != 1 or absf(carrier.position.y + 1.76) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: recycled city chunk did not inherit the lower terrain level")
		quit(1)
		return

	staircase_world.call("spawn_super_jump", 2, "rail")
	var second_staircase := staircase_world.get("super_jump_root") as Node3D
	if second_staircase == null:
		push_error("RUNNER_SMOKE_FAILED: second staircase did not spawn on the lower district")
		quit(1)
		return
	var second_trigger := second_staircase.get_node_or_null("SuperJumpTrigger") as Node3D
	if second_trigger == null:
		push_error("RUNNER_SMOKE_FAILED: second staircase collision marker is missing")
		quit(1)
		return
	var second_assist_lane := int(second_staircase.get_meta("stair_alternative_lane", -1))
	var second_rail := second_staircase.get_node_or_null("StairGrindRail") as Node3D
	if second_assist_lane != 2 or str(second_staircase.get_meta("stair_alternative_kind", "")) != "rail" or second_rail == null or absf(float(second_rail.position.y) - 0.08) > 0.01 or second_staircase.get_node_or_null("StairAssistRamp") != null:
		push_error("RUNNER_SMOKE_FAILED: second staircase did not create its single lane-specific grind rail")
		quit(1)
		return
	var second_global := second_staircase.global_position
	second_global.z = -1.0 - second_rail.position.z
	second_staircase.global_position = second_global
	instance.set("lane_index", second_assist_lane)
	instance.set("jump_active", false)
	instance.set("jump_height", 0.0)
	instance.set("invulnerability_timer", 0.0)
	var lives_before_stair_rail := int(instance.get("lives"))
	instance.call("_check_obstacles")
	if float(instance.get("grind_timer")) <= 0.0 or instance.get("current_grind_rail") != second_rail or int(instance.get("lives")) != lives_before_stair_rail or not bool(staircase_world.get("super_jump_cleared")):
		push_error("RUNNER_SMOKE_FAILED: stair grind rail did not automatically mount as a no-jump alternative")
		quit(1)
		return
	root_global = second_staircase.global_position
	root_global.z = -(entry_edge_z - stair_run_length * 0.5)
	second_staircase.global_position = root_global
	var second_mid_height := float(staircase_world.call("get_super_jump_ground_height"))
	if second_mid_height > -2.50 or second_mid_height < -2.75:
		push_error("RUNNER_SMOKE_FAILED: second staircase did not descend from the already-lowered city")
		quit(1)
		return
	root_global = second_staircase.global_position
	root_global.z = -(bottom_z - 0.65)
	second_staircase.global_position = root_global
	var second_landing_height := float(staircase_world.call("get_super_jump_ground_height"))
	var origin_rebase := float(staircase_world.call("consume_origin_rebase_delta"))
	if absf(origin_rebase - 1.76) > 0.02 or absf(second_landing_height + 1.76) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: repeated stair descent did not rebase the vertical origin")
		quit(1)
		return
	if absf(float(staircase_world.call("get_player_ground_height")) + 1.76) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: rebased player baseline is outside the local vertical window")
		quit(1)
		return
	for future_chunk in chunks_array:
		var future_node := future_chunk as Node3D
		if absf(future_node.position.y) > 3.60:
			push_error("RUNNER_SMOKE_FAILED: repeated stair drops caused unbounded chunk Y coordinates")
			quit(1)
			return

	instance.call("_start_run")
	if int(world.get("run_seed")) == first_run_seed:
		push_error("RUNNER_SMOKE_FAILED: restarting did not randomize the new district run")
		quit(1)
		return
	instance.call("_move_lane", -1)
	if int(instance.get("lane_index")) != 0:
		push_error("RUNNER_SMOKE_FAILED: first lane shift failed")
		quit(1)
		return
	instance.call("_update_lane", 0.14)
	var first_lane_midpoint := float(instance.get("lane_position"))
	var first_lane_lean := float(instance.get("lane_bank"))
	if first_lane_midpoint >= 0.0 or first_lane_midpoint <= -2.71 or first_lane_lean >= -0.20:
		push_error("RUNNER_SMOKE_FAILED: lane change did not interpolate smoothly with a leftward counter-lean")
		quit(1)
		return
	instance.call("_move_lane", 1)
	if int(instance.get("lane_index")) != 1:
		push_error("RUNNER_SMOKE_FAILED: one gesture should move exactly one lane")
		quit(1)
		return
	if absf(float(instance.get("lane_position")) - first_lane_midpoint) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: reversing a lane change snapped the skater to a new position")
		quit(1)
		return
	instance.call("_update_lane", 0.24)
	if float(instance.get("lane_position")) <= first_lane_midpoint or float(instance.get("lane_bank")) <= 0.20:
		push_error("RUNNER_SMOKE_FAILED: rightward lane transition did not ease in with the opposite lean")
		quit(1)
		return
	instance.call("_request_slide")
	if not bool(instance.get("slide_held")):
		push_error("RUNNER_SMOKE_FAILED: downward gesture did not hold crouch")
		quit(1)
		return
	instance.call("_release_slide")
	if bool(instance.get("slide_held")):
		push_error("RUNNER_SMOKE_FAILED: crouch did not release with the gesture")
		quit(1)
		return
	instance.call("_request_jump")
	if not bool(instance.get("jump_active")):
		push_error("RUNNER_SMOKE_FAILED: ollie input failed")
		quit(1)
		return
	var directions := [
		{"delta": Vector2(-80.0, 0.0), "name": "POP SHOVE-IT"},
		{"delta": Vector2(80.0, 0.0), "name": "KICKFLIP"},
		{"delta": Vector2(0.0, -80.0), "name": "HEELFLIP"},
		{"delta": Vector2(0.0, 80.0), "name": "360 FLIP"}
	]
	for direction_data in directions:
		instance.set("trick_active", false)
		skater.set("trick_active", false)
		instance.set("gesture_consumed", false)
		instance.call("_handle_gesture", direction_data["delta"])
		if str(instance.get("trick_name")) != str(direction_data["name"]):
			push_error("RUNNER_SMOKE_FAILED: directional air swipe selected the wrong trick")
			quit(1)
			return
		if not bool(instance.get("trick_active")):
			push_error("RUNNER_SMOKE_FAILED: directional air swipe did not start a trick")
			quit(1)
			return
	# Pits alternate with stair drops and must also cut every opaque surface
	# above the gap, including the wide ground underlay and road decals.
	# Restart the runner as well as the world so the earlier trick-input test
	# does not leave an active jump that blocks the pit Ollie request.
	instance.call("_start_run")
	if not bool(world.call("spawn_pit_jump")):
		push_error("RUNNER_SMOKE_FAILED: pit jump feature did not spawn")
		quit(1)
		return
	if str(world.get("next_traversal_kind")) != "stairs":
		push_error("RUNNER_SMOKE_FAILED: pit event did not schedule the next staircase")
		quit(1)
		return
	var pit_root := world.get("super_jump_root") as Node3D
	if pit_root == null or str(pit_root.get_meta("feature_type", "")) != "pit":
		push_error("RUNNER_SMOKE_FAILED: pit feature root is missing or has the wrong type")
		quit(1)
		return
	var pit_content := pit_root.get_parent() as Node3D
	var pit_road := pit_content.get_node_or_null("MainRoadSurface") as MeshInstance3D
	var pit_ground := pit_content.get_node_or_null("GroundUnderlay") as MeshInstance3D
	var pit_details := pit_content.get_node_or_null("RoadSurfaceDetails") as Node3D
	if pit_road == null or pit_road.visible or pit_ground == null or pit_ground.visible or pit_details == null or pit_details.visible:
		push_error("RUNNER_SMOKE_FAILED: pit is still covered by an opaque road layer")
		quit(1)
		return
	if pit_root.get_node_or_null("PitTakeoffRamp") == null or pit_root.get_node_or_null("PitLandingRamp") == null or pit_root.get_node_or_null("PitBottom") == null:
		push_error("RUNNER_SMOKE_FAILED: pit ramps or lowered pit bottom are missing")
		quit(1)
		return
	var pit_approach := pit_root.get_node_or_null("PitApproachTrigger") as Node3D
	var pit_gap := pit_root.get_node_or_null("PitGapTrigger") as Node3D
	if pit_approach == null or pit_gap == null:
		push_error("RUNNER_SMOKE_FAILED: pit approach or gap trigger is missing")
		quit(1)
		return
	var pit_root_global := pit_root.global_position
	pit_root_global.z = -5.8 - pit_approach.position.z
	pit_root.global_position = pit_root_global
	if str(world.call("get_approaching_traversal_type")) != "pit":
		push_error("RUNNER_SMOKE_FAILED: pit ollie cue is not reachable before the take-off ramp")
		quit(1)
		return
	instance.call("_request_jump")
	var expected_pit_duration := clampf(20.5 / maxf(float(instance.get("scroll_speed")), 1.0), 1.52, 2.30)
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "pit" or absf(float(instance.get("active_jump_duration")) - expected_pit_duration) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: pit Ollie is not using the speed-adjusted gap flight arc")
		quit(1)
		return
	if not bool(world.call("begin_pit_jump", pit_gap)):
		push_error("RUNNER_SMOKE_FAILED: a valid pit jump did not resolve the gap trigger")
		quit(1)
		return
	pit_root_global = pit_root.global_position
	pit_root_global.z = 8.0
	pit_root.global_position = pit_root_global
	world.call("advance", 0.0, 8.8, 0.0)
	if bool(world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: cleared pit feature did not release its traversal lock after landing")
		quit(1)
		return
	instance.call("_start_run")

	# Rail mount must convert a valid jump into a grind without removing a life.
	instance.set("trick_active", true)
	instance.set("trick_name", "POP SHOVE-IT")
	instance.set("trick_points", 230)
	instance.set("trick_clock", 0.16)
	skater.set("trick_active", true)
	instance.set("lane_index", 1)
	instance.set("jump_active", true)
	instance.set("jump_height", 0.60)
	var lives_before_rail: int = int(instance.get("lives"))
	var fake_rail := Node3D.new()
	fake_rail.position = Vector3(0.0, 0.0, 0.0)
	instance.add_child(fake_rail)
	var mutable_obstacles: Array = world.call("get_obstacle_records")
	mutable_obstacles.append({"node": fake_rail, "chunk": world, "lane": 1, "kind": "rail"})
	instance.call("_check_obstacles")
	if float(instance.get("grind_timer")) <= 0.0 or int(instance.get("lives")) != lives_before_rail or instance.get("current_grind_rail") != fake_rail:
		push_error("RUNNER_SMOKE_FAILED: valid rail jump caused damage instead of mounting the rail")
		quit(1)
		return
	if str(instance.get("active_grind_style")) != "BOARDSLIDE" or str(skater.get("current_grind_style")) != "BOARDSLIDE" or bool(instance.get("trick_active")):
		push_error("RUNNER_SMOKE_FAILED: pop shove-it landing on a rail did not convert to a boardslide")
		quit(1)
		return

	# A grind ends when the back of the rail has passed the skater, then
	# performs a short controlled dismount instead of sticking in the air.
	fake_rail.global_position.z = 2.25
	instance.call("_update_grind", 0.016)
	if float(instance.get("grind_timer")) > 0.0 or float(instance.get("grind_exit_timer")) <= 0.0 or bool(skater.get("grinding")):
		push_error("RUNNER_SMOKE_FAILED: grind did not release when the rail passed")
		quit(1)
		return
	for grind_exit_frame in range(16):
		instance.call("_update_grind", 0.016)
	if float(instance.get("grind_exit_timer")) > 0.001 or float(skater.position.y) > float(instance.get("ground_height_offset")) + 0.04:
		push_error("RUNNER_SMOKE_FAILED: controlled grind dismount did not settle onto the street")
		quit(1)
		return

	# A jump that clears the bar from above must not be punished or mounted;
	# a low collision still causes damage.
	var high_rail := Node3D.new()
	high_rail.position = Vector3(0.0, 0.0, 0.0)
	instance.add_child(high_rail)
	mutable_obstacles.append({"node": high_rail, "chunk": world, "lane": 1, "kind": "rail"})
	instance.set("jump_active", true)
	instance.set("jump_height", 1.60)
	var lives_before_high_clear := int(instance.get("lives"))
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_high_clear or float(instance.get("grind_timer")) > 0.0:
		push_error("RUNNER_SMOKE_FAILED: high ollie over a rail incorrectly caused damage or mounted")
		quit(1)
		return

	var low_rail := Node3D.new()
	low_rail.position = Vector3(0.0, 0.0, 0.0)
	instance.add_child(low_rail)
	mutable_obstacles.append({"node": low_rail, "chunk": world, "lane": 1, "kind": "rail"})
	instance.set("jump_active", true)
	instance.set("jump_height", 0.05)
	instance.set("invulnerability_timer", 0.0)
	var lives_before_low_hit := int(instance.get("lives"))
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_low_hit - 1:
		push_error("RUNNER_SMOKE_FAILED: low rail contact did not register a collision")
		quit(1)
		return
	instance.set("jump_active", false)
	instance.set("jump_height", 0.0)
	var camera := instance.get("camera") as Camera3D
	if camera == null or camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		push_error("RUNNER_SMOKE_FAILED: orthographic isometric camera is missing")
		quit(1)
		return
	for frame_index in range(12):
		await process_frame
	if float(instance.get("distance_m")) <= 0.0 or int(instance.get("score")) <= 0:
		push_error("RUNNER_SMOKE_FAILED: automatic forward run did not advance")
		quit(1)
		return

	# The last life triggers a brief authored fall and bespoke wipeout overlay,
	# then transitions to the standard run-over summary.
	instance.set("lives", 1)
	instance.set("invulnerability_timer", 0.0)
	instance.call("_hit_obstacle", "SMOKE TEST WIPEOUT")
	if str(instance.get("game_state")) != "CRASH_SEQUENCE" or instance.get("wipeout_layer") == null or not bool(skater.get("bailed_state")):
		push_error("RUNNER_SMOKE_FAILED: final life did not start the authored fall and wipeout screen")
		quit(1)
		return
	await create_timer(2.85).timeout
	var game_over_panel := instance.get("game_over_overlay") as Control
	if str(instance.get("game_state")) != "GAME_OVER" or game_over_panel == null or not game_over_panel.visible:
		push_error("RUNNER_SMOKE_FAILED: wipeout sequence did not resolve into the game-over summary")
		quit(1)
		return
	var skateboard := skater.get("board") as Node3D
	if skateboard == null or skateboard.visible:
		push_error("RUNNER_SMOKE_FAILED: final wipeout did not hide the attached skateboard before restart")
		quit(1)
		return
	instance.call("_start_run")
	if not skateboard.visible or skateboard.get_parent() != skater or bool(skater.get("bailed_state")):
		push_error("RUNNER_SMOKE_FAILED: restarting after game over did not restore the skateboard and rider state")
		quit(1)
		return
	var skater_model := instance.get("skater_visual") as Node3D
	if skater_model == null or not skater_model.visible or skater_model.get_parent() != skater:
		push_error("RUNNER_SMOKE_FAILED: restarted skater model did not return to its rider root")
		quit(1)
		return
	await create_timer(0.08).timeout
	var skeleton := skater.get("hero_skeleton") as Skeleton3D
	var bone_indices: Dictionary = skater.get("hero_bones")
	if skeleton == null or not bone_indices.has("leftarm") or not bone_indices.has("rightarm"):
		push_error("RUNNER_SMOKE_FAILED: imported skater arm bones are unavailable for stance validation")
		quit(1)
		return
	var restart_arm_counter := sin(float(skater.get("anim_clock")) * 2.05) * 0.025 if bool(skater.get("runner_grounded")) else 0.0
	var restart_arm_drop := 1.24 - clampf(float(skater.get("runner_crouch")), 0.0, 1.0) * 0.05
	if not bool(skater.get("runner_grounded")):
		restart_arm_drop = 1.12
	if bool(skater.get("grinding")):
		restart_arm_drop = 1.18
	var left_restart_index := int(bone_indices["leftarm"])
	var right_restart_index := int(bone_indices["rightarm"])
	var left_restart_rest := skeleton.get_bone_rest(left_restart_index).basis.get_rotation_quaternion()
	var right_restart_rest := skeleton.get_bone_rest(right_restart_index).basis.get_rotation_quaternion()
	var left_restart_expected := left_restart_rest * Quaternion.from_euler(Vector3(-0.06, -0.025, -restart_arm_drop + restart_arm_counter))
	var right_restart_expected := right_restart_rest * Quaternion.from_euler(Vector3(-0.06, 0.025, restart_arm_drop - restart_arm_counter))
	if skeleton.get_bone_pose_rotation(left_restart_index).dot(left_restart_expected) < 0.999 or skeleton.get_bone_pose_rotation(right_restart_index).dot(right_restart_expected) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: restarted skater did not restore the compact downward arm pose")
		quit(1)
		return
	if not bone_indices.has("hips"):
		push_error("RUNNER_SMOKE_FAILED: skater pelvis bone is unavailable for riding-sway validation")
		quit(1)
		return
	var restart_hips_index := int(bone_indices["hips"])
	var first_hips_rotation := skeleton.get_bone_pose_rotation(restart_hips_index)
	await create_timer(0.32).timeout
	var later_hips_rotation := skeleton.get_bone_pose_rotation(restart_hips_index)
	if first_hips_rotation.angle_to(later_hips_rotation) < 0.003:
		push_error("RUNNER_SMOKE_FAILED: grounded rider pose stayed static instead of subtly swaying")
		quit(1)
		return
	print("RUNNER_SMOKE_OK: smooth lane transitions, grounded riding sway, compact downward arms, board restoration after wipeout, traversal features, Ollie, boardslide and wipeout sequence")
	quit(0)

# CI validation marker: compile runner pose and generated district tests.
