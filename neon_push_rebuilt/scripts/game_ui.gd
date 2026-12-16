extends CanvasLayer

signal control_changed(action: String, pressed: bool)
signal action_requested(action: String)
signal venue_started(venue_id: int)
signal pause_changed(paused: bool)
signal restart_requested
signal menu_requested

const TrickPadScript = preload("res://scripts/trick_pad.gd")

var menu_root: Control
var game_root: Control
var pause_root: Control
var selected_venue := 0
var score_label: Label
var speed_label: Label
var message_label: Label
var combo_label: Label
var venue_hint: Label

const ACCENTS := [Color("#ff587a"), Color("#f2bd73"), Color("#73d9c5"), Color("#9aaed1"), Color("#b7d38b")]
const VENUE_NAMES := ["UNDERPASS DISTRICT", "COASTLINE PLAZA", "FREIGHT YARD", "CITY STREET", "HILLSIDE RUN"]
const VENUE_TAGLINES := ["CONCRETE / NIGHT LIGHTS / STREET LINES", "SALT AIR / PALMS / OPEN FLOW", "STEEL / CONTAINERS / AFTER HOURS", "URBAN PLAZA / LEDGES / STREET LINES", "MOUNTAIN ROAD / SWITCHBACKS / DOWNHILL"]

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_menu()
	_build_game_hud()
	_build_pause()

