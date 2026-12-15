extends "res://scripts/skater_3d.gd"
class_name PlayerController3D

@export var board_trail_enabled: bool = false

func _ready() -> void:
	super._ready()
	var board_trail := get_node_or_null("BoardTrail3D") as GPUParticles3D
	if is_instance_valid(board_trail):
		# The legacy neon ribbon is disabled on mobile and remains hidden even
		# when the player controller initializes after the scene node.
		board_trail.emitting = false
		board_trail.visible = false
