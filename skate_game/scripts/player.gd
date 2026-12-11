extends CharacterBody2D

signal score_changed(total: int, trick_name: String, combo_points: int)
signal message_changed(text: String)

const GRAVITY: float = 1800.0
const MAX_SPEED: float = 850.0
const JUMP_SPEED: float = -760.0
const SkaterRigScript = preload("res://scripts/skater_rig.gd")
const RagdollScript = preload("res://scripts/ragdoll.gd")

var level: Node
var art: Node2D
var camera: Camera2D
var player_collision: CollisionShape2D
var active_ragdoll: Node2D
var score: int = 0
var combo_points: int = 0
var combo_tricks: Array[String] = []
var air_time: float = 0.0
var trick_time: float = 0.0
var trick_duration: float = 0.55
var trick_active: bool = false
var grinding: bool = false
var current_rail: Dictionary = {}
var grind_direction: float = 1.0
var grind_clock: float = 0.0
var manual_clock: float = 0.0
var bail_timer: float = 0.0
var land_timer: float = 0.0
var checkpoint_x: float = 240.0
var current_trick: String = ""
var facing_left: bool = false

func _ready() -> void:
    _setup_controls()
    collision_layer = 1
    collision_mask = 1
    floor_snap_length = 18.0
    floor_max_angle = deg_to_rad(52.0)
    motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

    var capsule := CapsuleShape2D.new()
    capsule.radius = 17.0
    capsule.height = 78.0
    player_collision = CollisionShape2D.new()
    player_collision.shape = capsule
    player_collision.position = Vector2(0.0, -39.0)
    add_child(player_collision)

    art = SkaterRigScript.new()
    art.position = Vector2(0.0, -22.0)
    add_child(art)

    camera = Camera2D.new()
    camera.position = Vector2(0.0, -112.0)
    camera.zoom = Vector2(1.0, 1.0)
    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = 6.0
    camera.limit_left = 0
    camera.limit_right = 12800
    camera.limit_top = 0
    camera.limit_bottom = 1100
    add_child(camera)
    camera.make_current()

func _setup_controls() -> void:
    _bind_action("push", [KEY_D, KEY_RIGHT])
    _bind_action("brake", [KEY_A, KEY_LEFT])
    _bind_action("ollie", [KEY_SPACE, KEY_W, KEY_UP])
    _bind_action("kickflip", [KEY_J, KEY_Z])
    _bind_action("shove_it", [KEY_K, KEY_X])
    _bind_action("grind", [KEY_L, KEY_C])
    _bind_action("manual", [KEY_S, KEY_DOWN])
    _bind_action("restart", [KEY_R])

func _bind_action(action_name: String, keycodes: Array) -> void:
    if not InputMap.has_action(action_name):
        InputMap.add_action(action_name)
    for keycode in keycodes:
        var event := InputEventKey.new()
        event.physical_keycode = int(keycode)
        if not InputMap.action_has_event(action_name, event):
            InputMap.action_add_event(action_name, event)

func set_level(value: Node) -> void:
    level = value

func _physics_process(delta: float) -> void:
    if Input.is_action_just_pressed("restart"):
        _reset_session()

    if bail_timer > 0.0:
        bail_timer -= delta
        if bail_timer <= 0.0:
            _respawn()
        return

    if grinding:
        _process_grind(delta)
        _update_art()
        _emit_score()
        return

    var was_grounded := is_on_floor()
    if was_grounded:
        if Input.is_action_just_pressed("ollie"):
            _ollie()
        if Input.is_action_pressed("push"):
            velocity.x = move_toward(velocity.x, MAX_SPEED, 560.0 * delta)
        elif Input.is_action_pressed("brake"):
            velocity.x = move_toward(velocity.x, 0.0, 1050.0 * delta)
        else:
            velocity.x = move_toward(velocity.x, 0.0, 72.0 * delta)

        if Input.is_action_pressed("manual") and absf(velocity.x) > 210.0:
            manual_clock += delta
            if manual_clock >= 0.65:
                manual_clock = 0.0
                _add_score(100, "MANUAL")
        else:
            manual_clock = 0.0
    else:
        air_time += delta
        if Input.is_action_pressed("push"):
            velocity.x = move_toward(velocity.x, MAX_SPEED, 210.0 * delta)
        if Input.is_action_pressed("brake"):
            velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)

        if Input.is_action_just_pressed("kickflip"):
            _register_trick("KICKFLIP", 360)
        elif Input.is_action_just_pressed("shove_it"):
            _register_trick("SHOVE-IT", 300)
        if Input.is_action_just_pressed("grind"):
            _try_grind()

    if trick_active:
        trick_time += delta
        if trick_time >= trick_duration:
            trick_active = false
            trick_time = trick_duration

    var impact_speed := velocity.y
    if not was_grounded:
        velocity.y += GRAVITY * delta
    move_and_slide()

    if not was_grounded and is_on_floor():
        _land(impact_speed)
    elif not is_on_floor() and global_position.y > 1120.0:
        _bail("FELL OUT OF THE PARK")

    if land_timer > 0.0:
        land_timer = maxf(0.0, land_timer - delta)
    _update_art()
    _emit_score()

