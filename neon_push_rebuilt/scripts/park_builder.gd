extends RefCounted

const VENUE_NAMES := ["UNDERPASS DISTRICT", "COASTLINE PLAZA", "FREIGHT YARD", "CITY STREET", "HILLSIDE RUN"]
const VENUE_ACCENTS := [Color("#ff4f76"), Color("#f6bd69"), Color("#75d9c7"), Color("#9aaed1"), Color("#b7d38b")]
const VENUE_DARKS := [Color("#202b38"), Color("#233945"), Color("#2b3038"), Color("#343e4c"), Color("#3b4540")]

var level_root: Node3D
var concrete: StandardMaterial3D
var dark_concrete: StandardMaterial3D
var asphalt: StandardMaterial3D
var metal: StandardMaterial3D
var accent: StandardMaterial3D
var glass: StandardMaterial3D
var wood: StandardMaterial3D
var rails: Array[StaticBody3D] = []

func build(parent: Node3D, venue_id: int) -> Node3D:
	var selected := clampi(venue_id, 0, 4)
	level_root = Node3D.new()
	level_root.name = "GeneratedSkatePark"
	level_root.set_meta("venue_id", selected)
	level_root.set_meta("venue_name", VENUE_NAMES[selected])
	parent.add_child(level_root)
	trails_clear()
	_build_materials(selected)
	_build_ground()
	_build_course(selected)
	_build_rails(selected)
	_build_steps(selected)
	_build_perimeter(selected)
	_build_backdrop(selected)
	_build_lighting_props(selected)
	return level_root

func trails_clear() -> void:
	rails.clear()

func _build_materials(venue_id: int) -> void:
	concrete = _material(Color("#a5a7a5"), 0.88)
	dark_concrete = _material(Color("#525b63"), 0.92)
	asphalt = _material(VENUE_DARKS[venue_id], 0.98)
	metal = _material(Color("#d4dce0"), 0.28, 0.72)
	accent = _material(VENUE_ACCENTS[venue_id], 0.52, 0.18)
	glass = _material(Color(0.25, 0.55, 0.68, 0.32), 0.18, 0.2)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wood = _material(Color("#98744e"), 0.76)

