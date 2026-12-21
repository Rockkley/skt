extends SceneTree

const BUTTONS := [
	"StartSessionButton",
	"LeaderboardButton",
	"CustomizationButton",
	"ExitButton"
]


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	if packed == null:
		push_error("MENU_SMOKE_FAILED: main_menu.tscn could not be loaded")
		quit(1)
		return

	var menu := packed.instantiate() as Control
	if menu == null:
		push_error("MENU_SMOKE_FAILED: main menu root is not a Control")
		quit(1)
		return
	root.add_child(menu)
	await process_frame
	await process_frame

	var panel := menu.get_node_or_null("MenuPanel") as PanelContainer
	if panel == null:
		push_error("MENU_SMOKE_FAILED: styled menu panel is missing")
		quit(1)
		return

	var scene_tint := menu.get_node_or_null("SceneTint") as ColorRect
	if scene_tint == null or scene_tint.color.a >= 0.5:
		push_error("MENU_SMOKE_FAILED: live 3D scene is hidden by an opaque background")
		quit(1)
		return

	for button_name in BUTTONS:
		var button := menu.get_node_or_null("MenuPanel/MenuContent/" + button_name) as Button
		if button == null:
			push_error("MENU_SMOKE_FAILED: missing menu button " + button_name)
			quit(1)
			return
		if button.get_signal_connection_list("pressed").is_empty():
			push_error("MENU_SMOKE_FAILED: button action is not connected: " + button_name)
			quit(1)
			return
		if button.custom_minimum_size.y < 45.0:
			push_error("MENU_SMOKE_FAILED: button hit area is too small: " + button_name)
			quit(1)
			return

	var start_button := menu.get_node("MenuPanel/MenuContent/StartSessionButton") as Button
	if start_button.custom_minimum_size.y < 84.0:
		push_error("MENU_SMOKE_FAILED: primary action is not large enough")
		quit(1)
		return

	print("MENU_SMOKE_OK: scene background remains visible; all four large menu actions are connected")
	menu.queue_free()
	await process_frame
	quit(0)
