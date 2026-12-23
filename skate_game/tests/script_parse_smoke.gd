extends SceneTree

const SCRIPTS := [
	"res://scripts/main.gd",
	"res://scripts/level_3d.gd",
	"res://scripts/skater_3d.gd",
	"res://scripts/trick_joystick.gd",
	"res://scripts/player_controller.gd",
	"res://scripts/trick_system.gd",
	"res://scripts/ragdoll_manager.gd",
	"res://scripts/audio_manager.gd",
	"res://scripts/trail_3d.gd",
	"res://scripts/runner_world.gd",
	"res://scripts/runner_game.gd",
	"res://scripts/main_menu.gd"
]

func _initialize() -> void:
	var app_version := str(ProjectSettings.get_setting("application/config/version", ""))
	if app_version != "0.8.9":
		push_error("SCRIPT_PARSE_SMOKE_FAILED: project version is not 0.8.9: " + app_version)
		quit(1)
		return
	var export_config := ConfigFile.new()
	var export_error := export_config.load("res://export_presets.cfg")
	if export_error != OK:
		push_error("SCRIPT_PARSE_SMOKE_FAILED: Android export preset could not be loaded")
		quit(1)
		return
	var android_version := str(export_config.get_value("preset.0.options", "version/name", ""))
	var android_code := int(export_config.get_value("preset.0.options", "version/code", 0))
	if android_version != app_version or android_code != 36:
		push_error("SCRIPT_PARSE_SMOKE_FAILED: Android package version mismatch: %s (%d)" % [android_version, android_code])
		quit(1)
		return
	for path in SCRIPTS:
		var resource := load(path)
		if resource == null:
			push_error("SCRIPT_PARSE_SMOKE_FAILED: failed to load " + path)
			quit(1)
			return
		if not resource is GDScript:
			push_error("SCRIPT_PARSE_SMOKE_FAILED: expected GDScript resource at " + path)
			quit(1)
			return
		var script := resource as GDScript
		if not script.can_instantiate():
			push_error("SCRIPT_PARSE_SMOKE_FAILED: GDScript could not instantiate after parsing: " + path)
			quit(1)
			return
	print("SCRIPT_PARSE_SMOKE_OK: all gameplay scripts parsed and are instantiable")
	quit(0)
