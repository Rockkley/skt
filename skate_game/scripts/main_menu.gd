extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested

const INK := Color("#080d19")
const ART_PATH := "res://assets/menu/neon_menu_art.webp"
const WHITE := Color("#fff8f2")
const PINK := Color("#ff3f83")
const CYAN := Color("#38ead6")
const MUTED := Color("#b5bdcc")
const PANEL := Color(0.025, 0.035, 0.075, 0.95)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_background()
	_build_brand()
	_build_menu()


func _build_background() -> void:
	var artwork := TextureRect.new()
	artwork.name = "MenuArtwork"
	artwork.texture = load(ART_PATH) as Texture2D
	if artwork.texture == null:
		push_error("MAIN_MENU_FAILED: missing or unreadable artwork at " + ART_PATH)
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)

	var tint := ColorRect.new()
	tint.name = "ArtworkTint"
	tint.color = Color(0.012, 0.018, 0.04, 0.12)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)

func _build_brand() -> void:
	var view := get_viewport_rect().size
	var width := view.x
	var height := view.y
	var logo_x := width * 0.535
	var logo_w := width * 0.405

	var overline := _make_label(
		"BrandOverline",
		"BUENOS AIRES   /   ARGENTINA",
		Vector2(logo_x, height * 0.035),
		Vector2(logo_w, height * 0.025),
		clampi(roundi(width * 0.016), 12, 15),
		CYAN
	)
	add_child(overline)

	var neon := _make_label(
		"NeonWord",
		"NEON",
		Vector2(logo_x - width * 0.012, height * 0.068),
		Vector2(logo_w + width * 0.012, height * 0.062),
		clampi(roundi(width * 0.087), 54, 78),
		WHITE,
		5
	)
	neon.add_theme_color_override("font_shadow_color", Color(0.015, 0.01, 0.035, 0.85))
	neon.add_theme_constant_override("shadow_offset_x", 3)
	neon.add_theme_constant_override("shadow_offset_y", 4)
	add_child(neon)

	var push := _make_label(
		"PushWord",
		"PUSH",
		Vector2(logo_x + width * 0.018, height * 0.135),
		Vector2(logo_w, height * 0.068),
		clampi(roundi(width * 0.093), 58, 84),
		PINK,
		5
	)
	push.rotation = -0.035
	push.add_theme_color_override("font_shadow_color", Color(0.015, 0.01, 0.035, 0.9))
	push.add_theme_constant_override("shadow_offset_x", 4)
	push.add_theme_constant_override("shadow_offset_y", 5)
	add_child(push)

	var tagline := _make_label(
		"BrandTagline",
		"SKATE ARCADE   /   OWN THE LINE.",
		Vector2(logo_x + width * 0.018, height * 0.215),
		Vector2(logo_w, height * 0.032),
		clampi(roundi(width * 0.016), 11, 15),
		WHITE
	)
	add_child(tagline)

	var slash := ColorRect.new()
	slash.name = "BrandAccent"
	slash.position = Vector2(logo_x + width * 0.018, height * 0.251)
	slash.size = Vector2(logo_w * 0.65, maxf(4.0, height * 0.004))
	slash.color = PINK
	slash.rotation = -0.025
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(slash)

