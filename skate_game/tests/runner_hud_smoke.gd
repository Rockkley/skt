extends SceneTree

const RunnerHUDScript = preload("res://scripts/runner_hud.gd")

func _initialize() -> void:
	var hud := RunnerHUDScript.new() as RunnerHUD
	if hud == null:
		push_error("RUNNER_HUD_SMOKE: HUD component could not be created")
		quit(1)
		return

	root.add_child(hud)
	hud.setup(Vector2(860.0, 393.0), Callable(self, "_noop"), Callable(self, "_noop"), Callable(self, "_noop"), Callable(self, "_noop"))
	hud.show_title()
	if not hud.title_overlay.visible or hud.hud_root.visible:
		push_error("RUNNER_HUD_SMOKE: title visibility state is incorrect")
		quit(1)
		return

	hud.show_running()
	hud.update_hud(1250, 4, 82.5, 900, 2, true, 11.0, "OLLIE", true)
	if hud.title_overlay.visible or not hud.hud_root.visible or hud.score_label.text != "SCORE  001250":
		push_error("RUNNER_HUD_SMOKE: running HUD state or score formatting is incorrect")
		quit(1)
		return
	if hud.coins_label.text != "COINS  4" or hud.distance_label.text != "82 m":
		push_error("RUNNER_HUD_SMOKE: HUD counters were not updated")
		quit(1)
		return

	hud.show_paused()
	if not hud.pause_overlay.visible or hud.hud_root.visible:
		push_error("RUNNER_HUD_SMOKE: pause visibility state is incorrect")
		quit(1)
		return

	hud.show_game_over(1250, 82, 4)
	if not hud.game_over_overlay.visible or hud.hud_root.visible:
		push_error("RUNNER_HUD_SMOKE: game-over visibility state is incorrect")
		quit(1)
		return
	var summary_labels := hud.game_over_overlay.find_children("*", "Label", true, false)
	var summary_found := false
	for item in summary_labels:
		var label := item as Label
		if label.text == "Your score: 1250\nDistance: 82 m · Coins: 4":
			summary_found = true
	if not summary_found:
		push_error("RUNNER_HUD_SMOKE: game-over summary was not updated")
		quit(1)
		return

	print("RUNNER_HUD_SMOKE_OK")
	quit(0)

func _noop() -> void:
	pass
