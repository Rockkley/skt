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
	instance.call("_request_trick")
	if not bool(instance.get("trick_active")):
		push_error("RUNNER_SMOKE_FAILED: air trick did not start")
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
