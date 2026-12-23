extends SceneTree

const TrickConfigResource = preload("res://resources/trick_config.tres")
const TrickSystemScript = preload("res://scripts/trick_system.gd")

func _initialize() -> void:
	var source_config := TrickConfigResource as TrickBalanceConfig
	if source_config == null:
		push_error("TRICK_SYSTEM_SMOKE: data resource missing")
		quit(1)
		return

	var runtime_config := source_config.duplicate(true) as TrickBalanceConfig
	# This typed assignment also makes the service's non-Resource base contract
	# a compile-time requirement for the test.
	var runtime_service: RefCounted = TrickSystemScript.new(runtime_config)
	var system := runtime_service as TrickSystem
	if system == null:
		push_error("TRICK_SYSTEM_SMOKE: runtime service could not be created")
		quit(1)
		return

	# Runtime tuning must not mutate the shared .tres configuration.
	runtime_config.combo_window = 2.0
	if is_equal_approx(source_config.combo_window, runtime_config.combo_window):
		push_error("TRICK_SYSTEM_SMOKE: runtime config is not isolated")
		quit(1)
		return
	if not is_equal_approx(system.combo_window, 2.0):
		push_error("TRICK_SYSTEM_SMOKE: service did not read its runtime config")
		quit(1)
		return

	var left_one: Dictionary = system.resolve_direction(Vector2.LEFT, 0)
	var left_two: Dictionary = system.resolve_direction(Vector2.LEFT, 1)
	var shove_special: Dictionary = system.resolve_keyboard(true, true, false, 1)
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
	if system.max_tricks_per_combo != 6 or system.combo_score_multiplier(6) < 2.0:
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
		var style := system.resolve_grind_style_from_sector(direction)
		if style != str(grind_expectations[direction]):
			push_error("TRICK_SYSTEM_SMOKE: mobile grind sector mapped incorrectly: " + style)
			quit(1)
			return
	for grind_style in ["NOSEGRIND", "CROOKED GRIND", "BLUNTSLIDE"]:
		if system.grind_points(grind_style) <= 105:
			push_error("TRICK_SYSTEM_SMOKE: advanced grind scoring failed for " + grind_style)
			quit(1)
			return

	print("TRICK_SYSTEM_SMOKE_OK")
	quit(0)