func _style_button(button: Button, accent_color: Color, primary: bool = false) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.process_mode = Node.PROCESS_MODE_ALWAYS
	button.add_theme_font_size_override("font_size", 17 if primary else 14)
	button.add_theme_color_override("font_color", Color("#f7f2e9"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(accent_color.r, accent_color.g, accent_color.b, 0.94) if primary else Color("#111b25")
	normal.border_color = accent_color
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = hover.bg_color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = pressed.bg_color.darkened(0.17)
	button.add_theme_stylebox_override("pressed", pressed)

func _make_label(parent: Control, text_value: String, position_value: Vector2, size_value: Vector2, font_size: int, color_value: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color_value)
	label.horizontal_alignment = align
	parent.add_child(label)
	return label

func _make_button(parent: Control, caption: String, position_value: Vector2, size_value: Vector2, primary: bool = false, accent_color: Color = Color("#ff587a")) -> Button:
	var button := Button.new()
	button.text = caption
	button.position = position_value
	button.size = size_value
	_style_button(button, accent_color, primary)
	parent.add_child(button)
	return button

func _make_hold_button(parent: Control, caption: String, action_name: String, position_value: Vector2, size_value: Vector2, accent_color: Color) -> Button:
	var button := _make_button(parent, caption, position_value, size_value, false, accent_color)
	button.button_down.connect(Callable(self, "_emit_control").bind(action_name, true))
	button.button_up.connect(Callable(self, "_emit_control").bind(action_name, false))
	return button

func _emit_control(action_name: String, pressed: bool) -> void:
	control_changed.emit(action_name, pressed)

func _build_menu() -> void:
	menu_root = Control.new()
	menu_root.name = "NewTitleScreen"
	menu_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu_root)
	var wash := ColorRect.new()
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wash.color = Color(0.025, 0.045, 0.065, 0.42)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(wash)
	var panel := Panel.new()
	panel.position = Vector2(52.0, 35.0)
	panel.size = Vector2(575.0, 650.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.055, 0.075, 0.94)
	panel_style.border_color = Color("#e5a84f")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(18)
	panel.add_theme_stylebox_override("panel", panel_style)
	menu_root.add_child(panel)
	_make_label(panel, "NEON PUSH  /  REBUILT", Vector2(28, 28), Vector2(500, 34), 22, Color("#e5a84f"))
	_make_label(panel, "A NEW SKATE ARCADE", Vector2(28, 73), Vector2(500, 70), 36, Color("#f5f0e7"))
	_make_label(panel, "Five spots. One board. Your line.", Vector2(30, 144), Vector2(500, 30), 15, Color("#aab7bd"))
	_make_label(panel, "CHOOSE YOUR SPOT", Vector2(30, 202), Vector2(500, 26), 15, Color("#d3dce0"))
	for index in range(5):
		var item := _make_button(panel, VENUE_NAMES[index], Vector2(28, 220 + index * 52), Vector2(515, 44), false, ACCENTS[index])
		item.pressed.connect(Callable(self, "_select_venue").bind(index))
		item.name = "VenueChoice_%d" % index
	venue_hint = _make_label(panel, VENUE_TAGLINES[0], Vector2(30, 490), Vector2(510, 28), 12, Color("#c5d0d3"))
	var start := _make_button(panel, "DROP IN  →", Vector2(28, 550), Vector2(515, 52), true, ACCENTS[0])
	start.add_theme_font_size_override("font_size", 20)
	start.pressed.connect(Callable(self, "_start_selected_venue"))
	_select_venue(0)

func _select_venue(index: int) -> void:
	selected_venue = clampi(index, 0, 4)
	if is_instance_valid(venue_hint):
		venue_hint.text = VENUE_TAGLINES[selected_venue]
		venue_hint.add_theme_color_override("font_color", ACCENTS[selected_venue])
	if is_instance_valid(menu_root):
		for index_value in range(5):
			var button := menu_root.find_child("VenueChoice_%d" % index_value, true, false) as Button
			if button != null:
				button.text = ("✓  " if index_value == selected_venue else "    ") + VENUE_NAMES[index_value]
				_style_button(button, ACCENTS[index_value], index_value == selected_venue)

func _start_selected_venue() -> void:
	venue_started.emit(selected_venue)

func _build_game_hud() -> void:
	game_root = Control.new()
	game_root.name = "NewGameplayHUD"
	game_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game_root.visible = false
	add_child(game_root)
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(22, 18)
	top_panel.size = Vector2(285, 106)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.025, 0.04, 0.055, 0.84)
	panel_style.set_border_width_all(1)
	panel_style.border_color = Color("#56636c")
	panel_style.set_corner_radius_all(9)
	top_panel.add_theme_stylebox_override("panel", panel_style)
	game_root.add_child(top_panel)
	score_label = _make_label(top_panel, "SCORE   000000", Vector2(16, 12), Vector2(250, 32), 22, Color("#f3eee3"))
	combo_label = _make_label(top_panel, "COMBO   x1.0", Vector2(16, 50), Vector2(250, 23), 13, Color("#e5a84f"))
	_make_label(game_root, "NEON PUSH  /  SESSION", Vector2(22, 132), Vector2(280, 21), 11, Color("#b1c0c6"))
	speed_label = _make_label(game_root, "0.0 KM/H", Vector2(22, 156), Vector2(200, 28), 19, Color("#f4f0e8"))
	message_label = _make_label(game_root, "", Vector2(310, 36), Vector2(660, 42), 22, Color("#f4dfbd"), HORIZONTAL_ALIGNMENT_CENTER)
	var top_pause := _make_button(game_root, "Ⅱ", Vector2(1080, 18), Vector2(76, 54), false, Color("#e5a84f"))
	top_pause.name = "PauseButton"
	top_pause.pressed.connect(Callable(self, "_toggle_pause"))
	var top_menu := _make_button(game_root, "MENU", Vector2(1164, 18), Vector2(92, 54), false, Color("#e5a84f"))
	top_menu.name = "MenuButton"
	top_menu.pressed.connect(Callable(self, "_request_menu"))

	_make_hold_button(game_root, "LEFT", "left", Vector2(24, 540), Vector2(104, 66), Color("#6f9db0"))
	_make_hold_button(game_root, "RIGHT", "right", Vector2(138, 540), Vector2(104, 66), Color("#6f9db0"))
	_make_hold_button(game_root, "PUSH", "push", Vector2(24, 614), Vector2(104, 66), Color("#6f9db0"))
	_make_hold_button(game_root, "BRAKE", "brake", Vector2(138, 614), Vector2(104, 66), Color("#6f9db0"))
	_make_button(game_root, "OLLIE", Vector2(900, 540), Vector2(96, 66), true, Color("#e5a84f")).pressed.connect(Callable(self, "_emit_action").bind("ollie"))
	_make_button(game_root, "GRIND", Vector2(900, 614), Vector2(96, 66), false, Color("#e5a84f")).pressed.connect(Callable(self, "_emit_action").bind("grind"))
	_make_hold_button(game_root, "NOSE MANUAL", "nose_manual", Vector2(1006, 540), Vector2(104, 66), Color("#e5a84f")).name = "NoseManualButton"
	_make_hold_button(game_root, "MANUAL", "manual", Vector2(1006, 614), Vector2(104, 66), Color("#e5a84f"))
	var trick_pad := TrickPadScript.new()
	trick_pad.name = "MobileTrickPad"
	trick_pad.position = Vector2(1120, 525)
	trick_pad.size = Vector2(154, 154)
	trick_pad.trick_selected.connect(Callable(self, "_emit_action"))
	game_root.add_child(trick_pad)

