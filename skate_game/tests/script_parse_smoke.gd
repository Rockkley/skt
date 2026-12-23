extends SceneTree

const SCRIPTS := [
	"res://scripts/main.gd",
	"res://scripts/level_3d.gd",
	"res://scripts/skater_3d.gd",
	"res://scripts/trick_joystick.gd",
	"res://scripts/player_controller.gd",
	"res://scripts/trick_balance_config.gd",
	"res://scripts/trick_system.gd",
	"res://scripts/ragdoll_manager.gd",
	"res://scripts/audio_manager.gd",
	"res://scripts/trail_3d.gd",
	"res://scripts/runner_world.gd",
	"res://scripts/runner_game_state_machine.gd",
	"res://scripts/runner_hud.gd",
	"res://scripts/runner_game.gd"
]

func _initialize() -> void:
	for path in SCRIPTS:
		var script := load(path) as Script
		if script == null or not script.can_instantiate():
			push_error("SCRIPT_PARSE_SMOKE_FAILED: " + path)
			quit(1)
			return
	print("SCRIPT_PARSE_SMOKE_OK: all gameplay systems loaded")
	quit(0)
