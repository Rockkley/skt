extends GPUParticles3D
class_name SkateTrail3D

func _ready() -> void:
	# The old ribbon obscured the board and added visual noise at speed.
	# Keep this scene node for compatibility, but never emit trailing particles.
	emitting = false
	visible = false
	set_process(false)
	set_physics_process(false)
