extends CanvasLayer

signal menu_requested

var score_label: Label
var speed_label: Label
var trick_label: Label
var message_label: Label
var level_label: Label
var combo_label: Label
var message_timer := 0.0

func _ready() -> void:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(root)

    level_label = _make_label(root,Vector2(26,16),Vector2(420,27),"RIVERSIDE PARK",16,Color("#f1bd78"))
    score_label = _make_label(root,Vector2(26,44),Vector2(250,48),"000000",30,Color("#f6ead8"))
    combo_label = _make_label(root,Vector2(28,91),Vector2(320,24),"SESSION SCORE",13,Color("#9eb9bd"))
    trick_label = _make_label(root,Vector2(380,25),Vector2(520,42),"PUSH TO BUILD SPEED",23,Color("#f3d8a8"))
    trick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label = _make_label(root,Vector2(290,76),Vector2(700,32),"OLLIE • FLIPS • SHOVE-IT • GRIND",15,Color("#7bd3d0"))
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    speed_label = _make_label(root,Vector2(1082,18),Vector2(170,70),"0\\nKM/H",24,Color("#f4d1a0"))
    speed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    _make_button(root,"BRAKE","brake",Vector2(24,610),Vector2(108,74),Color("#883f3b"))
    _make_button(root,"PUSH","push",Vector2(140,610),Vector2(112,74),Color("#176c70"))
    _make_button(root,"NOSE M.","nose_manual",Vector2(830,520),Vector2(76,74),Color("#46546a"))
    _make_button(root,"VARIAL","varial_flip",Vector2(912,520),Vector2(76,74),Color("#755b4d"))
    _make_button(root,"GRIND","grind",Vector2(994,520),Vector2(76,74),Color("#385a70"))
    _make_button(root,"OLLIE","ollie",Vector2(1076,520),Vector2(76,74),Color("#a9652f"))
    _make_button(root,"HARD","hardflip",Vector2(1158,520),Vector2(76,74),Color("#6a4a60"))
    _make_button(root,"MANUAL","manual",Vector2(830,610),Vector2(76,74),Color("#344d65"))
    _make_button(root,"KICK","kickflip",Vector2(912,610),Vector2(76,74),Color("#655080"))
    _make_button(root,"HEEL","heelflip",Vector2(994,610),Vector2(76,74),Color("#6d6043"))
    _make_button(root,"SHOVE","shove_it",Vector2(1076,610),Vector2(76,74),Color("#35684f"))
    _make_button(root,"360","tre_flip",Vector2(1158,610),Vector2(76,74),Color("#3b6265"))
    _make_button(root,"MENU","__menu",Vector2(1100,95),Vector2(125,40),Color("#243441"))

func set_level_name(value: String) -> void:
    level_label.text = value

func _make_label(parent: Control,pos: Vector2,dimensions: Vector2,value: String,font_size: int,color: Color) -> Label:
    var label := Label.new()
    label.position = pos
    label.size = dimensions
    label.text = value
    label.add_theme_font_size_override("font_size",font_size)
    label.add_theme_color_override("font_color",color)
    label.add_theme_color_override("font_shadow_color",Color(0.01,0.02,0.03,0.85))
    label.add_theme_constant_override("shadow_offset_x",2)
    label.add_theme_constant_override("shadow_offset_y",2)
    parent.add_child(label)
    return label

func _panel_style(fill: Color,border: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.set_border_width_all(2)
    style.set_corner_radius_all(12)
    style.content_margin_left = 8
    style.content_margin_right = 8
    style.content_margin_top = 6
    style.content_margin_bottom = 6
    return style

func _make_button(parent: Control,caption: String,action_name: String,pos: Vector2,dimensions: Vector2,color: Color) -> void:
    var button := Button.new()
    button.text = caption
    button.position = pos
    button.size = dimensions
    button.focus_mode = Control.FOCUS_NONE
    button.add_theme_font_size_override("font_size",14)
    button.add_theme_color_override("font_color",Color("#f7f0e6"))
    var normal := _panel_style(color,color.lightened(0.22))
    var pressed := _panel_style(color.lightened(0.26),Color("#f5d39c"))
    button.add_theme_stylebox_override("normal",normal)
    button.add_theme_stylebox_override("hover",normal)
    button.add_theme_stylebox_override("pressed",pressed)
    button.add_theme_stylebox_override("focus",normal)
    button.button_down.connect(_action_down.bind(action_name))
    button.button_up.connect(_action_up.bind(action_name))
    parent.add_child(button)

func _action_down(action_name: String) -> void:
    if action_name == "__menu":
        menu_requested.emit()
    else:
        Input.action_press(action_name)

func _action_up(action_name: String) -> void:
    if action_name != "__menu":
        Input.action_release(action_name)

func set_score(total: int,trick_name: String,points: int) -> void:
    score_label.text = "%06d" % total
    combo_label.text = "LAST LINE  •  " + (trick_name if trick_name != "" else "KEEP PUSHING")
    if points > 0 and trick_name != "":
        trick_label.text = trick_name + "   +" + str(points)

func set_speed(value: float) -> void:
    speed_label.text = "%d\\nKM/H" % int(absf(value)*0.045)

func show_message(value: String) -> void:
    message_label.text = value
    message_timer = 3.4

func _process(delta: float) -> void:
    if message_timer > 0.0:
        message_timer -= delta
        if message_timer <= 0.0:
            message_label.text = "OLLIE • KICKFLIP • HEELFLIP • SHOVE-IT • GRIND"