func _make_label(
	node_name: String,
	caption: String,
	label_position: Vector2,
	label_size: Vector2,
	font_size: int,
	font_color: Color,
	outline_size: int = 0
) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = caption
	label.position = label_position
	label.size = label_size
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", font_color)
	label.add_theme_color_override("font_outline_color", Color(0.025, 0.025, 0.04, 0.95))
	label.add_theme_constant_override("outline_size", outline_size)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _build_menu() -> void:
	var view := get_viewport_rect().size
	var panel := PanelContainer.new()
	panel.name = "MenuPanel"
	panel.anchor_left = 0.045
	panel.anchor_right = 0.955
	panel.anchor_top = 0.675
	panel.anchor_bottom = 0.985
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.018, 0.027, 0.058, 0.93)
	panel_style.border_color = Color(1.0, 0.25, 0.50, 0.94)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.52)
	panel_style.shadow_size = 24
	panel_style.shadow_offset = Vector2(0.0, 8.0)
	panel_style.content_margin_left = clampf(view.x * 0.034, 20.0, 32.0)
	panel_style.content_margin_right = clampf(view.x * 0.034, 20.0, 32.0)
	panel_style.content_margin_top = clampf(view.y * 0.012, 16.0, 24.0)
	panel_style.content_margin_bottom = clampf(view.y * 0.010, 14.0, 20.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var content := VBoxContainer.new()
	content.name = "MenuContent"
	content.add_theme_constant_override("separation", clampi(roundi(view.y * 0.006), 7, 10))
	panel.add_child(content)

	var header := HBoxContainer.new()
	header.name = "MenuHeader"
	header.custom_minimum_size.y = 24.0
	content.add_child(header)

	var section := Label.new()
	section.text = "01   /   SELECT YOUR SESSION"
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.018), 12, 16))
	section.add_theme_color_override("font_color", CYAN)
	section.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(section)

	var location := Label.new()
	location.text = "STREET MODE"
	location.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.014), 10, 13))
	location.add_theme_color_override("font_color", MUTED)
	location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(location)

	_make_button(
		content,
		"StartSessionButton",
		"▶    START SESSION",
		PINK,
		WHITE,
		clampf(view.y * 0.050, 74.0, 86.0),
		clampi(roundi(view.x * 0.027), 20, 25),
		func(): new_game_requested.emit(),
		true
	)

	var secondary := HBoxContainer.new()
	secondary.name = "SecondaryActions"
	secondary.add_theme_constant_override("separation", 10)
	content.add_child(secondary)
	_make_button(
		secondary,
		"LeaderboardButton",
		"LEADERBOARD",
		Color("#ff4d91"),
		WHITE,
		clampf(view.y * 0.043, 60.0, 70.0),
		clampi(roundi(view.x * 0.018), 13, 17),
		func(): leaderboard_requested.emit()
	)
	_make_button(
		secondary,
		"CustomizationButton",
		"CUSTOMIZATION",
		Color("#62728e"),
		WHITE,
		clampf(view.y * 0.043, 60.0, 70.0),
		clampi(roundi(view.x * 0.018), 13, 17),
		func(): customization_requested.emit()
	)

	_make_button(
		content,
		"ExitButton",
		"EXIT",
		Color("#7b5572"),
		MUTED,
		clampf(view.y * 0.033, 46.0, 54.0),
		clampi(roundi(view.x * 0.017), 12, 15),
		func(): exit_requested.emit()
	)

	var footer := Label.new()
	footer.name = "MenuFooter"
	footer.text = "OLLIE     /     FLIP     /     GRIND"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.custom_minimum_size.y = 15.0
	footer.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.013), 9, 11))
	footer.add_theme_color_override("font_color", Color("#9ba8bc"))
	content.add_child(footer)

func _make_button(
	parent: Container,
	node_name: String,
	caption: String,
	accent: Color,
	font_color: Color,
	button_height: float,
	font_size: int,
	callback: Callable,
	primary: bool = false
) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, button_height)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_color_override("font_outline_color", Color(0.02, 0.02, 0.04, 0.9))
	button.add_theme_constant_override("outline_size", 1)

	var normal := StyleBoxFlat.new()
	normal.bg_color = accent if primary else Color(0.045, 0.075, 0.12, 0.94)
	normal.border_color = Color(1.0, 0.70, 0.78, 0.82) if primary else accent
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(12 if primary else 10)
	normal.content_margin_left = 18.0
	normal.content_margin_right = 18.0
	normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.20 if primary else 0.0)
	normal.shadow_size = 10 if primary else 0
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#ff6098") if primary else Color("#172d49")
	hover.border_color = WHITE if primary else accent.lightened(0.3)
	hover.set_border_width_all(2)
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.30)
	hover.shadow_size = 12
	button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#d92c6b") if primary else Color("#10243b")
	pressed.border_color = accent
	button.add_theme_stylebox_override("pressed", pressed)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button
