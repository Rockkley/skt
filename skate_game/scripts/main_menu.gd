extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.018, 0.028, 0.043, 0.94)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var viewport_size := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(minf(560.0, viewport_size.x * 0.84), minf(380.0, viewport_size.y * 0.96))
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.065, 0.085, 0.105, 0.98)
	panel_style.border_color = Color("#8fb3a5")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(26)
	panel_style.content_margin_left = 44.0
	panel_style.content_margin_right = 44.0
	panel_style.content_margin_top = 38.0
	panel_style.content_margin_bottom = 38.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var title := Label.new()
	title.text = "NEON PUSH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", clampi(int(viewport_size.y * 0.12), 34, 50))
	title.add_theme_color_override("font_color", Color("#f5ead8"))
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "ISOMETRIC SKATE RUNNER  /  BUENOS AIRES"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color("#9db5ac"))
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 3.0)
	column.add_child(spacer)

	_add_menu_button(column, "NEW GAME", Color("#4c9788"), func(): new_game_requested.emit())
	_add_menu_button(column, "LEADERBOARD", Color("#53697a"), func(): leaderboard_requested.emit())
	_add_menu_button(column, "CUSTOMIZATION", Color("#665e7c"), func(): customization_requested.emit())
	_add_menu_button(column, "EXIT", Color("#704d4b"), func(): exit_requested.emit())

	var footer := Label.new()
	footer.text = "SWIPE TO MOVE  ·  OLLIE  ·  TRICK  ·  GRIND"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color("#879a95"))
	column.add_child(footer)


func _add_menu_button(parent: VBoxContainer, caption: String, color: Color, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	var viewport_height := get_viewport_rect().size.y
	button.custom_minimum_size = Vector2(0.0, clampf(viewport_height * 0.135, 42.0, 54.0))
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", Color("#fff7ea"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = color
	normal.set_corner_radius_all(16)
	normal.set_border_width_all(1)
	normal.border_color = color.lightened(0.28)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = color.darkened(0.18)
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	parent.add_child(button)
