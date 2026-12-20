extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested

const INK := Color("#07111c")
const PANEL := Color("#0c1b28")
const CYAN := Color("#27e0cc")
const AMBER := Color("#ffbd69")
const MUTED := Color("#9bb0bd")
const TEXT := Color("#f1f6f4")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var backdrop := ColorRect.new()
	backdrop.name = "NeonBackdrop"
	backdrop.color = INK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)

	# Restrained colour fields make the title screen feel like a night street
	# without competing with the menu text or the skater in the scene behind it.
	var upper_glow := ColorRect.new()
	upper_glow.name = "UpperNeonWash"
	upper_glow.color = Color(0.035, 0.19, 0.22, 0.38)
	upper_glow.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	upper_glow.offset_bottom = 190.0
	upper_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(upper_glow)

	var accent_line := ColorRect.new()
	accent_line.name = "EdgeAccent"
	accent_line.color = Color(0.15, 0.88, 0.78, 0.72)
	accent_line.anchor_left = 0.075
	accent_line.anchor_right = 0.925
	accent_line.offset_top = 34.0
	accent_line.offset_bottom = 36.0
	accent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.add_child(accent_line)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var viewport_size := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.name = "NeonMenuCard"
	panel.custom_minimum_size = Vector2(minf(560.0, viewport_size.x * 0.89), minf(470.0, viewport_size.y * 0.88))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.075, 0.105, 0.985)
	panel_style.border_color = Color("#315565")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(24)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	panel_style.shadow_size = 22
	panel_style.shadow_offset = Vector2(0.0, 8.0)
	panel_style.content_margin_left = 26.0
	panel_style.content_margin_right = 26.0
	panel_style.content_margin_top = 22.0
	panel_style.content_margin_bottom = 20.0
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "MenuContent"
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)

	var overline := Label.new()
	overline.text = "BUENOS AIRES     /     STREET SESSION"
	overline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overline.add_theme_font_size_override("font_size", 11)
	overline.add_theme_color_override("font_color", CYAN)
	column.add_child(overline)

	var title := Label.new()
	title.name = "GameTitle"
	title.text = "NEON PUSH"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", clampi(int(viewport_size.y * 0.073), 34, 58))
	title.add_theme_color_override("font_color", TEXT)
	title.add_theme_color_override("font_shadow_color", Color(0.10, 0.88, 0.78, 0.26))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "OWN THE LINE. OWN THE CITY."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", MUTED)
	column.add_child(subtitle)

	var divider := ColorRect.new()
	divider.name = "MenuDivider"
	divider.color = Color("#274454")
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	column.add_child(divider)

	var section := Label.new()
	section.text = "SELECT YOUR SESSION"
	section.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	section.add_theme_font_size_override("font_size", 10)
	section.add_theme_color_override("font_color", AMBER)
	column.add_child(section)

	_add_menu_button(column, "START SESSION", CYAN, func(): new_game_requested.emit(), true)
	_add_menu_button(column, "LEADERBOARD", Color("#456276"), func(): leaderboard_requested.emit())
	_add_menu_button(column, "CUSTOMIZATION", Color("#56627b"), func(): customization_requested.emit())
	_add_menu_button(column, "EXIT", Color("#8c5157"), func(): exit_requested.emit())

	var footer := Label.new()
	footer.text = "SWIPE TO MOVE   •   OLLIE   •   TRICK   •   GRIND"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 10)
	footer.add_theme_color_override("font_color", Color("#718b99"))
	column.add_child(footer)


func _add_menu_button(parent: VBoxContainer, caption: String, accent: Color, callback: Callable, primary: bool = false) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, clampf(get_viewport_rect().size.y * 0.061, 44.0, 54.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 16 if primary else 15)
	button.add_theme_color_override("font_color", Color("#061720") if primary else TEXT)
	button.add_theme_color_override("font_hover_color", Color("#061720") if primary else Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#061720") if primary else Color("#d9f3ef"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#27e0cc") if primary else Color("#142938")
	normal.border_color = accent if primary else Color("#294656")
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#58f0df") if primary else Color("#1b3748")
	hover.border_color = accent.lightened(0.24)
	hover.set_border_width_all(2)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.16)
	hover.shadow_size = 8
	button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#16b9aa") if primary else Color("#10222e")
	pressed.border_color = accent
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	parent.add_child(button)
