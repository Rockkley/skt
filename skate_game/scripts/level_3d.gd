extends Node3D

var level_id := 0
var level_name := "COASTLINE PLAZA"
var rail_records: Array[Dictionary] = []
var spot_zones: Array[Dictionary] = []
var course_lines: Array[Dictionary] = []
var finish_z := -124.0

var concrete: StandardMaterial3D
var dark_concrete: StandardMaterial3D
var metal: StandardMaterial3D
var rust: StandardMaterial3D
var wood: StandardMaterial3D
var glass: StandardMaterial3D
var asphalt: ShaderMaterial
var accent: StandardMaterial3D
var wind_nodes: Array[Dictionary] = []
var pulse_lights: Array[Dictionary] = []
var bob_nodes: Array[Dictionary] = []
var spin_nodes: Array[Dictionary] = []
var themed_detail_count := 0
var wind_clock := 0.0
var light_clock := 0.0
const KENNEY_MODEL_ROOT := "res://assets/kenney_mini_skate/Models/GLB format"
var kenney_model_cache: Dictionary = {}
var imported_kenney_visuals := 0
var functional_ramp_count := 0
var signature_asset_count := 0
var spectator_count := 0
var culture_prop_count := 0
var panorama_building_count := 0
var panorama_skyline_count := 0

func configure(id: int) -> void:
	level_id = clampi(id, 0, 3)
	level_name = ["COASTLINE PLAZA", "CITY STREET", "FREIGHT YARD", "HILLSIDE RUN"][level_id]
	rail_records.clear()
	spot_zones.clear()
	course_lines.clear()
	imported_kenney_visuals = 0
	functional_ramp_count = 0
	signature_asset_count = 0
	spectator_count = 0
	culture_prop_count = 0
	panorama_building_count = 0
	panorama_skyline_count = 0
	wind_nodes.clear()
	pulse_lights.clear()
	bob_nodes.clear()
	spin_nodes.clear()
	themed_detail_count = 0
	wind_clock = 0.0
	light_clock = 0.0
	_build_materials()
	_build_ground()
	match level_id:
		0: _build_coastline()
		1: _build_city()
		2: _build_freight_yard()
		3: _build_hillside()
	_build_open_wings()
	_build_secondary_lines()
	_build_signature_features()
	_build_finish_gate()
	_build_route_details()
	_build_ambient_setpieces()
	_build_skate_culture_details()
	_build_neon_landmarks()
	_build_wet_asphalt_patches()
	_build_stair_features()
	_build_panorama()

func _load_kenney_model(asset_name: String) -> PackedScene:
	if kenney_model_cache.has(asset_name):
		return kenney_model_cache[asset_name] as PackedScene
	var asset_path := KENNEY_MODEL_ROOT.path_join(asset_name + ".glb")
	var packed := load(asset_path) as PackedScene
	if packed != null:
		kenney_model_cache[asset_name] = packed
	return packed

func _get_transform_relative_to_root(root_node: Node3D, target_node: Node3D) -> Transform3D:
	var accumulated := Transform3D.IDENTITY
	var cursor: Node = target_node
	while cursor != null and cursor != root_node:
		if cursor is Node3D:
			accumulated = (cursor as Node3D).transform * accumulated
		cursor = cursor.get_parent()
	return accumulated