func _ollie() -> void:
    velocity.y = JUMP_SPEED - minf(absf(velocity.x) * 0.035, 65.0)
    air_time = 0.0
    combo_points = 0
    combo_tricks.clear()
    current_trick = "OLLIE"
    trick_active = false
    trick_time = 0.0
    manual_clock = 0.0
    message_changed.emit("OLLIE  /  TAP KICKFLIP OR SHOVE-IT IN THE AIR")

func _register_trick(name: String, points: int) -> void:
    if combo_tricks.size() >= 4 or trick_active:
        return
    combo_tricks.append(name)
    combo_points += points
    current_trick = name
    trick_time = 0.0
    trick_duration = 0.72 if name == "KICKFLIP" else 0.62
    trick_active = true
    message_changed.emit(name + "  /  SPOT THE LANDING")

func _try_grind() -> void:
    if level == null or not level.has_method("get_rail_near"):
        return
    var rail: Dictionary = level.call("get_rail_near", global_position + Vector2(0.0, -22.0), 82.0)
    if rail.is_empty():
        message_changed.emit("NO RAIL IN RANGE")
        return
    current_rail = rail
    grinding = true
    grind_direction = 1.0 if velocity.x >= 0.0 else -1.0
    grind_clock = 0.0
    velocity.y = 0.0
    if absf(velocity.x) < 300.0:
        velocity.x = 340.0 * grind_direction
    _place_on_rail()
    message_changed.emit("50-50 GRIND  /  OLLIE TO POP OUT")

func _process_grind(delta: float) -> void:
    if Input.is_action_just_pressed("ollie") or Input.is_action_just_pressed("brake"):
        _leave_grind(true)
        return
    if Input.is_action_pressed("push"):
        velocity.x = move_toward(velocity.x, MAX_SPEED, 260.0 * delta)
    else:
        velocity.x = move_toward(velocity.x, 360.0 * grind_direction, 140.0 * delta)
    global_position.x += velocity.x * delta
    _place_on_rail()
    grind_clock += delta
    if grind_clock >= 0.48:
        grind_clock = 0.0
        _add_score(90, "50-50 GRIND")
    var a: Vector2 = current_rail["a"]
    var b: Vector2 = current_rail["b"]
    if grind_direction > 0.0 and global_position.x >= maxf(a.x, b.x) - 5.0:
        _leave_grind(false)
    elif grind_direction < 0.0 and global_position.x <= minf(a.x, b.x) + 5.0:
        _leave_grind(false)

func _place_on_rail() -> void:
    var a: Vector2 = current_rail["a"]
    var b: Vector2 = current_rail["b"]
    var t := clampf((global_position.x - a.x) / maxf(1.0, b.x - a.x), 0.0, 1.0)
    global_position.y = lerpf(a.y, b.y, t) + 1.0

func _leave_grind(pop: bool) -> void:
    grinding = false
    if pop:
        velocity.y = JUMP_SPEED * 0.68
        air_time = 0.0
        current_trick = "GRIND POP"
    else:
        velocity.y = -150.0
    current_rail.clear()
    land_timer = 0.12

