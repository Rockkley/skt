extends CharacterBody3D

signal score_changed(total: int, label: String, points: int)
signal state_changed(label: String)
signal bailed

const GRAVITY := 19.0
const MAX_SPEED := 13.2
const OLLIE_IMPULSE := 6.55
const TrickSystemScript = preload("res://scripts/trick_system.gd")
const SkateAudioScript = preload("res://scripts/audio_manager.gd")

var controls: Dictionary = {
	"push": false,
	"brake": false,
	"left": false,
	"right": false,
	"manual": false,
	"nose_manual": false
}
var total_score := 0
var combo_points := 0
var combo_names: Array[String] = []
var longitudinal_speed := 0.0
var air_time := 0.0
var trick_clock := 0.0
var trick_kind := ""
var trick_points := 0
var push_clock := 0.0
var grind_clock := 0.0
var grinding := false
var grind_rail: StaticBody3D
var grind_direction := Vector3.ZERO
var grind_style := "50-50"
var manual_style := ""
var manual_clock := 0.0
var bail_clock := 0.0
var bailed_state := false
var jump_queued := false
var trick_queued := ""
var grind_queued := false
var skater_visual: Node3D
var board_pivot: Node3D
var torso_pivot: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_knee: Node3D
var right_knee: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_forearm: Node3D
var right_forearm: Node3D
var wheels: Array[MeshInstance3D] = []
var checkpoint := Vector3(0.0, 0.0, 8.0)
var trick_system: Resource
var active_trick: Dictionary = {}
var skate_audio: Node3D

func _ready() -> void:
	name = "Skater"
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.42
	floor_max_angle = deg_to_rad(58.0)
	floor_stop_on_slope = false
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.27
	capsule.height = 1.58
	var collision := CollisionShape3D.new()
	collision.name = "Rider collision capsule"
	collision.shape = capsule
	collision.position.y = 0.79
	add_child(collision)
	trick_system = TrickSystemScript.new()
	skate_audio = SkateAudioScript.new()
	skate_audio.name = "Skate Audio"
	add_child(skate_audio)
	_build_skater_and_board()

func _build_skater_and_board() -> void:
	skater_visual = Node3D.new()
	skater_visual.name = "New procedural skater"
	add_child(skater_visual)
	_build_board()
	_build_rider()

