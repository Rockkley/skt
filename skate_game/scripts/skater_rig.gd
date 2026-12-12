extends Node2D

const SKATER_ATLAS: Texture2D = preload("res://assets/skater_atlas.webp")

var sprite: Sprite2D
var shadow_scale := Vector2(1.0,1.0)
var pose := "ride"
var trick := ""
var progress := 0.0
var facing_left := false
var speed := 0.0
var elapsed := 0.0
var animation_frame := 0
var sprite_rotation := 0.0
var animation_clock := 0.0

func _ready() -> void:
    sprite = Sprite2D.new()
    sprite.texture = SKATER_ATLAS
    sprite.hframes = 4
    sprite.vframes = 2
    sprite.frame = 0
    sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    sprite.scale = Vector2(2.25,2.25)
    sprite.position = Vector2(0.0,-95.0)
    sprite.centered = true
    add_child(sprite)

func set_state(next_pose: String,next_trick: String,next_progress: float,next_facing_left: bool,next_speed: float) -> void:
    pose = next_pose
    trick = next_trick
    progress = clampf(next_progress,0.0,1.0)
    facing_left = next_facing_left
    speed = next_speed
    _update_animation()
    queue_redraw()

func _process(delta: float) -> void:
    elapsed += delta
    animation_clock += delta
    _update_animation()
    var bob := 0.0
    if pose == "ride":
        bob = sin(elapsed*8.0)*minf(absf(speed)/900.0,1.0)*1.8
    elif pose == "push":
        bob = absf(sin(elapsed*12.0))*2.0
    elif pose == "air":
        bob = sin(progress*PI)*-3.0
    sprite.position.y = -95.0 + bob
    sprite.rotation = sprite_rotation
    sprite.flip_h = facing_left
    var squash := 1.0
    if pose == "land":
        squash = 1.0 + sin((1.0-progress)*PI)*0.055
    sprite.scale = Vector2(2.25/squash,2.25*squash)
    shadow_scale = Vector2(1.0,0.15)
    if pose == "air":
        shadow_scale = Vector2(0.68,0.12)
    queue_redraw()

func _update_animation() -> void:
    var frame := 0
    sprite_rotation = 0.0
    match pose:
        "push":
            frame = 1 if int(elapsed*9.0)%2 == 0 else 0
        "manual":
            frame = 6
            sprite_rotation = -0.055
        "nose_manual":
            frame = 6
            sprite_rotation = 0.075
        "grind":
            frame = 5
            sprite_rotation = -0.025
        "land":
            frame = 2
        "air":
            frame = 3
            if trick != "":
                var phase := int(progress*4.0)
                match trick:
                    "KICKFLIP":
                        frame = 4 if phase % 2 == 0 else 3
                        sprite_rotation = sin(progress*TAU)*0.035
                    "HEELFLIP":
                        frame = 4 if phase % 2 == 1 else 3
                        sprite_rotation = -sin(progress*TAU)*0.035
                    "POP SHOVE-IT":
                        frame = 5 if phase % 2 == 0 else 3
                        sprite_rotation = sin(progress*TAU)*0.11
                    "VARIAL FLIP","HARDFLIP","360 FLIP":
                        frame = 4 if phase in [0,2] else 5
                        sprite_rotation = sin(progress*TAU)*0.08
                    "BACKSIDE 180":
                        frame = 5 if progress > 0.35 else 3
                        sprite_rotation = progress*PI
                    "FRONTSIDE 180":
                        frame = 5 if progress > 0.35 else 3
                        sprite_rotation = -progress*PI
                    _:
                        frame = 3
        _:
            frame = 0
    animation_frame = frame
    if is_instance_valid(sprite):
        sprite.frame = animation_frame

func _draw() -> void:
    draw_set_transform(Vector2(0.0,17.0),0.0,shadow_scale)
    draw_circle(Vector2.ZERO,44.0,Color(0.015,0.022,0.03,0.19))
    draw_set_transform(Vector2.ZERO,0.0,Vector2.ONE)