func _land(impact_speed: float) -> void:
    trick_active = false
    trick_time = 0.0
    land_timer = 0.22
    if impact_speed > 1550.0:
        _bail("BAD LANDING")
        return
    if air_time > 0.18:
        var points := int(120.0 + air_time * 170.0 + absf(velocity.x) * 0.20 + combo_points)
        if combo_tricks.size() > 1:
            points = int(float(points) * (1.0 + 0.2 * float(combo_tricks.size() - 1)))
        var description := "CLEAN LANDING"
        if not combo_tricks.is_empty():
            description = " + ".join(combo_tricks) + "  /  CLEAN"
        _add_score(points, description)
        message_changed.emit(description + "  +" + str(points))
    air_time = 0.0
    combo_points = 0
    combo_tricks.clear()

func _add_score(points: int, label: String) -> void:
    score += points
    current_trick = label
    score_changed.emit(score, current_trick, points)

func _bail(reason: String) -> void:
    if bail_timer > 0.0:
        return
    grinding = false
    current_rail.clear()
    trick_active = false
    var crash_velocity := velocity
    if crash_velocity.length() < 120.0:
        crash_velocity = Vector2(320.0 * (-1.0 if facing_left else 1.0), -170.0)
    if active_ragdoll != null and is_instance_valid(active_ragdoll):
        active_ragdoll.queue_free()
    active_ragdoll = RagdollScript.new()
    get_parent().add_child(active_ragdoll)
    active_ragdoll.global_position = global_position
    active_ragdoll.call("start_crash", crash_velocity, facing_left)
    player_collision.set_deferred("disabled", true)
    art.visible = false
    velocity = Vector2.ZERO
    bail_timer = 1.55
    combo_points = 0
    combo_tricks.clear()
    current_trick = "BAIL"
    message_changed.emit(reason + "  /  WIPEOUT")

func _respawn() -> void:
    if global_position.x >= 10000.0:
        checkpoint_x = 10100.0
    elif global_position.x >= 8300.0:
        checkpoint_x = 8450.0
    elif global_position.x >= 6000.0:
        checkpoint_x = 6200.0
    elif global_position.x >= 3600.0:
        checkpoint_x = 3700.0
    if active_ragdoll != null and is_instance_valid(active_ragdoll):
        active_ragdoll.queue_free()
    active_ragdoll = null
    global_position = Vector2(checkpoint_x, 600.0)
    velocity = Vector2.ZERO
    player_collision.set_deferred("disabled", false)
    art.visible = true
    air_time = 0.0
    grinding = false
    current_rail.clear()
    trick_active = false
    trick_time = 0.0
    current_trick = ""
    message_changed.emit("CHECKPOINT  /  PUSH BACK IN")

func _reset_session() -> void:
    if active_ragdoll != null and is_instance_valid(active_ragdoll):
        active_ragdoll.queue_free()
    active_ragdoll = null
    player_collision.set_deferred("disabled", false)
    art.visible = true
    global_position = Vector2(240.0, 600.0)
    velocity = Vector2.ZERO
    score = 0
    combo_points = 0
    combo_tricks.clear()
    air_time = 0.0
    grinding = false
    current_rail.clear()
    checkpoint_x = 240.0
    bail_timer = 0.0
    trick_active = false
    trick_time = 0.0
    current_trick = ""
    score_changed.emit(score, "SESSION RESET", 0)
    message_changed.emit("SESSION RESET  /  PUSH TO START")

func _update_art() -> void:
    facing_left = velocity.x < -20.0
    var pose := "ride"
    if grinding:
        pose = "grind"
    elif not is_on_floor():
        pose = "air"
    elif land_timer > 0.0:
        pose = "land"
    elif Input.is_action_pressed("manual"):
        pose = "manual"
    elif Input.is_action_pressed("push") and absf(velocity.x) > 80.0:
        pose = "push"
    var visual_trick := current_trick if trick_active else ""
    var visual_progress := trick_time / maxf(0.01, trick_duration)
    if current_trick == "OLLIE" and not is_on_floor():
        visual_trick = "OLLIE"
        visual_progress = clampf(air_time / 0.55, 0.0, 1.0)
    art.call("set_state", pose, visual_trick, visual_progress, facing_left, velocity.x)

func _emit_score() -> void:
    score_changed.emit(score, current_trick, combo_points)
