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

    var start_position := torso.global_position
    for frame in range(30):
        await physics_frame
    var travelled := torso.global_position.distance_to(start_position)
    if travelled < 2.0:
        push_error("Ragdoll smoke test: torso did not move under physics. Distance: " + str(travelled))
        quit(1)
        return

    print("RAGDOLL_SMOKE_OK: torso moved ", travelled, " px; PinJoint2D paths resolved.")
    ragdoll.queue_free()
    quit(0)
