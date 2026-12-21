extends SceneTree

const BUTTONS := [
	"MenuPanel/MenuContent/StartSessionButton",
	"MenuPanel/MenuContent/SecondaryActions/LeaderboardButton",
	"MenuPanel/MenuContent/SecondaryActions/CustomizationButton",
	"MenuPanel/MenuContent/ExitButton"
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

	var artwork := menu.get_node_or_null("MenuArtwork") as TextureRect
	if artwork == null or artwork.texture == null:
		push_error("MENU_SMOKE_FAILED: illustrated menu background did not load")
		quit(1)
		return
	if artwork.texture.get_width() < 300 or artwork.texture.get_height() < 500:
		push_error("MENU_SMOKE_FAILED: menu artwork resolution is unexpectedly small")
		quit(1)
		return

	var panel := menu.get_node_or_null("MenuPanel") as PanelContainer
	if panel == null:
		push_error("MENU_SMOKE_FAILED: styled menu panel is missing")
		quit(1)
		return

	for button_path in BUTTONS:
		var button := menu.get_node_or_null(button_path) as Button
		if button == null:
			push_error("MENU_SMOKE_FAILED: missing menu button " + button_path)
			quit(1)
			return
		if button.get_signal_connection_list("pressed").is_empty():
			push_error("MENU_SMOKE_FAILED: button action is not connected: " + button_path)
			quit(1)
			return
		if button.custom_minimum_size.y < 45.0:
			push_error("MENU_SMOKE_FAILED: button hit area is too small: " + button_path)
			quit(1)
			return

	var start_button := menu.get_node("MenuPanel/MenuContent/StartSessionButton") as Button
	if start_button.custom_minimum_size.y < 74.0:
		push_error("MENU_SMOKE_FAILED: primary action is not large enough")
		quit(1)
		return

	print("MENU_SMOKE_OK: illustrated artwork loaded; all four large menu actions are connected")
	menu.queue_free()
	await process_frame
	quit(0)
