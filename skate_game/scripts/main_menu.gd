extends Control

signal new_game_requested
signal leaderboard_requested
signal customization_requested
signal exit_requested
signal camera_settings_requested
signal trick_selected(trick_name: String)

const ART_ROOT := "res://assets/menu/"
const BACKGROUND_PATH := ART_ROOT + "menu_background.webp"
const CHARACTER_ATLAS_PATH := ART_ROOT + "menu_character_atlas.webp"
const CHARACTER_ATLAS_CELL := Vector2(400.0, 650.0)
# The committed menu artwork is a composed scene with the rider already integrated.
# Do not layer missing per-category cutouts on top of the same skater.
const SPRITE_PATHS := {
	"PLAY": 0,
	"SKATER": 2,
	"TRICKS": 1,
	"PROGRESS": 0,
	"OPTIONS": 2
}
const WHITE := Color("#fff7f2")
const PINK := Color("#ff347d")
const PINK_LIGHT := Color("#ff82b1")
const CYAN := Color("#71e8ec")
const GOLD := Color("#ffc45b")
const MUTED := Color("#b7b7c9")
const DARK := Color("#0b1022")
const TRICK_NAMES := ["OLLIE", "KICKFLIP", "HEELFLIP", "POP SHOVE-IT", "360 FLIP", "BACKSIDE 180", "360 OLLIE", "HARDFLIP"]

var viewport_size := Vector2(900.0, 1600.0)
var background_art: TextureRect
var character_art: TextureRect
var character_glow: ColorRect
var brand_title: VBoxContainer
var detail_panel: PanelContainer
var detail_content: VBoxContainer
var category_buttons: Dictionary = {}
var selected_category := "PLAY"
var selected_trick := "OLLIE"
var best_score := 0
var recent_scores: Array = []
var sfx_enabled := true
var master_volume := 0.8
var selected_level := "RIVERSIDE PARK"
var total_score_value: Label
var hover_stream: AudioStreamWAV
var click_stream: AudioStreamWAV
var confirm_stream: AudioStreamWAV
var hover_player: AudioStreamPlayer
var click_player: AudioStreamPlayer
var transition_tween: Tween


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	viewport_size = get_viewport_rect().size
	if viewport_size.x < 100.0 or viewport_size.y < 100.0:
		viewport_size = Vector2(900.0, 1600.0)
	_build_sounds()
	_build_background()
	_build_character()
	_build_brand()
	_build_utility_buttons()
	_build_navigation()
	_build_detail_panel()
	_build_score_panel()
	_build_ambient_particles()
	_show_category("PLAY", false)


func _build_sounds() -> void:
	hover_stream = _make_tone(920.0, 680.0, 0.045, 0.08)
	click_stream = _make_tone(560.0, 980.0, 0.095, 0.20)
	confirm_stream = _make_tone(420.0, 1160.0, 0.15, 0.24)
	hover_player = AudioStreamPlayer.new()
	hover_player.name = "UIHoverSound"
	hover_player.bus = "Master"
	add_child(hover_player)
	click_player = AudioStreamPlayer.new()
	click_player.name = "UIClickSound"
	click_player.bus = "Master"
	add_child(click_player)


