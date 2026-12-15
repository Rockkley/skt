extends GPUParticles3D
class_name SkateTrail3D

@export_range(1.0, 18.0, 0.5) var trigger_speed: float = 7.5
@export_range(4, 48, 1) var trail_particles: int = 18

func _ready() -> void:
	amount = trail_particles
	lifetime = 0.20
	explosiveness = 0.0
	local_coords = false
	emitting = false
	var particle_material := ParticleProcessMaterial.new()
	particle_material.direction = Vector3(0.0, 0.12, 1.0)
	particle_material.spread = 38.0
	particle_material.initial_velocity_min = 0.12
	particle_material.initial_velocity_max = 0.48
	particle_material.gravity = Vector3(0.0, -0.55, 0.0)
	particle_material.scale_min = 0.010
	particle_material.scale_max = 0.022
	particle_material.color = Color(0.72, 0.67, 0.58, 0.38)
	process_material = particle_material
	var particle_mesh := QuadMesh.new()
	particle_mesh.size = Vector2(0.035, 0.035)
	var particle_surface := StandardMaterial3D.new()
	particle_surface.albedo_color = Color(0.73, 0.68, 0.59, 0.34)
	particle_surface.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_surface.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_surface.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	particle_surface.emission_enabled = false
	particle_mesh.material = particle_surface
	draw_pass_1 = particle_mesh

func _process(_delta: float) -> void:
	var rider := get_parent()
	if rider == null or not rider.has_method("is_on_floor"):
		emitting = false
		return
	var speed_value := absf(float(rider.get("longitudinal_speed")))
	emitting = rider.call("is_on_floor") and speed_value >= trigger_speed and not bool(rider.get("grinding"))
