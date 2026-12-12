extends Node3D

var level_id := 0
var level_name := "COASTLINE PLAZA"
var rail_records: Array[Dictionary] = []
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
var wind_clock := 0.0

func configure(id: int) -> void:
	level_id = clampi(id, 0, 3)
	level_name = ["COASTLINE PLAZA", "CITY STREET", "FREIGHT YARD", "HILLSIDE RUN"][level_id]
	_build_materials()
	_build_ground()
	match level_id:
		0: _build_coastline()
		1: _build_city()
		2: _build_freight_yard()
		3: _build_hillside()
	_build_open_wings()

func _build_materials() -> void:
	concrete = _mat(Color("9b9b94"), 0.94)
	dark_concrete = _mat(Color("555b5d"), 0.91)
	metal = _mat(Color("78878a"), 0.34, 0.72)
	rust = _mat(Color("a65e3e"), 0.78, 0.22)
	wood = _mat(Color("b28a5d"), 0.82)
	glass = _mat(Color(0.11, 0.27, 0.34, 0.68), 0.16, 0.45)
	accent = _mat([Color("e6a85e"), Color("e46c50"), Color("d5a34e"), Color("b7c4c5")][level_id], 0.55, 0.18)
	var shader := load("res://shaders/urban_surface.gdshader") as Shader
	asphalt = ShaderMaterial.new()
	asphalt.shader = shader
	asphalt.set_shader_parameter("base_tone", [Color("747b78"), Color("575d60"), Color("64615a"), Color("4d555a")][level_id])
	asphalt.set_shader_parameter("detail_strength", 0.82)

