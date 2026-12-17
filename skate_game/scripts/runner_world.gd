extends Node3D

const CHUNK_LENGTH := 36.0
const CHUNK_COUNT := 7
const RECYCLE_DISTANCE := CHUNK_LENGTH * 2.0
const LANE_WIDTH := 2.72
const LANE_X := [-LANE_WIDTH, 0.0, LANE_WIDTH]

var chunks: Array[Node3D] = []
var obstacle_records: Array[Dictionary] = []
var coin_records: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var generation_index := 0
var difficulty := 0.0

var asphalt: StandardMaterial3D
var sidewalk: StandardMaterial3D
var curb: StandardMaterial3D
var lane_paint: StandardMaterial3D
var concrete: StandardMaterial3D
var brick: StandardMaterial3D
var glass_a: StandardMaterial3D
var glass_b: StandardMaterial3D
var metal: StandardMaterial3D
var gold: StandardMaterial3D
var teal: StandardMaterial3D
var coral: StandardMaterial3D
var violet: StandardMaterial3D
var lamp_glow: StandardMaterial3D

func build() -> void:
	rng.randomize()
	_build_materials()
	for index in range(CHUNK_COUNT):
		var chunk := Node3D.new()
		chunk.name = "StreetChunk_%02d" % index
		add_child(chunk)
		chunks.append(chunk)
		chunk.position = Vector3(0.0, 0.0, -1.0 - float(index) * CHUNK_LENGTH)
		_build_chunk(chunk, 0.0)

func reset_world() -> void:
	generation_index = 0
	difficulty = 0.0
	for index in range(chunks.size()):
		var chunk := chunks[index]
		chunk.position = Vector3(0.0, 0.0, -1.0 - float(index) * CHUNK_LENGTH)
		_build_chunk(chunk, 0.0)

func advance(delta: float, speed: float, difficulty_value: float) -> void:
	difficulty = difficulty_value
	for chunk in chunks:
		chunk.position.z += speed * delta
		if chunk.position.z > RECYCLE_DISTANCE:
			var farthest_z := 0.0
			for other in chunks:
				if other != chunk:
					farthest_z = minf(farthest_z, other.position.z)
			chunk.position.z = farthest_z - CHUNK_LENGTH
			_build_chunk(chunk, difficulty)
	for record in coin_records:
		var coin := record.get("node") as Node3D
		if is_instance_valid(coin):
			coin.rotation.y += delta * 2.8
			coin.rotation.z = sin(Time.get_ticks_msec() * 0.002 + coin.position.z) * 0.10

func get_obstacle_records() -> Array[Dictionary]:
	return obstacle_records

func get_coin_records() -> Array[Dictionary]:
	return coin_records

func _build_materials() -> void:
	asphalt = _mat(Color("#343a43"), 0.94)
	asphalt.albedo_texture = _noise_texture(71, Color("#252a31"), Color("#596069"), 128)
	asphalt.uv1_scale = Vector3(7.0, 1.0, 25.0)

	sidewalk = _mat(Color("#c0b9aa"), 0.94)
	sidewalk.albedo_texture = _noise_texture(72, Color("#9b9a92"), Color("#d3cbb9"), 128)
	sidewalk.uv1_scale = Vector3(5.0, 1.0, 20.0)

	curb = _mat(Color("#e1d6c2"), 0.86)
	lane_paint = _mat(Color("#e7d8bb"), 0.52, 0.0, Color("#a78a5c"), 0.12)
	concrete = _mat(Color("#8d9292"), 0.90)
	concrete.albedo_texture = _noise_texture(73, Color("#6e7778"), Color("#b4b7b1"), 128)
	concrete.uv1_scale = Vector3(4.0, 1.0, 6.0)

	brick = _mat(Color("#a86f5a"), 0.94)
	brick.albedo_texture = _brick_texture()
	brick.uv1_scale = Vector3(3.0, 1.0, 8.0)

	glass_a = _mat(Color("#35596a"), 0.32, 0.22, Color("#3c91aa"), 0.20)
	glass_b = _mat(Color("#e3b779"), 0.30, 0.08, Color("#e3b779"), 0.22)
	metal = _mat(Color("#35414a"), 0.34, 0.78)
	gold = _mat(Color("#f1c65c"), 0.24, 0.62, Color("#f3c45c"), 0.60)
	teal = _mat(Color("#51c9b4"), 0.42, 0.12, Color("#2cbda8"), 0.30)
	coral = _mat(Color("#ed765f"), 0.44, 0.05, Color("#d95c4e"), 0.22)
	violet = _mat(Color("#9b83c9"), 0.42, 0.10, Color("#8261bd"), 0.30)
	lamp_glow = _mat(Color("#ffe2a5"), 0.25, 0.0, Color("#ffc86e"), 1.2)

