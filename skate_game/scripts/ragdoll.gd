extends Node2D

const OUTLINE := Color("#202631")
const CLOTH := Color("#d79a3c")
const CLOTH_DARK := Color("#87522c")
const PANTS := Color("#333944")
const SKIN := Color("#d59a76")
const SHOE := Color("#a74b43")
const BOARD := Color("#e5b768")

var body_parts: Dictionary = {}
var lifetime: float = 0.0

func start_crash(momentum: Vector2, facing_left: bool) -> void:
    var direction := -1.0 if facing_left else 1.0
    var torso := _make_box("Torso", Vector2(0, -61), Vector2(22, 34), CLOTH, 1.15)
    var head := _make_circle("Head", Vector2(4, -91), 13.0, SKIN, 0.45)
    var upper_back := _make_limb("UpperArmBack", Vector2(-19, -69), 28.0, 10.0, CLOTH, -0.78 * direction)
    var fore_back := _make_limb("ForearmBack", Vector2(-34, -51), 25.0, 8.0, SKIN, -1.05 * direction)
    var upper_front := _make_limb("UpperArmFront", Vector2(19, -70), 28.0, 10.0, CLOTH, 0.88 * direction)
    var fore_front := _make_limb("ForearmFront", Vector2(37, -56), 25.0, 8.0, SKIN, 1.02 * direction)
    var thigh_back := _make_limb("ThighBack", Vector2(-9, -35), 31.0, 14.0, PANTS, -0.35)
    var shin_back := _make_limb("ShinBack", Vector2(-19, -13), 29.0, 11.0, PANTS, -0.20)
    var thigh_front := _make_limb("ThighFront", Vector2(9, -35), 31.0, 14.0, PANTS, 0.45)
    var shin_front := _make_limb("ShinFront", Vector2(20, -13), 29.0, 11.0, PANTS, 0.18)
    var board := _make_board()

    _make_joint("Neck", torso, head, Vector2(2, -82), -0.65, 0.65)
    _make_joint("ShoulderBack", torso, upper_back, Vector2(-10, -74), -1.25, 1.25)
    _make_joint("ElbowBack", upper_back, fore_back, Vector2(-26, -59), -1.7, 1.7)
    _make_joint("ShoulderFront", torso, upper_front, Vector2(10, -74), -1.25, 1.25)
    _make_joint("ElbowFront", upper_front, fore_front, Vector2(26, -59), -1.7, 1.7)
    _make_joint("HipBack", torso, thigh_back, Vector2(-7, -43), -1.1, 1.1)
    _make_joint("KneeBack", thigh_back, shin_back, Vector2(-15, -25), -1.5, 1.5)
    _make_joint("HipFront", torso, thigh_front, Vector2(7, -43), -1.1, 1.1)
    _make_joint("KneeFront", thigh_front, shin_front, Vector2(15, -25), -1.5, 1.5)
    _make_joint("AnkleBack", shin_back, board, Vector2(-18, 2), -0.8, 0.8)
    _make_joint("AnkleFront", shin_front, board, Vector2(18, 2), -0.8, 0.8)

    for part in body_parts.values():
        var body: RigidBody2D = part
        var kick := Vector2(momentum.x * body.mass * 0.17, momentum.y * body.mass * 0.13)
        kick += Vector2(randf_range(-70.0, 70.0), randf_range(-90.0, 25.0))
        body.apply_central_impulse(kick)
        body.apply_torque_impulse(randf_range(-24.0, 24.0))
    board.apply_central_impulse(Vector2(momentum.x * 0.18, -120.0))
    board.apply_torque_impulse(randf_range(-12.0, 12.0))

func _ready() -> void:
    set_physics_process(true)

func _physics_process(delta: float) -> void:
    lifetime += delta
    if lifetime > 3.2:
        queue_free()

func _shape_polygon(points: PackedVector2Array, color: Color) -> Polygon2D:
    var polygon := Polygon2D.new()
    polygon.polygon = points
    polygon.color = color
    return polygon

func _make_box(part_name: String, at: Vector2, size: Vector2, color: Color, mass: float) -> RigidBody2D:
    var body := RigidBody2D.new()
    body.name = part_name
    body.position = at
    body.mass = mass
    body.gravity_scale = 1.0
    body.linear_damp = 0.18
    body.angular_damp = 0.45
    body.collision_layer = 2
    body.collision_mask = 1
    body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
    var shape := RectangleShape2D.new()
    shape.size = size
    var collision := CollisionShape2D.new()
    collision.shape = shape
    body.add_child(collision)
    body.add_child(_shape_polygon(PackedVector2Array([
        Vector2(-size.x * 0.5 - 1, -size.y * 0.5 - 1),
        Vector2(size.x * 0.5 + 1, -size.y * 0.5 - 1),
        Vector2(size.x * 0.5 + 1, size.y * 0.5 + 1),
        Vector2(-size.x * 0.5 - 1, size.y * 0.5 + 1)
    ]), OUTLINE))
    body.add_child(_shape_polygon(PackedVector2Array([
        Vector2(-size.x * 0.5, -size.y * 0.5),
        Vector2(size.x * 0.5, -size.y * 0.5),
        Vector2(size.x * 0.5, size.y * 0.5),
        Vector2(-size.x * 0.5, size.y * 0.5)
    ]), color))
    add_child(body)
    body_parts[part_name] = body
    return body