func _mat(color: Color, roughness: float = 0.7, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic_value
	return material

func _build_ground() -> void:
	# A broad square plaza replaces the old 30-metre corridor. The player can
	# carve, turn around and approach each obstacle line from several directions.
	_add_static_box("Ground slab", Vector3(180.0, 0.5, 200.0), Vector3(0.0, -0.28, -72.0), concrete, Vector3.ZERO, asphalt)
	for z in range(20, -171, -10):
		_add_visual_box("Expansion joint", Vector3(179.8, 0.008, 0.025), Vector3(0, -0.026, z), dark_concrete)
	for x in range(-80, 81, 10):
		_add_visual_box("Cross plaza joint", Vector3(0.025, 0.008, 199.8), Vector3(x, -0.025, -72.0), dark_concrete)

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
	body.name = "Skate rail"
	body.position = Vector3(x, height, center_z)
	body.rotation.x = PI * 0.5
	add_child(body)
	var rail_mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 16
	rail_mesh.mesh = cylinder
	rail_mesh.material_override = metal
	body.add_child(rail_mesh)
	var rail_shape := CollisionShape3D.new()
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.radius = radius
	cylinder_shape.height = length
	rail_shape.shape = cylinder_shape
	body.add_child(rail_shape)
	for z in [z_start + 0.18, z_end - 0.18]:
		var leg := _add_visual_box("Rail support", Vector3(0.075, height, 0.075), Vector3(x, height * 0.5, z), metal)
		leg.material_override = metal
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
	_add_static_box(name_value, size, position_value, material, Vector3(pitch, 0.0, 0.0))
	_add_visual_box(name_value + " coping", Vector3(size.x + 0.06, 0.07, 0.10), position_value + Vector3(0.0, size.y * 0.5 + 0.045, -size.z * 0.5), metal)

func _add_ledge(x: float, z: float, length: float, height: float = 0.48) -> void:
	_add_static_box("Granite ledge", Vector3(0.82, height, length), Vector3(x, height * 0.5, z), dark_concrete)
	_add_visual_box("Ledge waxed edge", Vector3(0.86, 0.035, length + 0.03), Vector3(x, height + 0.012, z), metal)

func _add_rail_x(x_start: float, x_end: float, z: float, height: float = 0.76, radius: float = 0.04) -> void:
	var length := absf(x_end - x_start)
	var center_x := (x_start + x_end) * 0.5
	var body := StaticBody3D.new()
	body.name = "Crosswise skate rail"
	body.position = Vector3(center_x, height, z)
	body.rotation.z = PI * 0.5
	add_child(body)
	var rail_mesh := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	cylinder.height = length
	cylinder.radial_segments = 16
	rail_mesh.mesh = cylinder
	rail_mesh.material_override = metal
	body.add_child(rail_mesh)
	var rail_shape := CollisionShape3D.new()
	var cylinder_shape := CylinderShape3D.new()
	cylinder_shape.radius = radius
	cylinder_shape.height = length
	rail_shape.shape = cylinder_shape
	body.add_child(rail_shape)
	for x in [x_start + 0.18, x_end - 0.18]:
		_add_visual_box("Cross rail support", Vector3(0.075, height, 0.075), Vector3(x, height * 0.5, z), metal)
	rail_records.append({"orientation": "x", "x_min": minf(x_start, x_end), "x_max": maxf(x_start, x_end), "x": center_x, "z": z, "height": height})

func _build_open_wings() -> void:
	# Multiple interlinked skate lines: plaza hubs, banks, ledges and transfers.
	_add_ramp("West launch bank", Vector3(5.6, 0.58, 6.2), Vector3(-23.0, 0.29, -15.0), -0.20, concrete)
	_add_static_box("West manual pad", Vector3(5.0, 0.34, 7.2), Vector3(-24.0, 0.17, -34.0), dark_concrete)
	_add_rail_x(-30.0, -18.0, -26.0, 0.76)
	_add_ledge(-30.0, -47.0, 8.0, 0.54)
	_add_static_box("West diagonal pad", Vector3(4.8, 0.42, 6.6), Vector3(-37.0, 0.21, -33.0), dark_concrete, Vector3(0.0, 0.0, -0.10))

	_add_stair_set(Vector3(24.0, 0.0, -25.0), 6, 0.17, 0.40, 1.0)
	_add_rail_x(18.0, 31.0, -34.5, 0.82)
	_add_ramp("East quarter transition", Vector3(6.2, 0.66, 6.8), Vector3(29.0, 0.33, -51.0), 0.20, accent)
	_add_ledge(35.0, -62.0, 9.0, 0.62)

	_add_static_box("South transfer platform", Vector3(7.5, 0.28, 8.0), Vector3(0.0, 0.14, -12.5), dark_concrete)
	_add_rail_x(-8.5, 8.5, -18.5, 0.68)
	_add_ramp("Southwest kicker", Vector3(4.8, 0.44, 4.8), Vector3(-10.5, 0.22, -8.0), -0.16, concrete)
	_add_ramp("Southeast kicker", Vector3(4.8, 0.44, 4.8), Vector3(10.5, 0.22, -8.0), 0.16, concrete)

	_add_ramp("North hip transfer", Vector3(7.2, 0.74, 7.0), Vector3(0.0, 0.37, -67.0), -0.24, dark_concrete)
	_add_rail_x(-11.0, 11.0, -76.0, 0.74, 0.045)
	_add_ledge(12.5, -88.0, 11.0, 0.58)
	_add_ledge(-13.0, -95.0, 13.0, 0.48)
	_add_stair_set(Vector3(-21.0, 0.0, -83.0), 5, 0.16, 0.42, -1.0)
	_add_ramp("South quarter transition", Vector3(6.0, 0.72, 7.8), Vector3(25.0, 0.36, -12.0), 0.23, accent)
	_add_rail_x(18.0, 32.0, -19.0, 0.76)
	_add_visual_box("Painted plaza stripe", Vector3(0.10, 0.012, 34.0), Vector3(0.0, -0.018, -43.0), accent)
	_add_visual_box("Painted plaza stripe", Vector3(0.10, 0.012, 34.0), Vector3(42.0, -0.018, -43.0), accent)
	_add_visual_box("Spot marker west", Vector3(3.4, 0.018, 0.16), Vector3(-43.0, -0.015, -24.0), accent)
	_add_visual_box("Spot marker east", Vector3(3.4, 0.018, 0.16), Vector3(43.0, -0.015, -46.0), accent)
	_add_bench(Vector3(-48.0, 0.0, -15.0))
	_add_bench(Vector3(48.0, 0.0, -72.0))
	_add_bollard(Vector3(-45.0, 0.0, -53.0))
	_add_bollard(Vector3(45.0, 0.0, -27.0))
func _build_coastline() -> void:
	# Ocean edge and promenade make this level read as a broad seaside skate plaza.
	var water_mat := ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water_surface.gdshader") as Shader
	var water := MeshInstance3D.new()
	water.name = "Animated ocean surface"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(68.0, 34.0)
	water.mesh = water_mesh
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.material_override = water_mat
	water.position = Vector3(0.0, -0.035, -150.0)
	add_child(water)
	_add_visual_box("Seawall", Vector3(31, 0.8, 0.6), Vector3(0, 0.4, -138), concrete)
	for i in range(6):
		_add_palm(Vector3(-12.0 + i * 4.8, 0.0, -28.0 - (i % 2) * 9.0))
	for i in range(5):
		_add_bench(Vector3(-10.0 + i * 5.0, 0.0, -56.0 - (i % 2) * 2.0))
	_add_ledge(-3.4, -22, 7.5, 0.40)
	_add_ledge(3.4, -43, 9.0, 0.55)
	_add_rail(0.0, -16, -27, 0.72)
	_add_rail(-5.8, -48, -62, 0.84)
	_add_ramp("Coast kicker", Vector3(3.8, 0.44, 4.8), Vector3(5.3, 0.25, -31), -0.17, concrete)
	_add_rail_x(-9.0, 8.0, -54.0, 0.66)
	_add_ramp("Promenade quarter", Vector3(7.0, 0.72, 6.8), Vector3(22.0, 0.36, -88.0), 0.22, accent)
	_add_ramp("Low bank", Vector3(5.0, 0.55, 5.5), Vector3(-6.0, 0.30, -74), 0.18, concrete)
	_add_static_box("Open flow platform", Vector3(7.5, 0.25, 11.0), Vector3(0.0, 0.12, -91), dark_concrete)
	_add_rail(-1.8, -86, -98, 0.62)
	_add_lamp(Vector3(-11.7, 0.0, -15.0))
	_add_lamp(Vector3(11.7, 0.0, -62.0))
	_add_low_wall(-10.5, -102, 15.0)

func _build_city() -> void:
	# Tight street architecture, repeated stair geometry and technical rails.
	for side in [-1.0, 1.0]:
		for i in range(4):
			_add_building(Vector3(side * 12.5, 0.0, -18.0 - i * 31.0), Vector3(4.5, 12.0 + (i % 2) * 5.0, 18.0), i)
	_add_stair_set(Vector3(-4.6, 0.0, -28.0), 8, 0.22, 0.34, -1.0)
	_add_stair_set(Vector3(4.7, 0.0, -72.0), 9, 0.20, 0.32, 1.0)
	_add_ledge(-2.7, -18, 8.0, 0.62)
	_add_ledge(2.8, -51, 11.0, 0.48)
	_add_ledge(-3.1, -94, 9.0, 0.72)
	_add_rail(0.0, -22, -33, 0.82)
	_add_rail(6.6, -68, -82, 0.90)
	_add_rail(-6.5, -94, -106, 0.72)
	_add_ramp("Street gap bank", Vector3(4.2, 0.5, 4.0), Vector3(0.0, 0.25, -42), -0.22, dark_concrete)
	_add_lamp(Vector3(-8.5, 0.0, -12.0))
	_add_lamp(Vector3(8.5, 0.0, -57.0))
	_add_bus_shelter(Vector3(-9.5, 0.0, -88.0))
	_add_bench(Vector3(18.0, 0.0, -104.0))
	_add_bollard(Vector3(-17.0, 0.0, -105.0))
	_add_low_wall(9.6, -113, 17.0)

func _build_freight_yard() -> void:
	# Container stacks, warehouse dock, steel pipes and broad loading ramps.
	for i in range(5):
		var z := -16.0 - i * 24.0
		_add_container(Vector3(-10.4, 0.0, z), Color("9b5140") if i % 2 == 0 else Color("536e76"), 2.4)
		if i % 2 == 0:
			_add_container(Vector3(10.4, 0.0, z - 8.0), Color("7e805f"), 2.4)
	_add_static_box("Loading dock", Vector3(8.0, 1.0, 13.0), Vector3(0, 0.5, -54), dark_concrete)
	_add_ramp("Dock approach", Vector3(5.0, 0.65, 7.0), Vector3(0, 0.34, -43), -0.22, concrete)
	_add_ramp("Dock exit", Vector3(5.0, 0.65, 7.0), Vector3(0, 0.34, -67), 0.22, concrete)
	_add_rail(-4.0, -14, -27, 0.85)
	_add_rail(4.0, -79, -94, 0.92)
	_add_rail(0.0, -104, -117, 0.65)
	_add_ledge(-4.3, -33, 10.0, 0.46)
	_add_ledge(4.3, -91, 9.0, 0.54)
	for i in range(8):
		_add_visual_box("Steel pipe", Vector3(0.26, 0.26, 3.4), Vector3(-6.4 + (i % 2) * 1.0, 0.28 + floori(float(i) / 2.0) * 0.34, -101.0 - floori(float(i) / 2.0) * 0.10), metal, Vector3(0, 0, PI * 0.5))
	_add_warehouse(Vector3(0, 0, -139))
	_add_crane(Vector3(8.5, 0, -50))
	_add_container(Vector3(-18.0, 0.0, -112.0), Color("6b6b58"), 1.9)
	_add_ramp("Warehouse loading kicker", Vector3(6.0, 0.66, 6.8), Vector3(22.0, 0.33, -117.0), -0.20, rust)

func _build_hillside() -> void:
	# Downhill road, tall side banks, guardrails, rocky embankments and pines.
	_add_visual_box("Hillside asphalt ribbon", Vector3(13.5, 0.13, 188), Vector3(0, -0.02, -84), asphalt)
	for side in [-1.0, 1.0]:
		for i in range(8):
			var z := -14.0 - i * 18.0
			_add_guardrail(side * 6.7, z, 14.0)
			_add_pine(Vector3(side * (9.0 + (i % 3) * 1.2), 0, z - 2.0))
	_add_ramp("Downhill launch", Vector3(4.0, 0.5, 6.0), Vector3(-3.6, 0.25, -26), -0.24, dark_concrete)
	_add_ramp("Switchback bank", Vector3(5.6, 0.7, 8.0), Vector3(3.4, 0.35, -63), 0.25, concrete)
	_add_ledge(-2.8, -86, 8.0, 0.58)
	_add_rail(2.8, -94, -109, 0.82)
	_add_static_box("Road divider", Vector3(0.34, 0.55, 17.0), Vector3(0, 0.27, -120), dark_concrete)
	_add_lamp(Vector3(-6.0, 0.0, -45.0))
	_add_lamp(Vector3(6.0, 0.0, -100.0))
	_add_rock_face(Vector3(-11.0, 0.0, -76.0), 22.0)
	_add_rock_face(Vector3(11.0, 0.0, -130.0), 28.0)
	_add_rail_x(-5.5, 5.5, -43.0, 0.72)
	_add_ramp("Ridgeline kicker", Vector3(5.5, 0.55, 6.0), Vector3(20.0, 0.27, -82.0), -0.18, accent)
	_add_ledge(-22.0, -108.0, 11.0, 0.52)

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
	for item in wind_nodes:
		var node := item.get("node") as Node3D
		if not is_instance_valid(node):
			continue
		var base: Vector3 = item.get("base", Vector3.ZERO)
		var phase: float = float(item.get("phase", 0.0))
		var amplitude: float = float(item.get("amplitude", 0.03))
		var gust := sin(wind_clock * 1.25 + phase) * amplitude
		node.rotation = Vector3(base.x + gust * 0.45, base.y + sin(wind_clock * 0.72 + phase) * amplitude * 0.25, base.z + gust)

func _add_low_wall(x: float, z: float, length: float) -> void:
	_add_static_box("Perimeter wall", Vector3(0.32, 1.0, length), Vector3(x, 0.5, z), dark_concrete)

func _add_building(position_value: Vector3, size: Vector3, variant: int) -> void:
	var facade_colors := [Color("646f73"), Color("81766a"), Color("5a6670"), Color("8b8276")]
	_add_visual_box("Downtown building", size, position_value + Vector3(0, size.y * 0.5, 0), _mat(facade_colors[variant % facade_colors.size()], 0.85))
	var floors := int(size.y / 2.2)
	for floor_index in range(floors):
		for column in range(3):
			var window_material := glass if (floor_index + column + variant) % 3 != 0 else _mat(Color("d4a16e"), 0.32, 0.08)
			_add_visual_box("Facade window", Vector3(0.82, 1.10, 0.045), position_value + Vector3(-1.25 + column * 1.25, 1.55 + floor_index * 2.15, -size.z * 0.5 - 0.03), window_material)

func _add_stair_set(position_value: Vector3, count: int, step_height: float, step_depth: float, side: float) -> void:
	for i in range(count):
		var height := (i + 1) * step_height
		var z := position_value.z - i * step_depth
		_add_static_box("Concrete stair", Vector3(3.0, height, step_depth + 0.025), Vector3(position_value.x, height * 0.5, z), concrete)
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
	_add_visual_box("Finish arch top", Vector3(10.0, 0.32, 0.32), Vector3(0, 4.2, finish_z), accent)
	_add_visual_box("Finish arch left", Vector3(0.32, 4.2, 0.32), Vector3(-4.8, 2.1, finish_z), accent)
	_add_visual_box("Finish arch right", Vector3(0.32, 4.2, 0.32), Vector3(4.8, 2.1, finish_z), accent)
	var sign := Label3D.new()
	sign.text = "FINISH  /  NEXT RUN"
	sign.font_size = 48
	sign.pixel_size = 0.008
	sign.position = Vector3(0, 3.65, finish_z - 0.25)
	sign.modulate = Color("fff0d8")
	add_child(sign)

func _ready() -> void:
	# A subtle skyline silhouette provides depth without expensive distant geometry.
	for i in range(9):
		var width := 3.4 + fmod(float(i) * 1.47, 2.8)
		var height := 7.0 + fmod(float(i) * 3.15, 10.0)
		var x := -14.0 + i * 3.5
		_add_visual_box("Far skyline", Vector3(width, height, 3.0), Vector3(x, height * 0.5 - 0.1, -176), _mat(Color("46545a"), 0.92))
