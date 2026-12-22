extends SceneTree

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
		push_error("MENU_SMOKE_FAILED: committed skatepark artwork did not load")
		quit(1)
		return
	if artwork.texture.get_width() < 500 or artwork.texture.get_height() < 900:
		push_error("MENU_SMOKE_FAILED: menu background resolution is below the mobile quality target")
		quit(1)
		return

	var character_art := menu.get_node_or_null("CharacterArtwork") as TextureRect
	if character_art == null or not (character_art.texture is AtlasTexture):
		push_error("MENU_SMOKE_FAILED: independent character pose atlas did not load")
		quit(1)
		return
	var character_atlas := (character_art.texture as AtlasTexture).atlas as Texture2D
	if character_atlas == null or character_atlas.get_width() < 1100 or character_atlas.get_height() < 600:
		push_error("MENU_SMOKE_FAILED: character pose atlas resolution is too small")
		quit(1)
		return
	var categories: Array[String] = ["PLAY", "SKATER", "TRICKS", "PROGRESS", "OPTIONS"]
	var pose_regions: Array[float] = []
	for category in categories:
		menu.call("_show_category", category, false)
		var region := (character_art.texture as AtlasTexture).region
		if pose_regions.is_empty() or not is_equal_approx(pose_regions.back(), region.position.x):
			pose_regions.append(region.position.x)
	if pose_regions.size() < 3:
		push_error("MENU_SMOKE_FAILED: category change did not swap among the three character poses")
		quit(1)
		return

	var categories: Array[String] = ["PLAY", "SKATER", "TRICKS", "PROGRESS", "OPTIONS"]
	var buttons: Dictionary = menu.get("category_buttons")
	if buttons.size() != categories.size():
		push_error("MENU_SMOKE_FAILED: expected five menu categories")
		quit(1)
		return
	for category in categories:
		var button := buttons.get(category) as Button
		if button == null:
			push_error("MENU_SMOKE_FAILED: missing category button " + category)
			quit(1)
			return
		if button.get_signal_connection_list("pressed").is_empty():
			push_error("MENU_SMOKE_FAILED: category action is not connected: " + category)
			quit(1)
			return
		if button.custom_minimum_size.y < 60.0:
			push_error("MENU_SMOKE_FAILED: category hit area is too small: " + category)
			quit(1)
			return

	var panel := menu.get("detail_panel") as PanelContainer
	var content := menu.get("detail_content") as VBoxContainer
	if panel == null or content == null:
		push_error("MENU_SMOKE_FAILED: category detail panel is missing")
		quit(1)
		return

	for category in categories:
		menu.call("_show_category", category, false)
		await process_frame
		if str(menu.get("selected_category")) != category:
			push_error("MENU_SMOKE_FAILED: category selection did not update: " + category)
			quit(1)
			return
		if content.get_child_count() == 0:
			push_error("MENU_SMOKE_FAILED: category panel is empty: " + category)
			quit(1)
			return

	var play_button := buttons.get("PLAY") as Button
	if play_button.custom_minimum_size.y < 90.0:
		push_error("MENU_SMOKE_FAILED: primary PLAY action is not prominent")
		quit(1)
		return

	print("MENU_SMOKE_OK: illustrated background loaded; five categories, panel content and connected actions verified")
	menu.queue_free()
	await process_frame
	quit(0)
