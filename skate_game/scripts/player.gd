extends CharacterBody2D

signal score_changed(total: int, trick_name: String, points: int)
signal message_changed(text: String)
signal level_lap_completed(total_score: int, lap_number: int)

const GRAVITY := 1780.0
const MAX_SPEED := 930.0
const JUMP_SPEED := -790.0
const SkaterRigScript = preload("res://scripts/skater_rig.gd")
const RagdollScript = preload("res://scripts/ragdoll.gd")

var level: Node
var art: Node2D
var camera: Camera2D
var player_collision: CollisionShape2D
var active_ragdoll: Node2D

var score := 0
var combo_points := 0
var combo_tricks: Array[String] = []
var current_trick := ""
var trick_active := false
var trick_time := 0.0
var trick_duration := 0.62
var trick_spin := 1.0
var trick_flip := 1.0
var air_time := 0.0
var land_timer := 0.0
var manual_clock := 0.0
var grind_clock := 0.0
var grinding := false
var boardsliding := false
var current_rail: Dictionary = {}
var grind_direction := 1.0
var bail_timer := 0.0
var camera_shake := 0.0
var camera_shake_time := 0.0
var smoothed_camera_offset := Vector2.ZERO
var facing_left := false
var checkpoint_x := 240.0
var lap_number := 1
var finish_latched := false

const TRICKS := {
    "kickflip": {"name":"KICKFLIP", "points":360, "flip":1.0, "spin":0.0, "duration":0.62},
    "heelflip": {"name":"HEELFLIP", "points":380, "flip":-1.0, "spin":0.0, "duration":0.62},
    "shove_it": {"name":"POP SHOVE-IT", "points":320, "flip":0.0, "spin":1.0, "duration":0.52},
    "varial_flip": {"name":"VARIAL FLIP", "points":520, "flip":1.0, "spin":1.0, "duration":0.72},
    "hardflip": {"name":"HARDFLIP", "points":620, "flip":1.0, "spin":-1.0, "duration":0.72},
    "tre_flip": {"name":"360 FLIP", "points":780, "flip":1.0, "spin":3.0, "duration":0.84},
    "bs_180": {"name":"BACKSIDE 180", "points":460, "flip":0.0, "spin":0.5, "duration":0.68},
    "fs_180": {"name":"FRONTSIDE 180", "points":460, "flip":0.0, "spin":-0.5, "duration":0.68}
}

func _ready() -> void:
    _setup_controls()
    collision_layer = 1
    collision_mask = 1
    floor_snap_length = 20.0
    floor_max_angle = deg_to_rad(54.0)
    motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED

    var capsule := CapsuleShape2D.new()
    capsule.radius = 17.0
    capsule.height = 82.0
    player_collision = CollisionShape2D.new()
    player_collision.shape = capsule
    player_collision.position = Vector2(0.0, -41.0)
    add_child(player_collision)

    art = SkaterRigScript.new()
    art.position = Vector2(0.0, -5.0)
    add_child(art)

    camera = Camera2D.new()
    camera.position = Vector2(0.0, -110.0)
    camera.zoom = Vector2(1.0, 1.0)
    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = 5.2
    camera.limit_left = 0
    camera.limit_right = 12800
    camera.limit_top = 0
    camera.limit_bottom = 1100
    camera.drag_horizontal_enabled = false
    camera.drag_vertical_enabled = false
    add_child(camera)
    camera.make_current()

func _setup_controls() -> void:
    _bind_action("push", [KEY_D, KEY_RIGHT])
    _bind_action("brake", [KEY_A, KEY_LEFT])
    _bind_action("ollie", [KEY_SPACE, KEY_W, KEY_UP])
    _bind_action("kickflip", [KEY_J])
    _bind_action("heelflip", [KEY_K])
    _bind_action("shove_it", [KEY_I])
    _bind_action("varial_flip", [KEY_O])
    _bind_action("hardflip", [KEY_U])
    _bind_action("tre_flip", [KEY_P])
    _bind_action("bs_180", [KEY_Q])
    _bind_action("fs_180", [KEY_E])
    _bind_action("grind", [KEY_L, KEY_C])
    _bind_action("boardslide", [KEY_G])
    _bind_action("manual", [KEY_S, KEY_DOWN])
    _bind_action("nose_manual", [KEY_H])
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
    if level != null and level.has_method("get_level_end"):
        camera.limit_right = int(level.call("get_level_end")) + 300

