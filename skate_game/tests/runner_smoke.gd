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
	if chunks.size() < 7:
		push_error("RUNNER_SMOKE_FAILED: road chunk count is too low to hide recycling")
		quit(1)
		return
	if obstacle_records.size() < 8 or coin_records.size() < 12:
		push_error("RUNNER_SMOKE_FAILED: generated street lacks obstacles or coins")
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
	staircase_world.call("spawn_super_jump")
	if not bool(staircase_world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: score-triggered staircase did not spawn")
		quit(1)
		return
	var staircase := staircase_world.get_node_or_null("SuperJumpStaircase") as Node3D
	if staircase == null:
		push_error("RUNNER_SMOKE_FAILED: staircase mesh set is missing")
		quit(1)
		return
	var stair_trigger := staircase.get_node_or_null("SuperJumpTrigger") as Node3D
	if stair_trigger == null:
		push_error("RUNNER_SMOKE_FAILED: staircase timing trigger is missing")
		quit(1)
		return
	if str(staircase.get_meta("stair_direction", "")) != "down":
		push_error("RUNNER_SMOKE_FAILED: super-jump staircase is not marked as descending")
		quit(1)
		return
	var first_stair_top := -INF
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
	if stair_step_count != 8 or first_stair_top <= previous_stair_top:
		push_error("RUNNER_SMOKE_FAILED: descending staircase geometry is incomplete or inverted")
		quit(1)
		return
	staircase.position.z = -10.0
	if not bool(staircase_world.call("is_super_jump_approaching")):
		push_error("RUNNER_SMOKE_FAILED: staircase warning window is not reachable")
		quit(1)
		return
	staircase_world.call("resolve_super_jump", stair_trigger)
	if bool(staircase_world.get("super_jump_pending")):
		push_error("RUNNER_SMOKE_FAILED: resolved staircase remained pending")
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
	instance.call("_move_lane", 1)
	if int(instance.get("lane_index")) != 1:
		push_error("RUNNER_SMOKE_FAILED: one gesture should move exactly one lane")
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
	# Rail mount must convert a valid jump into a grind without removing a life.
	instance.set("trick_active", false)
	skater.set("trick_active", false)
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
	if float(instance.get("grind_timer")) <= 0.0 or int(instance.get("lives")) != lives_before_rail:
		push_error("RUNNER_SMOKE_FAILED: valid rail jump caused damage instead of entering grind")
		quit(1)
		return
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
	print("RUNNER_SMOKE_OK: isometric camera, endless chunks, 3-lane movement, auto-run, ollie, air tricks and scoring")
	quit(0)

# CI validation marker: compile runner pose and generated district tests.