func _make_tone(start_frequency: float, end_frequency: float, duration: float, peak: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var count := maxi(1, int(sample_rate * duration))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var frequency := lerpf(start_frequency, end_frequency, t)
		phase += TAU * frequency / float(sample_rate)
		var envelope := pow(1.0 - t, 1.7) * minf(1.0, float(i) / 18.0)
		var fundamental := sin(phase)
		var harmonic := sin(phase * 2.01) * 0.18
		var sample := clampf((fundamental + harmonic) * envelope * peak, -1.0, 1.0)
		pcm.encode_s16(i * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream


func _play_ui_sound(kind: int = 1) -> void:
	if not sfx_enabled:
		return
	var player := hover_player if kind == 0 else click_player
	if not is_instance_valid(player):
		return
	player.stream = hover_stream if kind == 0 else (confirm_stream if kind == 2 else click_stream)
	player.volume_db = linear_to_db(maxf(master_volume, 0.001))
	player.play()


func _build_background() -> void:
	background_art = TextureRect.new()
	background_art.name = "MenuArtwork"
	background_art.texture = load(BACKGROUND_PATH) as Texture2D
	if background_art.texture == null:
		push_error("MAIN_MENU_FAILED: missing skatepark background " + BACKGROUND_PATH)
	background_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_art.offset_left = -8.0
	background_art.offset_top = -8.0
	background_art.offset_right = 8.0
	background_art.offset_bottom = 8.0
	background_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	background_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background_art)

	var shade := ColorRect.new()
	shade.name = "AtmosphereShade"
	shade.color = Color(0.018, 0.018, 0.055, 0.18)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	var left_vignette := ColorRect.new()
	left_vignette.name = "LeftEdgeVignette"
	left_vignette.position = Vector2.ZERO
	left_vignette.size = Vector2(viewport_size.x * 0.15, viewport_size.y)
	left_vignette.color = Color(0.015, 0.012, 0.035, 0.25)
	left_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left_vignette)

	var drift := create_tween().set_loops()
	drift.tween_property(background_art, "scale", Vector2(1.035, 1.035), 12.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drift.tween_property(background_art, "scale", Vector2(1.015, 1.015), 12.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _build_character() -> void:
	character_glow = ColorRect.new()
	character_glow.name = "CharacterGlow"
	character_glow.position = Vector2(-42.0, viewport_size.y * 0.31)
	character_glow.size = Vector2(viewport_size.x * 0.63, viewport_size.y * 0.55)
	character_glow.color = Color(1.0, 0.12, 0.43, 0.11)
	character_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(character_glow)

	character_art = TextureRect.new()
	character_art.name = "CharacterArtwork"
	character_art.texture = _make_character_texture("PLAY")
	character_art.visible = true
	character_art.position = Vector2(-28.0, viewport_size.y * 0.29)
	character_art.size = Vector2(viewport_size.x * 0.62, viewport_size.y * 0.61)
	character_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	character_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	character_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	character_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	character_art.pivot_offset = character_art.size * 0.5
	character_art.modulate.a = 0.0
	add_child(character_art)
	var intro := create_tween()
	intro.tween_property(character_art, "modulate:a", 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro.parallel().tween_property(character_art, "position:y", viewport_size.y * 0.265, 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var idle := create_tween().set_loops()
	idle.tween_property(character_art, "position:y", character_art.position.y - 9.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	idle.tween_property(character_art, "position:y", character_art.position.y, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _build_brand() -> void:
	var crown := _make_label("CrownMark", "♛", Vector2(24.0, 8.0), Vector2(120.0, 70.0), 64, GOLD, 1)
	crown.rotation = -0.08
	add_child(crown)
	brand_title = VBoxContainer.new()
	brand_title.name = "BrandTitle"
	brand_title.position = Vector2(30.0, 72.0)
	brand_title.size = Vector2(viewport_size.x * 0.52, 260.0)
	brand_title.add_theme_constant_override("separation", -28)
	brand_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(brand_title)

	var neon := Label.new()
	neon.name = "NeonWord"
	neon.text = "NEON"
	neon.add_theme_font_size_override("font_size", clampi(roundi(viewport_size.x * 0.104), 76, 106))
	neon.add_theme_color_override("font_color", WHITE)
	neon.add_theme_color_override("font_outline_color", Color("#171326"))
	neon.add_theme_constant_override("outline_size", 5)
	neon.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.04, 0.8))
	neon.add_theme_constant_override("shadow_offset_x", 4)
	neon.add_theme_constant_override("shadow_offset_y", 5)
	brand_title.add_child(neon)

	var push := Label.new()
	push.name = "PushWord"
	push.text = "PUSH"
	push.add_theme_font_size_override("font_size", clampi(roundi(viewport_size.x * 0.112), 82, 112))
	push.add_theme_color_override("font_color", PINK)
	push.add_theme_color_override("font_outline_color", Color("#171326"))
	push.add_theme_constant_override("outline_size", 5)
	push.add_theme_color_override("font_shadow_color", Color(0.02, 0.01, 0.04, 0.85))
	push.add_theme_constant_override("shadow_offset_x", 4)
	push.add_theme_constant_override("shadow_offset_y", 6)
	push.rotation = -0.035
	brand_title.add_child(push)

	var sub := Label.new()
	sub.name = "ArcadeSubtitle"
	sub.text = "／ SKATE ARCADE ／"
	sub.add_theme_font_size_override("font_size", clampi(roundi(viewport_size.x * 0.023), 17, 22))
	sub.add_theme_color_override("font_color", WHITE)
	sub.add_theme_color_override("font_outline_color", Color("#1c1428"))
	sub.add_theme_constant_override("outline_size", 2)
	brand_title.add_child(sub)

	var underline := ColorRect.new()
	underline.name = "BrandSlash"
	underline.position = Vector2(34.0, 325.0)
	underline.size = Vector2(viewport_size.x * 0.40, 5.0)
	underline.rotation = -0.035
	underline.color = PINK
	underline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(underline)


func _build_utility_buttons() -> void:
	var right := viewport_size.x - 24.0
	var y := 34.0
	var icon_specs := [
		{"name":"GamepadShortcut", "caption":"⌘", "signal":"custom"},
		{"name":"LeaderboardShortcut", "caption":"▥", "signal":"leaderboard"},
		{"name":"SettingsShortcut", "caption":"⚙", "signal":"options"}
	]
	var index := 0
	for spec in icon_specs:
		var button := _make_styled_button(
			str(spec["name"]),
			str(spec["caption"]),
			Color(0.055, 0.045, 0.11, 0.82),
			Color("#d8d4ef"),
			Color("#bc64cd"),
			64.0,
			48
		)
		button.position = Vector2(right - float(2 - index) * 76.0 - 64.0, y)
		button.size = Vector2(64.0, 64.0)
		add_child(button)
		match str(spec["signal"]):
			"leaderboard":
				button.pressed.connect(func(): _play_ui_sound(1); leaderboard_requested.emit())
			"options":
				button.pressed.connect(func(): _play_ui_sound(1); _show_category("OPTIONS"))
			_:
				button.pressed.connect(func(): _play_ui_sound(1); customization_requested.emit())
		index += 1


func _build_navigation() -> void:
	var nav_x := viewport_size.x * 0.515
	var nav_w := viewport_size.x * 0.455
	var nav_y := viewport_size.y * 0.285
	var play_height := clampf(viewport_size.y * 0.071, 100.0, 122.0)
	var category_height := clampf(viewport_size.y * 0.055, 78.0, 92.0)

	var play := _make_styled_button("PlayButton", "▶   PLAY", PINK, WHITE, Color("#ff95ba"), play_height, 34)
	play.position = Vector2(nav_x, nav_y)
	play.size = Vector2(nav_w, play_height)
	play.rotation = -0.012
	play.pressed.connect(func(): _play_ui_sound(2); _show_category("PLAY"))
	_add_button_hover(play)
	add_child(play)
	category_buttons["PLAY"] = play

	var labels := [
		{"key":"SKATER", "text":"♟   SKATER", "accent":Color("#e24a9b")},
		{"key":"TRICKS", "text":"✦   TRICKS", "accent":Color("#f0a33c")},
		{"key":"PROGRESS", "text":"♛   PROGRESS", "accent":GOLD},
		{"key":"OPTIONS", "text":"⚒   OPTIONS", "accent":CYAN}
	]
	var y := nav_y + play_height + 16.0
	for item in labels:
		var button := _make_styled_button(
			str(item["key"]) + "Button",
			str(item["text"]),
			Color(0.035, 0.035, 0.085, 0.92),
			WHITE,
			item["accent"],
			category_height,
			clampi(roundi(viewport_size.x * 0.026), 19, 23)
		)
		button.position = Vector2(nav_x + 4.0, y)
		button.size = Vector2(nav_w - 4.0, category_height)
		button.rotation = 0.006 if int(y / category_height) % 2 == 0 else -0.008
		button.pressed.connect(func(): _play_ui_sound(1); _show_category(str(item["key"])))
		_add_button_hover(button)
		add_child(button)
		category_buttons[str(item["key"])] = button
		y += category_height + 12.0

	var footer := _make_label(
		"ButtonFooter",
		"OLLIE   /   FLIP   /   GRIND   /   LAND",
		Vector2(nav_x + 8.0, y + 3.0),
		Vector2(nav_w - 12.0, 24.0),
		clampi(roundi(viewport_size.x * 0.016), 12, 15),
		Color("#dfcbdc")
	)
	add_child(footer)

	var play_style := (play.get_theme_stylebox("normal") as StyleBoxFlat)
	if play_style != null:
		var pulse := create_tween().set_loops()
		pulse.tween_property(play, "scale", Vector2(1.025, 1.025), 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pulse.tween_property(play, "scale", Vector2.ONE, 0.85).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _make_styled_button(
	node_name: String,
	caption: String,
	fill: Color,
	font_color: Color,
	accent: Color,
	button_height: float,
	font_size: int
) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, button_height)
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", font_color)
	button.add_theme_color_override("font_hover_color", WHITE)
	button.add_theme_color_override("font_pressed_color", WHITE)
	button.add_theme_color_override("font_outline_color", Color("#150e22"))
	button.add_theme_constant_override("outline_size", 2)

	var normal := StyleBoxFlat.new()
	normal.bg_color = fill
	normal.border_color = accent
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(15)
	normal.content_margin_left = 16.0
	normal.content_margin_right = 16.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	normal.shadow_color = Color(accent.r, accent.g, accent.b, 0.38)
	normal.shadow_size = 12
	normal.shadow_offset = Vector2(0.0, 4.0)
	button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.darkened(0.38)
	hover.border_color = WHITE
	hover.set_border_width_all(3)
	hover.shadow_size = 18
	hover.shadow_color = Color(accent.r, accent.g, accent.b, 0.72)
	button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.50)
	pressed.border_color = WHITE
	pressed.set_border_width_all(3)
	button.add_theme_stylebox_override("pressed", pressed)
	return button


func _add_button_hover(button: Button) -> void:
	button.mouse_entered.connect(func():
		_play_ui_sound(0)
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2(1.035, 1.035), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)
	button.mouse_exited.connect(func():
		var tween := create_tween()
		tween.tween_property(button, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func _build_detail_panel() -> void:
	detail_panel = PanelContainer.new()
	detail_panel.name = "DetailPanel"
	detail_panel.position = Vector2(viewport_size.x * 0.50, viewport_size.y * 0.675)
	detail_panel.size = Vector2(viewport_size.x * 0.475, viewport_size.y * 0.275)
	detail_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.025, 0.075, 0.92)
	style.border_color = Color(1.0, 0.26, 0.54, 0.9)
	style.set_border_width_all(2)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0.0, 6.0)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 16.0
	style.content_margin_bottom = 14.0
	detail_panel.add_theme_stylebox_override("panel", style)
	detail_panel.modulate.a = 0.0
	detail_panel.scale = Vector2(0.96, 0.96)
	add_child(detail_panel)

	detail_content = VBoxContainer.new()
	detail_content.name = "DetailContent"
	detail_content.add_theme_constant_override("separation", 9)
	detail_panel.add_child(detail_content)


func _show_category(category: String, animate: bool = true) -> void:
	if not SPRITE_PATHS.has(category):
		return
	selected_category = category
	_update_navigation_styles()
	if animate and is_instance_valid(character_art):
		if transition_tween and transition_tween.is_running():
			transition_tween.kill()
		transition_tween = create_tween()
		transition_tween.tween_property(character_art, "modulate:a", 0.0, 0.14).set_trans(Tween.TRANS_SINE)
		transition_tween.parallel().tween_property(character_art, "scale", Vector2(0.95, 0.95), 0.14).set_trans(Tween.TRANS_SINE)
		if is_instance_valid(character_glow):
			transition_tween.parallel().tween_property(character_glow, "modulate:a", 0.35, 0.14).set_trans(Tween.TRANS_SINE)
		transition_tween.tween_callback(func(): _set_character_sprite(category))
		transition_tween.tween_property(character_art, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		transition_tween.parallel().tween_property(character_art, "scale", Vector2.ONE, 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if is_instance_valid(character_glow):
			transition_tween.parallel().tween_property(character_glow, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_SINE)
	else:
		_set_character_sprite(category)
	_build_category_content(category)
	if animate:
		detail_panel.modulate.a = 0.0
		detail_panel.position.y = viewport_size.y * 0.695
		detail_panel.scale = Vector2(0.97, 0.97)
		var panel_tween := create_tween()
		panel_tween.set_parallel(true)
		panel_tween.tween_property(detail_panel, "modulate:a", 1.0, 0.30).set_trans(Tween.TRANS_SINE)
		panel_tween.tween_property(detail_panel, "position:y", viewport_size.y * 0.675, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		panel_tween.tween_property(detail_panel, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		detail_panel.modulate.a = 1.0
		detail_panel.position.y = viewport_size.y * 0.675
		detail_panel.scale = Vector2.ONE


func _make_character_texture(category: String) -> AtlasTexture:
	var atlas := load(CHARACTER_ATLAS_PATH) as Texture2D
	if atlas == null:
		push_error("MAIN_MENU_FAILED: missing character pose atlas " + CHARACTER_ATLAS_PATH)
		return null
	var region_index := int(SPRITE_PATHS.get(category, 0))
	var texture := AtlasTexture.new()
	texture.atlas = atlas
	texture.region = Rect2(CHARACTER_ATLAS_CELL.x * region_index, 0.0, CHARACTER_ATLAS_CELL.x, CHARACTER_ATLAS_CELL.y)
	return texture


func _set_character_sprite(category: String) -> void:
	if is_instance_valid(character_glow):
		match category:
			"TRICKS":
				character_glow.color = Color(1.0, 0.12, 0.43, 0.17)
			"SKATER":
				character_glow.color = Color(0.75, 0.22, 0.85, 0.14)
			"PROGRESS":
				character_glow.color = Color(1.0, 0.62, 0.16, 0.13)
			"OPTIONS":
				character_glow.color = Color(0.25, 0.82, 0.92, 0.13)
			_:
				character_glow.color = Color(1.0, 0.12, 0.43, 0.11)
	if is_instance_valid(character_art):
		character_art.texture = _make_character_texture(category)
		character_art.visible = character_art.texture != null


func _update_navigation_styles() -> void:
	for key in category_buttons.keys():
		var button := category_buttons[key] as Button
		if not is_instance_valid(button):
			continue
		var selected := str(key) == selected_category
		var base := button.get_theme_stylebox("normal") as StyleBoxFlat
		if base != null:
			var style := base.duplicate() as StyleBoxFlat
			if selected:
				style.border_color = WHITE
				style.set_border_width_all(3)
				style.shadow_size = 20 if str(key) == "PLAY" else 15
			else:
				style.set_border_width_all(1)
				style.shadow_size = 7
			button.add_theme_stylebox_override("normal", style)
		button.modulate = Color(1.0, 1.0, 1.0, 1.0 if selected else 0.88)


func _build_category_content(category: String) -> void:
	for child in detail_content.get_children():
		child.queue_free()
	match category:
		"PLAY":
			_build_play_content()
		"SKATER":
			_build_skater_content()
		"TRICKS":
			_build_tricks_content()
		"PROGRESS":
			_build_progress_content()
		"OPTIONS":
			_build_options_content()


func _add_panel_heading(title_text: String, subtitle: String) -> void:
	var title := Label.new()
	title.name = "PanelHeading"
	title.text = title_text
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", WHITE)
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_outline_color", Color("#190e25"))
	detail_content.add_child(title)
	var sub := Label.new()
	sub.name = "PanelSubtitle"
	sub.text = subtitle
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", CYAN)
	detail_content.add_child(sub)
	var divider := ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 3.0)
	divider.color = PINK
	detail_content.add_child(divider)


func _build_play_content() -> void:
	_add_panel_heading("SELECT SESSION", "ENDLESS STREET RUN  /  BUILD YOUR LINE")
	var mode := Label.new()
	mode.text = "FREE RIDE   •   OLLIE   •   FLIP   •   GRIND"
	mode.add_theme_font_size_override("font_size", 14)
	mode.add_theme_color_override("font_color", WHITE)
	detail_content.add_child(mode)
	var info := Label.new()
	info.text = "One continuous city run. Chain tricks, avoid obstacles and beat your personal best."
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.custom_minimum_size.y = 58.0
	info.add_theme_font_size_override("font_size", 14)
	info.add_theme_color_override("font_color", MUTED)
	detail_content.add_child(info)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_content.add_child(spacer)
	var start := _make_styled_button("StartSessionButton", "▶   START SESSION", PINK, WHITE, PINK_LIGHT, 64.0, 22)
	start.pressed.connect(func(): _play_ui_sound(2); new_game_requested.emit())
	_add_button_hover(start)
	detail_content.add_child(start)


func _build_skater_content() -> void:
	_add_panel_heading("YOUR SKATER", "STYLE YOUR RIDER  /  REGULAR & GOOFY")
	var profile := Label.new()
	profile.text = "MUSTARD HOODIE   •   STREET KIT"
	profile.add_theme_font_size_override("font_size", 15)
	profile.add_theme_color_override("font_color", GOLD)
	detail_content.add_child(profile)
	var description := Label.new()
	description.text = "Choose your stance and customize the rider's outfit, hair and board details."
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.y = 58.0
	description.add_theme_font_size_override("font_size", 14)
	description.add_theme_color_override("font_color", MUTED)
	detail_content.add_child(description)
	var customize := _make_styled_button("CustomizeSkaterButton", "✦   CUSTOMIZE RIDER", Color("#302044"), WHITE, PINK, 58.0, 18)
	customize.pressed.connect(func(): _play_ui_sound(1); customization_requested.emit())
	_add_button_hover(customize)
	detail_content.add_child(customize)


func _build_tricks_content() -> void:
	_add_panel_heading("TRICK BOOK", "AIR TRICKS  /  BUILD YOUR COMBO")
	var list := GridContainer.new()
	list.name = "TrickGrid"
	list.columns = 2
	list.add_theme_constant_override("h_separation", 8)
	list.add_theme_constant_override("v_separation", 7)
	detail_content.add_child(list)
	for trick_name in TRICK_NAMES:
		var accent := GOLD if trick_name == selected_trick else Color("#b65b9d")
		var trick_button := _make_styled_button("Trick_" + trick_name.replace(" ", "_"), trick_name, Color(0.04, 0.035, 0.09, 0.96), WHITE, accent, 40.0, 12)
		trick_button.pressed.connect(func(): _select_trick(trick_name))
		list.add_child(trick_button)
	var description := Label.new()
	description.name = "TrickDescription"
	description.text = _trick_description(selected_trick)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 13)
	description.add_theme_color_override("font_color", CYAN)
	detail_content.add_child(description)


func _select_trick(trick_name: String) -> void:
	selected_trick = trick_name
	_play_ui_sound(1)
	trick_selected.emit(trick_name)
	_build_category_content("TRICKS")


func _trick_description(trick_name: String) -> String:
	match trick_name:
		"OLLIE":
			return "The foundation of every line. Pop the tail and lift the board."
		"KICKFLIP":
			return "A clean flip along the board's long axis."
		"HEELFLIP":
			return "Opposite flip direction, caught clean over the bolts."
		"POP SHOVE-IT":
			return "Spin the deck beneath you and catch it centered."
		"360 FLIP":
			return "Combine a kickflip with a full shove-it rotation."
		"BACKSIDE 180":
			return "Rotate your body and board through a controlled half-turn."
		"360 OLLIE":
			return "A full body rotation with the board held underfoot."
		"HARDFLIP":
			return "A sharp shove rotation with a kickflip motion."
	return "Select a trick to view its description."


func _build_progress_content() -> void:
	_add_panel_heading("SESSION RECORD", "CAREER PROGRESS  /  PERSONAL BEST")
	var best := Label.new()
	best.name = "BestScoreValue"
	best.text = "%08d" % best_score
	best.add_theme_font_size_override("font_size", 39)
	best.add_theme_color_override("font_color", GOLD)
	detail_content.add_child(best)
	var best_caption := Label.new()
	best_caption.text = "PERSONAL BEST"
	best_caption.add_theme_font_size_override("font_size", 12)
	best_caption.add_theme_color_override("font_color", MUTED)
	detail_content.add_child(best_caption)
	var records := Label.new()
	records.name = "RecentRecords"
	if recent_scores.is_empty():
		records.text = "No completed sessions yet. Your records will appear here."
	else:
		var rows: Array[String] = []
		for i in range(mini(recent_scores.size(), 3)):
			rows.append("%02d   %08d" % [i + 1, int(recent_scores[i])])
		records.text = "TOP SESSIONS\n" + "\n".join(rows)
	records.add_theme_font_size_override("font_size", 15)
	records.add_theme_color_override("font_color", WHITE)
	detail_content.add_child(records)
	var scores := _make_styled_button("LeaderboardButton", "OPEN LEADERBOARD", Color("#2a2044"), WHITE, GOLD, 50.0, 16)
	scores.pressed.connect(func(): _play_ui_sound(1); leaderboard_requested.emit())
	_add_button_hover(scores)
	detail_content.add_child(scores)


func _build_options_content() -> void:
	_add_panel_heading("GAME OPTIONS", "SOUND  /  ACCESSIBILITY")
	var volume_row := HBoxContainer.new()
	volume_row.name = "VolumeRow"
	var volume_label := Label.new()
	volume_label.text = "MASTER VOLUME"
	volume_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	volume_label.add_theme_font_size_override("font_size", 14)
	volume_label.add_theme_color_override("font_color", WHITE)
	volume_row.add_child(volume_label)
	var volume_value := Label.new()
	volume_value.name = "VolumeValue"
	volume_value.text = "%d%%" % roundi(master_volume * 100.0)
	volume_value.add_theme_font_size_override("font_size", 14)
	volume_value.add_theme_color_override("font_color", CYAN)
	volume_row.add_child(volume_value)
	detail_content.add_child(volume_row)
	var slider := HSlider.new()
	slider.name = "MasterVolumeSlider"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = master_volume
	slider.custom_minimum_size.y = 24.0
	slider.value_changed.connect(func(value: float):
		master_volume = value
		volume_value.text = "%d%%" % roundi(value * 100.0)
		AudioServer.set_bus_volume_db(0, -72.0 if value <= 0.001 else linear_to_db(value))
	)
	detail_content.add_child(slider)
	var sound_toggle := _make_styled_button("SfxToggleButton", "SFX: " + ("ON" if sfx_enabled else "OFF"), Color("#25203d"), WHITE, CYAN, 48.0, 16)
	sound_toggle.pressed.connect(func():
		sfx_enabled = not sfx_enabled
		sound_toggle.text = "SFX: " + ("ON" if sfx_enabled else "OFF")
		if sfx_enabled:
			_play_ui_sound(1)
	)
	detail_content.add_child(sound_toggle)
	var camera_button := _make_styled_button("CameraControlSettingsButton", "CAMERA  /  TOUCH CONTROLS", Color("#17343c"), WHITE, CYAN, 52.0, 15)
	camera_button.pressed.connect(func(): _play_ui_sound(2); camera_settings_requested.emit())
	_add_button_hover(camera_button)
	detail_content.add_child(camera_button)
	var exit_button := _make_styled_button("ExitGameButton", "QUIT GAME", Color("#311d36"), MUTED, PINK, 44.0, 14)
	exit_button.pressed.connect(func(): _play_ui_sound(1); exit_requested.emit())
	detail_content.add_child(exit_button)


func _build_score_panel() -> void:
	var plate := PanelContainer.new()
	plate.name = "TotalScorePanel"
	plate.position = Vector2(22.0, viewport_size.y * 0.91)
	plate.size = Vector2(viewport_size.x * 0.43, 104.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.02, 0.06, 0.68)
	style.border_color = Color(PINK.r, PINK.g, PINK.b, 0.55)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 15.0
	style.content_margin_right = 15.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	plate.add_theme_stylebox_override("panel", style)
	add_child(plate)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -2)
	plate.add_child(column)
	var caption := Label.new()
	caption.text = "TOTAL SCORE   ♛"
	caption.add_theme_font_size_override("font_size", 14)
	caption.add_theme_color_override("font_color", PINK_LIGHT)
	column.add_child(caption)
	var value := Label.new()
	value.name = "TotalScoreValue"
	value.text = "%08d" % best_score
	total_score_value = value
	value.add_theme_font_size_override("font_size", 33)
	value.add_theme_color_override("font_color", WHITE)
	column.add_child(value)


func _build_ambient_particles() -> void:
	for i in range(14):
		var particle := ColorRect.new()
		particle.name = "NeonParticle_%02d" % i
		var size := randf_range(2.0, 5.0)
		particle.size = Vector2(size, size * randf_range(1.0, 2.2))
		particle.position = Vector2(randf_range(0.0, viewport_size.x), randf_range(0.0, viewport_size.y))
		particle.color = Color(1.0, 0.36, 0.68, randf_range(0.28, 0.70))
		particle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(particle)
		var drift := create_tween().set_loops()
		drift.tween_property(particle, "position:y", particle.position.y - randf_range(28.0, 85.0), randf_range(3.0, 7.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.parallel().tween_property(particle, "modulate:a", 0.08, 1.8).set_trans(Tween.TRANS_SINE)
		drift.tween_property(particle, "position:y", particle.position.y, randf_range(3.0, 7.0)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		drift.parallel().tween_property(particle, "modulate:a", 0.85, 1.8).set_trans(Tween.TRANS_SINE)


func _make_label(node_name: String, caption: String, at: Vector2, dimensions: Vector2, font_size: int, color: Color, outline_size: int = 0) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = caption
	label.position = at
	label.size = dimensions
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color("#171326"))
	label.add_theme_constant_override("outline_size", outline_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func set_progress_data(score_value: int, scores: Array = []) -> void:
	best_score = maxi(0, score_value)
	recent_scores = scores.duplicate()
	if is_instance_valid(detail_content) and selected_category == "PROGRESS":
		_build_category_content("PROGRESS")
	if is_instance_valid(total_score_value):
		total_score_value.text = "%08d" % best_score


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		# The game targets a fixed portrait logical viewport; anchors and canvas
		# stretch handle device-size differences without destroying the art layout.
		pass
