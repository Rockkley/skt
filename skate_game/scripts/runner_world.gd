extends Node3D

const CHUNK_LENGTH := 36.0
const CHUNK_COUNT := 7
const RECYCLE_DISTANCE := CHUNK_LENGTH * 2.0
const LANE_WIDTH := 2.72
const LANE_X := [-LANE_WIDTH, 0.0, LANE_WIDTH]
const CROSSING_EDGE_X := 7.45
const CROSSING_SPEED := 5.0
const CROSSING_ACTIVATION_Z := -23.0
const SOCIAL_OBSTACLE_MIN_INTERVAL := 48.0
const MAX_ACTIVE_SOCIAL_OBSTACLES := 1
const SOCIAL_OBSTACLE_CHANCE := 0.18
const STAIR_STEP_COUNT := 8
const STAIR_STEP_HEIGHT := 0.22
const STAIR_STEP_DEPTH := 0.72
const STAIR_ENTRY_EDGE_Z := 3.60
const STAIR_RUN_LENGTH := STAIR_STEP_COUNT * STAIR_STEP_DEPTH
const STAIR_EXIT_HEIGHT := -STAIR_STEP_COUNT * STAIR_STEP_HEIGHT
const STAIR_PIT_WIDTH := 10.9
const STAIR_COLLISION_AFTER_LIP := 0.0
const STAIR_CONTACT_AFTER_LIP := 0.30
const STAIR_DROP_HEIGHT := STAIR_STEP_HEIGHT * float(STAIR_STEP_COUNT)
const STAIR_ORIGIN_REBASE_INTERVAL := 2
const STAIR_CLEARANCE_AFTER_LAST_STEP := 0.65
const STAIR_JUMP_RUNOUT_DISTANCE := 1.35

var chunks: Array[Node3D] = []
var obstacle_records: Array[Dictionary] = []
var coin_records: Array[Dictionary] = []
var rng := RandomNumberGenerator.new()
var generation_index := 0
var pending_chunk_builds: Array[Dictionary] = []
var chunk_build_worker_active := false
var chunk_build_revision := 0
var difficulty := 0.0
var distance_travelled := 0.0
var last_social_spawn_distance := -SOCIAL_OBSTACLE_MIN_INTERVAL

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
var pavers: StandardMaterial3D
var plaza_surface: StandardMaterial3D
var skatepark_surface: StandardMaterial3D
var tile_joint: StandardMaterial3D
var micro_grain_texture: Texture2D
var shared_pbr_maps: Dictionary = {}
var imported_pbr_material_cache: Dictionary = {}
var facade_textures: Array[Texture2D] = []
var facade_materials: Array[StandardMaterial3D] = []
var edge_wear_texture: Texture2D
var bench_wood: StandardMaterial3D
var ramp_top_material: StandardMaterial3D
var district_sequence: Array[int] = [0, 1, 2, 3]
var run_seed: int = 0
var super_jump_pending := false
var super_jump_root: Node3D
var super_jump_marker: Node3D
var super_jump_approach_marker: Node3D
var super_jump_cleared := false
var next_traversal_kind := "stairs"
var current_terrain_level: int = 0
var terrain_generation_level: int = 0
var terrain_origin_level: int = 0
var pending_origin_rebase_y: float = 0.0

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
	chunk_build_revision += 1
	pending_chunk_builds.clear()
	current_terrain_level = 0
	terrain_generation_level = 0
	terrain_origin_level = 0
	pending_origin_rebase_y = 0.0
	var previous_seed := run_seed
	rng.randomize()
	run_seed = int(rng.seed)
	if run_seed == previous_seed:
		run_seed += 1
	rng.seed = run_seed
	district_sequence = [0, 1, 2, 3]
	district_sequence.shuffle()
	generation_index = 0
	difficulty = 0.0
	distance_travelled = 0.0
	last_social_spawn_distance = -SOCIAL_OBSTACLE_MIN_INTERVAL
	super_jump_pending = false
	super_jump_cleared = false
	next_traversal_kind = "stairs"
	if is_instance_valid(super_jump_root):
		super_jump_root.queue_free()
	super_jump_root = null
	super_jump_marker = null
	super_jump_approach_marker = null
	for record in obstacle_records:
		var node := record.get("node") as Node3D
		if is_instance_valid(node) and node.get_parent() == self:
			node.queue_free()
	obstacle_records.clear()
	coin_records.clear()
	for index in range(chunks.size()):
		var chunk := chunks[index]
		chunk.visible = true
		chunk.position = Vector3(0.0, 0.0, -1.0 - float(index) * CHUNK_LENGTH)
		_build_chunk(chunk, 0.0)

func advance(delta: float, speed: float, difficulty_value: float) -> void:
	difficulty = difficulty_value
	distance_travelled += speed * delta
	for chunk in chunks:
		chunk.position.z += speed * delta
		if chunk.position.z > RECYCLE_DISTANCE:
			var farthest_z := 0.0
			for other in chunks:
				if other != chunk:
					farthest_z = minf(farthest_z, other.position.z)
			chunk.position.z = farthest_z - CHUNK_LENGTH
			_queue_chunk_rebuild(chunk, difficulty)
	for record in coin_records:
		var coin := record.get("node") as Node3D
		if is_instance_valid(coin):
			coin.rotation.y += delta * 2.8
			coin.rotation.z = sin(Time.get_ticks_msec() * 0.002 + coin.position.z) * 0.10
	for record in obstacle_records:
		var crossing_kind := str(record.get("kind", ""))
		if crossing_kind not in ["pedestrian", "rolling_stroller"]:
			continue
		var crossing := record.get("node") as Node3D
		if not is_instance_valid(crossing) or bool(crossing.get_meta("crossing_finished", false)) or bool(crossing.get_meta("falling", false)):
			continue
		# Do not let a crossing finish while it is still far ahead of the camera.
		# Its timer starts only when the moving section reaches the playable view.
		if not bool(crossing.get_meta("crossing_started", false)):
			if crossing.global_position.z < CROSSING_ACTIVATION_Z:
				continue
			crossing.set_meta("crossing_started", true)
		var direction := float(crossing.get_meta("move_direction", 1.0))
		var crossing_speed := float(crossing.get_meta("crossing_speed", CROSSING_SPEED))
		crossing.position.x += direction * crossing_speed * delta
		if crossing_kind == "pedestrian":
			var walk_clock := float(crossing.get_meta("walk_clock", 0.0)) + delta * 10.5
			crossing.set_meta("walk_clock", walk_clock)
			var walk_swing := sin(walk_clock) * 0.39
			var fall_pivot := crossing.get_node_or_null("FallPivot") as Node3D
			var left_leg := crossing.get_node_or_null("FallPivot/WalkLeftLeg") as Node3D
			var right_leg := crossing.get_node_or_null("FallPivot/WalkRightLeg") as Node3D
			var left_arm := crossing.get_node_or_null("FallPivot/WalkLeftArm") as Node3D
			var right_arm := crossing.get_node_or_null("FallPivot/WalkRightArm") as Node3D
			if is_instance_valid(left_leg):
				left_leg.rotation.z = walk_swing
			if is_instance_valid(right_leg):
				right_leg.rotation.z = -walk_swing
			if is_instance_valid(left_arm):
				left_arm.rotation.z = -walk_swing * 0.30
			if is_instance_valid(right_arm):
				right_arm.rotation.z = walk_swing * 0.30
			if is_instance_valid(fall_pivot):
				fall_pivot.position.y = 1.0 + absf(sin(walk_clock * 2.0)) * 0.022
				fall_pivot.rotation.z = sin(walk_clock) * 0.014
		else:
			# Wheel nodes are cached once at construction; avoid recursive scene-tree
			# searches on every frame for an obstacle that may be off-screen.
			var stroller_wheels: Array = crossing.get_meta("stroller_wheels", [])
			for wheel_value in stroller_wheels:
				var wheel := wheel_value as Node3D
				if is_instance_valid(wheel):
					wheel.rotation.x += direction * delta * 5.5
		var crossing_end_x := float(crossing.get_meta("crossing_end_x", -direction * CROSSING_EDGE_X))
		var reached_end := crossing.position.x >= crossing_end_x if direction > 0.0 else crossing.position.x <= crossing_end_x
		if reached_end:
			crossing.position.x = crossing_end_x
			crossing.set_meta("crossing_finished", true)
			crossing.set_meta("resolved", true)
			crossing.visible = false

func get_obstacle_records() -> Array[Dictionary]:
	return obstacle_records

func get_coin_records() -> Array[Dictionary]:
	return coin_records

func _district_for_generation(index: int) -> int:
	var segment := int(floor(float(maxi(index - 1, 0)) / 4.0))
	return district_sequence[posmod(segment, district_sequence.size())]

func get_current_district() -> String:
	var chunk := _get_chunk_under_player()
	var district := int(chunk.get_meta("district_id", 0)) if is_instance_valid(chunk) else 0
	return ["SAN TELMO", "MARKET QUARTER", "PLAZA DISTRICT", "SKATE PARK"][posmod(district, 4)]

func get_current_surface_type() -> String:
	var chunk := _get_chunk_under_player()
	return str(chunk.get_meta("surface_type", "concrete")) if is_instance_valid(chunk) else "concrete"

func _get_chunk_under_player() -> Node3D:
	var selected: Node3D
	var best_distance := INF
	for chunk in chunks:
		var distance := absf(chunk.position.z - CHUNK_LENGTH * 0.5)
		if distance < best_distance:
			best_distance = distance
			selected = chunk
	return selected

func spawn_super_jump(alternative_lane: int = -1, alternative_kind: String = "") -> bool:
	if chunk_build_worker_active or super_jump_pending or chunks.is_empty():
		return false

	# Place the drop on a chunk at the player's current elevation.
	var spawn_world_z := -48.0
	var carrier: Node3D
	var root_local_z := 0.0
	for chunk in chunks:
		var candidate_local_z := spawn_world_z - chunk.position.z
		var chunk_level := int(chunk.get_meta("terrain_level", current_terrain_level))
		if chunk_level == current_terrain_level and candidate_local_z <= 0.0 and candidate_local_z >= -CHUNK_LENGTH:
			carrier = chunk
			root_local_z = candidate_local_z
			break
	if carrier == null:
		return false
	var content := carrier.get_node_or_null("Content") as Node3D
	if content == null:
		return false
	terrain_generation_level = current_terrain_level + 1

	_clear_stair_drop_lane(carrier, root_local_z)
	_cut_road_for_stair_drop(content, root_local_z)

	var root := Node3D.new()
	root.name = "SuperJumpStaircase"
	root.position = Vector3(0.0, 0.0, root_local_z)
	root.set_meta("feature_type", "stairs")
	content.add_child(root)
	super_jump_root = root
	super_jump_pending = true
	super_jump_cleared = false

	# Future districts are authored one level lower from the moment the drop
	# appears. Their Y transforms stay bounded by the rolling origin below.
	for future_chunk in chunks:
		if future_chunk != carrier and future_chunk.position.z < carrier.position.z:
			future_chunk.set_meta("terrain_level", terrain_generation_level)
			_apply_chunk_terrain_height(future_chunk)

	var stair_side := _mat(Color("#9d998f"), 0.88)
	var stair_front := _mat(Color("#d4cbbb"), 0.90)
	var warning := _mat(Color("#e7a64d"), 0.55, 0.08, Color("#e68d35"), 0.14)
	var retaining := _mat(Color("#777d7b"), 0.88)
	var rail := _mat(Color("#3c464b"), 0.38, 0.66)
	root.set_meta("stair_direction", "down")
	root.set_meta("stair_entry_height", 0.0)
	root.set_meta("stair_exit_height", -STAIR_DROP_HEIGHT)
	root.set_meta("stair_entry_edge_z", STAIR_ENTRY_EDGE_Z)
	root.set_meta("stair_run_length", STAIR_RUN_LENGTH)
	root.set_meta("stair_bottom_z", STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH)
	root.set_meta("collision_after_lip", STAIR_COLLISION_AFTER_LIP)

	# Eight actual descending treads. The top of the first tread is flush
	# with the upper road and the last tread meets the lower street.
	for step in range(STAIR_STEP_COUNT):
		var top_y := -STAIR_STEP_HEIGHT * float(step + 1)
		var z := STAIR_ENTRY_EDGE_Z - STAIR_STEP_DEPTH * 0.5 - float(step) * STAIR_STEP_DEPTH
		var body_height := maxf(top_y + STAIR_DROP_HEIGHT - 0.09, 0.0)
		if body_height > 0.01:
			var body := _box(
				root,
				Vector3(STAIR_PIT_WIDTH - 0.25, body_height, STAIR_STEP_DEPTH),
				Vector3(0.0, -STAIR_DROP_HEIGHT + 0.03 + body_height * 0.5, z),
				stair_side
			)
			body.name = "StairRiser_%02d" % step
		var tread := _box(
			root,
			Vector3(STAIR_PIT_WIDTH - 0.18, 0.06, STAIR_STEP_DEPTH),
			Vector3(0.0, top_y - 0.03, z),
			stair_front
		)
		tread.name = "StairTread_%02d" % step
		tread.set_meta("stair_step_index", step)
		tread.set_meta("stair_step_top", top_y)
		if step % 2 == 0:
			_box(root, Vector3(STAIR_PIT_WIDTH - 0.42, 0.018, 0.045), Vector3(0.0, top_y + 0.008, z - 0.20), warning)

	# Retaining walls make the cut read as a real lower street, not a texture
	# drawn onto the original road plane.
	var wall_length := STAIR_ENTRY_EDGE_Z - (STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH) + 11.0
	var wall_center_z := (STAIR_ENTRY_EDGE_Z + (STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH - 11.0)) * 0.5
	for side in [-1.0, 1.0]:
		_box(root, Vector3(0.24, 1.92, wall_length), Vector3(side * 5.43, -0.96, wall_center_z), retaining)
		_box(root, Vector3(0.32, 0.08, wall_length), Vector3(side * 5.43, 0.02, wall_center_z), rail)

	_build_super_jump_stair_collision(root)

	var marker := Node3D.new()
	marker.name = "SuperJumpTrigger"
	# Start the stair-height profile at the first tread's lip. The damage
	# check happens later, only if the skater actually lands on the steps.
	marker.position = Vector3(0.0, 0.0, STAIR_ENTRY_EDGE_Z - STAIR_COLLISION_AFTER_LIP)
	marker.set_meta("resolved", false)
	root.add_child(marker)
	super_jump_marker = marker
	super_jump_approach_marker = marker
	obstacle_records.append({"node": marker, "chunk": carrier, "lane": -1, "kind": "super_jump"})

	var assist_lane := alternative_lane if alternative_lane >= 0 and alternative_lane <= 2 else rng.randi_range(0, 2)
	var assist_kind := alternative_kind if alternative_kind == "ramp" or alternative_kind == "rail" else ("ramp" if rng.randf() < 0.5 else "rail")
	_add_stair_alternative(root, marker, carrier, assist_lane, assist_kind)

	_lower_downstream_chunk_content(content, root_local_z + STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH)
	next_traversal_kind = "stairs"
	return true


func _add_stair_box_collision(
	parent: StaticBody3D,
	shape_name: String,
	size_value: Vector3,
	position_value: Vector3
) -> CollisionShape3D:
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D_" + shape_name
	var shape := BoxShape3D.new()
	shape.size = size_value
	collision.shape = shape
	collision.position = position_value
	parent.add_child(collision)
	return collision


func _build_super_jump_stair_collision(root: Node3D) -> void:
	var collision_body := StaticBody3D.new()
	collision_body.name = "StairPhysicsCollision"
	collision_body.collision_layer = 1
	collision_body.collision_mask = 0
	collision_body.set_meta("collision_mode", "per_step_boxes")
	root.add_child(collision_body)
	var shape_count := 0
	# Match the visible riser/tread dimensions exactly. Keep each step as an
	# independent box so the sides of the flight do not become a single wall.
	for step in range(STAIR_STEP_COUNT):
		var top_y := -STAIR_STEP_HEIGHT * float(step + 1)
		var z := STAIR_ENTRY_EDGE_Z - STAIR_STEP_DEPTH * 0.5 - float(step) * STAIR_STEP_DEPTH
		var body_height := maxf(top_y + STAIR_DROP_HEIGHT - 0.09, 0.0)
		if body_height > 0.01:
			_add_stair_box_collision(
				collision_body,
				"Riser_%02d" % step,
				Vector3(STAIR_PIT_WIDTH - 0.25, body_height, STAIR_STEP_DEPTH),
				Vector3(0.0, -STAIR_DROP_HEIGHT + 0.03 + body_height * 0.5, z)
			)
			shape_count += 1
		_add_stair_box_collision(
			collision_body,
			"Tread_%02d" % step,
			Vector3(STAIR_PIT_WIDTH - 0.18, 0.06, STAIR_STEP_DEPTH),
			Vector3(0.0, top_y - 0.03, z)
		)
		shape_count += 1
	var wall_length := STAIR_ENTRY_EDGE_Z - (STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH) + 11.0
	var wall_center_z := (STAIR_ENTRY_EDGE_Z + (STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH - 11.0)) * 0.5
	for side in [-1.0, 1.0]:
		_add_stair_box_collision(
			collision_body,
			"RetainingWall_%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.24, 1.92, wall_length),
			Vector3(side * 5.43, -0.96, wall_center_z)
		)
		shape_count += 1
		_add_stair_box_collision(
			collision_body,
			"WallCap_%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.32, 0.08, wall_length),
			Vector3(side * 5.43, 0.02, wall_center_z)
		)
		shape_count += 1
	collision_body.set_meta("shape_count", shape_count)


