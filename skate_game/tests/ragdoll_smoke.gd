extends SceneTree

const RagdollScript = preload("res://scripts/ragdoll.gd")

func _initialize() -> void:
    call_deferred("_run_ragdoll_test")

func _run_ragdoll_test() -> void:
    var ragdoll: Node2D = RagdollScript.new()
    root.add_child(ragdoll)
    ragdoll.global_position = Vector2(320.0, 420.0)
    ragdoll.call("start_crash", Vector2(520.0, -260.0), false)

    var torso := ragdoll.get_node("Torso") as RigidBody2D
    var neck := ragdoll.get_node("Neck") as PinJoint2D
    var board := ragdoll.get_node("Skateboard") as RigidBody2D
    if torso == null or neck == null or board == null:
        push_error("Ragdoll smoke test: required rigid bodies or joints are missing.")
        quit(1)
        return
    if neck.get_node_or_null(neck.node_a) == null or neck.get_node_or_null(neck.node_b) == null:
        push_error("Ragdoll smoke test: PinJoint2D body paths do not resolve.")
        quit(1)
        return
    if torso.freeze or torso.mass <= 0.0 or torso.collision_layer != 2:
        push_error("Ragdoll smoke test: torso is not configured as a dynamic physics body.")
        quit(1)
        return
    if torso.continuous_cd != RigidBody2D.CCD_MODE_CAST_SHAPE:
        push_error("Ragdoll smoke test: torso continuous collision detection is not enabled.")
        quit(1)
        return
    var body_count := 0
    var joint_count := 0
    for child in ragdoll.get_children():
        if child is RigidBody2D:
            body_count += 1
        elif child is PinJoint2D:
            joint_count += 1
    if body_count != 11 or joint_count != 11:
        push_error("Ragdoll smoke test: expected 11 rigid bodies and 11 pin joints; got %d bodies and %d joints." % [body_count, joint_count])
        quit(1)
        return

    print("RAGDOLL_SMOKE_OK: %d dynamic bodies and %d PinJoint2D joints; body references and CCD verified." % [body_count, joint_count])
    ragdoll.queue_free()
    quit(0)
