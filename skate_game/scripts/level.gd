extends Node2D

const LEVEL_END: float = 12800.0
const LIGHT_GLOW: Texture2D = preload("res://assets/glow.svg")

var rails: Array[Dictionary] = []
var font: Font

func _ready() -> void:
    font = ThemeDB.fallback_font
    _build_collision()
    _build_rails()
    _add_lights()
    queue_redraw()

func _add_rect_solid(x1: float, top: float, x2: float, bottom: float) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var shape := RectangleShape2D.new()
    shape.size = Vector2(x2 - x1, bottom - top)
    var collision := CollisionShape2D.new()
    collision.shape = shape
    collision.position = Vector2((x1 + x2) * 0.5, (top + bottom) * 0.5)
    body.add_child(collision)
    add_child(body)

func _add_solid_polygon(points: PackedVector2Array) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var collision := CollisionPolygon2D.new()
    collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
    collision.polygon = points
    body.add_child(collision)
    add_child(body)

func _build_collision() -> void:
    _add_rect_solid(0.0, 600.0, 1700.0, 1100.0)
    _add_solid_polygon(PackedVector2Array([
        Vector2(1680, 600), Vector2(1880, 500), Vector2(2070, 430),
        Vector2(2280, 430), Vector2(2280, 1100), Vector2(1680, 1100)
    ]))
    _add_rect_solid(2280.0, 430.0, 2730.0, 1100.0)
    _add_solid_polygon(PackedVector2Array([
        Vector2(2730, 430), Vector2(2940, 505), Vector2(3150, 600),
        Vector2(3150, 1100), Vector2(2730, 1100)
    ]))
    _add_rect_solid(3150.0, 600.0, 3380.0, 1100.0)

    for i in range(9):
        var x := 3380.0 + float(i) * 42.0
        var top := 600.0 - float(i) * 15.0
        _add_rect_solid(x, top, x + 45.0, 1100.0)
    _add_rect_solid(3760.0, 465.0, 4250.0, 1100.0)
    _add_solid_polygon(PackedVector2Array([
        Vector2(4250, 465), Vector2(4480, 530), Vector2(4700, 600),
        Vector2(4700, 1100), Vector2(4250, 1100)
    ]))
    _add_rect_solid(4700.0, 600.0, 5050.0, 1100.0)

    _add_solid_polygon(PackedVector2Array([
        Vector2(5050, 600), Vector2(5350, 475), Vector2(5550, 475),
        Vector2(5550, 1100), Vector2(5050, 1100)
    ]))
    _add_rect_solid(5550.0, 475.0, 5780.0, 1100.0)
    _add_solid_polygon(PackedVector2Array([
        Vector2(5780, 475), Vector2(6070, 600), Vector2(6070, 1100),
        Vector2(5780, 1100)
    ]))
    _add_rect_solid(6070.0, 600.0, 6500.0, 1100.0)

    _add_solid_polygon(PackedVector2Array([
        Vector2(6500, 455), Vector2(6700, 505), Vector2(6910, 570),
        Vector2(7110, 600), Vector2(7310, 570), Vector2(7510, 505),
        Vector2(7710, 455), Vector2(7710, 1100), Vector2(6500, 1100)
    ]))
    _add_rect_solid(7710.0, 600.0, 8650.0, 1100.0)

    for i in range(8):
        var x2 := 8650.0 + float(i) * 40.0
        var top2 := 600.0 - float(i) * 16.0
        _add_rect_solid(x2, top2, x2 + 43.0, 1100.0)
    _add_rect_solid(8970.0, 488.0, 9360.0, 1100.0)
    _add_rect_solid(9360.0, 600.0, 9600.0, 1100.0)
    _add_rect_solid(9600.0, 515.0, 10400.0, 1100.0)
    _add_solid_polygon(PackedVector2Array([
        Vector2(10400, 515), Vector2(10680, 600), Vector2(10680, 1100),
        Vector2(10400, 1100)
    ]))
    _add_rect_solid(10680.0, 600.0, LEVEL_END, 1100.0)

func _build_rails() -> void:
    rails = [
        {"a": Vector2(3330, 510), "b": Vector2(3790, 365), "name": "STAIR RAIL"},
        {"a": Vector2(3880, 445), "b": Vector2(4230, 445), "name": "LEDGE"},
        {"a": Vector2(5260, 450), "b": Vector2(5520, 450), "name": "KICKER RAIL"},
        {"a": Vector2(6500, 455), "b": Vector2(6700, 505), "name": "BOWL COPING"},
        {"a": Vector2(7510, 505), "b": Vector2(7710, 455), "name": "BOWL COPING"},
        {"a": Vector2(8620, 520), "b": Vector2(9000, 390), "name": "STAIR RAIL"},
        {"a": Vector2(9580, 490), "b": Vector2(10380, 490), "name": "LONG LEDGE"}
    ]

