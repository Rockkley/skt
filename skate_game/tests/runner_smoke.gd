extends SceneTree

func _initialize() -> void:
	call_deferred("_run_runner_smoke")

func _attach_test_rail_visual(rail_root: Node3D) -> void:
	var rail_mesh := BoxMesh.new()
	rail_mesh.size = Vector3(0.12, 0.12, 4.0)
	var rail_visual := MeshInstance3D.new()
	rail_visual.name = "TestRailVisual"
	rail_visual.mesh = rail_mesh
	rail_visual.position = Vector3(0.0, 0.48, -0.10)
	rail_root.add_child(rail_visual)


func _collect_test_geometry(node: Node, output: Array[GeometryInstance3D]) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			output.append(child as GeometryInstance3D)
		_collect_test_geometry(child, output)


func _contains_collision_object(node: Node) -> bool:
	for child in node.get_children():
		if child is CollisionObject3D or _contains_collision_object(child):
			return true
	return false


func _has_expected_decorative_hlod(group: Node3D, expected_end: float, minimum_geometry: int) -> bool:
	if group == null:
		return false
	if absf(float(group.get_meta("decorative_hlod_end", -1.0)) - expected_end) > 0.1:
		return false
	var expected_margin := 12.0 if expected_end == 128.0 else (10.0 if expected_end in [112.0, 116.0] else 8.0)
	if absf(float(group.get_meta("decorative_hlod_margin", -1.0)) - expected_margin) > 0.1:
		return false
	var geometry_nodes: Array[GeometryInstance3D] = []
	_collect_test_geometry(group, geometry_nodes)
	if geometry_nodes.size() < minimum_geometry or int(group.get_meta("decorative_hlod_geometry_count", 0)) != geometry_nodes.size():
		return false
	for geometry in geometry_nodes:
		if absf(geometry.visibility_range_end - expected_end) > 0.1 or absf(geometry.visibility_range_end_margin - expected_margin) > 0.1 or geometry.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			return false
	return not _contains_collision_object(group)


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
	# Propulsion must be zero during rear-foot swing and recovery, and
	# non-zero only during planted drive.
	var swing_force := float(instance.call("_get_push_drive_weight", 0.08))
	var planted_force := float(instance.call("_get_push_drive_weight", 0.45))
	var recovery_force := float(instance.call("_get_push_drive_weight", 0.84))
	if swing_force > 0.001 or planted_force < 0.90 or recovery_force > 0.001:
		push_error("RUNNER_SMOKE_FAILED: propulsion is not gated to planted push contact")
		quit(1)
		return
	if not bool(instance.call("_is_trick_catch_ready", true, true)) or bool(instance.call("_is_trick_catch_ready", true, false)) or bool(instance.call("_is_trick_catch_ready", false, true)):
		push_error("RUNNER_SMOKE_FAILED: trick completion can occur without both duration and landing events")
		quit(1)
		return
	# Trick catalogue values are half-turn units: 1.0 = 180 degrees, 2.0 = 360.
	var trick_catalogue: Array = instance.get_script().get_script_constant_map().get("TRICKS", [])
	var backside_180: Dictionary = {}
	var full_360_ollie: Dictionary = {}
	for trick_entry in trick_catalogue:
		if str(trick_entry.get("name", "")) == "BACKSIDE 180":
			backside_180 = trick_entry
		elif str(trick_entry.get("name", "")) == "360 OLLIE":
			full_360_ollie = trick_entry
	if backside_180.is_empty() or absf(float(backside_180.get("spin", 0.0)) - 1.0) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: backside 180 was configured as a quarter-turn instead of a half-turn")
		quit(1)
		return
	if full_360_ollie.is_empty() or absf(float(full_360_ollie.get("spin", 0.0)) - 2.0) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: 360 Ollie no longer maps to one complete body/deck rotation")
		quit(1)
		return
	# The push cycle must pause through airtime/grinds and resume from the same
	# contact phase; it must not drift while the board is not on the ground.
	instance.set("push_clock", 0.42)
	instance.call("_advance_push_clock", 0.25, false)
	if absf(float(instance.get("push_clock")) - 0.42) > 0.0001:
		push_error("RUNNER_SMOKE_FAILED: push cycle advanced without ground contact")
		quit(1)
		return
	instance.call("_advance_push_clock", 0.25, true)
	if absf(float(instance.get("push_clock")) - fposmod(0.42 + 0.25 * 0.78, 1.0)) > 0.0001:
		push_error("RUNNER_SMOKE_FAILED: grounded push clock did not advance at the authored cadence")
		quit(1)
		return
	# Customization must safely handle meshes with no cached material metadata,
	# and must apply all three requested tints to the imported modular outfit.
	var tint_hoodie := Color(0.12, 0.72, 0.92, 1.0)
	var tint_hair := Color(0.86, 0.24, 0.32, 1.0)
	var tint_pants := Color(0.20, 0.82, 0.36, 1.0)
	skater.call("apply_runner_customization", tint_hoodie, tint_hair, tint_pants, false)
	for expected in [
		{"node":"skateboarder_tee","tint":tint_hoodie},
		{"node":"skateboarder_hair","tint":tint_hair},
		{"node":"skateboarder_beanie","tint":tint_hair},
		{"node":"skateboarder_shorts","tint":tint_pants}
	]:
		var tint_mesh := skater.find_child(str(expected["node"]), true, false) as MeshInstance3D
		if tint_mesh == null:
			push_error("RUNNER_SMOKE_FAILED: customization mesh is missing: " + str(expected["node"]))
			quit(1)
			return
		var tint_applied := false
		for surface_index in range(tint_mesh.mesh.get_surface_count()):
			var override_material := tint_mesh.get_surface_override_material(surface_index) as StandardMaterial3D
			if override_material != null and override_material.albedo_color.is_equal_approx(expected["tint"]):
				tint_applied = true
		if not tint_applied:
			push_error("RUNNER_SMOKE_FAILED: requested customization tint was not applied to " + str(expected["node"]))
			quit(1)
			return
	var hud := instance.get("hud_root") as Control
	var main_menu := instance.get("main_menu") as Control
	if main_menu == null or not main_menu.has_signal("new_game_requested") or not main_menu.has_signal("leaderboard_requested") or not main_menu.has_signal("customization_requested") or not main_menu.has_signal("exit_requested") or main_menu.find_children("*", "Button", true, false).size() < 8 or main_menu.get("detail_panel") == null or main_menu.get("category_buttons").size() != 5:
		push_error("RUNNER_SMOKE_FAILED: five-category MainMenu scene is missing an action or detail panel")
		quit(1)
		return
	var pause_overlay := instance.get("pause_overlay") as Control
	var pause_restart_found := false
	if is_instance_valid(pause_overlay):
		for pause_button_value in pause_overlay.find_children("*", "Button", true, false):
			pause_restart_found = pause_restart_found or (pause_button_value as Button).text == "RESTART LEVEL"
	if not pause_restart_found:
		push_error("RUNNER_SMOKE_FAILED: in-game pause menu has no RESTART LEVEL action")
		quit(1)
		return
	if instance.get("leaderboard_overlay") == null or instance.get("customization_overlay") == null or instance.get("camera_settings_overlay") == null:
		push_error("RUNNER_SMOKE_FAILED: leaderboard, customization or camera settings screen did not initialize")
		quit(1)
		return
	if not main_menu.has_signal("camera_settings_requested"):
		push_error("RUNNER_SMOKE_FAILED: OPTIONS cannot open camera and touch settings")
		quit(1)
		return

	# Camera configuration must change the actual Camera3D projection, not
	# only update labels in the options panel.
	var runner_camera := instance.get("camera") as Camera3D
	instance.set("camera_perspective", true)
	instance.call("_apply_camera_settings")
	if runner_camera == null or runner_camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
		push_error("RUNNER_SMOKE_FAILED: perspective camera mode was not applied")
		quit(1)
		return
	instance.set("camera_perspective", false)
	instance.call("_apply_camera_settings")
	if runner_camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		push_error("RUNNER_SMOKE_FAILED: isometric camera mode could not be restored")
		quit(1)
		return

	# Alternative touch Ollie requires down, then up without releasing, and
	# only pops when the same contact is released.
	instance.set("game_state", "RUNNING")
	instance.set("control_scheme", 1)
	instance.set("jump_active", false)
	instance.set("swipe_origin", Vector2(120.0, 120.0))
	instance.set("swipe_last_position", Vector2(120.0, 120.0))
	instance.set("swipe_control_stage", 0)
	instance.call("_handle_crouch_swipe_drag", Vector2(120.0, 170.0))
	if int(instance.get("swipe_control_stage")) != 1 or float(instance.get("swipe_crouch_target")) < 0.9:
		push_error("RUNNER_SMOKE_FAILED: down swipe did not start the crouch load")
		quit(1)
		return
	instance.call("_update_skater_animation", 0.12)
	if float(instance.get("swipe_crouch_value")) <= 0.05:
		push_error("RUNNER_SMOKE_FAILED: touch crouch did not animate into the skater pose")
		quit(1)
		return
	# Verify the actual imported skeleton receives a deeper hips/knee pose;
	# checking only the input scalar would miss an authored-animation override.
	var runner_crouch_skeleton := skater.get("hero_skeleton") as Skeleton3D
	var runner_crouch_bones: Dictionary = skater.get("hero_bones")
	var runner_hips_index := int(runner_crouch_bones.get("hips", -1))
	var runner_left_knee_index := int(runner_crouch_bones.get("leftleg", -1))
	if runner_crouch_skeleton == null or runner_hips_index < 0 or runner_left_knee_index < 0:
		push_error("RUNNER_SMOKE_FAILED: imported hero skeleton has no crouch target bones")
		quit(1)
		return
	skater.set("runner_grounded", true)
	skater.set("runner_jump_preload", 0.0)
	skater.set("grinding", false)
	skater.set("pushing_requested", false)
	skater.set("runner_crouch", 0.0)
	skater.call("_apply_runner_animation_pose", 0.12)
	var neutral_hips_y := runner_crouch_skeleton.get_bone_pose_position(runner_hips_index).y
	var neutral_knee := runner_crouch_skeleton.get_bone_pose_rotation(runner_left_knee_index).get_euler().x
	skater.set("runner_crouch", 1.0)
	skater.call("_apply_runner_animation_pose", 0.12)
	var crouched_hips_y := runner_crouch_skeleton.get_bone_pose_position(runner_hips_index).y
	var crouched_knee := runner_crouch_skeleton.get_bone_pose_rotation(runner_left_knee_index).get_euler().x
	if crouched_hips_y >= neutral_hips_y - 0.08 or crouched_knee <= neutral_knee + 0.20:
		push_error("RUNNER_SMOKE_FAILED: touch crouch does not visibly lower hips and bend the imported knees")
		quit(1)
		return
	skater.set("runner_crouch", 0.0)
	instance.call("_handle_crouch_swipe_drag", Vector2(120.0, 125.0))
	if int(instance.get("swipe_control_stage")) != 2:
		push_error("RUNNER_SMOKE_FAILED: upward swipe while holding did not arm the Ollie")
		quit(1)
		return
	instance.call("_finish_crouch_swipe")
	if not bool(instance.get("jump_active")) or float(instance.get("swipe_crouch_target")) != 0.0:
		push_error("RUNNER_SMOKE_FAILED: release did not trigger the armed Ollie")
		quit(1)
		return
	# The tail click must fire at the transition from preload to airborne,
	# rather than at the start of the finger gesture.
	instance.set("jump_active", true)
	instance.set("jump_clock", -0.01)
	instance.set("active_jump_duration", 0.72)
	instance.set("active_jump_height", 0.94)
	instance.set("jump_ballistic", false)
	instance.set("active_traversal_kind", "")
	instance.call("_update_jump_motion", 0.02)
	var ollie_click := instance.find_child("Skate Foley clack", true, false) as AudioStreamPlayer3D
	if ollie_click == null or ollie_click.stream == null:
		push_error("RUNNER_SMOKE_FAILED: no tail click sound was emitted at Ollie pop")
		quit(1)
		return
	instance.set("jump_active", false)
	instance.set("swipe_crouch_value", 0.0)
	instance.set("control_scheme", 0)
	instance.set("game_state", "TITLE")

	# Score awards are cumulative: crossing 10k and 20k in one update must
	# grant exactly two extra lives, without repeating either milestone.
	instance.set("score", 25000)
	instance.set("lives", 3)
	instance.set("next_extra_life_score", 10000)
	instance.call("_award_extra_lives_for_score")
	if int(instance.get("lives")) != 5 or int(instance.get("next_extra_life_score")) != 30000:
		push_error("RUNNER_SMOKE_FAILED: 10,000-point milestones did not award one life each")
		quit(1)
		return
	instance.set("score", 0)
	instance.set("lives", 3)
	instance.set("next_extra_life_score", 10000)

	# Lane yaw must follow the lane being entered: in this coordinate system a
	# left move needs positive Y yaw, and a right move needs negative Y yaw.
	var lane_duration := float(instance.get_script().get_script_constant_map().get("LANE_SHIFT_DURATION", 0.27))
	instance.set("game_state", "RUNNING")
	instance.set("lane_index", 1)
	instance.set("lane_position", 0.0)
	instance.set("lane_transition_clock", lane_duration)
	instance.set("lane_turn_yaw", 0.0)
	instance.call("_move_lane", -1)
	instance.call("_update_lane", lane_duration * 0.25)
	var left_lane_yaw := float(instance.get("lane_turn_yaw"))
	if left_lane_yaw <= 0.0:
		push_error("RUNNER_SMOKE_FAILED: moving into the left lane rotated the skateboard nose to the right")
		quit(1)
		return
	instance.set("lane_index", 1)
	instance.set("lane_position", 0.0)
	instance.set("lane_transition_clock", lane_duration)
	instance.set("lane_turn_yaw", 0.0)
	instance.call("_move_lane", 1)
	instance.call("_update_lane", lane_duration * 0.25)
	var right_lane_yaw := float(instance.get("lane_turn_yaw"))
	if right_lane_yaw >= 0.0:
		push_error("RUNNER_SMOKE_FAILED: moving into the right lane rotated the skateboard nose to the left")
		quit(1)
		return
	instance.set("game_state", "TITLE")
	instance.set("lane_index", 1)
	instance.set("lane_position", 0.0)
	instance.set("lane_transition_from_x", 0.0)
	instance.set("lane_transition_to_x", 0.0)
	instance.set("lane_transition_clock", lane_duration)
	instance.set("lane_transition_direction", 0.0)
	instance.set("lane_turn_yaw", 0.0)
	var fps_display := instance.get("fps_label") as Label
	if fps_display == null or not fps_display.text.begins_with("FPS:") or not fps_display.text.contains("DC:") or not fps_display.text.contains("OBJ:") or not fps_display.text.contains("PRIM:"):
		push_error("RUNNER_SMOKE_FAILED: render diagnostics HUD is missing FPS, draw calls, visible objects or primitives")
		quit(1)
		return
	if hud == null or hud.find_children("*", "Button", true, false).size() != 1:
		push_error("RUNNER_SMOKE_FAILED: gameplay HUD still contains bottom control buttons")
		quit(1)
		return

	var world := instance.get("world") as Node3D
	if world == null:
		push_error("RUNNER_SMOKE_FAILED: endless street was not created")
		quit(1)
		return

	# Procedurally generated ramps must expose a textured, UV-mapped ride deck.
	var feature_preview := Node3D.new()
	instance.add_child(feature_preview)
	world.call("_add_obstacle", feature_preview, 1, -40.0, "ramp")
	world.call("_add_obstacle", feature_preview, 1, -50.0, "bench_rail")
	world.call("_add_obstacle", feature_preview, 1, -60.0, "rail")
	var ramp_preview := feature_preview.get_child(0) as Node3D
	var ramp_assembly := ramp_preview.find_child("BlenderRampAssembly", true, false) as Node3D
	var blender_ramp_body := ramp_preview.find_child("RampWedgeBody", true, false) as MeshInstance3D
	var ramp_deck := ramp_preview.find_child("GroundedRampWedge", true, false) as MeshInstance3D
	var ramp_material := ramp_deck.mesh.surface_get_material(0) as StandardMaterial3D if ramp_deck != null and ramp_deck.mesh != null else null
	var ramp_arrays := ramp_deck.mesh.surface_get_arrays(0) if ramp_deck != null and ramp_deck.mesh != null else []
	var ramp_uvs: PackedVector2Array = ramp_arrays[Mesh.ARRAY_TEX_UV] if not ramp_arrays.is_empty() else PackedVector2Array()
	var ramp_indices: PackedInt32Array = ramp_arrays[Mesh.ARRAY_INDEX] if not ramp_arrays.is_empty() else PackedInt32Array()
	if ramp_assembly == null or blender_ramp_body == null or ramp_deck == null or ramp_material == null or ramp_material.albedo_texture == null or ramp_uvs.size() < 4 or ramp_indices.size() < 6 or not bool(ramp_deck.get_meta("has_uv_mapped_deck", false)):
		push_error("RUNNER_SMOKE_FAILED: ramp's upper ride surface has no real texture or UVs")
		quit(1)
		return

	# The new low bench runs parallel to the road and is registered as a
	# dedicated Bluntslide grind target rather than a generic collision.
	var bench_preview := feature_preview.get_child(1) as Node3D
	var bench_art := bench_preview.get_node_or_null("BlenderGrindBench") as Node3D
	var authored_bench := bench_art.get_node_or_null("BlenderModeledGrindBench") as Node3D if bench_art != null else null
	var bench_meshes := authored_bench.find_children("*", "MeshInstance3D", true, false) if authored_bench != null else []
	if str(bench_preview.get_meta("grind_style", "")) != "BLUNTSLIDE" or absf(float(bench_preview.get_meta("grind_deck_height", 0.0)) - 0.42) > 0.01 or absf(float(bench_preview.get_meta("grind_trigger_range", 0.0)) - 2.35) > 0.01 or bench_art == null or absf(bench_art.rotation.y) > 0.001 or authored_bench == null or bench_meshes.size() < 12:
		push_error("RUNNER_SMOKE_FAILED: Blender-modeled parallel bench does not expose its Bluntslide grind deck")
		quit(1)
		return
	var rail_preview := feature_preview.get_child(2) as Node3D
	var authored_rail := rail_preview.find_child("BlenderProcessedStreetRail", true, false) as Node3D
	if str(rail_preview.get_meta("grind_style", "")) != "BOARDSLIDE" or authored_rail == null:
		push_error("RUNNER_SMOKE_FAILED: Blender-processed street rail or Boardslide metadata is missing")
		quit(1)
		return
	instance.set("trick_active", false)
	instance.call("_mount_grind", rail_preview)
	if str(instance.get("active_grind_style")) != "BOARDSLIDE" or str(skater.get("current_grind_style")) != "BOARDSLIDE":
		push_error("RUNNER_SMOKE_FAILED: rail mount did not activate the actual Boardslide board/body pose")
		quit(1)
		return
	instance.set("grind_timer", 0.0)
	instance.set("current_grind_rail", null)
	skater.set("grinding", false)
	var obstacle_material_names: Array[String] = [
		"bench_wood", "metal", "gold", "teal", "coral", "violet",
		"brick", "concrete", "curb", "glass_a", "glass_b", "lane_paint"
	]
	for material_name in obstacle_material_names:
		var obstacle_material := world.get(material_name) as StandardMaterial3D
		if obstacle_material == null or obstacle_material.albedo_texture == null or not obstacle_material.normal_enabled or obstacle_material.normal_texture == null or obstacle_material.roughness_texture == null:
			push_error("RUNNER_SMOKE_FAILED: obstacle material %s is missing albedo, normal or roughness maps" % material_name)
			quit(1)
			return
	feature_preview.queue_free()
	var obstacle_records: Array = world.call("get_obstacle_records")
	var coin_records: Array = world.call("get_coin_records")
	var chunks: Array = world.get("chunks")
	if chunks.size() != 7:
		push_error("RUNNER_SMOKE_FAILED: mobile world recycling buffer must retain seven chunks")
		quit(1)
		return

	# The worn pavement pattern must remain visible while its many thin seams
	# render as a single batched draw instead of one MeshInstance per seam.
	var first_chunk_content := (chunks[0] as Node3D).get_node_or_null("Content") as Node3D
	var roof_concrete := first_chunk_content.find_child("BuildingRoofConcrete_*", true, false) as MultiMeshInstance3D if first_chunk_content != null else null
	var roof_brick := first_chunk_content.find_child("BuildingRoofBrick_*", true, false) as MultiMeshInstance3D if first_chunk_content != null else null
	var roof_metal := first_chunk_content.find_child("BuildingRoofMetal_*", true, false) as MultiMeshInstance3D if first_chunk_content != null else null
	if roof_concrete == null or roof_brick == null or roof_metal == null or roof_concrete.multimesh.instance_count < 1 or roof_brick.multimesh.instance_count < 4 or roof_metal.multimesh.instance_count < 10:
		push_error("RUNNER_SMOKE_FAILED: street buildings are missing dimensional roof, parapet and service geometry")
		quit(1)
		return
	var authored_building := first_chunk_content.find_child("BlenderBuildingShell", true, false) as Node3D if first_chunk_content != null else null
	var authored_building_facade := authored_building.find_child("BuildingFacade_Left", true, false) as MeshInstance3D if authored_building != null else null
	var authored_building_mesh_count := authored_building.find_children("*", "MeshInstance3D", true, false).size() if authored_building != null else 0
	if authored_building == null or authored_building_facade == null or authored_building_facade.mesh == null or authored_building_mesh_count < 80 or authored_building.scale.y < 0.70:
		push_error("RUNNER_SMOKE_FAILED: city building is not using the Blender-authored facade shell")
		quit(1)
		return
	var surface_detail_root := first_chunk_content.get_node_or_null("RoadSurfaceDetails") as Node3D if first_chunk_content != null else null
	var road_joint_batch := surface_detail_root.get_node_or_null("RoadJointBatch") as MultiMeshInstance3D if surface_detail_root != null else null
	var remaining_seam_meshes := surface_detail_root.find_children("*", "MeshInstance3D", true, false).size() if surface_detail_root != null else 999
	if road_joint_batch == null or road_joint_batch.multimesh == null or road_joint_batch.multimesh.instance_count < 12 or remaining_seam_meshes > 20 or road_joint_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or absf(road_joint_batch.visibility_range_end - 92.0) > 0.1 or road_joint_batch.visibility_range_end_margin < 7.9 or road_joint_batch.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
		push_error("RUNNER_SMOKE_FAILED: road surface seams were not batched into one shadow-free MultiMesh")
		quit(1)
		return

	# Decorative street furniture is grouped under shared distance cutoffs.
	# Collision-bearing pedestrians/strollers and gameplay obstacles are excluded.
	var lamp_hlod := first_chunk_content.find_child("StreetLamp_-1*", true, false) as Node3D
	var fixture_hlod := first_chunk_content.find_child("StreetFixture_Left", true, false) as Node3D
	var bench_hlod := first_chunk_content.find_child("StreetBench_Left", true, false) as Node3D
	var bins_hlod := first_chunk_content.find_child("StreetBins_-1*", true, false) as Node3D
	var litter_hlod := first_chunk_content.find_child("StreetLitter_-1*", true, false) as Node3D
	var authored_street_bench := bench_hlod.find_child("BlenderModeledStreetBench", true, false) as Node3D if bench_hlod != null else null
	var authored_lamp := lamp_hlod.find_child("BlenderStreetLamp", true, false) as Node3D if lamp_hlod != null else null
	var authored_fixture := fixture_hlod.find_child("BlenderStreetCabinet", true, false) as Node3D if fixture_hlod != null else null
	var trash_bin_00 := bins_hlod.get_node_or_null("TrashBin_00") as Node3D if bins_hlod != null else null
	var trash_bin_01 := bins_hlod.get_node_or_null("TrashBin_01") as Node3D if bins_hlod != null else null
	for bin_index in range(2):
		var bin_root := trash_bin_00 if bin_index == 0 else trash_bin_01
		var shell_node := bin_root.get_node_or_null("BinShell") as MeshInstance3D if bin_root != null else null
		var shell_mesh := shell_node.mesh as ArrayMesh if shell_node != null else null
		var shell_bounds := shell_node.get_aabb() if shell_node != null and shell_node.mesh != null else AABB()
		var rim_node := bin_root.get_node_or_null("BinOpenRim") as MeshInstance3D if bin_root != null else null
		var lid_node := bin_root.get_node_or_null("BinLid_%02d" % bin_index) as Node3D if bin_root != null else null
		var lid_disk := lid_node.get_node_or_null("LidDisk") as MeshInstance3D if lid_node != null else null
		var trash_node := bin_root.get_node_or_null("BinTrash_%02d" % bin_index) as Node3D if bin_root != null else null
		var shell_long_axis := maxf(shell_bounds.size.x, maxf(shell_bounds.size.y, shell_bounds.size.z))
		var shell_diameter := minf(shell_bounds.size.x, minf(shell_bounds.size.y, shell_bounds.size.z))
		if bin_root == null or not bool(bin_root.get_meta("blender_art_model", false)) or shell_mesh == null or shell_mesh.get_surface_count() == 0 or shell_long_axis < 0.55 or shell_diameter < 0.40 or rim_node == null or lid_disk == null or lid_disk.mesh == null or lid_node.position.length() < 0.30 or trash_node == null or trash_node.find_children("*", "MeshInstance3D", true, false).size() < 7:
			push_error("RUNNER_SMOKE_FAILED: Blender trash bin %d is missing its open shell, rolled rim, detached lid or modeled rubbish" % bin_index)
			quit(1)
			return
	if authored_street_bench == null or authored_lamp == null or authored_lamp.find_children("*", "MeshInstance3D", true, false).size() < 8 or authored_fixture == null or authored_fixture.find_children("*", "MeshInstance3D", true, false).size() < 10 or not _has_expected_decorative_hlod(lamp_hlod, 128.0, 4) or not _has_expected_decorative_hlod(fixture_hlod, 112.0, 2) or not _has_expected_decorative_hlod(bench_hlod, 116.0, 10) or not _has_expected_decorative_hlod(bins_hlod, 96.0, 2) or not _has_expected_decorative_hlod(litter_hlod, 88.0, 1):
		push_error("RUNNER_SMOKE_FAILED: decorative street HLOD groups are missing, inconsistent or include gameplay collision objects")
		quit(1)
		return

	# Verify that PBR maps are present and that parallax is enabled only where
	# Godot's UV mode supports it: shallow facade parallax, flat triplanar pavement.
	var pbr_facade_materials: Array = world.get("facade_materials")
	if pbr_facade_materials.size() != 4:
		push_error("RUNNER_SMOKE_FAILED: four district facade PBR materials were not created")
		quit(1)
		return
	for facade_index in range(pbr_facade_materials.size()):
		var facade_pbr := pbr_facade_materials[facade_index] as StandardMaterial3D
		if facade_pbr == null or not facade_pbr.normal_enabled or facade_pbr.normal_texture == null or facade_pbr.roughness_texture == null or facade_pbr.heightmap_texture == null or not facade_pbr.heightmap_enabled or facade_pbr.uv1_triplanar or facade_pbr.heightmap_scale <= 0.0 or facade_pbr.heightmap_deep_parallax:
			push_error("RUNNER_SMOKE_FAILED: facade %d lacks PBR maps or safe shallow UV parallax" % facade_index)
			quit(1)
			return
	var pavement_pbr := world.get("sidewalk") as StandardMaterial3D
	if pavement_pbr == null or not pavement_pbr.normal_enabled or pavement_pbr.normal_texture == null or pavement_pbr.roughness_texture == null or pavement_pbr.heightmap_enabled or not pavement_pbr.uv1_triplanar:
		push_error("RUNNER_SMOKE_FAILED: sidewalk PBR maps or triplanar no-parallax mode were changed")
		quit(1)
		return

	if int(instance.get("next_super_jump_score")) != 20000:
		push_error("RUNNER_SMOKE_FAILED: traversal cadence did not reset to 20000 on a new run")
		quit(1)
		return
	var grandma_preview := Node3D.new()
	var grandma_pivot := Node3D.new()
	grandma_pivot.name = "FallPivot"
	grandma_pivot.position.y = 1.30
	grandma_preview.add_child(grandma_pivot)
	instance.add_child(grandma_preview)
	world.call("_build_grandma_pedestrian", grandma_pivot)
	var grandma_meshes := grandma_pivot.find_children("*", "MeshInstance3D", true, false)
	if grandma_meshes.size() < 28 or grandma_pivot.get_node_or_null("WalkLeftLeg") == null or grandma_pivot.get_node_or_null("WalkRightArm") == null:
		push_error("RUNNER_SMOKE_FAILED: detailed walking grandmother model is incomplete")
		quit(1)
		return
	grandma_preview.queue_free()
	var stroller_preview := Node3D.new()
	instance.add_child(stroller_preview)
	world.call("_build_rolling_stroller", stroller_preview)
	var stroller_wheels := stroller_preview.find_children("StrollerWheel*", "MeshInstance3D", true, false)
	var stroller_spokes := stroller_preview.find_children("StrollerSpokes", "MultiMeshInstance3D", true, false)
	var baby_meshes := stroller_preview.find_children("Baby*", "MeshInstance3D", true, false)
	var cached_stroller_wheels: Array = stroller_preview.get_meta("stroller_wheels", [])
	if stroller_wheels.size() != 4 or cached_stroller_wheels.size() != 4 or stroller_spokes.size() != 1 or (stroller_spokes[0] as MultiMeshInstance3D).multimesh.instance_count != 24 or baby_meshes.size() < 6:
		push_error("RUNNER_SMOKE_FAILED: stroller lacks its infant, four wheels, cached animation or batched 24-spoke wheels")
		quit(1)
		return
	var baby_head := stroller_preview.find_child("BabyHead", true, false) as MeshInstance3D
	if stroller_preview.get_node_or_null("WalkLeftLeg") != null or stroller_preview.get_node_or_null("Mother") != null or stroller_preview.find_child("Baby", true, false) == null or baby_head == null or stroller_preview.find_child("Rubbish", true, false) != null or stroller_preview.find_child("TrashBag", true, false) != null:
		push_error("RUNNER_SMOKE_FAILED: stroller model has no baby or still contains an attached adult")
		quit(1)
		return
	stroller_preview.queue_free()
	# Crossing obstacles are random choices, not an alternating counter or a
	# guaranteed spawn in the opening chunk. Check the seeded selector over many
	# samples so both kinds remain in its distribution.
	# Isolate the weighted selector from already-spawned traffic in the scene.
	for existing_social in world.call("get_obstacle_records"):
		var existing_kind := str(existing_social.get("kind", ""))
		var existing_node := existing_social.get("node") as Node3D
		if existing_kind in ["pedestrian", "rolling_stroller"] and is_instance_valid(existing_node):
			existing_node.set_meta("resolved", true)
	world.set("distance_travelled", 48.1)
	world.set("last_social_spawn_distance", 0.0)
	var world_rng := world.get("rng") as RandomNumberGenerator
	world_rng.seed = 20261219
	var random_crossing_counts := {"pedestrian": 0, "rolling_stroller": 0}
	for sample_index in range(200):
		var random_kind := str(world.call("_random_obstacle_kind"))
		if random_crossing_counts.has(random_kind):
			random_crossing_counts[random_kind] += 1
	var social_total := int(random_crossing_counts["pedestrian"]) + int(random_crossing_counts["rolling_stroller"])
	if random_crossing_counts["pedestrian"] < 5 or random_crossing_counts["rolling_stroller"] < 5 or social_total > 60:
		push_error("RUNNER_SMOKE_FAILED: social obstacle pool is unbalanced or exceeds its frequency cap")
		quit(1)
		return

	# Verify a grandmother crosses every lane in one direction, without turning
	# back, and that the separate stroller does the same with rolling wheels.
	var crossing_test_grandma := Node3D.new()
	var crossing_test_pivot := Node3D.new()
	crossing_test_pivot.name = "FallPivot"
	crossing_test_pivot.position.y = 1.30
	crossing_test_grandma.add_child(crossing_test_pivot)
	world.add_child(crossing_test_grandma)
	world.call("_build_grandma_pedestrian", crossing_test_pivot)
	crossing_test_grandma.position.x = -7.45
	crossing_test_grandma.set_meta("move_direction", 1.0)
	crossing_test_grandma.set_meta("crossing_end_x", 7.45)
	crossing_test_grandma.set_meta("crossing_speed", 5.1)
	crossing_test_grandma.set_meta("crossing_finished", false)
	crossing_test_grandma.set_meta("walk_clock", 0.0)
	world.call("get_obstacle_records").append({"node": crossing_test_grandma, "chunk": world, "lane": -1, "kind": "pedestrian"})
	world.call("advance", 2.0, 0.0, 0.0)
	if crossing_test_grandma.position.x < 2.6 or float(crossing_test_grandma.get_meta("move_direction")) != 1.0 or bool(crossing_test_grandma.get_meta("crossing_finished")):
		push_error("RUNNER_SMOKE_FAILED: grandmother did not cross left, centre and right lanes continuously")
		quit(1)
		return
	world.call("advance", 1.0, 0.0, 0.0)
	if not bool(crossing_test_grandma.get_meta("crossing_finished")) or crossing_test_grandma.visible:
		push_error("RUNNER_SMOKE_FAILED: grandmother did not finish at the far sidewalk edge")
		quit(1)
		return
	crossing_test_grandma.queue_free()

	var crossing_test_stroller_root := Node3D.new()
	var crossing_test_stroller_pivot := Node3D.new()
	crossing_test_stroller_pivot.name = "FallPivot"
	crossing_test_stroller_root.add_child(crossing_test_stroller_pivot)
	world.add_child(crossing_test_stroller_root)
	world.call("_build_rolling_stroller", crossing_test_stroller_pivot)
	crossing_test_stroller_root.set_meta("stroller_wheels", crossing_test_stroller_pivot.get_meta("stroller_wheels", []))
	var moving_stroller_wheels := crossing_test_stroller_pivot.find_children("StrollerWheel*", "MeshInstance3D", true, false)
	crossing_test_stroller_root.position.x = 7.45
	crossing_test_stroller_root.set_meta("move_direction", -1.0)
	crossing_test_stroller_root.set_meta("crossing_end_x", -7.45)
	crossing_test_stroller_root.set_meta("crossing_speed", 5.1)
	crossing_test_stroller_root.set_meta("crossing_finished", false)
	world.call("get_obstacle_records").append({"node": crossing_test_stroller_root, "chunk": world, "lane": -1, "kind": "rolling_stroller"})
	var first_wheel := moving_stroller_wheels[0] as Node3D
	var wheel_rotation_before := first_wheel.transform.basis.get_rotation_quaternion()
	world.call("advance", 2.0, 0.0, 0.0)
	var wheel_rotation_after := first_wheel.transform.basis.get_rotation_quaternion()
	if crossing_test_stroller_root.position.x > -2.6 or float(crossing_test_stroller_root.get_meta("move_direction")) != -1.0 or wheel_rotation_before.angle_to(wheel_rotation_after) < 0.10:
		push_error("RUNNER_SMOKE_FAILED: standalone stroller did not roll across the road from its random starting side")
		quit(1)
		return
	world.call("advance", 1.0, 0.0, 0.0)
	if not bool(crossing_test_stroller_root.get_meta("crossing_finished")) or crossing_test_stroller_root.visible:
		push_error("RUNNER_SMOKE_FAILED: stroller reversed instead of finishing its one-way crossing")
		quit(1)
		return
	crossing_test_stroller_root.queue_free()
	# A far-ahead stroller must remain parked until its chunk approaches the camera.
	# Use a fresh root outside the recycled chunks so the earlier walking animation
	# checks cannot have changed its crossing lifecycle.
	var delayed_stroller_root := Node3D.new()
	var delayed_stroller_pivot := Node3D.new()
	delayed_stroller_pivot.name = "FallPivot"
	delayed_stroller_root.add_child(delayed_stroller_pivot)
	world.add_child(delayed_stroller_root)
	world.call("_build_rolling_stroller", delayed_stroller_pivot)
	delayed_stroller_root.position = Vector3(7.45, 0.0, -45.0)
	delayed_stroller_root.set_meta("move_direction", -1.0)
	delayed_stroller_root.set_meta("crossing_end_x", -7.45)
	delayed_stroller_root.set_meta("crossing_speed", 5.0)
	delayed_stroller_root.set_meta("crossing_started", false)
	delayed_stroller_root.set_meta("crossing_finished", false)
	world.call("get_obstacle_records").append({"node": delayed_stroller_root, "chunk": world, "lane": -1, "kind": "rolling_stroller"})
	var stroller_wait_x := delayed_stroller_root.position.x
	world.call("advance", 0.50, 0.0, 0.0)
	if bool(delayed_stroller_root.get_meta("crossing_started")) or absf(delayed_stroller_root.position.x - stroller_wait_x) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: stroller crossing began too early and vanished before entering view")
		quit(1)
		return
	delayed_stroller_root.position.z = -22.0
	world.call("advance", 0.10, 0.0, 0.0)
	if not bool(delayed_stroller_root.get_meta("crossing_started")) or absf(delayed_stroller_root.position.x - stroller_wait_x) < 0.10:
		push_error("RUNNER_SMOKE_FAILED: stroller did not start rolling when its chunk entered the camera area")
		quit(1)
		return
	delayed_stroller_root.queue_free()

	var first_building := (chunks[0] as Node3D).find_child("BuildingFacade_Left", true, false) as MeshInstance3D
	var first_building_material := first_building.material_override as StandardMaterial3D if first_building != null else null
	if first_building_material == null or first_building_material.albedo_texture == null or first_building_material.albedo_texture.get_width() < 512:
		push_error("RUNNER_SMOKE_FAILED: left-side building facade is still untextured or low-resolution")
		quit(1)
		return
	var building_image := first_building_material.albedo_texture.get_image()
	var graffiti_dark_batch := (chunks[0] as Node3D).find_child("GraffitiDarkBatch", true, false) as MultiMeshInstance3D
	var graffiti_red_batch := (chunks[0] as Node3D).find_child("GraffitiRedBatch", true, false) as MultiMeshInstance3D
	var graffiti_ochre_batch := (chunks[0] as Node3D).find_child("GraffitiOchreBatch", true, false) as MultiMeshInstance3D
	if graffiti_dark_batch == null or graffiti_red_batch == null or graffiti_ochre_batch == null:
		push_error("RUNNER_SMOKE_FAILED: facade graffiti was not batched by its three materials")
		quit(1)
		return
	var graffiti_instance_total := graffiti_dark_batch.multimesh.instance_count + graffiti_red_batch.multimesh.instance_count + graffiti_ochre_batch.multimesh.instance_count
	for graffiti_batch in [graffiti_dark_batch, graffiti_red_batch, graffiti_ochre_batch]:
		if graffiti_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or absf(graffiti_batch.visibility_range_end - 92.0) > 0.1 or graffiti_batch.visibility_range_end_margin < 7.9 or graffiti_batch.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			push_error("RUNNER_SMOKE_FAILED: facade graffiti batch lacks lightweight mobile distance LOD")
			quit(1)
			return
	if graffiti_instance_total < 28:
		push_error("RUNNER_SMOKE_FAILED: batched graffiti lost one or more strokes/speck details")
		quit(1)
		return
	var facade_darkest := 1.0
	var facade_lightest := 0.0
	for sample_y in range(0, building_image.get_height(), 40):
		for sample_x in range(0, building_image.get_width(), 40):
			var facade_luma := building_image.get_pixel(sample_x, sample_y).r
			facade_darkest = minf(facade_darkest, facade_luma)
			facade_lightest = maxf(facade_lightest, facade_luma)
	if facade_lightest - facade_darkest < 0.20:
		push_error("RUNNER_SMOKE_FAILED: house façade texture lacks visible contrast")
		quit(1)
		return
	var sidewalk_bench := (chunks[0] as Node3D).find_child("StreetBench_Left", true, false) as Node3D
	var bench_model := sidewalk_bench.find_child("BenchModel", true, false) as Node3D if sidewalk_bench != null else null
	var authored_sidewalk_bench := bench_model.find_child("BlenderModeledStreetBench", true, false) as Node3D if bench_model != null else null
	var sidewalk_bench_meshes := authored_sidewalk_bench.find_children("*", "MeshInstance3D", true, false) if authored_sidewalk_bench != null else []
	if bench_model == null or authored_sidewalk_bench == null or sidewalk_bench_meshes.size() < 20 or absf(absf(bench_model.rotation.y) - PI * 0.5) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: Blender-modeled sidewalk bench is missing detailed geometry or street alignment")
		quit(1)
		return
	var right_sidewalk_bench := (chunks[0] as Node3D).find_child("StreetBench_Right", true, false) as Node3D
	var right_bench_model := right_sidewalk_bench.find_child("BenchModel", true, false) as Node3D if right_sidewalk_bench != null else null
	var left_facade := (chunks[0] as Node3D).find_child("BuildingFacade_Left", true, false) as MeshInstance3D
	var right_facade := (chunks[0] as Node3D).find_child("BuildingFacade_Right", true, false) as MeshInstance3D
	var left_sidewalk := (chunks[0] as Node3D).find_child("Sidewalk_Left", true, false) as MeshInstance3D
	var right_sidewalk := (chunks[0] as Node3D).find_child("Sidewalk_Right", true, false) as MeshInstance3D
	if right_facade != null:
		push_error("RUNNER_SMOKE_FAILED: right-side building facade was not removed")
		quit(1)
		return
	if right_sidewalk == null or right_bench_model == null:
		push_error("RUNNER_SMOKE_FAILED: open right sidewalk or street furniture is missing")
		quit(1)
		return
	if left_facade == null or left_sidewalk == null or sidewalk_bench == null:
		push_error("RUNNER_SMOKE_FAILED: left facade, sidewalk or bench geometry is missing")
		quit(1)
		return
	var facade_bounds := left_facade.get_aabb()
	var sidewalk_box := left_sidewalk.mesh as BoxMesh
	var sidewalk_outer_edge := absf(left_sidewalk.global_position.x) + left_sidewalk.global_basis.get_scale().x * sidewalk_box.size.x * 0.5
	var facade_inner_edge := absf(left_facade.global_position.x) - left_facade.global_basis.get_scale().x * facade_bounds.size.x * 0.5
	if facade_inner_edge < sidewalk_outer_edge - 0.04:
		push_error("RUNNER_SMOKE_FAILED: left building wall overlaps the sidewalk surface")
		quit(1)
		return
	if absf((facade_inner_edge - absf(sidewalk_bench.global_position.x)) - 0.33) > 0.06 or absf(sidewalk_bench.global_position.x) + 0.20 > sidewalk_outer_edge:
		push_error("RUNNER_SMOKE_FAILED: left sidewalk bench is not flush to the building and within the pavement")
		quit(1)
		return

	var left_shop_entrance := (chunks[0] as Node3D).find_child("ShopEntrance_Left", true, false) as Node3D
	var shop_label := left_shop_entrance.find_child("ShopName", true, false) as Label3D if left_shop_entrance != null else null
	var shop_door := left_shop_entrance.find_child("ShopDoorLeaf", true, false) as MeshInstance3D if left_shop_entrance != null else null
	if shop_label == null or shop_label.text != "КИСЛОЕ И МЕРЗКОЕ" or shop_door == null:
		push_error("RUNNER_SMOKE_FAILED: left shop entrance or its Cyrillic sign is missing")
		quit(1)
		return
	var facade_x := float(left_shop_entrance.get_parent().get_meta("building_inner_left_x"))
	if absf(absf(left_shop_entrance.rotation.y) - PI * 0.5) > 0.02 or absf(left_shop_entrance.scale.z - 0.68) > 0.01:
		push_error("RUNNER_SMOKE_FAILED: left shop entrance is not attached to the side façade")
		quit(1)
		return
	for mesh_instance in left_shop_entrance.find_children("*", "MeshInstance3D", true, false):
		var local_bounds: AABB = mesh_instance.get_aabb()
		var bounds_end := local_bounds.position + local_bounds.size
		var local_corners := [
			Vector3(local_bounds.position.x, local_bounds.position.y, local_bounds.position.z),
			Vector3(bounds_end.x, local_bounds.position.y, local_bounds.position.z),
			Vector3(local_bounds.position.x, bounds_end.y, local_bounds.position.z),
			Vector3(bounds_end.x, bounds_end.y, local_bounds.position.z),
			Vector3(local_bounds.position.x, local_bounds.position.y, bounds_end.z),
			Vector3(bounds_end.x, local_bounds.position.y, bounds_end.z),
			Vector3(local_bounds.position.x, bounds_end.y, bounds_end.z),
			Vector3(bounds_end.x, bounds_end.y, bounds_end.z)
		]
		for local_corner in local_corners:
			var world_x: float = (mesh_instance.global_transform * local_corner).x
			var intrusion_toward_sidewalk := (world_x - facade_x)
			if intrusion_toward_sidewalk > 0.02:
				push_error("RUNNER_SMOKE_FAILED: left shop entrance geometry protrudes into the sidewalk")
				quit(1)
				return
	if (chunks[0] as Node3D).find_child("ShopEntrance_Right", true, false) != null:
		push_error("RUNNER_SMOKE_FAILED: removed right-hand building still spawns a shop entrance")
		quit(1)
		return

	# Front and side elevation windows keep their full material/detail count while
	# using one MultiMesh draw each and retaining the original shadow casting.
	var facade_frame_batch := (chunks[0] as Node3D).find_child("FacadeWindowFrameBatch", true, false) as MultiMeshInstance3D
	var facade_glass_batch := (chunks[0] as Node3D).find_child("FacadeWindowGlassBatch", true, false) as MultiMeshInstance3D
	var facade_trim_batch := (chunks[0] as Node3D).find_child("FacadeWindowTrimBatch", true, false) as MultiMeshInstance3D
	if facade_frame_batch == null or facade_glass_batch == null or facade_trim_batch == null:
		push_error("RUNNER_SMOKE_FAILED: facade window details are not batched by material")
		quit(1)
		return
	if facade_frame_batch.multimesh.instance_count < 16 or facade_glass_batch.multimesh.instance_count < 16 or facade_trim_batch.multimesh.instance_count < 25:
		push_error("RUNNER_SMOKE_FAILED: batched facade lost window frames, glass panes or trim pieces")
		quit(1)
		return
	for facade_batch in [facade_frame_batch, facade_glass_batch, facade_trim_batch]:
		if facade_batch.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or absf(facade_batch.visibility_range_end - 92.0) > 0.1 or facade_batch.visibility_range_end_margin < 7.9 or facade_batch.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			push_error("RUNNER_SMOKE_FAILED: facade window batch lost real shadows or mobile distance HLOD")
			quit(1)
			return

	for surface_material in [
		world.get("asphalt") as StandardMaterial3D,
		world.get("sidewalk") as StandardMaterial3D,
		world.get("pavers") as StandardMaterial3D,
		world.get("plaza_surface") as StandardMaterial3D,
		world.get("skatepark_surface") as StandardMaterial3D,
		world.get("concrete") as StandardMaterial3D,
		world.get("brick") as StandardMaterial3D
	]:
		if surface_material == null or surface_material.roughness_texture == null or not surface_material.normal_enabled or surface_material.normal_texture == null or surface_material.heightmap_texture == null or surface_material.heightmap_enabled or surface_material.uv1_scale.x <= 0.0 or surface_material.uv1_scale.y <= 0.0 or surface_material.uv1_scale.z <= 0.0:
			push_error("RUNNER_SMOKE_FAILED: a street material is missing PBR maps, has invalid UV scale, or has parallax enabled on a large surface")
			quit(1)
			return

	for wall_record in world.call("get_obstacle_records"):
		if str(wall_record.get("kind", "")) == "wall":
			push_error("RUNNER_SMOKE_FAILED: a freestanding wall hazard is still being generated on the pedestrian pavement")
			quit(1)
			return

	var directional_lights := instance.find_children("*", "DirectionalLight3D", true, false)
	if directional_lights.is_empty() or not (directional_lights[0] as DirectionalLight3D).shadow_enabled:
		push_error("RUNNER_SMOKE_FAILED: directional shadows are disabled")
		quit(1)
		return
	var runner_sun := directional_lights[0] as DirectionalLight3D
	if runner_sun.directional_shadow_mode != DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS or not runner_sun.directional_shadow_blend_splits or runner_sun.directional_shadow_pancake_size > 10.0 or runner_sun.shadow_normal_bias > 1.2:
		push_error("RUNNER_SMOKE_FAILED: directional shadows still use the single-map setup or unstable bias settings")
		quit(1)
		return

	# The district panel must run along the side façade and stay out of the
	# sidewalk's walking width, rather than spanning it crosswise.
	var first_chunk_for_landmark := chunks[0] as Node3D
	var facade_landmark := first_chunk_for_landmark.find_child("Landmark_LeftFacade", true, false) as Node3D
	var landmark_panel := facade_landmark.find_child("LandmarkWallPanel", true, false) as MeshInstance3D if facade_landmark != null else null
	var landmark_box := landmark_panel.mesh as BoxMesh if landmark_panel != null else null
	if facade_landmark == null or landmark_box == null or absf(facade_landmark.rotation.y + PI * 0.5) > 0.02 or landmark_box.size.z > 0.35 or landmark_box.size.x < 3.5:
		push_error("RUNNER_SMOKE_FAILED: district landmark wall still blocks the left sidewalk instead of following the side façade")
		quit(1)
		return

	# Verify small fixed props and moving pedestrians/strollers use real
	# shadow-casting meshes rather than transparent ground patches.
	var first_chunk := chunks[0] as Node3D
	if first_chunk.find_child("BuildingFacade_Right", true, false) != null:
		push_error("RUNNER_SMOKE_FAILED: right-hand building facade is still generated")
		quit(1)
		return
	for static_name in ["StreetBench_Left", "StreetBins_*", "StreetLitter_*_00", "StreetLamp_*_00"]:
		var static_prop := first_chunk.find_child(static_name, true, false)
		if static_prop == null:
			push_error("RUNNER_SMOKE_FAILED: expected sidewalk prop is missing: " + static_name)
			quit(1)
			return
		for prop_mesh in static_prop.find_children("*", "MeshInstance3D", true, false):
			if (prop_mesh as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				push_error("RUNNER_SMOKE_FAILED: a static prop mesh does not cast a real shadow: " + static_name)
				quit(1)
				return

	var shadow_probe_parent := Node3D.new()
	world.add_child(shadow_probe_parent)
	for probe_kind in ["bin", "cone", "debris", "bench", "rail", "ramp", "barrier", "jump", "pedestrian", "rolling_stroller"]:
		var probe_holder := Node3D.new()
		shadow_probe_parent.add_child(probe_holder)
		world.call("_add_obstacle", probe_holder, 1, -2.0, probe_kind)
		var probe_root := probe_holder.get_child(0) as Node3D
		if probe_kind == "barrier" and probe_root.find_child("BlenderRoadBarrier", true, false) == null:
			push_error("RUNNER_SMOKE_FAILED: road barrier is not using the Blender model")
			quit(1)
			return
		if probe_kind == "cone" and probe_root.find_child("BlenderTrafficCone", true, false) == null:
			push_error("RUNNER_SMOKE_FAILED: traffic cone is not using the Blender model")
			quit(1)
			return
		if probe_kind == "jump" and probe_root.find_child("BlenderJumpBox", true, false) == null:
			push_error("RUNNER_SMOKE_FAILED: jump box is not using the textured skatepark GLB")
			quit(1)
			return
		if probe_kind == "rolling_stroller":
			var stroller_area := probe_root.get_node_or_null("FallPivot/StrollerContactArea") as Area3D
			if stroller_area == null or stroller_area.get_node_or_null("CollisionShape3D") == null or stroller_area.collision_mask != 2:
				push_error("RUNNER_SMOKE_FAILED: stroller has no player-contact Area3D")
				quit(1)
				return
		elif probe_kind not in ["pedestrian", "ramp"] and probe_root.get_node_or_null("VisualBoundsCollision/CollisionShape3D") == null:
			push_error("RUNNER_SMOKE_FAILED: fixed obstacle lacks a fitted collision shape: " + probe_kind)
			quit(1)
			return
		if probe_kind == "rail":
			var exact_collision_body := probe_root.get_node_or_null("VisualBoundsCollision") as StaticBody3D
			var exact_shapes := exact_collision_body.find_children("*", "CollisionShape3D", true, false) if exact_collision_body != null else []
			if exact_collision_body == null or str(exact_collision_body.get_meta("collision_mode", "")) != "per_mesh_convex" or exact_shapes.size() < 3:
				push_error("RUNNER_SMOKE_FAILED: ramp/rail still uses one coarse bounding-box collision: " + probe_kind)
				quit(1)
				return
			for exact_shape_node in exact_shapes:
				if not (exact_shape_node as CollisionShape3D).shape is ConvexPolygonShape3D:
					push_error("RUNNER_SMOKE_FAILED: ramp/rail component is not using its transformed convex collision: " + probe_kind)
					quit(1)
					return
		for probe_mesh in probe_holder.find_children("*", "MeshInstance3D", true, false):
			if (probe_mesh as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				push_error("RUNNER_SMOKE_FAILED: obstacle mesh lost real shadow casting: " + probe_kind)
				quit(1)
				return
		for probe_batch in probe_holder.find_children("*", "MultiMeshInstance3D", true, false):
			if (probe_batch as MultiMeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				push_error("RUNNER_SMOKE_FAILED: batched prop mesh lost real shadow casting: " + probe_kind)
				quit(1)
				return
	world.call("_remove_chunk_records", shadow_probe_parent)
	shadow_probe_parent.queue_free()

	# The fallen bin's body axis must point across X, not along the road's Z direction.
	var bin_test_parent := Node3D.new()
	world.add_child(bin_test_parent)
	world.call("_add_obstacle", bin_test_parent, 1, -1.0, "bin")
	var bin_test_root := bin_test_parent.get_child(0) as Node3D
	var fallen_bin := bin_test_root.get_node_or_null("FallenBinAcrossRoad") as Node3D
	if fallen_bin == null or absf(absf((fallen_bin.global_transform.basis * Vector3.UP).normalized().dot(Vector3.RIGHT)) - 1.0) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: fallen waste bin is not lying across the street")
		quit(1)
		return
	bin_test_root.set_meta("resolved", true)
	bin_test_parent.queue_free()

	var road_concrete := world.get("concrete") as StandardMaterial3D
	var road_sidewalk := world.get("sidewalk") as StandardMaterial3D
	var road_pavers := world.get("pavers") as StandardMaterial3D
	var road_plaza := world.get("plaza_surface") as StandardMaterial3D
	var road_skatepark := world.get("skatepark_surface") as StandardMaterial3D
	var visible_surface_materials: Array[StandardMaterial3D] = [road_concrete, road_sidewalk, road_pavers, road_plaza, road_skatepark]
	for surface_material in visible_surface_materials:
		if surface_material == null or surface_material.albedo_texture == null or surface_material.albedo_texture.get_width() < 384:
			push_error("RUNNER_SMOKE_FAILED: a live road/sidewalk surface is missing its high-resolution texture")
			quit(1)
			return
		if surface_material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC or not surface_material.albedo_texture.get_image().has_mipmaps():
			push_error("RUNNER_SMOKE_FAILED: road/sidewalk texture is missing mipmapped anisotropic filtering")
			quit(1)
			return
	var concrete_image := road_concrete.albedo_texture.get_image()
	var darkest_sample := 1.0
	var lightest_sample := 0.0
	for sample_y in range(0, concrete_image.get_height(), 48):
		for sample_x in range(0, concrete_image.get_width(), 48):
			var luminance := concrete_image.get_pixel(sample_x, sample_y).r
			darkest_sample = minf(darkest_sample, luminance)
			lightest_sample = maxf(lightest_sample, luminance)
	if lightest_sample - darkest_sample < 0.34:
		push_error("RUNNER_SMOKE_FAILED: road texture contrast is too weak to read on the pavement")
		quit(1)
		return
	var first_road_chunk := chunks[0] as Node3D
	var road_detail_group := first_road_chunk.find_child("RoadSurfaceDetails", true, false) as Node3D
	var road_detail_batch_at_material := road_detail_group.get_node_or_null("RoadJointBatch") as MultiMeshInstance3D if road_detail_group != null else null
	if road_detail_group == null or road_detail_batch_at_material == null or road_detail_batch_at_material.multimesh == null or road_detail_batch_at_material.multimesh.instance_count < 12:
		push_error("RUNNER_SMOKE_FAILED: road surface lacks batched tile joints and repair patches")
		quit(1)
		return
	for obstacle_record in obstacle_records:
		if str(obstacle_record.get("kind", "")) in ["pit_jump", "pothole"]:
			push_error("RUNNER_SMOKE_FAILED: old pit or pothole hazard is still present")
			quit(1)
			return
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
		push_error("RUNNER_SMOKE_FAILED: first stair event is not scheduled at 20000 points")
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


	# A completed air trick must release the landing gate and restore lane input.
	instance.call("_request_jump")
	instance.call("_request_trick")
	for landing_frame in range(90):
		instance.call("_update_jump_motion", 1.0 / 60.0)
		instance.call("_update_trick", 1.0 / 60.0)
		if not bool(instance.get("jump_active")) and not bool(instance.get("trick_active")):
			break
	instance.call("_update_skater_animation", 1.0 / 60.0)
	if bool(instance.get("jump_active")) or bool(instance.get("trick_active")) or bool(skater.get("runner_trick_catch_locked")):
		push_error("RUNNER_SMOKE_FAILED: trick landing left the skater or controls locked")
		quit(1)
		return
	var lane_before_post_trick_input := int(instance.get("lane_index"))
	instance.call("_move_lane", 1)
	if int(instance.get("lane_index")) == lane_before_post_trick_input:
		push_error("RUNNER_SMOKE_FAILED: lane input was not accepted after a completed trick landing")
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
	if float(instance.get("jump_clock")) >= 0.0 or float(instance.get("jump_height")) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: Ollie did not begin with a grounded preload")
		quit(1)
		return
	instance.call("_process", 0.31)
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
		var initial_kind := str(record.get("kind", ""))
		# Moving sidewalk crossings clear the opening lanes before they can
		# reach the player; they are ambient traffic, not fixed lane obstacles.
		if initial_kind in ["super_jump", "pedestrian", "rolling_stroller"]:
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
	skater.set("runner_grounded", true)
	skater.set("runner_crouch", 0.0)
	skater.set("pushing_requested", false)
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
	if right_foot_pose.y > right_foot_rest.y - 0.04 or right_foot_pose.z < right_foot_rest.z + 0.06:
		push_error("RUNNER_SMOKE_FAILED: regular-stance rear/right push foot does not reach down and behind the deck")
		quit(1)
		return
	if left_foot_pose.distance_to(left_foot_rest) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: regular-stance front/left support foot is not planted")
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
	var stair_assist := staircase.get_node_or_null("StairAssistRamp") as Node3D
	var stair_assist_meshes := stair_assist.find_children("*", "MeshInstance3D", true, false) if stair_assist != null else []
	if stair_assist == null or stair_assist.get_node_or_null("RideableRampSurface") != null or stair_assist_meshes.size() < 6:
		push_error("RUNNER_SMOKE_FAILED: stair assist ramp no longer uses the original raised kicker geometry")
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
	var stair_physics := staircase.get_node_or_null("StairPhysicsCollision") as StaticBody3D
	var stair_physics_shapes := stair_physics.find_children("*", "CollisionShape3D", true, false) if stair_physics != null else []
	if stair_physics == null or str(stair_physics.get_meta("collision_mode", "")) != "per_step_boxes" or stair_physics_shapes.size() < 15 or int(stair_physics.get_meta("shape_count", 0)) != stair_physics_shapes.size():
		push_error("RUNNER_SMOKE_FAILED: descending staircase has no individual tread/riser/retaining-wall collision shapes")
		quit(1)
		return
	var first_visible_tread := staircase.find_child("StairTread_00", true, false) as MeshInstance3D
	var first_tread_collision := stair_physics.get_node_or_null("CollisionShape3D_Tread_00") as CollisionShape3D
	var first_tread_box := first_visible_tread.mesh as BoxMesh if first_visible_tread != null else null
	var first_collision_box := first_tread_collision.shape as BoxShape3D if first_tread_collision != null else null
	if first_tread_box == null or first_collision_box == null or first_tread_collision.position.distance_to(first_visible_tread.position) > 0.001 or first_collision_box.size.distance_to(first_tread_box.size) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: first stair tread collision does not exactly match its visible mesh")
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

	if str(staircase_world.get("next_traversal_kind")) != "stairs":
		push_error("RUNNER_SMOKE_FAILED: staircase event did not schedule another staircase as the next special feature")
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
	var expected_stair_flight := float(instance.call("_get_super_jump_flight_duration"))
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "stairs" or absf(float(instance.get("active_jump_duration")) - expected_stair_flight) > 0.001 or absf(float(instance.get("active_jump_height")) - 0.94) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: stair Ollie duration is not calibrated to the staircase run and current speed")
		quit(1)
		return
	# At top speed, the flight plus grounded preload must cover only the stair run.
	instance.set("scroll_speed", 13.6)
	var fast_stair_flight := float(instance.call("_get_super_jump_flight_duration"))
	var expected_stair_traverse := float(staircase_world.call("get_stair_jump_traverse_distance"))
	if fast_stair_flight >= expected_stair_flight or absf((fast_stair_flight + 0.12) * 13.6 - expected_stair_traverse) > 0.03:
		push_error("RUNNER_SMOKE_FAILED: high-speed stair Ollie overshoots the staircase run")
		quit(1)
		return
	instance.set("scroll_speed", 8.8)
	if not bool(staircase_world.call("begin_super_jump_descent", stair_trigger)):
		push_error("RUNNER_SMOKE_FAILED: valid super ollie did not enter the stair descent")
		quit(1)
		return
	# Airborne stair Ollie holds the upper-road baseline until the last tread.
	var saved_stair_root_position := staircase.global_position
	var stair_sample_position := saved_stair_root_position
	stair_sample_position.z = -(entry_edge_z - stair_run_length * 0.5)
	staircase.global_position = stair_sample_position
	var stair_upper_ground := float(staircase_world.call("get_player_ground_height"))
	var stair_ground_mid := float(staircase_world.call("get_super_jump_ground_height", true))
	var stair_ground_without_hold := float(staircase_world.call("get_super_jump_ground_height", false))
	if absf(stair_ground_mid - stair_upper_ground) > 0.02 or stair_ground_without_hold > stair_upper_ground - 0.70:
		push_error("RUNNER_SMOKE_FAILED: airborne stair Ollie was pulled down while still above the steps")
		quit(1)
		return
	var stair_runout := expected_stair_traverse - stair_run_length
	stair_sample_position = saved_stair_root_position
	stair_sample_position.z = -(entry_edge_z - stair_run_length - stair_runout * 0.5)
	staircase.global_position = stair_sample_position
	var stair_ground_runout_mid := float(staircase_world.call("get_super_jump_ground_height", true))
	if stair_ground_runout_mid > stair_upper_ground - 0.70 or stair_ground_runout_mid < stair_upper_ground - 1.08:
		push_error("RUNNER_SMOKE_FAILED: stair landing height did not blend down after the final tread")
		quit(1)
		return
	staircase.global_position = saved_stair_root_position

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
	instance.call("_check_obstacles")
	if not bool(instance.get("jump_active")) or str(instance.get("active_traversal_kind")) != "stairs" or absf(float(instance.get("active_jump_height")) - 0.94) > 0.001 or absf(float(instance.get("active_jump_duration")) - expected_stair_flight) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: staircase kicker did not launch the speed-calibrated regular-height Ollie")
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
	var aligned_second_lane_x := float(staircase_world.get("LANE_X")[second_assist_lane])
	var lowered_ground_y := float(staircase_world.call("get_player_ground_height"))
	instance.set("lane_position", aligned_second_lane_x)
	instance.set("ground_height_offset", lowered_ground_y)
	skater.global_position = Vector3(aligned_second_lane_x, lowered_ground_y, 0.0)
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
	var first_lane_yaw := float(instance.get("lane_turn_yaw"))
	if first_lane_midpoint >= 0.0 or first_lane_midpoint <= -2.71 or first_lane_lean >= -0.20 or absf(first_lane_yaw) < deg_to_rad(30.0) or absf(first_lane_yaw) > deg_to_rad(36.0):
		push_error("RUNNER_SMOKE_FAILED: lane change did not interpolate smoothly with a leftward counter-lean")
		quit(1)
		return
	instance.call("_move_lane", 1)
	if int(instance.get("lane_index")) != 1:
		push_error("RUNNER_SMOKE_FAILED: one gesture should move exactly one lane")
		quit(1)
		return
	if absf(float(instance.get("lane_position")) - first_lane_midpoint) > 0.001 or absf(float(instance.get("lane_turn_yaw")) - first_lane_yaw) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: reversing a lane change snapped the skater position or yaw")
		quit(1)
		return
	instance.call("_update_lane", 0.24)
	if float(instance.get("lane_position")) <= first_lane_midpoint or float(instance.get("lane_bank")) <= 0.20:
		push_error("RUNNER_SMOKE_FAILED: rightward lane transition did not ease in with the opposite lean")
		quit(1)
		return
	if instance.has_method("_request_slide") or instance.has_method("_release_slide"):
		push_error("RUNNER_SMOKE_FAILED: removed crouch/LOW SIGN controls are still available")
		quit(1)
		return
	instance.call("_request_jump")
	if not bool(instance.get("jump_active")):
		push_error("RUNNER_SMOKE_FAILED: ollie input failed")
		quit(1)
		return
	if float(instance.get("jump_clock")) >= 0.0:
		push_error("RUNNER_SMOKE_FAILED: Ollie did not enter grounded preload")
		quit(1)
		return
	instance.call("_request_trick", 1)
	if not bool(instance.get("trick_active")) or absf(float(instance.get("trick_clock"))) > 0.001 or absf(float(instance.get("current_trick_duration")) - 0.72) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: early trick input was lost during Ollie preload")
		quit(1)
		return
	instance.call("_update_trick", 0.04)
	if absf(float(instance.get("trick_clock"))) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: board rotation started before the tail pop")
		quit(1)
		return
	instance.call("_process", 0.20)
	if float(instance.get("jump_clock")) < 0.045 or float(instance.get("jump_height")) <= 0.0:
		push_error("RUNNER_SMOKE_FAILED: tricks became available before the tail pop / airtime")
		quit(1)
		return
	instance.set("trick_active", false)
	skater.set("trick_active", false)
	instance.call("_request_trick", 1)
	var expected_remaining_trick_time := float(instance.get("active_jump_duration")) - float(instance.get("jump_clock"))
	if absf(float(instance.get("current_trick_duration")) - expected_remaining_trick_time) > 0.001:
		push_error("RUNNER_SMOKE_FAILED: mid-air trick duration was not clamped to remaining airtime")
		quit(1)
		return
	# A standalone 360 Ollie rotates the deck around yaw without flip or shove.
	skater.set("trick_flip", 0.0)
	skater.set("trick_shove", 0.0)
	skater.set("trick_spin", 2.0)
	skater.set("steering_yaw", 0.0)
	var spin_half: Quaternion = skater.call("_get_runner_trick_board_rotation", 0.40)
	var spin_end: Quaternion = skater.call("_get_runner_trick_board_rotation", 1.0)
	if absf(spin_half.dot(Quaternion(Vector3.UP, PI))) < 0.999 or absf(spin_end.dot(Quaternion.IDENTITY)) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: 360 Ollie did not complete one full yaw rotation")
		quit(1)
		return
	# The rider's root must rotate with the deck during 180/360 body-spin tricks,
	# then finish at the same catch orientation without a last-frame snap.
	var trick_visual := skater.get("skater_visual") as Node3D
	var base_stance_yaw: float = float(skater.get_script().get_script_constant_map().get("SKATE_STANCE_YAW", 0.488692))
	if trick_visual == null:
		push_error("RUNNER_SMOKE_FAILED: skater visual missing for body-spin validation")
		quit(1)
		return
	skater.call("begin_runner_trick_pose")
	skater.set("trick_active", true)
	skater.set("trick_duration", 1.0)
	skater.set("trick_clock", 0.40)
	skater.set("trick_spin", 1.0)
	skater.call("_apply_air_trick_pose")
	var backside_mid_yaw := wrapf(base_stance_yaw + PI * 0.5, -PI, PI)
	if absf(wrapf(trick_visual.rotation.y - backside_mid_yaw, -PI, PI)) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: backside 180 rider body did not rotate continuously with the board")
		quit(1)
		return
	skater.set("trick_clock", 1.0)
	skater.call("_apply_air_trick_pose")
	skater.call("finish_runner_trick")
	var backside_end_yaw := wrapf(base_stance_yaw + PI, -PI, PI)
	if absf(wrapf(trick_visual.rotation.y - backside_end_yaw, -PI, PI)) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: backside 180 rider body did not finish at the completed half-turn")
		quit(1)
		return
	# Start the next trick from the current fakie-facing orientation.
	skater.call("begin_runner_trick_pose")
	skater.set("trick_spin", 2.0)
	skater.set("trick_clock", 0.40)
	skater.call("_apply_air_trick_pose")
	if absf(wrapf(trick_visual.rotation.y - base_stance_yaw, -PI, PI)) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: chained 360 Ollie did not rotate from the current fakie orientation")
		quit(1)
		return
	skater.set("trick_clock", 1.0)
	skater.call("_apply_air_trick_pose")
	skater.call("finish_runner_trick")
	if absf(wrapf(trick_visual.rotation.y - backside_end_yaw, -PI, PI)) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: chained 360 Ollie did not return to its fakie starting orientation")
		quit(1)
		return
	skater.call("cancel_runner_trick_pose")
	skater.set("trick_active", false)
	skater.set("trick_spin", 0.0)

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
	_attach_test_rail_visual(fake_rail)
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
	_attach_test_rail_visual(high_rail)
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
	_attach_test_rail_visual(low_rail)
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

	# The final screen must not appear at impact; after two seconds the SESSION
	# WIPED panel and both actions become visible in the same frame.
	instance.set("lives", 1)
	instance.set("invulnerability_timer", 0.0)
	instance.call("_hit_obstacle", "SMOKE TEST WIPEOUT")
	var game_over_panel := instance.get("game_over_overlay") as Control
	if str(instance.get("game_state")) != "CRASH_SEQUENCE" or game_over_panel == null or game_over_panel.visible or instance.get("wipeout_layer") != null or not bool(skater.get("bailed_state")):
		push_error("RUNNER_SMOKE_FAILED: final life did not start the fall without an early text-only overlay")
		quit(1)
		return
	await create_timer(1.72).timeout
	if str(instance.get("game_state")) != "CRASH_SEQUENCE" or game_over_panel.visible:
		push_error("RUNNER_SMOKE_FAILED: SESSION WIPED appeared before the two-second crash beat ended")
		quit(1)
		return
	await create_timer(0.42).timeout
	if str(instance.get("game_state")) != "GAME_OVER" or not game_over_panel.visible:
		push_error("RUNNER_SMOKE_FAILED: SESSION WIPED panel did not appear after the crash delay")
		quit(1)
		return
	var game_over_buttons := game_over_panel.find_children("*", "Button", true, false)
	var restart_button_found := false
	var menu_button_found := false
	for button_value in game_over_buttons:
		var button := button_value as Button
		restart_button_found = restart_button_found or button.text == "RESTART"
		menu_button_found = menu_button_found or button.text == "MAIN MENU"
	if game_over_buttons.size() != 2 or not restart_button_found or not menu_button_found:
		push_error("RUNNER_SMOKE_FAILED: restart and main-menu buttons did not appear with SESSION WIPED")
		quit(1)
		return
	var skateboard := skater.get("board") as Node3D
	var skateboard_spin := skater.get("board_spin") as Node3D
	if skateboard == null or skateboard_spin == null:
		push_error("RUNNER_SMOKE_FAILED: skateboard or its independent rotation pivot is missing")
		quit(1)
		return
	if absf(skateboard.rotation.y - PI * 0.5) > 0.02 or skateboard_spin.rotation.length() > 0.02:
		push_error("RUNNER_SMOKE_FAILED: skateboard pivot does not preserve the X-longitudinal axis mapping")
		quit(1)
		return
	if skateboard.visible:
		push_error("RUNNER_SMOKE_FAILED: final wipeout did not hide the attached skateboard before restart")
		quit(1)
		return
	instance.call("_start_run")
	if not skateboard.visible or skateboard.get_parent() != skater or bool(skater.get("bailed_state")):
		push_error("RUNNER_SMOKE_FAILED: restarting after game over did not restore the skateboard and rider state")
		quit(1)
		return
	# Repeat start-up several times; a restart must never alternate between
	# a grounded board and a rider suspended above the street.
	for restart_iteration in range(4):
		instance.call("_start_run")
		await process_frame
		var restart_board_y := float(skateboard.position.y)
		var restart_rider_y := float((skater.get("skater_visual") as Node3D).position.y)
		if absf(float(skater.global_position.y)) > 0.02 or absf(float(instance.get("ground_height_offset"))) > 0.02 or absf(float(world.call("get_super_jump_ground_height"))) > 0.02 or absf(restart_board_y - 0.16) > 0.01 or absf(restart_rider_y - 0.205) > 0.02:
			push_error("RUNNER_SMOKE_FAILED: repeated restart %d left the skater or board floating" % restart_iteration)
			quit(1)
			return
	var restart_simulator := skater.get("ragdoll_simulator") as PhysicalBoneSimulator3D
	if restart_simulator != null or bool(skater.get("ragdoll_ready")):
		push_error("RUNNER_SMOKE_FAILED: game restart left an active ragdoll simulator attached to the skater")
		quit(1)
		return
	var skater_model := instance.get("skater_visual") as Node3D
	if skater_model == null or not skater_model.visible or skater_model.get_parent() != skater:
		push_error("RUNNER_SMOKE_FAILED: restarted skater model did not return to its rider root")
		quit(1)
		return
	if absf(skater.position.y) > 0.02 or absf(skateboard.position.y - 0.16) > 0.01 or absf(skater_model.position.y - 0.205) > 0.02 or absf(skater_model.rotation.y - 0.488692) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: restart did not restore the board on the ground and the rider's normal stance")
		quit(1)
		return
	# A ramp should be angled, wide enough to ride onto, and trigger the
	# approach Ollie while the obstacle is still in front of the rider.
	var ramp_test_parent := Node3D.new()
	world.add_child(ramp_test_parent)
	world.call("_add_obstacle", ramp_test_parent, 1, -1.5, "ramp")
	var ramp_test_node := ramp_test_parent.get_child(0) as Node3D
	if absf(ramp_test_node.rotation.y) < deg_to_rad(10.0) or float(ramp_test_node.get_meta("approach_trigger_range", 0.0)) < 2.0:
		push_error("RUNNER_SMOKE_FAILED: ramp lacks a diagonal approach lane or early trigger zone")
		quit(1)
		return
	for obstacle_record in world.call("get_obstacle_records"):
		var old_obstacle := obstacle_record.get("node") as Node3D
		if is_instance_valid(old_obstacle) and old_obstacle != ramp_test_node:
			old_obstacle.set_meta("resolved", true)
	instance.call("_check_obstacles")
	var ramp_wedge := ramp_test_node.find_child("GroundedRampWedge", true, false) as MeshInstance3D
	if ramp_wedge == null or ramp_wedge.mesh == null or not bool(ramp_test_node.get_meta("ramp_grounded", false)) or absf(ramp_test_node.position.y) > 0.01 or float(ramp_test_node.get_meta("approach_trigger_range", 0.0)) < 3.0:
		push_error("RUNNER_SMOKE_FAILED: ramp wedge is missing its road-flush grounded base or early trigger")
		quit(1)
		return
	var ramp_root_inverse := ramp_test_node.global_transform.affine_inverse()
	var ramp_bounds := (ramp_root_inverse * ramp_wedge.global_transform) * ramp_wedge.get_aabb()
	var ramp_body := ramp_test_node.find_child("RampWedgeBody", true, false) as MeshInstance3D
	var body_bounds := (ramp_root_inverse * ramp_body.global_transform) * ramp_body.get_aabb() if ramp_body != null and ramp_body.mesh != null else AABB()
	var ramp_rise := float(ramp_test_node.get_meta("ramp_rise", 0.0))
	var ramp_deck_material := ramp_wedge.mesh.surface_get_material(0) as StandardMaterial3D
	var ramp_deck_arrays := ramp_wedge.mesh.surface_get_arrays(0)
	var ramp_deck_uvs: PackedVector2Array = ramp_deck_arrays[Mesh.ARRAY_TEX_UV] if not ramp_deck_arrays.is_empty() else PackedVector2Array()
	var ramp_deck_indices: PackedInt32Array = ramp_deck_arrays[Mesh.ARRAY_INDEX] if not ramp_deck_arrays.is_empty() else PackedInt32Array()
	if ramp_body == null or absf(body_bounds.position.y + 0.12) > 0.02 or absf(body_bounds.end.y - ramp_rise) > 0.02 or absf(ramp_bounds.position.y) > 0.02 or absf(ramp_bounds.end.y - ramp_rise) > 0.02 or ramp_deck_material == null or ramp_deck_material.albedo_texture == null or ramp_deck_uvs.size() < 4 or ramp_deck_indices.size() < 6:
		push_error("RUNNER_SMOKE_FAILED: ramp's textured ride deck or solid wedge body does not match its grounded profile")
		quit(1)
		return
	if not bool(instance.get("jump_active")) or not bool(instance.get("jump_ballistic")) or str(instance.get("active_traversal_kind")) != "ramp" or float(instance.get("ramp_approach_clock")) <= 0.0 or absf(float(instance.get("active_ramp_yaw")) ) < deg_to_rad(10.0):
		push_error("RUNNER_SMOKE_FAILED: approaching ramp did not initiate a diagonal Ollie before passing through it")
		quit(1)
		return
	instance.call("_request_trick", 1)
	if not bool(instance.get("trick_active")) or str(instance.get("trick_name")).is_empty():
		push_error("RUNNER_SMOKE_FAILED: ramp Ollie did not allow an air trick input")
		quit(1)
		return
	ramp_test_parent.queue_free()
	instance.call("_start_run")

	# A properly timed Ollie clears the child stroller without losing a life.
	var jumpable_stroller := Node3D.new()
	jumpable_stroller.position = Vector3(0.0, 0.0, -0.20)
	instance.add_child(jumpable_stroller)
	var active_records: Array = world.call("get_obstacle_records")
	for old_record in active_records:
		var old_node := old_record.get("node") as Node3D
		if is_instance_valid(old_node):
			old_node.set_meta("resolved", true)
	active_records.append({"node": jumpable_stroller, "chunk": world, "lane": -1, "kind": "rolling_stroller"})
	instance.set("jump_active", true)
	instance.set("jump_height", 0.84)
	jumpable_stroller.set_meta("player_contact", true)
	instance.set("invulnerability_timer", 0.0)
	var lives_before_stroller := int(instance.get("lives"))
	instance.call("_check_obstacles")
	if int(instance.get("lives")) != lives_before_stroller or not bool(jumpable_stroller.get_meta("resolved", false)) or int(instance.get("score")) < 140:
		push_error("RUNNER_SMOKE_FAILED: a high Ollie did not safely clear the baby stroller")
		quit(1)
		return
	jumpable_stroller.queue_free()
	instance.call("_start_run")

	# The board-local contract is X=flip, Y=shove/yaw. Check the
	# completed rotations independently of the humanoid skeleton retarget.
	skater.set("steering_yaw", 0.0)
	skater.set("trick_spin", 0.0)
	skater.set("trick_flip", 1.0)
	skater.set("trick_shove", 0.0)
	var kickflip_rotation: Quaternion = skater.call("_get_runner_trick_board_rotation", 1.0)
	if absf(kickflip_rotation.dot(Quaternion.IDENTITY)) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: kickflip did not complete a full 360-degree roll around board-local X")
		quit(1)
		return
	skater.set("trick_flip", -1.0)
	var heelflip_rotation: Quaternion = skater.call("_get_runner_trick_board_rotation", 1.0)
	if absf(heelflip_rotation.dot(Quaternion.IDENTITY)) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: heelflip did not complete a full reverse roll around board-local X")
		quit(1)
		return
	skater.set("trick_flip", 0.0)
	skater.set("trick_shove", 0.5)
	var shove_rotation: Quaternion = skater.call("_get_runner_trick_board_rotation", 1.0)
	if absf(shove_rotation.dot(Quaternion(Vector3.UP, PI))) < 0.999:
		push_error("RUNNER_SMOKE_FAILED: pop shove-it did not rotate 180 degrees around board-local Y")
		quit(1)
		return
	skater.set("trick_flip", 1.0)
	skater.set("trick_shove", 1.0)
	var tre_mid_phase := 0.55
	var tre_progress := smoothstep(0.15, 0.65, tre_mid_phase)
	var tre_rotation: Quaternion = skater.call("_get_runner_trick_board_rotation", tre_mid_phase)
	var tre_expected := Quaternion(Vector3.UP, TAU * tre_progress) * Quaternion(Vector3.RIGHT, TAU * tre_progress)
	if absf(tre_rotation.dot(tre_expected)) < 0.999 or absf(tre_rotation.dot(Quaternion.IDENTITY)) > 0.98:
		push_error("RUNNER_SMOKE_FAILED: 360 flip did not combine longitudinal X-flip with vertical Y-shove")
		quit(1)
		return
	skater.set("trick_flip", 0.0)
	skater.set("trick_shove", 0.0)

	# A boardslide locks the deck at 90 degrees to the rail. A 50-50 grind
	# keeps the deck parallel; only small roll corrections are allowed.
	skater.set("grinding", true)
	skater.set("current_grind_style", "BOARDSLIDE")
	skater.call("_update_pose", 0.016, true)
	if absf(skateboard_spin.rotation.y - PI * 0.5) > 0.04:
		push_error("RUNNER_SMOKE_FAILED: boardslide did not lock the board at 90 degrees around local Y")
		quit(1)
		return
	skater.set("current_grind_style", "50-50 GRIND")
	skater.call("_update_pose", 0.016, true)
	if absf(skateboard_spin.rotation.y) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: 50-50 grind incorrectly yawed the deck")
		quit(1)
		return
	skater.set("grinding", false)

	await create_timer(0.08).timeout
	var runner_skeleton := skater.get("hero_skeleton") as Skeleton3D
	var runner_bones: Dictionary = skater.get("hero_bones")
	if runner_skeleton == null or not bool(skater.get("using_imported_hero")) or not runner_bones.has("leftupleg"):
		push_error("RUNNER_SMOKE_FAILED: imported rider rig is unavailable for runner animation validation")
		quit(1)
		return
	var left_foot_ik := skater.get("left_foot_ik") as SkeletonIK3D
	var right_foot_ik := skater.get("right_foot_ik") as SkeletonIK3D
	if left_foot_ik == null or right_foot_ik == null or skater.get("left_foot_ik_target") == null or skater.get("right_foot_ik_target") == null:
		push_error("RUNNER_SMOKE_FAILED: runtime two-leg IK targets were not created for deck and ground contacts")
		quit(1)
		return
	var authored_player := skater.get("authored_animation_player") as AnimationPlayer
	if authored_player == null or not bool(skater.get("authored_animation_ready")):
		push_error("RUNNER_SMOKE_FAILED: runner has no connected authored skate AnimationPlayer")
		quit(1)
		return
	# Runner states select real source clips instead of leaving the AnimationPlayer
	# parked on skate-stand while procedural rotations own the entire skeleton.
	skater.set("runner_mode_active", true)
	skater.set("runner_grounded", true)
	skater.set("runner_jump_preload", 0.0)
	skater.set("runner_crouch", 0.0)
	skater.set("runner_trick_catch_locked", false)
	skater.set("trick_active", false)
	skater.set("grinding", false)
	skater.set("pushing_requested", true)
	skater.call("_update_runner_authored_animation_clip")
	if authored_player.current_animation != "drive":
		push_error("RUNNER_SMOKE_FAILED: grounded push state did not select the authored drive clip")
		quit(1)
		return
	skater.set("pushing_requested", false)
	skater.set("runner_jump_preload", 0.65)
	skater.set("runner_crouch", 0.80)
	skater.call("_update_runner_authored_animation_clip")
	if authored_player.current_animation == "crouch":
		push_error("RUNNER_SMOKE_FAILED: runner Ollie preload still selects a crouch animation")
		quit(1)
		return
	skater.set("runner_jump_preload", 0.0)
	skater.set("runner_crouch", 0.0)
	skater.set("runner_grounded", false)
	skater.set("air_time", 0.08)
	skater.set("air_duration_estimate", 0.68)
	skater.call("_update_runner_authored_animation_clip")
	if authored_player.current_animation != "jump":
		push_error("RUNNER_SMOKE_FAILED: early airborne state did not select the authored jump clip")
		quit(1)
		return
	skater.set("air_time", 0.38)
	skater.call("_update_runner_authored_animation_clip")
	if authored_player.current_animation != "skate-air":
		push_error("RUNNER_SMOKE_FAILED: sustained airtime did not select the authored skate-air clip")
		quit(1)
		return
	skater.set("trick_active", true)
	skater.call("_update_runner_authored_animation_clip")
	if authored_player.current_animation != "skate-grab":
		push_error("RUNNER_SMOKE_FAILED: active air trick did not select the authored skate-grab clip")
		quit(1)
		return
	skater.set("trick_active", false)
	skater.set("runner_grounded", true)
	skater.set("runner_jump_preload", 1.0)
	skater.set("runner_crouch", 0.48)
	skater.set("runner_grounded", true)
	skater.set("runner_jump_preload", 1.0)
	skater.set("runner_crouch", 0.48)
	skater.set("runner_jump_pop", 0.0)
	skater.set("air_time", 0.0)
	for preload_sample in range(8):
		skater.call("_apply_runner_animation_pose", 0.12)
	var preload_hips_index := int(runner_bones["hips"])
	var preload_knee_index := int(runner_bones["leftleg"])
	var ollie_preload_pelvis := runner_skeleton.get_bone_pose_position(preload_hips_index)
	var ollie_preload_hips_rest_y := runner_skeleton.get_bone_rest(preload_hips_index).origin.y
	var ollie_preload_knee := runner_skeleton.get_bone_pose_rotation(preload_knee_index)
	var ollie_preload_knee_rest := runner_skeleton.get_bone_rest(preload_knee_index).basis.get_rotation_quaternion()
	var preload_drop := ollie_preload_hips_rest_y - ollie_preload_pelvis.y
	var preload_knee_angle := ollie_preload_knee_rest.angle_to(ollie_preload_knee)
	if preload_drop < 0.015 or preload_drop > 0.10 or preload_knee_angle < 0.15 or preload_knee_angle > 0.52:
		push_error("RUNNER_SMOKE_FAILED: Ollie preload is still a deep squat instead of a subtle tail load")
		quit(1)
		return
	skater.set("runner_jump_preload", 0.0)
	skater.set("runner_crouch", 0.0)
	skater.set("pushing_requested", true)
	skater.set("push_side", 1.0)
	skater.set("push_cycle", 0.32)
	skater.call("_apply_runner_animation_pose", 0.12)
	var push_drive_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["rightupleg"]))
	var support_foot_drive_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftfoot"]))
	skater.set("runner_grounded", true)
	skater.set("runner_ground_height", 0.0)
	skater.set("push_cycle", 0.45)
	skater.call("_update_runner_foot_ik")
	if left_foot_ik.influence < 0.95 or right_foot_ik.influence < 0.80:
		push_error("RUNNER_SMOKE_FAILED: grounded push did not lock the support foot to the deck and the rear foot to ground")
		quit(1)
		return
	if float(skater.call("get_runner_push_contact_load")) < 0.80:
		push_error("RUNNER_SMOKE_FAILED: planted rear-foot IK load was not exposed to propulsion")
		quit(1)
		return
	skater.set("push_cycle", 0.84)
	skater.call("_apply_runner_animation_pose", 0.12)
	var push_recover_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["rightupleg"]))
	var support_foot_recovery_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftfoot"]))
	if support_foot_drive_pose.angle_to(support_foot_recovery_pose) > 0.06:
		push_error("RUNNER_SMOKE_FAILED: planted support foot changed pose during the rear-foot push cycle")
		quit(1)
		return
	if absf(push_drive_pose.dot(push_recover_pose)) > 0.995:
		push_error("RUNNER_SMOKE_FAILED: rear-foot push and recovery are not distinct animation poses")
		quit(1)
		return
	skater.set("push_cycle", 0.72)
	skater.call("_update_runner_foot_ik")
	if right_foot_ik.influence > 0.05:
		push_error("RUNNER_SMOKE_FAILED: rear-foot ground IK remained active after toe-off")
		quit(1)
		return
	if float(skater.call("get_runner_push_contact_load")) > 0.01:
		push_error("RUNNER_SMOKE_FAILED: propulsion contact load remained non-zero after toe-off")
		quit(1)
		return
	skater.set("push_cycle", 0.93)
	skater.call("_update_runner_foot_ik")
	if left_foot_ik.influence < 0.95 or right_foot_ik.influence < 0.95:
		push_error("RUNNER_SMOKE_FAILED: both feet did not return to deck contact during inertia phase")
		quit(1)
		return
	skater.set("pushing_requested", false)
	skater.set("runner_grounded", false)
	skater.set("air_time", 0.34)
	skater.set("air_duration_estimate", 0.68)
	skater.call("_apply_runner_animation_pose", 0.12)
	var ollie_flight_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftupleg"]))
	if absf(push_recover_pose.dot(ollie_flight_pose)) > 0.995:
		push_error("RUNNER_SMOKE_FAILED: Ollie flight pose did not differ from grounded push recovery")
		quit(1)
		return
	skater.set("trick_active", true)
	skater.set("runner_trick_catch_locked", false)
	skater.set("runner_grounded", false)
	skater.call("_update_runner_foot_ik")
	if left_foot_ik.influence > 0.05 or right_foot_ik.influence > 0.05:
		push_error("RUNNER_SMOKE_FAILED: deck IK glued the feet to the board during a free flip")
		quit(1)
		return
	skater.set("trick_clock", 0.205)
	skater.set("trick_duration", 0.54)
	skater.set("trick_flip", 1.0)
	skater.set("trick_shove", 1.0)
	skater.set("trick_spin", 1.0)
	skater.call("_process", 0.12)
	var tre_flip_pose := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftupleg"]))
	if absf(ollie_flight_pose.dot(tre_flip_pose)) > 0.999:
		push_error("RUNNER_SMOKE_FAILED: tre flip uses the same rider pose as a plain Ollie")
		quit(1)
		return

	# Runner mode routes air tricks through the dedicated overlay each frame.
	# Kickflip and heelflip flick the same front-left foot in regular stance;
	# toe and heel mechanics differ while the rear/right foot remains a separate
	# tail-control limb.
	skater.set("trick_flip", 1.0)
	skater.set("trick_shove", 0.0)
	skater.set("trick_spin", 0.0)
	skater.call("_process", 0.12)
	var kickflip_front_foot := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftfoot"]))
	var kickflip_front_toe := runner_skeleton.get_bone_pose_rotation(int(runner_bones["lefttoebase"]))
	var kickflip_rear_foot := runner_skeleton.get_bone_pose_rotation(int(runner_bones["rightfoot"]))
	skater.set("trick_flip", -1.0)
	skater.call("_process", 0.12)
	var heelflip_front_foot := runner_skeleton.get_bone_pose_rotation(int(runner_bones["leftfoot"]))
	var heelflip_front_toe := runner_skeleton.get_bone_pose_rotation(int(runner_bones["lefttoebase"]))
	var heelflip_rear_foot := runner_skeleton.get_bone_pose_rotation(int(runner_bones["rightfoot"]))
	if kickflip_front_foot.angle_to(heelflip_front_foot) < 0.20 or kickflip_front_toe.angle_to(heelflip_front_toe) < 0.15 or kickflip_rear_foot.angle_to(heelflip_rear_foot) > 0.08:
		push_error("RUNNER_SMOKE_FAILED: kickflip/heelflip must use opposite toe/heel flicks on the same front foot")
		quit(1)
		return

	# Shove-only input must scoop with the rear foot rather than fake a front flick.
	skater.set("trick_flip", 0.0)
	skater.set("trick_shove", 0.5)
	skater.call("_process", 0.12)
	var shove_rear_foot := runner_skeleton.get_bone_pose_rotation(int(runner_bones["rightfoot"]))
	if shove_rear_foot.angle_to(kickflip_rear_foot) < 0.08:
		push_error("RUNNER_SMOKE_FAILED: shove-only trick did not produce a distinct rear-foot scoop")
		quit(1)
		return
	skater.set("trick_active", false)
	skater.set("runner_trick_catch_locked", false)
	skater.set("runner_grounded", true)
	skater.set("runner_mode_active", true)
	skater.set("pushing_requested", false)
	skater.set("grinding", false)
	var skeleton := skater.get("hero_skeleton") as Skeleton3D
	var bone_indices: Dictionary = skater.get("hero_bones")
	if skeleton == null or not bone_indices.has("leftarm") or not bone_indices.has("rightarm"):
		push_error("RUNNER_SMOKE_FAILED: imported skater arm bones are unavailable for stance validation")
		quit(1)
		return
	skater.set("anim_clock", 0.20)
	for pose_sample in range(6):
		skater.call("_apply_runner_animation_pose", 0.12)
	var restart_arm_counter := sin(0.20 * 2.05) * 0.025
	var restart_arm_drop := 1.10
	var left_restart_index := int(bone_indices["leftarm"])
	var right_restart_index := int(bone_indices["rightarm"])
	var left_restart_rest := skeleton.get_bone_rest(left_restart_index).basis.get_rotation_quaternion()
	var right_restart_rest := skeleton.get_bone_rest(right_restart_index).basis.get_rotation_quaternion()
	var left_restart_expected := left_restart_rest * Quaternion.from_euler(Vector3(-0.07, -0.035, -restart_arm_drop + restart_arm_counter))
	var right_restart_expected := right_restart_rest * Quaternion.from_euler(Vector3(-0.07, 0.035, restart_arm_drop - restart_arm_counter))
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
	skater.set("anim_clock", 0.80)
	for pose_sample in range(6):
		skater.call("_apply_runner_animation_pose", 0.12)
	var later_hips_rotation := skeleton.get_bone_pose_rotation(restart_hips_index)
	if first_hips_rotation.angle_to(later_hips_rotation) < 0.003:
		push_error("RUNNER_SMOKE_FAILED: grounded rider pose stayed static instead of subtly swaying")
		quit(1)
		return
	# Goofy must rotate the whole rider 180 degrees, swap animation limbs and
	# counter-turn the head back toward the board's forward travel direction.
	var stance_visual := skater.get("skater_visual") as Node3D
	if stance_visual == null or not bone_indices.has("head"):
		push_error("RUNNER_SMOKE_FAILED: skater visual or head bone is missing for goofy validation")
		quit(1)
		return
	skater.call("apply_runner_customization", Color("#bd704d"), Color("#373b43"), Color("#263440"), true)
	skater.set("runner_grounded", true)
	skater.set("pushing_requested", true)
	skater.set("push_cycle", 0.45)
	skater.call("_update_runner_foot_ik")
	var goofy_push_target := skater.get("left_foot_ik_target") as Node3D
	var goofy_support_target := skater.get("right_foot_ik_target") as Node3D
	var goofy_board := skater.get("board") as Node3D
	var goofy_left_anchor: Vector3 = skater.get("left_board_foot_anchor")
	if goofy_push_target.global_position.distance_to(skater.get("push_ground_anchor_world")) > 0.02 or goofy_support_target.global_position.distance_to(goofy_board.global_transform * goofy_left_anchor) > 0.03:
		push_error("RUNNER_SMOKE_FAILED: goofy stance did not swap the rear ground-contact and front deck-contact targets")
		quit(1)
		return
	var goofy_expected_yaw := wrapf(0.488692 + PI, -PI, PI)
	if absf(wrapf(stance_visual.rotation.y - goofy_expected_yaw, -PI, PI)) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: goofy stance did not rotate the skater visual by 180 degrees")
		quit(1)
		return
	var goofy_head_index := int(bone_indices["head"])
	var head_rest_rotation := skeleton.get_bone_rest(goofy_head_index).basis.get_rotation_quaternion()
	var goofy_head_test_euler := Vector3(-0.025, 0.17, -0.015)
	skater.call("_set_hero_bone_pose", "head", goofy_head_test_euler, 1.0)
	var head_after_local := head_rest_rotation.inverse() * skeleton.get_bone_pose_rotation(goofy_head_index)
	var expected_goofy_head := Quaternion.from_euler(goofy_head_test_euler) * Quaternion(Vector3.UP, PI)
	if expected_goofy_head.angle_to(head_after_local) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: goofy head setter did not apply the local 180-degree counter-turn")
		quit(1)
		return
	var goofy_left_arm_index := int(bone_indices["leftarm"])
	var goofy_right_arm_index := int(bone_indices["rightarm"])
	for stable_pose_frame in range(6):
		skater.call("_apply_runner_animation_pose", 0.12)
	var left_arm_before_stable := skeleton.get_bone_pose_rotation(goofy_left_arm_index)
	var right_arm_before_stable := skeleton.get_bone_pose_rotation(goofy_right_arm_index)
	skater.call("_apply_runner_animation_pose", 0.12)
	if left_arm_before_stable.angle_to(skeleton.get_bone_pose_rotation(goofy_left_arm_index)) > 0.02 or right_arm_before_stable.angle_to(skeleton.get_bone_pose_rotation(goofy_right_arm_index)) > 0.02:
		push_error("RUNNER_SMOKE_FAILED: goofy arm targets oscillate instead of settling to stable mirrored poses")
		quit(1)
		return
	skater.call("apply_runner_customization", Color("#bd704d"), Color("#373b43"), Color("#263440"), false)

	# The world generator no longer emits the removed low-sign obstacle.
	for sample_index in range(96):
		if str(world.call("_random_obstacle_kind")) == "slide":
			push_error("RUNNER_SMOKE_FAILED: removed LOW SIGN obstacle is still in the spawn pool")
			quit(1)
			return
	for record in world.call("get_obstacle_records"):
		if str(record.get("kind", "")) == "slide":
			push_error("RUNNER_SMOKE_FAILED: an existing wave still contains a LOW SIGN obstacle")
			quit(1)
			return

	# Colour customisation must update every imported clothing/hair part.
	var color_skater_visual := skater.get("skater_visual") as Node3D
	if color_skater_visual == null:
		push_error("RUNNER_SMOKE_FAILED: skater visual missing for material customisation validation")
		quit(1)
		return
	var test_hoodie := Color("#c45e45")
	var test_hair := Color("#243f77")
	var test_pants := Color("#2f8b64")
	skater.call("apply_runner_customization", test_hoodie, test_hair, test_pants, false)
	for mesh_name in ["skateboarder_shorts", "skateboarder_hair", "skateboarder_beanie"]:
		var clothing_mesh := color_skater_visual.find_child(mesh_name, true, false) as MeshInstance3D
		if clothing_mesh == null or clothing_mesh.mesh == null or clothing_mesh.mesh.get_surface_count() == 0:
			push_error("RUNNER_SMOKE_FAILED: missing colourable imported mesh " + mesh_name)
			quit(1)
			return
		var expected_tint := test_pants if mesh_name == "skateboarder_shorts" else test_hair
		for surface_index in range(clothing_mesh.mesh.get_surface_count()):
			var tint_material := clothing_mesh.get_surface_override_material(surface_index) as StandardMaterial3D
			if tint_material == null or absf(tint_material.albedo_color.r - expected_tint.r) > 0.02 or absf(tint_material.albedo_color.g - expected_tint.g) > 0.02 or absf(tint_material.albedo_color.b - expected_tint.b) > 0.02:
				push_error("RUNNER_SMOKE_FAILED: colour customisation did not reach " + mesh_name)
				quit(1)
				return

	# Force a recycle and verify the segment stays hidden until staged preparation completes.
	var recycle_probe := chunks[0] as Node3D
	var generation_before_recycle := int(world.get("generation_index"))
	recycle_probe.position.z = 73.0
	world.call("advance", 0.0, 0.0, 0.0)
	if recycle_probe.visible:
		push_error("RUNNER_SMOKE_FAILED: recycled chunk was not hidden during staged generation")
		quit(1)
		return
	var stream_frames := 0
	while not recycle_probe.visible and stream_frames < 90:
		await process_frame
		stream_frames += 1
	if not recycle_probe.visible or int(world.get("generation_index")) != generation_before_recycle + 1:
		push_error("RUNNER_SMOKE_FAILED: incremental chunk build did not complete")
		quit(1)
		return
	var recycled_content := recycle_probe.get_node_or_null("Content") as Node3D
	if recycled_content == null or recycled_content.get_node_or_null("MainRoadSurface") == null or recycled_content.get_node_or_null("RoadSurfaceDetails") == null or recycled_content.find_child("BuildingFacade_Left", true, false) == null:
		push_error("RUNNER_SMOKE_FAILED: chunk was revealed before all geometry stages completed")
		quit(1)
		return
	print("RUNNER_STREAMING_OK: prepared chunk in %d frames with cached facade PBR resources" % stream_frames)

	print("RUNNER_SMOKE_OK: correctly directed lane turns, goofy stance/head aim, grounded riding sway, compact downward arms, board restoration after wipeout, stair traversal, Ollie, boardslide and wipeout sequence")
	quit(0)

# CI validation marker: compile runner pose and generated district tests.
