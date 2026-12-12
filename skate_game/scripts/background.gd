extends Node2D

var camera_x := 0.0
var level_id := 0
var sky_top := Color("#25364a")
var sky_bottom := Color("#e6a276")
var skyline := Color("#1c2733")
var farline := Color("#36404a")
var accent := Color("#efa85f")

func configure(value: int) -> void:
    level_id = value
    match level_id:
        0:
            sky_top = Color("#25394d")
            sky_bottom = Color("#e7a17b")
            skyline = Color("#273d49")
            farline = Color("#58696a")
            accent = Color("#f0b56f")
        1:
            sky_top = Color("#141e35")
            sky_bottom = Color("#ad7182")
            skyline = Color("#101827")
            farline = Color("#253449")
            accent = Color("#ef986b")
        2:
            sky_top = Color("#1a3347")
            sky_bottom = Color("#d17c56")
            skyline = Color("#142732")
            farline = Color("#344952")
            accent = Color("#e9b66b")
        3:
            sky_top = Color("#273f58")
            sky_bottom = Color("#c6a17c")
            skyline = Color("#263847")
            farline = Color("#526b72")
            accent = Color("#d6cf9e")
    queue_redraw()

func set_camera_x(value: float) -> void:
    camera_x = value
    queue_redraw()

func _draw() -> void:
    var base_x := camera_x * 0.24 - 600.0
    draw_rect(Rect2(base_x, 0, 19000, 720), sky_top)
    for band in range(8):
        var t := float(band) / 7.0
        var color := sky_top.lerp(sky_bottom, t)
        draw_rect(Rect2(base_x, float(band) * 84.0, 19000.0, 85.0), color)

    var sun := Vector2(camera_x * 0.28 + 960.0, 158.0)
    draw_circle(sun, 91.0, Color(accent.r, accent.g, accent.b, 0.07))
    draw_circle(sun, 62.0, Color(accent.r, accent.g, accent.b, 0.15))
    draw_circle(sun, 39.0, Color("#f5d7ac") if level_id != 1 else Color("#e9b2aa"))
    for i in range(42):
        var star_x := float((i * 317) % 17900) + camera_x * 0.30
        var star_y := float((i * 71) % 270) + 22.0
        draw_circle(Vector2(star_x, star_y), 1.1 + float(i % 3) * 0.5, Color(0.95,0.91,0.82,0.20 + float(i % 4) * 0.07))

    # Far distance: the silhouette changes with the selected district.
    if level_id == 3:
        for i in range(24):
            var x := float(i) * 720.0 + camera_x * 0.43 - 400.0
            var peak := 240.0 + float((i * 73) % 180)
            draw_colored_polygon(PackedVector2Array([
                Vector2(x, 480), Vector2(x + 280, peak), Vector2(x + 620, 480),
                Vector2(x + 720, 480), Vector2(x + 720, 650), Vector2(x, 650)
            ]), farline.darkened(0.08 if i % 2 == 0 else 0.0))
            draw_line(Vector2(x + 280, peak), Vector2(x + 390, peak + 76), Color(0.82,0.86,0.82,0.22), 3.0)
    else:
        for i in range(84):
            var x := float(i) * 218.0 + camera_x * 0.42 - 500.0
            var h := 110.0 + float((i * 83 + level_id * 47) % 245)
            var w := 104.0 + float((i * 31) % 100)
            var top := 485.0 - h
            draw_rect(Rect2(x, top, w, h + 190.0), skyline)
            draw_rect(Rect2(x + 5, top + 7, w - 10, 3), Color(0.75,0.83,0.89,0.14))
            var cols := int(w / 22.0)
            var rows := int(h / 29.0)
            for row in range(rows):
                for col in range(cols):
                    if ((i * 5 + row * 7 + col * 11) % 12) < 4:
                        var glow := accent if (i + col) % 3 == 0 else Color("#72a6b5")
                        draw_rect(Rect2(x + 11 + col * 22, top + 23 + row * 29, 7, 11), Color(glow.r,glow.g,glow.b,0.64))
            if level_id == 0 and i % 8 == 2:
                draw_rect(Rect2(x + w * 0.5, top - 15, 92, 15), Color("#303e47"))
                draw_line(Vector2(x + w * 0.5 + 10, top - 15), Vector2(x + w * 0.5 + 10, top - 62), Color("#586970"), 4.0)
            if level_id == 1 and i % 7 == 1:
                draw_line(Vector2(x + 14, top + 25), Vector2(x + 14, top + 110), Color("#59606a"), 3.0)
                draw_line(Vector2(x + 14, top + 45), Vector2(x + 49, top + 45), Color("#59606a"), 3.0)

    # The mid-ground has a unique silhouette for every map.
    draw_rect(Rect2(camera_x * 0.62 - 450.0, 525.0, 19000.0, 230.0), farline)
    for i in range(42):
        var x2 := float(i) * 430.0 + camera_x * 0.67 - 500.0
        var h2 := 48.0 + float((i * 61 + level_id * 29) % 122)
        draw_rect(Rect2(x2, 565.0 - h2, 290.0, h2 + 180.0), skyline.darkened(0.12))
        draw_line(Vector2(x2 + 8.0, 565.0 - h2), Vector2(x2 + 280.0, 565.0 - h2), Color(0.75,0.81,0.84,0.22), 3.0)
        for n in range(4):
            if (i + n) % 3 != 0:
                draw_rect(Rect2(x2 + 22 + n * 60, 565.0 - h2 + 24, 16, 22), Color(accent.r,accent.g,accent.b,0.35))

    if level_id == 0:
        _draw_palms()
        _draw_bridge()
    elif level_id == 1:
        _draw_city_fire_escapes()
    elif level_id == 2:
        _draw_harbor_cranes()
    else:
        _draw_hillside_trees()

    draw_rect(Rect2(camera_x * 0.76 - 500.0, 685.0, 19000.0, 50.0), Color("#0b1420"))

