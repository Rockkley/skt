extends RefCounted
class_name RagdollManager

static func start_simulation(simulator: PhysicalBoneSimulator3D) -> bool:
	if not is_instance_valid(simulator):
		return false
	simulator.active = true
	simulator.physical_bones_start_simulation()
	return true

static func stop_simulation(simulator: PhysicalBoneSimulator3D) -> void:
	if not is_instance_valid(simulator):
		return
	simulator.physical_bones_stop_simulation()
	simulator.active = false
