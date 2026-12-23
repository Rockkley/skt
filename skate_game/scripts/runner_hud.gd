extends CanvasLayer
class_name RunnerHUD

var ui_root: Control
var hud_root: Control
var title_overlay: Control
var pause_overlay: Control
var game_over_overlay: Control
var score_label: Label
var coins_label: Label
var distance_label: Label
var lives_label: Label
var best_label: Label
var state_label: Label
var message_label: Label

func setup(viewport: Vector2, on_pause: Callable, on_start: Callable, on_resume: Callable, on_menu: Callable) -> void:
	layer = 20
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ui_root)

	hud_root = Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud_root)

	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(24.0, 24.0)
	hud_panel.size = Vector2(viewport.x - 48.0, 142.0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.075, 0.095, 0.82), 22, 4, Color(0.76, 0.84, 0.78, 0.24)))
	hud_root.add_child(hud_panel)

	score_label = _label(hud_root, "SCORE 000000", Vector2(50.0, 35.0), Vector2(380.0, 54.0), 34, Color("#fff3df"), HORIZONTAL_ALIGNMENT_LEFT)
	coins_label = _label(hud_root, "COINS  0", Vector2(52.0, 94.0), Vector2(190.0, 42.0), 22, Color("#f4c96a"), HORIZONTAL_ALIGNMENT_LEFT)
	distance_label = _label(hud_root, "0 m", Vector2(260.0, 94.0), Vector2(150.0, 42.0), 22, Color("#c9dfd9"), HORIZONTAL_ALIGNMENT_LEFT)
	best_label = _label(hud_root, "BEST  0", Vector2(435.0, 94.0), Vector2(210.0, 42.0), 20, Color("#c4b4d9"), HORIZONTAL_ALIGNMENT_LEFT)
	lives_label = _label(hud_root, "♥  ♥  ♥", Vector2(viewport.x - 205.0, 42.0), Vector2(118.0, 44.0), 25, Color("#f17c72"), HORIZONTAL_ALIGNMENT_CENTER)
	_button(hud_root, "Ⅱ", Rect2(viewport.x - 78.0, 48.0, 58.0, 58.0), Color("#58697a"), 26, on_pause)
	state_label = _label(hud_root, "SPEED 45 KM/H", Vector2(650.0, 94.0), Vector2(maxf(130.0, viewport.x - 820.0), 42.0), 16, Color("#e2c7a7"), HORIZONTAL_ALIGNMENT_LEFT)

	message_label = _label(hud_root, "", Vector2(viewport.x * 0.08, viewport.y * 0.27), Vector2(viewport.x * 0.84, 64.0), 30, Color("#fff1c8"), HORIZONTAL_ALIGNMENT_CENTER)
	message_label.add_theme_color_override("font_shadow_color", Color(0.1, 0.04, 0.02, 0.8))
	message_label.add_theme_constant_override("shadow_offset_x", 2)
	message_label.add_theme_constant_override("shadow_offset_y", 3)

	title_overlay = _build_overlay(
		"NEON PUSH",
		"ISOMETRIC SKATE RUNNER\n\nSwipe left / right to change one lane\nSwipe up to ollie\nSwipe down and hold to crouch · release to stand\nDiagonal swipe in the air to perform a trick",
		"START RUN",
		on_start,
		viewport
	)
	pause_overlay = _build_overlay(
		"PAUSED",
		"Take a breath. Your run is waiting.",
		"RESUME",
		on_resume,
		viewport,
		"RESTART",
		on_start
	)
	game_over_overlay = _build_overlay(
		"SESSION WIPED",
		"Your score: 0",
		"RESTART",
		on_start,
		viewport,
		"MAIN MENU",
		on_menu
	)

func show_title() -> void:
	title_overlay.visible = true
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = false

func show_running() -> void:
	title_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = true

func show_paused() -> void:
	title_overlay.visible = false
	pause_overlay.visible = true
	game_over_overlay.visible = false
	hud_root.visible = false

func show_game_over(score: int, distance: int, coins: int) -> void:
	hud_root.visible = false
	title_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = true
	var labels := game_over_overlay.find_children("*", "Label", true, false)
	for item in labels:
		var label := item as Label
		if label.text.begins_with("Your score:"):
			label.text = "Your score: %d\nDistance: %d m · Coins: %d" % [score, distance, coins]

func update_hud(score: int, coins: int, distance: float, best_score: int, lives: int, show_speed: bool, speed: float, message: String, message_visible: bool) -> void:
	score_label.text = "SCORE  %06d" % score
	coins_label.text = "COINS  %d" % coins
	distance_label.text = "%d m" % int(distance)
	best_label.text = "BEST  %d" % maxi(best_score, score)
	lives_label.text = "♥  ".repeat(lives) + "♡  ".repeat(3 - lives)
	message_label.text = message
	message_label.visible = message_visible
	if show_speed:
		state_label.text = "SPEED  %d KM/H" % int(speed * 3.6)

func set_message(value: String, visible: bool = true) -> void:
	message_label.text = value
	message_label.visible = visible

func _build_overlay(title_text: String, subtitle_text: String, primary_text: String, primary_action: Callable, viewport: Vector2, secondary_text: String = "", secondary_action: Callable = Callable()) -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color(0.025, 0.035, 0.055, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)

	var panel := PanelContainer.new()
	panel.position = Vector2(viewport.x * 0.075, viewport.y * 0.29)
	panel.size = Vector2(viewport.x * 0.85, viewport.y * 0.42)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.075, 0.10, 0.13, 0.96), 30, 2, Color(0.79, 0.78, 0.66, 0.38)))
	overlay.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 58 if title_text == "NEON PUSH" else 48)
	title.add_theme_color_override("font_color", Color("#fff1df"))
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.text = subtitle_text
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 22)
	subtitle.add_theme_color_override("font_color", Color("#c7d7d0"))
	column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
	column.add_child(spacer)

	var primary := Button.new()
	primary.text = primary_text
	primary.custom_minimum_size = Vector2(0.0, 88.0)
	primary.add_theme_font_size_override("font_size", 28)
	_style_button(primary, Color("#4f9c8f"))
	primary.pressed.connect(primary_action)
	column.add_child(primary)

	if not secondary_text.is_empty() and secondary_action.is_valid():
		var secondary := Button.new()
		secondary.text = secondary_text
		secondary.custom_minimum_size = Vector2(0.0, 68.0)
		secondary.add_theme_font_size_override("font_size", 22)
		_style_button(secondary, Color("#59697a"))
		secondary.pressed.connect(secondary_action)
		column.add_child(secondary)
	return overlay

func _panel_style(color: Color, radius: int, border_width: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.border_color = border_color
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	return style

func _style_button(button: Button, base_color: Color) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", Color("#fff6e8"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	var normal := _panel_style(base_color, 20, 2, base_color.lightened(0.30))
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base_color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base_color.darkened(0.18)
	button.add_theme_stylebox_override("pressed", pressed)

func _label(parent: Control, text_value: String, position_value: Vector2, size_value: Vector2, font_size: int, color: Color, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, text_value: String, rect: Rect2, color: Color, font_size: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", font_size)
	_style_button(button, color)
	button.pressed.connect(action)
	parent.add_child(button)
	return button
