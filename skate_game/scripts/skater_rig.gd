extends Node2D

var pose := "ride"
var trick := ""
var progress := 0.0
var facing_left := false
var speed := 0.0
var elapsed := 0.0
var crouch := 0.04
var lean := 0.0
var board_angle := 0.0
var board_scale := Vector2.ONE
var board_flip := false
var board_offset := Vector2.ZERO

const OUTLINE := Color("#20252b")
const HOOD := Color("#d9993f")
const HOOD_HI := Color("#f3c36d")
const HOOD_SHADE := Color("#925528")
const PANTS := Color("#333944")
const PANTS_HI := Color("#59616a")
const SKIN := Color("#d4a07d")
const SHOE := Color("#a44d45")
const SHOE_HI := Color("#e0c6aa")
const BOARD := Color("#d8a75d")
const METAL := Color("#9eabb0")

func set_state(next_pose: String,next_trick: String,next_progress: float,next_facing_left: bool,next_speed: float) -> void:
    pose = next_pose
    trick = next_trick
    progress = clampf(next_progress,0.0,1.0)
    facing_left = next_facing_left
    speed = next_speed
    scale.x = -1.0 if facing_left else 1.0
    queue_redraw()

func _process(delta: float) -> void:
    elapsed += delta
    var target_crouch := 0.035
    match pose:
        "push": target_crouch = 0.15
        "manual": target_crouch = 0.22
        "nose_manual": target_crouch = 0.26
        "grind": target_crouch = 0.12
        "air": target_crouch = 0.17
        "land": target_crouch = 0.39
    crouch = lerpf(crouch,target_crouch,1.0-exp(-11.0*delta))
    var bob := sin(elapsed*8.5)*minf(absf(speed)/850.0,1.0)*1.4
    lean = -0.06 if pose == "push" else (-0.02 if pose == "ride" else 0.0)
    if pose == "air":
        lean = -0.08
    if trick == "BACKSIDE 180":
        lean += sin(progress*PI)*0.22
    if trick == "FRONTSIDE 180":
        lean -= sin(progress*PI)*0.22

    board_angle = 0.0
    board_scale = Vector2.ONE
    board_flip = false
    board_offset = Vector2.ZERO
    if pose == "grind":
        board_angle = -0.035
    elif pose == "push":
        board_angle = sin(elapsed*11.0)*0.018
    elif pose == "air":
        board_angle = -0.07
        board_offset.y = -2.0

    if trick == "KICKFLIP" or trick == "VARIAL FLIP" or trick == "HARDFLIP" or trick == "360 FLIP":
        var flip_count := 1.0
        if trick == "360 FLIP":
            flip_count = 1.0
        board_scale.y = maxf(0.12,absf(cos(TAU*flip_count*progress)))
        board_flip = cos(TAU*flip_count*progress)<0.0
        board_angle += sin(TAU*progress)*0.10
        if trick == "VARIAL FLIP" or trick == "HARDFLIP" or trick == "360 FLIP":
            board_scale.x = maxf(0.2,absf(cos(PI*progress)))
            board_angle += sin(TAU*progress)*0.45
    elif trick == "HEELFLIP":
        board_scale.y = maxf(0.12,absf(cos(TAU*progress)))
        board_flip = cos(TAU*progress)<0.0
        board_angle -= sin(TAU*progress)*0.13
    elif trick == "POP SHOVE-IT":
        board_scale.x = maxf(0.12,absf(cos(PI*progress)))
        board_angle += sin(TAU*progress)*0.5
    elif trick == "BACKSIDE 180" or trick == "FRONTSIDE 180":
        board_angle += PI*progress*(1.0 if trick == "BACKSIDE 180" else -1.0)
    queue_redraw()

func _line(a: Vector2,b: Vector2,width: float,color: Color,outline: bool = true) -> void:
    if outline:
        draw_line(a,b,OUTLINE,width+3.0,true)
    draw_line(a,b,color,width,true)
    draw_circle(a,width*0.5,color)
    draw_circle(b,width*0.5,color)
    draw_line(a+Vector2(-0.7,-1.1),b+Vector2(-0.7,-1.1),color.lightened(0.2),maxf(1.0,width*0.12),true)

