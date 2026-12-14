extends "res://scripts/skater_3d.gd"
class_name PlayerController3D

@export var board_trail_enabled: bool = true

func _ready() -> void:
	super._ready()
	var board_trail := get_node_or_null("BoardTrail3D") as GPUParticles3D
	if is_instance_valid(board_trail):
		board_trail.emitting = board_trail_enabled
