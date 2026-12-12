extends Node2D

const LEVEL_END := 12800.0
const LIGHT_GLOW: Texture2D = preload("res://assets/glow.svg")

var level_id := 0
var rails: Array[Dictionary] = []
var surfaces: Array[Dictionary] = []
var font: Font

func configure(value: int) -> void:
    level_id = clampi(value, 0, 3)

func get_level_end() -> float:
    return LEVEL_END

func _ready() -> void:
    font = ThemeDB.fallback_font
    _build_collision()
    _build_rails()
    _add_lights()
    queue_redraw()

func _add_rect_surface(x1: float, top: float, x2: float, bottom: float, color: Color = Color()) -> void:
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
    surfaces.append({"points":PackedVector2Array([Vector2(x1,top),Vector2(x2,top),Vector2(x2,bottom),Vector2(x1,bottom)]),"color":color})

func _add_poly_surface(points: PackedVector2Array, color: Color = Color()) -> void:
    var body := StaticBody2D.new()
    body.collision_layer = 1
    body.collision_mask = 0
    var collision := CollisionPolygon2D.new()
    collision.build_mode = CollisionPolygon2D.BUILD_SOLIDS
    collision.polygon = points
    body.add_child(collision)
    add_child(body)
    surfaces.append({"points":points,"color":color})

func _build_collision() -> void:
    match level_id:
        0: _build_riverside()
        1: _build_downtown()
        2: _build_harbor()
        3: _build_hillside()
    _add_rect_surface(LEVEL_END - 300, 600, LEVEL_END, 1100)

func _build_riverside() -> void:
    var concrete := Color("#56616a")
    _add_rect_surface(0,600,1420,1100)
    _add_poly_surface(PackedVector2Array([Vector2(1420,600),Vector2(1720,500),Vector2(2020,445),Vector2(2260,445),Vector2(2260,1100),Vector2(1420,1100)]), concrete)
    _add_rect_surface(2260,445,2800,1100,Color("#384650"))
    _add_poly_surface(PackedVector2Array([Vector2(2800,445),Vector2(3020,510),Vector2(3230,600),Vector2(3230,1100),Vector2(2800,1100)]), concrete)
    _add_rect_surface(3230,600,3460,1100)
    for i in range(9):
        var x := 3460.0 + float(i) * 42.0
        var top := 600.0 - float(i) * 15.0
        _add_rect_surface(x,top,x+44,1100,concrete)
    _add_rect_surface(3850,465,4350,1100,Color("#48555e"))
    _add_poly_surface(PackedVector2Array([Vector2(4350,465),Vector2(4590,530),Vector2(4830,600),Vector2(4830,1100),Vector2(4350,1100)]), concrete)
    _add_rect_surface(4830,600,5230,1100)
    _add_poly_surface(PackedVector2Array([Vector2(5230,600),Vector2(5520,470),Vector2(5760,470),Vector2(5760,1100),Vector2(5230,1100)]), concrete)
    _add_rect_surface(5760,470,5980,1100)
    _add_poly_surface(PackedVector2Array([Vector2(5980,470),Vector2(6280,600),Vector2(6280,1100),Vector2(5980,1100)]), concrete)
    _add_rect_surface(6280,600,6770,1100)
    _add_poly_surface(PackedVector2Array([Vector2(6770,455),Vector2(6970,505),Vector2(7180,570),Vector2(7380,600),Vector2(7580,570),Vector2(7780,505),Vector2(7980,455),Vector2(7980,1100),Vector2(6770,1100)]), Color("#667178"))
    _add_rect_surface(7980,600,8920,1100)
    for i in range(8):
        var x2 := 8920.0 + float(i) * 40.0
        var top2 := 600.0 - float(i) * 16.0
        _add_rect_surface(x2,top2,x2+43,1100,concrete)
    _add_rect_surface(9270,488,9670,1100,Color("#48555e"))
    _add_rect_surface(9670,600,9910,1100)
    _add_rect_surface(9910,515,10710,1100,concrete)
    _add_poly_surface(PackedVector2Array([Vector2(10710,515),Vector2(10990,600),Vector2(10990,1100),Vector2(10710,1100)]), concrete)
    _add_rect_surface(10990,600,LEVEL_END,1100)

