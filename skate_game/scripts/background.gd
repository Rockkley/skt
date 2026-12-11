extends Node2D

var camera_x: float = 0.0

func set_camera_x(value: float) -> void:
    camera_x = value
    queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(camera_x * 0.42 - 300.0, 0.0, 15000.0, 720.0), Color(0.045, 0.065, 0.12))
    draw_circle(Vector2(camera_x * 0.48 + 1050.0, 138.0), 64.0, Color(0.75, 0.83, 0.94, 0.10))
    draw_circle(Vector2(camera_x * 0.48 + 1050.0, 138.0), 42.0, Color(0.82, 0.88, 0.96, 0.88))

    for i in range(72):
        var x := float(i) * 220.0 + camera_x * 0.58
        var h := 110.0 + float((i * 67) % 185)
        var w := 125.0 + float((i * 29) % 75)
        var top := 485.0 - h
        draw_rect(Rect2(x, top, w, h + 120.0), Color(0.055, 0.075, 0.13, 0.95))
        draw_rect(Rect2(x + 8.0, top + 10.0, w - 16.0, 4.0), Color(0.24, 0.32, 0.47, 0.55))
        var columns := int(w / 24.0)
        var rows := int(h / 29.0)
        for row in range(rows):
            for col in range(columns):
                var lit := ((i * 7 + row * 3 + col * 11) % 9) < 4
                if lit:
                    var glow := Color(0.92, 0.63, 0.36, 0.62) if (i + col) % 3 == 0 else Color(0.34, 0.72, 0.88, 0.58)
                    draw_rect(Rect2(x + 15.0 + col * 24.0, top + 25.0 + row * 29.0, 7.0, 11.0), glow)

    draw_rect(Rect2(camera_x * 0.60 - 200.0, 500.0, 15000.0, 220.0), Color(0.035, 0.05, 0.085, 0.85))
    for i in range(34):
        var x2 := float(i) * 410.0 + camera_x * 0.70
        var h2 := 55.0 + float((i * 43) % 95)
        draw_rect(Rect2(x2, 550.0 - h2, 270.0, h2 + 180.0), Color(0.025, 0.04, 0.07, 0.92))
        draw_line(Vector2(x2 + 10.0, 550.0 - h2), Vector2(x2 + 258.0, 550.0 - h2), Color(0.25, 0.38, 0.52, 0.34), 2.0)