func _noise_texture(seed_value: int, low_color: Color, high_color: Color, size: int = 128) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.52
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var value := clampf(0.5 + noise.get_noise_2d(float(x), float(y)) * 0.36, 0.0, 1.0)
			var grain := sin(float(x) * 2.31 + float(y) * 5.17) * 0.025
			image.set_pixel(x, y, low_color.lerp(high_color, clampf(value + grain, 0.0, 1.0)))
	return ImageTexture.create_from_image(image)

func _brick_texture() -> Texture2D:
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 74
	noise.frequency = 0.08
	for y in range(128):
		for x in range(128):
			var row := int(y / 32)
			var stagger := 32 if row % 2 == 1 else 0
			var local_x := posmod(x + stagger, 64)
			var mortar := (y % 32 < 4) or local_x < 4
			if mortar:
				image.set_pixel(x, y, Color("#574d48"))
			else:
				var variation := clampf(0.5 + noise.get_noise_2d(float(x), float(y)) * 0.24, 0.0, 1.0)
				image.set_pixel(x, y, Color("#754b40").lerp(Color("#c08068"), variation))
	return ImageTexture.create_from_image(image)

func _build_landmark_set(parent: Node3D, block_id: int) -> void:
	var accent: Material = [coral, teal, violet, gold][block_id % 4]
	match block_id % 4:
		0:
			# Compact market frontage: striped awning, windows and stacked crates.
			var market_x := -7.1
			_box(parent, Vector3(3.4, 3.2, 0.24), Vector3(market_x, 1.55, -18.0), brick)
			_box(parent, Vector3(3.0, 1.25, 0.10), Vector3(market_x, 1.35, -17.82), glass_a)
			_box(parent, Vector3(3.6, 0.16, 0.88), Vector3(market_x, 2.46, -17.4), accent)
			for stripe in range(6):
				var stripe_x := market_x - 1.35 + float(stripe) * 0.54
				_box(parent, Vector3(0.26, 0.16, 0.90), Vector3(stripe_x, 2.47, -17.35), coral if stripe % 2 == 0 else gold)
			_box(parent, Vector3(3.2, 0.12, 0.88), Vector3(market_x, 2.02, -17.0), metal)
			for crate_index in range(3):
				_box(parent, Vector3(0.46, 0.42, 0.44), Vector3(-8.1 + float(crate_index) * 0.54, 0.24, -12.5), brick if crate_index % 2 == 0 else gold)
		1:
			# Plaza block: tall foliage stays on the left; the right side uses low
			# furniture so the camera's approach view to the right lane stays clear.
			var plaza_tree_x := -6.8
			_cylinder(parent, 0.14, 2.7, Vector3(plaza_tree_x, 1.28, -17.0), brick)
			var canopy := SphereMesh.new()
			canopy.radius = 0.82
			canopy.height = 1.35
			canopy.radial_segments = 8
			canopy.rings = 5
			_mesh(parent, canopy, teal, Vector3(plaza_tree_x, 3.0, -17.0))
			_box(parent, Vector3(1.5, 0.10, 0.42), Vector3(plaza_tree_x, 0.48, -25.0), brick)
			_box(parent, Vector3(1.55, 0.08, 0.44), Vector3(plaza_tree_x, 0.34, -25.0), metal)
			_box(parent, Vector3(0.72, 0.62, 0.70), Vector3(6.4, 0.31, -15.0), concrete)
			_cylinder(parent, 0.20, 0.50, Vector3(6.4, 0.79, -15.0), violet)
		2:
			# Workshop/loading dock: ribbed shutter, service pipes and bollards.
			var dock_x := -7.0
			_box(parent, Vector3(3.6, 3.2, 0.28), Vector3(dock_x, 1.55, -18.0), concrete)
			for shutter_line in range(10):
				var shutter_y := 0.35 + float(shutter_line) * 0.24
				_box(parent, Vector3(3.15, 0.035, 0.06), Vector3(dock_x, shutter_y, -17.80), metal)
			for pipe_x in [-8.25, -5.75]:
				_cylinder(parent, 0.055, 3.4, Vector3(pipe_x, 1.7, -17.64), gold)
			for bollard_index in range(3):
				var bollard_x := 5.4 + float(bollard_index) * 0.62
				_cylinder(parent, 0.10, 0.72, Vector3(bollard_x, 0.36, -21.0), coral)
		_:
			# Transit stop: low kiosk and illuminated wayfinding; right-side props
			# stay below the camera's obstacle sightline.
			_box(parent, Vector3(1.1, 2.2, 0.16), Vector3(-7.3, 1.05, -18.0), metal)
			_box(parent, Vector3(0.84, 1.45, 0.06), Vector3(-7.3, 1.06, -17.88), glass_b)
			_box(parent, Vector3(1.34, 0.18, 0.28), Vector3(-7.3, 2.20, -17.80), accent)
			for post_x in [6.65, 7.45]:
				_box(parent, Vector3(0.06, 2.0, 0.06), Vector3(post_x, 1.0, -18.0), metal)
			_box(parent, Vector3(1.12, 0.72, 0.10), Vector3(7.05, 2.05, -18.0), glass_a)
			_box(parent, Vector3(1.28, 0.12, 0.22), Vector3(7.05, 2.45, -18.0), accent)