func _build_downtown() -> void:
    var concrete := Color("#535e69")
    _add_rect_surface(0,600,980,1100)
    _add_rect_surface(980,525,1320,1100,Color("#6d7374"))
    _add_rect_surface(1320,600,1820,1100)
    _add_poly_surface(PackedVector2Array([Vector2(1820,600),Vector2(2060,555),Vector2(2290,490),Vector2(2520,490),Vector2(2520,1100),Vector2(1820,1100)]),concrete)
    _add_rect_surface(2520,490,3030,1100,Color("#454f5b"))
    _add_rect_surface(3030,600,3320,1100)
    for i in range(11):
        var x := 3320.0 + float(i) * 38.0
        var top := 600.0 - float(i) * 14.0
        _add_rect_surface(x,top,x+40,1100,concrete)
    _add_rect_surface(3760,446,4230,1100,Color("#667178"))
    _add_rect_surface(4230,600,4660,1100)
    _add_poly_surface(PackedVector2Array([Vector2(4660,600),Vector2(4930,465),Vector2(5100,465),Vector2(5100,1100),Vector2(4660,1100)]),concrete)
    _add_rect_surface(5100,465,5550,1100,Color("#46525d"))
    _add_poly_surface(PackedVector2Array([Vector2(5550,465),Vector2(5800,530),Vector2(6040,600),Vector2(6040,1100),Vector2(5550,1100)]),concrete)
    _add_rect_surface(6040,600,6720,1100)
    _add_rect_surface(6720,500,7190,1100,Color("#72777a"))
    _add_rect_surface(7190,600,7700,1100)
    _add_poly_surface(PackedVector2Array([Vector2(7700,600),Vector2(7980,490),Vector2(8200,490),Vector2(8200,1100),Vector2(7700,1100)]),concrete)
    _add_rect_surface(8200,490,8700,1100,Color("#45525d"))
    _add_rect_surface(8700,600,LEVEL_END,1100)

func _build_harbor() -> void:
    var concrete := Color("#5e6566")
    _add_rect_surface(0,600,1150,1100)
    _add_rect_surface(1150,535,1650,1100,Color("#69716e"))
    _add_rect_surface(1650,600,2230,1100)
    _add_poly_surface(PackedVector2Array([Vector2(2230,600),Vector2(2450,535),Vector2(2650,470),Vector2(3040,470),Vector2(3040,1100),Vector2(2230,1100)]),concrete)
    _add_rect_surface(3040,470,3690,1100,Color("#485a60"))
    _add_rect_surface(3690,600,4110,1100)
    _add_rect_surface(4110,510,4860,1100,Color("#8a6c51"))
    _add_rect_surface(4860,600,5270,1100)
    _add_poly_surface(PackedVector2Array([Vector2(5270,600),Vector2(5500,480),Vector2(5730,480),Vector2(5730,1100),Vector2(5270,1100)]),concrete)
    _add_rect_surface(5730,480,6320,1100,Color("#4e6063"))
    _add_rect_surface(6320,600,6900,1100)
    _add_rect_surface(6900,515,7420,1100,Color("#8a6c51"))
    _add_rect_surface(7420,600,8020,1100)
    _add_poly_surface(PackedVector2Array([Vector2(8020,600),Vector2(8240,505),Vector2(8420,505),Vector2(8420,1100),Vector2(8020,1100)]),concrete)
    _add_rect_surface(8420,505,9010,1100,Color("#4a6065"))
    _add_rect_surface(9010,600,LEVEL_END,1100)

