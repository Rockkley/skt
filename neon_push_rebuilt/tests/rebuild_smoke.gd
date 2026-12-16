extends SceneTree

func _initialize() -> void:
	call_deferred("_run_rebuild_tests")

func _run_rebuild_tests() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		push_error("REBUILD_TEST: main scene failed to load")
		quit(1)
		return
	var main := packed.instantiate() as Node3D
	if main == null:
		push_error("REBUILD_TEST: root scene is not Node3D")
		quit(1)
		return
	root.add_child(main)
	await process_frame
	var ui := main.get_node_or_null("Game UI")
	if ui == null or ui.get_node_or_null("NewTitleScreen") == null:
		push_error("REBUILD_TEST: new title screen is missing")
		quit(1)
		return
	var menu := ui.get_node("NewTitleScreen")
	for venue_id in range(5):
		if menu.find_child("VenueChoice_%d" % venue_id, true, false) == null:
			push_error("REBUILD_TEST: venue choice %d is missing" % venue_id)
			quit(1)
			return
	main.call("_start_venue", 0)
	for frame_index in range(4):
		await physics_frame
	var park := main.get_node_or_null("GeneratedSkatePark") as Node3D
	var skater := main.get_node_or_null("Skater") as CharacterBody3D
	if park == null or skater == null:
		push_error("REBUILD_TEST: generated park or skater is missing")
		quit(1)
		return
	var ramp := park.find_child("Street launch kicker", true, false) as StaticBody3D
	if ramp == null or not bool(ramp.get_meta("approach_from_positive_z", false)):
		push_error("REBUILD_TEST: launch ramp is not an inclined +Z entry")
		quit(1)
		return
	var ramp_shape := ramp.get_node_or_null("Inclined collision") as CollisionShape3D
	var ramp_visual := ramp.get_node_or_null("Ramp solid") as MeshInstance3D
	if ramp_shape == null or not ramp_shape.shape is ConvexPolygonShape3D or ramp_visual == null:
		push_error("REBUILD_TEST: ramp mesh and collision are not both generated")
		quit(1)
		return
	var rails := get_nodes_in_group("grind_rails")
	if rails.size() < 4:
		push_error("REBUILD_TEST: original grind rail set is incomplete")
		quit(1)
		return
	var stairs := park.find_children("Stair step*", "StaticBody3D", true, false)
	if stairs.size() < 8:
		push_error("REBUILD_TEST: generated stair set is incomplete")
		quit(1)
		return
	var character := skater.find_child("Hip and torso assembly", true, false)
	var board := skater.find_child("New custom skateboard", true, false)
	var audio_node := skater.find_child("Skate Audio", true, false)
	var skater_controls: Dictionary = skater.get("controls")
	if character == null or board == null or audio_node == null or not skater_controls.has("nose_manual"):
		push_error("REBUILD_TEST: newly assembled rider or skateboard model is missing")
		quit(1)
		return
	var touch_ui := ui.get_node_or_null("NewGameplayHUD") as Control
	if touch_ui == null or touch_ui.find_child("PauseButton", true, false) == null or touch_ui.find_child("MenuButton", true, false) == null or touch_ui.find_child("MobileTrickPad", true, false) == null or touch_ui.find_child("NoseManualButton", true, false) == null:
		push_error("REBUILD_TEST: gameplay top buttons or eight-direction trick pad are missing")
		quit(1)
		return

	main.call("_on_control_changed", "push", true)
	for frame_index in range(40):
		await physics_frame
	var speed := float(skater.get("longitudinal_speed"))
	if speed < 1.0:
		push_error("REBUILD_TEST: touch HUD acceleration does not move the skater; speed=" + str(speed) + " grounded=" + str(skater.is_on_floor()))
		quit(1)
		return
	main.call("_on_control_changed", "push", false)
	skater.call("request_action", "ollie")
	await physics_frame
	if float(skater.velocity.y) < 5.0:
		push_error("REBUILD_TEST: ollie action did not apply an upward impulse")
		quit(1)
		return
	for frame_index in range(8):
		await physics_frame
	skater.call("request_action", "kickflip")
	await physics_frame
	if str(skater.get("trick_kind")) != "KICKFLIP":
		push_error("REBUILD_TEST: kickflip did not activate in the air")
		quit(1)
		return

	var trick_resource := load("res://scripts/trick_system.gd")
	if trick_resource == null:
		push_error("REBUILD_TEST: restored trick system resource is missing")
		quit(1)
		return
	var trick_logic: Resource = trick_resource.new()
	var kickflip := trick_logic.call("resolve_direction", Vector2.LEFT, 0) as Dictionary
	var hardflip := trick_logic.call("resolve_direction", Vector2.LEFT, 1) as Dictionary
	var tre_flip := trick_logic.call("resolve_direction", Vector2(-1.0, -1.0), 0) as Dictionary
	var heelflip := trick_logic.call("resolve_direction", Vector2.RIGHT, 0) as Dictionary
	var shove_it := trick_logic.call("resolve_direction", Vector2(0.0, -1.0), 0) as Dictionary
	if str(kickflip.get("name", "")) != "KICKFLIP" or str(hardflip.get("name", "")) != "HARDFLIP" or str(tre_flip.get("name", "")) != "360 FLIP" or str(heelflip.get("name", "")) != "HEELFLIP" or str(shove_it.get("name", "")) != "POP SHOVE-IT":
		push_error("REBUILD_TEST: restored directional trick variants are incorrect")
		quit(1)
		return
	var grind_style := str(skater.get("grind_style"))
	if grind_style != "50-50" and grind_style != "BOARDSLIDE":
		push_error("REBUILD_TEST: grind style state is not initialized")
		quit(1)
		return
	if float(trick_logic.call("combo_score_multiplier", 5)) <= 1.0:
		push_error("REBUILD_TEST: combo multiplier progression is missing")
		quit(1)
		return

	var expected_venue_names := ["UNDERPASS DISTRICT", "COASTLINE PLAZA", "FREIGHT YARD", "CITY STREET", "HILLSIDE RUN"]
	for venue_id in range(5):
		main.call("_start_venue", venue_id)
		await physics_frame
		var generated := main.get_node_or_null("GeneratedSkatePark") as Node3D
		if generated == null or int(generated.get_meta("venue_id", -1)) != venue_id:
			push_error("REBUILD_TEST: venue selection failed for id " + str(venue_id))
			quit(1)
			return
		if str(generated.get_meta("venue_name", "")) != expected_venue_names[venue_id]:
			push_error("REBUILD_TEST: wrong venue name for id " + str(venue_id))
			quit(1)
			return
		if generated.find_child("Venue billboard", true, false) == null:
			push_error("REBUILD_TEST: venue-specific sign art is missing for id " + str(venue_id))
			quit(1)
			return
		if venue_id == 3 and generated.find_child("City street apartment block", true, false) == null:
			push_error("REBUILD_TEST: City Street skyline is missing")
			quit(1)
			return
		if venue_id == 4 and generated.find_child("Hillside switchback upper bank", true, false) == null:
			push_error("REBUILD_TEST: Hillside Run switchback course is missing")
			quit(1)
			return

	print("REBUILD_TEST_OK: five venues, rider and board, ramp collision, stairs, rails, movement, ollie, trick variants, combo multiplier and touch controls")
	quit(0)