func _physics_process(delta: float) -> void:
    if Input.is_action_just_pressed("restart"):
        _reset_run()
    if bail_timer > 0.0:
        bail_timer -= delta
        if bail_timer <= 0.0:
            _respawn()
        _update_camera(delta)
        return

    if grinding:
        _process_grind(delta)
        _update_art()
        _update_camera(delta)
        _emit_score()
        return

    var was_grounded := is_on_floor()
    if was_grounded:
        if Input.is_action_just_pressed("ollie"):
            _ollie()
        if Input.is_action_pressed("push"):
            velocity.x = move_toward(velocity.x, MAX_SPEED, 610.0 * delta)
        elif Input.is_action_pressed("brake"):
            velocity.x = move_toward(velocity.x, 0.0, 1120.0 * delta)
        else:
            velocity.x = move_toward(velocity.x, 0.0, 64.0 * delta)

        var manual_pressed := Input.is_action_pressed("manual") or Input.is_action_pressed("nose_manual")
        if manual_pressed and absf(velocity.x) > 205.0:
            manual_clock += delta
            if manual_clock >= 0.55:
                manual_clock = 0.0
                var nose := Input.is_action_pressed("nose_manual")
                _add_score(125, "NOSE MANUAL" if nose else "MANUAL")
        else:
            manual_clock = 0.0
    else:
        air_time += delta
        if Input.is_action_pressed("push"):
            velocity.x = move_toward(velocity.x, MAX_SPEED, 240.0 * delta)
        if Input.is_action_pressed("brake"):
            velocity.x = move_toward(velocity.x, 0.0, 300.0 * delta)
        _check_trick_inputs()

    if trick_active:
        trick_time += delta
        if trick_time >= trick_duration:
            trick_time = trick_duration
            trick_active = false

    var impact_speed := velocity.y
    if not was_grounded:
        velocity.y += GRAVITY * delta
    move_and_slide()

    if not was_grounded and is_on_floor():
        _land(impact_speed)
    elif not is_on_floor() and global_position.y > 1160.0:
        _bail("MISSED THE LANDING")

    _check_finish()
    if land_timer > 0.0:
        land_timer = maxf(0.0, land_timer - delta)
    _update_art()
    _update_camera(delta)
    _emit_score()

func _check_trick_inputs() -> void:
    for action_name in TRICKS.keys():
        if Input.is_action_just_pressed(action_name):
            _register_trick(action_name)
            return
    if Input.is_action_just_pressed("grind"):
        _try_grind(false)
    elif Input.is_action_just_pressed("boardslide"):
        _try_grind(true)

func _ollie() -> void:
    velocity.y = JUMP_SPEED - minf(absf(velocity.x) * 0.038, 75.0)
    air_time = 0.0
    combo_points = 0
    combo_tricks.clear()
    current_trick = "OLLIE"
    trick_active = false
    trick_time = 0.0
    manual_clock = 0.0
    message_changed.emit("OLLIE  •  CHOOSE YOUR TRICK IN THE AIR")

func _register_trick(action_name: String) -> void:
    if combo_tricks.size() >= 6 or trick_active:
        return
    if not TRICKS.has(action_name):
        return
    var data: Dictionary = TRICKS[action_name]
    current_trick = str(data["name"])
    combo_tricks.append(current_trick)
    combo_points += int(data["points"])
    trick_flip = float(data["flip"])
    trick_spin = float(data["spin"])
    trick_duration = float(data["duration"])
    trick_time = 0.0
    trick_active = true
    message_changed.emit(current_trick + "  •  LAND CLEAN TO BANK THE COMBO")

func _try_grind(board_slide: bool) -> void:
    if level == null or not level.has_method("get_rail_near"):
        return
    var rail: Dictionary = level.call("get_rail_near", global_position + Vector2(0.0, -18.0), 92.0)
    if rail.is_empty():
        message_changed.emit("NO RAIL IN RANGE")
        return
    current_rail = rail
    grinding = true
    boardsliding = board_slide
    grind_direction = 1.0 if velocity.x >= 0.0 else -1.0
    grind_clock = 0.0
    velocity.y = 0.0
    velocity.x = maxf(absf(velocity.x), 330.0) * grind_direction
    _place_on_rail()
    current_trick = "BOARDSLIDE" if board_slide else "50-50 GRIND"
    message_changed.emit(current_trick + "  •  OLLIE TO POP OUT")

func _process_grind(delta: float) -> void:
    if Input.is_action_just_pressed("ollie") or Input.is_action_just_pressed("brake"):
        _leave_grind(true)
        return
    if Input.is_action_pressed("push"):
        velocity.x = move_toward(velocity.x, MAX_SPEED, 260.0 * delta)
    else:
        velocity.x = move_toward(velocity.x, 390.0 * grind_direction, 110.0 * delta)
    global_position.x += velocity.x * delta
    _place_on_rail()
    grind_clock += delta
    if grind_clock >= 0.42:
        grind_clock = 0.0
        _add_score(110 if boardsliding else 95, "BOARDSLIDE" if boardsliding else "50-50 GRIND")
    var a: Vector2 = current_rail["a"]
    var b: Vector2 = current_rail["b"]
    if grind_direction > 0.0 and global_position.x >= maxf(a.x, b.x) - 6.0:
        _leave_grind(false)
    elif grind_direction < 0.0 and global_position.x <= minf(a.x, b.x) + 6.0:
        _leave_grind(false)

func _place_on_rail() -> void:
    var a: Vector2 = current_rail["a"]
    var b: Vector2 = current_rail["b"]
    var t := clampf((global_position.x - a.x) / maxf(1.0, b.x - a.x), 0.0, 1.0)
    global_position.y = lerpf(a.y, b.y, t) + 1.0

