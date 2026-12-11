extends Node2D

var pose: String = "ride"
var trick: String = ""
var progress: float = 0.0
var facing_left: bool = false
var speed: float = 0.0
var elapsed: float = 0.0
var crouch: float = 0.05
var body_bob: float = 0.0
var board_rotation: float = 0.0
var board_scale_x: float = 1.0
var board_scale_y: float = 1.0
var board_underside: bool = false

const HOODIE := Color("#d79a3c")
const HOODIE_LIGHT := Color("#f2c46b")
const HOODIE_DARK := Color("#87522c")
const PANTS := Color("#333944")
const PANTS_LIGHT := Color("#555d68")
const SHOE := Color("#a74b43")
const SHOE_LIGHT := Color("#e0b8a1")
const SKIN := Color("#d59a76")
const OUTLINE := Color("#202631")
const DECK := Color("#e5b768")

func set_state(next_pose: String, next_trick: String, next_progress: float, next_facing_left: bool, next_speed: float) -> void:
    pose = next_pose
    trick = next_trick
    progress = clampf(next_progress, 0.0, 1.0)
    facing_left = next_facing_left
    speed = next_speed
    scale.x = -1.0 if facing_left else 1.0
    queue_redraw()

func _process(delta: float) -> void:
    elapsed += delta
    var target_crouch := 0.06
    match pose:
        "push": target_crouch = 0.18
        "manual": target_crouch = 0.23
        "land": target_crouch = 0.34
        "grind": target_crouch = 0.14
        "air": target_crouch = 0.20
    crouch = lerpf(crouch, target_crouch, minf(1.0, delta * 12.0))
    body_bob = sin(elapsed * 9.0) * minf(absf(speed) / 900.0, 1.0) * 1.6

    board_rotation = 0.0
    board_scale_x = 1.0
    board_scale_y = 1.0
    board_underside = false
    if pose == "air":
        board_rotation = -0.10
    elif pose == "grind":
        board_rotation = -0.035
    elif pose == "push":
        board_rotation = sin(elapsed * 12.0) * 0.025

    if trick == "KICKFLIP":
        var roll := PI * progress
        board_scale_y = maxf(0.12, absf(cos(roll)))
        board_underside = cos(roll) < 0.0
        board_rotation += sin(roll) * 0.10
    elif trick == "SHOVE-IT":
        board_scale_x = maxf(0.10, absf(cos(PI * progress)))
        board_rotation += sin(TAU * progress) * 0.32
    elif trick == "OLLIE":
        board_rotation -= sin(progress * PI) * 0.11

    queue_redraw()

func _draw_segment(a: Vector2, b: Vector2, width: float, color: Color, highlight: bool = true) -> void:
    draw_line(a, b, OUTLINE, width + 4.0, true)
    draw_line(a, b, color, width, true)
    draw_circle(a, width * 0.5, color)
    draw_circle(b, width * 0.5, color)
    if highlight:
        var offset := Vector2(-1.0, -1.0)
        draw_line(a + offset, b + offset, color.lightened(0.16), maxf(1.5, width * 0.15), true)

