extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested

const ART_PATH := "res://assets/menu/neon_push_menu_art.webp.b64"
const INK := Color("#080d19")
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
	var fallback := ColorRect.new()
	fallback.name = "FallbackBackground"
	fallback.color = INK
	fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fallback)

	var texture := _load_menu_art()
	if texture == null:
		return

	var artwork := TextureRect.new()
	artwork.name = "MenuArtwork"
	artwork.texture = texture
	artwork.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	artwork.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(artwork)

	var tint := ColorRect.new()
	tint.name = "ArtworkTint"
	tint.color = Color(0.025, 0.018, 0.045, 0.12)
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tint)


func _load_menu_art() -> Texture2D:
	if not FileAccess.file_exists(ART_PATH):
		push_error("NEON PUSH menu artwork is missing: " + ART_PATH)
		return null

	var encoded := FileAccess.get_file_as_string(ART_PATH).strip_edges()
	var bytes := Marshalls.base64_to_raw(encoded)
	if bytes.is_empty():
		push_error("NEON PUSH menu artwork could not be decoded from Base64")
		return null

	var image := Image.new()
	var image_error := image.load_webp_from_buffer(bytes)
	if image_error != OK:
		push_error("NEON PUSH menu artwork WebP decode failed: " + str(image_error))
		return null
	if image.get_width() < 700 or image.get_height() < 1200:
		push_error("NEON PUSH menu artwork has an unexpected resolution")
		return null

	return ImageTexture.create_from_image(image)


func _build_brand() -> void:
	var view := get_viewport_rect().size
	var width := view.x
	var height := view.y
	var small_size := clampi(roundi(width * 0.018), 12, 17)
	var logo_size := clampi(roundi(width * 0.115), 68, 106)

	var overline := _make_label(
		"BrandOverline",
		"BUENOS AIRES   /   ARGENTINA       •       STREET CULTURE",
		Vector2(width * 0.075, height * 0.028),
		Vector2(width * 0.86, height * 0.032),
		small_size,
		CYAN
	)
	add_child(overline)

	var neon := _make_label(
		"NeonWord",
		"NEON",
		Vector2(width * 0.065, height * 0.060),
		Vector2(width * 0.80, height * 0.095),
		logo_size,
		WHITE,
		5
	)
	neon.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.58))
	neon.add_theme_constant_override("shadow_offset_x", 3)
	neon.add_theme_constant_override("shadow_offset_y", 5)
	add_child(neon)

	var push := _make_label(
		"PushWord",
		"PUSH",
		Vector2(width * 0.075, height * 0.137),
		Vector2(width * 0.84, height * 0.103),
		clampi(roundi(logo_size * 1.05), 72, 112),
		PINK,
		5
	)
	push.rotation = -0.025
	push.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.64))
	push.add_theme_constant_override("shadow_offset_x", 4)
	push.add_theme_constant_override("shadow_offset_y", 6)
	add_child(push)

	var tagline := _make_label(
		"BrandTagline",
		"SKATE ARCADE     •     OWN THE LINE. OWN THE CITY.",
		Vector2(width * 0.082, height * 0.252),
		Vector2(width * 0.82, height * 0.035),
		clampi(roundi(width * 0.019), 13, 18),
		WHITE
	)
	add_child(tagline)

	var slash := ColorRect.new()
	slash.name = "BrandAccent"
	slash.position = Vector2(width * 0.082, height * 0.291)
	slash.size = Vector2(width * 0.22, maxf(4.0, height * 0.004))
	slash.color = PINK
	slash.rotation = -0.035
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
	panel.anchor_top = 0.655
	panel.anchor_bottom = 0.975
	panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = PANEL
	panel_style.border_color = Color(1.0, 0.30, 0.53, 0.88)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(20)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	panel_style.shadow_size = 22
	panel_style.shadow_offset = Vector2(0.0, 8.0)
	panel_style.content_margin_left = clampf(view.x * 0.036, 20.0, 34.0)
	panel_style.content_margin_right = clampf(view.x * 0.036, 20.0, 34.0)
	panel_style.content_margin_top = clampf(view.y * 0.016, 18.0, 28.0)
	panel_style.content_margin_bottom = clampf(view.y * 0.014, 16.0, 24.0)
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	var content := VBoxContainer.new()
	content.name = "MenuContent"
	content.add_theme_constant_override("separation", clampi(roundi(view.y * 0.009), 10, 15))
	panel.add_child(content)

	var header := HBoxContainer.new()
	header.name = "MenuHeader"
	header.custom_minimum_size.y = 25.0
	content.add_child(header)

	var section := Label.new()
	section.text = "01   /   SELECT YOUR SESSION"
	section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	section.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.018), 12, 16))
	section.add_theme_color_override("font_color", CYAN)
	section.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(section)

	var location := Label.new()
	location.text = "BUENOS AIRES"
	location.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.015), 10, 13))
	location.add_theme_color_override("font_color", MUTED)
	location.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(location)

	_make_button(
		content,
		"StartSessionButton",
		"▶    START SESSION",
		PINK,
		WHITE,
		clampf(view.y * 0.061, 84.0, 104.0),
		clampi(roundi(view.x * 0.027), 20, 26),
		func(): new_game_requested.emit(),
		true
	)

	_make_button(
		content,
		"LeaderboardButton",
		"LEADERBOARD",
		Color("#4b6078"),
		WHITE,
		clampf(view.y * 0.047, 64.0, 78.0),
		clampi(roundi(view.x * 0.021), 16, 20),
		func(): leaderboard_requested.emit()
	)

	_make_button(
		content,
		"CustomizationButton",
		"CUSTOMIZATION",
		Color("#4b6078"),
		WHITE,
		clampf(view.y * 0.047, 64.0, 78.0),
		clampi(roundi(view.x * 0.021), 16, 20),
		func(): customization_requested.emit()
	)

	_make_button(
		content,
		"ExitButton",
		"EXIT",
		Color("#8d4968"),
		MUTED,
		clampf(view.y * 0.034, 48.0, 58.0),
		clampi(roundi(view.x * 0.019), 14, 18),
		func(): exit_requested.emit()
	)

	var footer := Label.new()
	footer.name = "MenuFooter"
	footer.text = "OLLIE     /     FLIP     /     GRIND"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.custom_minimum_size.y = 18.0
	footer.add_theme_font_size_override("font_size", clampi(roundi(view.x * 0.014), 10, 12))
	footer.add_theme_color_override("font_color", Color("#8e9baa"))
	content.add_child(footer)


func _make_button(
	parent: VBoxContainer,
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
