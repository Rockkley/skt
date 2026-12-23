extends SceneTree

const RagdollManagerScript = preload("res://scripts/ragdoll_manager.gd")

func _initialize() -> void:
	var required := RagdollManagerScript.required_bones()
	if required.size() != 15:
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: expected 15 required bones.")
		quit(1)
		return
	if RagdollManagerScript.canonical_bone_name("Armature|mixamorig:Left_UpLeg") != "leftupleg":
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: bone-name canonicalization changed.")
		quit(1)
		return
	if not RagdollManagerScript.is_ragdoll_bone("hips") or RagdollManagerScript.is_ragdoll_bone("finger"):
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: anatomical bone filter is incorrect.")
		quit(1)
		return
	if not is_equal_approx(RagdollManagerScript.bone_mass("hips"), 4.6) or not is_equal_approx(RagdollManagerScript.bone_mass("leftforearm"), 0.62):
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: ragdoll mass profile changed.")
		quit(1)
		return

	var physical := PhysicalBone3D.new()
	physical.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
	root.add_child(physical)
	RagdollManagerScript.configure_joint(physical, "spine")
	var configured_swing_span: float = physical.get("joint_constraints/swing_span")
	if not is_equal_approx(configured_swing_span, 19.0):
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: spine joint constraints were not configured.")
		quit(1)
		return

	var skeleton := Skeleton3D.new()
	skeleton.add_bone("hips")
	var pelvis_body := PhysicalBone3D.new()
	RagdollManagerScript.add_physical_bone_shape(pelvis_body, skeleton, 0, "hips")
	var collider := pelvis_body.get_node_or_null("Ragdoll collider") as CollisionShape3D
	if collider == null or not collider.shape is BoxShape3D:
		push_error("RAGDOLL_MANAGER_SMOKE_FAILED: pelvis collider is not a box.")
		quit(1)
		return

	print("RAGDOLL_MANAGER_SMOKE_OK: bone mapping, filters, mass, joints and collider generation verified.")
	quit(0)
