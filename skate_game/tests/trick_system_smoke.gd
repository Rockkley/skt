extends SceneTree

func _initialize() -> void:
	var system := load("res://resources/trick_config.tres") as Resource
	if system == null:
		push_error("TRICK_SYSTEM_SMOKE: config resource missing")
		quit(1)
		return
	var left_one: Dictionary = system.call("resolve_direction", Vector2.LEFT, 0)
	var left_two: Dictionary = system.call("resolve_direction", Vector2.LEFT, 1)
	var shove_special: Dictionary = system.call("resolve_keyboard", true, true, false, 1)
	if str(left_one.get("name", "")) != "KICKFLIP":
		push_error("TRICK_SYSTEM_SMOKE: base flip mapping failed")
		quit(1)
		return
	if str(left_two.get("name", "")) != "HARDFLIP":
		push_error("TRICK_SYSTEM_SMOKE: chain variant mapping failed")
		quit(1)
		return
	if str(shove_special.get("name", "")) != "HARDFLIP":
		push_error("TRICK_SYSTEM_SMOKE: keyboard chord mapping failed")
		quit(1)
		return
	if int(system.get("max_tricks_per_combo")) != 6 or float(system.call("combo_score_multiplier", 6)) < 2.0:
		push_error("TRICK_SYSTEM_SMOKE: combo limits or multiplier failed")
		quit(1)
		return
	var grind_expectations := {
		Vector2(1.0, 0.0): "50-50 GRIND",
		Vector2(1.0, 1.0): "CROOKED GRIND",
		Vector2(1.0, -1.0): "NOSEGRIND",
		Vector2(-1.0, -1.0): "BLUNTSLIDE"
	}
	for direction in grind_expectations.keys():
		var style := str(system.call("resolve_grind_style_from_sector", direction))
		if style != str(grind_expectations[direction]):
			push_error("TRICK_SYSTEM_SMOKE: mobile grind sector mapped incorrectly: " + style)
			quit(1)
			return
	for grind_style in ["NOSEGRIND", "CROOKED GRIND", "BLUNTSLIDE"]:
		if int(system.call("grind_points", grind_style)) <= 105:
			push_error("TRICK_SYSTEM_SMOKE: advanced grind scoring failed for " + grind_style)
			quit(1)
			return
	print("TRICK_SYSTEM_SMOKE_OK")
	quit(0)
