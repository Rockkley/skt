extends CanvasLayer

var score_label: Label
var speed_label: Label
var trick_label: Label
var message_label: Label
var combo_label: Label
var message_timer: float = 0.0

func _ready() -> void:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    score_label = _make_label(root, Vector2(28, 20), Vector2(240, 48), "000000", 30, Color(0.96, 0.92, 0.82))
    combo_label = _make_label(root, Vector2(31, 72), Vector2(260, 25), "SCORE", 14, Color(0.55, 0.73, 0.82))
    trick_label = _make_label(root, Vector2(390, 23), Vector2(500, 45), "PUSH TO BUILD SPEED", 22, Color(0.98, 0.86, 0.67))
    trick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label = _make_label(root, Vector2(275, 91), Vector2(730, 35), "OLLIE  •  KICKFLIP  •  SHOVE-IT  •  GRIND", 15, Color(0.36, 0.86, 0.84))
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_label = _make_label(root, Vector2(1080, 22), Vector2(170, 72), "0\nKM/H", 25, Color(0.97, 0.83, 0.67))
    speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    _make_button(root, "BRAKE", "brake", Vector2(24, 610), Vector2(112, 76), Color(0.72, 0.31, 0.27, 0.90))
    _make_button(root, "PUSH", "push", Vector2(145, 610), Vector2(116, 76), Color(0.13, 0.58, 0.60, 0.92))
    _make_button(root, "MANUAL", "manual", Vector2(836, 610), Vector2(104, 76), Color(0.25, 0.40, 0.54, 0.90))
    _make_button(root, "GRIND", "grind", Vector2(948, 520), Vector2(104, 76), Color(0.28, 0.49, 0.62, 0.92))
    _make_button(root, "OLLIE", "ollie", Vector2(1060, 520), Vector2(168, 76), Color(0.86, 0.48, 0.22, 0.94))
    _make_button(root, "KICKFLIP", "kickflip", Vector2(948, 610), Vector2(104, 76), Color(0.48, 0.35, 0.66, 0.92))
    _make_button(root, "SHOVE-IT", "shove_it", Vector2(1060, 610), Vector2(168, 76), Color(0.34, 0.55, 0.39, 0.92))

func _make_label(parent: Control, pos: Vector2, dimensions: Vector2, value: String, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.position = pos
    label.size = dimensions
    label.text = value
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    parent.add_child(label)
    return label

func _panel_style(fill: Color, border: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 8.0
    style.content_margin_right = 8.0
    style.content_margin_top = 6.0
    style.content_margin_bottom = 6.0
    return style

func _make_button(parent: Control, caption: String, action_name: String, pos: Vector2, dimensions: Vector2, color: Color) -> void:
    var button := Button.new()
    button.text = caption
    button.position = pos
    button.size = dimensions
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size", 15)
    button.add_theme_color_override("font_color", Color(0.98, 0.96, 0.89))
    var normal := _panel_style(color, color.lightened(0.2))
    var pressed := _panel_style(color.lightened(0.24), Color(0.98, 0.91, 0.75))
    button.add_theme_stylebox_override("normal", normal)
    button.add_theme_stylebox_override("hover", normal)
    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("focus", normal)
    button.button_down.connect(_action_down.bind(action_name))
    button.button_up.connect(_action_up.bind(action_name))
    parent.add_child(button)

func _action_down(action_name: String) -> void:
    Input.action_press(action_name)

func _action_up(action_name: String) -> void:
    Input.action_release(action_name)

func set_score(total: int, trick_name: String, points: int) -> void:
    score_label.text = "%06d" % total
    combo_label.text = "LAST: " + (trick_name if trick_name != "" else "SCORE")
    if points > 0 and trick_name != "":
        trick_label.text = trick_name + "   +" + str(points)

func set_speed(value: float) -> void:
    speed_label.text = "%d\nKM/H" % int(absf(value) * 0.045)

func show_message(value: String) -> void:
    message_label.text = value
    message_timer = 3.0

func _process(delta: float) -> void:
    if message_timer > 0.0:
        message_timer -= delta
        if message_timer <= 0.0:
            message_label.text = "OLLIE  •  KICKFLIP  •  SHOVE-IT  •  GRIND"