func _material(color_value: Color, roughness_value: float, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color_value
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material

func _visual_box(parent: Node3D, node_name: String, size_value: Vector3, position_value: Vector3, material: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_value
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance

func _static_box(parent: Node3D, node_name: String, size_value: Vector3, position_value: Vector3, material: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position_value
	body.collision_layer = 1
	body.collision_mask = 1
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size_value
	collision.shape = shape
	body.add_child(collision)
	_visual_box(body, "Visible geometry", size_value, Vector3.ZERO, material)
	return body

func _build_ground() -> void:
	_static_box(level_root, "Continuous asphalt floor", Vector3(92.0, 1.0, 190.0), Vector3(0.0, -0.56, -81.0), asphalt)
	var line_material := _material(Color("#f1e2c2"), 0.78)
	var painted := _material(Color("#eb5f7c"), 0.55)
	for index in range(19):
		var z := 5.0 - float(index) * 9.4
		_visual_box(level_root, "Lane centre dash", Vector3(0.12, 0.018, 2.8), Vector3(0.0, -0.045, z), line_material, false)
	for side in [-1.0, 1.0]:
		_visual_box(level_root, "Course edge stripe", Vector3(0.12, 0.02, 170.0), Vector3(side * 18.5, -0.045, -76.0), painted, false)
	for row in range(5):
		for col in range(7):
			var tile_x := -12.0 + float(col) * 4.0
			var tile_z := 2.0 - float(row) * 3.5
			_visual_box(level_root, "Entry paving joint", Vector3(0.035, 0.012, 3.0), Vector3(tile_x, -0.043, tile_z), line_material, false)

func _build_course(venue_id: int) -> void:
	_add_ramp("Street launch kicker", Vector3(-1.5, 0.0, -12.0), 6.2, 4.8, 1.30, concrete, accent)
	_add_ramp("West transfer bank", Vector3(-12.0, 0.0, -31.0), 8.0, 7.0, 2.05, concrete, accent)
	_add_ramp("East transfer bank", Vector3(12.0, 0.0, -31.0), 8.0, 7.0, 2.05, concrete, accent)
	_add_ramp("Main quarter pipe", Vector3(0.0, 0.0, -57.0), 13.0, 8.0, 3.05, concrete, accent)
	_add_ramp("Funbox approach", Vector3(-7.0, 0.0, -78.0), 5.2, 5.8, 1.35, dark_concrete, accent)
	_add_ramp("Funbox exit", Vector3(-7.0, 0.0, -86.0), 5.2, 5.2, 1.20, dark_concrete, accent)
	_static_box(level_root, "Centre manual pad", Vector3(3.4, 0.48, 8.0), Vector3(6.5, 0.24, -77.0), dark_concrete)
	_visual_box(level_root, "Manual pad steel edge", Vector3(3.5, 0.05, 8.1), Vector3(6.5, 0.50, -77.0), metal, false)
	_static_box(level_root, "Low street ledge", Vector3(1.1, 0.72, 10.0), Vector3(12.0, 0.36, -96.0), concrete)
	_visual_box(level_root, "Ledge coping", Vector3(1.18, 0.045, 10.08), Vector3(12.0, 0.74, -96.0), metal, false)
	_static_box(level_root, "Landing platform", Vector3(15.0, 0.42, 11.0), Vector3(-2.0, 0.21, -111.0), dark_concrete)
	_add_ramp("Final hip transfer", Vector3(-2.0, 0.0, -120.0), 12.0, 7.0, 1.8, concrete, accent)
	if venue_id == 0:
		_static_box(level_root, "Underpass centre island", Vector3(4.8, 0.28, 7.0), Vector3(-14.5, 0.14, -48.0), dark_concrete)
	elif venue_id == 1:
		_add_ramp("Boardwalk wave bank", Vector3(15.0, 0.0, -93.0), 6.0, 8.0, 1.6, concrete, accent)
	elif venue_id == 2:
		_static_box(level_root, "Container loading dock", Vector3(8.0, 0.5, 8.0), Vector3(14.0, 0.25, -45.0), dark_concrete)
	elif venue_id == 3:
		_add_ramp("City street bus-stop bank", Vector3(-13.0, 0.0, -40.0), 7.0, 9.0, 1.8, concrete, accent)
		_add_ramp("City street plaza kicker", Vector3(12.0, 0.0, -72.0), 6.0, 6.0, 1.5, dark_concrete, accent)
		_static_box(level_root, "City street loading dock", Vector3(7.0, 0.6, 10.0), Vector3(-14.0, 0.3, -95.0), dark_concrete)
	else:
		_add_ramp("Hillside switchback upper bank", Vector3(-13.0, 0.0, -37.0), 8.0, 13.0, 2.6, concrete, accent)
		_add_ramp("Hillside switchback lower bank", Vector3(13.0, 0.0, -70.0), 8.0, 13.0, 2.2, concrete, accent)
		_add_ramp("Hillside drop-in", Vector3(0.0, 0.0, -103.0), 15.0, 10.0, 3.4, dark_concrete, accent)
		_static_box(level_root, "Hillside overlook platform", Vector3(10.0, 0.65, 12.0), Vector3(-15.0, 0.325, -119.0), dark_concrete)

func _add_ramp(node_name: String, centre: Vector3, width: float, run: float, rise: float, body_material: Material, top_material: Material) -> void:
	var half_width := width * 0.5
	var half_run := run * 0.5
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = centre + Vector3(0.0, rise * 0.5, 0.0)
	body.collision_layer = 1
	body.collision_mask = 1
	body.set_meta("approach_from_positive_z", true)
	body.set_meta("height", rise)
	level_root.add_child(body)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = PackedVector3Array([
		Vector3(-half_width, -rise * 0.5, half_run),
		Vector3(half_width, -rise * 0.5, half_run),
		Vector3(-half_width, -rise * 0.5, -half_run),
		Vector3(half_width, -rise * 0.5, -half_run),
		Vector3(-half_width, rise * 0.5, -half_run),
		Vector3(half_width, rise * 0.5, -half_run)
	])
	var collider := CollisionShape3D.new()
	collider.name = "Inclined collision"
	collider.shape = wedge
	body.add_child(collider)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var low_left := Vector3(-half_width, -rise * 0.5, half_run)
	var low_right := Vector3(half_width, -rise * 0.5, half_run)
	var high_left := Vector3(-half_width, rise * 0.5, -half_run)
	var high_right := Vector3(half_width, rise * 0.5, -half_run)
	var bottom_left := Vector3(-half_width, -rise * 0.5, -half_run)
	var bottom_right := Vector3(half_width, -rise * 0.5, -half_run)
	for vertex in [low_left, low_right, high_right, low_left, high_right, high_left, low_left, bottom_right, bottom_left, low_left, low_right, bottom_right, low_left, high_left, bottom_left, low_right, bottom_right, high_right, bottom_left, high_left, high_right, bottom_left, high_right, bottom_right]:
		surface.add_vertex(vertex)
	surface.generate_normals()
	var visual := MeshInstance3D.new()
	visual.name = "Ramp solid"
	visual.mesh = surface.commit()
	visual.material_override = body_material
	body.add_child(visual)
	var ride_surface := SurfaceTool.new()
	ride_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [low_left, low_right, high_right, low_left, high_right, high_left]:
		ride_surface.add_vertex(vertex + Vector3(0.0, 0.012, 0.0))
	ride_surface.generate_normals()
	var top := MeshInstance3D.new()
	top.name = "Rideable ramp face"
	top.mesh = ride_surface.commit()
	top.material_override = top_material
	body.add_child(top)
	_visual_box(body, "Top coping", Vector3(width + 0.10, 0.055, 0.10), Vector3(0.0, rise * 0.5, -half_run + 0.03), metal, false)

func _build_rails(venue_id: int) -> void:
	_add_grind_rail(Vector3(-14.0, 0.78, -22.0), Vector3(-14.0, 0.78, -36.0), 0.78)
	_add_grind_rail(Vector3(3.0, 0.58, -42.0), Vector3(3.0, 0.58, -53.0), 0.58)
	_add_grind_rail(Vector3(10.0, 0.78, -68.0), Vector3(10.0, 0.78, -83.0), 0.78)
	_add_grind_rail(Vector3(-12.0, 0.74, -97.0), Vector3(-12.0, 0.74, -108.0), 0.74)
	if venue_id == 2:
		_add_grind_rail(Vector3(17.0, 0.88, -36.0), Vector3(17.0, 0.88, -51.0), 0.88)
	elif venue_id == 3:
		_add_grind_rail(Vector3(-16.0, 0.72, -36.0), Vector3(-16.0, 0.72, -50.0), 0.72)
		_add_grind_rail(Vector3(15.0, 0.66, -83.0), Vector3(15.0, 0.66, -97.0), 0.66)
	elif venue_id == 4:
		_add_grind_rail(Vector3(-17.0, 0.72, -43.0), Vector3(-17.0, 0.72, -58.0), 0.72)
		_add_grind_rail(Vector3(16.0, 0.66, -82.0), Vector3(16.0, 0.66, -96.0), 0.66)

func _add_grind_rail(start_point: Vector3, end_point: Vector3, rail_height: float) -> void:
	var midpoint := (start_point + end_point) * 0.5
	var length := start_point.distance_to(end_point)
	var body := StaticBody3D.new()
	body.name = "Grind rail"
	body.position = Vector3(midpoint.x, rail_height, midpoint.z)
	body.collision_layer = 1
	body.collision_mask = 1
	body.add_to_group("grind_rails")
	body.set_meta("rail_start", start_point)
	body.set_meta("rail_end", end_point)
	body.set_meta("rail_height", rail_height)
	level_root.add_child(body)
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.055
	mesh.bottom_radius = 0.055
	mesh.height = length
	mesh.radial_segments = 10
	var rail_visual := MeshInstance3D.new()
	rail_visual.name = "Brushed steel tube"
	rail_visual.mesh = mesh
	rail_visual.material_override = metal
	rail_visual.rotation.x = PI * 0.5
	body.add_child(rail_visual)
	var shape := CollisionShape3D.new()
	var capsule := BoxShape3D.new()
	capsule.size = Vector3(0.12, 0.12, length)
	shape.shape = capsule
	body.add_child(shape)
	for endpoint in [start_point, end_point]:
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.045
		post_mesh.bottom_radius = 0.055
		post_mesh.height = rail_height
		post.mesh = post_mesh
		post.material_override = dark_concrete
		post.position = Vector3(endpoint.x - midpoint.x, -rail_height * 0.5, endpoint.z - midpoint.z)
		body.add_child(post)
	rails.append(body)

func _build_steps(venue_id: int) -> void:
	var stair_x := -8.5 if venue_id != 1 else 8.5
	var stair_z := -62.0 if venue_id != 2 else -91.0
	for index in range(8):
		var rise := float(index + 1) * 0.19
		var step_z := stair_z - float(index) * 0.46
		_static_box(level_root, "Stair step %02d" % index, Vector3(5.2, rise, 0.49), Vector3(stair_x, rise * 0.5, step_z), concrete)
		_visual_box(level_root, "Stair nosing %02d" % index, Vector3(5.25, 0.035, 0.06), Vector3(stair_x, rise + 0.018, step_z + 0.20), metal, false)
	for side in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rail_mesh := BoxMesh.new()
		rail_mesh.size = Vector3(0.085, 0.085, 4.0)
		rail.mesh = rail_mesh
		rail.material_override = metal
		rail.position = Vector3(stair_x + side * 2.85, 1.38, stair_z - 1.5)
		rail.rotation.x = -0.30
		level_root.add_child(rail)
		for post_index in [0, 3, 6, 7]:
			_visual_box(level_root, "Stair handrail post", Vector3(0.07, 0.76, 0.07), Vector3(stair_x + side * 2.85, 0.75 + float(post_index) * 0.12, stair_z - float(post_index) * 0.46), metal, false)

func _build_perimeter(venue_id: int) -> void:
	var light_material := StandardMaterial3D.new()
	light_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light_material.albedo_color = VENUE_ACCENTS[venue_id]
	light_material.emission_enabled = true
	light_material.emission = VENUE_ACCENTS[venue_id]
	light_material.emission_energy_multiplier = 1.5
	for side in [-1.0, 1.0]:
		_visual_box(level_root, "Neon course boundary", Vector3(0.09, 0.08, 166.0), Vector3(side * 19.0, 0.12, -75.0), light_material, false)
	for index in range(8):
		var z := -9.0 - float(index) * 18.0
		_visual_box(level_root, "Floodlight pole", Vector3(0.16, 6.0, 0.16), Vector3(-21.5, 3.0, z), metal, false)
		_visual_box(level_root, "Floodlight arm", Vector3(2.0, 0.10, 0.10), Vector3(-20.6, 5.8, z), metal, false)
		_visual_box(level_root, "Floodlight housing", Vector3(0.58, 0.20, 0.42), Vector3(-19.8, 5.7, z), accent, false)

func _build_backdrop(venue_id: int) -> void:
	var building_material := _material(Color("#354653") if venue_id == 0 else Color("#40545a") if venue_id == 1 else Color("#3b4149"), 0.95)
	var window_material := StandardMaterial3D.new()
	window_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	window_material.albedo_color = Color("#e7bf85")
	window_material.emission_enabled = true
	window_material.emission = Color("#e7bf85")
	window_material.emission_energy_multiplier = 0.65
	for side in [-1.0, 1.0]:
		var side_value: float = float(side)
		for index in range(9):
			var x: float = side_value * (27.0 + float(index % 3) * 4.0)
			var z := -12.0 - float(index) * 16.0
			var height := 12.0 + float((index * 7 + venue_id * 5) % 16)
			var width := 6.0 + float(index % 2) * 2.0
			_visual_box(level_root, "Panorama building", Vector3(width, height, 7.0), Vector3(x, height * 0.5 - 0.12, z), building_material, false)
			for floor_index in range(2, mini(6, int(height / 3.0))):
				for column in range(2):
					var column_side: float = -1.0 if column == 0 else 1.0
					var window_x: float = x + column_side * width * 0.22
					_visual_box(level_root, "Lit skyline window", Vector3(0.42, 0.22, 0.035), Vector3(window_x, float(floor_index) * 2.45, z - 3.53), window_material, false)
	if venue_id == 0:
		_add_underpass_details()
	elif venue_id == 1:
		_add_coast_details()
	elif venue_id == 2:
		_add_yard_details()
	elif venue_id == 3:
		_add_city_street_details()
	else:
		_add_hillside_details()

func _add_underpass_details() -> void:
	var pillar_material := _material(Color("#78838b"), 0.82)
	for side in [-1.0, 1.0]:
		for index in range(4):
			var z := -18.0 - float(index) * 28.0
			_visual_box(level_root, "Elevated underpass column", Vector3(1.3, 7.4, 1.3), Vector3(side * 23.5, 3.7, z), pillar_material)
		_visual_box(level_root, "Elevated metro deck", Vector3(50.0, 0.75, 4.2), Vector3(0.0, 7.55, -63.0), dark_concrete)
	_add_billboard("DISTRICT 09", Vector3(-21.0, 4.8, -29.0))
	_add_palm(Vector3(19.5, 0.0, -17.0))

func _add_coast_details() -> void:
	var water_material := StandardMaterial3D.new()
	water_material.albedo_color = Color("#267d91")
	water_material.roughness = 0.24
	water_material.metallic = 0.12
	var water := MeshInstance3D.new()
	water.name = "Pacific water"
	var water_mesh := PlaneMesh.new()
	water_mesh.size = Vector2(54.0, 174.0)
	water.mesh = water_mesh
	water.position = Vector3(52.0, -0.04, -70.0)
	water.material_override = water_material
	level_root.add_child(water)
	for index in range(8):
		_add_palm(Vector3(23.0 + float(index % 2) * 2.8, 0.0, 2.0 - float(index) * 21.0))
	_add_billboard("PACIFIC OPEN SESSION", Vector3(-19.0, 4.6, -24.0))
	_visual_box(level_root, "Boardwalk promenade", Vector3(5.0, 0.26, 135.0), Vector3(22.0, 0.12, -70.0), wood)

func _add_yard_details() -> void:
	var colors := [Color("#b65c4c"), Color("#4d7180"), Color("#c09456")]
	for index in range(7):
		var x := 24.0 + float(index % 2) * 6.5
		var z := -12.0 - float(index) * 18.0
		var container_mat := _material(colors[index % colors.size()], 0.76)
		_visual_box(level_root, "Freight container", Vector3(8.0, 3.1, 12.0), Vector3(x, 1.55, z), container_mat)
		for rib in range(6):
			_visual_box(level_root, "Container rib", Vector3(0.075, 2.9, 0.08), Vector3(x - 3.4 + float(rib) * 1.36, 1.55, z - 6.05), metal, false)
	_visual_box(level_root, "Cargo crane tower", Vector3(0.55, 15.0, 0.55), Vector3(-26.0, 7.5, -58.0), accent)
	_visual_box(level_root, "Cargo crane boom", Vector3(24.0, 0.6, 0.6), Vector3(-15.0, 14.4, -58.0), metal)
	_visual_box(level_root, "Cargo crane cable", Vector3(0.09, 5.2, 0.09), Vector3(-6.0, 11.6, -58.0), metal)
	_add_billboard("NIGHT SHIFT", Vector3(-20.0, 5.2, -25.0))



func _add_city_street_details() -> void:
	var brick := _material(Color("#59616b"), 0.94)
	var glass_city := _material(Color("#7d9aa8"), 0.24, 0.22)
	var road_paint := _material(Color("#e8d7a6"), 0.72)
	for side in [-1.0, 1.0]:
		for index in range(7):
			var z := -10.0 - float(index) * 20.0
			var height := 10.0 + float((index * 5) % 4) * 3.0
			var width := 7.0 + float(index % 2) * 2.0
			var x: float = float(side) * 27.0
			_visual_box(level_root, "City street apartment block", Vector3(width, height, 12.0), Vector3(x, height * 0.5, z), brick, false)
			for floor_index in range(2, int(height / 2.8)):
				for column in range(2):
					_visual_box(level_root, "City street lit window", Vector3(1.1, 1.0, 0.05), Vector3(x + (float(column) - 0.5) * 3.0, float(floor_index) * 2.6, z - 6.03), glass_city, false)
	for index in range(12):
		_visual_box(level_root, "Street lane marking", Vector3(0.16, 0.025, 2.2), Vector3(0.0, -0.025, -5.0 - float(index) * 11.0), road_paint, false)
	for side in [-1.0, 1.0]:
		_visual_box(level_root, "City sidewalk", Vector3(4.0, 0.22, 150.0), Vector3(side * 21.0, 0.08, -73.0), concrete)
	_add_billboard("CITY STREET SESSION", Vector3(-20.0, 4.8, -27.0))
	for x in [-17.0, 17.0]:
		_visual_box(level_root, "Street lamp pole", Vector3(0.12, 5.0, 0.12), Vector3(x, 2.5, -56.0), metal, false)
		_visual_box(level_root, "Street lamp arm", Vector3(1.8, 0.10, 0.10), Vector3(x + (0.9 if x < 0.0 else -0.9), 4.8, -56.0), metal, false)

func _add_hillside_details() -> void:
	var rock_material := _material(Color("#626e67"), 0.98)
	var pine_material := _material(Color("#365a4b"), 0.92)
	var bark_material := _material(Color("#655342"), 0.96)
	for side in [-1.0, 1.0]:
		for index in range(8):
			var z := -8.0 - float(index) * 18.0
			var x: float = float(side) * (27.0 + float(index % 3) * 2.5)
			var peak := MeshInstance3D.new()
			var peak_mesh := PrismMesh.new()
			peak_mesh.size = Vector3(13.0, 18.0 + float(index % 4) * 4.0, 9.0)
			peak.mesh = peak_mesh
			peak.material_override = rock_material
			peak.position = Vector3(x, peak_mesh.size.y * 0.5 - 1.0, z)
			level_root.add_child(peak)
		for index in range(9):
			var z := -12.0 - float(index) * 15.0
			var x: float = float(side) * (21.0 + float(index % 2) * 2.0)
			var trunk := MeshInstance3D.new()
			var trunk_mesh := CylinderMesh.new()
			trunk_mesh.top_radius = 0.10
			trunk_mesh.bottom_radius = 0.17
			trunk_mesh.height = 2.4
			trunk.mesh = trunk_mesh
			trunk.material_override = bark_material
			trunk.position = Vector3(x, 1.2, z)
			level_root.add_child(trunk)
			for tier in range(3):
				var crown := MeshInstance3D.new()
				var crown_mesh := PrismMesh.new()
				crown_mesh.size = Vector3(2.4 - float(tier) * 0.42, 2.0, 2.4 - float(tier) * 0.42)
				crown.mesh = crown_mesh
				crown.material_override = pine_material
				crown.position = Vector3(x, 2.0 + float(tier) * 1.0, z)
				level_root.add_child(crown)
	_add_billboard("HILLSIDE DOWNHILL", Vector3(-19.0, 5.0, -25.0))
	var overlook := _visual_box(level_root, "Mountain lookout guardrail", Vector3(0.12, 1.2, 34.0), Vector3(20.0, 0.6, -93.0), metal)
	overlook.rotation.y = 0.04
	for index in range(12):
		var marker := _visual_box(level_root, "Downhill route marker", Vector3(0.24, 1.4, 0.24), Vector3(-19.0, 0.7, -8.0 - float(index) * 11.0), accent, false)
		marker.rotation.z = 0.08

func _add_palm(position_value: Vector3) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.12
	trunk_mesh.bottom_radius = 0.20
	trunk_mesh.height = 5.2
	trunk.mesh = trunk_mesh
	trunk.material_override = wood
	trunk.position = position_value + Vector3(0.0, 2.6, 0.0)
	level_root.add_child(trunk)
	var leaf_material := _material(Color("#397c69"), 0.78)
	for index in range(6):
		var leaf := MeshInstance3D.new()
		var leaf_mesh := CapsuleMesh.new()
		leaf_mesh.radius = 0.16
		leaf_mesh.height = 3.0
		leaf.mesh = leaf_mesh
		leaf.material_override = leaf_material
		leaf.position = position_value + Vector3(cos(float(index) * TAU / 6.0) * 1.0, 5.1, sin(float(index) * TAU / 6.0) * 1.0)
		leaf.rotation.z = -0.72 * cos(float(index) * TAU / 6.0)
		leaf.rotation.x = 0.72 * sin(float(index) * TAU / 6.0)
		level_root.add_child(leaf)

func _add_billboard(text_value: String, position_value: Vector3) -> void:
	var sign_body := _visual_box(level_root, "Venue billboard", Vector3(8.0, 1.5, 0.26), position_value, dark_concrete)
	var label := Label3D.new()
	label.text = text_value
	label.font_size = 40
	label.pixel_size = 0.012
	label.modulate = Color("#fff0d6")
	label.position = position_value + Vector3(0.0, 0.0, -0.15)
	label.rotation.y = PI
	level_root.add_child(label)

func _build_lighting_props(venue_id: int) -> void:
	for index in range(6):
		var z := -16.0 - float(index) * 26.0
		var fixture := OmniLight3D.new()
		fixture.name = "Skatepark sodium light"
		fixture.position = Vector3(0.0, 5.8, z)
		fixture.light_color = Color("#ffd8a2") if venue_id != 1 else Color("#b7e5ef")
		fixture.light_energy = 1.0
		fixture.omni_range = 16.0
		fixture.shadow_enabled = index == 0
		level_root.add_child(fixture)
	var finish := Label3D.new()
	finish.name = "Finish banner"
	finish.text = "KEEP ROLLING  /  NEON PUSH"
	finish.font_size = 56
	finish.pixel_size = 0.012
	finish.modulate = VENUE_ACCENTS[venue_id]
	finish.position = Vector3(0.0, 5.5, -135.0)
	finish.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	level_root.add_child(finish)