func _get_imported_model_bounds(root_node: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds := false
	# Imported GLBs are normalised before the scene is guaranteed to be inside
	# the SceneTree. Compose local transforms instead of querying global_transform.
	for node in root_node.find_children("*", "VisualInstance3D", true, false):
		if not node is VisualInstance3D:
			continue
		var visual := node as VisualInstance3D
		var visual_to_root := _get_transform_relative_to_root(root_node, visual)
		var bounds := visual_to_root * visual.get_aabb()
		if bounds.size.length() <= 0.0001:
			continue
		if has_bounds:
			combined = combined.merge(bounds)
		else:
			combined = bounds
			has_bounds = true
	return combined

func _add_kenney_visual(parent: Node3D, asset_name: String, node_name: String, target_size: Vector3, local_position: Vector3 = Vector3.ZERO, local_rotation: Vector3 = Vector3.ZERO) -> Node3D:
	var packed := _load_kenney_model(asset_name)
	if packed == null:
		push_warning("Kenney model not available: " + asset_name)
		return null
	var instance := packed.instantiate() as Node3D
	if instance == null:
		push_warning("Kenney model could not be instantiated: " + asset_name)
		return null
	instance.name = node_name
	instance.position = local_position
	instance.rotation = local_rotation
	parent.add_child(instance)
	var bounds := _get_imported_model_bounds(instance)
	if bounds.size.x <= 0.0001 or bounds.size.y <= 0.0001 or bounds.size.z <= 0.0001:
		instance.queue_free()
		push_warning("Kenney model has invalid bounds: " + asset_name)
		return null
	var scale_factor := Vector3(
		target_size.x / bounds.size.x,
		target_size.y / bounds.size.y,
		target_size.z / bounds.size.z
	)
	instance.scale = scale_factor
	# Centre X/Z and align the imported model's feet/base with the collision
	# volume. Parent offsets are expressed in the obstacle's local space.
	instance.position += Vector3(
		-bounds.get_center().x * scale_factor.x,
		-bounds.position.y * scale_factor.y,
		-bounds.get_center().z * scale_factor.z
	)
	for node in instance.find_children("*", "VisualInstance3D", true, false):
		if node is VisualInstance3D:
			var visual := node as VisualInstance3D
			visual.visible = true
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			visual.layers = 1
	imported_kenney_visuals += 1
	return instance

func _ramp_asset_for_name(name_value: String) -> String:
	var lower_name := name_value.to_lower()
	if "bowl" in lower_name or "transition" in lower_name or "quarter" in lower_name:
		return "half-pipe"
	# Use a proper ramp end-cap for launch banks instead of the square middle
	# segment. The collision wedge below matches the visible inclined surface.
	return "obstacle-end"

func _build_materials() -> void:
	concrete = _mat(Color("a5a69f"), 0.88)
	dark_concrete = _mat(Color("51575a"), 0.90)
	metal = _mat(Color("9aa9aa"), 0.30, 0.76)
	rust = _mat(Color("b56443"), 0.72, 0.24)
	wood = _mat(Color("b28a5d"), 0.82)
	glass = _mat(Color(0.10, 0.25, 0.32, 0.72), 0.13, 0.48)
	accent = _mat([Color("edb66a"), Color("ee7659"), Color("e0ad57"), Color("b9d2d6")][level_id], 0.45, 0.22)
	var shader := load("res://shaders/urban_surface.gdshader") as Shader
	asphalt = ShaderMaterial.new()
	asphalt.shader = shader
	asphalt.set_shader_parameter("base_tone", [Color("777e7b"), Color("555d62"), Color("625e55"), Color("48545b")][level_id])
	asphalt.set_shader_parameter("detail_strength", 1.0)

func _mat(color: Color, roughness: float = 0.7, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic_value
	return material

func _build_ground() -> void:
	# The playable footprint is now a compact skate venue rather than a giant
	# empty slab. Its five sections still leave broad lateral lines for carving.
	_add_static_box("Ground slab", Vector3(104.0, 0.5, 176.0), Vector3(0.0, -0.28, -60.0), concrete, Vector3.ZERO, asphalt)
	for z in range(22, -145, -8):
		_add_visual_box("Expansion joint", Vector3(103.8, 0.008, 0.022), Vector3(0, -0.026, z), dark_concrete)
	for x in range(-48, 49, 8):
		_add_visual_box("Cross plaza joint", Vector3(0.022, 0.008, 175.8), Vector3(x, -0.025, -60.0), dark_concrete)
	_add_visual_box("West perimeter curb", Vector3(0.34, 0.16, 168.0), Vector3(-50.8, 0.05, -60.0), dark_concrete)
	_add_visual_box("East perimeter curb", Vector3(0.34, 0.16, 168.0), Vector3(50.8, 0.05, -60.0), dark_concrete)

func _add_static_box(node_name: String, size: Vector3, position_value: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO, override_material: Material = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position_value
	body.rotation = rotation_value
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = override_material if override_material != null else material
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	return body

func _add_visual_box(node_name: String, size: Vector3, position_value: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.rotation = rotation_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(instance)
	return instance

func _add_cylinder(node_name: String, radius: float, height: float, position_value: Vector3, material: Material, segments: int = 24, rotation_value: Vector3 = Vector3.ZERO, collision: bool = false) -> Node3D:
	var parent: Node3D
	if collision:
		var body := StaticBody3D.new()
		body.name = node_name
		body.position = position_value
		body.rotation = rotation_value
		add_child(body)
		parent = body
	else:
		var visual := Node3D.new()
		visual.name = node_name
		visual.position = position_value
		visual.rotation = rotation_value
		add_child(visual)
		parent = visual
	var instance := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = segments
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	if collision and parent is StaticBody3D:
		var shape_node := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		shape_node.shape = shape
		parent.add_child(shape_node)
	return parent

func _add_rail(x: float, z_start: float, z_end: float, height: float = 0.78, radius: float = 0.045) -> void:
	var length := absf(z_end - z_start)
	var center_z := (z_start + z_end) * 0.5
	var body := StaticBody3D.new()
	body.name = "Kenney high skate rail"
	body.position = Vector3(x, height, center_z)
	add_child(body)
	var rail_shape := CollisionShape3D.new()
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.radius = radius
	cylinder_shape.height = length
	rail_shape.shape = cylinder_shape
	rail_shape.rotation.x = PI * 0.5
	body.add_child(rail_shape)
	var imported := _add_kenney_visual(
		body, "rail-high", "Imported high rail",
		Vector3(maxf(radius * 2.0, 0.09), height, length),
		Vector3(0.0, -height, 0.0)
	)
	if imported == null:
		var rail_mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = length
		cylinder.radial_segments = 16
		rail_mesh.mesh = cylinder
		rail_mesh.material_override = metal
		rail_mesh.rotation.x = PI * 0.5
		body.add_child(rail_mesh)
		for z in [z_start + 0.18, z_end - 0.18]:
			_add_visual_box("Rail support", Vector3(0.075, height, 0.075), Vector3(x, height * 0.5, z), metal)
	rail_records.append({"x": x, "z_min": minf(z_start, z_end), "z_max": maxf(z_start, z_end), "height": height})

func get_rail_near(position_value: Vector3, max_distance: float = 1.25) -> Dictionary:
	var best: Dictionary = {}
	var best_distance := max_distance
	for rail in rail_records:
		var distance := 0.0
		if str(rail.get("orientation", "z")) == "x":
			if position_value.x < float(rail.x_min) - 0.6 or position_value.x > float(rail.x_max) + 0.6:
				continue
			distance = absf(position_value.z - float(rail.z))
		else:
			if position_value.z < float(rail.z_min) - 0.6 or position_value.z > float(rail.z_max) + 0.6:
				continue
			distance = absf(position_value.x - float(rail.x))
		if distance < best_distance:
			best_distance = distance
			best = rail.duplicate()
	return best

func _add_ramp(name_value: String, size: Vector3, position_value: Vector3, pitch: float, material: Material) -> void:
	# The course runs +Z to -Z: the rider must meet the low edge and climb the
	# inclined face, never a vertical end wall.
	var ramp_height := maxf(size.y, minf(size.z * 0.26, 1.40))
	var half_width := size.x * 0.5
	var half_depth := size.z * 0.5
	var half_height := ramp_height * 0.5
	var body := StaticBody3D.new()
	body.name = name_value
	body.position = Vector3(position_value.x, position_value.y + (ramp_height - size.y) * 0.5, position_value.z)
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("ramp_entry_from_positive_z", true)
	body.set_meta("ramp_height", ramp_height)
	add_child(body)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-half_width, -half_height, -half_depth),
		Vector3(half_width, -half_height, -half_depth),
		Vector3(-half_width, -half_height, half_depth),
		Vector3(half_width, -half_height, half_depth),
		Vector3(-half_width, half_height, -half_depth),
		Vector3(half_width, half_height, -half_depth)
	])
	var collider := CollisionShape3D.new()
	collider.name = "Inclined wedge collision"
	collider.shape = wedge
	body.add_child(collider)
	var low_left := Vector3(-half_width, -half_height, half_depth)
	var low_right := Vector3(half_width, -half_height, half_depth)
	var high_left := Vector3(-half_width, half_height, -half_depth)
	var high_right := Vector3(half_width, half_height, -half_depth)
	var base_left := Vector3(-half_width, -half_height, -half_depth)
	var base_right := Vector3(half_width, -half_height, -half_depth)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles: Array[PackedVector3Array] = [
		PackedVector3Array([low_left, low_right, high_right, low_left, high_right, high_left]),
		PackedVector3Array([low_left, base_right, base_left, low_left, low_right, base_right]),
		PackedVector3Array([low_left, high_left, base_left]),
		PackedVector3Array([low_right, base_right, high_right]),
		PackedVector3Array([base_left, high_left, high_right, base_left, high_right, base_right])
	]
	for triangle in triangles:
		for vertex in triangle:
			surface.add_vertex(vertex)
	surface.generate_normals()
	var ramp_visual := MeshInstance3D.new()
	ramp_visual.name = "Ramp riding surface"
	ramp_visual.mesh = surface.commit()
	ramp_visual.material_override = material
	ramp_visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body.add_child(ramp_visual)
	var coping := MeshInstance3D.new()
	coping.name = "Ramp coping"
	var coping_mesh := BoxMesh.new()
	coping_mesh.size = Vector3(size.x + 0.05, 0.045, 0.09)
	coping.mesh = coping_mesh
	coping.material_override = metal
	coping.position = Vector3(0.0, half_height - 0.018, -half_depth + 0.025)
	coping.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(coping)
	functional_ramp_count += 1

func _add_ledge(x: float, z: float, length: float, height: float = 0.48) -> void:
	var size := Vector3(0.82, height, length)
	var body := _add_static_box("Granite ledge", size, Vector3(x, height * 0.5, z), dark_concrete)
	var primitive_mesh := body.get_node_or_null("MeshInstance3D") as MeshInstance3D
	if primitive_mesh != null:
		primitive_mesh.visible = false
	var imported := _add_kenney_visual(
		body, "obstacle-box", "Imported waxed grind box",
		size, Vector3(0.0, -height * 0.5, 0.0)
	)
	if imported == null and primitive_mesh != null:
		primitive_mesh.visible = true
	_add_visual_box("Ledge waxed edge", Vector3(0.86, 0.035, length + 0.03), Vector3(x, height + 0.012, z), metal)

func _add_rail_x(x_start: float, x_end: float, z: float, height: float = 0.76, radius: float = 0.04) -> void:
	var length := absf(x_end - x_start)
	var center_x := (x_start + x_end) * 0.5
	var body := StaticBody3D.new()
	body.name = "Imported crosswise skate rail"
	body.position = Vector3(center_x, height, z)
	add_child(body)
	var rail_shape := CollisionShape3D.new()
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.radius = radius
	cylinder_shape.height = length
	rail_shape.shape = cylinder_shape
	rail_shape.rotation.z = PI * 0.5
	body.add_child(rail_shape)
	var imported := _add_kenney_visual(
		body, "rail-high", "Imported crosswise high rail",
		Vector3(maxf(radius * 2.0, 0.09), height, length),
		Vector3(0.0, -height, 0.0),
		Vector3(0.0, PI * 0.5, 0.0)
	)
	if imported == null:
		var rail_mesh := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = radius
		cylinder.bottom_radius = radius
		cylinder.height = length
		cylinder.radial_segments = 16
		rail_mesh.mesh = cylinder
		rail_mesh.material_override = metal
		rail_mesh.rotation.z = PI * 0.5
		body.add_child(rail_mesh)
		for x in [x_start + 0.18, x_end - 0.18]:
			_add_visual_box("Cross rail support", Vector3(0.075, height, 0.075), Vector3(x, height * 0.5, z), metal)
	rail_records.append({"orientation": "x", "x_min": minf(x_start, x_end), "x_max": maxf(x_start, x_end), "x": center_x, "z": z, "height": height})

func _add_signature_visual(asset_name: String, node_name: String, size: Vector3, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> void:
	var imported := _add_kenney_visual(self, asset_name, node_name, size, position_value, rotation_value)
	if imported != null:
		signature_asset_count += 1

func _add_signature_platform(node_name: String, asset_name: String, size: Vector3, position_value: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position_value
	body.collision_layer = 1
	body.collision_mask = 1
	add_child(body)
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	var imported := _add_kenney_visual(
		body, asset_name, "Imported " + node_name.to_lower(),
		size, Vector3(0.0, -size.y * 0.5, 0.0)
	)
	if imported != null:
		signature_asset_count += 1

func _build_signature_features() -> void:
	# Distinct landmark pieces and raised decks frame the three ride lines.
	# They are placed outside the landing corridors and use the actual modular
	# Kenney skate kit rather than more generic box-only scenery.
	match level_id:
		0:
			_add_signature_visual("bowl-side", "Ocean bowl west wall", Vector3(10.0, 1.0, 19.0), Vector3(-42.5, 0.50, -62.0))
			_add_signature_visual("bowl-corner-inner", "Ocean bowl inner corner", Vector3(7.0, 1.1, 7.0), Vector3(-39.0, 0.55, -49.0))
			_add_signature_visual("bowl-corner-outer", "Ocean bowl outer corner", Vector3(7.0, 1.1, 7.0), Vector3(40.0, 0.55, -74.0))
			_add_signature_platform("Seaside timber overlook", "structure-wood", Vector3(13.0, 0.60, 12.0), Vector3(42.0, 0.30, -100.0))
			_add_signature_visual("floor-wood", "Boardwalk deck surface", Vector3(15.0, 0.16, 10.0), Vector3(42.0, 0.08, -88.0))
		1:
			_add_signature_platform("Metro plaza platform", "structure-platform", Vector3(14.0, 0.95, 13.0), Vector3(-42.0, 0.475, -62.0))
			_add_signature_platform("Street timber terrace", "structure-wood", Vector3(13.0, 0.70, 12.0), Vector3(42.0, 0.35, -96.0))
			_add_signature_visual("rail-curve", "Curved metro handrail", Vector3(0.14, 0.90, 14.0), Vector3(42.0, 0.45, -42.0), Vector3(0.0, PI * 0.5, 0.0))
			_add_signature_visual("rail-slope", "Sloped street rail", Vector3(0.14, 0.90, 15.0), Vector3(-42.0, 0.45, -105.0), Vector3(0.0, PI * 0.5, 0.0))
			_add_signature_visual("floor-concrete", "Metro plaza paving", Vector3(15.0, 0.16, 10.0), Vector3(-42.0, 0.08, -80.0))
		2:
			_add_signature_platform("North loading platform", "structure-platform", Vector3(14.0, 0.85, 13.0), Vector3(42.0, 0.425, -56.0))
			_add_signature_platform("South timber loading deck", "structure-wood", Vector3(14.0, 0.90, 13.0), Vector3(-42.0, 0.45, -96.0))
			_add_signature_visual("floor-wood", "Freight timber paving", Vector3(15.0, 0.16, 10.0), Vector3(42.0, 0.08, -104.0))
			_add_signature_visual("rail-curve", "Freight curved transfer rail", Vector3(0.14, 0.86, 13.0), Vector3(-42.0, 0.43, -66.0), Vector3(0.0, PI * 0.5, 0.0))
			_add_signature_visual("rail-slope", "Freight loading slope rail", Vector3(0.14, 0.90, 15.0), Vector3(42.0, 0.45, -115.0), Vector3(0.0, PI * 0.5, 0.0))
		3:
			_add_signature_visual("rail-slope", "Ridge switchback rail", Vector3(0.14, 1.0, 17.0), Vector3(-42.0, 0.50, -45.0), Vector3(0.0, PI * 0.5, 0.0))
			_add_signature_visual("bowl-side", "Canyon carve wall", Vector3(10.0, 1.3, 19.0), Vector3(42.0, 0.65, -84.0))
			_add_signature_visual("bowl-corner-inner", "Ridge bowl corner", Vector3(7.0, 1.1, 7.0), Vector3(-41.0, 0.55, -108.0))
			_add_signature_platform("Ridge overlook platform", "structure-platform", Vector3(12.0, 0.60, 11.0), Vector3(42.0, 0.30, -113.0))
			_add_signature_visual("floor-concrete", "Ridge overlook paving", Vector3(15.0, 0.16, 10.0), Vector3(42.0, 0.08, -96.0))

func _build_open_wings() -> void:
	# Each course is split into five readable sections. Obstacles sit on clear
	# approach lines with room before and after them for pop, trick and landing.
	match level_id:
		0: _build_coast_course()
		1: _build_city_course()
		2: _build_freight_course()
		3: _build_hillside_course()

func _build_secondary_lines() -> void:
	# The central line remains the readable first-time route. Two lateral lines
	# per venue provide alternative risk/reward choices and replayable combos.
	match level_id:
		0:
			_register_course_line("PROMENADE FLOW", "CENTRE", "BEGINNER", "Continuous banks, low ledges and one safe transfer.", Vector3(0.0, 0.0, 7.0), Vector3(0.0, 0.0, -124.0))
			_register_course_line("SHORELINE WALL LINE", "WEST", "ADVANCED", "Higher banks, long rail transfer and a tight landing.", Vector3(-30.0, 0.0, 7.0), Vector3(-30.0, 0.0, -122.0))
			_add_ramp("Shoreline transition entry", Vector3(5.6, 0.58, 6.0), Vector3(-30.0, 0.29, -18.0), -0.19, accent)
			_add_rail(-30.0, -22.0, -37.0, 0.76, 0.042)
			_add_ledge(-31.0, -45.0, 9.0, 0.48)
			_add_ramp("West bowl transfer", Vector3(6.0, 0.72, 7.0), Vector3(-29.0, 0.36, -61.0), -0.21, concrete)
			_add_rail_x(-36.0, -24.0, -79.0, 0.70, 0.04)
			_add_ledge(-30.0, -96.0, 10.0, 0.50)
			_register_course_line("SUNSET DECK LINE", "EAST", "INTERMEDIATE", "Manual pads and a long promenade rail with ocean-side exposure.", Vector3(29.0, 0.0, 7.0), Vector3(29.0, 0.0, -122.0))
			_add_ledge(29.0, -17.0, 9.0, 0.40)
			_add_rail(30.0, -23.0, -40.0, 0.67, 0.038)
			_add_static_box("Promenade manual pad", Vector3(4.6, 0.32, 7.0), Vector3(29.0, 0.16, -56.0), dark_concrete)
			_add_ramp("Seafront transfer kicker", Vector3(5.2, 0.48, 5.8), Vector3(30.0, 0.24, -85.0), 0.18, accent)
			_add_rail_x(24.0, 36.0, -104.0, 0.70, 0.04)
		1:
			_register_course_line("MAIN STREET LINE", "CENTRE", "BEGINNER", "Low curb, broad landing and forgiving first trick opportunities.", Vector3(0.0, 0.0, 7.0), Vector3(0.0, 0.0, -124.0))
			_register_course_line("SCHOOL HANDRAIL LINE", "WEST", "EXPERT", "Stair approach, long handrail and a narrow final manual.", Vector3(-28.0, 0.0, 7.0), Vector3(-28.0, 0.0, -122.0))
			_add_stair_set(Vector3(-28.0, 0.0, -27.0), 6, 0.17, 0.38, -1.0)
			_add_rail(-28.0, -31.0, -44.0, 0.84, 0.045)
			_add_ledge(-29.0, -56.0, 11.0, 0.58)
			_add_ramp("School loading kicker", Vector3(5.0, 0.52, 5.8), Vector3(-28.0, 0.26, -84.0), -0.18, concrete)
			_add_rail_x(-35.0, -21.0, -102.0, 0.76, 0.043)
			_add_ledge(-28.0, -116.0, 9.0, 0.52)
			_register_course_line("SHOPFRONT CURB LINE", "EAST", "INTERMEDIATE", "Slappy-style curbs, a bus-stop pad and a compact stair transfer.", Vector3(28.0, 0.0, 7.0), Vector3(28.0, 0.0, -122.0))
			_add_ledge(29.0, -17.0, 10.0, 0.38)
			_add_rail(28.0, -23.0, -40.0, 0.63, 0.036)
			_add_static_box("Shopfront manual platform", Vector3(4.5, 0.34, 8.0), Vector3(28.0, 0.17, -62.0), dark_concrete)
			_add_stair_set(Vector3(28.0, 0.0, -84.0), 4, 0.15, 0.34, 1.0)
			_add_rail_x(22.0, 34.0, -102.0, 0.68, 0.038)
			_add_ramp("Shopfront exit bank", Vector3(5.2, 0.46, 5.2), Vector3(28.0, 0.23, -115.0), 0.16, accent)
		2:
			_register_course_line("YARD SPINE", "CENTRE", "INTERMEDIATE", "Large transfer features with broad, legible landings.", Vector3(0.0, 0.0, 7.0), Vector3(0.0, 0.0, -124.0))
			_register_course_line("LOADING DOCK LINE", "WEST", "ADVANCED", "Raised dock, two-stage drop and a rail exit.", Vector3(-27.0, 0.0, 7.0), Vector3(-27.0, 0.0, -122.0))
			_add_ramp("West dock approach", Vector3(5.6, 0.66, 7.2), Vector3(-27.0, 0.33, -25.0), -0.18, rust)
			_add_static_box("West loading dock", Vector3(6.2, 0.88, 8.0), Vector3(-27.0, 0.44, -36.0), dark_concrete)
			_add_ramp("West dock drop", Vector3(5.8, 0.70, 7.4), Vector3(-27.0, 0.35, -47.0), 0.20, concrete)
			_add_rail(-27.0, -50.0, -65.0, 0.82, 0.045)
			_add_static_box("West steel transfer", Vector3(5.6, 0.34, 5.8), Vector3(-27.0, 0.17, -82.0), rust)
			_add_ramp("West freight kicker", Vector3(5.4, 0.56, 5.6), Vector3(-27.0, 0.28, -103.0), -0.18, accent)
			_register_course_line("CONTAINER SLALOM", "EAST", "EXPERT", "Alternating gaps, short rails and late line changes between cargo.", Vector3(27.0, 0.0, 7.0), Vector3(27.0, 0.0, -122.0))
			_add_ledge(27.0, -16.0, 8.0, 0.46)
			_add_rail(27.0, -22.0, -38.0, 0.74, 0.042)
			_add_ramp("East container takeoff", Vector3(5.3, 0.58, 5.4), Vector3(27.0, 0.29, -57.0), -0.19, rust)
			_add_rail_x(21.0, 33.0, -73.0, 0.76, 0.043)
			_add_static_box("East container transfer", Vector3(5.0, 0.42, 6.0), Vector3(27.0, 0.21, -88.0), dark_concrete)
			_add_rail(27.0, -96.0, -114.0, 0.70, 0.04)
		3:
			_register_course_line("RIDGE CARVE LINE", "CENTRE", "BEGINNER", "Long flowing route with wide turns and forgiving transitions.", Vector3(0.0, 0.0, 7.0), Vector3(0.0, 0.0, -124.0))
			_register_course_line("INSIDE TECHNICAL LINE", "WEST", "ADVANCED", "Compact bank-to-rail transfers demanding precise speed control.", Vector3(-8.0, 0.0, 7.0), Vector3(-8.0, 0.0, -122.0))
			_add_ramp("Inside switchback entry", Vector3(4.6, 0.62, 7.0), Vector3(-8.0, 0.31, -22.0), -0.20, concrete)
			_add_rail(-8.0, -29.0, -44.0, 0.78, 0.043)
			_add_ledge(-8.0, -52.0, 8.0, 0.50)
			_add_ramp("Inside canyon transfer", Vector3(4.8, 0.64, 6.4), Vector3(-8.0, 0.32, -66.0), 0.20, accent)
			_add_rail_x(-13.0, -3.0, -82.0, 0.72, 0.04)
			_add_ledge(-8.0, -101.0, 9.0, 0.46)
			_register_course_line("OUTSIDE SPEED LINE", "EAST", "EXPERT", "High-speed bank transfers with longer commitment and larger landings.", Vector3(8.0, 0.0, 7.0), Vector3(8.0, 0.0, -122.0))
			_add_ramp("Outside downhill bank", Vector3(5.2, 0.72, 8.0), Vector3(8.0, 0.36, -18.0), 0.20, dark_concrete)
			_add_rail(8.0, -26.0, -43.0, 0.72, 0.04)
			_add_ramp("Outside canyon kicker", Vector3(5.2, 0.74, 7.0), Vector3(8.0, 0.37, -59.0), -0.22, accent)
			_add_rail_x(3.0, 13.0, -78.0, 0.74, 0.04)
			_add_ramp("Outside ridge landing bank", Vector3(5.4, 0.62, 8.2), Vector3(8.0, 0.31, -98.0), 0.18, concrete)

func _register_course_line(line_name: String, lane: String, difficulty: String, focus: String, entry: Vector3, exit: Vector3) -> void:
	course_lines.append({
		"name": line_name,
		"lane": lane,
		"difficulty": difficulty,
		"focus": focus,
		"entry": entry,
		"exit": exit
	})

func _build_coast_course() -> void:
	_register_spot_zone("COAST / ENTRY PLAZA", 0.0, -8.0, 66.0, 18.0)
	_add_ramp("Entry launch bank", Vector3(6.0, 0.48, 5.5), Vector3(-11.0, 0.24, -8.0), -0.17, concrete)
	_add_ledge(10.0, -9.0, 8.0, 0.42)
	_add_rail(0.0, -1.5, -16.0, 0.66, 0.038)
	_add_ground_marking("Entry line", Vector3(0.16, 0.012, 12.0), Vector3(0.0, 0.012, -8.0), accent)

	_register_spot_zone("COAST / STAIR PLAZA", 0.0, -34.0, 66.0, 20.0)
	_add_stair_set(Vector3(-12.0, 0.0, -28.0), 5, 0.16, 0.42, -1.0)
	_add_ledge(12.0, -35.0, 10.0, 0.54)
	_add_ramp("East plaza bank", Vector3(5.2, 0.40, 5.2), Vector3(23.0, 0.20, -35.0), 0.15, accent)
	_add_rail_x(-6.0, 6.0, -43.0, 0.68)

	_register_spot_zone("COAST / TRANSITION BOWL", 0.0, -61.0, 66.0, 22.0)
	_add_ramp("West launch bank", Vector3(6.0, 0.58, 7.0), Vector3(-23.0, 0.29, -58.0), -0.19, concrete)
	_add_ramp("East quarter transition", Vector3(6.4, 0.62, 7.4), Vector3(23.0, 0.31, -61.0), 0.19, accent)
	_add_rail_x(-33.0, -21.0, -51.0, 0.72, 0.04)
	_add_static_box("Coast manual table", Vector3(6.2, 0.34, 5.6), Vector3(0.0, 0.17, -66.0), dark_concrete)
	_add_visual_box("Manual table edge", Vector3(6.35, 0.035, 5.72), Vector3(0.0, 0.35, -66.0), metal)

	_register_spot_zone("COAST / BOARDWALK TRANSFER", 0.0, -90.0, 66.0, 22.0)
	_add_ramp("West transfer kicker", Vector3(5.2, 0.50, 5.8), Vector3(-11.0, 0.25, -85.0), -0.18, accent)
	_add_ramp("East landing bank", Vector3(5.8, 0.52, 6.0), Vector3(11.0, 0.26, -96.0), 0.17, concrete)
	_add_rail(-20.0, -81.0, -101.0, 0.70, 0.038)
	_add_ledge(22.0, -91.0, 9.0, 0.48)
	_add_rail_x(-6.0, 6.0, -101.0, 0.64)

	_register_spot_zone("COAST / FINAL LINE", 0.0, -115.0, 66.0, 18.0)
	_add_stair_set(Vector3(-9.0, 0.0, -109.0), 4, 0.15, 0.36, -1.0)
	_add_ledge(18.0, -115.0, 8.0, 0.46)
	_add_rail(8.0, -108.0, -121.0, 0.68, 0.038)

func _build_city_course() -> void:
	_register_spot_zone("CITY / STREET ENTRY", 0.0, -8.0, 66.0, 18.0)
	_add_ledge(-10.0, -8.0, 8.0, 0.42)
	_add_rail(1.0, -1.0, -17.0, 0.66, 0.038)
	_add_ramp("Parking curb kicker", Vector3(5.0, 0.38, 4.6), Vector3(12.0, 0.19, -9.0), -0.15, dark_concrete)
	_add_ground_marking("Crosswalk stripe one", Vector3(24.0, 0.035, 0.28), Vector3(0.0, 0.015, -16.0), accent)

	_register_spot_zone("CITY / SCHOOL STAIR SET", 0.0, -34.0, 66.0, 20.0)
	_add_stair_set(Vector3(-12.0, 0.0, -28.0), 7, 0.17, 0.36, -1.0)
	_add_ledge(12.0, -35.0, 10.0, 0.58)
	_add_rail_x(-6.5, 6.5, -43.0, 0.74, 0.042)
	_add_ramp("Schoolyard bank", Vector3(5.0, 0.42, 5.0), Vector3(23.0, 0.21, -34.0), 0.16, accent)

	_register_spot_zone("CITY / PARKING GAP", 0.0, -61.0, 66.0, 22.0)
	_add_ramp("West gap takeoff", Vector3(5.4, 0.56, 5.6), Vector3(-12.0, 0.28, -57.0), -0.19, concrete)
	_add_ramp("East gap landing", Vector3(5.4, 0.56, 5.6), Vector3(12.0, 0.28, -66.0), 0.18, dark_concrete)
	_add_rail(-21.0, -52.0, -72.0, 0.72, 0.04)
	_add_static_box("Parking manual pad", Vector3(6.4, 0.36, 6.0), Vector3(0.0, 0.18, -69.0), dark_concrete)

	_register_spot_zone("CITY / TRANSIT PLAZA", 0.0, -90.0, 66.0, 22.0)
	_add_stair_set(Vector3(11.0, 0.0, -84.0), 5, 0.17, 0.38, 1.0)
	_add_ledge(-12.0, -91.0, 10.0, 0.54)
	_add_rail_x(-6.0, 6.0, -101.0, 0.72)
	_add_ramp("Transit plaza bank", Vector3(5.4, 0.52, 5.8), Vector3(-24.0, 0.26, -90.0), -0.17, accent)

	_register_spot_zone("CITY / LAST BLOCK", 0.0, -115.0, 66.0, 18.0)
	_add_ledge(-17.0, -114.0, 8.0, 0.46)
	_add_rail(7.5, -108.0, -121.0, 0.68, 0.038)
	_add_ramp("Last block kicker", Vector3(5.2, 0.40, 4.8), Vector3(19.0, 0.20, -115.0), 0.16, dark_concrete)

func _build_freight_course() -> void:
	_register_spot_zone("FREIGHT / YARD ENTRY", 0.0, -8.0, 66.0, 18.0)
	_add_static_box("West pallet manual pad", Vector3(5.0, 0.34, 6.4), Vector3(-11.0, 0.17, -8.0), dark_concrete)
	_add_ramp("East cargo kicker", Vector3(5.6, 0.46, 5.4), Vector3(12.0, 0.23, -9.0), -0.17, rust)
	_add_rail(0.0, -1.5, -17.0, 0.66, 0.04)

	_register_spot_zone("FREIGHT / LOADING DOCK", 0.0, -34.0, 66.0, 20.0)
	_add_ramp("Dock approach", Vector3(5.8, 0.62, 6.8), Vector3(-12.0, 0.31, -27.0), -0.18, concrete)
	_add_static_box("Loading dock", Vector3(7.6, 0.90, 8.0), Vector3(-12.0, 0.45, -35.0), dark_concrete)
	_add_ramp("Dock exit", Vector3(5.8, 0.62, 6.8), Vector3(-12.0, 0.31, -43.0), 0.18, rust)
	_add_rail(-5.8, -29.0, -43.0, 0.82, 0.045)
	_add_ledge(15.0, -35.0, 9.0, 0.48)

	_register_spot_zone("FREIGHT / CONTAINER GAP", 0.0, -61.0, 66.0, 22.0)
	_add_ramp("Container gap takeoff", Vector3(5.8, 0.54, 5.6), Vector3(12.0, 0.27, -57.0), -0.18, rust)
	_add_ramp("Container gap landing", Vector3(6.0, 0.52, 5.8), Vector3(12.0, 0.26, -67.0), 0.18, concrete)
	_add_rail_x(-11.0, 11.0, -71.0, 0.74, 0.04)
	_add_static_box("Steel transfer pad", Vector3(7.0, 0.32, 5.6), Vector3(-12.0, 0.16, -65.0), dark_concrete)

	_register_spot_zone("FREIGHT / CRANE TRANSFER", 0.0, -90.0, 66.0, 22.0)
	_add_ramp("Crane launch bank", Vector3(5.6, 0.56, 6.0), Vector3(-13.0, 0.28, -85.0), -0.18, accent)
	_add_rail(-5.0, -81.0, -100.0, 0.76, 0.044)
	_add_ledge(14.0, -91.0, 10.0, 0.55)
	_add_static_box("Outbound manual table", Vector3(5.0, 0.34, 5.4), Vector3(24.0, 0.17, -94.0), rust)

	_register_spot_zone("FREIGHT / OUTBOUND BAY", 0.0, -115.0, 66.0, 18.0)
	_add_ramp("Outbound kicker", Vector3(5.6, 0.48, 5.2), Vector3(-10.0, 0.24, -111.0), -0.16, rust)
	_add_ledge(10.0, -116.0, 8.0, 0.48)
	_add_rail_x(-7.0, 7.0, -122.0, 0.64, 0.038)

func _build_hillside_course() -> void:
	_register_spot_zone("HILLSIDE / ROLL IN", 0.0, -8.0, 66.0, 18.0)
	_add_ramp("Downhill launch bank", Vector3(6.0, 0.46, 6.0), Vector3(-10.0, 0.23, -8.0), -0.16, dark_concrete)
	_add_ledge(10.0, -9.0, 8.0, 0.42)
	_add_rail(0.0, -1.0, -16.0, 0.68, 0.038)

	_register_spot_zone("HILLSIDE / SWITCHBACK", 0.0, -34.0, 66.0, 20.0)
	_add_ramp("Switchback outer bank", Vector3(6.0, 0.60, 7.0), Vector3(20.0, 0.30, -34.0), 0.18, concrete)
	_add_rail(-11.0, -27.0, -42.0, 0.72, 0.04)
	_add_ledge(9.0, -40.0, 8.0, 0.50)
	_add_ground_marking("Switchback chevrons", Vector3(0.20, 0.015, 4.8), Vector3(-1.0, 0.015, -35.0), accent)

	_register_spot_zone("HILLSIDE / CANYON GAP", 0.0, -61.0, 66.0, 22.0)
	_add_ramp("Canyon takeoff", Vector3(5.8, 0.54, 5.8), Vector3(-11.0, 0.27, -57.0), -0.19, accent)
	_add_ramp("Canyon landing bank", Vector3(6.2, 0.58, 6.0), Vector3(12.0, 0.29, -67.0), 0.18, concrete)
	_add_rail_x(-8.0, 8.0, -72.0, 0.70)
	_add_ledge(24.0, -62.0, 8.0, 0.50)

	_register_spot_zone("HILLSIDE / RIDGE RUN", 0.0, -90.0, 66.0, 22.0)
	_add_ramp("Ridge kicker", Vector3(5.8, 0.52, 5.8), Vector3(-18.0, 0.26, -85.0), -0.17, dark_concrete)
	_add_rail(-9.0, -81.0, -101.0, 0.72, 0.04)
	_add_ledge(12.0, -91.0, 10.0, 0.52)
	_add_ramp("Ridge side bank", Vector3(5.0, 0.46, 5.0), Vector3(24.0, 0.23, -92.0), 0.16, accent)

	_register_spot_zone("HILLSIDE / FINISH S", 0.0, -115.0, 66.0, 18.0)
	_add_ramp("Last downhill bank", Vector3(5.8, 0.48, 5.8), Vector3(-10.0, 0.24, -112.0), -0.16, concrete)
	_add_rail(8.0, -108.0, -121.0, 0.66, 0.038)
	_add_ledge(20.0, -116.0, 8.0, 0.44)

func _register_spot_zone(zone_name: String, center_x: float, center_z: float, width: float, depth: float) -> void:
	var bounds := Rect2(Vector2(center_x - width * 0.5, center_z - depth * 0.5), Vector2(width, depth))
	spot_zones.append({"name": zone_name, "bounds": bounds})

func _add_ground_marking(node_name: String, size: Vector3, position_value: Vector3, material: Material) -> void:
	_add_visual_box(node_name, size, position_value, material)

func _add_route_arrow(position_value: Vector3, material: Material) -> void:
	_add_ground_marking("Route arrow stem", Vector3(0.14, 0.014, 1.1), position_value + Vector3(0.0, 0.012, 0.25), material)
	_add_ground_marking("Route arrow left", Vector3(0.14, 0.014, 0.64), position_value + Vector3(-0.22, 0.012, -0.12), material)
	_add_ground_marking("Route arrow right", Vector3(0.14, 0.014, 0.64), position_value + Vector3(0.22, 0.012, -0.12), material)

func _add_planter(position_value: Vector3, width: float = 2.2, depth: float = 1.8) -> void:
	_add_static_box("Concrete planter", Vector3(width, 0.50, depth), position_value + Vector3(0.0, 0.25, 0.0), dark_concrete)
	var foliage := _mat(Color("527a61"), 0.92)
	for i in range(5):
		var offset := Vector3((float(i) - 2.0) * width * 0.16, 0.68, sin(float(i) * 1.7) * depth * 0.16)
		var shrub := _add_sphere_visual("Planter shrub", 0.34, foliage, position_value + offset)
		shrub.scale = Vector3(1.0, 0.72, 0.86)

func _add_sphere_visual(node_name: String, radius: float, material: Material, position_value: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 8
	return _add_visual_mesh(node_name, mesh, material, position_value)

func _add_visual_mesh(node_name: String, mesh: Mesh, material: Material, position_value: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _add_traffic_cone(position_value: Vector3) -> void:
	var cone := CylinderMesh.new()
	cone.top_radius = 0.045
	cone.bottom_radius = 0.20
	cone.height = 0.48
	cone.radial_segments = 12
	_add_visual_mesh("Traffic cone", cone, accent, position_value + Vector3(0.0, 0.24, 0.0))
	var band := CylinderMesh.new()
	band.top_radius = 0.135
	band.bottom_radius = 0.145
	band.height = 0.065
	band.radial_segments = 12
	_add_visual_mesh("Cone reflector", band, _mat(Color("f4e8d1"), 0.45), position_value + Vector3(0.0, 0.31, 0.0))

func _add_pallet(position_value: Vector3) -> void:
	var imported := _add_kenney_visual(self, "pallet", "Imported wooden freight pallet",
		Vector3(1.45, 0.28, 0.72), position_value)
	if imported == null:
		for i in range(4):
			_add_visual_box("Pallet deck board", Vector3(1.45, 0.09, 0.18), position_value + Vector3(0.0, 0.17, -0.27 + float(i) * 0.18), wood)
		for x in [-0.48, 0.0, 0.48]:
			_add_visual_box("Pallet runner", Vector3(0.16, 0.16, 0.72), position_value + Vector3(x, 0.08, 0.0), rust)

func _add_barrel(position_value: Vector3, color: Color) -> void:
	var material := _mat(color, 0.58, 0.28)
	_add_cylinder("Industrial barrel", 0.34, 0.82, position_value + Vector3(0.0, 0.41, 0.0), material, 18, Vector3.ZERO, true)
	_add_cylinder("Barrel band", 0.36, 0.075, position_value + Vector3(0.0, 0.38, 0.0), metal, 18)

func _add_banner(position_value: Vector3, banner_color: Color, label_text: String) -> void:
	_add_cylinder("Banner pole", 0.045, 4.2, position_value + Vector3(0.0, 2.1, 0.0), metal, 10)
	var flag := _add_visual_box("Wind flag", Vector3(1.55, 0.82, 0.055), position_value + Vector3(0.82, 3.25, 0.0), _mat(banner_color, 0.82))
	flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wind_nodes.append({"node": flag, "base": flag.rotation, "phase": position_value.x * 0.13, "amplitude": 0.12})
	var sign := Label3D.new()
	sign.text = label_text
	sign.font_size = 24
	sign.pixel_size = 0.008
	sign.position = position_value + Vector3(0.82, 3.25, -0.04)
	sign.modulate = Color("fff2dc")
	add_child(sign)

func _add_course_sign(position_value: Vector3, title_text: String, color: Color = Color("fff0d8")) -> void:
	var post := _add_cylinder("Course sign post", 0.055, 2.1, position_value + Vector3(0.0, 1.05, 0.0), metal, 10)
	var plate := _add_visual_box("Course sign plate", Vector3(2.6, 0.72, 0.12), position_value + Vector3(0.0, 1.88, 0.0), accent)
	var label := Label3D.new()
	label.text = title_text
	label.font_size = 24
	label.pixel_size = 0.006
	label.position = position_value + Vector3(0.0, 1.85, -0.075)
	label.modulate = color
	add_child(label)

func _add_pulse_light(position_value: Vector3, light_color: Color, energy: float = 0.8) -> void:
	var light := OmniLight3D.new()
	light.position = position_value
	light.light_color = light_color
	light.light_energy = energy
	light.omni_range = 8.0
	light.shadow_enabled = false
	add_child(light)
	pulse_lights.append({"node": light, "base": energy, "phase": position_value.x * 0.11 + position_value.z * 0.07})

func _add_detail_label(node_name: String, text_value: String, position_value: Vector3, font_size: int = 24, color: Color = Color("fff0d8")) -> void:
	var label := Label3D.new()
	label.name = node_name
	label.text = text_value
	label.font_size = font_size
	label.pixel_size = 0.007
	label.position = position_value
	label.modulate = color
	add_child(label)
	themed_detail_count += 1

func _add_instanced_detail_boxes(node_name: String, size: Vector3, material: Material, positions: Array[Vector3]) -> void:
	if positions.is_empty():
		return
	var mesh := BoxMesh.new()
	mesh.size = size
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = positions.size()
	for index in range(positions.size()):
		multi.set_instance_transform(index, Transform3D(Basis.IDENTITY, positions[index]))
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multi
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	themed_detail_count += positions.size()

func _add_bobbing_prop(node: Node3D, amplitude: float, speed: float, phase: float) -> void:
	if not is_instance_valid(node):
		return
	bob_nodes.append({
		"node": node,
		"base_y": node.position.y,
		"amplitude": amplitude,
		"speed": speed,
		"phase": phase
	})
	themed_detail_count += 1

func _add_surfboard_rack(position_value: Vector3) -> void:
	_add_visual_box("Surfboard rack lower rail", Vector3(2.1, 0.12, 0.18), position_value + Vector3(0.0, 0.42, 0.0), wood)
	_add_visual_box("Surfboard rack upper rail", Vector3(2.1, 0.12, 0.18), position_value + Vector3(0.0, 1.22, 0.0), metal)
	for i in range(4):
		var board_color: Color = [Color("e6a56e"), Color("79b7b1"), Color("d8d1bd"), Color("c86f57")][i]
		var board := _add_visual_box("Surfboard display", Vector3(0.38, 1.78, 0.075), position_value + Vector3(-0.72 + float(i) * 0.48, 1.30, -0.10), _mat(board_color, 0.38))
		board.rotation.z = (float(i) - 1.5) * 0.055
	_add_detail_label("Surf shop sign", "BOARD RENTAL", position_value + Vector3(0.0, 2.45, -0.18), 20)
	themed_detail_count += 1

func _add_lifeguard_tower(position_value: Vector3) -> void:
	var timber := _mat(Color("c78e5c"), 0.78)
	var white := _mat(Color("e5ded0"), 0.55)
	var supports := [-0.82, 0.82]
	for side in supports:
		for depth in [-0.72, 0.72]:
			_add_visual_box("Lifeguard tower stilts", Vector3(0.11, 2.10, 0.11), position_value + Vector3(side, 1.05, depth), timber)
	_add_visual_box("Lifeguard tower deck", Vector3(2.05, 0.16, 1.9), position_value + Vector3(0.0, 2.08, 0.0), wood)
	_add_visual_box("Lifeguard cabin", Vector3(1.82, 1.35, 1.55), position_value + Vector3(0.0, 2.82, 0.0), white)
	_add_visual_box("Lifeguard front window", Vector3(1.38, 0.62, 0.045), position_value + Vector3(0.0, 2.96, -0.80), glass)
	_add_visual_box("Lifeguard roof", Vector3(2.18, 0.16, 1.88), position_value + Vector3(0.0, 3.58, 0.0), accent)
	_add_visual_box("Lifeguard ladder", Vector3(0.08, 2.1, 0.08), position_value + Vector3(0.92, 1.05, 0.0), metal)
	_add_detail_label("Lifeguard tower number", "RESCUE 02", position_value + Vector3(0.0, 2.78, -0.84), 17)
	themed_detail_count += 1

func _add_traffic_signal(position_value: Vector3, facing: float = 0.0) -> void:
	_add_cylinder("Traffic signal pole", 0.075, 4.6, position_value + Vector3(0.0, 2.3, 0.0), metal, 12)
	_add_visual_box("Traffic signal housing", Vector3(0.34, 0.92, 0.28), position_value + Vector3(0.0, 4.45, -0.12), dark_concrete, Vector3(0.0, facing, 0.0))
	for i in range(3):
		var lens_color: Color = [Color("e76d59"), Color("edbd62"), Color("75c49a")][i]
		var lens := _add_sphere_visual("Traffic signal lens", 0.105, _mat(lens_color, 0.25, 0.05), position_value + Vector3(0.0, 4.72 - float(i) * 0.27, -0.285))
		lens.scale = Vector3(1.0, 0.92, 0.45)
	_add_visual_box("Traffic signal arm", Vector3(1.15, 0.08, 0.08), position_value + Vector3(-0.48, 4.18, 0.0), metal)
	themed_detail_count += 1

func _add_forklift(position_value: Vector3) -> void:
	var safety_yellow := _mat(Color("d6a34f"), 0.60, 0.16)
	var rubber := _mat(Color("20272a"), 0.96)
	var glass_mat := _mat(Color(0.12, 0.27, 0.32, 0.86), 0.16, 0.32)
	_add_visual_box("Forklift chassis", Vector3(2.15, 0.62, 2.65), position_value + Vector3(0.0, 0.78, 0.0), safety_yellow)
	_add_visual_box("Forklift counterweight", Vector3(2.0, 0.82, 0.72), position_value + Vector3(0.0, 1.08, 0.82), dark_concrete)
	_add_visual_box("Forklift roof", Vector3(1.72, 0.14, 1.65), position_value + Vector3(0.0, 2.66, 0.38), safety_yellow)
	for x in [-0.78, 0.78]:
		for z in [-0.37, 1.10]:
			_add_visual_box("Forklift cabin support", Vector3(0.10, 1.55, 0.10), position_value + Vector3(x, 1.90, z), metal)
		_add_cylinder("Forklift tyre", 0.34, 0.22, position_value + Vector3(x, 0.38, -0.76), rubber, 14, Vector3(0.0, 0.0, PI * 0.5))
		_add_cylinder("Forklift tyre", 0.39, 0.22, position_value + Vector3(x, 0.42, 0.88), rubber, 14, Vector3(0.0, 0.0, PI * 0.5))
	_add_visual_box("Forklift front mast", Vector3(0.14, 2.55, 0.16), position_value + Vector3(0.0, 1.78, -1.22), metal)
	_add_visual_box("Forklift upper mast", Vector3(1.42, 0.12, 0.14), position_value + Vector3(0.0, 2.98, -1.22), metal)
	for x in [-0.56, 0.56]:
		_add_visual_box("Forklift tine", Vector3(0.15, 0.10, 1.35), position_value + Vector3(x, 0.24, -1.90), safety_yellow)
	_add_visual_box("Forklift windscreen", Vector3(1.35, 1.05, 0.045), position_value + Vector3(0.0, 2.03, -0.43), glass_mat)
	_add_detail_label("Forklift safety label", "FORKLIFT / 07", position_value + Vector3(0.0, 1.16, -1.35), 14)
	themed_detail_count += 1

func _add_wind_turbine(position_value: Vector3) -> void:
	_add_visual_box("Ridge turbine mast", Vector3(0.18, 7.2, 0.18), position_value + Vector3(0.0, 3.6, 0.0), metal)
	var rotor := Node3D.new()
	rotor.name = "Animated ridge turbine rotor"
	rotor.position = position_value + Vector3(0.0, 7.35, 0.0)
	add_child(rotor)
	var hub := MeshInstance3D.new()
	var hub_mesh := SphereMesh.new()
	hub_mesh.radius = 0.24
	hub_mesh.height = 0.48
	hub.mesh = hub_mesh
	hub.material_override = accent
	rotor.add_child(hub)
	for i in range(3):
		var blade := MeshInstance3D.new()
		var blade_mesh := BoxMesh.new()
		blade_mesh.size = Vector3(0.16, 2.35, 0.12)
		blade.mesh = blade_mesh
		blade.material_override = concrete
		var angle := TAU * float(i) / 3.0
		blade.position = Vector3(sin(angle) * 1.13, cos(angle) * 1.13, 0.0)
		blade.rotation.z = -angle
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rotor.add_child(blade)
	spin_nodes.append({"node": rotor, "speed": 0.62, "phase": position_value.z * 0.03})
	themed_detail_count += 1

func _build_ambient_setpieces() -> void:
	# High-contrast location-specific landmarks fill the negative space without
	# narrowing the ride corridors. Repeated micro-details are instanced to keep
	# draw-call growth modest on Android.
	match level_id:
		0:
			_add_lifeguard_tower(Vector3(46.8, 0.0, -70.0))
			_add_surfboard_rack(Vector3(-46.0, 0.0, -91.0))
			var buoy_material := _mat(Color("d9775e"), 0.34, 0.08)
			for i in range(4):
				var buoy := _add_sphere_visual("Ocean channel buoy", 0.34, buoy_material, Vector3(18.0 + float(i) * 16.0, 0.36, -143.0))
				_add_cylinder("Buoy stem", 0.045, 0.52, buoy.position + Vector3(0.0, 0.34, 0.0), metal, 10)
				_add_bobbing_prop(buoy, 0.10, 1.4, float(i) * 0.9)
			_add_instanced_detail_boxes("Promenade reflective studs", Vector3(0.18, 0.025, 0.09), metal, [
				Vector3(-34.0, 0.055, -126.6), Vector3(-26.0, 0.055, -126.6), Vector3(-18.0, 0.055, -126.6),
				Vector3(-10.0, 0.055, -126.6), Vector3(-2.0, 0.055, -126.6), Vector3(6.0, 0.055, -126.6),
				Vector3(14.0, 0.055, -126.6), Vector3(22.0, 0.055, -126.6), Vector3(30.0, 0.055, -126.6),
				Vector3(38.0, 0.055, -126.6)
			])
		1:
			_add_traffic_signal(Vector3(-18.0, 0.0, -18.0))
			_add_traffic_signal(Vector3(18.0, 0.0, -18.0), PI)
			_add_traffic_signal(Vector3(-18.0, 0.0, -88.0))
			_add_visual_box("City overhead utility cable", Vector3(84.0, 0.035, 0.035), Vector3(0.0, 8.2, -48.0), metal, Vector3(0.0, 0.0, 0.025))
			_add_visual_box("City overhead utility cable", Vector3(84.0, 0.035, 0.035), Vector3(0.0, 8.0, -108.0), metal, Vector3(0.0, 0.0, -0.018))
			_add_instanced_detail_boxes("City road studs", Vector3(0.16, 0.025, 0.12), _mat(Color("e8c47a"), 0.4, 0.12), [
				Vector3(-12.0, 0.055, -19.0), Vector3(-8.0, 0.055, -19.0), Vector3(-4.0, 0.055, -19.0),
				Vector3(4.0, 0.055, -19.0), Vector3(8.0, 0.055, -19.0), Vector3(12.0, 0.055, -19.0),
				Vector3(-12.0, 0.055, -90.0), Vector3(-8.0, 0.055, -90.0), Vector3(-4.0, 0.055, -90.0),
				Vector3(4.0, 0.055, -90.0), Vector3(8.0, 0.055, -90.0), Vector3(12.0, 0.055, -90.0)
			])
			_add_visual_box("Street newspaper vending machine", Vector3(0.72, 1.35, 0.58), Vector3(-32.0, 0.68, -35.0), accent)
			_add_visual_box("Street recycling bin", Vector3(0.86, 1.15, 0.72), Vector3(31.0, 0.58, -104.0), dark_concrete)
			_add_detail_label("Street crossing sign", "ONE WAY  /  SLOW", Vector3(30.0, 2.4, -18.0), 18)
			_add_pulse_light(Vector3(-18.0, 4.1, -18.3), Color("e66e5a"), 0.18)
			_add_pulse_light(Vector3(18.0, 4.1, -18.3), Color("72c49b"), 0.18)
		2:
			_add_forklift(Vector3(44.4, 0.0, -54.0))
			_add_pallet(Vector3(-45.0, 0.0, -44.0))
			_add_pallet(Vector3(-43.5, 0.0, -45.0))
			_add_barrel(Vector3(44.0, 0.0, -104.0), Color("bd6c43"))
			_add_visual_box("Dock warning edge", Vector3(8.0, 0.055, 0.22), Vector3(39.0, 0.95, -58.0), accent)
			_add_visual_box("Overhead cargo gantry beam", Vector3(73.0, 0.34, 0.40), Vector3(0.0, 10.5, -82.0), rust)
			for x in [-34.0, -22.0, -10.0, 10.0, 22.0, 34.0]:
				_add_visual_box("Cargo gantry hanger", Vector3(0.055, 2.8, 0.055), Vector3(x, 9.05, -82.0), metal)
			_add_detail_label("Freight gantry sign", "CRANE BAY  /  17", Vector3(-3.5, 10.8, -82.0), 19)
			# Count the stacked pallet cluster, marked loading zone and cargo gantry
			# as authored venue details in addition to the forklift and signage.
			themed_detail_count += 3
		3:
			var reflector_positions: Array[Vector3] = []
			for side in [-1.0, 1.0]:
				for i in range(16):
					var z := -10.0 - float(i) * 8.0
					reflector_positions.append(Vector3(side * 12.55, 0.12, z))
			_add_instanced_detail_boxes("Hillside road reflectors", Vector3(0.16, 0.12, 0.10), accent, reflector_positions)
			_add_wind_turbine(Vector3(-34.0, 0.0, -68.0))
			_add_wind_turbine(Vector3(34.0, 0.0, -120.0))
			_add_detail_label("Hillside warning board", "DOWNHILL  /  KEEP LEFT", Vector3(-16.5, 2.3, -16.0), 20, Color("f4d6a5"))
			_add_planter(Vector3(23.0, 0.0, -35.0), 2.8, 2.3)

func _build_route_details() -> void:
	# Repeated route marks, spectator furniture and small props make the spaces
	# read as places, while staying outside the actual landing corridors.
	for z in [-8.0, -34.0, -61.0, -90.0, -115.0]:
		_add_route_arrow(Vector3(0.0, 0.0, z + 5.4), accent)
	match level_id:
		0:
			for x in [-43.0, 43.0]:
				for z in [-12.0, -45.0, -78.0, -111.0]:
					_add_bench(Vector3(x, 0.0, z))
			_add_planter(Vector3(-39.0, 0.0, -61.0), 2.4, 2.0)
			_add_planter(Vector3(39.0, 0.0, -61.0), 2.4, 2.0)
			_add_banner(Vector3(-46.0, 0.0, -23.0), Color("e7a66b"), "COAST")
			_add_banner(Vector3(46.0, 0.0, -88.0), Color("5d9aab"), "PUSH")
			_add_course_sign(Vector3(34.0, 0.0, -5.0), "OCEAN PARK")
		1:
			for x in [-45.0, 45.0]:
				for z in [-12.0, -48.0, -84.0, -120.0]:
					_add_lamp(Vector3(x, 0.0, z))
			for z in [-24.0, -52.0, -80.0, -108.0]:
				_add_ground_marking("Road lane dash", Vector3(0.12, 0.012, 2.1), Vector3(0.0, 0.015, z), accent)
			_add_planter(Vector3(-31.0, 0.0, -66.0), 2.6, 2.0)
			_add_planter(Vector3(31.0, 0.0, -95.0), 2.6, 2.0)
			_add_course_sign(Vector3(-32.0, 0.0, -4.0), "STREET / 04")
			_add_pulse_light(Vector3(-24.0, 4.0, -18.0), Color("e36c58"), 0.45)
			_add_pulse_light(Vector3(24.0, 4.0, -76.0), Color("6dc4a8"), 0.45)
		2:
			for x in [-46.0, 46.0]:
				for z in [-12.0, -48.0, -84.0, -120.0]:
					_add_lamp(Vector3(x, 0.0, z))
			for p in [Vector3(-23.0, 0.0, -17.0), Vector3(24.0, 0.0, -47.0), Vector3(-24.0, 0.0, -77.0), Vector3(24.0, 0.0, -111.0)]:
				_add_pallet(p)
				_add_traffic_cone(p + Vector3(1.3, 0.0, 0.5))
			_add_barrel(Vector3(-35.0, 0.0, -59.0), Color("b96d42"))
			_add_barrel(Vector3(35.0, 0.0, -93.0), Color("6a8790"))
			_add_banner(Vector3(-46.0, 0.0, -25.0), Color("d49a55"), "FREIGHT")
			_add_course_sign(Vector3(32.0, 0.0, -5.0), "DOCK 17")
			_add_pulse_light(Vector3(44.0, 10.0, -82.0), Color("e9a74e"), 1.1)
		3:
			for side in [-1.0, 1.0]:
				for i in range(9):
					var z := -10.0 - float(i) * 15.0
					_add_guardrail(side * 13.2, z, 10.0)
					if i % 2 == 0:
						_add_pine(Vector3(side * (20.0 + float(i % 3)), 0.0, z - 2.0))
			_add_course_sign(Vector3(-18.0, 0.0, -5.0), "RIDGE RUN")
			_add_course_sign(Vector3(18.0, 0.0, -112.0), "FINISH")
			_add_banner(Vector3(-25.0, 0.0, -48.0), Color("83a9a7"), "DOWNHILL")
			_add_pulse_light(Vector3(0.0, 4.5, -65.0), Color("f2c17b"), 0.35)

func get_level_diagnostics() -> Dictionary:
	return {
		"name": level_name,
		"kenney_visuals": imported_kenney_visuals,
		"functional_ramps": functional_ramp_count,
		"signature_assets": signature_asset_count,
		"sections": spot_zones.size(),
		"course_lines": course_lines.size(),
		"course_line_names": course_lines.map(func(line: Dictionary) -> String: return str(line.get("name", ""))),
		"rails": rail_records.size(),
		"mesh_details": find_children("*", "MeshInstance3D", true, false).size(),
		"wind_nodes": wind_nodes.size(),
		"pulse_lights": pulse_lights.size(),
		"themed_details": themed_detail_count,
		"animated_setpieces": bob_nodes.size() + spin_nodes.size(),
		"spectators": spectator_count,
		"culture_props": culture_prop_count,
		"has_finish_gate": get_node_or_null("Finish arch top") != null
	}



func _build_coastline() -> void:
	# Ocean, promenade and low spectator furniture frame the skate course.
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_surface.gdshader") as Shader
	var water := MeshInstance3D.new()
	water.name = "Animated ocean surface"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(72.0, 34.0)
	water.mesh = water_mesh
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = water_mat
	water.position = Vector3(43.0, -0.035, -145.0)
	add_child(water)
	_add_visual_box("Ocean seawall", Vector3(72.0, 0.92, 0.72), Vector3(43.0, 0.42, -127.4), concrete)
	_add_visual_box("Promenade coping", Vector3(72.0, 0.12, 0.90), Vector3(43.0, 0.94, -127.4), metal)
	for i in range(11):
		var x := -44.0 + float(i) * 8.8
		_add_palm(Vector3(x, 0.0, -124.0 - float(i % 2) * 2.4))
	_add_bench(Vector3(-43.0, 0.0, -25.0))
	_add_bench(Vector3(43.0, 0.0, -25.0))
	_add_bench(Vector3(-43.0, 0.0, -99.0))
	_add_bench(Vector3(43.0, 0.0, -99.0))
	_add_lamp(Vector3(-47.0, 0.0, -58.0))
	_add_lamp(Vector3(47.0, 0.0, -58.0))
	_add_lamp(Vector3(-47.0, 0.0, -114.0))
	_add_lamp(Vector3(47.0, 0.0, -114.0))
	_add_course_sign(Vector3(-38.0, 0.0, -6.0), "COASTLINE PLAZA")
	_add_pulse_light(Vector3(43.0, 1.2, -140.0), Color("67b7ce"), 0.32)

func _build_city() -> void:
	# Taller street walls, varied shopfronts, balconies and warm lit windows
	# turn the course into a street spot rather than a row of grey blocks.
	for side in [-1.0, 1.0]:
		for i in range(4):
			var z := -18.0 - float(i) * 34.0
			var height := 13.0 + float((i + int(side)) % 3) * 2.8
			var position_value := Vector3(side * 43.0, 0.0, z)
			_add_building(position_value, Vector3(11.0, height, 24.0), i + int(side))
			if i % 2 == 0:
				_add_shopfront(position_value + Vector3(-side * 0.2, 0.0, -12.2), side)
			else:
				_add_fire_escape(position_value + Vector3(-side * 5.6, 0.0, -1.0))
	for x in [-31.0, 31.0]:
		for z in [-17.0, -54.0, -91.0, -122.0]:
			_add_lamp(Vector3(x, 0.0, z))
	_add_bus_shelter(Vector3(-30.0, 0.0, -118.0))
	_add_bench(Vector3(30.0, 0.0, -118.0))
	_add_bollard(Vector3(-27.0, 0.0, -137.0))
	_add_bollard(Vector3(27.0, 0.0, -137.0))
	_add_course_sign(Vector3(32.0, 0.0, -5.0), "CITY STREET")
	_add_pulse_light(Vector3(-23.0, 3.2, -18.0), Color("de6b59"), 0.42)
	_add_pulse_light(Vector3(23.0, 3.2, -76.0), Color("62c4a3"), 0.42)

func _build_freight_yard() -> void:
	# Containers form an industrial canyon but leave a wide central route.
	var container_colors := [Color("a65342"), Color("536d7a"), Color("7d805f"), Color("5d6f63"), Color("a27a4c")]
	for i in range(6):
		var z := -14.0 - float(i) * 24.0
		_add_container(Vector3(-39.0, 0.0, z), container_colors[i % container_colors.size()], 2.7)
		if i % 2 == 0:
			_add_container(Vector3(39.0, 0.0, z - 10.0), container_colors[(i + 2) % container_colors.size()], 2.7)
	_add_warehouse(Vector3(42.0, 0.0, -143.0))
	_add_crane(Vector3(-46.0, 0.0, -82.0))
	for x in [-31.0, 31.0]:
		_add_lamp(Vector3(x, 0.0, -14.0))
		_add_lamp(Vector3(x, 0.0, -110.0))
	_add_container(Vector3(25.0, 0.0, -139.0), Color("69715e"), 1.9)
	_add_course_sign(Vector3(-29.0, 0.0, -5.0), "FREIGHT YARD")
	_add_pulse_light(Vector3(-46.0, 11.0, -82.0), Color("e6a547"), 1.0)

func _build_hillside() -> void:
	# A broad downhill road with shoulder texture, lane paint and a rocky ridge.
	_add_visual_box("Hillside asphalt ribbon", Vector3(27.0, 0.13, 172.0), Vector3(0.0, -0.02, -60.0), asphalt)
	_add_ground_marking("Road centre line left", Vector3(0.10, 0.018, 172.0), Vector3(-0.18, 0.052, -60.0), accent)
	for z in range(12, -145, -12):
		_add_ground_marking("Road centre dash", Vector3(0.24, 0.020, 3.6), Vector3(0.0, 0.055, float(z)), _mat(Color("eee2c7"), 0.86))
		_add_ground_marking("Road edge stripe west", Vector3(0.12, 0.018, 4.0), Vector3(-11.9, 0.055, float(z) - 3.0), accent)
		_add_ground_marking("Road edge stripe east", Vector3(0.12, 0.018, 4.0), Vector3(11.9, 0.055, float(z) - 3.0), accent)
	_add_rock_face(Vector3(-25.0, 0.0, -64.0), 74.0)
	_add_rock_face(Vector3(25.0, 0.0, -112.0), 52.0)
	for side in [-1.0, 1.0]:
		for i in range(9):
			var z := -12.0 - float(i) * 15.0
			_add_guardrail(side * 13.4, z, 11.0)
			if i % 2 == 0:
				_add_pine(Vector3(side * (20.0 + float(i % 3) * 1.6), 0.0, z - 3.0))
	_add_lamp(Vector3(-11.5, 0.0, -45.0))
	_add_lamp(Vector3(11.5, 0.0, -101.0))
	_add_course_sign(Vector3(-17.0, 0.0, -7.0), "HILLSIDE RUN")
	_add_visual_box("Downhill distance marker", Vector3(0.20, 2.2, 0.20), Vector3(-10.4, 1.1, -24.0), accent)
	_add_visual_box("Ridgeline distance marker", Vector3(0.20, 2.2, 0.20), Vector3(10.4, 1.1, -116.0), accent)

func _add_palm(position_value: Vector3) -> void:
	_add_cylinder("Palm trunk", 0.22, 4.0, position_value + Vector3(0, 2.0, 0), wood, 12, Vector3(0, 0, -0.07))
	for i in range(7):
		var angle := TAU * float(i) / 7.0
		var leaf := _add_visual_box("Palm frond", Vector3(0.18, 0.10, 2.2), position_value + Vector3(cos(angle) * 0.75, 3.95, sin(angle) * 0.75), _mat(Color("477b62"), 0.88), Vector3(0.25, -angle, -0.2))
		leaf.scale = Vector3(1, 1, 1)
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wind_nodes.append({"node": leaf, "base": leaf.rotation, "phase": angle, "amplitude": 0.045})

func _add_pine(position_value: Vector3) -> void:
	_add_cylinder("Pine trunk", 0.16, 2.7, position_value + Vector3(0, 1.35, 0), wood, 10)
	for i in range(3):
		var crown := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.0
		mesh.bottom_radius = 1.0 - i * 0.20
		mesh.height = 1.65
		mesh.radial_segments = 7
		crown.mesh = mesh
		crown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		crown.material_override = _mat(Color("416657"), 0.92)
		crown.position = position_value + Vector3(0, 2.0 + i * 0.72, 0)
		add_child(crown)
		wind_nodes.append({"node": crown, "base": crown.rotation, "phase": float(i) * 0.7, "amplitude": 0.018})

func _add_bench(position_value: Vector3) -> void:
	_add_visual_box("Bench seat", Vector3(1.8, 0.12, 0.48), position_value + Vector3(0, 0.52, 0), wood)
	_add_visual_box("Bench back", Vector3(1.8, 0.62, 0.10), position_value + Vector3(0, 0.84, 0.20), wood)
	for x in [-0.66, 0.66]:
		_add_visual_box("Bench leg", Vector3(0.10, 0.5, 0.10), position_value + Vector3(x, 0.25, 0), metal)

func _add_lamp(position_value: Vector3) -> void:
	_add_cylinder("Street lamp post", 0.08, 5.3, position_value + Vector3(0, 2.65, 0), metal, 12)
	_add_visual_box("Lamp arm", Vector3(0.95, 0.09, 0.09), position_value + Vector3(0.4, 5.18, 0), metal)
	var glow := OmniLight3D.new()
	glow.position = position_value + Vector3(0.8, 5.0, 0)
	glow.light_color = Color("f3d9a8")
	glow.light_energy = 0.65
	glow.omni_range = 9.0
	glow.shadow_enabled = false
	add_child(glow)
	_add_visual_box("Lamp head", Vector3(0.34, 0.14, 0.32), position_value + Vector3(0.8, 5.0, 0), _mat(Color("f7dfaa"), 0.32, 0.1))


func _add_bollard(position_value: Vector3) -> void:
	_add_cylinder("Plaza bollard", 0.13, 0.78, position_value + Vector3(0.0, 0.39, 0.0), metal, 16, Vector3.ZERO, true)
	_add_visual_box("Bollard reflector", Vector3(0.27, 0.07, 0.27), position_value + Vector3(0.0, 0.57, 0.0), accent)

func _process(delta: float) -> void:
	wind_clock += delta
	light_clock += delta
	for item in wind_nodes:
		var node := item.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var base: Vector3 = item.get("base", Vector3.ZERO)
		var phase: float = float(item.get("phase", 0.0))
		var amplitude: float = float(item.get("amplitude", 0.03))
		var gust := sin(wind_clock * 1.55 + phase) * amplitude
		node.rotation = Vector3(base.x + gust * 0.45, base.y + sin(wind_clock * 0.86 + phase) * amplitude * 0.25, base.z + gust)
	for item in pulse_lights:
		var light := item.get("node") as OmniLight3D
		if not is_instance_valid(light):
			continue
		var base_energy := float(item.get("base", 0.5))
		var phase := float(item.get("phase", 0.0))
		light.light_energy = base_energy * (0.88 + 0.12 * sin(light_clock * 2.8 + phase))
	for item in bob_nodes:
		var node := item.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var base_y := float(item.get("base_y", node.position.y))
		var amplitude := float(item.get("amplitude", 0.08))
		var speed := float(item.get("speed", 1.0))
		var phase := float(item.get("phase", 0.0))
		node.position.y = base_y + sin(wind_clock * speed + phase) * amplitude
	for item in spin_nodes:
		var node := item.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var speed := float(item.get("speed", 0.5))
		var phase := float(item.get("phase", 0.0))
		node.rotation.z = fposmod(wind_clock * speed + phase, TAU)

func _add_low_wall(x: float, z: float, length: float) -> void:
	_add_static_box("Perimeter wall", Vector3(0.32, 1.0, length), Vector3(x, 0.5, z), dark_concrete)

func _add_building(position_value: Vector3, size: Vector3, variant: int) -> void:
	var facade_colors := [Color("6b777c"), Color("8a7d70"), Color("596873"), Color("918779")]
	var wall := _mat(facade_colors[posmod(variant, facade_colors.size())], 0.86)
	_add_visual_box("Downtown building", size, position_value + Vector3(0, size.y * 0.5, 0), wall)
	var floors := int(size.y / 2.4)
	for floor_index in range(floors):
		for column in range(4):
			var window_material := glass if (floor_index + column + variant) % 4 != 0 else _mat(Color("edc28a"), 0.30, 0.10)
			var x := -size.x * 0.36 + float(column) * size.x * 0.24
			var y := 1.45 + float(floor_index) * 2.35
			_add_visual_box("Facade window", Vector3(1.05, 1.20, 0.05), position_value + Vector3(x, y, -size.z * 0.5 - 0.04), window_material)
			_add_visual_box("Window sill", Vector3(1.18, 0.08, 0.14), position_value + Vector3(x, y - 0.66, -size.z * 0.5 - 0.07), metal)
		if floor_index > 0 and floor_index % 2 == 0:
			_add_visual_box("Facade belt course", Vector3(size.x + 0.12, 0.12, size.z + 0.12), position_value + Vector3(0.0, 0.86 + float(floor_index) * 2.35, 0.0), dark_concrete)
	for column in range(3):
		_add_visual_box("Ground floor shop glass", Vector3(2.2, 2.1, 0.06), position_value + Vector3(-3.2 + float(column) * 3.2, 1.20, -size.z * 0.5 - 0.06), glass)
	_add_visual_box("Entrance canopy", Vector3(size.x * 0.86, 0.16, 1.45), position_value + Vector3(0.0, 3.15, -size.z * 0.5 - 0.62), accent)
	for x in [-size.x * 0.42, size.x * 0.42]:
		_add_visual_box("Facade drain pipe", Vector3(0.08, size.y, 0.08), position_value + Vector3(x, size.y * 0.5, -size.z * 0.5 - 0.10), metal)

func _add_shopfront(position_value: Vector3, side: float) -> void:
	var awning_color := _mat(Color("b96e55") if side < 0.0 else Color("d5a861"), 0.78)
	_add_visual_box("Shop fascia", Vector3(7.2, 0.48, 0.34), position_value + Vector3(0.0, 3.0, 0.0), dark_concrete)
	_add_visual_box("Shop awning", Vector3(7.5, 0.20, 1.65), position_value + Vector3(0.0, 2.45, -0.52), awning_color, Vector3(-0.07, 0.0, 0.0))
	for x in [-2.3, 0.0, 2.3]:
		_add_visual_box("Shop window mullion", Vector3(0.07, 1.8, 0.08), position_value + Vector3(x, 1.35, -0.10), metal)
	_add_visual_box("Shop door", Vector3(0.82, 2.1, 0.08), position_value + Vector3(2.9, 1.05, -0.11), glass)
	var label := Label3D.new()
	label.text = "BOARD SHOP" if side < 0.0 else "COFFEE / GO"
	label.font_size = 25
	label.pixel_size = 0.007
	label.position = position_value + Vector3(0.0, 3.06, -0.20)
	label.modulate = Color("fff0d8")
	add_child(label)

func _add_fire_escape(position_value: Vector3) -> void:
	for floor_index in range(3):
		var y := 2.8 + float(floor_index) * 3.1
		_add_visual_box("Fire escape landing", Vector3(3.4, 0.12, 1.0), position_value + Vector3(0.0, y, 0.0), metal)
		_add_visual_box("Fire escape rail", Vector3(3.4, 0.08, 0.08), position_value + Vector3(0.0, y + 0.52, -0.45), rust)
		for side in [-1.0, 1.0]:
			_add_visual_box("Fire escape post", Vector3(0.08, 1.0, 0.08), position_value + Vector3(side * 1.6, y + 0.45, -0.45), metal)
	_add_visual_box("Fire escape ladder", Vector3(0.08, 8.0, 0.08), position_value + Vector3(-1.85, 4.0, -0.52), metal)

func _add_stair_set(position_value: Vector3, count: int, step_height: float, step_depth: float, side: float) -> void:
	for i in range(count):
		var height := (i + 1) * step_height
		var z := position_value.z - i * step_depth
		var step_body := _add_static_box("Concrete stair", Vector3(3.0, height, step_depth + 0.025), Vector3(position_value.x, height * 0.5, z), concrete)
		var primitive_mesh := step_body.get_node_or_null("MeshInstance3D") as MeshInstance3D
		if primitive_mesh != null:
			primitive_mesh.visible = false
	var stair_size := Vector3(3.0, count * step_height, count * step_depth)
	var stair_center := Vector3(position_value.x, 0.0, position_value.z - (count - 1) * step_depth * 0.5)
	var imported_steps := _add_kenney_visual(self, "steps", "Imported modular stair set", stair_size, stair_center)
	if imported_steps == null:
		for i in range(count):
			var height := (i + 1) * step_height
			var z := position_value.z - i * step_depth
			_add_visual_box("Fallback visible stair", Vector3(3.0, height, step_depth + 0.025), Vector3(position_value.x, height * 0.5, z), concrete)
	_add_rail(position_value.x + side * 1.85, position_value.z + 0.2, position_value.z - count * step_depth, 0.65 + count * step_height * 0.50, 0.04)

func _add_bus_shelter(position_value: Vector3) -> void:
	_add_visual_box("Shelter roof", Vector3(3.6, 0.16, 2.2), position_value + Vector3(0, 2.35, 0), dark_concrete)
	for x in [-1.65, 1.65]:
		for z in [-0.95, 0.95]:
			_add_visual_box("Shelter post", Vector3(0.09, 2.3, 0.09), position_value + Vector3(x, 1.15, z), metal)
	_add_visual_box("Shelter glass", Vector3(3.15, 1.7, 0.035), position_value + Vector3(0, 1.25, 0.95), glass)

func _add_container(position_value: Vector3, color: Color, height: float) -> void:
	var container_material := _mat(color, 0.62, 0.28)
	_add_static_box("Freight container", Vector3(5.3, height, 12.0), position_value + Vector3(0, height * 0.5, 0), container_material)
	for x in range(-2, 3):
		_add_visual_box("Container rib", Vector3(0.055, height - 0.12, 11.7), position_value + Vector3(x * 1.0, height * 0.5, 0), metal)
	_add_visual_box("Container top rail", Vector3(5.4, 0.07, 12.1), position_value + Vector3(0, height + 0.04, 0), metal)

func _add_warehouse(position_value: Vector3) -> void:
	_add_visual_box("Warehouse", Vector3(22, 9, 12), position_value + Vector3(0, 4.5, 0), _mat(Color("566268"), 0.86))
	_add_visual_box("Warehouse shutter", Vector3(5.4, 4.7, 0.12), position_value + Vector3(0, 2.45, -6.08), metal)
	for i in range(8):
		_add_visual_box("Warehouse roof rib", Vector3(0.12, 9.1, 12.2), position_value + Vector3(-10.0 + i * 2.85, 4.5, 0), rust)

func _add_crane(position_value: Vector3) -> void:
	_add_visual_box("Crane tower", Vector3(0.35, 12, 0.35), position_value + Vector3(0, 6, 0), accent)
	_add_visual_box("Crane boom", Vector3(11, 0.30, 0.32), position_value + Vector3(-4.8, 11.5, 0), accent)
	_add_visual_box("Crane support", Vector3(0.26, 7, 0.26), position_value + Vector3(-9.8, 8.0, 0), accent)
	_add_cylinder("Crane cable", 0.025, 3.3, position_value + Vector3(-6.5, 9.8, 0), metal, 8)

func _add_guardrail(x: float, z: float, length: float) -> void:
	_add_visual_box("Hillside guardrail", Vector3(0.11, 0.12, length), Vector3(x, 0.9, z), metal)
	for i in range(5):
		_add_visual_box("Guardrail upright", Vector3(0.10, 0.9, 0.10), Vector3(x, 0.45, z - length * 0.5 + i * length * 0.25), metal)

func _add_rock_face(position_value: Vector3, length: float) -> void:
	var rock := _mat(Color("74746e"), 1.0)
	for i in range(10):
		var size := Vector3(1.5 + (i % 3) * 0.5, 2.0 + (i % 4) * 0.6, 2.8)
		var x := position_value.x + (float(i) - 4.5) * 1.5
		_add_visual_box("Rock embankment", size, Vector3(x, size.y * 0.5, position_value.z - fmod(float(i) * 4.3, length)), rock, Vector3(0, 0, float(i % 3) * 0.10))

func _build_finish_gate() -> void:
	_add_visual_box("Finish arch top", Vector3(13.0, 0.42, 0.46), Vector3(0, 4.55, finish_z), accent)
	_add_visual_box("Finish arch left", Vector3(0.42, 4.6, 0.46), Vector3(-6.2, 2.25, finish_z), accent)
	_add_visual_box("Finish arch right", Vector3(0.42, 4.6, 0.46), Vector3(6.2, 2.25, finish_z), accent)
	_add_visual_box("Finish arch foot west", Vector3(1.1, 0.24, 1.0), Vector3(-6.2, 0.12, finish_z), dark_concrete)
	_add_visual_box("Finish arch foot east", Vector3(1.1, 0.24, 1.0), Vector3(6.2, 0.12, finish_z), dark_concrete)
	var sign := Label3D.new()
	sign.text = level_name + "  /  FINISH"
	sign.font_size = 42
	sign.pixel_size = 0.008
	sign.position = Vector3(0, 3.86, finish_z - 0.27)
	sign.modulate = Color("fff0d8")
	add_child(sign)
	_add_pulse_light(Vector3(-5.7, 3.9, finish_z - 0.4), Color("75dbc3"), 0.50)
	_add_pulse_light(Vector3(5.7, 3.9, finish_z - 0.4), Color("f2be77"), 0.50)

func _ready() -> void:
	# A subtle skyline silhouette provides depth without expensive distant geometry.
	for i in range(9):
		var width := 3.4 + fmod(float(i) * 1.47, 2.8)
		var height := 7.0 + fmod(float(i) * 3.15, 10.0)
		var x := -18.0 + i * 4.5
		_add_visual_box("Far skyline", Vector3(width, height, 3.0), Vector3(x, height * 0.5 - 0.1, -146), _mat(Color("46545a"), 0.92))

func _build_neon_landmarks() -> void:
	var shader := load("res://shaders/neon_sign.gdshader") as Shader
	if shader == null:
		return
	var sign := MeshInstance3D.new()
	sign.name = "NEON PUSH spot marker"
	var panel_mesh := BoxMesh.new()
	panel_mesh.size = Vector3(8.4, 0.24, 0.10)
	sign.mesh = panel_mesh
	var material := ShaderMaterial.new()
	material.shader = shader
	var accent_color: Color = [Color("34e2c7"), Color("ff557f"), Color("ffb35c"), Color("8db8ff")][level_id]
	material.set_shader_parameter("base_color", Color(0.025, 0.04, 0.055, 1.0))
	material.set_shader_parameter("glow_color", accent_color)
	material.set_shader_parameter("emission_energy", 3.6)
	material.set_shader_parameter("pulse_speed", 2.15 + float(level_id) * 0.23)
	sign.material_override = material
	sign.position = Vector3(0.0, 5.4, finish_z + 5.5)
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sign)

func _build_wet_asphalt_patches() -> void:
	var shader := load("res://shaders/wet_asphalt.gdshader") as Shader
	if shader == null:
		return
	var patch_positions := [
		Vector3(-8.4, -0.012, -17.0),
		Vector3(7.2, -0.011, -54.0),
		Vector3(-3.6, -0.010, -96.0)
	]
	for index in range(patch_positions.size()):
		var patch := MeshInstance3D.new()
		patch.name = "Wet asphalt reflection patch %02d" % index
		var plane := PlaneMesh.new()
		plane.size = Vector2(8.6, 4.8)
		patch.mesh = plane
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("wetness", 0.96)
		material.set_shader_parameter("puddle_scale", 6.2)
		material.set_shader_parameter("ripple_speed", 0.72)
		patch.material_override = material
		patch.position = patch_positions[index]
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)



func _add_panorama_box(node_name: String, size: Vector3, position_value: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance

func _build_panorama() -> void:
	# District-specific skyline layers make the level read as a location, not a grey test plane.
	var skyline_material := _mat([Color("33434d"), Color("293640"), Color("343b3d"), Color("43505a")][level_id], 0.96)
	var lit_windows := _mat([Color("e9b47b"), Color("eaa0a0"), Color("efba78"), Color("d7d8b3")][level_id], 0.48)
	lit_windows.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit_windows.emission_enabled = true
	lit_windows.emission = lit_windows.albedo_color
	lit_windows.emission_energy_multiplier = 0.42
	var far_material := _mat(Color("56616a"), 1.0)
	for side in [-1.0, 1.0]:
		var side_value: float = float(side)
		for index in range(8):
			var z := -10.0 - float(index) * 18.0
			var width := 7.0 + float(index % 3) * 2.0
			var height := 9.0 + float((index * 7 + level_id * 5) % 13)
			var depth := 5.0 + float(index % 2) * 2.0
			var x: float = side_value * (61.0 + float(index % 2) * 5.0)
			_add_panorama_box("District backdrop building %02d" % index, Vector3(width, height, depth), Vector3(x, height * 0.5 - 0.05, z), skyline_material)
			panorama_building_count += 1
			var face_x: float = x - side_value * (width * 0.5 + 0.025)
			for floor_index in range(2, mini(5, int(height / 3.2))):
				var window_z := z
				_add_panorama_box("Backdrop lit window", Vector3(0.055, 0.20, depth * 0.58), Vector3(face_x, float(floor_index) * 2.5, window_z), lit_windows)
	for index in range(15):
		var x := -92.0 + float(index) * 13.0
		var height := 12.0 + float((index * 11 + level_id * 3) % 18)
		_add_panorama_box("Far skyline silhouette", Vector3(9.0, height, 4.0), Vector3(x, height * 0.5 - 0.2, -174.0), far_material)
		panorama_skyline_count += 1
	match level_id:
		0:
			var water := MeshInstance3D.new()
			water.name = "Coastal ocean panorama"
			var water_mesh := PlaneMesh.new()
			water_mesh.size = Vector2(125.0, 190.0)
			water.mesh = water_mesh
			water.position = Vector3(-126.0, -0.045, -64.0)
			water.material_override = _mat(Color("315b68"), 0.26, 0.42)
			water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(water)
			for index in range(7):
				_add_panorama_box("Coastal pier silhouette", Vector3(0.16, 4.0 + float(index % 3), 0.16), Vector3(-82.0 - float(index) * 5.0, 2.0, -20.0 - float(index) * 20.0), wood)
		1:
			for index in range(5):
				_add_panorama_box("City rooftop water tank", Vector3(2.5, 1.4, 2.5), Vector3(66.0 + float(index % 2) * 7.0, 12.0 + float(index % 3), -26.0 - float(index) * 27.0), metal)
		2:
			for index in range(5):
				var container_color := _mat([Color("a95b43"), Color("455d68"), Color("b37b45")][index % 3], 0.9)
				_add_panorama_box("Distant freight container", Vector3(8.0, 2.8, 5.0), Vector3(-70.0 + float(index % 2) * 12.0, 1.4, -31.0 - float(index) * 27.0), container_color)
		3:
			var mountain_material := _mat(Color("65776e"), 1.0)
			for index in range(6):
				var mountain := MeshInstance3D.new()
				mountain.name = "Distant ridge peak"
				var peak_mesh := CylinderMesh.new()
				peak_mesh.top_radius = 0.15
				peak_mesh.bottom_radius = 16.0 + float(index % 3) * 4.0
				peak_mesh.height = 25.0 + float(index % 2) * 9.0
				peak_mesh.radial_segments = 7
				mountain.mesh = peak_mesh
				mountain.material_override = mountain_material
				mountain.position = Vector3(-94.0 + float(index) * 36.0, peak_mesh.height * 0.5 - 1.0, -118.0 - float(index % 2) * 24.0)
				mountain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(mountain)

func _build_stair_features() -> void:
	match level_id:
		0: _add_access_stair_set("Boardwalk access stairs", -38.0, -42.0, 5.0, 8, 0.16, 0.43)
		1: _add_access_stair_set("Metro access stairs", 38.0, -48.0, 5.0, 9, 0.17, 0.42)
		2: _add_access_stair_set("Freight loading stairs", -38.0, -63.0, 5.2, 8, 0.19, 0.45)
		3: _add_access_stair_set("Ridge overlook stairs", 36.0, -78.0, 5.0, 10, 0.16, 0.46)

func _add_access_stair_set(set_name: String, center_x: float, entry_z: float, width: float, step_count: int, step_height: float, tread_depth: float) -> void:
	var stair_root := Node3D.new()
	stair_root.name = set_name
	stair_root.position = Vector3(center_x, 0.0, 0.0)
	stair_root.set_meta("step_count", step_count)
	add_child(stair_root)
	for index in range(step_count):
		var rise := float(index + 1) * step_height
		var step := StaticBody3D.new()
		step.name = "Step %02d" % (index + 1)
		step.position = Vector3(0.0, rise * 0.5, entry_z - (float(index) + 0.5) * tread_depth)
		step.collision_layer = 1
		step.collision_mask = 1
		stair_root.add_child(step)
		var step_mesh := BoxMesh.new()
		step_mesh.size = Vector3(width, rise, tread_depth + 0.025)
		var visual := MeshInstance3D.new()
		visual.name = "Concrete tread"
		visual.mesh = step_mesh
		visual.material_override = concrete
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		step.add_child(visual)
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = step_mesh.size
		shape.shape = box
		step.add_child(shape)
		var nosing := MeshInstance3D.new()
		var nosing_mesh := BoxMesh.new()
		nosing_mesh.size = Vector3(width + 0.04, 0.035, 0.055)
		nosing.mesh = nosing_mesh
		nosing.material_override = metal
		nosing.position = Vector3(0.0, rise * 0.5 + 0.018, -tread_depth * 0.5)
		nosing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		step.add_child(nosing)
	var total_depth := float(step_count) * tread_depth
	var total_rise := float(step_count) * step_height
	var landing := StaticBody3D.new()
	landing.name = "Upper landing"
	landing.position = Vector3(0.0, total_rise + 0.10, entry_z - total_depth - 0.52)
	landing.collision_layer = 1
	landing.collision_mask = 1
	stair_root.add_child(landing)
	var landing_mesh := BoxMesh.new()
	landing_mesh.size = Vector3(width, 0.20, 1.05)
	var landing_visual := MeshInstance3D.new()
	landing_visual.mesh = landing_mesh
	landing_visual.material_override = dark_concrete
	landing.add_child(landing_visual)
	var landing_shape := CollisionShape3D.new()
	var landing_box := BoxShape3D.new()
	landing_box.size = landing_mesh.size
	landing_shape.shape = landing_box
	landing.add_child(landing_shape)
	var rail_length := sqrt(total_depth * total_depth + total_rise * total_rise)
	var rail_angle := -atan2(total_rise, total_depth)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.085, 0.085, rail_length)
		rail.mesh = rail_mesh
		rail.material_override = metal
		rail.position = Vector3(side * (width * 0.5 + 0.18), total_rise * 0.5 + 0.84, entry_z - total_depth * 0.5)
		rail.rotation.x = rail_angle
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stair_root.add_child(rail)
		for post_index in [0, 3, step_count - 1]:
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.075, 0.90, 0.075)
			post.mesh = post_mesh
			post.material_override = metal
			post.position = Vector3(side * (width * 0.5 + 0.18), float(post_index) * step_height + 0.45, entry_z - (float(post_index) + 0.5) * tread_depth)
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			stair_root.add_child(post)

func _build_skate_culture_details() -> void:
	# Venue-specific art direction: readable spot markers, animated spectators
	# and one additional centreline transfer per park, all compatible with Mobile.
	var zone_z := [-13.0, -39.0, -66.0, -94.0, -119.0]
	var zone_names := ["01 / ENTRY", "02 / STREET", "03 / TRANSFER", "04 / MAIN LINE", "05 / OUTRUN"]
	for index in range(zone_z.size()):
		var z: float = float(zone_z[index])
		_add_ground_marking("Spot boundary paint", Vector3(38.0, 0.018, 0.095), Vector3(0.0, 0.018, z), accent)
		_add_detail_label("Spot zone stencil %02d" % index, zone_names[index], Vector3(20.0, 0.055, z - 2.4), 17, accent.albedo_color)
		var markers: Array[Vector3] = []
		for side in [-1.0, 1.0]:
			markers.append(Vector3(side * 18.5, 0.028, z - 1.0))
			markers.append(Vector3(side * 18.5, 0.028, z + 1.0))
		_add_instanced_detail_boxes("Spot reflective marker pair %02d" % index, Vector3(0.22, 0.035, 0.12), _mat(Color("f3dfb6"), 0.36, 0.22), markers)

	var edge_color: Color = [Color("f1b46e"), Color("ed6c66"), Color("e8af60"), Color("8eb7c5")][level_id]
	var led_material := StandardMaterial3D.new()
	led_material.albedo_color = edge_color
	led_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led_material.emission_enabled = true
	led_material.emission = edge_color
	led_material.emission_energy_multiplier = 1.35
	for side in [-1.0, 1.0]:
		_add_visual_box("Venue perimeter LED ribbon", Vector3(0.075, 0.07, 154.0), Vector3(side * 50.35, 0.16, -60.0), led_material)
	_add_visual_box("Venue entry light bar", Vector3(24.0, 0.11, 0.12), Vector3(0.0, 3.25, 3.2), led_material)
	_add_pulse_light(Vector3(-21.0, 3.5, -66.0), edge_color, 0.34)
	_add_pulse_light(Vector3(21.0, 3.5, -94.0), edge_color, 0.34)

	match level_id:
		0:
			_add_ramp("Promenade spine kicker", Vector3(5.6, 0.48, 5.4), Vector3(0.0, 0.24, -82.0), -0.16, accent)
			_add_static_box("Seaside manual pad extension", Vector3(4.4, 0.34, 5.8), Vector3(0.0, 0.17, -92.0), dark_concrete)
			_add_visual_box("Seaside pad coping", Vector3(4.55, 0.045, 5.92), Vector3(0.0, 0.35, -92.0), metal)
			_add_visual_box("Boardwalk event canopy", Vector3(12.0, 0.18, 4.2), Vector3(-33.0, 4.1, -54.0), wood)
			for x in [-37.8, -28.2]:
				_add_visual_box("Boardwalk canopy post", Vector3(0.16, 4.0, 0.16), Vector3(x, 2.0, -54.0), metal)
			_add_detail_label("Coast event sign", "COASTLINE JAM  /  OPEN SESSION", Vector3(-33.0, 3.3, -51.8), 18, Color("fff0d8"))
			_add_skate_spectator("character-skate-boy", Vector3(-43.8, 0.0, -23.0), -0.25)
			_add_skate_spectator("character-skate-girl", Vector3(43.8, 0.0, -98.0), PI + 0.25)
			_add_pulse_light(Vector3(-33.0, 3.5, -54.0), Color("f2b36c"), 0.48)
		1:
			_add_ramp("Metro underpass bank", Vector3(5.4, 0.52, 5.6), Vector3(0.0, 0.26, -85.0), -0.17, concrete)
			_add_ledge(0.0, -96.0, 9.0, 0.46)
			_add_visual_box("Metro hubba polished edge", Vector3(0.88, 0.045, 9.15), Vector3(0.0, 0.49, -96.0), metal)
			for z in [-22.0, -24.0, -26.0, -28.0, -30.0]:
				_add_ground_marking("City crosswalk paint", Vector3(18.0, 0.022, 0.34), Vector3(0.0, 0.018, z), _mat(Color("e9e0cc"), 0.84))
			_add_visual_box("Metro station canopy", Vector3(10.0, 0.18, 3.4), Vector3(34.0, 4.0, -63.0), dark_concrete)
			for x in [30.0, 38.0]:
				_add_visual_box("Metro canopy support", Vector3(0.12, 3.9, 0.12), Vector3(x, 1.95, -63.0), metal)
			_add_detail_label("Metro wayfinding", "SUBWAY  /  EXIT 04", Vector3(34.0, 3.2, -61.0), 19, Color("fff0d8"))
			_add_skate_spectator("character-skate-girl", Vector3(-45.0, 0.0, -18.0), 0.0)
			_add_skate_spectator("character-skate-boy", Vector3(45.0, 0.0, -106.0), PI)
			_add_pulse_light(Vector3(34.0, 3.2, -63.0), Color("ed6f68"), 0.42)
		2:
			_add_ramp("Crane bay spine kicker", Vector3(5.8, 0.60, 5.8), Vector3(0.0, 0.30, -84.0), -0.18, rust)
			_add_ledge(0.0, -96.0, 8.5, 0.52)
			_add_visual_box("Freight hubba hazard edge", Vector3(0.91, 0.05, 8.7), Vector3(0.0, 0.55, -96.0), accent)
			for z in [-28.0, -30.0, -32.0, -34.0, -36.0, -38.0]:
				_add_ground_marking("Loading bay yellow hatch", Vector3(0.14, 0.018, 4.4), Vector3(-22.0 + float(int(-z) % 4), 0.025, z), accent)
			_add_visual_box("Freight signal gantry sign", Vector3(9.0, 1.1, 0.20), Vector3(31.0, 5.6, -35.0), dark_concrete)
			_add_detail_label("Freight signal title", "BAY 17  /  LOAD", Vector3(31.0, 5.55, -34.85), 20, Color("f1c47b"))
			var cargo_hook := _add_cylinder("Suspended cargo hook", 0.055, 1.8, Vector3(0.0, 8.8, -82.0), rust, 10)
			_add_visual_box("Cargo hook crossbar", Vector3(0.78, 0.09, 0.12), Vector3(0.0, 7.9, -82.0), rust)
			_add_bobbing_prop(cargo_hook, 0.34, 0.72, 0.8)
			_add_skate_spectator("character-skate-boy", Vector3(-46.0, 0.0, -21.0), 0.0)
			_add_skate_spectator("character-skate-girl", Vector3(46.0, 0.0, -106.0), PI)
			_add_pulse_light(Vector3(31.0, 5.0, -35.0), Color("f0a848"), 0.56)
		3:
			_add_ramp("Ridge crown kicker", Vector3(5.8, 0.62, 5.8), Vector3(0.0, 0.31, -84.0), -0.18, accent)
			_add_ledge(0.0, -96.0, 9.0, 0.46)
			_add_rail(5.4, -91.0, -106.0, 0.70, 0.04)
			for z in range(-20, -121, -20):
				_add_ground_marking("Downhill speed chevron left", Vector3(0.10, 0.02, 2.4), Vector3(-7.2, 0.024, float(z)), accent)
				_add_ground_marking("Downhill speed chevron right", Vector3(0.10, 0.02, 2.4), Vector3(7.2, 0.024, float(z)), accent)
			_add_visual_box("Ridge lookout deck", Vector3(8.0, 0.20, 3.2), Vector3(20.0, 1.1, -74.0), wood)
			_add_visual_box("Ridge lookout rail", Vector3(8.0, 0.10, 0.10), Vector3(20.0, 2.2, -75.4), metal)
			_add_detail_label("Ridge lookout title", "HIGHLINE  /  142 M", Vector3(20.0, 2.55, -74.9), 18, Color("f2d4a5"))
			_add_skate_spectator("character-skate-girl", Vector3(-22.0, 0.0, -20.0), 0.0)
			_add_skate_spectator("character-skate-boy", Vector3(22.0, 0.0, -108.0), PI)


func _add_skate_spectator(asset_name: String, position_value: Vector3, facing_yaw: float) -> void:
	var packed := _load_kenney_model(asset_name)
	if packed == null:
		push_warning("Venue spectator model is unavailable: " + asset_name)
		return
	var spectator := packed.instantiate() as Node3D
	if spectator == null:
		return
	spectator.name = "Animated venue spectator"
	spectator.position = position_value
	spectator.rotation.y = facing_yaw
	add_child(spectator)
	var bounds := _get_imported_model_bounds(spectator)
	if bounds.size.y <= 0.001:
		spectator.queue_free()
		return
	var scale_factor := 1.62 / bounds.size.y
	spectator.scale = Vector3.ONE * scale_factor
	spectator.position += Vector3(
		-bounds.get_center().x * scale_factor,
		-bounds.position.y * scale_factor,
		-bounds.get_center().z * scale_factor
	)
	for node in spectator.find_children("*", "VisualInstance3D", true, false):
		if node is VisualInstance3D:
			var visual := node as VisualInstance3D
			visual.visible = true
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.layers = 1
	var players := spectator.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		var animation_player := players[0] as AnimationPlayer
		var idle_clip := "idle" if animation_player.has_animation("idle") else "skate-stand"
		if animation_player.has_animation(idle_clip):
			animation_player.get_animation(idle_clip).loop_mode = Animation.LOOP_LINEAR
			animation_player.play(idle_clip, 0.18, 1.0)
	spectator_count += 1
	culture_prop_count += 1