func get_rail_near(point: Vector2, max_distance: float = 78.0) -> Dictionary:
    var best: Dictionary = {}
    var best_distance := max_distance
    for rail in rails:
        var closest := Geometry2D.get_closest_point_to_segment(point, rail["a"], rail["b"])
        var distance := point.distance_to(closest)
        if distance < best_distance:
            best_distance = distance
            best = rail.duplicate()
            best["closest"] = closest
    return best

func _add_lights() -> void:
    var positions: Array[Vector2] = [
        Vector2(620, 315), Vector2(2480, 280), Vector2(4430, 300),
        Vector2(6240, 300), Vector2(8200, 285), Vector2(10000, 290),
        Vector2(11720, 310)
    ]
    for i in range(positions.size()):
        var lamp := PointLight2D.new()
        lamp.texture = LIGHT_GLOW
        lamp.position = positions[i]
        lamp.color = Color(0.32, 0.76, 1.0) if i % 2 == 0 else Color(1.0, 0.48, 0.27)
        lamp.energy = 0.85
        lamp.texture_scale = 3.1
        lamp.shadow_enabled = false
        add_child(lamp)

func _draw_surface(points: PackedVector2Array, color: Color) -> void:
    draw_colored_polygon(points, color)
    var edge := PackedVector2Array()
    for point in points:
        if point.y < 800.0:
            edge.append(point)
    if edge.size() > 1:
        draw_polyline(edge, Color(0.76, 0.82, 0.82, 0.78), 5.0, true)

func _draw_rail(a: Vector2, b: Vector2, posts: int = 6) -> void:
    draw_line(a + Vector2(0, 7), b + Vector2(0, 7), Color(0.025, 0.035, 0.05), 13.0, true)
    draw_line(a, b, Color(0.43, 0.56, 0.63), 8.0, true)
    draw_line(a + Vector2(0, -2), b + Vector2(0, -2), Color(0.88, 0.94, 0.91), 2.0, true)
    for i in range(posts):
        var t := float(i) / maxf(1.0, float(posts - 1))
        var p := a.lerp(b, t)
        draw_line(p + Vector2(0, 5), p + Vector2(0, 52), Color(0.22, 0.31, 0.38), 6.0, true)

