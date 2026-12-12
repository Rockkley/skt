extends Node2D

const BackgroundScript = preload("res://scripts/background.gd")
const LevelScript = preload("res://scripts/level.gd")
const PlayerScript = preload("res://scripts/player.gd")
const HudScript = preload("res://scripts/hud.gd")

const LEVELS := [
    {"name":"RIVERSIDE PARK", "desc":"Flow lines • Rails • Bowl", "difficulty":"EASY"},
    {"name":"DOWNTOWN", "desc":"Stair sets • Ledges • Gaps", "difficulty":"MEDIUM"},
    {"name":"THE HARBOR", "desc":"Containers • Loading ramps", "difficulty":"HARD"},
    {"name":"HILLSIDE", "desc":"Downhill • Big transitions", "difficulty":"EXPERT"}
]

var background: Node2D
var level: Node2D
var player: CharacterBody2D
var hud: CanvasLayer
var active_level := 0
var menu_layer: CanvasLayer
var lap_count := 0

func _ready() -> void:
    _show_menu()

func _clear_world() -> void:
    for child in get_children():
        child.queue_free()
    background = null
    level = null
    player = null
    hud = null
    menu_layer = null

func _show_menu() -> void:
    _clear_world()
    var menu_background := BackgroundScript.new()
    menu_background.z_index = -30
    menu_background.call("configure", 0)
    add_child(menu_background)

    menu_layer = CanvasLayer.new()
    menu_layer.layer = 20
    add_child(menu_layer)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    menu_layer.add_child(root)

    var wash := ColorRect.new()
    wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    wash.color = Color(0.025, 0.035, 0.055, 0.58)
    root.add_child(wash)

    var title := Label.new()
    title.position = Vector2(62, 50)
    title.size = Vector2(530, 112)
    title.text = "NEON\\nPUSH"
    title.add_theme_font_size_override("font_size", 72)
    title.add_theme_color_override("font_color", Color("#f7e5c9"))
    title.add_theme_color_override("font_shadow_color", Color(0.02,0.02,0.03,0.85))
    title.add_theme_constant_override("shadow_offset_x", 5)
    title.add_theme_constant_override("shadow_offset_y", 6)
    root.add_child(title)

    var subtitle := Label.new()
    subtitle.position = Vector2(68, 178)
    subtitle.size = Vector2(500, 40)
    subtitle.text = "SKATE THE CITY AFTER DARK"
    subtitle.add_theme_font_size_override("font_size", 19)
    subtitle.add_theme_color_override("font_color", Color("#f1b66e"))
    root.add_child(subtitle)

    var instruction := Label.new()
    instruction.position = Vector2(68, 242)
    instruction.size = Vector2(440, 70)
    instruction.text = "CHOOSE YOUR SPOT. BUILD A LINE.\\nLAND CLEAN. KEEP THE RUN ALIVE."
    instruction.add_theme_font_size_override("font_size", 18)
    instruction.add_theme_color_override("font_color", Color("#e8e4db"))
    root.add_child(instruction)

    var panel := PanelContainer.new()
    panel.position = Vector2(540, 116)
    panel.size = Vector2(680, 500)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color(0.035, 0.047, 0.066, 0.88)
    panel_style.border_color = Color(0.82, 0.57, 0.34, 0.78)
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(18)
    panel.add_theme_stylebox_override("panel", panel_style)
    root.add_child(panel)

    var inner := VBoxContainer.new()
    inner.add_theme_constant_override("separation", 14)
    inner.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    inner.add_theme_constant_override("margin_left", 22)
    inner.add_theme_constant_override("margin_top", 20)
    inner.add_theme_constant_override("margin_right", 22)
    inner.add_theme_constant_override("margin_bottom", 20)
    panel.add_child(inner)

    var choose := Label.new()
    choose.text = "SELECT YOUR LEVEL"
    choose.add_theme_font_size_override("font_size", 30)
    choose.add_theme_color_override("font_color", Color("#f3d8ad"))
    inner.add_child(choose)

    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 14)
    grid.add_theme_constant_override("v_separation", 14)
    grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
    inner.add_child(grid)

    for i in range(LEVELS.size()):
        var data: Dictionary = LEVELS[i]
        var card := Button.new()
        card.custom_minimum_size = Vector2(300, 150)
        card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        card.focus_mode = Control.FOCUS_NONE
        card.text = "%02d  %s\\n%s\\nDIFFICULTY  •  %s" % [i + 1, data["name"], data["desc"], data["difficulty"]]
        card.add_theme_font_size_override("font_size", 18)
        card.add_theme_color_override("font_color", Color("#f4eee3"))
        card.alignment = HORIZONTAL_ALIGNMENT_LEFT
        var normal := StyleBoxFlat.new()
        normal.bg_color = Color(0.10,0.12,0.15,0.96)
        normal.border_color = Color(0.36,0.44,0.49,0.9)
        normal.set_border_width_all(2)
        normal.set_corner_radius_all(12)
        normal.content_margin_left = 18
        normal.content_margin_top = 14
        var hover := normal.duplicate()
        hover.bg_color = Color(0.19,0.20,0.20,0.98)
        hover.border_color = Color("#e8b665")
        card.add_theme_stylebox_override("normal", normal)
        card.add_theme_stylebox_override("hover", hover)
        card.add_theme_stylebox_override("pressed", hover)
        card.pressed.connect(_start_level.bind(i))
        grid.add_child(card)

    var footer := Label.new()
    footer.text = "ENDLESS LAP MODE  •  REACH THE FINISH TO LOOP THE COURSE"
    footer.add_theme_font_size_override("font_size", 14)
    footer.add_theme_color_override("font_color", Color("#8fb8ba"))
    inner.add_child(footer)

func _start_level(level_id: int) -> void:
    active_level = clampi(level_id, 0, LEVELS.size() - 1)
    lap_count = 0
    _clear_world()

    var night_tint := CanvasModulate.new()
    night_tint.color = Color(0.88, 0.88, 0.98, 1.0)
    add_child(night_tint)

    background = BackgroundScript.new()
    background.z_index = -30
    background.call("configure", active_level)
    add_child(background)

    level = LevelScript.new()
    level.z_index = -10
    level.call("configure", active_level)
    add_child(level)

    player = PlayerScript.new()
    player.position = Vector2(240.0, 600.0)
    add_child(player)
    player.call("set_level", level)

    hud = HudScript.new()
    add_child(hud)
    player.connect("score_changed", Callable(hud, "set_score"))
    player.connect("message_changed", Callable(hud, "show_message"))
    player.connect("level_lap_completed", Callable(self, "_on_lap_completed"))
    hud.connect("menu_requested", Callable(self, "_show_menu"))
    hud.call("set_level_name", LEVELS[active_level]["name"])
    hud.call("show_message", "PUSH TO BUILD SPEED  •  OLLIE  •  HIT YOUR LINE")

func _on_lap_completed(total_score: int, _lap_number: int) -> void:
    lap_count += 1
    if is_instance_valid(hud):
        hud.call("show_message", "LAP %02d COMPLETE  •  SCORE %d  •  COURSE RESET" % [lap_count, total_score])

func _process(_delta: float) -> void:
    if is_instance_valid(background) and is_instance_valid(player):
        background.call("set_camera_x", player.global_position.x)