func _shoe(at: Vector2,angle: float = 0.0) -> void:
    draw_set_transform(at,angle,Vector2.ONE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-13,-5),Vector2(-8,-10),Vector2(7,-9),Vector2(17,-3),Vector2(16,3),Vector2(-12,3)
    ]),OUTLINE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-11,-5),Vector2(-6,-8),Vector2(8,-7),Vector2(14,-2),Vector2(12,1),Vector2(-10,1)
    ]),SHOE)
    draw_line(Vector2(-8,-5),Vector2(8,-5),SHOE_HI,2.0,true)
    draw_line(Vector2(-7,0),Vector2(12,0),Color("#f1dfc3"),2.0,true)
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _draw_board() -> void:
    draw_set_transform(board_offset,board_angle,board_scale)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-58,-4),Vector2(-52,-9),Vector2(48,-9),Vector2(59,-4),Vector2(55,4),Vector2(-54,4)
    ]),OUTLINE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-54,-3),Vector2(-49,-7),Vector2(47,-7),Vector2(55,-3),Vector2(51,2),Vector2(-51,2)
    ]),Color("#313943") if not board_flip else Color("#b35b42"))
    if board_flip:
        draw_colored_polygon(PackedVector2Array([Vector2(-32,-4),Vector2(-9,-5),Vector2(18,3),Vector2(-20,3)]),BOARD)
        draw_circle(Vector2(23,0),2.0,Color("#f4d994"))
    else:
        draw_line(Vector2(-34,-3),Vector2(34,-3),Color("#c7ae83"),1.4)
        draw_circle(Vector2(0,-3),2.0,Color("#f0c46f"))
    for x in [-36.0,36.0]:
        draw_line(Vector2(x,2),Vector2(x,9),METAL,3.0)
        draw_circle(Vector2(x,12),5.2,OUTLINE)
        draw_circle(Vector2(x,12),3.0,Color("#d9ddd5"))
        draw_circle(Vector2(x,12),1.1,Color("#64747c"))
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

