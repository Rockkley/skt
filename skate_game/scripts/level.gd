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
