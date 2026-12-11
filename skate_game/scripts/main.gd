extends Node2D

const BackgroundScript = preload("res://scripts/background.gd")
const LevelScript = preload("res://scripts/level.gd")
const PlayerScript = preload("res://scripts/player.gd")
const HudScript = preload("res://scripts/hud.gd")

var background: Node2D
var level: Node2D
var player: CharacterBody2D
var hud: CanvasLayer

func _ready() -> void:
    var night_tint := CanvasModulate.new()
    night_tint.color = Color(0.78, 0.82, 0.96, 1.0)
    add_child(night_tint)

    background = BackgroundScript.new()
    background.z_index = -30
    add_child(background)

    level = LevelScript.new()
    level.z_index = -10
    add_child(level)

    player = PlayerScript.new()
    player.position = Vector2(240.0, 600.0)
    add_child(player)
    player.call("set_level", level)

    hud = HudScript.new()
    add_child(hud)

    player.connect("score_changed", Callable(hud, "set_score"))
    player.connect("message_changed", Callable(hud, "show_message"))
    hud.call("show_message", "PUSH TO BUILD SPEED  •  OLLIE  •  FLIP  •  LAND CLEAN")

func _process(_delta: float) -> void:
    if is_instance_valid(background) and is_instance_valid(player):
        background.call("set_camera_x", player.global_position.x)
    if is_instance_valid(hud) and is_instance_valid(player):
        hud.call("set_speed", player.velocity.x)
