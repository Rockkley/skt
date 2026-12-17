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
	if float(world.get("RECYCLE_DISTANCE")) < 70.0:
		push_error("RUNNER_SMOKE_FAILED: road recycling horizon was not extended")
		quit(1)
		return
	if obstacle_records.size() < 8 or coin_records.size() < 12:
		push_error("RUNNER_SMOKE_FAILED: generated street lacks obstacles or coins")
		quit(1)
		return

	instance.call("_start_run")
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
	var mutable_obstacles: Array = world.get("obstacle_records")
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
