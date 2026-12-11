extends Node2D

var camera_x: float = 0.0

func set_camera_x(value: float) -> void:
    camera_x = value
    queue_redraw()

func _draw() -> void:
    var origin := camera_x * 0.42 - 500.0
    draw_rect(Rect2(origin, 0, 16000, 720), Color("#101b31"))
    var sky_bands := [
        Color("#111b31"), Color("#18233c"), Color("#25314a"),
        Color("#342f46"), Color("#3a2b3b"), Color("#171f30")
    ]
    for i in range(sky_bands.size()):
        draw_rect(Rect2(origin, float(i) * 78.0, 16000.0, 79.0), sky_bands[i])

    # Haze, stars and a large moon sit behind the city silhouette.
    for i in range(72):
        var sx := float((i * 271) % 15700) + camera_x * 0.48
        var sy := float((i * 97) % 275) + 22.0
        var radius := 1.0 + float(i % 3) * 0.45
        draw_circle(Vector2(sx, sy), radius, Color(0.77,0.86,0.98,0.46 if i % 4 == 0 else 0.25))
    var moon := Vector2(camera_x * 0.48 + 1020.0, 142.0)
    draw_circle(moon, 83.0, Color(0.57,0.74,0.88,0.06))
    draw_circle(moon, 61.0, Color(0.75,0.84,0.93,0.13))
    draw_circle(moon, 44.0, Color("#c7d8e6"))
    draw_circle(moon + Vector2(11,-9), 6.0, Color("#a6bdce"))
    draw_circle(moon + Vector2(-17,10), 4.0, Color("#aec2d1"))

    # Far skyline: deep silhouettes with irregular rooflines and warm windows.
    for i in range(82):
        var x := float(i) * 205.0 + camera_x * 0.55
        var h := 100.0 + float((i * 67) % 210)
        var w := 108.0 + float((i * 29) % 85)
        var top := 474.0 - h
        draw_rect(Rect2(x, top, w, h + 180.0), Color("#101a2c"))
        draw_rect(Rect2(x + 4, top + 8, w - 8, 4), Color(0.43,0.54,0.66,0.26))
        if i % 5 == 0:
            draw_rect(Rect2(x + 9, top - 18, 3, 18), Color("#25374b"))
            draw_line(Vector2(x + 10, top - 18), Vector2(x + 10, top - 52), Color("#25374b"), 2.0)
        var columns := int(w / 22.0)
        var rows := int(h / 27.0)
        for row in range(rows):
            for col in range(columns):
                var lit := ((i * 7 + row * 3 + col * 11) % 11) < 4
                if lit:
                    var glow := Color("#e5a56b") if (i + col) % 3 == 0 else Color("#5b9bb4")
                    draw_rect(Rect2(x + 12.0 + col * 22.0, top + 22.0 + row * 27.0, 7.0, 11.0), Color(glow.r,glow.g,glow.b,0.66))
        if i % 13 == 3:
            draw_rect(Rect2(x + w * 0.5 - 18, top - 22, 36, 22), Color("#26364a"))
            draw_line(Vector2(x + w * 0.5, top - 22), Vector2(x + w * 0.5, top - 67), Color("#384b5c"), 3.0)

    # Mid-ground industrial roofs, water tanks, aerials and fire escapes.
    draw_rect(Rect2(camera_x * 0.68 - 250.0, 482.0, 16000.0, 238.0), Color("#0a1423"))
    for i in range(40):
        var x2 := float(i) * 420.0 + camera_x * 0.72
        var h2 := 48.0 + float((i * 43) % 100)
        draw_rect(Rect2(x2, 552.0 - h2, 286.0, h2 + 170.0), Color("#111d2b"))
        draw_line(Vector2(x2 + 8.0, 552.0 - h2), Vector2(x2 + 278.0, 552.0 - h2), Color("#425160"), 3.0)
        for window_i in range(5):
            if (i + window_i) % 3 != 0:
                draw_rect(Rect2(x2 + 19 + window_i * 48, 552.0 - h2 + 23, 15, 24), Color(0.87,0.56,0.34,0.44))
        if i % 6 == 1:
            draw_rect(Rect2(x2 + 84, 552.0 - h2 - 26, 68, 26), Color("#253545"))
            draw_rect(Rect2(x2 + 96, 552.0 - h2 - 40, 44, 14), Color("#374d5c"))
        if i % 7 == 3:
            draw_line(Vector2(x2 + 240, 552.0 - h2), Vector2(x2 + 240, 552.0 - h2 - 72), Color("#435869"), 3.0)
            draw_line(Vector2(x2 + 240, 552.0 - h2 - 72), Vector2(x2 + 280, 552.0 - h2 - 72), Color("#435869"), 3.0)

    # Telephone and power cables frame the upper skyline.
    for i in range(7):
        var x3 := float(i) * 2200.0 + camera_x * 0.75
        draw_line(Vector2(x3, 365), Vector2(x3 + 1060, 390), Color(0.015,0.025,0.045,0.76), 2.0)
        draw_line(Vector2(x3 + 120, 370), Vector2(x3 + 120, 401), Color("#253343"), 2.0)
    draw_rect(Rect2(camera_x * 0.70 - 200.0, 680.0, 16000.0, 40.0), Color("#070f1b"))
