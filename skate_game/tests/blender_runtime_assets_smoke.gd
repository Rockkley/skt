extends SceneTree

const ASSETS := [
	"rail-low.glb", "rail-high.glb", "rail-slope.glb", "rail-curve.glb",
	"steps.glb", "half-pipe.glb", "obstacle-box.glb", "obstacle-end.glb",
	"obstacle-middle.glb", "structure-platform.glb", "structure-wood.glb",
	"bowl-corner-inner.glb", "bowl-corner-outer.glb", "bowl-side.glb",
	"street-bench.glb", "grind-bench.glb", "ramp-kicker.glb",
	"road-barrier.glb", "traffic-cone.glb",
	"street-lamp.glb", "street-cabinet.glb", "street-trash-bin.glb",
	"building-shell.glb",
]

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var pbr_world := Node3D.new()
	pbr_world.set_script(load("res://scripts/runner_world.gd"))
	root.add_child(pbr_world)
	pbr_world.call("_build_materials")
	for asset_name in ASSETS:
		var path: String = "res://assets/blender/" + str(asset_name)
		var packed := load(path) as PackedScene
		if packed == null:
			_fail("Blender output did not import as PackedScene: " + asset_name)
			return
		var instance := packed.instantiate() as Node3D
		if instance == null:
			_fail("Blender output did not instantiate as Node3D: " + asset_name)
			return
		root.add_child(instance)
		await process_frame
		pbr_world.call("_apply_blender_pbr_materials", instance)
		var pbr_surface_count := 0
		for mesh_node in instance.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := mesh_node as MeshInstance3D
			if mesh_instance == null or mesh_instance.mesh == null:
				continue
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var pbr_material := mesh_instance.get_active_material(surface_index) as StandardMaterial3D
				if pbr_material == null:
					continue
				pbr_surface_count += 1
				if not pbr_material.normal_enabled or pbr_material.normal_texture == null or pbr_material.roughness_texture == null or not pbr_material.ao_enabled or pbr_material.ao_texture == null:
					_fail("PBR maps are incomplete on " + asset_name + " surface " + str(surface_index))
					return
				if pbr_material.metallic > 0.02 and pbr_material.metallic_texture == null:
					_fail("Metallic material has no metallic map on " + asset_name + " surface " + str(surface_index))
					return
		if pbr_surface_count == 0:
			_fail("No StandardMaterial3D surfaces received PBR maps: " + asset_name)
			return
		var mesh_count := instance.find_children("*", "MeshInstance3D", true, false).size()
		var combined := AABB()
		var has_bounds := false
		for node in instance.find_children("*", "VisualInstance3D", true, false):
			var visual := node as VisualInstance3D
			var bounds := visual.transform * visual.get_aabb()
			if has_bounds:
				combined = combined.merge(bounds)
			else:
				combined = bounds
				has_bounds = true
		if mesh_count == 0 or not has_bounds or combined.size.length() < 0.05:
			_fail("Blender output has no usable visible geometry: " + asset_name)
			return
		if asset_name == "street-bench.glb" and (combined.size.y < 0.85 or combined.size.y > 1.35 or combined.size.z > 0.85):
			_fail("Street bench is not Z-up authored / Y-up exported: " + str(combined.size))
			return
		if asset_name == "grind-bench.glb" and (combined.size.y < 0.40 or combined.size.y > 0.85 or combined.size.z < 3.0):
			_fail("Grind bench axes or proportions are invalid: " + str(combined.size))
			return
		if asset_name == "road-barrier.glb" and (combined.size.x < 1.8 or combined.size.y < 0.55 or combined.size.z < 0.45):
			_fail("Road barrier dimensions are invalid: " + str(combined.size))
			return
		if asset_name == "traffic-cone.glb" and (combined.size.x < 0.45 or combined.size.y < 0.60 or combined.size.z < 0.45):
			_fail("Traffic cone dimensions are invalid: " + str(combined.size))
			return
		if asset_name == "street-lamp.glb" and (combined.size.y < 3.5 or combined.size.x < 0.75 or combined.size.z > 0.45):
			_fail("Street lamp dimensions or orientation are invalid: " + str(combined.size))
			return
		if asset_name == "street-cabinet.glb" and (combined.size.x < 0.70 or combined.size.y < 0.65 or combined.size.z < 0.65):
			_fail("Street cabinet dimensions are invalid: " + str(combined.size))
			return
		if asset_name == "building-shell.glb" and (mesh_count < 80 or combined.size.x < 4.0 or combined.size.x > 4.6 or combined.size.y < 7.0 or combined.size.y > 7.5 or combined.size.z < 29.5 or combined.size.z > 31.0):
			_fail("Blender building shell dimensions or axis orientation are invalid: " + str(combined.size))
			return
		if asset_name == "street-trash-bin.glb":
			var shell := instance.find_child("BinShell", true, false) as MeshInstance3D
			var rim := instance.find_child("BinOpenRim", true, false) as MeshInstance3D
			var lid := instance.find_child("LidDisk", true, false) as MeshInstance3D
			var litter := instance.find_child("BinTrash_00", true, false)
			print("TRASH_BIN_DIAGNOSTIC bounds=", combined.size,
				" shell=", shell != null,
				" shell_bounds=", shell.get_aabb().size if shell != null else Vector3.ZERO,
				" rim=", rim != null,
				" lid=", lid != null,
				" litter=", litter != null,
				" litter_meshes=", litter.find_children("*", "MeshInstance3D", true, false).size() if litter != null else -1,
				" root_children=", instance.get_children().map(func(child: Node): return child.name))
			if combined.size.x < 0.42 or combined.size.y < 0.40 or combined.size.z < 0.55 or shell == null or rim == null or lid == null or litter == null or litter.find_children("*", "MeshInstance3D", true, false).size() < 7:
				_fail("Open trash bin assembly is incomplete or incorrectly oriented")
				return
		print("BLENDER_RUNTIME_ASSET_OK ", asset_name,
			" meshes=", mesh_count, " pbr_surfaces=", pbr_surface_count, " bounds=", combined.size)
		instance.queue_free()
		await process_frame
	print("BLENDER_RUNTIME_ASSETS_OK count=", ASSETS.size(), " PBR=normal+roughness+AO")
	pbr_world.queue_free()
	quit(0)

func _fail(message: String) -> void:
	push_error("BLENDER_RUNTIME_ASSET_FAILED: " + message)
	quit(1)