func _emit_action(action_name: String) -> void:
	action_requested.emit(action_name)

func _toggle_pause() -> void:
	pause_root.visible = not pause_root.visible
	pause_changed.emit(pause_root.visible)

func _request_menu() -> void:
	pause_root.visible = false
	game_root.visible = false
	menu_root.visible = true
	menu_requested.emit()

func _build_pause() -> void:
	pause_root = Control.new()
	pause_root.name = "PauseOverlay"
	pause_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_root.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_root.visible = false
	add_child(pause_root)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.015, 0.025, 0.04, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_root.add_child(dim)
	var panel := Panel.new()
	panel.position = Vector2(420, 158)
	panel.size = Vector2(440, 396)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#18232d")
	panel_style.border_color = Color("#e5a84f")
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(16)
	panel.add_theme_stylebox_override("panel", panel_style)
	pause_root.add_child(panel)
	_make_label(panel, "SESSION PAUSED", Vector2(30, 32), Vector2(370, 44), 27, Color("#f4e7d3"), HORIZONTAL_ALIGNMENT_CENTER)
	var resume := _make_button(panel, "RESUME", Vector2(36, 112), Vector2(368, 58), true, Color("#e5a84f"))
	resume.pressed.connect(Callable(self, "_toggle_pause"))
	var restart := _make_button(panel, "RESTART SPOT", Vector2(36, 190), Vector2(368, 58), false, Color("#e5a84f"))
	restart.pressed.connect(Callable(self, "_restart_from_pause"))
	var menu := _make_button(panel, "CHANGE SPOT", Vector2(36, 268), Vector2(368, 58), false, Color("#e5a84f"))
	menu.pressed.connect(Callable(self, "_request_menu"))

func _restart_from_pause() -> void:
	pause_root.visible = false
	pause_changed.emit(false)
	restart_requested.emit()

func show_game(venue_id: int) -> void:
	menu_root.visible = false
	game_root.visible = true
	pause_root.visible = false
	selected_venue = clampi(venue_id, 0, 4)

func show_menu() -> void:
	menu_root.visible = true
	game_root.visible = false
	pause_root.visible = false

func set_score(value: int, label: String = "", points: int = 0) -> void:
	if is_instance_valid(score_label):
		score_label.text = "SCORE   %06d" % value
	if is_instance_valid(combo_label):
		combo_label.text = "COMBO   x%.1f" % (1.0 + float(points) / 1200.0)
	if is_instance_valid(message_label) and not label.is_empty():
		message_label.text = label + ("   +%d" % points if points > 0 else "")

func set_message(value: String) -> void:
	if is_instance_valid(message_label):
		message_label.text = value

func set_speed(value: float) -> void:
	if is_instance_valid(speed_label):
		speed_label.text = "%.1f KM/H" % (value * 3.6)
