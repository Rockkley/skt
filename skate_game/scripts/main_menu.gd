extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested

const INK := Color("#07111a")
const DEEP := Color("#0a202b")
const CYAN := Color("#29e5d2")
const AMBER := Color("#ffbd69")
const WHITE := Color("#f4f6ef")
const MUTED := Color("#9db3bd")
const PANEL := Color("#0d202d")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()

	var panel := PanelContainer.new()
	panel.name = "MenuPanel"
	panel.anchor_left = 0.565
	panel.anchor_right = 0.955
	panel.anchor_top = 0.035
	panel.anchor_bottom = 0.965
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.065, 0.09, 0.97)
	panel_style.border_color = Color("#2a5862")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(22)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	panel_style.shadow_size = 20
	panel_style.shadow_offset = Vector2(0.0, 7.0)
	panel_style.content_margin_left = 21.0
	panel_style.content_margin_right = 21.0
	panel_style.content_margin_top = 14.0
	panel_style.content_margin_bottom = 14.0
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var column := VBoxContainer.new()
	column.name = "MenuContent"
	column.add_theme_constant_override("separation", 5)
	panel.add_child(column)

	var overline := Label.new()
	overline.text = "STREET SESSION     /     BUENOS AIRES"
	overline.add_theme_font_size_override("font_size", 10)
	overline.add_theme_color_override("font_color", CYAN)
	column.add_child(overline)

	var title := Label.new()
	title.name = "GameTitle"
	title.text = "NEON PUSH"
	title.add_theme_font_size_override("font_size", clampi(int(get_viewport_rect().size.y * 0.105), 34, 52))
	title.add_theme_color_override("font_color", WHITE)
	title.add_theme_color_override("font_shadow_color", Color(0.12, 0.92, 0.82, 0.32))
	title.add_theme_constant_override("shadow_offset_x", 1)
	title.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "OWN THE LINE. OWN THE CITY."
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", MUTED)
	column.add_child(subtitle)

	var divider := ColorRect.new()
	divider.color = Color("#264754")
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	column.add_child(divider)

	var section := Label.new()
	section.text = "CHOOSE YOUR SESSION"
	section.add_theme_font_size_override("font_size", 9)
	section.add_theme_color_override("font_color", AMBER)
	column.add_child(section)

	_add_menu_button(column, "START SESSION", CYAN, func(): new_game_requested.emit(), true)
	_add_menu_button(column, "LEADERBOARD", Color("#456276"), func(): leaderboard_requested.emit())
	_add_menu_button(column, "CUSTOMIZATION", Color("#58657a"), func(): customization_requested.emit())
	_add_menu_button(column, "EXIT", Color("#98575b"), func(): exit_requested.emit())

	var footer := Label.new()
	footer.text = "OLLIE     /     FLIP     /     GRIND"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.add_theme_font_size_override("font_size", 9)
	footer.add_theme_color_override("font_color", Color("#78929d"))
	column.add_child(footer)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	draw_rect(Rect2(Vector2.ZERO, Vector2(w * 0.56, h)), DEEP)

	# Perspective grid and layered quarter-pipe curves.
	for index in range(13):
		var x := float(index) * w * 0.047
		draw_line(Vector2(x, 0.0), Vector2(x - w * 0.12, h), Color(0.22, 0.53, 0.58, 0.11), 1.0, true)
	for index in range(8):
		var y := h * (0.20 + float(index) * 0.105)
		draw_line(Vector2(0.0, y), Vector2(w * 0.55, y), Color(0.28, 0.55, 0.60, 0.10), 1.0, true)
	draw_rect(Rect2(Vector2(w * 0.045, h * 0.075), Vector2(w * 0.46, 2.0)), Color(0.16, 0.90, 0.82, 0.65))
	draw_arc(Vector2(w * 0.32, h * 0.55), minf(w * 0.31, h * 0.78), -2.9, 0.9, 72, Color(0.17, 0.88, 0.80, 0.24), 2.0, true)
	draw_arc(Vector2(w * 0.32, h * 0.55), minf(w * 0.25, h * 0.62), -2.9, 0.9, 72, Color(1.0, 0.71, 0.39, 0.12), 1.0, true)

	# Stylised night-city skyline.
	var skyline := PackedVector2Array([
		Vector2(0.0, h * 0.56), Vector2(w * 0.075, h * 0.48),
		Vector2(w * 0.12, h * 0.53), Vector2(w * 0.19, h * 0.41),
		Vector2(w * 0.25, h * 0.50), Vector2(w * 0.33, h * 0.37),
		Vector2(w * 0.40, h * 0.50), Vector2(w * 0.53, h * 0.43),
		Vector2(w * 0.56, h), Vector2(0.0, h)
	])
	draw_colored_polygon(skyline, Color(0.035, 0.105, 0.14, 0.82))
	for index in range(17):
		var x := w * (0.025 + float(index) * 0.029)
		var y := h * (0.60 + fposmod(float(index) * 0.117, 0.29))
		draw_rect(Rect2(Vector2(x, y), Vector2(3.0, 4.0)), Color(0.96, 0.62, 0.31, 0.38))

	# Motion trails behind the rider.
	for index in range(5):
		var y := h * (0.36 + float(index) * 0.075)
		draw_line(Vector2(w * 0.045, y), Vector2(w * (0.19 + float(index % 2) * 0.07), y - h * 0.07), Color(0.18, 0.88, 0.82, 0.28), 2.0, true)

	# Original vector skater illustration.
	var head := Vector2(w * 0.315, h * 0.245)
	draw_circle(head, h * 0.058, Color("#f1bc88"))
	draw_circle(head + Vector2(-h * 0.012, -h * 0.008), h * 0.058, Color("#24313a"))
	draw_colored_polygon(PackedVector2Array([
		Vector2(w * 0.285, h * 0.31), Vector2(w * 0.355, h * 0.32),
		Vector2(w * 0.385, h * 0.50), Vector2(w * 0.30, h * 0.54),
		Vector2(w * 0.265, h * 0.42)
	]), Color("#e5a35f"))
	draw_line(Vector2(w * 0.285, h * 0.365), Vector2(w * 0.205, h * 0.43), Color("#e5a35f"), maxf(5.0, h * 0.025), true)
	draw_line(Vector2(w * 0.36, h * 0.37), Vector2(w * 0.445, h * 0.31), Color("#e5a35f"), maxf(5.0, h * 0.025), true)
	draw_line(Vector2(w * 0.31, h * 0.52), Vector2(w * 0.255, h * 0.68), Color("#273d50"), maxf(7.0, h * 0.035), true)
	draw_line(Vector2(w * 0.35, h * 0.50), Vector2(w * 0.41, h * 0.65), Color("#273d50"), maxf(7.0, h * 0.035), true)
	draw_line(Vector2(w * 0.255, h * 0.68), Vector2(w * 0.19, h * 0.73), Color("#f1bc88"), maxf(5.0, h * 0.022), true)
	draw_line(Vector2(w * 0.41, h * 0.65), Vector2(w * 0.465, h * 0.70), Color("#f1bc88"), maxf(5.0, h * 0.022), true)
	var deck := PackedVector2Array([
		Vector2(w * 0.17, h * 0.79), Vector2(w * 0.47, h * 0.72),
		Vector2(w * 0.485, h * 0.755), Vector2(w * 0.185, h * 0.825)
	])
	draw_colored_polygon(deck, Color("#f2b45f"))
	draw_polyline(PackedVector2Array([deck[0], deck[1], deck[2], deck[3], deck[0]]), Color("#ffe1a6"), 2.0, true)
	draw_circle(Vector2(w * 0.225, h * 0.84), h * 0.027, Color("#101b23"))
	draw_circle(Vector2(w * 0.43, h * 0.785), h * 0.027, Color("#101b23"))
	draw_circle(Vector2(w * 0.225, h * 0.84), h * 0.010, Color("#b9c7c4"))
	draw_circle(Vector2(w * 0.43, h * 0.785), h * 0.010, Color("#b9c7c4"))

	draw_string(ThemeDB.fallback_font, Vector2(w * 0.065, h * 0.17), "01 / STREET CULTURE", HORIZONTAL_ALIGNMENT_LEFT, -1, clampi(int(h * 0.027), 10, 15), CYAN)
	draw_string(ThemeDB.fallback_font, Vector2(w * 0.065, h * 0.91), "PUSH HARD. LAND CLEAN.", HORIZONTAL_ALIGNMENT_LEFT, -1, clampi(int(h * 0.026), 10, 14), MUTED)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _add_menu_button(parent: VBoxContainer, caption: String, accent: Color, callback: Callable, primary: bool = false) -> void:
	var button := Button.new()
	button.name = caption.replace(" ", "") + "Button"
	button.text = caption
	var view_height := get_viewport_rect().size.y
	button.custom_minimum_size = Vector2(0.0, clampf(view_height * (0.13 if primary else 0.105), 38.0, 64.0))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", 16 if primary else 13)
	button.add_theme_color_override("font_color", Color("#071820") if primary else WHITE)
	button.add_theme_color_override("font_hover_color", Color("#071820") if primary else Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#071820") if primary else Color("#d9f3ef"))

	var normal := StyleBoxFlat.new()
	normal.bg_color = CYAN if primary else PANEL
	normal.border_color = accent
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#64f1e0") if primary else Color("#173b49")
	hover.border_color = accent.lightened(0.22)
	hover.set_border_width_all(2)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.22)
	hover.shadow_size = 8
	button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#18b8aa") if primary else Color("#102632")
	pressed.border_color = accent
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	parent.add_child(button)