func _make_circle(part_name: String, at: Vector2, radius: float, color: Color, mass: float) -> RigidBody2D:
    var body := RigidBody2D.new()
    body.name = part_name
    body.position = at
    body.mass = mass
    body.linear_damp = 0.18
    body.angular_damp = 0.4
    body.collision_layer = 2
    body.collision_mask = 1
    body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
    var shape := CircleShape2D.new()
    shape.radius = radius
    var collision := CollisionShape2D.new()
    collision.shape = shape
    body.add_child(collision)
    var outline_points := PackedVector2Array()
    var fill_points := PackedVector2Array()
    for i in range(20):
        var angle := TAU * float(i) / 20.0
        outline_points.append(Vector2(cos(angle), sin(angle)) * (radius + 1.5))
        fill_points.append(Vector2(cos(angle), sin(angle)) * radius)
    body.add_child(_shape_polygon(outline_points, OUTLINE))
    body.add_child(_shape_polygon(fill_points, color))
    body.add_child(_shape_polygon(PackedVector2Array([Vector2(2,-4),Vector2(9,-5),Vector2(11,0),Vector2(3,1)]), Color("#342d2a")))
    add_child(body)
    body_parts[part_name] = body
    return body

func _make_limb(part_name: String, at: Vector2, length: float, width: float, color: Color, angle: float) -> RigidBody2D:
    var body := RigidBody2D.new()
    body.name = part_name
    body.position = at
    body.rotation = angle
    body.mass = 0.7
    body.linear_damp = 0.14
    body.angular_damp = 0.35
    body.collision_layer = 2
    body.collision_mask = 1
    body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
    var shape := CapsuleShape2D.new()
    shape.radius = width * 0.5
    shape.height = length + width
    var collision := CollisionShape2D.new()
    collision.shape = shape
    body.add_child(collision)
    var points := PackedVector2Array()
    var radius := width * 0.5
    for i in range(7):
        var angle_top := PI + PI * float(i) / 6.0
        points.append(Vector2(cos(angle_top) * radius, -length * 0.5 + sin(angle_top) * radius))
    for i in range(7):
        var angle_bottom := PI * float(i) / 6.0
        points.append(Vector2(cos(angle_bottom) * radius, length * 0.5 + sin(angle_bottom) * radius))
    var fill := _shape_polygon(points, color)
    body.add_child(_shape_polygon(points, OUTLINE))
    body.add_child(fill)
    add_child(body)
    body_parts[part_name] = body
    return body

func _make_board() -> RigidBody2D:
    var body := RigidBody2D.new()
    body.name = "Skateboard"
    body.position = Vector2(0, 7)
    body.mass = 0.9
    body.linear_damp = 0.08
    body.angular_damp = 0.35
    body.collision_layer = 2
    body.collision_mask = 1
    body.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
    var shape := RectangleShape2D.new()
    shape.size = Vector2(92, 7)
    var collision := CollisionShape2D.new()
    collision.shape = shape
    body.add_child(collision)
    body.add_child(_shape_polygon(PackedVector2Array([
        Vector2(-48,-5),Vector2(48,-5),Vector2(55,0),Vector2(48,5),Vector2(-48,5),Vector2(-55,0)
    ]), OUTLINE))
    body.add_child(_shape_polygon(PackedVector2Array([
        Vector2(-46,-3),Vector2(46,-3),Vector2(51,0),Vector2(46,3),Vector2(-46,3),Vector2(-51,0)
    ]), BOARD))
    for wheel_x in [-34.0, 34.0]:
        var wheel := _shape_polygon(PackedVector2Array([
            Vector2(wheel_x-4,-10),Vector2(wheel_x+4,-10),
            Vector2(wheel_x+4,-2),Vector2(wheel_x-4,-2)
        ]), Color("#d7dedc"))
        body.add_child(wheel)
    add_child(body)
    body_parts["Skateboard"] = body
    return body

func _make_joint(joint_name: String, a: RigidBody2D, b: RigidBody2D, anchor: Vector2, lower: float, upper: float) -> void:
    var joint := PinJoint2D.new()
    joint.name = joint_name
    joint.node_a = NodePath("../" + a.name)
    joint.node_b = NodePath("../" + b.name)
    joint.position = anchor
    joint.angular_limit_enabled = true
    joint.angular_limit_lower = lower
    joint.angular_limit_upper = upper
    joint.softness = 0.10
    add_child(joint)