func _draw_palms() -> void:
    for i in range(18):
        var x := float(i) * 960.0 + camera_x * 0.70 - 500.0
        var height := 145.0 + float((i * 39) % 80)
        draw_line(Vector2(x, 566), Vector2(x + 8, 566 - height), Color("#172a2c"), 13.0, true)
        var crown := Vector2(x + 8, 566 - height)
        for frond in range(6):
            var angle := -PI * 0.95 + float(frond) * PI * 0.38
            var end := crown + Vector2(cos(angle) * 82.0, sin(angle) * 40.0)
            draw_line(crown, end, Color("#243d35"), 7.0, true)
            draw_line(end, end + Vector2(16, 12), Color("#243d35"), 3.0)

func _draw_bridge() -> void:
    for i in range(4):
        var x := float(i) * 4300.0 + camera_x * 0.72 - 500.0
        draw_rect(Rect2(x, 465, 920, 14), Color("#202f3b"))
        for j in range(8):
            var px := x + float(j) * 126.0
            draw_line(Vector2(px, 466), Vector2(px, 566), Color("#303f4a"), 5.0)
        draw_line(Vector2(x, 465), Vector2(x + 920, 465), Color("#738089"), 3.0)

func _draw_city_fire_escapes() -> void:
    for i in range(24):
        var x := float(i) * 720.0 + camera_x * 0.70 - 500.0
        var y := 395.0 + float((i * 31) % 95)
        draw_line(Vector2(x, y), Vector2(x, y + 125), Color("#78828a"), 5.0)
        draw_line(Vector2(x, y + 125), Vector2(x + 100, y + 125), Color("#78828a"), 5.0)
        draw_line(Vector2(x + 100, y + 125), Vector2(x + 100, y + 250), Color("#78828a"), 5.0)
        draw_line(Vector2(x, y), Vector2(x + 100, y + 125), Color("#78828a"), 3.0)

func _draw_harbor_cranes() -> void:
    for i in range(13):
        var x := float(i) * 1380.0 + camera_x * 0.68 - 500.0
        var top := 245.0 + float((i * 33) % 95)
        draw_line(Vector2(x, 572), Vector2(x, top), Color("#1e3139"), 10.0)
        draw_line(Vector2(x - 95, top), Vector2(x + 245, top), Color("#1e3139"), 9.0)
        draw_line(Vector2(x + 185, top), Vector2(x + 185, top + 168), Color("#6b5745"), 4.0)
        draw_line(Vector2(x - 70, top + 12), Vector2(x + 195, top + 12), Color("#64747a"), 3.0)

func _draw_hillside_trees() -> void:
    for i in range(48):
        var x := float(i) * 385.0 + camera_x * 0.66 - 500.0
        var h := 45.0 + float((i * 23) % 80)
        draw_line(Vector2(x, 585), Vector2(x, 585 - h), Color("#253934"), 5.0)
        draw_circle(Vector2(x, 585 - h - 18), 25.0 + float(i % 4) * 5.0, Color("#344d44"))
