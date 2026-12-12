extends SceneTree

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
	var found_camera := main.get_node_or_null("Camera3D")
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
	if found_skater.get_node_or_null("Skateboard") == null or found_skater.get_node_or_null("Skater model") == null:
		push_error("3D smoke test: 3D board or skater model missing")
		quit(1)
		return
	print("3D smoke test passed: third-person scene, skater, board, camera and skate spot instantiated")
	quit(0)