func _draw_board() -> void:
    draw_set_transform(Vector2(0.0, 5.0), board_rotation, Vector2(board_scale_x, board_scale_y))
    draw_rect(Rect2(-57.0, -4.0, 114.0, 8.0), OUTLINE)
    draw_rect(Rect2(-52.0, -3.0, 104.0, 5.0), Color("#29313c") if not board_underside else Color("#b95b42"))
    if board_underside:
        draw_colored_polygon(PackedVector2Array([Vector2(-33,-2),Vector2(-8,-2),Vector2(5,2),Vector2(-25,2)]), Color("#e8bf69"))
        draw_circle(Vector2(18.0, -0.5), 1.8, Color("#f2d99b"))
    else:
        draw_line(Vector2(-36.0, -1.0), Vector2(36.0, -1.0), Color("#6d7b84"), 1.3)
        draw_circle(Vector2(0.0, 0.0), 1.6, Color("#e3a65c"))
    for wheel_x in [-36.0, 36.0]:
        draw_line(Vector2(wheel_x, 2.0), Vector2(wheel_x, 9.0), Color("#9daeb1"), 3.0)
        draw_circle(Vector2(wheel_x, 12.0), 5.5, OUTLINE)
        draw_circle(Vector2(wheel_x, 12.0), 3.1, Color("#ded6bd"))
        draw_circle(Vector2(wheel_x, 12.0), 1.1, Color("#778b91"))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw() -> void:
    # Soft contact shadow and board are separate from the rider animation.
    draw_set_transform(Vector2(0.0, 16.0), 0.0, Vector2.ONE)
    draw_circle(Vector2.ZERO, 42.0, Color(0.015, 0.025, 0.04, 0.15))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    _draw_board()
    if pose == "grind":
        for spark_i in range(6):
            var spark_phase := elapsed * 22.0 + float(spark_i) * 1.7
            var spark_origin := Vector2(35.0 + sin(spark_phase) * 4.0, 14.0 + cos(spark_phase * 0.7) * 2.0)
            var spark_end := spark_origin + Vector2(8.0 + float(spark_i % 3) * 4.0, 5.0 + sin(spark_phase) * 8.0)
            draw_line(spark_origin, spark_end, Color("#f5ca73") if spark_i % 2 == 0 else Color("#79e6e1"), 2.0, true)

    var air := pose == "air" or pose == "grind"
    var crouch_offset := crouch * 13.0
    var hip_y := -42.0 + crouch_offset * 0.40
    var shoulder_y := -83.0 + crouch_offset * 0.25
    var leg_splay := 0.0
    if trick == "KICKFLIP" or trick == "SHOVE-IT":
        leg_splay = sin(progress * PI) * 7.0
    if pose == "air":
        hip_y -= 3.0

    # Rear and front legs: visible joints and shoe silhouettes make the pose readable.
    var back_hip := Vector2(-8.0, hip_y)
    var front_hip := Vector2(11.0, hip_y)
    var knee_back := Vector2(-21.0 - leg_splay * 0.5, -23.0 + crouch_offset * 0.5 - (7.0 if air else 0.0))
    var knee_front := Vector2(18.0 + leg_splay, -22.0 + crouch_offset * 0.55 - (8.0 if air else 0.0))
    var ankle_back := Vector2(-24.0 - leg_splay * 0.65, -2.0 - (13.0 if air else 0.0))
    var ankle_front := Vector2(24.0 + leg_splay * 0.8, -2.0 - (12.0 if air else 0.0))
    if pose == "manual":
        knee_front.x += 10.0
        ankle_front.x += 20.0
        ankle_front.y -= 2.0
    _draw_segment(back_hip, knee_back, 15.0, PANTS)
    _draw_segment(knee_back, ankle_back, 13.0, PANTS)
    _draw_segment(front_hip, knee_front, 15.0, PANTS)
    _draw_segment(knee_front, ankle_front, 13.0, PANTS)
    draw_line(knee_back + Vector2(-3, 6), knee_back + Vector2(5, 9), PANTS_LIGHT, 2.0)
    draw_line(knee_front + Vector2(-1, 7), knee_front + Vector2(7, 10), PANTS_LIGHT, 2.0)
    _draw_segment(ankle_back + Vector2(-5, -1), ankle_back + Vector2(12, -1), 12.0, SHOE)
    _draw_segment(ankle_front + Vector2(-5, -1), ankle_front + Vector2(13, -1), 12.0, SHOE)
    draw_line(ankle_back + Vector2(-2, -5), ankle_back + Vector2(8, -5), SHOE_LIGHT, 2.0)
    draw_line(ankle_front + Vector2(-1, -5), ankle_front + Vector2(9, -5), SHOE_LIGHT, 2.0)

    # Backpack silhouette behind the hoodie.
    draw_colored_polygon(PackedVector2Array([
        Vector2(-20, -98), Vector2(-34, -93), Vector2(-39, -71),
        Vector2(-31, -49), Vector2(-15, -54), Vector2(-10, -82)
    ]), Color("#252d37"))
    draw_line(Vector2(-29, -85), Vector2(-19, -59), Color("#59616a"), 2.0)

    # Torso and oversized hoodie.
    draw_set_transform(Vector2(0.0, shoulder_y + 7.0 + body_bob), -0.10 if air else -0.035, Vector2.ONE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-18,-13), Vector2(-14,-28), Vector2(-8,-34), Vector2(15,-34),
        Vector2(22,-23), Vector2(21,2), Vector2(14,15), Vector2(-18,13), Vector2(-23,2)
    ]), OUTLINE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-16,-13), Vector2(-12,-27), Vector2(-6,-31), Vector2(13,-31),
        Vector2(19,-21), Vector2(17,1), Vector2(12,11), Vector2(-15,10), Vector2(-20,1)
    ]), HOODIE)
    draw_line(Vector2(-11,-23), Vector2(8,-18), HOODIE_LIGHT, 2.0)
    draw_line(Vector2(-14,-3), Vector2(13,3), HOODIE_DARK, 2.0)
    draw_line(Vector2(0,-27), Vector2(1,-6), Color("#f2ca76"), 2.0)
    draw_colored_polygon(PackedVector2Array([Vector2(-7,3),Vector2(8,3),Vector2(10,8),Vector2(-8,8)]), Color("#b8762f"))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

    # Arms counterbalance the board: low while cruising, wide in the air.
    var shoulder_back := Vector2(-15.0, shoulder_y - 4.0)
    var shoulder_front := Vector2(15.0, shoulder_y - 4.0)
    var hand_back := Vector2(-40.0, -60.0 if air else -68.0)
    var hand_front := Vector2(46.0, -73.0 if air else -65.0)
    var elbow_back := Vector2(-30.0, -76.0)
    var elbow_front := Vector2(31.0, -82.0)
    if pose == "push":
        hand_back = Vector2(-47.0, -48.0 + sin(elapsed * 13.0) * 9.0)
        elbow_back = Vector2(-29.0, -61.0)
        hand_front = Vector2(31.0, -63.0)
    if air:
        hand_back = Vector2(-54.0, -92.0 + sin(progress * PI) * 8.0)
        hand_front = Vector2(57.0, -90.0 - sin(progress * PI) * 6.0)
        elbow_back = Vector2(-34.0, -86.0)
        elbow_front = Vector2(35.0, -86.0)
    _draw_segment(shoulder_back, elbow_back, 12.0, HOODIE)
    _draw_segment(elbow_back, hand_back, 10.0, HOODIE)
    _draw_segment(shoulder_front, elbow_front, 12.0, HOODIE)
    _draw_segment(elbow_front, hand_front, 10.0, HOODIE)
    draw_circle(hand_back, 5.0, SKIN)
    draw_circle(hand_front, 5.0, SKIN)

    # Neck, face, hair and beanie.
    draw_rect(Rect2(-2.0, shoulder_y - 8.0, 13.0, 15.0), SKIN)
    draw_circle(Vector2(7.0, shoulder_y - 22.0), 18.0, OUTLINE)
    draw_circle(Vector2(7.0, shoulder_y - 22.0), 15.5, SKIN)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-9, shoulder_y - 33), Vector2(-3, shoulder_y - 42),
        Vector2(9, shoulder_y - 43), Vector2(21, shoulder_y - 35),
        Vector2(22, shoulder_y - 24), Vector2(14, shoulder_y - 27),
        Vector2(7, shoulder_y - 35), Vector2(-4, shoulder_y - 25)
    ]), Color("#342d2a"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-10, shoulder_y - 31), Vector2(-8, shoulder_y - 43),
        Vector2(1, shoulder_y - 50), Vector2(14, shoulder_y - 48),
        Vector2(24, shoulder_y - 40), Vector2(23, shoulder_y - 34),
        Vector2(4, shoulder_y - 38)
    ]), Color("#314b59"))
    draw_line(Vector2(-7, shoulder_y - 35), Vector2(20, shoulder_y - 38), Color("#83a3ac"), 3.0)
    draw_circle(Vector2(15.0, shoulder_y - 22.0), 1.7, OUTLINE)
    draw_line(Vector2(18, shoulder_y - 14), Vector2(12, shoulder_y - 12), Color("#8b5147"), 1.6)
    draw_line(Vector2(-14, shoulder_y - 25), Vector2(-19, shoulder_y - 12), Color("#20252d"), 3.0)
