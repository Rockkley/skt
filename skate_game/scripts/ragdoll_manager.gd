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

static func canonical_bone_name(raw_name: String) -> String:
	var result := raw_name.to_lower()
	for separator in [":", "|", "/", ".", " "]:
		if separator in result:
			result = result.get_slice(separator, result.get_slice_count(separator) - 1)
	result = result.replace("mixamorig", "")
	result = result.replace("armature", "")
	result = result.replace("_", "").replace("-", "")
	return result

static func required_bones() -> Array[String]:
	return [
		"hips", "spine", "spine1", "spine2", "head",
		"leftupleg", "rightupleg", "leftleg", "rightleg", "leftfoot", "rightfoot",
		"leftarm", "rightarm", "leftforearm", "rightforearm"
	]

static func is_ragdoll_bone(bone_name: String) -> bool:
	return bone_name in required_bones()

static func configure_joint(physical: PhysicalBone3D, bone_name: String) -> void:
	var swing_span := 42.0
	var twist_span := 24.0
	if bone_name in ["spine", "spine1", "spine2"]:
		swing_span = 19.0 if bone_name == "spine" else 24.0
		twist_span = 14.0 if bone_name == "spine" else 18.0
	elif bone_name == "head":
		swing_span = 27.0
		twist_span = 20.0
	elif "upleg" in bone_name:
		swing_span = 58.0
		twist_span = 28.0
	elif bone_name in ["leftleg", "rightleg"]:
		swing_span = 36.0
		twist_span = 16.0
	elif "arm" in bone_name and bone_name not in ["leftforearm", "rightforearm"]:
		swing_span = 68.0
		twist_span = 34.0
	elif "forearm" in bone_name:
		swing_span = 48.0
		twist_span = 20.0
	elif "foot" in bone_name:
		swing_span = 32.0
		twist_span = 16.0
	physical.set("joint_constraints/swing_span", swing_span)
	physical.set("joint_constraints/twist_span", twist_span)
	physical.set("joint_constraints/bias", 0.32)
	physical.set("joint_constraints/softness", 0.72)
	physical.set("joint_constraints/relaxation", 1.0)

static func bone_mass(bone_name: String) -> float:
	if bone_name == "hips":
		return 4.6
	if bone_name == "spine":
		return 1.55
	if bone_name == "spine1":
		return 1.45
	if bone_name == "spine2":
		return 1.35
	if bone_name == "head":
		return 1.10
	if "upleg" in bone_name:
		return 1.85
	if bone_name in ["leftleg", "rightleg"]:
		return 1.15
	if "forearm" in bone_name:
		return 0.62
	if "arm" in bone_name:
		return 0.92
	if "foot" in bone_name:
		return 0.38
	return 0.40

static func add_physical_bone_shape(physical: PhysicalBone3D, skeleton: Skeleton3D, bone_index: int, normalized_name: String) -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = "Ragdoll collider"
	if normalized_name == "hips":
		var pelvis := BoxShape3D.new()
		pelvis.size = Vector3(0.30, 0.18, 0.22)
		shape_node.shape = pelvis
		shape_node.position = Vector3(0.0, 0.015, 0.0)
	elif normalized_name == "head":
		var head_shape := SphereShape3D.new()
		head_shape.radius = 0.135
		shape_node.shape = head_shape
	else:
		var bone_pose := skeleton.get_bone_global_pose(bone_index)
		var segment_local := Vector3.ZERO
		var segment_length := 0.0
		for child_index in skeleton.get_bone_children(bone_index):
			var child_pose := skeleton.get_bone_global_pose(child_index)
			var candidate := bone_pose.basis.inverse() * (child_pose.origin - bone_pose.origin)
			if candidate.length() > segment_length:
				segment_local = candidate
				segment_length = candidate.length()
		var radius := 0.052
		if normalized_name in ["spine", "spine1", "spine2"]:
			radius = 0.105
		elif "upleg" in normalized_name:
			radius = 0.073
		elif normalized_name in ["leftleg", "rightleg"]:
			radius = 0.058
		elif "arm" in normalized_name:
			radius = 0.050
		elif "forearm" in normalized_name:
			radius = 0.043
		elif "foot" in normalized_name or "hand" in normalized_name:
			radius = 0.047
		if segment_length > 0.055:
			var capsule := CapsuleShape3D.new()
			capsule.radius = radius
			capsule.height = maxf(segment_length + radius * 1.7, radius * 2.2)
			shape_node.shape = capsule
			shape_node.position = segment_local * 0.5
			shape_node.rotation = Quaternion(Vector3.UP, segment_local.normalized()).get_euler()
		else:
			var sphere := SphereShape3D.new()
			sphere.radius = radius
			shape_node.shape = sphere
			shape_node.position = segment_local
	physical.add_child(shape_node)