func _mat(color: Color, roughness: float = 0.8, metallic_value: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic_value
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material

func _build_chunk(chunk: Node3D, challenge: float) -> void:
	_remove_chunk_records(chunk)
	var old_content := chunk.get_node_or_null("Content")
	if old_content != null:
		chunk.remove_child(old_content)
		old_content.queue_free()
	var content := Node3D.new()
	content.name = "Content"
	chunk.add_child(content)
	generation_index += 1
	_build_road(content)
	_build_city_edge(content)
	_build_street_details(content)
	_build_landmark_set(content, generation_index)
	_build_wave_set(content, challenge, generation_index)

func _remove_chunk_records(chunk: Node3D) -> void:
	var keep_obstacles: Array[Dictionary] = []
	for record in obstacle_records:
		if record.get("chunk") != chunk:
			keep_obstacles.append(record)
	obstacle_records = keep_obstacles
	var keep_coins: Array[Dictionary] = []
	for record in coin_records:
		if record.get("chunk") != chunk:
			keep_coins.append(record)
	coin_records = keep_coins

func _mesh(parent: Node3D, mesh_value: Mesh, material: Material, position_value: Vector3 = Vector3.ZERO, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh_value
	instance.material_override = material
	instance.position = position_value
	instance.rotation = rotation_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance

func _box(parent: Node3D, size_value: Vector3, position_value: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_value := BoxMesh.new()
	mesh_value.size = size_value
	return _mesh(parent, mesh_value, material, position_value, rotation_value)

func _cylinder(parent: Node3D, radius: float, height: float, position_value: Vector3, material: Material, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh_value := CylinderMesh.new()
	mesh_value.top_radius = radius
	mesh_value.bottom_radius = radius
	mesh_value.height = height
	mesh_value.radial_segments = 16
	return _mesh(parent, mesh_value, material, position_value, rotation_value)

func _build_road(parent: Node3D) -> void:
	_box(parent, Vector3(8.25, 0.24, CHUNK_LENGTH), Vector3(0.0, -0.14, -CHUNK_LENGTH * 0.5), asphalt)
	_box(parent, Vector3(2.0, 0.22, CHUNK_LENGTH), Vector3(-5.12, -0.15, -CHUNK_LENGTH * 0.5), sidewalk)
	_box(parent, Vector3(2.0, 0.22, CHUNK_LENGTH), Vector3(5.12, -0.15, -CHUNK_LENGTH * 0.5), sidewalk)
	_box(parent, Vector3(0.22, 0.32, CHUNK_LENGTH), Vector3(-4.12, -0.07, -CHUNK_LENGTH * 0.5), curb)
	_box(parent, Vector3(0.22, 0.32, CHUNK_LENGTH), Vector3(4.12, -0.07, -CHUNK_LENGTH * 0.5), curb)
	_box(parent, Vector3(26.0, 0.12, CHUNK_LENGTH), Vector3(0.0, -0.31, -CHUNK_LENGTH * 0.5), _mat(Color("#687a73"), 1.0))
	for divider_x in [-LANE_WIDTH * 0.5, LANE_WIDTH * 0.5]:
		for dash in range(6):
			var z := -2.5 - float(dash) * 5.8
			_box(parent, Vector3(0.045, 0.018, 1.75), Vector3(divider_x, 0.004, z), lane_paint)
	for mark in range(5):
		var z := -5.0 - float(mark) * 7.0
		_box(parent, Vector3(0.10, 0.018, 1.4), Vector3(0.0, 0.005, z), _mat(Color("#58616b"), 0.9))
	# Manholes, repair patches and drain grates repeat on a deliberate cadence.
	for cover_z in [-2.0, -12.0, -22.0, -32.0]:
		var manhole := CylinderMesh.new()
		manhole.top_radius = 0.34
		manhole.bottom_radius = 0.34
		manhole.height = 0.028
		manhole.radial_segments = 24
		_mesh(parent, manhole, metal, Vector3(-3.32, 0.006, cover_z))
		for grate_index in range(4):
			_box(parent, Vector3(0.42, 0.012, 0.025), Vector3(3.42, 0.008, cover_z - 0.15 + float(grate_index) * 0.10), gold)
	for patch_z in [-7.0, -18.0, -29.0]:
		_box(parent, Vector3(1.35, 0.012, 0.48), Vector3(3.25, 0.002, patch_z), concrete)
		_box(parent, Vector3(0.08, 0.015, 0.54), Vector3(3.25, 0.006, patch_z), asphalt)

func _build_city_edge(parent: Node3D) -> void:
	# Tall facades remain only on the far left side. The right side stays open so
	# the camera never looks through a building to read the obstacle lanes.
	var theme := generation_index % 4
	var wall_colors := [Color("#7c7775"), Color("#4c6871"), Color("#9a765e"), Color("#62617d")]
	var window_material: Material = [glass_a, glass_b, teal, violet][theme]
	var side := -1.0
	var x := side * (11.1 + rng.randf_range(0.0, 0.8))
	var width := rng.randf_range(4.1, 5.2)
	var height := rng.randf_range(6.0, 9.0)
	var building_material := _mat(wall_colors[theme].darkened(rng.randf_range(0.0, 0.16)), 0.92)
	var facade_z := -2.82
	_box(parent, Vector3(width, height, 30.0), Vector3(x, height * 0.5 - 0.12, -18.0), building_material)
	for floor_index in range(1, 4):
		var window_y := 0.80 + float(floor_index) * (height / 4.5)
		for window_index in range(3):
			var window_x := x + (float(window_index) - 1.0) * (width * 0.29)
			_box(parent, Vector3(0.68, 0.82, 0.055), Vector3(window_x, window_y, facade_z - 0.035), metal)
			_box(parent, Vector3(0.54, 0.67, 0.035), Vector3(window_x, window_y, facade_z - 0.075), window_material)
			_box(parent, Vector3(0.72, 0.07, 0.10), Vector3(window_x, window_y - 0.42, facade_z - 0.10), curb)
			_box(parent, Vector3(0.07, 0.82, 0.08), Vector3(window_x - 0.31, window_y, facade_z - 0.09), curb)
			_box(parent, Vector3(0.07, 0.82, 0.08), Vector3(window_x + 0.31, window_y, facade_z - 0.09), curb)
		_box(parent, Vector3(width * 1.02, 0.13, 0.18), Vector3(x, window_y - 0.57, facade_z - 0.12), metal)
	var balcony_x := x - width * 0.28
	var balcony_y := 2.05 + height * 0.42
	_box(parent, Vector3(1.55, 0.10, 0.62), Vector3(balcony_x, balcony_y, facade_z - 0.28), metal)
	_box(parent, Vector3(1.55, 0.07, 0.08), Vector3(balcony_x, balcony_y + 0.34, facade_z - 0.55), curb)
	for rail_x in [-0.70, 0.0, 0.70]:
		_box(parent, Vector3(0.045, 0.36, 0.045), Vector3(balcony_x + rail_x, balcony_y + 0.18, facade_z - 0.55), metal)
	_box(parent, Vector3(0.62, 0.34, 0.30), Vector3(x + width * 0.29, 2.22, facade_z - 0.24), metal)
	_box(parent, Vector3(0.48, 0.22, 0.06), Vector3(x + width * 0.29, 2.22, facade_z - 0.42), glass_a)
	var sign_material: Material = [coral, teal, violet, gold][theme]
	_box(parent, Vector3(width * 0.62, 0.58, 0.24), Vector3(x, 1.48, facade_z - 0.26), sign_material)
	_box(parent, Vector3(width * 0.68, 0.08, 0.28), Vector3(x, 1.16, facade_z - 0.30), metal)

func _build_street_details(parent: Node3D) -> void:
	for side in [-1.0, 1.0]:
		for lamp_index in range(2):
			var z := -6.0 - float(lamp_index) * 22.0
			var x: float = side * 5.65
			_cylinder(parent, 0.075, 3.8, Vector3(x, 1.82, z), metal)
			_box(parent, Vector3(0.48, 0.10, 0.18), Vector3(x - side * 0.20, 3.65, z), metal, Vector3(0.0, 0.0, side * 0.16))
			_box(parent, Vector3(0.34, 0.08, 0.20), Vector3(x - side * 0.36, 3.55, z), lamp_glow)
			_cylinder(parent, 0.045, 0.24, Vector3(x, 3.45, z), gold)
		var prop_z := -14.0 - float(side > 0.0) * 8.0
		_box(parent, Vector3(0.72, 0.74, 0.68), Vector3(side * 5.22, 0.27, prop_z), metal)
		_box(parent, Vector3(0.76, 0.08, 0.72), Vector3(side * 5.22, 0.68, prop_z), teal)
		# Bench, backrest and feet.
		_box(parent, Vector3(1.48, 0.10, 0.42), Vector3(side * 5.55, 0.46, -27.0), brick)
		_box(parent, Vector3(1.48, 0.10, 0.42), Vector3(side * 5.55, 0.86, -27.12), brick)
		_box(parent, Vector3(1.52, 0.07, 0.46), Vector3(side * 5.55, 0.34, -27.0), metal)
		for leg_x in [-0.58, 0.58]:
			_box(parent, Vector3(0.08, 0.48, 0.08), Vector3(side * 5.55 + leg_x, 0.20, -27.0), metal)
		var planter_x: float = side * 5.92
		_box(parent, Vector3(0.62, 0.34, 0.80), Vector3(planter_x, 0.16, -8.0), concrete)
		_cylinder(parent, 0.22, 0.54, Vector3(planter_x, 0.56, -8.0), teal)
		_cylinder(parent, 0.18, 0.42, Vector3(planter_x - side * 0.16, 0.52, -8.15), violet)
		_box(parent, Vector3(0.10, 1.35, 2.9), Vector3(side * 7.05, 1.05, -17.0), [coral, teal, violet, gold][generation_index % 4])
		_box(parent, Vector3(0.12, 0.10, 3.05), Vector3(side * 7.05, 1.78, -17.0), curb)
		_box(parent, Vector3(0.12, 0.12, 0.32), Vector3(side * 7.05, 1.12, -16.2), gold)
		_box(parent, Vector3(0.12, 0.12, 0.32), Vector3(side * 7.05, 0.85, -18.0), coral)

func _build_wave_set(parent: Node3D, challenge: float, seed_index: int) -> void:
	# Hand-authored obstacle rhythms: every wave leaves at least one clean lane,
	# with readable alternation between jump, slide, grind and ramp challenges.
	var layouts: Array = [
		[
			{"lane": 1, "kind": "jump", "coin_lane": 0},
			{"lane": 0, "kind": "slide", "coin_lane": 2},
			{"lane": 2, "kind": "rail", "coin_lane": 1}
		],
		[
			{"lane": 0, "kind": "wall", "coin_lane": 1},
			{"lane": 2, "kind": "ramp", "coin_lane": 0},
			{"lane": 1, "kind": "slide", "coin_lane": 2}
		],
		[
			{"lane": 2, "kind": "jump", "coin_lane": 0},
			{"lane": 1, "kind": "rail", "coin_lane": 2},
			{"lane": 0, "kind": "ramp", "coin_lane": 1}
		],
		[
			{"lane": 1, "kind": "slide", "coin_lane": 0},
			{"lane": 0, "kind": "jump", "coin_lane": 2},
			{"lane": 2, "kind": "wall", "coin_lane": 1}
		],
		[
			{"lane": 0, "kind": "ramp", "coin_lane": 2},
			{"lane": 2, "kind": "jump", "coin_lane": 1},
			{"lane": 1, "kind": "rail", "coin_lane": 0}
		]
	]
	var layout: Array = layouts[posmod(seed_index - 1, layouts.size())]
	for wave in range(layout.size()):
		var data: Dictionary = layout[wave]
		var z := -7.0 - float(wave) * 10.4
		var lane := int(data["lane"])
		var kind := str(data["kind"])
		_add_obstacle(parent, lane, z, kind)
		_add_coin_line(parent, int(data["coin_lane"]), z - 2.0, 5)
		if challenge > 0.72 and wave == 1:
			# A late-run two-lane gate always leaves the third lane open.
			var second_lane := (lane + 1) % 3
			_add_obstacle(parent, second_lane, z - 0.45, "jump" if kind != "jump" else "slide")
		if wave == 2 and seed_index % 2 == 0:
			_add_coin_line(parent, (lane + 2) % 3, z - 5.5, 3)

func _add_obstacle(parent: Node3D, lane: int, z: float, kind: String) -> void:
	var root := Node3D.new()
	root.name = "Obstacle_" + kind.to_upper()
	root.position = Vector3(float(LANE_X[lane]), 0.0, z)
	parent.add_child(root)
	match kind:
		"jump":
			# A high-contrast construction barrier with reflective diagonal tape.
			_box(root, Vector3(2.12, 0.74, 0.48), Vector3(0.0, 0.38, 0.0), coral)
			for stripe in range(6):
				var sx := -0.90 + float(stripe) * 0.36
				_box(root, Vector3(0.13, 0.76, 0.52), Vector3(sx, 0.38, -0.01), gold if stripe % 2 == 0 else metal, Vector3(0.0, 0.0, 0.16))
			_box(root, Vector3(2.24, 0.11, 0.58), Vector3(0.0, 0.78, 0.0), metal)
			for bolt_x in [-0.98, 0.98]:
				_cylinder(root, 0.055, 0.05, Vector3(bolt_x, 0.78, -0.30), gold, Vector3(PI * 0.5, 0.0, 0.0))
		"slide":
			_box(root, Vector3(2.24, 0.36, 0.40), Vector3(0.0, 1.66, 0.0), violet)
			_box(root, Vector3(0.16, 1.75, 0.20), Vector3(-1.02, 0.93, 0.0), metal)
			_box(root, Vector3(0.16, 1.75, 0.20), Vector3(1.02, 0.93, 0.0), metal)
			_box(root, Vector3(2.38, 0.12, 0.5), Vector3(0.0, 1.91, 0.0), gold)
		"wall":
			_box(root, Vector3(2.18, 1.88, 0.82), Vector3(0.0, 0.94, 0.0), brick)
			_box(root, Vector3(2.28, 0.18, 0.90), Vector3(0.0, 1.92, 0.0), metal)
			_box(root, Vector3(0.20, 1.82, 0.05), Vector3(-0.52, 0.95, -0.44), gold)
			_box(root, Vector3(0.20, 1.82, 0.05), Vector3(0.52, 0.95, -0.44), gold)
		"rail":
			_cylinder(root, 0.065, 4.0, Vector3(0.0, 0.48, -0.10), gold, Vector3(PI * 0.5, 0.0, 0.0))
			for support_z in [-1.8, 1.6]:
				_cylinder(root, 0.055, 0.42, Vector3(0.0, 0.22, support_z), metal)
				_box(root, Vector3(0.44, 0.08, 0.32), Vector3(0.0, 0.04, support_z), metal)
			_cylinder(root, 0.082, 0.12, Vector3(0.0, 0.48, -2.05), coral, Vector3(PI * 0.5, 0.0, 0.0))
			_cylinder(root, 0.082, 0.12, Vector3(0.0, 0.48, 1.85), coral, Vector3(PI * 0.5, 0.0, 0.0))
		"ramp":
			# Forward means negative Z in the runner; positive X rotation raises
			# the far/forward lip so the skater climbs the ramp instead of hitting
			# its steep rear face.
			var ramp_angle := 0.22
			_box(root, Vector3(2.16, 0.42, 2.65), Vector3(0.0, 0.19, -0.2), teal, Vector3(ramp_angle, 0.0, 0.0))
			_box(root, Vector3(2.08, 0.08, 2.24), Vector3(0.0, 0.39, -0.34), gold, Vector3(ramp_angle, 0.0, 0.0))
			_box(root, Vector3(0.12, 0.38, 2.45), Vector3(-1.08, 0.18, -0.20), coral, Vector3(ramp_angle, 0.0, 0.0))
			_box(root, Vector3(0.12, 0.38, 2.45), Vector3(1.08, 0.18, -0.20), coral, Vector3(ramp_angle, 0.0, 0.0))
			_box(root, Vector3(2.22, 0.11, 0.20), Vector3(0.0, 0.50, -1.35), metal)
			# Grip ribs are tactile strips across the ramp face.
			for rib_index in range(5):
				var rib_z := -1.12 + float(rib_index) * 0.44
				_box(root, Vector3(1.82, 0.025, 0.035), Vector3(0.0, 0.49, rib_z), metal, Vector3(ramp_angle, 0.0, 0.0))
	root.set_meta("lane", lane)
	root.set_meta("kind", kind)
	root.set_meta("resolved", false)
	obstacle_records.append({"node": root, "chunk": parent.get_parent(), "lane": lane, "kind": kind})

func _add_coin_line(parent: Node3D, lane: int, start_z: float, count: int) -> void:
	for index in range(count):
		var coin := Node3D.new()
		coin.name = "Coin"
		coin.position = Vector3(float(LANE_X[lane]), 0.88, start_z - float(index) * 0.86)
		parent.add_child(coin)
		var coin_mesh := CylinderMesh.new()
		coin_mesh.top_radius = 0.22
		coin_mesh.bottom_radius = 0.22
		coin_mesh.height = 0.075
		coin_mesh.radial_segments = 24
		_mesh(coin, coin_mesh, gold, Vector3.ZERO, Vector3(PI * 0.5, 0.0, 0.0))
		var center := SphereMesh.new()
		center.radius = 0.08
		center.height = 0.08
		_mesh(coin, center, lamp_glow, Vector3(0.0, 0.0, -0.045))
		coin.set_meta("collected", false)
		coin_records.append({"node": coin, "chunk": parent.get_parent(), "lane": lane})