func _build_hillside() -> void:
    var concrete := Color("#606d6b")
    _add_rect_surface(0,600,1050,1100)
    _add_poly_surface(PackedVector2Array([Vector2(1050,600),Vector2(1340,565),Vector2(1600,505),Vector2(1950,475),Vector2(1950,1100),Vector2(1050,1100)]),concrete)
    _add_rect_surface(1950,475,2530,1100,Color("#485d60"))
    _add_poly_surface(PackedVector2Array([Vector2(2530,475),Vector2(2820,520),Vector2(3100,600),Vector2(3100,1100),Vector2(2530,1100)]),concrete)
    _add_rect_surface(3100,600,3750,1100)
    _add_poly_surface(PackedVector2Array([Vector2(3750,600),Vector2(4040,515),Vector2(4300,465),Vector2(4600,465),Vector2(4600,1100),Vector2(3750,1100)]),concrete)
    _add_rect_surface(4600,465,5050,1100,Color("#4d625d"))
    _add_poly_surface(PackedVector2Array([Vector2(5050,465),Vector2(5300,530),Vector2(5560,600),Vector2(5560,1100),Vector2(5050,1100)]),concrete)
    _add_rect_surface(5560,600,6100,1100)
    _add_poly_surface(PackedVector2Array([Vector2(6100,600),Vector2(6410,480),Vector2(6700,480),Vector2(6700,1100),Vector2(6100,1100)]),Color("#6c7870"))
    _add_rect_surface(6700,480,7260,1100,Color("#4d625d"))
    _add_poly_surface(PackedVector2Array([Vector2(7260,480),Vector2(7560,550),Vector2(7850,600),Vector2(7850,1100),Vector2(7260,1100)]),concrete)
    _add_rect_surface(7850,600,LEVEL_END,1100)

func _build_rails() -> void:
    match level_id:
        0:
            rails = [
                {"a":Vector2(3360,510),"b":Vector2(3860,355),"name":"STAIR RAIL"},
                {"a":Vector2(3900,445),"b":Vector2(4350,445),"name":"LOW LEDGE"},
                {"a":Vector2(5400,455),"b":Vector2(5750,455),"name":"KICKER RAIL"},
                {"a":Vector2(6790,455),"b":Vector2(7000,510),"name":"BOWL COPING"},
                {"a":Vector2(7770,510),"b":Vector2(7980,455),"name":"BOWL COPING"},
                {"a":Vector2(8850,515),"b":Vector2(9300,375),"name":"STAIR RAIL"}
            ]
        1:
            rails = [
                {"a":Vector2(970,500),"b":Vector2(1320,500),"name":"BANK LEDGE"},
                {"a":Vector2(3340,510),"b":Vector2(3800,355),"name":"DOUBLE SET"},
                {"a":Vector2(3800,435),"b":Vector2(4230,435),"name":"PLAZA LEDGE"},
                {"a":Vector2(4930,455),"b":Vector2(5100,455),"name":"ROOFTOP RAIL"},
                {"a":Vector2(6740,480),"b":Vector2(7190,480),"name":"PLAZA LEDGE"},
                {"a":Vector2(7980,480),"b":Vector2(8200,480),"name":"DOWN RAIL"}
            ]
        2:
            rails = [
                {"a":Vector2(1130,465),"b":Vector2(1650,465),"name":"CONTAINER EDGE"},
                {"a":Vector2(4110,455),"b":Vector2(4860,455),"name":"LOADING DOCK"},
                {"a":Vector2(5480,440),"b":Vector2(5730,440),"name":"DOCK RAIL"},
                {"a":Vector2(6900,460),"b":Vector2(7420,460),"name":"CONTAINER TOP"},
                {"a":Vector2(8240,450),"b":Vector2(8420,450),"name":"SHIP RAIL"}
            ]
        3:
            rails = [
                {"a":Vector2(1260,535),"b":Vector2(1950,425),"name":"DOWNHILL RAIL"},
                {"a":Vector2(4040,480),"b":Vector2(4600,430),"name":"RIDGE RAIL"},
                {"a":Vector2(5050,480),"b":Vector2(5560,550),"name":"BANK COPING"},
                {"a":Vector2(6410,465),"b":Vector2(6700,465),"name":"HILLTOP LEDGE"},
                {"a":Vector2(7260,450),"b":Vector2(7850,560),"name":"DOWNHILL COPING"}
            ]