func _leave_grind(pop: bool) -> void:
    grinding = false
    boardsliding = false
    if pop:
        velocity.y = JUMP_SPEED * 0.72
        air_time = 0.0
        current_trick = "GRIND POP"
    else:
        velocity.y = -120.0
    current_rail.clear()
    land_timer = 0.12

func _land(impact_speed: float) -> void:
    trick_active = false
    trick_time = 0.0
    land_timer = 0.26
    camera_shake = clampf(impact_speed / 2200.0, 0.0, 1.0) * 8.0
    camera_shake_time = 0.18
    if impact_speed > 1660.0:
        _bail("HEAVY LANDING")
        return
    if air_time > 0.16:
        var points := int(100.0 + air_time * 165.0 + absf(velocity.x) * 0.22 + combo_points)
        if combo_tricks.size() > 1:
            points = int(float(points) * (1.0 + 0.18 * float(combo_tricks.size() - 1)))
        var description := "CLEAN LANDING"
        if not combo_tricks.is_empty():
            description = " + ".join(combo_tricks) + "  •  CLEAN"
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
    message_changed.emit(reason + "  •  WIPEOUT")

func _respawn() -> void:
    if active_ragdoll != null and is_instance_valid(active_ragdoll):
        active_ragdoll.queue_free()
    active_ragdoll = null
    global_position = Vector2(checkpoint_x, 600.0)
    velocity = Vector2.ZERO
    player_collision.set_deferred("disabled", false)
    art.visible = true
    air_time = 0.0
    grinding = false
    boardsliding = false
    current_rail.clear()
    trick_active = false
    trick_time = 0.0
    current_trick = ""
    message_changed.emit("CHECKPOINT  •  PUSH BACK IN")

func _check_finish() -> void:
    if finish_latched or level == null:
        return
    var end_x := 12800.0
    if level.has_method("get_level_end"):
        end_x = float(level.call("get_level_end"))
    if global_position.x >= end_x - 70.0 and is_on_floor():
        finish_latched = true
        level_lap_completed.emit(score, lap_number)
        lap_number += 1
        reset_for_next_lap()

func reset_for_next_lap() -> void:
    global_position = Vector2(240.0, 600.0)
    velocity = Vector2.ZERO
    player_collision.set_deferred("disabled", false)
    art.visible = true
    air_time = 0.0
    grinding = false
    boardsliding = false
    current_rail.clear()
    combo_tricks.clear()
    combo_points = 0
    trick_active = false
    trick_time = 0.0
    finish_latched = false
    checkpoint_x = 240.0
    camera.offset = Vector2.ZERO
    camera.zoom = Vector2.ONE
    camera.reset_smoothing()
    message_changed.emit("LAP COMPLETE  •  SAME LEVEL, NEW RUN")

func _reset_run() -> void:
    score = 0
    lap_number = 1
    reset_for_next_lap()
    score_changed.emit(score, "SESSION RESET", 0)

func _update_art() -> void:
    facing_left = velocity.x < -20.0
    var pose := "ride"
    if grinding:
        pose = "grind"
    elif not is_on_floor():
        pose = "air"
    elif land_timer > 0.0:
        pose = "land"
    elif Input.is_action_pressed("nose_manual"):
        pose = "nose_manual"
    elif Input.is_action_pressed("manual"):
        pose = "manual"
    elif Input.is_action_pressed("push") and absf(velocity.x) > 80.0:
        pose = "push"
    var progress := trick_time / maxf(0.01, trick_duration)
    if current_trick == "OLLIE" and not is_on_floor():
        progress = clampf(air_time / 0.55, 0.0, 1.0)
    art.call("set_state", pose, current_trick if trick_active or pose == "air" else "", progress, facing_left, velocity.x)

func _update_camera(delta: float) -> void:
    if not is_instance_valid(camera):
        return
    var speed_ratio := clampf(absf(velocity.x) / MAX_SPEED, 0.0, 1.0)
    var lookahead := clampf(velocity.x * 0.19, -72.0, 178.0)
    var vertical := -12.0
    if not is_on_floor():
        vertical = clampf(velocity.y * 0.065, -98.0, 48.0)
    if land_timer > 0.0:
        vertical += 8.0
    var target := Vector2(lookahead, vertical)
    smoothed_camera_offset = smoothed_camera_offset.lerp(target, 1.0 - exp(-5.0 * delta))
    if camera_shake_time > 0.0:
        camera_shake_time = maxf(0.0, camera_shake_time - delta)
        var fade := camera_shake_time / 0.18
        smoothed_camera_offset.y += sin(Time.get_ticks_msec() * 0.045) * camera_shake * fade
    camera.offset = smoothed_camera_offset
    var zoom_value := lerpf(1.02, 0.91, speed_ratio)
    if not is_on_floor():
        zoom_value -= 0.025
    camera.zoom = camera.zoom.lerp(Vector2(zoom_value, zoom_value), 1.0 - exp(-2.8 * delta))

func _emit_score() -> void:
    score_changed.emit(score, current_trick, combo_points)