func _draw() -> void:
    draw_rect(Rect2(0, 300, LEVEL_END, 300), Color(0.11, 0.13, 0.19))
    draw_rect(Rect2(0, 565, LEVEL_END, 170), Color(0.035, 0.05, 0.075))
    for row in range(4):
        var y := 325.0 + float(row) * 58.0
        for col in range(92):
            var x := float(col) * 142.0 + (71.0 if row % 2 == 1 else 0.0)
            draw_rect(Rect2(x, y, 135.0, 3.0), Color(0.24, 0.28, 0.38, 0.55))
            draw_line(Vector2(x + 65.0, y + 3.0), Vector2(x + 65.0, y + 52.0), Color(0.24, 0.28, 0.38, 0.35), 2.0)

    draw_string(font, Vector2(180, 420), "KEEP YOUR WHEELS MOVING", HORIZONTAL_ALIGNMENT_LEFT, -1, 31, Color(0.20, 0.82, 0.82, 0.75))
    draw_string(font, Vector2(2380, 392), "NIGHT SHIFT", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1.0, 0.48, 0.28, 0.82))
    draw_string(font, Vector2(6200, 420), "NO RULES / JUST LINES", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(0.89, 0.74, 0.37, 0.78))
    draw_string(font, Vector2(10420, 420), "PUSH FURTHER", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.25, 0.78, 0.92, 0.78))

    var ground := Color(0.15, 0.18, 0.22)
    var concrete := Color(0.34, 0.39, 0.43)
    _draw_surface(PackedVector2Array([Vector2(0, 600), Vector2(1700, 600), Vector2(1700, 1100), Vector2(0, 1100)]), ground)
    _draw_surface(PackedVector2Array([Vector2(1680, 600), Vector2(1880, 500), Vector2(2070, 430), Vector2(2280, 430), Vector2(2280, 1100), Vector2(1680, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(2280, 430), Vector2(2730, 430), Vector2(2730, 1100), Vector2(2280, 1100)]), ground.darkened(0.12))
    _draw_surface(PackedVector2Array([Vector2(2730, 430), Vector2(2940, 505), Vector2(3150, 600), Vector2(3150, 1100), Vector2(2730, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(3150, 600), Vector2(3380, 600), Vector2(3380, 1100), Vector2(3150, 1100)]), ground)
    for i in range(9):
        var x := 3380.0 + float(i) * 42.0
        var top := 600.0 - float(i) * 15.0
        draw_rect(Rect2(x, top, 45, 1100.0 - top), concrete)
        draw_rect(Rect2(x, top, 45, 7), Color(0.72, 0.77, 0.78))
        draw_line(Vector2(x, top + 11), Vector2(x + 42, top + 11), Color(0.12, 0.17, 0.21), 2.0)
    draw_rect(Rect2(3760, 465, 490, 635), concrete)
    draw_rect(Rect2(3760, 465, 490, 6), Color(0.78, 0.82, 0.81))

    _draw_surface(PackedVector2Array([Vector2(4250, 465), Vector2(4480, 530), Vector2(4700, 600), Vector2(4700, 1100), Vector2(4250, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(4700, 600), Vector2(5050, 600), Vector2(5050, 1100), Vector2(4700, 1100)]), ground)
    _draw_surface(PackedVector2Array([Vector2(5050, 600), Vector2(5350, 475), Vector2(5550, 475), Vector2(5550, 1100), Vector2(5050, 1100)]), concrete)
    draw_rect(Rect2(5550, 475, 230, 625), ground.darkened(0.1))
    _draw_surface(PackedVector2Array([Vector2(5780, 475), Vector2(6070, 600), Vector2(6070, 1100), Vector2(5780, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(6070, 600), Vector2(6500, 600), Vector2(6500, 1100), Vector2(6070, 1100)]), ground)
    _draw_surface(PackedVector2Array([Vector2(6500, 455), Vector2(6700, 505), Vector2(6910, 570), Vector2(7110, 600), Vector2(7310, 570), Vector2(7510, 505), Vector2(7710, 455), Vector2(7710, 1100), Vector2(6500, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(7710, 600), Vector2(8650, 600), Vector2(8650, 1100), Vector2(7710, 1100)]), ground)
    for i in range(8):
        var x2 := 8650.0 + float(i) * 40.0
        var top2 := 600.0 - float(i) * 16.0
        draw_rect(Rect2(x2, top2, 43, 1100.0 - top2), concrete)
        draw_rect(Rect2(x2, top2, 43, 7), Color(0.72, 0.77, 0.78))
    draw_rect(Rect2(8970, 488, 390, 612), concrete)
    draw_rect(Rect2(8970, 488, 390, 6), Color(0.78, 0.82, 0.81))
    draw_rect(Rect2(9360, 600, 240, 500), ground)
    draw_rect(Rect2(9600, 515, 800, 585), concrete)
    draw_rect(Rect2(9600, 515, 800, 6), Color(0.78, 0.82, 0.81))
    _draw_surface(PackedVector2Array([Vector2(10400, 515), Vector2(10680, 600), Vector2(10680, 1100), Vector2(10400, 1100)]), concrete)
    _draw_surface(PackedVector2Array([Vector2(10680, 600), Vector2(LEVEL_END, 600), Vector2(LEVEL_END, 1100), Vector2(10680, 1100)]), ground)

    var rng := RandomNumberGenerator.new()
    rng.seed = 4812026
    for i in range(1900):
        var px := rng.randf_range(0.0, LEVEL_END)
        var py := rng.randf_range(610.0, 1050.0)
        var shade := rng.randf_range(0.04, 0.13)
        draw_circle(Vector2(px, py), rng.randf_range(0.6, 1.8), Color(shade, shade * 1.1, shade * 1.25, 0.45))

    for rail in rails:
        _draw_rail(rail["a"], rail["b"], 7)
    _draw_stage_details()

func _draw_neon_sign(at: Vector2, sign_text: String, accent: Color, width: float = 280.0) -> void:
    var rect := Rect2(at.x, at.y, width, 68.0)
    draw_rect(rect.grow(7.0), Color(0.015, 0.025, 0.04, 0.9))
    draw_rect(rect, Color(0.035, 0.055, 0.075, 0.96))
    draw_rect(Rect2(at.x + 5.0, at.y + 5.0, width - 10.0, 58.0), Color(0.055, 0.08, 0.11, 0.98))
    draw_rect(Rect2(at.x + 5.0, at.y + 5.0, width - 10.0, 2.0), accent)
    draw_rect(Rect2(at.x + 5.0, at.y + 61.0, width - 10.0, 2.0), accent.darkened(0.2))
    draw_string(font, Vector2(at.x + 18.0, at.y + 45.0), sign_text, HORIZONTAL_ALIGNMENT_LEFT, width - 30.0, 27, accent)
    for i in range(4):
        draw_circle(Vector2(at.x + 13.0 + float(i) * (width - 26.0) / 3.0, at.y + 34.0), 2.2, accent.lightened(0.15))

func _draw_graffiti(at: Vector2, accent: Color, word: String) -> void:
    draw_colored_polygon(PackedVector2Array([
        at + Vector2(-5, 8), at + Vector2(32,-42), at + Vector2(68,-16),
        at + Vector2(101,-49), at + Vector2(153,-2), at + Vector2(132,35),
        at + Vector2(75,24), at + Vector2(29,43)
    ]), Color(accent.r, accent.g, accent.b, 0.17))
    draw_line(at + Vector2(2, 16), at + Vector2(42, -22), accent, 8.0, true)
    draw_line(at + Vector2(42, -22), at + Vector2(75, 14), accent.lightened(0.2), 7.0, true)
    draw_line(at + Vector2(75, 14), at + Vector2(112, -31), Color("#f1c56f"), 7.0, true)
    draw_line(at + Vector2(112, -31), at + Vector2(145, 5), accent, 8.0, true)
    draw_string(font, at + Vector2(5, 65), word, HORIZONTAL_ALIGNMENT_LEFT, 190.0, 27, accent.lightened(0.14))

func _draw_trash_bin(x: float, y: float) -> void:
    draw_rect(Rect2(x - 18, y - 54, 36, 55), Color("#111a24"))
    draw_rect(Rect2(x - 14, y - 50, 28, 46), Color("#31505a"))
    draw_rect(Rect2(x - 21, y - 58, 42, 8), Color("#83969a"))
    draw_line(Vector2(x - 11, y - 35), Vector2(x + 11, y - 35), Color("#91a7a8"), 2.0)
    draw_line(Vector2(x - 9, y - 17), Vector2(x + 9, y - 17), Color("#91a7a8"), 2.0)
    draw_circle(Vector2(x - 10, y + 1), 3.0, Color("#101820"))
    draw_circle(Vector2(x + 10, y + 1), 3.0, Color("#101820"))

func _draw_bench(x: float, y: float) -> void:
    draw_rect(Rect2(x - 48, y - 32, 96, 9), Color("#252e38"))
    draw_rect(Rect2(x - 48, y - 41, 96, 8), Color("#8a6a4e"))
    for i in range(4):
        draw_line(Vector2(x - 42 + i * 28, y - 40), Vector2(x - 42 + i * 28, y - 32), Color("#bf9866"), 2.0)
    draw_line(Vector2(x - 34, y - 30), Vector2(x - 40, y), Color("#53616b"), 5.0)
    draw_line(Vector2(x + 34, y - 30), Vector2(x + 40, y), Color("#53616b"), 5.0)
    draw_line(Vector2(x - 47, y - 1), Vector2(x + 47, y - 1), Color("#52616d"), 4.0)

func _draw_light_pole(x: float, y: float, tint: Color) -> void:
    draw_line(Vector2(x, y), Vector2(x, y - 205), Color("#202b36"), 11.0, true)
    draw_line(Vector2(x - 2, y - 3), Vector2(x - 2, y - 200), Color("#687983"), 2.0, true)
    draw_line(Vector2(x, y - 198), Vector2(x + 39, y - 215), Color("#202b36"), 7.0, true)
    draw_line(Vector2(x + 15, y - 209), Vector2(x + 47, y - 209), tint, 8.0, true)
    draw_circle(Vector2(x + 42, y - 209), 9.0, Color(tint.r, tint.g, tint.b, 0.28))

func _draw_stage_details() -> void:
    # Layered retaining wall: poured concrete, repair seams, vents and posters.
    draw_rect(Rect2(0, 300, LEVEL_END, 168), Color("#202c38"))
    draw_rect(Rect2(0, 305, LEVEL_END, 4), Color("#47525c"))
    draw_rect(Rect2(0, 462, LEVEL_END, 7), Color("#101923"))
    for i in range(32):
        var x := float(i) * 410.0
        draw_rect(Rect2(x, 310, 9, 151), Color("#34414b"))
        draw_line(Vector2(x + 14, 338), Vector2(x + 385, 338), Color(0.55,0.63,0.66,0.07), 2.0)
        draw_line(Vector2(x + 24, 451), Vector2(x + 385, 451), Color(0.01,0.02,0.03,0.28), 2.0)
        draw_rect(Rect2(x + 24, 357, 118, 67), Color("#26343e"))
        draw_rect(Rect2(x + 30, 363, 106, 55), Color("#141f2a"))
        draw_line(Vector2(x + 38, 377), Vector2(x + 125, 377), Color(0.62,0.71,0.72,0.18), 2.0)
        draw_line(Vector2(x + 38, 386), Vector2(x + 109, 386), Color(0.62,0.71,0.72,0.12), 2.0)
    _draw_neon_sign(Vector2(270, 330), "NIGHT SHIFT", Color("#ff925f"), 300.0)
    _draw_neon_sign(Vector2(2380, 330), "NO SLEEP", Color("#6de2db"), 244.0)
    _draw_neon_sign(Vector2(6120, 330), "KEEP ROLLING", Color("#f5c66d"), 330.0)
    _draw_neon_sign(Vector2(10180, 330), "NEON PUSH", Color("#70cfff"), 286.0)
    _draw_graffiti(Vector2(1180, 415), Color("#50c8bc"), "NO BRAKES")
    _draw_graffiti(Vector2(4650, 415), Color("#ec865d"), "AFTER DARK")
    _draw_graffiti(Vector2(8070, 415), Color("#d5b66f"), "STAY LOOSE")
    _draw_graffiti(Vector2(11200, 415), Color("#70cfff"), "GO FASTER")

    # Structural lights and cable runs establish scale across the long park.
    for x in [840.0, 2870.0, 4870.0, 7090.0, 9230.0, 11900.0]:
        _draw_light_pole(x, 600.0, Color("#f0b66b") if int(x) % 2 == 0 else Color("#75d9ed"))
    for i in range(8):
        var x := float(i) * 1740.0
        draw_line(Vector2(x, 286), Vector2(x + 880.0, 314), Color(0.04,0.07,0.10,0.78), 3.0)
        draw_line(Vector2(x + 270.0, 297), Vector2(x + 270.0, 318), Color("#303e49"), 2.0)

    # Street furniture makes the space feel inhabited rather than like a test track.
    _draw_bench(970, 600)
    _draw_trash_bin(1510, 600)
    _draw_bench(2920, 430)
    _draw_trash_bin(4870, 600)
    _draw_bench(6200, 600)
    _draw_trash_bin(8420, 600)
    _draw_bench(9300, 600)
    _draw_trash_bin(11760, 600)
    for x in [600.0, 1600.0, 2570.0, 3170.0, 4880.0, 5900.0, 7940.0, 9440.0, 10920.0, 12420.0]:
        draw_rect(Rect2(x - 5, 575, 10, 25), Color("#c17a4d"))
        draw_rect(Rect2(x - 8, 573, 16, 5), Color("#e3b46e"))
        draw_line(Vector2(x, 579), Vector2(x, 596), Color("#4f3430"), 2.0)

    # Road paint, patched concrete, drain grates and scuff marks.
    var detail_rng := RandomNumberGenerator.new()
    detail_rng.seed = 20261211
    for i in range(420):
        var px := detail_rng.randf_range(25.0, LEVEL_END - 25.0)
        var py := detail_rng.randf_range(610.0, 1060.0)
        var width := detail_rng.randf_range(8.0, 46.0)
        var alpha := detail_rng.randf_range(0.025, 0.09)
        draw_line(Vector2(px, py), Vector2(px + width, py + detail_rng.randf_range(-1.5, 1.5)), Color(0.72,0.78,0.79,alpha), detail_rng.randf_range(1.0, 3.0))
    for x in [720.0, 1960.0, 3060.0, 4760.0, 6380.0, 7840.0, 9470.0, 10820.0, 12200.0]:
        draw_rect(Rect2(x, 608, 80, 13), Color("#29323a"))
        for i in range(8):
            draw_line(Vector2(x + 5 + i * 10, 611), Vector2(x + i * 10, 619), Color("#718188"), 2.0)
        draw_line(Vector2(x - 10, 625), Vector2(x + 92, 625), Color(0.88,0.92,0.9,0.20), 2.0)

    # Concrete edge chips and bright coping highlights around the bowl and ledges.
    for x in [1700.0, 2280.0, 2730.0, 3150.0, 4250.0, 4700.0, 5050.0, 5550.0, 5780.0, 6500.0, 7710.0, 8650.0, 8970.0, 9360.0, 9600.0, 10400.0, 10680.0]:
        draw_line(Vector2(x, 598), Vector2(x + 22, 590), Color(0.88,0.90,0.85,0.24), 2.0)
        draw_line(Vector2(x + 8, 617), Vector2(x + 30, 623), Color(0.02,0.03,0.04,0.36), 2.0)