func get_rail_near(point: Vector2, max_distance: float = 82.0) -> Dictionary:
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
    var positions: Array[Vector2] = [Vector2(620,315),Vector2(2480,280),Vector2(4430,300),Vector2(6240,300),Vector2(8200,285),Vector2(10000,290),Vector2(11720,310)]
    for i in range(positions.size()):
        var lamp := PointLight2D.new()
        lamp.texture = LIGHT_GLOW
        lamp.position = positions[i]
        lamp.color = Color(0.32,0.76,1.0) if i % 2 == 0 else Color(1.0,0.48,0.27)
        lamp.energy = 0.68
        lamp.texture_scale = 2.7
        lamp.shadow_enabled = false
        add_child(lamp)

func _surface_color(index: int) -> Color:
    var value: Color = surfaces[index]["color"]
    if value == Color():
        match level_id:
            0: value = Color("#59656d")
            1: value = Color("#505b67")
            2: value = Color("#56666a")
            3: value = Color("#626e68")
    return value

func _draw() -> void:
    draw_rect(Rect2(0,300,LEVEL_END,300), Color("#1b2731"))
    for i in range(surfaces.size()):
        var points: PackedVector2Array = surfaces[i]["points"]
        var color := _surface_color(i)
        draw_colored_polygon(points, color)
        var top := PackedVector2Array()
        for p in points:
            if p.y < 800.0:
                top.append(p)
        if top.size() > 1:
            draw_polyline(top, Color("#c3c5bd"), 4.5, true)
            draw_polyline(top, Color(0.98,0.83,0.63,0.18), 1.3, true)

    var title: String = ["RIVERSIDE PARK","DOWNTOWN","THE HARBOR","HILLSIDE RUN"][level_id]
    var subtitle: String = ["PARK FLOW / NIGHT SESSION","CITY LINES / STREET TECH","DOCKS / STEEL / SPEED","DOWNHILL / TRANSITIONS"][level_id]
    draw_string(font, Vector2(180,420), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 33, Color("#f4c789"))
    draw_string(font, Vector2(182,448), subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.78,0.86,0.85,0.74))

    var rng := RandomNumberGenerator.new()
    rng.seed = 4812026 + level_id * 99
    for i in range(1150):
        var x := rng.randf_range(0.0,LEVEL_END)
        var y := rng.randf_range(612.0,1080.0)
        var length := rng.randf_range(4.0,32.0)
        var alpha := rng.randf_range(0.025,0.11)
        draw_line(Vector2(x,y),Vector2(x+length,y+rng.randf_range(-1.0,1.0)),Color(0.85,0.89,0.86,alpha),rng.randf_range(0.7,2.0),true)

    # Curbs, expansion seams and drainage give the pavement scale.
    for x in range(200, int(LEVEL_END), 340):
        draw_line(Vector2(x,610),Vector2(x+18,615),Color(0.03,0.04,0.05,0.26),2.0)
        draw_line(Vector2(x+120,625),Vector2(x+210,625),Color(0.82,0.85,0.82,0.10),1.4)
    for x in [720.0,1960.0,3060.0,4760.0,6380.0,7840.0,9470.0,10820.0,12200.0]:
        draw_rect(Rect2(x,608,80,13),Color("#27333b"))
        for i in range(8):
            draw_line(Vector2(x+5+i*10,611),Vector2(x+i*10,619),Color("#91a0a0"),1.8)

    for rail in rails:
        _draw_rail(rail["a"],rail["b"])

func _draw_rail(a: Vector2, b: Vector2) -> void:
    draw_line(a+Vector2(0,7),b+Vector2(0,7),Color("#101820"),13.0,true)
    draw_line(a,b,Color("#64777f"),8.0,true)
    draw_line(a+Vector2(0,-2),b+Vector2(0,-2),Color("#e3dfce"),2.0,true)
    var posts := maxi(3,int(a.distance_to(b)/85.0))
    for i in range(posts):
        var t := float(i)/maxf(1.0,float(posts-1))
        var p := a.lerp(b,t)
        draw_line(p+Vector2(0,5),p+Vector2(0,52),Color("#384954"),5.0,true)