func _draw() -> void:
    # Ground contact and board are separate drawn layers for a little depth.
    draw_set_transform(Vector2(0,18),0.0,Vector2(1.0,0.14))
    draw_circle(Vector2.ZERO,48.0,Color(0.01,0.02,0.03,0.17))
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
    _draw_board()

    var is_air := pose == "air" or pose == "grind"
    var c := crouch*17.0
    var hip_y := -45.0 + c*0.35
    var shoulder_y := -92.0 + c*0.30
    var splay := sin(progress*PI)*9.0 if trick != "" and is_air else 0.0
    var body_shift := Vector2(0,-1.0 if is_air else 0.0)

    # Rear leg, front leg, and loose trouser folds.
    var hip_back := Vector2(-10,hip_y)
    var hip_front := Vector2(12,hip_y)
    var knee_back := Vector2(-25-splay*0.35,-24+c*0.65-(6 if is_air else 0))
    var knee_front := Vector2(20+splay,-23+c*0.68-(7 if is_air else 0))
    var ankle_back := Vector2(-25-splay*0.55,-2-(10 if is_air else 0))
    var ankle_front := Vector2(25+splay*0.55,-2-(11 if is_air else 0))
    if pose == "manual":
        knee_front.x += 8
        ankle_front.x += 17
        ankle_front.y -= 3
    elif pose == "nose_manual":
        knee_back.x -= 10
        ankle_back.x -= 16
        ankle_back.y -= 4
    elif pose == "push":
        knee_back = Vector2(-36,-21+sin(elapsed*11.0)*8.0)
        ankle_back = Vector2(-61,7+sin(elapsed*11.0)*9.0)
    _line(hip_back,knee_back,16,PANTS)
    _line(knee_back,ankle_back,13,PANTS)
    _line(hip_front,knee_front,16,PANTS)
    _line(knee_front,ankle_front,13,PANTS)
    draw_line(knee_back+Vector2(-5,7),knee_back+Vector2(7,9),PANTS_HI,2.5,true)
    draw_line(knee_front+Vector2(-4,8),knee_front+Vector2(7,10),PANTS_HI,2.5,true)
    _shoe(ankle_back+Vector2(-2,-2),-0.04)
    _shoe(ankle_front+Vector2(5,-2),0.02)

    # Backpack and torso contour.
    draw_colored_polygon(PackedVector2Array([
        Vector2(-21,-103),Vector2(-37,-94),Vector2(-42,-71),Vector2(-31,-48),Vector2(-13,-55),Vector2(-10,-89)
    ]),Color("#252d37"))
    draw_line(Vector2(-30,-87),Vector2(-22,-61),Color("#667079"),2.2,true)

    draw_set_transform(body_shift,lean,Vector2.ONE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-22,shoulder_y+6),Vector2(-18,shoulder_y-15),Vector2(-8,shoulder_y-25),
        Vector2(13,shoulder_y-25),Vector2(23,shoulder_y-13),Vector2(22,shoulder_y+17),
        Vector2(15,shoulder_y+29),Vector2(-17,shoulder_y+25),Vector2(-25,shoulder_y+14)
    ]),OUTLINE)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-18,shoulder_y+6),Vector2(-15,shoulder_y-13),Vector2(-6,shoulder_y-21),
        Vector2(12,shoulder_y-21),Vector2(19,shoulder_y-10),Vector2(18,shoulder_y+14),
        Vector2(12,shoulder_y+24),Vector2(-14,shoulder_y+22),Vector2(-21,shoulder_y+12)
    ]),HOOD)
    draw_line(Vector2(-14,shoulder_y-8),Vector2(12,shoulder_y-4),HOOD_HI,3.0,true)
    draw_line(Vector2(-14,shoulder_y+11),Vector2(13,shoulder_y+13),HOOD_SHADE,2.2,true)
    draw_line(Vector2(1,shoulder_y-18),Vector2(3,shoulder_y+4),Color("#f3cb76"),2.1,true)
    draw_colored_polygon(PackedVector2Array([Vector2(-7,shoulder_y+11),Vector2(9,shoulder_y+11),Vector2(12,shoulder_y+18),Vector2(-9,shoulder_y+18)]),Color("#b97935"))
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)

    # Arms counterbalance the body and open wider during tricks.
    var shoulder_back := Vector2(-16,shoulder_y-10)
    var shoulder_front := Vector2(16,shoulder_y-10)
    var elbow_back := Vector2(-31,shoulder_y-29)
    var elbow_front := Vector2(32,shoulder_y-31)
    var hand_back := Vector2(-43,shoulder_y-8)
    var hand_front := Vector2(47,shoulder_y-11)
    if pose == "push":
        elbow_back = Vector2(-35,-94)
        hand_back = Vector2(-52,-74+sin(elapsed*11.0)*9.0)
        elbow_front = Vector2(30,-99)
        hand_front = Vector2(40,-92)
    elif is_air:
        elbow_back = Vector2(-37,shoulder_y-37)
        elbow_front = Vector2(38,shoulder_y-39)
        hand_back = Vector2(-58,shoulder_y-46+sin(progress*PI)*8.0)
        hand_front = Vector2(62,shoulder_y-43-sin(progress*PI)*7.0)
    if trick == "KICKFLIP" or trick == "HEELFLIP" or trick == "360 FLIP":
        hand_back.y -= sin(progress*PI)*8.0
        hand_front.y -= sin(progress*PI)*6.0
    _line(shoulder_back,elbow_back,13,HOOD)
    _line(elbow_back,hand_back,10,HOOD)
    _line(shoulder_front,elbow_front,13,HOOD)
    _line(elbow_front,hand_front,10,HOOD)
    draw_circle(hand_back,5.2,SKIN)
    draw_circle(hand_front,5.2,SKIN)

    # Neck, face, hair, beanie and small ink details.
    draw_rect(Rect2(-2,shoulder_y-18,13,18),SKIN)
    draw_circle(Vector2(8,shoulder_y-35),18.0,OUTLINE)
    draw_circle(Vector2(8,shoulder_y-35),15.5,SKIN)
    draw_colored_polygon(PackedVector2Array([
        Vector2(-9,shoulder_y-46),Vector2(-7,shoulder_y-58),Vector2(1,shoulder_y-64),
        Vector2(14,shoulder_y-61),Vector2(24,shoulder_y-51),Vector2(23,shoulder_y-38),
        Vector2(15,shoulder_y-42),Vector2(6,shoulder_y-51),Vector2(-4,shoulder_y-39)
    ]),Color("#342e2b"))
    draw_colored_polygon(PackedVector2Array([
        Vector2(-10,shoulder_y-45),Vector2(-8,shoulder_y-58),Vector2(0,shoulder_y-67),
        Vector2(14,shoulder_y-65),Vector2(25,shoulder_y-55),Vector2(25,shoulder_y-47),
        Vector2(8,shoulder_y-53)
    ]),Color("#314d5b"))
    draw_line(Vector2(-8,shoulder_y-49),Vector2(21,shoulder_y-52),Color("#83a3ad"),3.0,true)
    draw_circle(Vector2(15,shoulder_y-35),1.7,OUTLINE)
    draw_line(Vector2(18,shoulder_y-27),Vector2(12,shoulder_y-25),Color("#8b5147"),1.6,true)
