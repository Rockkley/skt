extends SceneTree

const MIN_BONES := 20

func _initialize() -> void:
	call_deferred("_run_contract")

func _run_contract() -> void:
	var packed := load("res://assets/skateboarder.glb") as PackedScene
	if packed == null:
		_fail("Production skater GLB did not import as PackedScene")
		return

	var instance := packed.instantiate() as Node3D
	if instance == null:
		_fail("Production skater GLB did not instantiate as Node3D")
		return
	root.add_child(instance)
	await process_frame

	var skeleton := _find_skeleton(instance)
	if skeleton == null:
		_fail("Production skater has no Skeleton3D; procedural fallback is not an acceptable release asset")
		return
	if skeleton.get_bone_count() < MIN_BONES:
		_fail("Production skater rig has only %d bones; expected at least %d" % [skeleton.get_bone_count(), MIN_BONES])
		return

	var visible_meshes := 0
	var total_surfaces := 0
	var valid_material_surfaces := 0
	for node in instance.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := node as MeshInstance3D
		if not mesh_instance.visible or mesh_instance.mesh == null:
			continue
		visible_meshes += 1
		total_surfaces += mesh_instance.mesh.get_surface_count()
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var material := mesh_instance.get_active_material(surface_index)
			if material != null:
				valid_material_surfaces += 1

	if visible_meshes == 0:
		_fail("Production skater contains no visible mesh instances")
		return
	if total_surfaces == 0:
		_fail("Production skater meshes contain no renderable surfaces")
		return
	if valid_material_surfaces == 0:
		_fail("Production skater has no assigned surface materials")
		return

	print("ART_CONTRACT_OK bones=", skeleton.get_bone_count(),
		" visible_meshes=", visible_meshes,
		" surfaces=", total_surfaces,
		" material_surfaces=", valid_material_surfaces)
	instance.queue_free()
	quit(0)

func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _fail(message: String) -> void:
	push_error("ART_CONTRACT_FAILED: " + message)
	quit(1)