func _add_stair_alternative(root: Node3D, marker: Node3D, carrier: Node3D, lane_index: int, kind: String) -> void:
	var lane_x := float(LANE_X[lane_index])
	root.set_meta("stair_alternative_lane", lane_index)
	root.set_meta("stair_alternative_kind", kind)
	root.set_meta("stair_contact_resolved", false)

	if kind == "ramp":
		var ramp := Node3D.new()
		ramp.name = "StairAssistRamp"
		# The kicker sits immediately before the stair lip in one lane.
		ramp.position = Vector3(lane_x, 0.16, STAIR_ENTRY_EDGE_Z + 0.80)
		root.add_child(ramp)
		var ramp_surface := _mat(Color("#2d8e91"), 0.62, 0.04)
		var ramp_edge := _mat(Color("#e6b25d"), 0.52, 0.06)
		_box(ramp, Vector3(2.18, 0.34, 1.78), Vector3.ZERO, ramp_surface, Vector3(0.22, 0.0, 0.0))
		_box(ramp, Vector3(2.22, 0.055, 0.10), Vector3(0.0, 0.17, -0.78), ramp_edge, Vector3(0.22, 0.0, 0.0))
		for stripe in range(4):
			_box(ramp, Vector3(2.00, 0.018, 0.035), Vector3(0.0, 0.19, -0.54 + float(stripe) * 0.34), metal)
		ramp.set_meta("resolved", false)
		ramp.set_meta("lane", lane_index)
		obstacle_records.append({"node": ramp, "chunk": carrier, "lane": lane_index, "kind": "stair_ramp"})
		return

	var rail_length := STAIR_RUN_LENGTH + 0.60
	var rail_angle := -atan2(STAIR_DROP_HEIGHT, STAIR_RUN_LENGTH)
	var rail_center_z := (STAIR_ENTRY_EDGE_Z + (STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH)) * 0.5
	var grind_rail := Node3D.new()
	grind_rail.name = "StairGrindRail"
	grind_rail.position = Vector3(lane_x, 0.08, rail_center_z)
	grind_rail.set_meta("grind_half_length", rail_length * 0.5)
	grind_rail.set_meta("grind_trigger_range", rail_length * 0.5 + 0.55)
	grind_rail.set_meta("is_stair_grind_rail", true)
	grind_rail.set_meta("stair_drop_marker", marker)
	root.add_child(grind_rail)
	var grind_metal := _mat(Color("#a8b6ba"), 0.28, 0.78)
	_box(grind_rail, Vector3(0.11, 0.11, rail_length), Vector3.ZERO, grind_metal, Vector3(rail_angle, 0.0, 0.0))
	for support_z in [-2.15, 0.0, 2.15]:
		var rail_offset_y: float = -sin(rail_angle) * float(support_z)
		# Tall steel stanchions hold the handrail roughly 0.9 m above each tread.
		_box(grind_rail, Vector3(0.14, 1.30, 0.14), Vector3(0.0, rail_offset_y - 0.65, support_z), metal)
		_box(grind_rail, Vector3(0.42, 0.07, 0.34), Vector3(0.0, rail_offset_y - 1.27, support_z), metal)
	_add_static_obstacle_collision(grind_rail, true)
	obstacle_records.append({"node": grind_rail, "chunk": carrier, "lane": lane_index, "kind": "rail"})

func _cut_road_for_stair_drop(content: Node3D, root_local_z: float) -> void:
	var road := content.get_node_or_null("MainRoadSurface") as MeshInstance3D
	if road == null:
		push_warning("STAIR_DROP: main road mesh was not found; visual cut-out could not be made")
		return
	var road_material := road.material_override
	road.visible = false
	road.set_meta("stair_drop_cutout", true)
	var ground := content.get_node_or_null("GroundUnderlay") as MeshInstance3D
	var ground_material: Material = ground.material_override if ground != null else _mat(Color("#687a73"), 1.0)
	if ground != null:
		ground.visible = false
	var details := content.get_node_or_null("RoadSurfaceDetails") as Node3D
	if details != null:
		details.visible = false

	var side_width := (12.6 - STAIR_PIT_WIDTH) * 0.5
	var side_ground_width := (28.0 - STAIR_PIT_WIDTH) * 0.5
	for side in [-1.0, 1.0]:
		var side_road := _box(
			content,
			Vector3(side_width, 0.24, CHUNK_LENGTH),
			Vector3(side * (STAIR_PIT_WIDTH * 0.5 + side_width * 0.5), -0.14, -CHUNK_LENGTH * 0.5),
			road_material
		)
		side_road.name = "StairDropRoadShoulder"
		var side_ground := _box(content, Vector3(side_ground_width, 0.12, CHUNK_LENGTH), Vector3(side * (STAIR_PIT_WIDTH * 0.5 + side_ground_width * 0.5), -0.31, -CHUNK_LENGTH * 0.5), ground_material)
		side_ground.name = "StairDropGroundShoulder"

	var entry_chunk_z := root_local_z + STAIR_ENTRY_EDGE_Z
	var lower_start_chunk_z := root_local_z + STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH

	# Upper approach is flush to the first step. After the final tread, the
	# road stays at the lower elevation for the full remaining chunk length.
	var upper_length := maxf(0.0, -entry_chunk_z)
	if upper_length > 0.05:
		var upper := _box(
			content,
			Vector3(STAIR_PIT_WIDTH, 0.24, upper_length),
			Vector3(0.0, -0.14, entry_chunk_z * 0.5),
			road_material
		)
		upper.name = "StairApproachSurface"

	var lower_length := maxf(0.0, lower_start_chunk_z + CHUNK_LENGTH)
	if lower_length > 0.05:
		var lower := _box(
			content,
			Vector3(STAIR_PIT_WIDTH, 0.24, lower_length),
			Vector3(0.0, -STAIR_DROP_HEIGHT - 0.12, (lower_start_chunk_z - CHUNK_LENGTH) * 0.5),
			road_material
		)
		lower.name = "LowerRoadSurface"
		lower.set_meta("terrain_level", terrain_generation_level)

func spawn_next_traversal_feature() -> String:
	if super_jump_pending:
		return ""
	return "stairs" if spawn_super_jump() else ""

func _lower_downstream_chunk_content(content: Node3D, lower_start_chunk_z: float) -> void:
	for child in content.get_children():
		if not child is Node3D:
			continue
		if child.name in ["SuperJumpStaircase", "PitJumpFeature", "LowerRoadSurface", "StairDropRoadShoulder", "StairDropGroundShoulder", "MainRoadSurface", "GroundUnderlay", "RoadSurfaceDetails"]:
			continue
		var scene_node := child as Node3D
		if scene_node.position.z <= lower_start_chunk_z:
			scene_node.position.y -= STAIR_DROP_HEIGHT


func _clear_stair_drop_lane(
	carrier: Node3D,
	root_local_z: float,
	front_z: float = STAIR_ENTRY_EDGE_Z,
	back_z: float = STAIR_ENTRY_EDGE_Z - STAIR_RUN_LENGTH
) -> void:
	var entry_z := root_local_z + front_z
	var end_z := root_local_z + back_z
	var kept_obstacles: Array[Dictionary] = []
	for record in obstacle_records:
		var obstacle := record.get("node") as Node3D
		if record.get("chunk") == carrier and is_instance_valid(obstacle):
			if obstacle.position.z >= end_z and obstacle.position.z <= entry_z and absf(obstacle.position.x) <= 5.4:
				obstacle.queue_free()
				continue
		kept_obstacles.append(record)
	obstacle_records = kept_obstacles

	var kept_coins: Array[Dictionary] = []
	for record in coin_records:
		var coin := record.get("node") as Node3D
		if record.get("chunk") == carrier and is_instance_valid(coin):
			if coin.position.z >= end_z and coin.position.z <= entry_z and absf(coin.position.x) <= 5.4:
				coin.queue_free()
				continue
		kept_coins.append(record)
	coin_records = kept_coins

func is_player_on_stair_steps() -> bool:
	if not super_jump_pending or not super_jump_cleared or not is_instance_valid(super_jump_root):
		return false
	if str(super_jump_root.get_meta("feature_type", "stairs")) != "stairs":
		return false
	var local_player_z := -super_jump_root.global_position.z
	var entry_z := float(super_jump_root.get_meta("stair_entry_edge_z", STAIR_ENTRY_EDGE_Z))
	var bottom_z := float(super_jump_root.get_meta("stair_bottom_z", entry_z - STAIR_RUN_LENGTH))
	return local_player_z < entry_z - STAIR_CONTACT_AFTER_LIP and local_player_z > bottom_z - 0.12


func get_approaching_traversal_type() -> String:
	if not super_jump_pending or super_jump_cleared or not is_instance_valid(super_jump_root):
		return ""
	var marker := super_jump_approach_marker if is_instance_valid(super_jump_approach_marker) else super_jump_marker
	if not is_instance_valid(marker):
		return ""
	var marker_z := marker.global_position.z
	return "stairs" if marker_z >= -7.5 and marker_z <= -4.2 else ""

func is_super_jump_approaching() -> bool:
	return get_approaching_traversal_type() == "stairs"

func begin_super_jump_descent(marker: Node3D) -> bool:
	if not super_jump_pending or super_jump_cleared or not is_instance_valid(super_jump_root) or str(super_jump_root.get_meta("feature_type", "stairs")) != "stairs" or not is_instance_valid(marker) or marker != super_jump_marker:
		return false
	marker.set_meta("resolved", true)
	var keep: Array[Dictionary] = []
	for record in obstacle_records:
		if record.get("node") != marker:
			keep.append(record)
	obstacle_records = keep
	super_jump_cleared = true
	return true

func get_player_ground_height() -> float:
	return -float(current_terrain_level - terrain_origin_level) * STAIR_DROP_HEIGHT

func get_stair_jump_traverse_distance() -> float:
	return STAIR_RUN_LENGTH + STAIR_JUMP_RUNOUT_DISTANCE


func get_super_jump_ground_height(airborne_stair_ollie: bool = false) -> float:
	var base_height := get_player_ground_height()
	if super_jump_pending and is_instance_valid(super_jump_root) and str(super_jump_root.get_meta("feature_type", "stairs")) == "pit":
		return base_height
	if not super_jump_pending or not super_jump_cleared or not is_instance_valid(super_jump_root):
		return base_height

	# Convert fixed player Z=0 into the moving staircase's local coordinate.
	var local_player_z := -super_jump_root.global_position.z
	var entry_z := float(super_jump_root.get_meta("stair_entry_edge_z", STAIR_ENTRY_EDGE_Z))
	var stair_length := float(super_jump_root.get_meta("stair_run_length", STAIR_RUN_LENGTH))
	var lower_y := float(super_jump_root.get_meta("stair_exit_height", -STAIR_DROP_HEIGHT))
	var bottom_z := float(super_jump_root.get_meta("stair_bottom_z", entry_z - stair_length))

	if airborne_stair_ollie:
		# Hold the upper-road plane while the board travels over the treads.
		# Begin the descent only after the last tread, using a dedicated run-out.
		var travelled := entry_z - local_player_z
		if travelled <= stair_length:
			return base_height
		var runout_progress := clampf(
			(travelled - stair_length) / maxf(STAIR_JUMP_RUNOUT_DISTANCE, 0.001),
			0.0,
			1.0
		)
		if runout_progress < 1.0:
			return base_height + lower_y * smoothstep(0.0, 1.0, runout_progress)
		_commit_stair_drop()
		return get_player_ground_height()

	if local_player_z >= entry_z:
		return base_height
	if local_player_z > bottom_z - STAIR_CLEARANCE_AFTER_LAST_STEP:
		var drop_progress := clampf((entry_z - local_player_z) / stair_length, 0.0, 1.0)
		return base_height + lower_y * smoothstep(0.0, 1.0, drop_progress)

	_commit_stair_drop()
	return get_player_ground_height()

func _commit_stair_drop() -> void:
	if not super_jump_pending or not super_jump_cleared:
		return
	current_terrain_level = maxi(current_terrain_level + 1, terrain_generation_level)

	# Keep only a two-level vertical window around the skater. On each second
	# descent, move the local origin up by one drop and shift every chunk by
	# the same amount. The scene never accumulates enormous Y coordinates.
	var levels_from_origin := current_terrain_level - terrain_origin_level
	if levels_from_origin >= STAIR_ORIGIN_REBASE_INTERVAL:
		var origin_levels_to_shift := levels_from_origin - 1
		terrain_origin_level += origin_levels_to_shift
		pending_origin_rebase_y += float(origin_levels_to_shift) * STAIR_DROP_HEIGHT

	for chunk in chunks:
		_apply_chunk_terrain_height(chunk)

	if is_instance_valid(super_jump_root):
		super_jump_root.queue_free()
	super_jump_root = null
	super_jump_marker = null
	super_jump_approach_marker = null
	super_jump_pending = false
	super_jump_cleared = false
	terrain_generation_level = current_terrain_level

func _apply_chunk_terrain_height(chunk: Node3D) -> void:
	var chunk_level := int(chunk.get_meta("terrain_level", terrain_generation_level))
	chunk.position.y = -float(chunk_level - terrain_origin_level) * STAIR_DROP_HEIGHT

func consume_origin_rebase_delta() -> float:
	var result := pending_origin_rebase_y
	pending_origin_rebase_y = 0.0
	return result

func resolve_super_jump(marker: Node3D) -> void:
	# Compatibility entry point for older test/build scripts.
	begin_super_jump_descent(marker)