func _make_material(color_value: Color, roughness_value: float = 0.72, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color_value
	material.roughness = roughness_value
	material.metallic = metallic_value
	return material

func _add_box(parent: Node3D, node_name: String, size_value: Vector3, position_value: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size_value
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance

func _add_capsule(parent: Node3D, node_name: String, radius_value: float, height_value: float, position_value: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	var mesh := CapsuleMesh.new()
	mesh.radius = radius_value
	mesh.height = height_value
	mesh.radial_segments = 10
	mesh.rings = 4
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance

func _add_pivot(parent: Node3D, node_name: String, position_value: Vector3) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = node_name
	pivot.position = position_value
	parent.add_child(pivot)
	return pivot

func _build_board() -> void:
	board_pivot = Node3D.new()
	board_pivot.name = "New custom skateboard"
	board_pivot.position = Vector3(0.0, 0.145, 0.0)
	skater_visual.add_child(board_pivot)
	var deck := _make_material(Color("#e5a84f"), 0.48)
	var grip := _make_material(Color("#232a32"), 0.92)
	var underside := _make_material(Color("#e85b72"), 0.5)
	var truck_material := _make_material(Color("#bac4c9"), 0.27, 0.76)
	var wheel_material := _make_material(Color("#252c32"), 0.6)
	var wheel_core := _make_material(Color("#e9d6aa"), 0.34, 0.48)
	_add_box(board_pivot, "Maple concave deck", Vector3(0.30, 0.055, 0.91), Vector3.ZERO, deck)
	_add_box(board_pivot, "Black grip tape", Vector3(0.276, 0.012, 0.84), Vector3(0.0, 0.034, 0.0), grip)
	_add_box(board_pivot, "Graphic underside", Vector3(0.302, 0.008, 0.70), Vector3(0.0, -0.031, 0.0), underside)
	for axle_z in [-0.29, 0.29]:
		_add_box(board_pivot, "Cast aluminium truck", Vector3(0.40, 0.07, 0.085), Vector3(0.0, -0.075, axle_z), truck_material)
		for side in [-1.0, 1.0]:
			var wheel := MeshInstance3D.new()
			wheel.name = "Urethane wheel"
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.092
			wheel_mesh.bottom_radius = 0.092
			wheel_mesh.height = 0.075
			wheel_mesh.radial_segments = 14
			wheel.mesh = wheel_mesh
			wheel.material_override = wheel_material
			wheel.position = Vector3(side * 0.19, -0.102, axle_z)
			wheel.rotation.z = PI * 0.5
			board_pivot.add_child(wheel)
			wheels.append(wheel)
			var hub := MeshInstance3D.new()
			var hub_mesh := CylinderMesh.new()
			hub_mesh.top_radius = 0.026
			hub_mesh.bottom_radius = 0.026
			hub_mesh.height = 0.081
			hub.mesh = hub_mesh
			hub.material_override = wheel_core
			hub.position = wheel.position
			hub.rotation.z = PI * 0.5
			board_pivot.add_child(hub)
	_add_box(board_pivot, "Nose bumper", Vector3(0.20, 0.018, 0.08), Vector3(0.0, 0.014, -0.40), grip)
	_add_box(board_pivot, "Tail bumper", Vector3(0.20, 0.018, 0.08), Vector3(0.0, 0.014, 0.40), grip)

func _build_rider() -> void:
	var jacket := _make_material(Color("#e85b72"), 0.74)
	var jacket_dark := _make_material(Color("#2e4156"), 0.78)
	var trousers := _make_material(Color("#26384b"), 0.87)
	var shoe_material := _make_material(Color("#f0dfc3"), 0.66)
	var sole_material := _make_material(Color("#20252b"), 0.8)
	var skin := _make_material(Color("#d89b75"), 0.82)
	var helmet_material := _make_material(Color("#e5a84f"), 0.34, 0.14)
	var helmet_trim := _make_material(Color("#252c34"), 0.35, 0.24)
	torso_pivot = _add_pivot(skater_visual, "Hip and torso assembly", Vector3(0.0, 0.72, 0.0))
	_add_capsule(torso_pivot, "Jacket torso", 0.17, 0.53, Vector3(0.0, 0.27, 0.0), jacket)
	_add_box(torso_pivot, "Waist belt", Vector3(0.29, 0.075, 0.22), Vector3(0.0, 0.06, 0.0), jacket_dark)
	_add_capsule(torso_pivot, "Neck", 0.075, 0.15, Vector3(0.0, 0.59, 0.0), skin)
	var head := MeshInstance3D.new()
	head.name = "Low poly head"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.145
	head_mesh.height = 0.29
	head_mesh.radial_segments = 12
	head_mesh.rings = 6
	head.mesh = head_mesh
	head.material_override = skin
	head.position = Vector3(0.0, 0.76, -0.015)
	torso_pivot.add_child(head)
	var helmet := MeshInstance3D.new()
	helmet.name = "Skate helmet"
	var helmet_mesh := SphereMesh.new()
	helmet_mesh.radius = 0.17
	helmet_mesh.height = 0.19
	helmet_mesh.radial_segments = 12
	helmet_mesh.rings = 5
	helmet.mesh = helmet_mesh
	helmet.material_override = helmet_material
	helmet.position = Vector3(0.0, 0.87, -0.015)
	torso_pivot.add_child(helmet)
	_add_box(torso_pivot, "Helmet front brim", Vector3(0.23, 0.035, 0.10), Vector3(0.0, 0.82, -0.12), helmet_trim)
	_add_box(torso_pivot, "Jacket front panel", Vector3(0.19, 0.20, 0.018), Vector3(0.0, 0.32, -0.168), jacket_dark)
	_add_box(torso_pivot, "Jacket zipper", Vector3(0.012, 0.28, 0.014), Vector3(0.0, 0.30, -0.181), helmet_material)

	left_leg = _add_pivot(skater_visual, "Left leg joint", Vector3(-0.12, 0.69, 0.07))
	right_leg = _add_pivot(skater_visual, "Right leg joint", Vector3(0.12, 0.69, -0.11))
	for leg in [left_leg, right_leg]:
		_add_capsule(leg, "Trousers upper leg", 0.083, 0.42, Vector3(0.0, -0.19, 0.0), trousers)
		var knee := _add_pivot(leg, "Knee joint", Vector3(0.0, -0.36, 0.0))
		if leg == left_leg:
			left_knee = knee
		else:
			right_knee = knee
		_add_capsule(knee, "Trousers lower leg", 0.068, 0.35, Vector3(0.0, -0.16, 0.0), trousers)
		_add_box(knee, "Skate shoe sole", Vector3(0.16, 0.045, 0.28), Vector3(0.0, -0.345, -0.035), sole_material)
		_add_box(knee, "Canvas skate shoe", Vector3(0.16, 0.105, 0.28), Vector3(0.0, -0.285, -0.035), shoe_material)
		_add_box(knee, "Shoe lace patch", Vector3(0.095, 0.012, 0.07), Vector3(0.0, -0.235, -0.06), helmet_trim)

	left_arm = _add_pivot(torso_pivot, "Left shoulder", Vector3(-0.215, 0.48, 0.0))
	right_arm = _add_pivot(torso_pivot, "Right shoulder", Vector3(0.215, 0.48, 0.0))
	for arm_side in [-1.0, 1.0]:
		var arm_pivot := left_arm if arm_side < 0.0 else right_arm
		_add_capsule(arm_pivot, "Jacket upper sleeve", 0.075, 0.43, Vector3(arm_side * 0.035, -0.19, 0.0), jacket)
		var forearm := _add_pivot(arm_pivot, "Elbow joint", Vector3(arm_side * 0.06, -0.36, -0.005))
		_add_capsule(forearm, "Jacket forearm", 0.062, 0.34, Vector3(arm_side * 0.025, -0.15, 0.0), jacket_dark)
		var hand := MeshInstance3D.new()
		hand.name = "Gloved hand"
		var hand_mesh := SphereMesh.new()
		hand_mesh.radius = 0.07
		hand_mesh.height = 0.14
		hand.mesh = hand_mesh
		hand.material_override = skin
		hand.position = Vector3(arm_side * 0.035, -0.34, 0.0)
		forearm.add_child(hand)
		if arm_side < 0.0:
			left_forearm = forearm
		else:
			right_forearm = forearm
	_add_box(torso_pivot, "Hood collar", Vector3(0.32, 0.09, 0.17), Vector3(0.0, 0.47, 0.02), jacket_dark)
	_add_box(torso_pivot, "Shoulder stripe", Vector3(0.035, 0.28, 0.018), Vector3(-0.135, 0.30, -0.166), helmet_material)

func set_control(control_name: String, pressed: bool) -> void:
	if controls.has(control_name):
		controls[control_name] = pressed

func request_action(action_name: String) -> void:
	match action_name:
		"ollie":
			jump_queued = true
		"kickflip", "heelflip", "shove_it", "180", "frontside_180", "hardflip", "varial_kickflip", "360_flip", "varial_heelflip", "inward_360_flip", "bigspin":
			trick_queued = action_name
		"grind":
			grind_queued = true
		"manual":
			controls["manual"] = true
		"manual_release":
			controls["manual"] = false

func _physics_process(delta: float) -> void:
	if bailed_state:
		bail_clock -= delta
		velocity = Vector3.ZERO
		_update_visuals(delta, false)
		if bail_clock <= 0.0:
			_respawn()
		return

	var was_grounded := is_on_floor()
	if grinding and jump_queued:
		jump_queued = false
		grinding = false
		velocity.y = 5.3
		air_time = 0.0
		grind_direction = Vector3.ZERO
		state_changed.emit("GRIND POP")
	if was_grounded:
		air_time = 0.0
		if jump_queued:
			_start_ollie()
	else:
		air_time += delta
		if not trick_queued.is_empty():
			_start_trick(trick_queued)
			trick_queued = ""

	if grinding:
		_process_grind(delta)
		_update_visuals(delta, false)
		if is_instance_valid(skate_audio):
			skate_audio.call("update_rolling", longitudinal_speed, grinding, delta)
		return

	var steer := float(bool(controls["right"])) - float(bool(controls["left"]))
	if absf(steer) > 0.02:
		var speed_factor := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
		rotation.y += steer * lerpf(1.28, 2.05, speed_factor) * delta
	var forward := -global_transform.basis.z
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	longitudinal_speed = horizontal.dot(forward)
	if bool(controls["push"]):
		longitudinal_speed = move_toward(longitudinal_speed, MAX_SPEED, 8.8 * delta)
	elif bool(controls["brake"]):
		longitudinal_speed = move_toward(longitudinal_speed, -3.1, 13.0 * delta)
	else:
		longitudinal_speed = move_toward(longitudinal_speed, 0.0, 0.55 * delta)
	var side_vector: Vector3 = global_transform.basis.x
	var side_speed := horizontal.dot(side_vector)
	var lateral_damping := 7.0 if was_grounded else 1.8
	side_speed = move_toward(side_speed, 0.0, lateral_damping * delta)
	var desired_horizontal: Vector3 = forward * longitudinal_speed + side_vector * side_speed
	velocity.x = desired_horizontal.x
	velocity.z = desired_horizontal.z
	velocity.y -= GRAVITY * delta
	if was_grounded and velocity.y < 0.0:
		velocity.y = -0.25
	move_and_slide()

	if not was_grounded and is_on_floor():
		_land()
	elif not is_on_floor() and global_position.y < -3.0:
		_trigger_bail("MISSED THE LANDING")
	if grind_queued:
		_try_start_grind()
		grind_queued = false
	var manual_active := bool(controls["manual"]) or bool(controls["nose_manual"])
	if manual_active and is_on_floor() and absf(longitudinal_speed) > 3.2:
		manual_style = "NOSE MANUAL" if bool(controls["nose_manual"]) else "MANUAL"
		manual_clock += delta
		if manual_clock >= 0.7:
			manual_clock = 0.0
			_add_score(85, manual_style)
	else:
		manual_clock = 0.0
		manual_style = ""
	if trick_clock > 0.0:
		trick_clock = maxf(0.0, trick_clock - delta)
	_update_visuals(delta, was_grounded)
	if is_instance_valid(skate_audio):
		skate_audio.call("update_rolling", longitudinal_speed, grinding, delta)

func _start_ollie() -> void:
	if is_instance_valid(skate_audio):
		skate_audio.call("play_effect", "pop")
	jump_queued = false
	velocity.y = OLLIE_IMPULSE
	air_time = 0.0
	combo_points = 0
	combo_names.clear()
	trick_kind = "OLLIE"
	state_changed.emit("OLLIE")
	_update_visuals(0.0, false)

func _start_trick(kind: String) -> void:
	if air_time < 0.06 or (not trick_kind.is_empty() and trick_clock > 0.0):
		return
	var combo_depth := combo_names.size()
	match kind:
		"kickflip":
			active_trick = trick_system.call("resolve_direction", Vector2.LEFT, combo_depth)
		"heelflip":
			active_trick = trick_system.call("resolve_direction", Vector2.RIGHT, combo_depth)
		"shove_it":
			active_trick = trick_system.call("resolve_direction", Vector2(0.0, -1.0), combo_depth)
		"hardflip":
			active_trick = trick_system.call("resolve_direction", Vector2.LEFT, 1)
		"varial_kickflip":
			active_trick = trick_system.call("resolve_direction", Vector2(-1.0, 1.0), combo_depth)
		"360_flip":
			active_trick = trick_system.call("resolve_direction", Vector2(-1.0, -1.0), combo_depth)
		"varial_heelflip":
			active_trick = trick_system.call("resolve_direction", Vector2(1.0, 1.0), combo_depth)
		"inward_360_flip":
			active_trick = trick_system.call("resolve_direction", Vector2(1.0, -1.0), combo_depth)
		"bigspin":
			active_trick = trick_system.call("resolve_direction", Vector2(0.0, -1.0), 2)
		"180":
			active_trick = trick_system.call("resolve_keyboard", false, false, true, combo_depth)
		"frontside_180":
			active_trick = {"name": "FRONTSIDE 180", "points": 520, "flip": 0.0, "shove": 0.0, "spin": -0.5}
		_:
			active_trick = {}
	if active_trick.is_empty():
		return
	trick_kind = str(active_trick.get("name", "TRICK"))
	trick_points = int(active_trick.get("points", 0))
	trick_clock = 0.72
	combo_names.append(trick_kind)
	combo_points += trick_points
	state_changed.emit(trick_kind)

func _land() -> void:
	if is_instance_valid(skate_audio):
		skate_audio.call("play_effect", "land")
	if velocity.y < -12.5:
		_trigger_bail("HEAVY LANDING")
		return
	if air_time > 0.12:
		var multiplier := float(trick_system.call("combo_score_multiplier", combo_names.size()))
		var points := int(round(float(110 + int(air_time * 155.0) + combo_points) * multiplier))
		var description := "CLEAN LANDING"
		if not combo_names.is_empty():
			description = " + ".join(combo_names) + "  /  CLEAN"
		if combo_names.size() > 1:
			description += "  x" + str(snappedf(multiplier, 0.01))
		_add_score(points, description)
		state_changed.emit(description + "  +" + str(points))
	combo_points = 0
	combo_names.clear()
	trick_kind = ""
	trick_clock = 0.0
	active_trick.clear()
	air_time = 0.0

func _try_start_grind() -> void:
	if absf(longitudinal_speed) < 2.8:
		state_changed.emit("BUILD SPEED BEFORE GRINDING")
		return
	var best_distance := 1.65
	var best_rail: StaticBody3D
	for item in get_tree().get_nodes_in_group("grind_rails"):
		if not item is StaticBody3D:
			continue
		var rail := item as StaticBody3D
		var start_point: Vector3 = rail.get_meta("rail_start")
		var end_point: Vector3 = rail.get_meta("rail_end")
		var segment := end_point - start_point
		var denominator := maxf(segment.length_squared(), 0.001)
		var amount := clampf((global_position - start_point).dot(segment) / denominator, 0.0, 1.0)
		var nearest := start_point + segment * amount
		var distance := Vector2(global_position.x - nearest.x, global_position.z - nearest.z).length()
		if distance < best_distance and absf(global_position.y - float(rail.get_meta("rail_height"))) < 1.5:
			best_distance = distance
			best_rail = rail
	if best_rail == null:
		state_changed.emit("NO RAIL IN REACH")
		return
	grind_rail = best_rail
	grinding = true
	var rail_start: Vector3 = grind_rail.get_meta("rail_start")
	var rail_end: Vector3 = grind_rail.get_meta("rail_end")
	var rail_direction := (rail_end - rail_start).normalized()
	grind_direction = rail_direction if velocity.dot(rail_direction) >= 0.0 else -rail_direction
	var rider_forward := -global_transform.basis.z
	grind_style = "50-50" if absf(rider_forward.dot(rail_direction)) >= 0.62 else "BOARDSLIDE"
	global_position.y = float(grind_rail.get_meta("rail_height")) - 0.13
	velocity = grind_direction * maxf(absf(longitudinal_speed), 4.4)
	longitudinal_speed = velocity.dot(-global_transform.basis.z)
	grind_clock = 0.0
	if is_instance_valid(skate_audio):
		skate_audio.call("play_effect", "grind")
	state_changed.emit(grind_style + " GRIND")

func _process_grind(delta: float) -> void:
	if not is_instance_valid(grind_rail):
		grinding = false
		return
	if jump_queued or bool(controls["brake"]):
		jump_queued = false
		grinding = false
		velocity.y = 5.3
		air_time = 0.0
		state_changed.emit("GRIND POP")
		return
	var start_point: Vector3 = grind_rail.get_meta("rail_start")
	var end_point: Vector3 = grind_rail.get_meta("rail_end")
	var direction := grind_direction
	var speed := maxf(absf(longitudinal_speed), 4.0)
	velocity = direction * speed
	global_position += velocity * delta
	global_position.y = float(grind_rail.get_meta("rail_height")) - 0.13
	grind_clock += delta
	if grind_clock >= 0.45:
		grind_clock = 0.0
		_add_score(90, grind_style + " GRIND")
	var original_direction := (end_point - start_point).normalized()
	var progress := (global_position - start_point).dot(original_direction)
	var rail_length := start_point.distance_to(end_point)
	var reached_end := progress >= rail_length - 0.25 if direction.dot(original_direction) > 0.0 else progress <= 0.25
	if reached_end:
		grinding = false
		grind_direction = Vector3.ZERO
		velocity.y = 0.65
		state_changed.emit("GRIND EXIT")

func _add_score(points: int, label: String) -> void:
	total_score += points
	score_changed.emit(total_score, label, points)

func _trigger_bail(reason: String) -> void:
	if bailed_state:
		return
	bailed_state = true
	bailed.emit()
	if is_instance_valid(skate_audio):
		skate_audio.call("play_effect", "bail")
	state_changed.emit(reason + "  /  WIPEOUT")
	bail_clock = 1.45
	grinding = false
	grind_direction = Vector3.ZERO
	jump_queued = false
	velocity = Vector3.ZERO
	if is_instance_valid(skater_visual):
		skater_visual.rotation = Vector3(0.35, 0.0, 1.05)
	if is_instance_valid(board_pivot):
		board_pivot.rotation.z = -0.75
	combo_points = 0
	combo_names.clear()

func _respawn() -> void:
	bailed_state = false
	bail_clock = 0.0
	global_position = checkpoint
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	longitudinal_speed = 0.0
	air_time = 0.0
	trick_kind = ""
	trick_clock = 0.0
	grinding = false
	grind_direction = Vector3.ZERO
	grind_style = "50-50"
	grind_rail = null
	skater_visual.rotation = Vector3.ZERO
	board_pivot.rotation = Vector3.ZERO
	board_pivot.position.y = 0.145
	state_changed.emit("BACK ON THE BOARD")

func _update_visuals(delta: float, grounded: bool) -> void:
	var pushing := grounded and bool(controls["push"]) and longitudinal_speed > 0.8
	if pushing:
		push_clock += delta * (5.0 + absf(longitudinal_speed) * 0.35)
	var push_weight := 1.0 if pushing else 0.0
	var manual_weight := 1.0 if (bool(controls["manual"]) or bool(controls["nose_manual"])) and grounded else 0.0
	var manual_pitch := 0.18 if bool(controls["nose_manual"]) else -0.18
	var air_weight := 0.0 if grounded else 1.0
	var push_stroke := maxf(0.0, sin(push_clock))
	var push_recovery := maxf(0.0, -sin(push_clock))
	var blend := clampf(delta * 9.0, 0.0, 1.0)
	# Left foot stays planted on the deck; the right foot performs a ground push.
	left_leg.rotation.x = lerpf(left_leg.rotation.x, 0.10 - 0.10 * push_weight - 0.12 * air_weight, blend)
	right_leg.rotation.x = lerpf(right_leg.rotation.x, (0.10 + 0.72 * push_stroke - 0.12 * push_recovery) * push_weight + 0.08 * air_weight, blend)
	left_knee.rotation.x = lerpf(left_knee.rotation.x, -0.22 - 0.08 * push_weight + 0.12 * air_weight, blend)
	right_knee.rotation.x = lerpf(right_knee.rotation.x, (-0.12 - 0.52 * push_stroke + 0.18 * push_recovery) * push_weight + 0.08 * air_weight, blend)
	left_arm.rotation.x = lerpf(left_arm.rotation.x, -0.22 - 0.10 * push_stroke * push_weight + 0.32 * air_weight, blend)
	right_arm.rotation.x = lerpf(right_arm.rotation.x, 0.24 + 0.18 * push_stroke * push_weight - 0.28 * air_weight, blend)
	left_forearm.rotation.z = lerpf(left_forearm.rotation.z, -0.12 - 0.22 * air_weight, clampf(delta * 6.0, 0.0, 1.0))
	right_forearm.rotation.z = lerpf(right_forearm.rotation.z, 0.12 + 0.22 * air_weight, clampf(delta * 6.0, 0.0, 1.0))
	torso_pivot.rotation.x = lerpf(torso_pivot.rotation.x, -0.12 * push_weight + 0.20 * manual_weight - 0.10 * air_weight, clampf(delta * 6.0, 0.0, 1.0))
	torso_pivot.rotation.z = lerpf(torso_pivot.rotation.z, -0.08 * float(bool(controls["left"])) + 0.08 * float(bool(controls["right"])), clampf(delta * 5.0, 0.0, 1.0))
	if trick_clock > 0.0 and not bailed_state:
		var trick_progress := 1.0 - trick_clock / 0.72
		var envelope := sin(trick_progress * PI)
		var flip_axis := float(active_trick.get("flip", 0.0))
		var shove_axis := float(active_trick.get("shove", 0.0))
		var spin_axis := float(active_trick.get("spin", 0.0))
		board_pivot.rotation.z = sin(trick_progress * TAU) * flip_axis * 1.05
		board_pivot.rotation.y = sin(trick_progress * TAU) * shove_axis * 1.25
		board_pivot.rotation.x = sin(trick_progress * TAU) * spin_axis * 0.5
		torso_pivot.rotation.y = lerpf(torso_pivot.rotation.y, spin_axis * envelope * 0.35, clampf(delta * 9.0, 0.0, 1.0))
	else:
		board_pivot.rotation.z = lerpf(board_pivot.rotation.z, manual_pitch * manual_weight, clampf(delta * 8.0, 0.0, 1.0))
		board_pivot.rotation.y = lerpf(board_pivot.rotation.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		board_pivot.rotation.x = lerpf(board_pivot.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		torso_pivot.rotation.y = lerpf(torso_pivot.rotation.y, 0.0, clampf(delta * 8.0, 0.0, 1.0))
	if grinding:
		board_pivot.rotation.z = 0.06
		board_pivot.rotation.y = PI * 0.5 if grind_style == "BOARDSLIDE" else 0.0
	for wheel in wheels:
		wheel.rotation.x += longitudinal_speed * delta / 0.18