func animate_pedestrian_fall(pedestrian: Node3D) -> void:
	if not is_instance_valid(pedestrian) or bool(pedestrian.get_meta("falling", false)):
		return
	pedestrian.set_meta("falling", true)
	var pivot := pedestrian.get_node_or_null("FallPivot") as Node3D
	if pivot == null:
		return
	var direction := float(pedestrian.get_meta("move_direction", 1.0))
	var tween := pedestrian.create_tween()
	tween.set_parallel(true)
	tween.tween_property(pivot, "rotation:z", -direction * 1.42, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(pivot, "position:y", pivot.position.y - 0.42, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(pedestrian, "position:x", pedestrian.position.x + direction * 0.25, 0.42)
	var stroller := pedestrian.get_node_or_null("Stroller") as Node3D
	if is_instance_valid(stroller):
		tween.tween_property(stroller, "rotation:z", -0.28, 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func _build_materials() -> void:
	micro_grain_texture = _noise_texture(990, Color("#77736b"), Color("#aaa59a"), 128)
	facade_textures.clear()
	for theme_index in range(4):
		facade_textures.append(_build_building_facade_texture(theme_index))
	edge_wear_texture = _build_edge_wear_texture()
	bench_wood = _mat(Color("#8b6347"), 0.86)
	bench_wood.albedo_texture = _build_wood_plank_texture()
	bench_wood.uv1_triplanar = true
	bench_wood.uv1_scale = Vector3(2.4, 2.4, 1.1)
	_apply_pbr_maps(bench_wood, bench_wood.albedo_texture, 0.86, 0.0, 0.54, false)
	asphalt = _mat(Color("#777b7d"), 0.94)
	asphalt.albedo_texture = _build_asphalt_texture(512)
	asphalt.uv1_triplanar = true
	asphalt.uv1_scale = Vector3(1.65, 1.0, 3.1)
	sidewalk = _mat(Color("#c0b9aa"), 0.94)
	sidewalk.albedo_texture = _build_worn_concrete_texture(384, 72, true)
	sidewalk.uv1_triplanar = true
	sidewalk.uv1_scale = Vector3(1.4, 1.0, 2.2)
	pavers = _mat(Color("#a19a8d"), 0.91)
	pavers.albedo_texture = _build_worn_concrete_texture(384, 74, true)
	pavers.uv1_triplanar = true
	pavers.uv1_scale = Vector3(1.8, 1.0, 2.8)
	plaza_surface = _mat(Color("#a8a28f"), 0.88)
	plaza_surface.albedo_texture = _build_worn_concrete_texture(512, 75, true)
	plaza_surface.uv1_triplanar = true
	plaza_surface.uv1_scale = Vector3(1.35, 1.0, 2.2)
	skatepark_surface = _mat(Color("#92999a"), 0.86)
	skatepark_surface.albedo_texture = asphalt.albedo_texture
	skatepark_surface.uv1_triplanar = true
	skatepark_surface.uv1_scale = Vector3(1.65, 1.0, 3.0)
	ramp_top_material = _mat(Color("#d8cdb9"), 0.88)
	ramp_top_material.albedo_texture = micro_grain_texture
	ramp_top_material.uv1_triplanar = true
	ramp_top_material.uv1_scale = Vector3(1.25, 1.0, 1.85)
	tile_joint = _mat(Color("#666b69"), 0.96)
	curb = _mat(Color("#e1d6c2"), 0.86)
	lane_paint = _mat(Color("#e7d8bb"), 0.52, 0.0, Color("#a78a5c"), 0.12)
	concrete = _mat(Color("#8d9292"), 0.90)
	concrete.albedo_texture = _build_worn_concrete_texture(512, 73, true)
	concrete.uv1_triplanar = true
	concrete.uv1_scale = Vector3(1.35, 1.0, 2.0)
	brick = _mat(Color("#a86f5a"), 0.94)
	brick.albedo_texture = _brick_texture()
	brick.uv1_scale = Vector3(3.0, 1.0, 8.0)
	# Street surfaces keep triplanar PBR without height parallax. The facade
	# recipe below uses conventional UVs and shallow parallax for visible masonry relief.
	_apply_pbr_maps(asphalt, asphalt.albedo_texture, 0.91, 2.7, 0.40)
	_apply_pbr_maps(sidewalk, sidewalk.albedo_texture, 0.94, 2.2, 0.34)
	_apply_pbr_maps(pavers, pavers.albedo_texture, 0.92, 2.5, 0.38)
	_apply_pbr_maps(plaza_surface, plaza_surface.albedo_texture, 0.90, 2.4, 0.34)
	_apply_pbr_maps(skatepark_surface, skatepark_surface.albedo_texture, 0.88, 2.7, 0.40)
	_apply_pbr_maps(concrete, concrete.albedo_texture, 0.93, 2.5, 0.34)
	_apply_pbr_maps(brick, brick.albedo_texture, 0.95, 3.0, 0.48)

	facade_materials.clear()
	for theme_index in range(facade_textures.size()):
		var facade_material := _mat(Color.WHITE, 0.94)
		facade_material.albedo_texture = facade_textures[theme_index]
		facade_material.uv1_scale = Vector3(0.88, 0.92, 1.12)
		_apply_pbr_maps(facade_material, facade_textures[theme_index], 0.92, 1.8, 0.48, true)
		facade_materials.append(facade_material)
	glass_a = _mat(Color("#35596a"), 0.32, 0.22, Color("#3c91aa"), 0.20)
	glass_b = _mat(Color("#e3b779"), 0.30, 0.08, Color("#e3b779"), 0.22)
	metal = _mat(Color("#35414a"), 0.34, 0.78)
	metal.albedo_texture = _build_brushed_metal_texture()
	metal.uv1_triplanar = true
	metal.uv1_scale = Vector3(3.2, 3.2, 3.2)
	_apply_pbr_maps(metal, metal.albedo_texture, 0.34, 0.0, 0.32, false)
	gold = _mat(Color("#f1c65c"), 0.24, 0.62, Color("#f3c45c"), 0.60)
	teal = _mat(Color("#51c9b4"), 0.42, 0.12, Color("#2cbda8"), 0.30)
	coral = _mat(Color("#ed765f"), 0.44, 0.05, Color("#d95c4e"), 0.22)
	violet = _mat(Color("#9b83c9"), 0.42, 0.10, Color("#8261bd"), 0.30)
	lamp_glow = _mat(Color("#ffe2a5"), 0.25, 0.0, Color("#ffc86e"), 1.2)

func _build_building_facade_texture(theme: int) -> Texture2D:
	var size := 512
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 4100 + theme * 137
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.021
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.54
	var palettes: Array[Color] = [
		Color("#a77f68"), Color("#8f8980"), Color("#b6a98e"), Color("#718087")
	]
	var base: Color = palettes[posmod(theme, palettes.size())]
	for y in range(size):
		var row := floori(float(y) / 48.0)
		var row_offset := 58 if row % 2 == 0 else 0
		for x in range(size):
			var n := noise.get_noise_2d(float(x), float(y))
			var stain := noise.get_noise_2d(float(x) * 0.31, float(y) * 0.19)
			var course_joint := posmod(y, 48) < 3
			var vertical_joint := posmod(x + row_offset, 116) < 3
			var seam := false
			if theme == 0 or theme == 3:
				seam = course_joint or vertical_joint
			elif theme == 1:
				seam = posmod(y, 96) < 3 or (posmod(x + row_offset, 172) < 2 and posmod(y, 96) < 48)
			else:
				seam = posmod(y, 128) < 2 and posmod(x + row_offset, 210) < 95
			var variation := clampf(n * 0.18 + stain * 0.10 + sin(float(y) * 0.017) * 0.035, -0.24, 0.24)
			var pixel := base.lerp(base.lightened(0.20), maxf(variation, 0.0) * 1.7)
			pixel = pixel.darkened(maxf(-variation, 0.0) * 1.65)
			if seam:
				pixel = base.darkened(0.34 + absf(n) * 0.12)
			image.set_pixel(x, y, pixel)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_wood_plank_texture() -> Texture2D:
	var size := 512
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 20261223
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.035
	noise.fractal_octaves = 3
	for y in range(size):
		var plank := floori(float(y) / 128.0)
		var seam := posmod(y, 128) < 4
		for x in range(size):
			var grain := noise.get_noise_2d(float(x) * 0.055, float(y) * 0.22)
			var fine := sin(float(x) * 0.17 + noise.get_noise_2d(float(x), float(y)) * 2.4) * 0.035
			var knots := exp(-pow((float(x) - float(110 + plank * 73)) / 28.0, 2.0) - pow((float(y) - float(plank * 128 + 62)) / 9.0, 2.0))
			var value := clampf(0.55 + grain * 0.20 + fine - knots * 0.22, 0.18, 0.92)
			var wood := Color(0.48, 0.30, 0.18).lerp(Color(0.78, 0.57, 0.36), value)
			if seam:
				wood = Color("#30241e")
			image.set_pixel(x, y, wood)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_brushed_metal_texture() -> Texture2D:
	var size := 512
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var noise := FastNoiseLite.new()
	noise.seed = 61223
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.09
	for y in range(size):
		for x in range(size):
			var brush := sin(float(y) * 0.42 + noise.get_noise_2d(float(x) * 0.05, float(y) * 0.02) * 2.0) * 0.035
			var grain := noise.get_noise_2d(float(x) * 0.3, float(y) * 0.08) * 0.045
			var scratch := absf(noise.get_noise_2d(float(x) * 1.7, float(y) * 0.12)) > 0.78
			var value := clampf(0.56 + brush + grain - (0.08 if scratch else 0.0), 0.25, 0.82)
			image.set_pixel(x, y, Color(value, value * 1.015, value * 1.035, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_edge_wear_texture() -> Texture2D:
	var size := 128
	var image := Image.create(size, size * 2, false, Image.FORMAT_RGBA8)
	image.fill(Color(1.0, 1.0, 1.0, 0.0))
	var noise := FastNoiseLite.new()
	noise.seed = 20261219
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.075
	noise.fractal_octaves = 3
	for py in range(size * 2):
		var v := float(py) / float(size * 2 - 1)
		var vertical_fade := sin(PI * v)
		for px in range(size):
			var u := float(px) / float(size - 1)
			var edge_distance := absf(u - 0.5)
			var narrow_edge := 1.0 - smoothstep(0.045, 0.42, edge_distance)
			var breakup := clampf(0.56 + noise.get_noise_2d(float(px) * 1.7, float(py) * 0.72) * 0.62, 0.0, 1.0)
			var chips := 1.0 if noise.get_noise_2d(float(px) * 0.36 + 12.0, float(py) * 0.58) > 0.16 else 0.24
			var alpha := narrow_edge * vertical_fade * breakup * chips * 0.42
			if alpha > 0.018:
				image.set_pixel(px, py, Color(0.78, 0.72, 0.63, alpha))
	return ImageTexture.create_from_image(image)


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
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _build_asphalt_texture(size: int = 384) -> Texture2D:
	var aggregate := FastNoiseLite.new()
	aggregate.seed = 711
	aggregate.noise_type = FastNoiseLite.TYPE_SIMPLEX
	aggregate.frequency = 0.075
	aggregate.fractal_octaves = 4
	aggregate.fractal_gain = 0.52
	var grit := FastNoiseLite.new()
	grit.seed = 193
	grit.noise_type = FastNoiseLite.TYPE_CELLULAR
	grit.frequency = 0.24
	var fine := FastNoiseLite.new()
	fine.seed = 921
	fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	fine.frequency = 0.42
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var px := float(x)
			var py := float(y)
			var broad := aggregate.get_noise_2d(px, py)
			var stones := grit.get_noise_2d(px, py)
			var grain := fine.get_noise_2d(px, py)
			var crack_line := absf(aggregate.get_noise_2d(px * 0.42 + 41.0, py * 0.42 - 17.0))
			var value := clampf(0.50 + broad * 0.30 + stones * 0.19 + grain * 0.12, 0.0, 1.0)
			var color := Color("#202629").lerp(Color("#929087"), value)
			if crack_line < 0.018 and broad < -0.08:
				color = color.darkened(0.62)
			elif stones > 0.66:
				color = color.lightened(0.18)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _build_worn_concrete_texture(size: int, seed_value: int, tile_pattern: bool) -> Texture2D:
	var stains := FastNoiseLite.new()
	stains.seed = seed_value
	stains.noise_type = FastNoiseLite.TYPE_SIMPLEX
	stains.frequency = 0.035
	stains.fractal_octaves = 4
	stains.fractal_gain = 0.55
	var aggregate := FastNoiseLite.new()
	aggregate.seed = seed_value + 311
	aggregate.noise_type = FastNoiseLite.TYPE_CELLULAR
	aggregate.frequency = 0.17
	var grit := FastNoiseLite.new()
	grit.seed = seed_value + 719
	grit.noise_type = FastNoiseLite.TYPE_SIMPLEX
	grit.frequency = 0.62
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var px := float(x)
			var py := float(y)
			var broad := stains.get_noise_2d(px, py)
			var stones := aggregate.get_noise_2d(px, py)
			var grain := grit.get_noise_2d(px, py)
			var value := clampf(0.50 + broad * 0.34 + stones * 0.22 + grain * 0.12, 0.0, 1.0)
			var color := Color("#454946").lerp(Color("#c0b9aa"), value)
			if tile_pattern and (posmod(x, 96) < 5 or posmod(y, 96) < 5):
				color = Color("#262b2c").lerp(color, 0.10)
			elif tile_pattern and (posmod(x, 96) < 8 or posmod(y, 96) < 8):
				color = color.darkened(0.14)
			elif absf(stains.get_noise_2d(px * 0.23 + 31.0, py * 0.23 - 17.0)) < 0.018 and broad < 0.0:
				color = color.darkened(0.48)
			elif grain > 0.58:
				color = color.lightened(0.10)
			image.set_pixel(x, y, color)
	image.generate_mipmaps()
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
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _build_landmark_set(parent: Node3D, block_id: int) -> void:
	var district := _district_for_generation(block_id)
	var accent: Material = [coral, teal, violet, gold][district]
	var facade_x := float(parent.get_meta("building_inner_left_x", -10.5))
	var landmark := Node3D.new()
	landmark.name = "Landmark_LeftFacade"
	# Attach the panel to the left side elevation. Its long X dimension becomes
	# street-aligned Z after rotation, so it no longer spans the sidewalk.
	landmark.position = Vector3(facade_x + 0.09, 0.0, -18.0)
	landmark.rotation.y = -PI * 0.5
	parent.add_child(landmark)

	match district:
		0:
			var brick_panel := _box(landmark, Vector3(3.8, 3.6, 0.18), Vector3.ZERO, brick)
			brick_panel.name = "LandmarkWallPanel"
			_box(landmark, Vector3(3.2, 1.35, 0.045), Vector3(0.0, 1.35, -0.11), glass_a)
			_box(landmark, Vector3(4.1, 0.18, 0.34), Vector3(0.0, 2.62, -0.22), accent)
			for stripe in range(8):
				var stripe_x := -1.65 + float(stripe) * 0.47
				_box(landmark, Vector3(0.20, 0.18, 0.32), Vector3(stripe_x, 2.63, -0.22), coral if stripe % 2 == 0 else gold)
			_box(landmark, Vector3(3.4, 0.12, 0.08), Vector3(0.0, 2.03, -0.14), metal)
			for level in range(2):
				for balcony_post in [-0.72, 0.0, 0.72]:
					_box(landmark, Vector3(0.05, 0.55, 0.05), Vector3(balcony_post, 3.25 + float(level) * 0.55, -0.13), metal)
		1:
			var market_panel := _box(landmark, Vector3(3.8, 3.5, 0.18), Vector3.ZERO, brick)
			market_panel.name = "LandmarkWallPanel"
			_box(landmark, Vector3(3.5, 1.1, 0.045), Vector3(0.0, 1.4, -0.11), glass_b)
			_box(landmark, Vector3(4.2, 0.16, 0.30), Vector3(0.0, 2.48, -0.19), gold)
			for stripe in range(7):
				_box(landmark, Vector3(0.32, 0.13, 0.28), Vector3(-1.55 + float(stripe) * 0.52, 2.50, -0.19), coral if stripe % 2 == 0 else teal)
			for crate_index in range(4):
				var crate_x := -1.15 + float(crate_index % 2) * 0.58
				var crate_z := -0.32 - float(crate_index / 2) * 0.58
				_box(landmark, Vector3(0.52, 0.48, 0.40), Vector3(crate_x, 0.24, crate_z), brick if crate_index % 2 == 0 else gold)
		2:
			var plaza_panel := _box(landmark, Vector3(3.8, 3.8, 0.18), Vector3.ZERO, concrete)
			plaza_panel.name = "LandmarkWallPanel"
			for trim_index in range(4):
				_box(landmark, Vector3(3.9, 0.09, 0.045), Vector3(0.0, 0.75 + float(trim_index) * 0.78, -0.12), curb)
			# Keep the fountain/sculpture in the open central-right plaza area.
			_cylinder(parent, 0.78, 0.42, Vector3(5.9, 0.20, -25.0), metal)
			_cylinder(parent, 0.62, 0.18, Vector3(5.9, 0.48, -25.0), glass_a)
			_cylinder(parent, 0.14, 2.7, Vector3(6.8, 1.28, -17.0), brick)
			var canopy := SphereMesh.new()
			canopy.radius = 0.82
			canopy.height = 1.35
			canopy.radial_segments = 12
			canopy.rings = 7
			_mesh(parent, canopy, teal, Vector3(6.8, 3.0, -17.0))
		_:
			var skatepark_panel := _box(landmark, Vector3(4.1, 2.2, 0.18), Vector3.ZERO, skatepark_surface)
			skatepark_panel.name = "LandmarkWallPanel"
			for line in range(7):
				_box(landmark, Vector3(3.8, 0.035, 0.035), Vector3(0.0, 0.35 + float(line) * 0.28, -0.12), metal)
			for rail_x in [5.8, 6.8, 7.8]:
				_cylinder(parent, 0.055, 2.7, Vector3(rail_x, 1.25, -18.0), metal)
			_box(parent, Vector3(2.2, 0.12, 0.26), Vector3(6.8, 2.55, -18.0), coral)

func _mat(color: Color, roughness: float = 0.8, metallic_value: float = 0.0, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic_value
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if micro_grain_texture != null:
		material.albedo_texture = micro_grain_texture
		material.uv1_triplanar = true
		material.uv1_scale = Vector3(1.6, 1.6, 1.6)
		# Share generated tangent-space maps by roughness bucket. This gives
		# every procedural obstacle material real per-pixel normal and
		# roughness response without allocating a new 256px map per prop.
		var pbr_key := roundi(roughness * 20.0) * 101 + roundi(metallic_value * 100.0)
		if shared_pbr_maps.has(pbr_key):
			var maps: Dictionary = shared_pbr_maps[pbr_key]
			material.normal_enabled = true
			material.normal_texture = maps["normal"]
			material.normal_scale = float(maps["normal_scale"])
			material.roughness_texture = maps["roughness"]
			material.ao_enabled = true
			material.ao_texture = maps["ao"]
			material.ao_light_affect = 0.32
			if metallic_value > 0.02:
				material.metallic_texture = maps["metallic"]
			material.heightmap_texture = maps["height"]
			material.heightmap_enabled = false
		else:
			_apply_pbr_maps(material, micro_grain_texture, roughness, 0.0, 0.38, false)
			shared_pbr_maps[pbr_key] = {
				"normal": material.normal_texture,
				"normal_scale": material.normal_scale,
				"roughness": material.roughness_texture,
				"ao": material.ao_texture,
				"metallic": material.metallic_texture,
				"height": material.heightmap_texture
			}
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material

func _apply_pbr_maps(
	material: StandardMaterial3D,
	source_texture: Texture2D,
	roughness_base: float,
	parallax_depth_cm: float,
	normal_strength: float = 0.68,
	enable_parallax: bool = false
) -> void:
	if material == null or source_texture == null:
		return
	var source_image := source_texture.get_image().duplicate() as Image
	if source_image == null:
		return
	# Compact 256px auxiliary maps keep Android memory use predictable while
	# retaining the 512px authored albedo textures.
	source_image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	var height_image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var roughness_image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for py in range(256):
		for px in range(256):
			var sample := source_image.get_pixel(px, py)
			var luminance := sample.r * 0.299 + sample.g * 0.587 + sample.b * 0.114
			var micro := sin(float(px) * 0.19 + float(py) * 0.11) * 0.008
			var height_value := clampf(0.5 + (luminance - 0.5) * 1.15 + micro, 0.0, 1.0)
			var roughness_value := clampf(roughness_base + (1.0 - luminance) * 0.09 + absf(micro), 0.35, 1.0)
			height_image.set_pixel(px, py, Color(height_value, height_value, height_value, 1.0))
			roughness_image.set_pixel(px, py, Color(roughness_value, roughness_value, roughness_value, 1.0))
	var ao_image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var metallic_image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	for py in range(256):
		for px in range(256):
			var luminance := source_image.get_pixel(px, py).get_luminance()
			var cavity := clampf(0.88 + luminance * 0.12, 0.72, 1.0)
			var metallic_sample := clampf(material.metallic * (0.92 + (1.0 - luminance) * 0.12), 0.0, 1.0)
			ao_image.set_pixel(px, py, Color(cavity, cavity, cavity, 1.0))
			metallic_image.set_pixel(px, py, Color(metallic_sample, metallic_sample, metallic_sample, 1.0))
	var normal_image := height_image.duplicate() as Image
	normal_image.bump_map_to_normal_map(normal_strength)
	normal_image.generate_mipmaps(true)
	height_image.generate_mipmaps()
	roughness_image.generate_mipmaps()
	ao_image.generate_mipmaps()
	metallic_image.generate_mipmaps()
	material.normal_enabled = true
	material.normal_texture = ImageTexture.create_from_image(normal_image)
	material.normal_scale = clampf(normal_strength, 0.18, 0.62)
	material.roughness_texture = ImageTexture.create_from_image(roughness_image)
	material.ao_enabled = true
	material.ao_texture = ImageTexture.create_from_image(ao_image)
	material.ao_light_affect = 0.32
	if material.metallic > 0.02:
		material.metallic_texture = ImageTexture.create_from_image(metallic_image)
	material.heightmap_texture = ImageTexture.create_from_image(height_image)
	# StandardMaterial3D ignores height mapping while triplanar UVs are active.
	# Keep large ground slabs triplanar and flat; enable inexpensive, single-step
	# parallax only on the vertical facade materials where the masonry relief is visible.
	if enable_parallax:
		material.uv1_triplanar = false
		material.heightmap_enabled = true
		material.heightmap_scale = clampf(parallax_depth_cm, 0.25, 2.5)
	else:
		material.heightmap_enabled = false
		material.heightmap_scale = 0.0
	material.heightmap_min_layers = 4 if OS.has_feature("mobile") else 8
	material.heightmap_max_layers = 8 if OS.has_feature("mobile") else 16
	material.heightmap_deep_parallax = false
	# Do not override uv1_triplanar or uv1_scale here. Each material keeps the
	# projection mode and texel density assigned by its surface recipe above.


func _apply_blender_pbr_materials(root: Node) -> void:
	if root == null or micro_grain_texture == null:
		return
	var mesh_nodes: Array[Node] = []
	if root is MeshInstance3D:
		mesh_nodes.append(root)
	mesh_nodes.append_array(root.find_children("*", "MeshInstance3D", true, false))
	for node in mesh_nodes:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var source_material := mesh_instance.get_active_material(surface_index) as StandardMaterial3D
			if source_material == null:
				continue
			var surface_arrays: Array = mesh_instance.mesh.surface_get_arrays(surface_index)
			var uv_values: Variant = surface_arrays[Mesh.ARRAY_TEX_UV] if surface_arrays.size() > Mesh.ARRAY_TEX_UV else null
			var has_uv := uv_values is PackedVector2Array and not (uv_values as PackedVector2Array).is_empty()
			var cache_key := source_material.get_instance_id() * 2 + (0 if has_uv else 1)
			var pbr_material := imported_pbr_material_cache.get(cache_key) as StandardMaterial3D
			if pbr_material == null:
				pbr_material = source_material.duplicate() as StandardMaterial3D
				if pbr_material == null:
					continue
				var detail_source := pbr_material.albedo_texture if pbr_material.albedo_texture != null else micro_grain_texture
				var normal_strength := 0.42 if pbr_material.metallic > 0.35 else 0.32
				_apply_pbr_maps(pbr_material, detail_source, pbr_material.roughness, 0.0, normal_strength, false)
				pbr_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				if not has_uv:
					pbr_material.uv1_triplanar = true
					pbr_material.uv1_scale = Vector3(1.6, 1.6, 1.6)
				imported_pbr_material_cache[cache_key] = pbr_material
			mesh_instance.set_surface_override_material(surface_index, pbr_material)


func _queue_chunk_rebuild(chunk: Node3D, challenge: float) -> void:
	chunk.visible = false
	pending_chunk_builds.append({"chunk": chunk, "challenge": challenge})
	if not chunk_build_worker_active:
		chunk_build_worker_active = true
		call_deferred("_process_chunk_build_queue", chunk_build_revision)


func _process_chunk_build_queue(revision: int) -> void:
	while not pending_chunk_builds.is_empty() and revision == chunk_build_revision:
		var request: Dictionary = pending_chunk_builds.pop_front()
		var chunk := request.get("chunk") as Node3D
		if not is_instance_valid(chunk):
			continue
		await _build_chunk_incremental(chunk, float(request.get("challenge", 0.0)), revision)
	chunk_build_worker_active = false
	if not pending_chunk_builds.is_empty():
		chunk_build_worker_active = true
		call_deferred("_process_chunk_build_queue", chunk_build_revision)


func _collect_nodes_post_order(node: Node, output: Array[Node]) -> void:
	for child in node.get_children():
		_collect_nodes_post_order(child, output)
	output.append(node)


func _free_detached_tree_over_frames(node: Node, batch_size: int = 36) -> void:
	var nodes: Array[Node] = []
	_collect_nodes_post_order(node, nodes)
	for index in range(nodes.size()):
		var victim := nodes[index]
		if is_instance_valid(victim):
			var current_parent := victim.get_parent()
			if current_parent != null:
				current_parent.remove_child(victim)
			victim.free()
		if (index + 1) % batch_size == 0:
			await get_tree().process_frame


func _build_chunk_incremental(chunk: Node3D, challenge: float, revision: int) -> void:
	if revision != chunk_build_revision or not is_instance_valid(chunk):
		return
	_remove_chunk_records(chunk)
	var old_content := chunk.get_node_or_null("Content")
	if old_content != null:
		chunk.remove_child(old_content)
		await _free_detached_tree_over_frames(old_content)
		if revision != chunk_build_revision or not is_instance_valid(chunk):
			return

	var content := Node3D.new()
	content.name = "Content"
	chunk.add_child(content)
	generation_index += 1
	var build_index := generation_index
	var district := _district_for_generation(build_index)
	chunk.set_meta("terrain_level", terrain_generation_level)
	_apply_chunk_terrain_height(chunk)
	var surface_names := ["concrete", "pavers", "plaza", "skatepark"]
	chunk.set_meta("district_id", district)
	chunk.set_meta("surface_type", surface_names[district])

	# Prepare the recycled segment beyond the camera over multiple frames.
	_build_road_base(content)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	_build_road_details(content)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	_build_city_edge_side(content, -1.0)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	_build_city_edge_side(content, 1.0)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	_build_street_details_side(content, -1.0, district)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	_build_street_details_side(content, 1.0, district)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	if rng.randf() < 0.48:
		_build_seated_skater(content, -1.0 if rng.randf() < 0.5 else 1.0, -17.0 - rng.randf_range(0.0, 11.0))
	_build_landmark_set(content, build_index)
	await get_tree().process_frame
	if revision != chunk_build_revision:
		return
	if build_index == 1:
		if _can_spawn_social_obstacle() and rng.randf() < 0.34:
			var opening_crossing := "pedestrian" if rng.randf() < 0.5 else "rolling_stroller"
			var opening_distance := rng.randf_range(16.0, 25.0)
			_add_obstacle(content, 1, -opening_distance, opening_crossing)
	else:
		var used_lanes: Array[int] = []
		for wave in range(3):
			_build_wave_entry(content, challenge, wave, used_lanes)
			await get_tree().process_frame
			if revision != chunk_build_revision:
				return
	chunk.visible = true

func _build_chunk(chunk: Node3D, challenge: float) -> void:
	chunk.visible = true
	_remove_chunk_records(chunk)
	var old_content := chunk.get_node_or_null("Content")
	if old_content != null:
		chunk.remove_child(old_content)
		old_content.queue_free()
	var content := Node3D.new()
	content.name = "Content"
	chunk.add_child(content)
	generation_index += 1
	var district := _district_for_generation(generation_index)
	chunk.set_meta("terrain_level", terrain_generation_level)
	_apply_chunk_terrain_height(chunk)
	var surface_names := ["concrete", "pavers", "plaza", "skatepark"]
	chunk.set_meta("district_id", district)
	chunk.set_meta("surface_type", surface_names[district])
	_build_road(content)
	_build_city_edge(content)
	_build_street_details(content)
	_build_landmark_set(content, generation_index)
	if generation_index == 1:
		# Keep a short, readable opening runway free of fixed lane hazards.
		# A crossing may still appear here, but its type and distance are random.
		if _can_spawn_social_obstacle() and rng.randf() < 0.34:
			var opening_crossing := "pedestrian" if rng.randf() < 0.5 else "rolling_stroller"
			var opening_distance := rng.randf_range(16.0, 25.0)
			_add_obstacle(content, 1, -opening_distance, opening_crossing)
	else:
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

func _add_facade_edge_decals(parent: Node3D, center_x: float, width: float, height: float) -> void:
	if edge_wear_texture == null:
		return
	# Wrap chipped-concrete detail around both front corners: one projection on
	# the street-facing facade and one on each short side return.
	for edge_sign in [-1.0, 1.0]:
		var front_decal := Decal.new()
		front_decal.name = "FacadeEdgeWear_Front"
		front_decal.texture_albedo = edge_wear_texture
		front_decal.modulate = Color(0.78, 0.73, 0.66, 0.62)
		front_decal.albedo_mix = 0.26
		# Decal projects along local -Y. This basis points the projection into
		# the building (-Z) and keeps the decal's vertical axis aligned with +Y.
		front_decal.size = Vector3(0.24, 0.14, maxf(2.6, height - 0.28))
		front_decal.rotation.x = PI * 0.5
		front_decal.upper_fade = 0.08
		front_decal.lower_fade = 0.08
		front_decal.position = Vector3(center_x + edge_sign * (width * 0.5 - 0.045), height * 0.5 - 0.12, -2.94)
		parent.add_child(front_decal)

		var side_decal := Decal.new()
		side_decal.name = "FacadeEdgeWear_Side"
		side_decal.texture_albedo = edge_wear_texture
		side_decal.modulate = Color(0.74, 0.69, 0.62, 0.54)
		side_decal.albedo_mix = 0.22
		side_decal.size = Vector3(0.24, 0.14, maxf(2.6, height - 0.28))
		# Local -Y projects inward from the outer side face; local Z remains up.
		side_decal.basis = Basis(Vector3(0.0, 0.0, edge_sign), Vector3(edge_sign, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
		side_decal.upper_fade = 0.08
		side_decal.lower_fade = 0.08
		side_decal.position = Vector3(center_x + edge_sign * (width * 0.5 + 0.06), height * 0.5 - 0.12, -3.06)
		parent.add_child(side_decal)


func _mesh(parent: Node3D, mesh_value: Mesh, material: Material, position_value: Vector3 = Vector3.ZERO, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh_value
	instance.material_override = material
	instance.position = position_value
	instance.rotation = rotation_value
	# Substantial static architecture and street furniture retain normal shadows.
	# Small fixed details receive a stationary contact-shadow decal; moving
	# pedestrians and strollers use one dedicated shadows-only proxy.
	# Every visible prop mesh casts a real directional shadow, including small
	# litter, wheels, pedestrian parts and street furniture.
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
	_build_road_base(parent)
	_build_road_details(parent)

func _build_road_base(parent: Node3D) -> void:
	var district := _district_for_generation(generation_index)
	var riding_surface: Material = [concrete, pavers, plaza_surface, skatepark_surface][district]
	# Broad concrete pedestrian plaza replaces the car-lane asphalt road.
	var main_road := _box(parent, Vector3(12.6, 0.24, CHUNK_LENGTH), Vector3(0.0, -0.14, -CHUNK_LENGTH * 0.5), riding_surface)
	main_road.name = "MainRoadSurface"
	var sidewalk_left := _box(parent, Vector3(4.2, 0.22, CHUNK_LENGTH), Vector3(-8.35, -0.15, -CHUNK_LENGTH * 0.5), sidewalk)
	sidewalk_left.name = "Sidewalk_Left"
	var sidewalk_right := _box(parent, Vector3(4.2, 0.22, CHUNK_LENGTH), Vector3(8.35, -0.15, -CHUNK_LENGTH * 0.5), sidewalk)
	sidewalk_right.name = "Sidewalk_Right"
	_box(parent, Vector3(0.22, 0.30, CHUNK_LENGTH), Vector3(-6.25, -0.08, -CHUNK_LENGTH * 0.5), curb)
	_box(parent, Vector3(0.22, 0.30, CHUNK_LENGTH), Vector3(6.25, -0.08, -CHUNK_LENGTH * 0.5), curb)
	var ground_underlay := _box(parent, Vector3(32.0, 0.12, CHUNK_LENGTH), Vector3(0.0, -0.31, -CHUNK_LENGTH * 0.5), _mat(Color("#687a73"), 1.0))
	ground_underlay.name = "GroundUnderlay"
	var road_details := Node3D.new()
	road_details.name = "RoadSurfaceDetails"
	parent.add_child(road_details)

func _make_box_transform(size_value: Vector3, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rotation_value).scaled(size_value), position_value)


func _add_box_multimesh(
	parent: Node3D,
	instance_name: String,
	material: Material,
	transforms: Array[Transform3D],
	custom_bounds: AABB,
	visibility_range_end: float = 0.0,
	cast_shadows: bool = false
) -> MultiMeshInstance3D:
	if transforms.is_empty():
		return null
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = BoxMesh.new()
	multimesh.instance_count = transforms.size()
	multimesh.custom_aabb = custom_bounds
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var batch := MultiMeshInstance3D.new()
	batch.name = instance_name
	batch.multimesh = multimesh
	batch.material_override = material
	# Thin inset seams and flat graffiti opt out; facade geometry can retain real shadows.
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if visibility_range_end > 0.0:
		batch.visibility_range_end = visibility_range_end
		batch.visibility_range_end_margin = 8.0
		batch.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	batch.set_meta("batched_instances", transforms.size())
	parent.add_child(batch)
	return batch


func _build_road_details(parent: Node3D) -> void:
	var district := _district_for_generation(generation_index)
	var road_details := parent.get_node_or_null("RoadSurfaceDetails") as Node3D
	if road_details == null:
		return
	# Keep the material texture visible, then reinforce its scale with physical
	# slab joints and worn repair seams. Every district now has a recognisable
	# surface pattern instead of one nearly featureless grey plane.
	var joint_step := 1.82 if district == 1 else 3.35
	var row_count := int(ceil(CHUNK_LENGTH / joint_step))
	var joint_transforms: Array[Transform3D] = []
	# These narrow decorative seams all share one BoxMesh and one material.
	# MultiMesh keeps the full joint pattern while collapsing dozens of draw calls.
	for row in range(row_count):
		var z := -0.8 - float(row) * joint_step
		var horizontal_size := Vector3(12.42, 0.014, 0.052 if district != 3 else 0.028)
		joint_transforms.append(_make_box_transform(horizontal_size, Vector3(0.0, 0.004, z)))
	if district != 3:
		var column_step := 1.78 if district == 1 else 3.15
		var column_count := int(ceil(12.0 / column_step))
		for column in range(column_count):
			var x := -5.55 + float(column) * column_step
			for row in range(row_count):
				var z := -1.65 - float(row) * joint_step
				var vertical_size := Vector3(0.045, 0.014, joint_step - 0.10)
				joint_transforms.append(_make_box_transform(vertical_size, Vector3(x, 0.006, z)))
	# Irregular dark seams and patches break the perfect procedural grid.
	for patch_index in range(5):
		var patch_x := rng.randf_range(-5.4, 5.4)
		var patch_z := -3.0 - float(patch_index) * 5.8
		var patch_width := rng.randf_range(0.45, 1.25)
		var patch_length := rng.randf_range(0.20, 0.62)
		var patch_size := Vector3(patch_width, 0.014, patch_length)
		var patch_rotation := Vector3(0.0, rng.randf_range(-0.25, 0.25), rng.randf_range(-0.04, 0.04))
		joint_transforms.append(_make_box_transform(patch_size, Vector3(patch_x, 0.008, patch_z), patch_rotation))
	var joint_bounds := AABB(Vector3(-6.5, -0.08, -36.5), Vector3(13.0, 0.20, 37.0))
	_add_box_multimesh(road_details, "RoadJointBatch", tile_joint, joint_transforms, joint_bounds, 92.0)
	for cover_z in [-4.0, -16.0, -28.0]:
		var manhole := CylinderMesh.new()
		manhole.top_radius = 0.34
		manhole.bottom_radius = 0.34
		manhole.height = 0.028
		manhole.radial_segments = 24
		_mesh(road_details, manhole, metal, Vector3(-4.8, 0.006, cover_z))
		for grate_index in range(4):
			_box(road_details, Vector3(0.42, 0.012, 0.025), Vector3(4.95, 0.008, cover_z - 0.15 + float(grate_index) * 0.10), gold)
	for patch_z in [-9.0, -22.0]:
		_box(road_details, Vector3(1.35, 0.012, 0.48), Vector3(2.6, 0.002, patch_z), concrete)
		_box(road_details, Vector3(0.08, 0.015, 0.54), Vector3(2.6, 0.006, patch_z), asphalt)

func _build_city_edge(parent: Node3D) -> void:
	_build_city_edge_side(parent, -1.0)
	_build_city_edge_side(parent, 1.0)

func _build_building_roof_volume(parent: Node3D, x: float, width: float, height: float, side: float, theme: int) -> void:
	# A full-depth building shell gets a readable roof silhouette: parapets,
	# service cabin, HVAC units and vent stacks. Repeated box details are batched
	# by material to keep the added geometry affordable on mobile GPUs.
	var bounds := AABB(Vector3(x - width, -0.5, -34.0), Vector3(width * 2.0, height + 2.5, 36.0))
	var concrete_parts: Array[Transform3D] = []
	var brick_parts: Array[Transform3D] = []
	var metal_parts: Array[Transform3D] = []
	concrete_parts.append(_make_box_transform(Vector3(width + 0.42, 0.18, 30.35), Vector3(x, height - 0.03, -18.0)))
	brick_parts.append(_make_box_transform(Vector3(width + 0.38, 0.34, 0.18), Vector3(x, height + 0.18, -33.05)))
	brick_parts.append(_make_box_transform(Vector3(width + 0.38, 0.34, 0.18), Vector3(x, height + 0.18, -2.95)))
	for edge_side in [-1.0, 1.0]:
		brick_parts.append(_make_box_transform(Vector3(0.18, 0.34, 30.15), Vector3(x + edge_side * (width * 0.5 + 0.12), height + 0.18, -18.0)))
	# Raised roof access room and its metal cap/door.
	var cabin_x := x - side * width * 0.18
	var cabin_z := -22.0 if theme % 2 == 0 else -12.5
	_add_box_multimesh(parent, "RoofCabinVolume_%d" % generation_index, facade_materials[theme], [
		_make_box_transform(Vector3(1.15, 1.30, 1.55), Vector3(cabin_x, height + 0.73, cabin_z))
	], bounds, 92.0, true)
	metal_parts.append(_make_box_transform(Vector3(1.28, 0.12, 1.68), Vector3(cabin_x, height + 1.42, cabin_z)))
	metal_parts.append(_make_box_transform(Vector3(0.42, 0.78, 0.055), Vector3(cabin_x, height + 0.55, cabin_z + 0.80)))
	# Two HVAC housings, top plates, fan shrouds and front grille slats.
	for unit_index in range(2):
		var unit_z := -27.0 + float(unit_index) * 8.2
		var unit_x := x + side * (width * 0.16)
		metal_parts.append(_make_box_transform(Vector3(0.92, 0.58, 1.22), Vector3(unit_x, height + 0.40, unit_z)))
		metal_parts.append(_make_box_transform(Vector3(0.78, 0.07, 1.08), Vector3(unit_x, height + 0.72, unit_z)))
		for grill in range(5):
			metal_parts.append(_make_box_transform(Vector3(0.035, 0.32, 0.88), Vector3(unit_x - 0.38 + float(grill) * 0.19, height + 0.40, unit_z - 0.66)))
	# Batch the large structural groups; only the two fan disks and four vent
	# cylinders remain individual curved meshes.
	_add_box_multimesh(parent, "BuildingRoofConcrete_%d" % generation_index, concrete, concrete_parts, bounds, 92.0, true)
	_add_box_multimesh(parent, "BuildingRoofBrick_%d" % generation_index, brick, brick_parts, bounds, 92.0, true)
	_add_box_multimesh(parent, "BuildingRoofMetal_%d" % generation_index, metal, metal_parts, bounds, 92.0, true)
	for unit_index in range(2):
		var unit_z := -27.0 + float(unit_index) * 8.2
		var unit_x := x + side * (width * 0.16)
		_cylinder(parent, 0.24, 0.045, Vector3(unit_x, height + 0.77, unit_z), gold)
	for pipe_index in range(2):
		var pipe_x := x + side * (width * 0.32)
		var pipe_z := -8.0 - float(pipe_index) * 13.0
		_cylinder(parent, 0.075, 1.12, Vector3(pipe_x, height + 0.62, pipe_z), metal)
		_cylinder(parent, 0.11, 0.08, Vector3(pipe_x, height + 0.20, pipe_z), gold)


func _build_city_edge_side(parent: Node3D, side: float) -> void:
	# Keep the right-hand streetscape open; the left facade remains the skyline.
	if side > 0.0:
		return
	var theme := _district_for_generation(generation_index)
	var wall_colors := [Color("#9a765e"), Color("#7c7775"), Color("#a6a08d"), Color("#6d797d")]
	var window_material: Material = [glass_b, glass_a, teal, violet][theme]
	var sign_material: Material = [coral, teal, gold, violet][theme]
	var x: float = side * (12.58 + rng.randf_range(0.0, 0.06))
	var width: float = rng.randf_range(4.20, 4.24)
	var height: float = rng.randf_range(5.2, 9.2)
	var building_material: StandardMaterial3D = facade_materials[theme]
	var building_scene := load("res://assets/blender/building-shell.glb") as PackedScene
	var building_shell := building_scene.instantiate() as Node3D if building_scene != null else null
	var building_wall: MeshInstance3D
	if building_shell != null:
		building_shell.name = "BlenderBuildingShell"
		building_shell.position = Vector3(x, -0.12, -18.0)
		building_shell.scale.y = height / 7.2
		parent.add_child(building_shell)
		_apply_blender_pbr_materials(building_shell)
		building_wall = building_shell.find_child("BuildingShell_MasonryCore", true, false) as MeshInstance3D
		if building_wall != null:
			building_wall.name = "BuildingFacade_Left" if side < 0.0 else "BuildingFacade_Right"
			building_wall.material_override = building_material
	else:
		building_wall = _box(parent, Vector3(width, height, 30.0), Vector3(x, height * 0.5 - 0.12, -18.0), building_material)
		building_wall.name = "BuildingFacade_Left" if side < 0.0 else "BuildingFacade_Right"
	_build_building_roof_volume(parent, x, width, height, side, theme)
	# Street-facing facade: shopfront glazing, window reveals, lintels and sills.
	# Accumulate the repeated boxes by material, then submit only three draw batches.
	var window_frame_transforms: Array[Transform3D] = []
	var window_glass_transforms: Array[Transform3D] = []
	var window_trim_transforms: Array[Transform3D] = []
	for floor_index in range(1, 4):
		var window_y := 0.82 + float(floor_index) * (height / 4.5)
		for window_index in range(3):
			var window_x := x + (float(window_index) - 1.0) * (width * 0.29)
			window_frame_transforms.append(_make_box_transform(Vector3(0.72, 0.88, 0.055), Vector3(window_x, window_y, -2.855)))
			window_glass_transforms.append(_make_box_transform(Vector3(0.58, 0.72, 0.035), Vector3(window_x, window_y, -2.895)))
			window_trim_transforms.append(_make_box_transform(Vector3(0.78, 0.07, 0.10), Vector3(window_x, window_y - 0.46, -2.92)))
			window_trim_transforms.append(_make_box_transform(Vector3(0.07, 0.88, 0.08), Vector3(window_x - 0.34, window_y, -2.92)))
			window_trim_transforms.append(_make_box_transform(Vector3(0.07, 0.88, 0.08), Vector3(window_x + 0.34, window_y, -2.92)))
		window_frame_transforms.append(_make_box_transform(Vector3(width * 1.02, 0.13, 0.18), Vector3(x, window_y - 0.60, -2.94)))
	# Side elevations have their own window grid, so the block has depth from
	# the player's oblique approach rather than a single flat painted wall.
	var inner_face_x: float = x - side * (width * 0.5 + 0.035)
	parent.set_meta("building_inner_left_x" if side < 0.0 else "building_inner_right_x", inner_face_x)
	var shop_door_z := -9.0 if side < 0.0 else -29.0
	# Long street-facing windows are part of the Blender building-shell GLB.
	var facade_detail_bounds := AABB(
		Vector3(x - width * 1.1, -0.4, -33.0),
		Vector3(width * 2.2, height + 1.0, 34.0)
	)
	_add_box_multimesh(parent, "FacadeWindowFrameBatch", metal, window_frame_transforms, facade_detail_bounds, 92.0, true)
	_add_box_multimesh(parent, "FacadeWindowGlassBatch", window_material, window_glass_transforms, facade_detail_bounds, 92.0, true)
	_add_box_multimesh(parent, "FacadeWindowTrimBatch", curb, window_trim_transforms, facade_detail_bounds, 92.0, true)
	_build_shop_entrance(parent, inner_face_x, side, shop_door_z, theme)
	_add_facade_edge_decals(parent, x, width, height)
	# Separate projecting balcony and a signboard for each district.
	var balcony_z: float = -11.5 if side < 0.0 else -22.5
	_box(parent, Vector3(width * 0.45, 0.10, 0.72), Vector3(x, 2.50, balcony_z), metal)
	_box(parent, Vector3(width * 0.45, 0.07, 0.08), Vector3(x, 2.84, balcony_z - 0.30), curb)
	for post in range(4):
		var post_x: float = x - width * 0.20 + float(post) * width * 0.13
		_box(parent, Vector3(0.045, 0.34, 0.045), Vector3(post_x, 2.68, balcony_z - 0.30), metal)
	_box(parent, Vector3(width * 0.58, 0.56, 0.20), Vector3(x, 1.55, -2.98), sign_material)
	_box(parent, Vector3(width * 0.62, 0.08, 0.24), Vector3(x, 1.23, -3.00), metal)
	for ac_index in range(2):
		var ac_z := -8.0 - float(ac_index) * 13.0
		_box(parent, Vector3(0.54, 0.34, 0.38), Vector3(inner_face_x - side * 0.18, 3.85, ac_z), concrete)
		_box(parent, Vector3(0.42, 0.22, 0.06), Vector3(inner_face_x - side * 0.39, 3.85, ac_z), metal)
	_build_graffiti_tag(parent, Vector3(x - side * width * 0.22, 1.08, -2.875))

func _build_shop_entrance(parent: Node3D, facade_x: float, side: float, door_z: float, theme: int) -> void:
	var entrance := Node3D.new()
	entrance.name = "ShopEntrance_Left" if side < 0.0 else "ShopEntrance_Right"
	# The doorway's local X axis runs along the street after a true 90-degree
	# turn. Move its back plane onto the facade rather than leaving a freestanding slab.
	# Keep the entrance turned 90 degrees to the side elevation. Compress its
	# depth and seat it almost flush with the façade, leaving the sidewalk clear.
	entrance.position = Vector3(facade_x + side * 0.19, 0.0, door_z)
	entrance.rotation.y = -side * PI * 0.5
	entrance.scale = Vector3(1.0, 1.0, 0.68)
	parent.add_child(entrance)

	var recess := _mat(Color("#182126"), 0.98)
	var trim := _mat(Color("#d2c5ae"), 0.72)
	var door_glass := _mat(Color("#24424c"), 0.22, 0.18, Color("#326b78"), 0.13)
	var fascia_material: Material = [coral, teal, gold, violet][theme]
	# Dark inset, raised sill and complete frame make this read as a doorway,
	# not a flat window pasted onto the wall.
	var inset := _box(entrance, Vector3(1.48, 2.34, 0.10), Vector3(0.0, 1.17, 0.055), recess)
	inset.name = "ShopDoorRecess"
	var threshold := _box(entrance, Vector3(1.58, 0.085, 0.30), Vector3(0.0, 0.045, 0.13), curb)
	threshold.name = "ShopDoorThreshold"
	var door := _box(entrance, Vector3(0.98, 2.10, 0.055), Vector3(0.0, 1.12, 0.15), door_glass)
	door.name = "ShopDoorLeaf"
	for frame_side in [-1.0, 1.0]:
		_box(entrance, Vector3(0.11, 2.38, 0.22), Vector3(frame_side * 0.67, 1.19, 0.14), trim)
	_box(entrance, Vector3(1.42, 0.13, 0.22), Vector3(0.0, 2.38, 0.14), trim)
	_box(entrance, Vector3(0.035, 2.02, 0.035), Vector3(0.0, 1.13, 0.19), metal)
	var handle := _cylinder(entrance, 0.035, 0.16, Vector3(0.34, 1.04, 0.22), gold, Vector3(PI * 0.5, 0.0, 0.0))
	handle.name = "ShopDoorHandle"

	# Shop display windows flank the doorway along the sidewalk-facing wall.
	for display_side in [-1.0, 1.0]:
		var display_frame := _box(entrance, Vector3(0.94, 1.22, 0.08), Vector3(display_side * 1.42, 1.34, 0.09), metal)
		display_frame.name = "ShopDisplayFrame"
		_box(entrance, Vector3(0.80, 1.06, 0.035), Vector3(display_side * 1.42, 1.34, 0.15), glass_b if display_side < 0.0 else glass_a)
		_box(entrance, Vector3(0.98, 0.07, 0.10), Vector3(display_side * 1.42, 0.70, 0.17), trim)

	var fascia := _box(entrance, Vector3(3.55, 0.58, 0.22), Vector3(0.0, 2.78, 0.12), recess)
	fascia.name = "ShopNameFascia"
	# A thin, vertical sign fascia replaces the oversized shelf that looked like
	# a free-standing wall on the sidewalk.
	_box(entrance, Vector3(3.62, 0.42, 0.14), Vector3(0.0, 2.78, 0.22), fascia_material)
	var shop_name := Label3D.new()
	shop_name.name = "ShopName"
	shop_name.text = "КИСЛОЕ И МЕРЗКОЕ"
	shop_name.font_size = 32
	shop_name.pixel_size = 0.008
	shop_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shop_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	shop_name.modulate = Color("#fff0d8")
	shop_name.outline_size = 8
	shop_name.outline_modulate = Color("#15191c")
	shop_name.position = Vector3(0.0, 2.78, 0.255)
	entrance.add_child(shop_name)


func _build_street_details(parent: Node3D) -> void:
	var theme := _district_for_generation(generation_index)
	_build_street_details_side(parent, -1.0, theme)
	_build_street_details_side(parent, 1.0, theme)
	if rng.randf() < 0.48:
		_build_seated_skater(parent, -1.0 if rng.randf() < 0.5 else 1.0, -17.0 - rng.randf_range(0.0, 11.0))

func _collect_hlod_geometry(node: Node, output: Array[GeometryInstance3D]) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			output.append(child as GeometryInstance3D)
		_collect_hlod_geometry(child, output)


func _apply_decorative_hlod(group: Node3D, end_distance: float, margin: float = 8.0) -> int:
	if not is_instance_valid(group):
		return 0
	var geometry_nodes: Array[GeometryInstance3D] = []
	_collect_hlod_geometry(group, geometry_nodes)
	for geometry in geometry_nodes:
		geometry.visibility_range_begin = 0.0
		geometry.visibility_range_end = end_distance
		geometry.visibility_range_end_margin = margin
		geometry.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	group.set_meta("decorative_hlod_end", end_distance)
	group.set_meta("decorative_hlod_margin", margin)
	group.set_meta("decorative_hlod_geometry_count", geometry_nodes.size())
	return geometry_nodes.size()


func _build_open_trash_bin(
	parent: Node3D,
	bin_index: int,
	side: float,
	body_material: Material,
	lid_material: Material,
	paper_material: Material,
	bottle_material: Material,
	can_material: Material,
	cardboard_material: Material
) -> Node3D:
	var bin := Node3D.new()
	bin.name = "TrashBin_%02d" % bin_index
	bin.position = Vector3(side * (7.12 + float(bin_index) * 0.70), 0.0, -8.08 - float(bin_index) * 0.48)
	bin.rotation.y = side * deg_to_rad(7.0 + float(bin_index) * 5.0)
	parent.add_child(bin)

	var blender_bin_scene := load("res://assets/blender/street-trash-bin.glb") as PackedScene
	if blender_bin_scene != null:
		var blender_bin := blender_bin_scene.instantiate() as Node3D
		if blender_bin != null:
			blender_bin.name = "BlenderOpenTrashBin"
			bin.add_child(blender_bin)
			for imported_root in blender_bin.get_children():
				# The GLB scene has an Empty assembly wrapper. Flatten only that
				# wrapper into the already-positioned game bin while preserving the
				# imported parts' world transforms and nested lid/litter assemblies.
				for art_child in imported_root.get_children():
					var preserved_transform: Transform3D = art_child.global_transform
					imported_root.remove_child(art_child)
					if art_child.name == "BinLid_00":
						art_child.name = "BinLid_%02d" % bin_index
					elif art_child.name == "BinTrash_00":
						art_child.name = "BinTrash_%02d" % bin_index
					bin.add_child(art_child)
					art_child.global_transform = preserved_transform
			blender_bin.queue_free()
			_apply_blender_pbr_materials(bin)
			bin.set_meta("blender_art_model", true)
			return bin

	# The bin lies on its side: the missing top cap becomes a clearly visible
	# open mouth facing the approaching camera instead of a closed upright can.
	var shell_mesh := CylinderMesh.new()
	shell_mesh.top_radius = 0.22
	shell_mesh.bottom_radius = 0.22
	shell_mesh.height = 0.58
	shell_mesh.radial_segments = 20
	shell_mesh.rings = 2
	shell_mesh.cap_top = false
	shell_mesh.cap_bottom = true
	var shell := _mesh(bin, shell_mesh, body_material, Vector3(0.0, 0.24, 0.0), Vector3(PI * 0.5, 0.0, 0.0))
	shell.name = "BinShell"

	var interior_mesh := CylinderMesh.new()
	interior_mesh.top_radius = 0.185
	interior_mesh.bottom_radius = 0.185
	interior_mesh.height = 0.012
	interior_mesh.radial_segments = 20
	var interior := _mesh(bin, interior_mesh, _mat(Color("#172126"), 0.99), Vector3(0.0, 0.24, -0.255), Vector3(PI * 0.5, 0.0, 0.0))
	interior.name = "BinInterior"

	var mouth_rim_mesh := TorusMesh.new()
	mouth_rim_mesh.inner_radius = 0.190
	mouth_rim_mesh.outer_radius = 0.232
	mouth_rim_mesh.ring_segments = 24
	mouth_rim_mesh.rings = 6
	var mouth_rim := _mesh(bin, mouth_rim_mesh, lid_material, Vector3(0.0, 0.24, 0.285))
	mouth_rim.name = "BinOpenRim"

	for band_index in range(2):
		var band_mesh := TorusMesh.new()
		band_mesh.inner_radius = 0.207
		band_mesh.outer_radius = 0.224
		band_mesh.ring_segments = 20
		band_mesh.rings = 5
		_mesh(bin, band_mesh, lid_material, Vector3(0.0, 0.24, -0.10 + float(band_index) * 0.20))

	var lid := Node3D.new()
	lid.name = "BinLid_%02d" % bin_index
	lid.position = Vector3(side * 0.34, 0.025, 0.34)
	lid.rotation.y = -side * 0.18
	bin.add_child(lid)
	var lid_mesh := CylinderMesh.new()
	lid_mesh.top_radius = 0.235
	lid_mesh.bottom_radius = 0.235
	lid_mesh.height = 0.035
	lid_mesh.radial_segments = 20
	var lid_disk := _mesh(lid, lid_mesh, body_material)
	lid_disk.name = "LidDisk"
	_box(lid, Vector3(0.095, 0.035, 0.075), Vector3(0.0, 0.028, 0.0), lid_material)

	var trash := Node3D.new()
	trash.name = "BinTrash_%02d" % bin_index
	bin.add_child(trash)
	var bottle_mesh := CylinderMesh.new()
	bottle_mesh.top_radius = 0.034
	bottle_mesh.bottom_radius = 0.047
	bottle_mesh.height = 0.19
	bottle_mesh.radial_segments = 12
	var bottle := _mesh(trash, bottle_mesh, bottle_material, Vector3(-0.075, 0.285, 0.145), Vector3(PI * 0.5, 0.0, 0.0))
	bottle.name = "DiscardedBottle"
	_cylinder(trash, 0.034, 0.045, Vector3(-0.075, 0.285, 0.245), bottle_material, Vector3(PI * 0.5, 0.0, 0.0))
	var paper := _box(trash, Vector3(0.105, 0.072, 0.045), Vector3(0.065, 0.315, 0.18), paper_material, Vector3(0.24, -0.18, 0.28))
	paper.name = "CrumpledPaper"
	var can_mesh := CylinderMesh.new()
	can_mesh.top_radius = 0.038
	can_mesh.bottom_radius = 0.038
	can_mesh.height = 0.105
	can_mesh.radial_segments = 12
	var can := _mesh(trash, can_mesh, can_material, Vector3(0.105, 0.19, 0.095), Vector3(PI * 0.5, 0.0, 0.0))
	can.name = "DiscardedCan"
	if bin_index == 1:
		var carton := _box(trash, Vector3(0.12, 0.10, 0.085), Vector3(-0.02, 0.20, 0.12), cardboard_material, Vector3(-0.12, 0.32, 0.16))
		carton.name = "FlattenedCarton"
		var second_paper := _box(trash, Vector3(0.085, 0.055, 0.04), Vector3(0.04, 0.36, 0.10), paper_material, Vector3(0.32, -0.24, -0.18))
		second_paper.name = "PaperCup"
	return bin


func _build_street_details_side(parent: Node3D, side: float, theme: int) -> void:
	for lamp_index in range(2):
		var z := -6.0 - float(lamp_index) * 22.0
		var x: float = side * 6.8
		var lamp_post := Node3D.new()
		lamp_post.name = "StreetLamp_%s_%02d" % [str(side), lamp_index]
		lamp_post.position = Vector3(x, 0.0, z)
		parent.add_child(lamp_post)
		var lamp_scene := load("res://assets/blender/street-lamp.glb") as PackedScene
		var authored_lamp := lamp_scene.instantiate() as Node3D if lamp_scene != null else null
		if authored_lamp != null:
			authored_lamp.name = "BlenderStreetLamp"
			if side < 0.0:
				authored_lamp.rotation.y = PI
			lamp_post.add_child(authored_lamp)
			_apply_blender_pbr_materials(authored_lamp)
		else:
			_cylinder(lamp_post, 0.075, 3.8, Vector3(0.0, 1.82, 0.0), metal)
			_box(lamp_post, Vector3(0.48, 0.10, 0.18), Vector3(-side * 0.20, 3.65, 0.0), metal, Vector3(0.0, 0.0, side * 0.16))
			_box(lamp_post, Vector3(0.34, 0.08, 0.20), Vector3(-side * 0.36, 3.55, 0.0), lamp_glow)
			_cylinder(lamp_post, 0.045, 0.24, Vector3(0.0, 3.45, 0.0), gold)
		_apply_decorative_hlod(lamp_post, 128.0, 12.0)
	var prop_z := -13.0 - float(side > 0.0) * 10.0
	var street_fixture := Node3D.new()
	street_fixture.name = "StreetFixture_Left" if side < 0.0 else "StreetFixture_Right"
	street_fixture.position = Vector3(side * 7.35, 0.0, prop_z)
	parent.add_child(street_fixture)
	var cabinet_scene := load("res://assets/blender/street-cabinet.glb") as PackedScene
	var authored_cabinet := cabinet_scene.instantiate() as Node3D if cabinet_scene != null else null
	if authored_cabinet != null:
		authored_cabinet.name = "BlenderStreetCabinet"
		street_fixture.add_child(authored_cabinet)
		_apply_blender_pbr_materials(authored_cabinet)
	else:
		_box(street_fixture, Vector3(0.72, 0.74, 0.68), Vector3(0.0, 0.27, 0.0), metal)
		_box(street_fixture, Vector3(0.76, 0.08, 0.72), Vector3(0.0, 0.68, 0.0), [coral, teal, gold, violet][theme])
	_apply_decorative_hlod(street_fixture, 112.0, 10.0)
	var street_bench := Node3D.new()
	street_bench.name = "StreetBench_Left" if side < 0.0 else "StreetBench_Right"
	var facade_key := "building_inner_left_x" if side < 0.0 else "building_inner_right_x"
	var inner_face_x := float(parent.get_meta(facade_key, side * 10.0))
	# Backrest is offset 33 cm toward the facade, so it touches the wall
	# without pushing the seat into the building footprint.
	street_bench.position = Vector3(inner_face_x - side * 0.33, 0.0, -27.0)
	parent.add_child(street_bench)
	_build_bench_model(street_bench, 1.48, true, side)
	_apply_decorative_hlod(street_bench, 116.0, 10.0)
	var street_bins := Node3D.new()
	street_bins.name = "StreetBins_%s" % str(side)
	parent.add_child(street_bins)
	var trash_paper := _mat(Color("#d8d0bc"), 0.96)
	var trash_bottle := _mat(Color("#5d9676"), 0.28, 0.12)
	var trash_can := _mat(Color("#c4c8c1"), 0.48, 0.56)
	var trash_cardboard := _mat(Color("#a47b52"), 0.98)
	_build_open_trash_bin(street_bins, 0, side, teal, metal, trash_paper, trash_bottle, trash_can, trash_cardboard)
	_build_open_trash_bin(street_bins, 1, side, violet, gold, trash_paper, trash_bottle, trash_can, trash_cardboard)
	_apply_decorative_hlod(street_bins, 96.0, 8.0)
	for litter_index in range(3):
		var litter_x: float = float(side) * rng.randf_range(6.75, 8.35)
		var litter_z: float = -5.0 - float(litter_index) * 8.2 - rng.randf_range(0.0, 2.0)
		var litter := Node3D.new()
		litter.name = "StreetLitter_%s_%02d" % [str(side), litter_index]
		litter.position = Vector3(litter_x, 0.0, litter_z)
		parent.add_child(litter)
		_box(litter, Vector3(0.20, 0.018, 0.14), Vector3(0.0, 0.012, 0.0), curb, Vector3(0.0, rng.randf_range(-PI, PI), rng.randf_range(-0.12, 0.12)))
		_apply_decorative_hlod(litter, 88.0, 8.0)
	if theme == 1:
		for crate_index in range(3):
			var crate := Node3D.new()
			crate.name = "StreetCrate_%s_%02d" % [str(side), crate_index]
			crate.position = Vector3(side * (6.9 + float(crate_index) * 0.55), 0.0, -19.0 - float(crate_index) * 0.38)
			parent.add_child(crate)
			_box(crate, Vector3(0.48, 0.42, 0.46), Vector3(0.0, 0.22, 0.0), brick)
			_apply_decorative_hlod(crate, 104.0, 8.0)

func _build_graffiti_tag(parent: Node3D, origin: Vector3) -> void:
	var red := _mat(Color("#d65c4b"), 0.94)
	var ochre := _mat(Color("#e5b85e"), 0.92)
	var dark := _mat(Color("#29383d"), 0.98)
	var dark_strokes: Array[Transform3D] = []
	var red_strokes: Array[Transform3D] = []
	var ochre_strokes: Array[Transform3D] = []
	var red_specks: Array[Transform3D] = []
	var ochre_specks: Array[Transform3D] = []
	for stroke in range(7):
		var x := -0.62 + float(stroke) * 0.19
		var h := 0.32 + float((stroke * 3) % 4) * 0.095
		var dark_size := Vector3(0.075, h, 0.028)
		var dark_position := origin + Vector3(x, h * 0.10, 0.0)
		var dark_rotation := Vector3(0.0, 0.0, float(stroke % 2) * 0.18 - 0.09)
		dark_strokes.append(_make_box_transform(dark_size, dark_position, dark_rotation))
		var highlight_size := Vector3(0.043, h * 0.80, 0.014)
		var highlight_position := origin + Vector3(x + 0.025, h * 0.10 + 0.012, 0.018)
		var highlight_transform := _make_box_transform(highlight_size, highlight_position)
		if stroke % 2 == 0:
			red_strokes.append(highlight_transform)
		else:
			ochre_strokes.append(highlight_transform)
	for speck in range(16):
		var speck_position := origin + Vector3(rng.randf_range(-0.82, 0.82), rng.randf_range(-0.38, 0.42), 0.032)
		var speck_transform := _make_box_transform(Vector3(0.025, 0.025, 0.012), speck_position)
		if speck % 3 == 0:
			ochre_specks.append(speck_transform)
		else:
			red_specks.append(speck_transform)
	red_strokes.append_array(red_specks)
	ochre_strokes.append_array(ochre_specks)
	var graffiti_bounds := AABB(origin + Vector3(-0.95, -0.55, -0.04), Vector3(1.9, 1.10, 0.12))
	# The painted lines and chips share three materials. Each color is one
	# MultiMesh draw; the facade remains visible after the small graffiti LOD ends.
	_add_box_multimesh(parent, "GraffitiDarkBatch", dark, dark_strokes, graffiti_bounds, 92.0)
	_add_box_multimesh(parent, "GraffitiRedBatch", red, red_strokes, graffiti_bounds, 92.0)
	_add_box_multimesh(parent, "GraffitiOchreBatch", ochre, ochre_strokes, graffiti_bounds, 92.0)


func _build_seated_skater(parent: Node3D, side: float, z: float) -> void:
	var person := Node3D.new()
	person.name = "SeatedStreetSkater"
	person.position = Vector3(side * 7.55, 0.0, z)
	person.rotation.y = -side * 0.18
	parent.add_child(person)
	var hoodie := _mat(Color("#344c5c"), 0.96)
	var pants := _mat(Color("#34363d"), 0.98)
	var skin := _mat(Color("#c58d70"), 0.94)
	var shoes := _mat(Color("#d5d0c5"), 0.88)
	var dark := _mat(Color("#252b31"), 0.98)
	_box(person, Vector3(0.96, 0.18, 0.42), Vector3(0.0, 0.22, 0.0), concrete)
	var torso := CapsuleMesh.new()
	torso.radius = 0.23
	torso.height = 0.64
	_mesh(person, torso, hoodie, Vector3(0.0, 0.73, 0.03), Vector3(0.18, 0.0, 0.0))
	var head := SphereMesh.new()
	head.radius = 0.16
	head.height = 0.32
	_mesh(person, head, skin, Vector3(0.0, 1.16, -0.05))
	for arm_side in [-1.0, 1.0]:
		_cylinder(person, 0.07, 0.46, Vector3(arm_side * 0.28, 0.70, 0.02), hoodie, Vector3(0.0, 0.0, arm_side * 0.55))
		_box(person, Vector3(0.15, 0.13, 0.50), Vector3(arm_side * 0.19, 0.32, -0.40), pants)
		_box(person, Vector3(0.18, 0.10, 0.28), Vector3(arm_side * 0.21, 0.17, -0.73), shoes)
	var board := _box(person, Vector3(0.25, 0.045, 0.78), Vector3(side * 0.72, 0.06, -0.18), dark)
	board.rotation.y = side * 0.25
	for wheel_z in [-0.43, 0.43]:
		for wheel_x in [-0.14, 0.14]:
			_cylinder(person, 0.052, 0.045, Vector3(side * 0.72 + wheel_x, 0.015, -0.18 + wheel_z), shoes, Vector3(PI * 0.5, 0.0, 0.0))
	_apply_decorative_hlod(person, 112.0, 10.0)





func _build_grind_bench(parent: Node3D, length: float) -> void:
	var model := Node3D.new()
	model.name = "BlenderGrindBench"
	parent.add_child(model)
	var packed := load("res://assets/blender/grind-bench.glb") as PackedScene
	if packed != null:
		var authored := packed.instantiate() as Node3D
		if authored != null:
			authored.name = "BlenderModeledGrindBench"
			authored.scale = Vector3(1.0, 1.0, length / 3.36)
			model.add_child(authored)
			_apply_blender_pbr_materials(authored)
			parent.set_meta("bench_grind_top_height", 0.54)
			return
	# Keep the original mesh construction as a defensive fallback for editor use
	# when the Blender export step has not yet been run.
	var half_length := length * 0.5
	for slat_index in range(5):
		var z := -half_length + 0.36 + float(slat_index) * ((length - 0.72) / 4.0)
		_box(model, Vector3(0.70, 0.075, 0.69), Vector3(0.0, 0.54, z), bench_wood)
		_box(model, Vector3(0.78, 0.035, 0.055), Vector3(0.0, 0.505, z - 0.31), metal)
		_box(model, Vector3(0.78, 0.035, 0.055), Vector3(0.0, 0.505, z + 0.31), metal)
	for z in [-half_length + 0.48, half_length - 0.48]:
		for side in [-1.0, 1.0]:
			_box(model, Vector3(0.075, 0.49, 0.075), Vector3(side * 0.24, 0.255, z), metal)
		_box(model, Vector3(0.62, 0.075, 0.20), Vector3(0.0, 0.06, z), metal)
	for side in [-1.0, 1.0]:
		_box(model, Vector3(0.045, 0.035, length - 0.18), Vector3(side * 0.365, 0.585, 0.0), gold)
	parent.set_meta("bench_grind_top_height", 0.54)

func _build_bench_model(parent: Node3D, width: float, along_street: bool = false, street_side: float = -1.0) -> void:
	var model := Node3D.new()
	model.name = "BenchModel"
	model.rotation.y = -street_side * PI * 0.5 if along_street else 0.0
	parent.add_child(model)
	var packed := load("res://assets/blender/street-bench.glb") as PackedScene
	if packed != null:
		var authored := packed.instantiate() as Node3D
		if authored != null:
			authored.name = "BlenderModeledStreetBench"
			authored.scale = Vector3(width / 1.48, 1.0, 1.0)
			model.add_child(authored)
			_apply_blender_pbr_materials(authored)
			return
	var leg_spacing := width * 0.37
	for slat in range(4):
		var seat_z := -0.20 + float(slat) * 0.13
		_box(model, Vector3(width, 0.065, 0.105), Vector3(0.0, 0.47, seat_z), bench_wood)
	for side in [-1.0, 1.0]:
		_box(model, Vector3(0.075, 0.48, 0.075), Vector3(side * leg_spacing, 0.24, 0.02), metal)
		_box(model, Vector3(0.075, 0.62, 0.075), Vector3(side * leg_spacing, 0.74, -0.29), metal, Vector3(-0.10, 0.0, 0.0))
		_box(model, Vector3(0.16, 0.075, 0.58), Vector3(side * leg_spacing, 0.10, -0.02), metal)
	for slat in range(3):
		_box(model, Vector3(width, 0.095, 0.065), Vector3(0.0, 0.68 + float(slat) * 0.15, -0.33), bench_wood)
	_box(model, Vector3(width * 0.82, 0.055, 0.055), Vector3(0.0, 0.63, -0.29), metal)


func _can_spawn_social_obstacle() -> bool:
	if distance_travelled - last_social_spawn_distance < SOCIAL_OBSTACLE_MIN_INTERVAL:
		return false
	var active_social := 0
	for record in obstacle_records:
		var kind := str(record.get("kind", ""))
		var node := record.get("node") as Node3D
		if kind in ["pedestrian", "rolling_stroller"] and is_instance_valid(node) and not bool(node.get_meta("resolved", false)):
			active_social += 1
	return active_social < MAX_ACTIVE_SOCIAL_OBSTACLES

func _random_obstacle_kind() -> String:
	# Social encounters are deliberately infrequent and limited to one active
	# crossing. Both the grandmother and the baby stroller share this pool.
	if _can_spawn_social_obstacle() and rng.randf() < SOCIAL_OBSTACLE_CHANCE:
		return "pedestrian" if rng.randf() < 0.5 else "rolling_stroller"
	var kinds: Array[String] = ["jump", "rail", "ramp", "bin", "bench", "bench_rail", "barrier", "cone", "debris"]
	return kinds[rng.randi_range(0, kinds.size() - 1)]

func _build_wave_set(parent: Node3D, challenge: float, seed_index: int) -> void:
	var used_lanes: Array[int] = []
	for wave in range(3):
		_build_wave_entry(parent, challenge, wave, used_lanes)


func _build_grounded_ramp_wedge(
	parent: Node3D,
	width: float,
	length: float,
	rise: float,
	material: Material,
	top_material: Material = null
) -> MeshInstance3D:
	var authored_scene := load("res://assets/blender/ramp-kicker.glb") as PackedScene
	if authored_scene != null:
		var assembly := authored_scene.instantiate() as Node3D
		if assembly != null:
			assembly.name = "BlenderRampAssembly"
			assembly.scale = Vector3(width / 2.85, 1.0, length / 2.80)
			parent.add_child(assembly)
			_apply_blender_pbr_materials(assembly)
			var authored_deck := assembly.find_child("RideDeck", true, false) as MeshInstance3D
			var authored_body := assembly.find_child("RampWedgeBody", true, false) as MeshInstance3D
			if authored_deck != null and authored_body != null and authored_deck.mesh != null and authored_body.mesh != null:
				authored_deck.name = "GroundedRampWedge"
				authored_body.name = "RampWedgeBody"
				# Keep the road entry at y=0 and the underside at y=-0.12 for
				# every ramp variant. Scale the ride deck and wedge top separately
				# instead of scaling the whole assembly through the road plane.
				var deck_arrays := authored_deck.mesh.surface_get_arrays(0)
				var deck_vertices: PackedVector3Array = deck_arrays[Mesh.ARRAY_VERTEX]
				for vertex_index in range(deck_vertices.size()):
					var deck_vertex := deck_vertices[vertex_index]
					deck_vertex.y *= rise / 0.64
					deck_vertices[vertex_index] = deck_vertex
				deck_arrays[Mesh.ARRAY_VERTEX] = deck_vertices
				var deck_normals := PackedVector3Array()
				var deck_normal := Vector3(0.0, 1.0, rise / maxf(length, 0.001)).normalized()
				for vertex_index in range(deck_vertices.size()):
					deck_normals.append(deck_normal)
				deck_arrays[Mesh.ARRAY_NORMAL] = deck_normals
				var deck_mesh := ArrayMesh.new()
				deck_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, deck_arrays)
				deck_mesh.surface_set_material(0, top_material if top_material != null else material)
				authored_deck.mesh = deck_mesh
				var body_arrays := authored_body.mesh.surface_get_arrays(0)
				var body_vertices: PackedVector3Array = body_arrays[Mesh.ARRAY_VERTEX]
				for vertex_index in range(body_vertices.size()):
					var body_vertex := body_vertices[vertex_index]
					body_vertex.y = -0.12 if body_vertex.y < -0.06 else body_vertex.y * rise / 0.64
					body_vertices[vertex_index] = body_vertex
				body_arrays[Mesh.ARRAY_VERTEX] = body_vertices
				var body_mesh := ArrayMesh.new()
				body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body_arrays)
				var body_tool := SurfaceTool.new()
				body_tool.create_from(body_mesh, 0)
				body_tool.generate_normals()
				body_mesh = body_tool.commit()
				body_mesh.surface_set_material(0, material)
				authored_body.mesh = body_mesh
				authored_deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				authored_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				authored_deck.set_meta("has_uv_mapped_deck", true)
				return authored_deck
			assembly.queue_free()
	var half_width := width * 0.5
	var half_length := length * 0.5
	# Entry is flush with the road. The far edge rises to the kicker crown.
	# The underside is flat and slightly below the road to prevent z-fighting.
	var a := Vector3(-half_width, 0.0, half_length)
	var b := Vector3(half_width, 0.0, half_length)
	var c := Vector3(-half_width, rise, -half_length)
	var d := Vector3(half_width, rise, -half_length)
	var a0 := Vector3(-half_width, -0.12, half_length)
	var b0 := Vector3(half_width, -0.12, half_length)
	var c0 := Vector3(-half_width, -0.12, -half_length)
	var d0 := Vector3(half_width, -0.12, -half_length)

	# The ride deck is its own UV-mapped surface. Older wedges used a
	# single untextured SurfaceTool mesh with no UVs, which made the upper face
	# look like a flat/missing material on several mobile renderers.
	var deck_tool := SurfaceTool.new()
	deck_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vertex in [a, b, d, a, d, c]:
		deck_tool.set_uv(Vector2(
			((vertex.x + half_width) / maxf(width, 0.001)) * 2.4,
			((half_length - vertex.z) / maxf(length, 0.001)) * 2.2
		))
		deck_tool.add_vertex(vertex)
	deck_tool.generate_normals()
	var deck_mesh := deck_tool.commit()
	deck_mesh.surface_set_material(0, top_material if top_material != null else material)
	var visual := MeshInstance3D.new()
	visual.name = "GroundedRampWedge"
	visual.mesh = deck_mesh
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(visual)

	# Keep the solid wedge body separate so the top texture is never replaced
	# by the side-wall material or lost to a missing UV channel.
	var body_tool := SurfaceTool.new()
	body_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body_triangles: Array[Vector3] = [
		a, c, c0, a, c0, a0,
		b, d, d0, b, d0, b0,
		a, a0, b0, a, b0, b,
		c, d, d0, c, d0, c0,
		a0, b0, d0, a0, d0, c0
	]
	for vertex in body_triangles:
		body_tool.add_vertex(vertex)
	body_tool.generate_normals()
	var body_mesh := body_tool.commit()
	body_mesh.surface_set_material(0, material)
	var body := MeshInstance3D.new()
	body.name = "RampWedgeBody"
	body.mesh = body_mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(body)
	visual.set_meta("has_uv_mapped_deck", true)
	return visual


func _build_wave_entry(parent: Node3D, challenge: float, wave: int, used_lanes: Array[int]) -> void:
	var lane := rng.randi_range(0, 2)
	var attempts := 0
	while used_lanes.has(lane) and attempts < 6:
		lane = rng.randi_range(0, 2)
		attempts += 1
	used_lanes.append(lane)
	var kind := _random_obstacle_kind()
	var z := -7.0 - float(wave) * 10.5 + rng.randf_range(-2.8, 2.8)
	_add_obstacle(parent, lane, z, kind)
	var coin_lane := (lane + rng.randi_range(1, 2)) % 3
	_add_coin_line(parent, coin_lane, z - 2.0, rng.randi_range(3, 5))
	if challenge > 0.72 and wave == 1 and rng.randf() < 0.48:
		var second_lane := (lane + 1) % 3
		_add_obstacle(parent, second_lane, z - 0.75, "jump" if kind != "jump" else "barrier")

func _add_obstacle(parent: Node3D, lane: int, z: float, kind: String) -> void:
	var root := Node3D.new()
	root.name = "Obstacle_" + kind.to_upper()
	root.position = Vector3(float(LANE_X[lane]), 0.0, z)
	parent.add_child(root)
	var record_lane := lane
	match kind:
		"jump", "barrier":
			if kind == "barrier":
				var barrier_scene := load("res://assets/blender/road-barrier.glb") as PackedScene
				var authored_barrier := barrier_scene.instantiate() as Node3D if barrier_scene != null else null
				if authored_barrier != null:
					authored_barrier.name = "BlenderRoadBarrier"
					root.add_child(authored_barrier)
					_apply_blender_pbr_materials(authored_barrier)
				else:
					_build_fallback_road_barrier(root)
			else:
				var jump_box_scene := load("res://assets/blender/obstacle-middle.glb") as PackedScene
				var authored_jump_box := jump_box_scene.instantiate() as Node3D if jump_box_scene != null else null
				if authored_jump_box != null:
					authored_jump_box.name = "BlenderJumpBox"
					root.add_child(authored_jump_box)
					_apply_blender_pbr_materials(authored_jump_box)
					_fit_authored_model_to_size(authored_jump_box, Vector3(2.0, 0.68, 0.48))
				else:
					_box(root, Vector3(2.0, 0.68, 0.48), Vector3(0.0, 0.34, 0.0), gold)
				_box(root, Vector3(2.12, 0.10, 0.56), Vector3(0.0, 0.72, 0.0), metal)
				for stripe in range(6):
					_box(root, Vector3(0.12, 0.70, 0.52), Vector3(-0.84 + float(stripe) * 0.34, 0.35, -0.015), gold if stripe % 2 == 0 else coral, Vector3(0.0, 0.0, 0.18))
		"wall":
			_box(root, Vector3(2.18, 1.88, 0.82), Vector3(0.0, 0.94, 0.0), brick)
			_box(root, Vector3(2.28, 0.18, 0.90), Vector3(0.0, 1.92, 0.0), metal)
			_box(root, Vector3(0.20, 1.82, 0.05), Vector3(-0.52, 0.95, -0.44), gold)
			_box(root, Vector3(0.20, 1.82, 0.05), Vector3(0.52, 0.95, -0.44), gold)
		"rail":
			# The runtime grind target now uses the Blender-processed, licensed Kenney
			# rail mesh. Collision and grind metadata remain owned by this obstacle root.
			var authored_rail_scene := load("res://assets/blender/rail-low.glb") as PackedScene
			if authored_rail_scene != null:
				var authored_rail := authored_rail_scene.instantiate() as Node3D
				if authored_rail != null:
					authored_rail.name = "BlenderProcessedStreetRail"
					authored_rail.position = Vector3(0.0, 0.07, 0.0)
					authored_rail.scale = Vector3(1.0, 1.0, 4.0)
					root.add_child(authored_rail)
					_apply_blender_pbr_materials(authored_rail)
				else:
					_build_fallback_rail_visual(root)
			else:
				_build_fallback_rail_visual(root)
		"bin":
			# The bin is built upright in its own local space, then laid on its side
			# with its long axis explicitly spanning the road (world X), not travel Z.
			var fallen_bin := Node3D.new()
			fallen_bin.name = "FallenBinAcrossRoad"
			fallen_bin.position = Vector3(-0.04, 0.36, 0.0)
			fallen_bin.rotation.z = -PI * 0.5
			root.add_child(fallen_bin)
			var body := CylinderMesh.new()
			body.top_radius = 0.35
			body.bottom_radius = 0.35
			body.height = 0.98
			body.radial_segments = 32
			body.rings = 5
			_mesh(fallen_bin, body, metal)
			_cylinder(fallen_bin, 0.375, 0.075, Vector3(0.0, 0.48, 0.0), gold)
			_cylinder(fallen_bin, 0.305, 0.025, Vector3(0.0, 0.525, 0.0), _mat(Color("#171d20"), 0.98))
			for rib in range(12):
				var angle := TAU * float(rib) / 12.0
				_box(fallen_bin, Vector3(0.045, 0.76, 0.045), Vector3(cos(angle) * 0.34, 0.0, sin(angle) * 0.34), concrete)
			for side in [-1.0, 1.0]:
				_box(fallen_bin, Vector3(0.12, 0.055, 0.08), Vector3(side * 0.18, -0.48, 0.0), gold)
			# Loose rubbish spills outward from the exposed end of the bin.
			for piece_index in range(rng.randi_range(4, 8)):
				var piece_size := rng.randf_range(0.12, 0.30)
				var piece_position := Vector3(rng.randf_range(0.40, 1.30), 0.025 + piece_size * 0.10, rng.randf_range(-0.58, 0.58))
				match rng.randi_range(0, 3):
					0:
						var bag_mesh := SphereMesh.new()
						bag_mesh.radius = piece_size * 0.62
						bag_mesh.height = piece_size * 1.20
						var bag_node := _mesh(root, bag_mesh, _mat(Color("#273438") if rng.randf() < 0.5 else Color("#49565a"), 0.98), piece_position)
						bag_node.scale = Vector3(1.3, 0.78, 1.0)
					1:
						_box(root, Vector3(piece_size * 1.7, 0.018, piece_size * 1.1), piece_position, curb, Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(-PI, PI), rng.randf_range(-0.15, 0.15)))
					2:
						_cylinder(root, piece_size * 0.25, piece_size * 0.8, piece_position, coral if rng.randf() < 0.5 else gold, Vector3(0.0, 0.0, rng.randf_range(-0.5, 0.5)))
					_:
						var fruit := SphereMesh.new()
						fruit.radius = piece_size * 0.34
						fruit.height = piece_size * 0.62
						_mesh(root, fruit, teal if rng.randf() < 0.5 else coral, piece_position)
		"cone":
			var cone_scene := load("res://assets/blender/traffic-cone.glb") as PackedScene
			var authored_cone := cone_scene.instantiate() as Node3D if cone_scene != null else null
			if authored_cone != null:
				authored_cone.name = "BlenderTrafficCone"
				root.add_child(authored_cone)
				_apply_blender_pbr_materials(authored_cone)
			else:
				var cone_mesh := CylinderMesh.new()
				cone_mesh.top_radius = 0.035
				cone_mesh.bottom_radius = 0.24
				cone_mesh.height = 0.62
				cone_mesh.radial_segments = 20
				_mesh(root, cone_mesh, coral, Vector3(0.0, 0.31, 0.0))
				_box(root, Vector3(0.50, 0.055, 0.50), Vector3(0.0, 0.035, 0.0), metal)
		"debris":
			for piece in range(5):
				var size := rng.randf_range(0.18, 0.42)
				_box(root, Vector3(size, size * 0.28, size * 0.72), Vector3(rng.randf_range(-0.62, 0.62), size * 0.14, rng.randf_range(-0.42, 0.42)), brick if piece % 2 == 0 else curb, Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-PI, PI), rng.randf_range(-0.2, 0.2)))
		"bench":
			_build_bench_model(root, 1.92)
		"bench_rail":
			_build_grind_bench(root, 3.55)
			root.set_meta("grind_half_length", 1.72)
			root.set_meta("grind_trigger_range", 2.35)
			root.set_meta("grind_deck_height", 0.42)
			root.set_meta("grind_style", "BLUNTSLIDE")
			root.set_meta("is_bench_grind", true)
		"ramp":
			var approach_yaw := deg_to_rad(rng.randf_range(13.0, 18.0)) * (-1.0 if rng.randf() < 0.5 else 1.0)
			root.rotation.y = approach_yaw
			root.set_meta("ramp_approach_yaw", approach_yaw)
			# Trigger early enough for the full Ollie preload before the entry lip.
			root.set_meta("approach_trigger_range", 3.20)
			root.set_meta("ramp_launch_height", 0.20)
			root.set_meta("ramp_grounded", true)
			var variant := rng.randi_range(0, 2)
			root.set_meta("ramp_variant", variant)
			var ramp_color: Material = [teal, coral, violet][variant]
			var ramp_width := 2.85
			var ramp_length := 2.80
			var ramp_rise := 0.64
			var ramp_material: Material = ramp_color
			match variant:
				0:
					# Street kicker with solid side walls and metal coping.
					var deck_material := ramp_top_material.duplicate() as StandardMaterial3D
					deck_material.albedo_color = Color("#8fcfc0")
					_build_grounded_ramp_wedge(root, ramp_width, ramp_length, ramp_rise, ramp_material, deck_material)
					var angle := atan2(ramp_rise, ramp_length)
					for side in [-1.0, 1.0]:
						_box(root, Vector3(0.11, 0.12, ramp_length * 0.88), Vector3(side * 1.34, ramp_rise * 0.5 + 0.075, 0.0), metal, Vector3(angle, 0.0, 0.0))
					_box(root, Vector3(2.55, 0.05, 0.09), Vector3(0.0, ramp_rise + 0.025, -ramp_length * 0.5 + 0.015), gold)
					_cylinder(root, 0.065, 2.50, Vector3(0.0, ramp_rise + 0.07, -ramp_length * 0.5 + 0.08), metal, Vector3(PI * 0.5, 0.0, 0.0))
				1:
					# DIY plywood kicker. Grip/metal ribs follow the actual wedge plane.
					ramp_width = 2.65
					ramp_length = 2.85
					ramp_rise = 0.52
					var deck_material := ramp_top_material.duplicate() as StandardMaterial3D
					deck_material.albedo_color = Color("#bd9a79")
					_build_grounded_ramp_wedge(root, ramp_width, ramp_length, ramp_rise, brick, deck_material)
					var wood_angle := atan2(ramp_rise, ramp_length)
					for stripe in range(6):
						var stripe_z := -1.15 + float(stripe) * 0.40
						var surface_t := clampf((ramp_length * 0.5 - stripe_z) / ramp_length, 0.0, 1.0)
						var stripe_y := ramp_rise * surface_t + 0.012
						_box(root, Vector3(2.28, 0.018, 0.035), Vector3(0.0, stripe_y, stripe_z), metal, Vector3(wood_angle, 0.0, 0.0))
					_box(root, Vector3(2.48, 0.035, 0.07), Vector3(0.0, ramp_rise + 0.018, -ramp_length * 0.5 + 0.015), gold)
				_:
					# Compact steep kicker with a road-flush entry edge.
					ramp_width = 2.85
					ramp_length = 1.85
					ramp_rise = 0.40
					var deck_material := ramp_top_material.duplicate() as StandardMaterial3D
					deck_material.albedo_color = Color("#afa0d1")
					_build_grounded_ramp_wedge(root, ramp_width, ramp_length, ramp_rise, ramp_material, deck_material)
					var kicker_angle := atan2(ramp_rise, ramp_length)
					_box(root, Vector3(2.54, 0.045, 0.075), Vector3(0.0, ramp_rise + 0.022, -ramp_length * 0.5 + 0.015), gold)
					for rib_index in range(5):
						var rib_z := -0.72 + float(rib_index) * 0.34
						var rib_t := clampf((ramp_length * 0.5 - rib_z) / ramp_length, 0.0, 1.0)
						_box(root, Vector3(2.16, 0.014, 0.028), Vector3(0.0, ramp_rise * rib_t + 0.012, rib_z), metal, Vector3(kicker_angle, 0.0, 0.0))
			root.set_meta("ramp_width", ramp_width)
			root.set_meta("ramp_length", ramp_length)
			root.set_meta("ramp_rise", ramp_rise)
		"pedestrian", "rolling_stroller":
			record_lane = -1
			# Both props enter from one randomly selected edge and travel straight
			# across all three lanes. They never turn around or patrol the sidewalk.
			var crossing_side := -1.0 if rng.randf() < 0.5 else 1.0
			var crossing_direction := -crossing_side
			root.position.x = crossing_side * CROSSING_EDGE_X
			root.set_meta("move_direction", crossing_direction)
			root.set_meta("crossing_end_x", -crossing_side * CROSSING_EDGE_X)
			root.set_meta("crossing_speed", CROSSING_SPEED + rng.randf_range(-0.25, 0.25))
			root.set_meta("crossing_finished", false)
			root.set_meta("crossing_started", false)
			var pivot := Node3D.new()
			pivot.name = "FallPivot"
			pivot.position.y = 1.30 if kind == "pedestrian" else 0.0
			root.add_child(pivot)
			if kind == "pedestrian":
				root.set_meta("walk_clock", rng.randf_range(0.0, TAU))
				_build_grandma_pedestrian(pivot)
			else:
				_build_rolling_stroller(pivot)
				root.set_meta("stroller_wheels", pivot.get_meta("stroller_wheels", []))
				root.set_meta("player_contact", false)
				var contact_area := Area3D.new()
				contact_area.name = "StrollerContactArea"
				contact_area.collision_layer = 0
				contact_area.collision_mask = 2
				contact_area.monitoring = true
				var contact_shape := CollisionShape3D.new()
				contact_shape.name = "CollisionShape3D"
				var stroller_shape := BoxShape3D.new()
				stroller_shape.size = Vector3(0.92, 0.88, 1.14)
				contact_shape.shape = stroller_shape
				contact_shape.position = Vector3(0.0, 0.55, 0.0)
				contact_area.add_child(contact_shape)
				pivot.add_child(contact_area)
				contact_area.body_entered.connect(_on_stroller_body_entered.bind(root))
			root.rotation.y = -crossing_direction * PI * 0.5
	if kind not in ["pedestrian", "rolling_stroller"]:
		var contact_size := Vector2(2.55, 1.45)
		match kind:
			"rail": contact_size = Vector2(4.8, 0.95)
			"bench_rail": contact_size = Vector2(4.1, 1.05)
			"bin": contact_size = Vector2(2.15, 1.85)
			"bench": contact_size = Vector2(2.35, 1.10)
			"cone": contact_size = Vector2(0.95, 0.82)
			"debris": contact_size = Vector2(1.95, 1.55)
			"ramp": contact_size = Vector2(3.45, 3.15)
			"wall": contact_size = Vector2(2.65, 1.55)
	if kind == "rail":
		root.set_meta("grind_half_length", 2.0)
		root.set_meta("grind_deck_height", 0.32)
		# Standard street rails are boardslide targets again. Dedicated
		# benches retain their separate BLUNTSLIDE metadata.
		root.set_meta("grind_style", "BOARDSLIDE")
	root.set_meta("lane", record_lane)
	root.set_meta("kind", kind)
	root.set_meta("resolved", false)
	if kind in ["pedestrian", "rolling_stroller"]:
		last_social_spawn_distance = distance_travelled
	elif kind != "ramp":
		_add_static_obstacle_collision(root, kind in ["rail", "bench_rail"])
	root.set_meta("runner_previous_z", root.global_position.z)
	obstacle_records.append({"node": root, "chunk": parent.get_parent(), "lane": record_lane, "kind": kind})




func _fit_authored_model_to_size(model: Node3D, target_size: Vector3) -> bool:
	var combined := AABB()
	var has_bounds := false
	for node in model.find_children("*", "VisualInstance3D", true, false):
		var visual := node as VisualInstance3D
		var bounds := visual.transform * visual.get_aabb()
		if has_bounds:
			combined = combined.merge(bounds)
		else:
			combined = bounds
			has_bounds = true
	if not has_bounds or combined.size.x <= 0.001 or combined.size.y <= 0.001 or combined.size.z <= 0.001:
		return false
	var fit_scale := Vector3(
		target_size.x / combined.size.x,
		target_size.y / combined.size.y,
		target_size.z / combined.size.z
	)
	model.scale = fit_scale
	model.position = Vector3(
		-combined.position.x * fit_scale.x - target_size.x * 0.5,
		-combined.position.y * fit_scale.y,
		-combined.position.z * fit_scale.z - target_size.z * 0.5
	)
	return true

func _build_fallback_road_barrier(root: Node3D) -> void:
	_box(root, Vector3(2.0, 0.68, 0.62), Vector3(0.0, 0.34, 0.0), coral)
	_box(root, Vector3(2.12, 0.10, 0.70), Vector3(0.0, 0.72, 0.0), metal)
	for stripe in range(7):
		_box(root, Vector3(0.12, 0.60, 0.035), Vector3(-0.75 + float(stripe) * 0.25, 0.35, -0.325), _mat(Color.WHITE, 0.35), Vector3(0.0, 0.0, 0.20))

func _build_fallback_rail_visual(root: Node3D) -> void:
	_cylinder(root, 0.065, 4.0, Vector3(0.0, 0.48, -0.10), gold, Vector3(PI * 0.5, 0.0, 0.0))
	for support_z in [-1.8, 1.6]:
		_cylinder(root, 0.055, 0.42, Vector3(0.0, 0.22, support_z), metal)
		_box(root, Vector3(0.44, 0.08, 0.32), Vector3(0.0, 0.04, support_z), metal)

func _on_stroller_body_entered(body: Node3D, stroller: Node3D) -> void:
	if not is_instance_valid(body) or not is_instance_valid(stroller) or body.name != "RunnerSkater":
		return
	stroller.set_meta("player_contact", true)

func _add_static_obstacle_collision(root: Node3D, exact_mesh_shapes: bool = false) -> void:
	var combined_bounds := AABB()
	var has_bounds := false
	var root_inverse := root.global_transform.affine_inverse()
	var mesh_instances: Array[MeshInstance3D] = []
	for mesh_value in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
			continue
		var visual_bounds := (root_inverse * mesh_instance.global_transform) * mesh_instance.get_aabb()
		if visual_bounds.size.length() <= 0.0001:
			continue
		mesh_instances.append(mesh_instance)
		combined_bounds = combined_bounds.merge(visual_bounds) if has_bounds else visual_bounds
		has_bounds = true
	if not has_bounds:
		push_warning("OBSTACLE_COLLISION: no MeshInstance3D bounds found for " + root.name)
		return

	if exact_mesh_shapes:
		# Ramps and rails are assemblies of rotated primitive parts. A single
		# merged AABB surrounds the empty space between those parts and behaves
		# like an invisible wall. Create a convex hull per solid visual part and
		# preserve its full transform relative to the obstacle root.
		var exact_shapes: Array[Dictionary] = []
		for mesh_instance in mesh_instances:
			var local_bounds := mesh_instance.get_aabb()
			var smallest_axis := minf(local_bounds.size.x, minf(local_bounds.size.y, local_bounds.size.z))
			# Ignore thin paint stripes, trim and tiny decals so the collision
			# follows the ramp/rail structure rather than catching on decoration.
			if smallest_axis < 0.035:
				continue
			var convex_shape := mesh_instance.mesh.create_convex_shape()
			if convex_shape == null:
				continue
			exact_shapes.append({
				"shape": convex_shape,
				"transform": root_inverse * mesh_instance.global_transform,
				"source": mesh_instance.name
			})
		# The imported low rail is a single connected GLB mesh. Add two
		# transformed convex support colliders so the empty span below the rail
		# stays traversable instead of becoming one oversized AABB wall.
		if root.name == "Obstacle_RAIL" and exact_shapes.size() == 1:
			for support_z in [-1.8, 1.6]:
				var support_mesh := BoxMesh.new()
				support_mesh.size = Vector3(0.28, 0.32, 0.30)
				var support_shape := support_mesh.create_convex_shape()
				if support_shape != null:
					exact_shapes.append({
						"shape": support_shape,
						"transform": Transform3D(Basis.IDENTITY, Vector3(0.0, 0.16, support_z)),
						"source": "rail_support"
					})
		if exact_shapes.size() >= 2:
			var exact_body := StaticBody3D.new()
			exact_body.name = "VisualBoundsCollision"
			exact_body.collision_layer = 1
			exact_body.collision_mask = 0
			exact_body.set_meta("collision_mode", "per_mesh_convex")
			exact_body.set_meta("convex_part_count", exact_shapes.size())
			root.add_child(exact_body)
			for shape_index in range(exact_shapes.size()):
				var shape_entry: Dictionary = exact_shapes[shape_index]
				var collision := CollisionShape3D.new()
				collision.name = "CollisionShape3D" if shape_index == 0 else "CollisionShape3D_%02d" % shape_index
				collision.shape = shape_entry["shape"] as Shape3D
				collision.transform = shape_entry["transform"] as Transform3D
				collision.set_meta("source_mesh", str(shape_entry["source"]))
				exact_body.add_child(collision)
			return

	# Simple props keep the inexpensive aggregate box collider.
	var static_body := StaticBody3D.new()
	static_body.name = "VisualBoundsCollision"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	static_body.set_meta("collision_mode", "aggregate_aabb")
	root.add_child(static_body)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = combined_bounds.size
	collision.shape = shape
	collision.position = combined_bounds.position + combined_bounds.size * 0.5
	static_body.add_child(collision)

func _build_rolling_stroller(parent: Node3D) -> void:
	var fabric := _mat(Color("#657f83"), 0.92)
	var canopy_material := _mat(Color("#34464c"), 0.90)
	var cushion := _mat(Color("#d8c9ab"), 0.94)
	var metal_frame := _mat(Color("#a9b2ae"), 0.32, 0.76)
	var dark_rubber := _mat(Color("#20282c"), 0.94)
	var trim := _mat(Color("#c49b62"), 0.48, 0.40)
	var baby_skin := _mat(Color("#d9ad91"), 0.92)
	var baby_swaddle := _mat(Color("#d7a96e"), 0.92)
	var baby_bonnet := _mat(Color("#eee0c7"), 0.94)
	var baby_detail := _mat(Color("#51413c"), 0.92)
	var stroller_wheels: Array[Node3D] = []

	var carriage := Node3D.new()
	carriage.name = "Stroller"
	parent.add_child(carriage)
	_box(carriage, Vector3(0.62, 0.42, 0.78), Vector3(0.0, 0.58, -0.02), fabric)
	_box(carriage, Vector3(0.48, 0.07, 0.57), Vector3(0.0, 0.81, -0.03), cushion)
	var hood := SphereMesh.new()
	hood.radius = 0.34
	hood.height = 0.46
	hood.radial_segments = 20
	hood.rings = 12
	# Lift and pull the canopy back so the infant's face and swaddled body
	# remain clearly visible from the isometric gameplay camera.
	var hood_node := _mesh(carriage, hood, canopy_material, Vector3(0.0, 1.13, 0.30))
	hood_node.scale = Vector3(0.94, 0.58, 0.76)
	_box(carriage, Vector3(0.50, 0.045, 0.055), Vector3(0.0, 0.80, -0.405), trim)
	_box(carriage, Vector3(0.055, 0.82, 0.055), Vector3(-0.27, 0.43, 0.29), metal_frame, Vector3(-0.30, 0.0, -0.14))
	_box(carriage, Vector3(0.055, 0.82, 0.055), Vector3(0.27, 0.43, 0.29), metal_frame, Vector3(-0.30, 0.0, 0.14))
	_box(carriage, Vector3(0.60, 0.055, 0.055), Vector3(0.0, 0.91, 0.49), metal_frame)
	_box(carriage, Vector3(0.58, 0.10, 0.08), Vector3(0.0, 1.18, 0.57), dark_rubber)
	_box(carriage, Vector3(0.58, 0.055, 0.06), Vector3(0.0, 0.18, 0.02), metal_frame)

	for side in [-1.0, 1.0]:
		for axle_z in [-0.30, 0.32]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.135
			wheel.bottom_radius = 0.135
			wheel.height = 0.075
			wheel.radial_segments = 24
			var wheel_node := _mesh(carriage, wheel, dark_rubber, Vector3(side * 0.36, 0.145, axle_z), Vector3(0.0, 0.0, PI * 0.5))
			wheel_node.name = "StrollerWheel_%s_%s" % [str(side), str(axle_z)]
			stroller_wheels.append(wheel_node)
			_cylinder(carriage, 0.052, 0.078, Vector3(side * 0.36, 0.145, axle_z), metal_frame, Vector3(0.0, 0.0, PI * 0.5))

	# One MultiMesh batches all 24 spokes into a single draw call.
	var spoke_mesh := BoxMesh.new()
	spoke_mesh.size = Vector3(0.018, 0.105, 0.020)
	var spoke_instances := MultiMesh.new()
	spoke_instances.transform_format = MultiMesh.TRANSFORM_3D
	spoke_instances.mesh = spoke_mesh
	spoke_instances.instance_count = 24
	var spoke_index := 0
	for wheel_side in [-1.0, 1.0]:
		for axle_index in range(2):
			var axle_z := -0.30 if axle_index == 0 else 0.32
			for spoke_number in range(6):
				var spoke_angle := TAU * float(spoke_number) / 6.0
				var spoke_origin := Vector3(wheel_side * 0.405, 0.145 + cos(spoke_angle) * 0.043, axle_z + sin(spoke_angle) * 0.043)
				spoke_instances.set_instance_transform(spoke_index, Transform3D(Basis(Vector3.RIGHT, spoke_angle), spoke_origin))
				spoke_index += 1
	var spoke_batch := MultiMeshInstance3D.new()
	spoke_batch.name = "StrollerSpokes"
	spoke_batch.multimesh = spoke_instances
	spoke_batch.material_override = metal_frame
	spoke_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	carriage.add_child(spoke_batch)
	for wheel_side in [-1.0, 1.0]:
		for axle_z in [-0.30, 0.32]:
			_cylinder(carriage, 0.032, 0.086, Vector3(wheel_side * 0.414, 0.145, axle_z), trim, Vector3(0.0, 0.0, PI * 0.5))

	# Woven basket, stitched side pockets and padded frame.
	var basket_mesh := _mat(Color("#344247"), 0.96)
	var basket_trim := _mat(Color("#d0b58a"), 0.62, 0.28)
	_box(carriage, Vector3(0.45, 0.045, 0.43), Vector3(0.0, 0.31, 0.03), basket_mesh)
	for basket_side in [-1.0, 1.0]:
		_box(carriage, Vector3(0.025, 0.15, 0.43), Vector3(basket_side * 0.225, 0.385, 0.03), basket_mesh)
		_box(carriage, Vector3(0.026, 0.018, 0.45), Vector3(basket_side * 0.23, 0.47, 0.03), metal_frame)
		for weave_index in range(4):
			_box(carriage, Vector3(0.018, 0.018, 0.39), Vector3(basket_side * (0.18 + float(weave_index) * 0.012), 0.34, 0.03), trim)
		var side_pocket := _box(carriage, Vector3(0.035, 0.19, 0.25), Vector3(basket_side * 0.33, 0.60, 0.10), canopy_material)
		side_pocket.name = "StrollerSidePocket_%s" % str(basket_side)
		_box(carriage, Vector3(0.04, 0.018, 0.27), Vector3(basket_side * 0.35, 0.69, 0.10), basket_trim)
		_box(carriage, Vector3(0.035, 0.025, 0.10), Vector3(basket_side * 0.35, 0.57, -0.01), trim)
	_box(carriage, Vector3(0.66, 0.025, 0.035), Vector3(0.0, 0.79, 0.385), basket_trim)
	_box(carriage, Vector3(0.55, 0.055, 0.045), Vector3(0.0, 0.79, -0.415), trim)
	for stitch_side in [-1.0, 1.0]:
		_box(carriage, Vector3(0.018, 0.20, 0.026), Vector3(stitch_side * 0.30, 0.61, -0.25), basket_trim)

	var baby := Node3D.new()
	baby.name = "Baby"
	carriage.add_child(baby)
	var swaddled_body := SphereMesh.new()
	swaddled_body.radius = 0.20
	swaddled_body.height = 0.34
	swaddled_body.radial_segments = 18
	swaddled_body.rings = 10
	var baby_body_node := _mesh(baby, swaddled_body, baby_swaddle, Vector3(0.0, 0.88, 0.035))
	baby_body_node.name = "BabySwaddledBody"
	baby_body_node.scale = Vector3(1.05, 0.66, 1.24)
	var baby_head_mesh := SphereMesh.new()
	baby_head_mesh.radius = 0.145
	baby_head_mesh.height = 0.29
	baby_head_mesh.radial_segments = 20
	baby_head_mesh.rings = 12
	var baby_head_node := _mesh(baby, baby_head_mesh, baby_skin, Vector3(0.0, 1.105, -0.285))
	baby_head_node.name = "BabyHead"
	var bonnet_mesh := SphereMesh.new()
	bonnet_mesh.radius = 0.16
	bonnet_mesh.height = 0.18
	bonnet_mesh.radial_segments = 18
	bonnet_mesh.rings = 8
	var bonnet_node := _mesh(baby, bonnet_mesh, baby_bonnet, Vector3(0.0, 1.185, -0.245))
	bonnet_node.name = "BabyBonnet"
	bonnet_node.scale = Vector3(1.08, 0.62, 0.82)
	var bonnet_rim := _box(baby, Vector3(0.22, 0.018, 0.025), Vector3(0.0, 1.115, -0.422), trim)
	bonnet_rim.name = "BabyBonnetRim"
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = 0.014
	eye_mesh.height = 0.014
	eye_mesh.radial_segments = 8
	eye_mesh.rings = 4
	for eye_side in [-1.0, 1.0]:
		var eye := _mesh(baby, eye_mesh, baby_detail, Vector3(eye_side * 0.047, 1.115, -0.416))
		eye.name = "BabyEye_%s" % str(eye_side)
	for hand_side in [-1.0, 1.0]:
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.043
		hand_mesh.height = 0.07
		hand_mesh.radial_segments = 10
		hand_mesh.rings = 6
		var hand := _mesh(baby, hand_mesh, baby_skin, Vector3(hand_side * 0.19, 0.89, -0.08))
		hand.name = "BabyHand_%s" % str(hand_side)
	var blanket := _box(carriage, Vector3(0.34, 0.075, 0.20), Vector3(0.0, 0.84, 0.15), cushion)
	blanket.name = "FoldedBlanket"
	for fold_index in range(3):
		_box(carriage, Vector3(0.34, 0.012, 0.018), Vector3(0.0, 0.883, 0.08 + float(fold_index) * 0.06), basket_trim)
	_box(carriage, Vector3(0.44, 0.055, 0.46), Vector3(0.0, 0.37, 0.02), dark_rubber)
	_box(carriage, Vector3(0.46, 0.045, 0.19), Vector3(0.0, 0.22, -0.43), fabric)
	_box(carriage, Vector3(0.48, 0.025, 0.04), Vector3(0.0, 0.245, -0.52), metal_frame)
	parent.set_meta("stroller_wheels", stroller_wheels)


func _build_grandma_pedestrian(pivot: Node3D) -> void:
	var coat := _mat(Color("#526b73"), 0.94)
	var coat_trim := _mat(Color("#b9a58a"), 0.88)
	var blouse := _mat(Color("#e8d8c2"), 0.96)
	var skin := _mat(Color("#d7aa89"), 0.94)
	var hair := _mat(Color("#aaa8a1"), 0.98)
	var hair_shadow := _mat(Color("#777e80"), 0.98)
	var skirt := _mat(Color("#665b70"), 0.96)
	var stocking := _mat(Color("#c6b3a0"), 0.98)
	var shoe := _mat(Color("#403b42"), 0.84)
	var bag := _mat(Color("#8a5944"), 0.85)
	var metal_trim := _mat(Color("#cfb47d"), 0.38, 0.56)

	# Soft, layered torso and a modest cardigan with a visible blouse front.
	var torso := CapsuleMesh.new()
	torso.radius = 0.255
	torso.height = 0.72
	torso.radial_segments = 18
	torso.rings = 8
	_mesh(pivot, torso, coat, Vector3(0.0, -0.02, 0.0))
	_box(pivot, Vector3(0.20, 0.45, 0.025), Vector3(0.0, 0.00, -0.242), blouse)
	_box(pivot, Vector3(0.30, 0.055, 0.045), Vector3(0.0, 0.285, -0.235), coat_trim)
	_box(pivot, Vector3(0.045, 0.42, 0.028), Vector3(0.0, -0.01, -0.263), coat_trim)
	for button_y in [0.15, 0.04, -0.07, -0.18]:
		_cylinder(pivot, 0.018, 0.018, Vector3(0.0, button_y, -0.283), metal_trim, Vector3(PI * 0.5, 0.0, 0.0))
	# A long, slightly flared skirt gives the figure a recognisable older-woman silhouette.
	var skirt_mesh := CylinderMesh.new()
	skirt_mesh.top_radius = 0.22
	skirt_mesh.bottom_radius = 0.35
	skirt_mesh.height = 0.54
	skirt_mesh.radial_segments = 18
	_mesh(pivot, skirt_mesh, skirt, Vector3(0.0, -0.56, 0.0))
	for pleat in range(7):
		var pleat_x := -0.24 + float(pleat) * 0.08
		_box(pivot, Vector3(0.012, 0.38, 0.012), Vector3(pleat_x, -0.56, -0.327), coat_trim)

	# Neck, face, cheeks, silver hair, low bun and fine facial features.
	_cylinder(pivot, 0.085, 0.16, Vector3(0.0, 0.385, 0.0), skin)
	var face := SphereMesh.new()
	face.radius = 0.185
	face.height = 0.37
	face.radial_segments = 20
	face.rings = 12
	_mesh(pivot, face, skin, Vector3(0.0, 0.535, -0.025))
	var hair_cap := SphereMesh.new()
	hair_cap.radius = 0.205
	hair_cap.height = 0.40
	hair_cap.radial_segments = 18
	hair_cap.rings = 10
	var cap_node := _mesh(pivot, hair_cap, hair, Vector3(0.0, 0.625, 0.015))
	cap_node.scale = Vector3(1.02, 0.78, 1.08)
	var back_hair := SphereMesh.new()
	back_hair.radius = 0.17
	back_hair.height = 0.30
	_mesh(pivot, back_hair, hair_shadow, Vector3(0.0, 0.48, 0.115))
	var bun := SphereMesh.new()
	bun.radius = 0.105
	bun.height = 0.21
	_mesh(pivot, bun, hair, Vector3(0.0, 0.57, 0.205))
	for face_side in [-1.0, 1.0]:
		var curl := SphereMesh.new()
		curl.radius = 0.075
		curl.height = 0.15
		_mesh(pivot, curl, hair, Vector3(face_side * 0.16, 0.55, 0.07))
		var eye := SphereMesh.new()
		eye.radius = 0.021
		eye.height = 0.035
		_mesh(pivot, eye, hair_shadow, Vector3(face_side * 0.068, 0.55, -0.195))
		var cheek := SphereMesh.new()
		cheek.radius = 0.045
		cheek.height = 0.055
		_mesh(pivot, cheek, blouse, Vector3(face_side * 0.105, 0.48, -0.158))
	# Nose, mouth and round spectacles.
	var nose := SphereMesh.new()
	nose.radius = 0.026
	nose.height = 0.05
	_mesh(pivot, nose, skin, Vector3(0.0, 0.515, -0.211))
	_box(pivot, Vector3(0.065, 0.012, 0.012), Vector3(0.0, 0.445, -0.197), hair_shadow)
	_box(pivot, Vector3(0.23, 0.018, 0.018), Vector3(0.0, 0.585, -0.203), metal_trim)
	_box(pivot, Vector3(0.018, 0.075, 0.018), Vector3(0.0, 0.545, -0.205), metal_trim)
	# Sleeves are parented to shoulder pivots for the walking counter-swing.
	for arm_side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "WalkLeftArm" if arm_side < 0.0 else "WalkRightArm"
		arm.position = Vector3(arm_side * 0.285, 0.18, 0.0)
		pivot.add_child(arm)
		_cylinder(arm, 0.095, 0.38, Vector3(arm_side * 0.015, -0.18, 0.0), coat, Vector3(0.0, 0.0, arm_side * 0.10))
		_cylinder(arm, 0.072, 0.31, Vector3(arm_side * 0.045, -0.47, -0.035), blouse, Vector3(0.0, 0.0, -arm_side * 0.16))
		var hand := SphereMesh.new()
		hand.radius = 0.07
		hand.height = 0.13
		_mesh(arm, hand, skin, Vector3(arm_side * 0.06, -0.64, -0.04))
		# Cuffs and cardigan seam.
		_cylinder(arm, 0.075, 0.07, Vector3(arm_side * 0.05, -0.43, -0.03), coat_trim, Vector3(0.0, 0.0, -arm_side * 0.16))
	# Two legs beneath the skirt, with articulated knees and sensible shoes.
	for leg_side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "WalkLeftLeg" if leg_side < 0.0 else "WalkRightLeg"
		leg.position = Vector3(leg_side * 0.14, -0.79, 0.015)
		pivot.add_child(leg)
		_cylinder(leg, 0.075, 0.42, Vector3(0.0, -0.02, 0.0), stocking)
		_cylinder(leg, 0.068, 0.35, Vector3(0.0, -0.31, -0.005), stocking)
		var shoe_mesh := CapsuleMesh.new()
		shoe_mesh.radius = 0.075
		shoe_mesh.height = 0.23
		shoe_mesh.radial_segments = 12
		var shoe_node := _mesh(leg, shoe_mesh, shoe, Vector3(0.0, -0.50, -0.065))
		shoe_node.rotation.x = PI * 0.5
	# Shoulder strap and small structured handbag on her left side.
	_cylinder(pivot, 0.025, 0.77, Vector3(-0.34, -0.10, -0.02), bag, Vector3(0.0, 0.0, -0.48))
	_box(pivot, Vector3(0.30, 0.30, 0.18), Vector3(-0.43, -0.31, -0.04), bag)
	_box(pivot, Vector3(0.32, 0.045, 0.20), Vector3(-0.43, -0.15, -0.04), coat_trim)
	_box(pivot, Vector3(0.065, 0.08, 0.025), Vector3(-0.43, -0.31, -0.145), metal_trim)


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
