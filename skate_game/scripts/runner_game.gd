extends Node3D

const RunnerWorldScript = preload("res://scripts/runner_world.gd")
const SkaterScript = preload("res://scripts/skater_3d.gd")
const MainMenuScene = preload("res://scenes/main_menu.tscn")
const LANE_WIDTH := 2.72
const LANE_POSITIONS := [-LANE_WIDTH, 0.0, LANE_WIDTH]
const LANE_SHIFT_DURATION := 0.27
const OLLIE_PRELOAD_DURATION := 0.12
const RAMP_APPROACH_DURATION := 0.78
const GAME_OVER_PRESENT_DELAY := 2.0
const BASE_SPEED := 8.8
const MAX_SPEED := 13.6
const PUSH_ACCELERATION := 1.85
const ROLLING_DRAG := 0.075
const JUMP_DURATION := 0.72
const JUMP_HEIGHT := 0.94
const SUPER_JUMP_MIN_FLIGHT_DURATION := 0.30
const SUPER_JUMP_MAX_FLIGHT_DURATION := 0.74
const GRIND_RAIL_HALF_LENGTH := 2.0
const GRIND_TRIGGER_RANGE := 1.90
const GRIND_ENTRY_MIN_HEIGHT := 0.16
const GRIND_ENTRY_MAX_HEIGHT := 1.45
const GRIND_MAX_DURATION := 0.85
const GRIND_EXIT_DURATION := 0.22
const FIRST_SUPER_JUMP_SCORE := 20000
const SUPER_JUMP_SCORE_INTERVAL := 20000
const TRICK_DURATION := 0.54
const RUNNER_GRAVITY := (8.0 * JUMP_HEIGHT) / (JUMP_DURATION * JUMP_DURATION)
const GRIND_RIDE_HEIGHT := 0.32

var world: Node3D
var skater: CharacterBody3D
var skater_visual: Node3D
var camera: Camera3D
var world_environment: WorldEnvironment
var sun: DirectionalLight3D

var game_state := "TITLE"
var lane_index := 1
var lane_position := 0.0
var lane_bank := 0.0
var lane_transition_from_x := 0.0
var lane_transition_to_x := 0.0
var lane_transition_clock := LANE_SHIFT_DURATION
var lane_transition_direction := 0.0
var lane_transition_initial_bank := 0.0
var lane_transition_initial_yaw := 0.0
var lane_turn_yaw := 0.0
var active_ramp_yaw := 0.0
var ramp_approach_clock := 0.0
var scroll_speed := BASE_SPEED
var push_drive_weight := 0.0
var run_clock := 0.0
var distance_m := 0.0
var score := 0
var coins := 0
var best_score := 0
var lives := 3
var invulnerability_timer := 0.0
var camera_shake := 0.0
var camera_height := 11.6
var camera_angle_degrees := 36.0
var camera_perspective := false
var camera_fov := 52.0
var control_scheme := 0
var next_extra_life_score := 10000

var jump_active := false
var jump_clock := 0.0
var jump_height := 0.0
var active_jump_duration := JUMP_DURATION
var active_jump_height := JUMP_HEIGHT
var jump_ballistic := false
var jump_velocity_y := 0.0
var current_trick_duration := TRICK_DURATION
var runner_checkpoint_position := Vector3.ZERO
var super_jump_active := false
var active_traversal_kind := ""
var ground_height_offset := 0.0
var next_super_jump_score := FIRST_SUPER_JUMP_SCORE
var tile_haptic_clock := 0.0
var grind_timer := 0.0
var grind_score_clock := 0.0
var grind_exit_timer := 0.0
var grind_exit_height := GRIND_RIDE_HEIGHT
var current_grind_rail: Node3D
var active_grind_style := "50-50 GRIND"
var stair_drop_bonus_pending := false
var stair_jump_landing_armed := false
var push_clock := 0.0

var trick_active := false
var trick_clock := 0.0
var trick_points := 0
var trick_name := ""
var combo_points := 0
var combo_count := 0
var trick_index := 0
var message_text := ""
var message_timer := 0.0

var ui_root: Control
var hud_root: Control
var main_menu: Control
var title_overlay: Control
var pause_overlay: Control
var game_over_overlay: Control
var wipeout_layer: CanvasLayer
var game_over_sequence_active := false
var score_label: Label
var coins_label: Label
var distance_label: Label
var lives_label: Label
var best_label: Label
var state_label: Label
var message_label: Label
var fps_label: Label
var leaderboard_overlay: Control
var leaderboard_list: ItemList
var customization_overlay: Control
var camera_settings_overlay: Control
var hoodie_picker: ColorPickerButton
var hair_picker: ColorPickerButton
var pants_picker: ColorPickerButton
var stance_option: OptionButton
var hoodie_tint := Color("#bd704d")
var hair_tint := Color("#373b43")
var pants_tint := Color("#263440")
var goofy_stance := false
var swipe_origin := Vector2.ZERO
var swipe_last_position := Vector2.ZERO
var swipe_control_stage := 0
var swipe_crouch_target := 0.0
var swipe_crouch_value := 0.0
var swipe_crouch_low_y := 0.0
var touch_active := false
var mouse_active := false
var gesture_consumed := false
var previous_push_amount := 0.0
var save_config := ConfigFile.new()

const TRICKS := [
	{"name":"KICKFLIP", "points":260, "flip":1.0, "shove":0.0, "spin":0.0},
	{"name":"POP SHOVE-IT", "points":230, "flip":0.0, "shove":0.5, "spin":0.0},
	{"name":"HEELFLIP", "points":290, "flip":-1.0, "shove":0.0, "spin":0.0},
	{"name":"360 FLIP", "points":430, "flip":1.0, "shove":1.0, "spin":0.0},
	{"name":"BACKSIDE 180", "points":350, "flip":0.0, "shove":0.0, "spin":1.0},
	{"name":"360 OLLIE", "points":410, "flip":0.0, "shove":0.0, "spin":2.0},
	{"name":"HARDFLIP", "points":390, "flip":1.0, "shove":-0.5, "spin":0.0}
]

func _ready() -> void:
	_load_save()
	_build_environment()
	_build_world()
	_build_skater()
	_build_camera()
	_build_ui()
	runner_checkpoint_position = Vector3.ZERO
	_show_title()

func _load_save() -> void:
	save_config.load("user://neon_push_runner.cfg")
	best_score = int(save_config.get_value("runner", "best_score", 0))
	hoodie_tint = save_config.get_value("customization", "hoodie", hoodie_tint)
	hair_tint = save_config.get_value("customization", "hair", hair_tint)
	pants_tint = save_config.get_value("customization", "pants", pants_tint)
	goofy_stance = bool(save_config.get_value("customization", "goofy", false))
	camera_height = clampf(float(save_config.get_value("settings", "camera_height", 11.6)), 8.0, 16.0)
	camera_angle_degrees = clampf(float(save_config.get_value("settings", "camera_angle", 36.0)), 25.0, 55.0)
	camera_perspective = bool(save_config.get_value("settings", "camera_perspective", false))
	camera_fov = clampf(float(save_config.get_value("settings", "camera_fov", 52.0)), 40.0, 75.0)
	control_scheme = clampi(int(save_config.get_value("settings", "control_scheme", 0)), 0, 1)


func _save_runner_settings() -> void:
	save_config.set_value("settings", "camera_height", camera_height)
	save_config.set_value("settings", "camera_angle", camera_angle_degrees)
	save_config.set_value("settings", "camera_perspective", camera_perspective)
	save_config.set_value("settings", "camera_fov", camera_fov)
	save_config.set_value("settings", "control_scheme", control_scheme)
	save_config.save("user://neon_push_runner.cfg")


func _apply_camera_settings() -> void:
	if not is_instance_valid(camera):
		return
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if camera_perspective else Camera3D.PROJECTION_ORTHOGONAL
	camera.fov = camera_fov
	camera.size = 18.0

func _save_best() -> void:
	var scores: Array = save_config.get_value("runner", "scores", [])
	if score > 0:
		scores.append(score)
		scores.sort()
		scores.reverse()
		while scores.size() > 10:
			scores.pop_back()
		save_config.set_value("runner", "scores", scores)
	if score > best_score:
		best_score = score
		save_config.set_value("runner", "best_score", best_score)
	save_config.save("user://neon_push_runner.cfg")

func _build_environment() -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#31536c")
	sky_material.sky_horizon_color = Color("#e6a17d")
	sky_material.ground_bottom_color = Color("#293b42")
	sky_material.ground_horizon_color = Color("#8c887c")
	sky_material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.88
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.05
	# Glow is costly on mobile GPUs; retain it on desktop but use the cleaner
	# lit/fogged image on Android to keep frame time stable.
	environment.glow_enabled = not OS.has_feature("mobile")
	environment.glow_intensity = 0.32
	environment.glow_strength = 0.55
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("#a8a49b")
	environment.fog_depth_begin = 42.0
	environment.fog_depth_end = 220.0
	world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -34.0, 0.0)
	sun.light_color = Color("#ffe0bb")
	sun.light_energy = 1.15
	# Two shadow cascades keep near-ground shadows stable on mobile instead
	# of stretching one orthogonal map over the complete visible street.
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 30.0 if OS.has_feature("mobile") else 42.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_pancake_size = 8.0
	sun.directional_shadow_fade_start = 0.92
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.0
	add_child(sun)

func _build_world() -> void:
	world = RunnerWorldScript.new()
	world.name = "EndlessIsometricStreet"
	add_child(world)
	world.call("build")

func _build_skater() -> void:
	skater = SkaterScript.new() as CharacterBody3D
	skater.name = "RunnerSkater"
	add_child(skater)
	# Keep the authored character, board, and animation rig, but replace the
	# free-skate physics controller with the runner's lane and jump controller.
	skater.set_physics_process(false)
	# Keep the skater animation bridge running: _process() retargets the
	# authored skate clips onto the visible production skeleton. Only the
	# free-skate physics controller is disabled in runner mode.
	skater.set_process(true)
	# Area3D sensors on moving obstacles detect this body. The runner still
	# owns movement; mask 0 prevents physics from fighting the lane controller.
	skater.collision_layer = 2
	skater.collision_mask = 0
	skater.position = Vector3.ZERO
	skater_visual = skater.get("skater_visual") as Node3D
	if is_instance_valid(skater_visual):
		skater_visual.visible = true
	skater.set("longitudinal_speed", BASE_SPEED)
	skater.set("runner_mode_active", true)
	skater.set("pushing_requested", false)
	skater.set("air_duration_estimate", JUMP_DURATION)
	skater.call("apply_runner_customization", hoodie_tint, hair_tint, pants_tint, goofy_stance)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "IsometricRunnerCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE if camera_perspective else Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 18.0
	camera.fov = camera_fov
	camera.near = 0.1
	camera.far = 150.0 if OS.has_feature("mobile") else 260.0
	add_child(camera)
	camera.global_position = Vector3(6.9, 11.6, 12.8)
	camera.look_at(Vector3(-0.65, 1.0, -5.8), Vector3.UP)
	camera.current = true

func _get_push_drive_weight(phase: float) -> float:
	var normalized_phase := fposmod(phase, 1.0)
	return smoothstep(0.30, 0.38, normalized_phase) * (1.0 - smoothstep(0.52, 0.62, normalized_phase))


func _advance_push_clock(delta: float, can_cycle: bool, cadence: float = 0.78) -> void:
	# Keep the animation phase and the propulsion phase on one clock. Pausing
	# in the air or on a rail prevents a landing from inheriting a mid-drive
	# phase and receiving acceleration before the rear foot has planted.
	if can_cycle and delta > 0.0:
		push_clock = fposmod(push_clock + delta * clampf(cadence, 0.55, 1.45), 1.0)


func _process(delta: float) -> void:
	if is_instance_valid(skater) and skater.global_position.y < -5.0:
		_recover_runner_skater_from_void()
	if game_state != "RUNNING":
		return

	run_clock += delta
	# The runner advances only from planted rear-foot force. The airborne
	# swing/recovery portions produce no propulsion; rolling drag acts between
	# pushes. Distance itself never manufactures acceleration.
	var push_can_cycle := not jump_active and grind_timer <= 0.0 and grind_exit_timer <= 0.0 and swipe_crouch_value < 0.12
	var push_speed_ratio := clampf((scroll_speed - BASE_SPEED) / maxf(MAX_SPEED - BASE_SPEED, 0.001), 0.0, 1.0)
	var push_cadence := lerpf(0.72, 1.18, push_speed_ratio)
	_advance_push_clock(delta, push_can_cycle, push_cadence)
	var push_phase_now := fposmod(push_clock, 1.0)
	push_drive_weight = _get_push_drive_weight(push_phase_now)
	var can_drive := not jump_active and grind_timer <= 0.0 and grind_exit_timer <= 0.0 and swipe_crouch_value < 0.12
	# The force is applied only while the rear-foot IK chain reports a
	# planted ground contact. A visual swing or a phase timer alone cannot
	# accelerate the runner.
	var push_contact_load := float(skater.call("get_runner_push_contact_load")) if can_drive and is_instance_valid(skater) else 0.0
	var drive_force := push_drive_weight * push_contact_load * PUSH_ACCELERATION if can_drive else 0.0
	var drag_force := ROLLING_DRAG if not jump_active and grind_timer <= 0.0 else 0.0
	scroll_speed = clampf(scroll_speed + (drive_force - drag_force) * delta, BASE_SPEED, MAX_SPEED)
	distance_m += scroll_speed * delta
	score += int(scroll_speed * delta * 5.0)
	invulnerability_timer = maxf(0.0, invulnerability_timer - delta)
	message_timer = maxf(0.0, message_timer - delta)

	var difficulty := clampf(distance_m / 520.0, 0.0, 1.0)
	world.call("advance", delta, scroll_speed, difficulty)
	if score >= next_super_jump_score and not bool(world.get("super_jump_pending")):
		var feature_kind := str(world.call("spawn_next_traversal_feature"))
		if not feature_kind.is_empty():
			super_jump_active = feature_kind == "stairs"
			next_super_jump_score += SUPER_JUMP_SCORE_INTERVAL
			_set_message("STAIR DROP INCOMING" if feature_kind == "stairs" else "PIT JUMP AHEAD", 1.8)
	_update_surface_haptics(delta)
	_update_lane(delta)
	ramp_approach_clock = maxf(0.0, ramp_approach_clock - delta)
	_update_jump_motion(delta)
	_update_grind(delta)
	_update_trick(delta)
	_update_skater_animation(delta)
	_check_obstacles()
	_check_coins()
	_update_camera(delta)
	_award_extra_lives_for_score()
	_update_hud()

func _recover_runner_skater_from_void() -> void:
	if not is_instance_valid(skater) or skater.global_position.y >= -5.0:
		return
	# Reuse the ragdoll-aware reset path, which stops PhysicalBoneSimulator3D.
	skater.call("_respawn")
	skater.set_physics_process(false)
	skater.collision_layer = 2
	skater.collision_mask = 0
	skater.set("runner_mode_active", true)
	skater.global_position = to_global(runner_checkpoint_position)
	skater.velocity = Vector3.ZERO
	skater.set("trick_active", false)
	skater.set("runner_trick_catch_locked", false)
	skater.set("grinding", false)
	jump_active = false
	jump_clock = 0.0
	jump_height = 0.0
	jump_ballistic = false
	jump_velocity_y = 0.0
	trick_active = false
	trick_clock = 0.0
	current_trick_duration = TRICK_DURATION
	grind_timer = 0.0
	grind_exit_timer = 0.0
	if game_state == "RUNNING":
		invulnerability_timer = maxf(invulnerability_timer, 1.5)
		_set_message("BACK ON THE STREET", 1.0)
	else:
		_game_over()


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.echo:
			return
		if key.pressed:
			match key.keycode:
				KEY_LEFT, KEY_A:
					_move_lane(-1)
				KEY_RIGHT, KEY_D:
					_move_lane(1)
				KEY_UP, KEY_SPACE, KEY_W:
					_request_jump()
				KEY_J, KEY_K:
					_request_trick()
				KEY_ESCAPE:
					_toggle_pause()
				KEY_ENTER, KEY_KP_ENTER:
					if game_state == "TITLE" or game_state == "GAME_OVER":
						_start_run()
					elif game_state == "PAUSED":
						_resume_run()

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			swipe_origin = touch.position
			swipe_last_position = touch.position
			touch_active = true
			gesture_consumed = false
			swipe_control_stage = 0
			swipe_crouch_target = 0.0
		elif touch_active:
			if control_scheme == 1:
				_finish_crouch_swipe()
			elif not gesture_consumed:
				_handle_gesture(touch.position - swipe_origin)
			touch_active = false

	if event is InputEventScreenDrag and touch_active:
		var drag := event as InputEventScreenDrag
		if control_scheme == 1:
			_handle_crouch_swipe_drag(drag.position)
		else:
			_handle_gesture(drag.position - swipe_origin)
			swipe_last_position = drag.position

	# Android can synthesize mouse events for the same touch; ignore them on
	# touch devices so a single swipe can never change two lanes.
	if DisplayServer.is_touchscreen_available():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse := event as InputEventMouseButton
		if mouse.pressed:
			swipe_origin = mouse.position
			swipe_last_position = mouse.position
			mouse_active = true
			gesture_consumed = false
			swipe_control_stage = 0
			swipe_crouch_target = 0.0
		elif mouse_active:
			if control_scheme == 1:
				_finish_crouch_swipe()
			elif not gesture_consumed:
				_handle_gesture(mouse.position - swipe_origin)
			mouse_active = false
	if event is InputEventMouseMotion and mouse_active:
		var motion := event as InputEventMouseMotion
		if control_scheme == 1:
			_handle_crouch_swipe_drag(motion.position)
		else:
			_handle_gesture(motion.position - swipe_origin)
			swipe_last_position = motion.position

func _handle_swipe(delta_value: Vector2) -> void:
	_handle_gesture(delta_value)

func _handle_gesture(delta_value: Vector2) -> void:
	if game_state != "RUNNING" or gesture_consumed or delta_value.length() < 34.0:
		return
	if jump_active:
		# In the air all four swipe directions are trick inputs, never lane/ollie/slide.
		if absf(delta_value.x) >= absf(delta_value.y):
			_request_trick(-1 if delta_value.x < 0.0 else 1)
		else:
			_request_trick(-2 if delta_value.y < 0.0 else 2)
		gesture_consumed = true
		return
	if absf(delta_value.x) > absf(delta_value.y) * 1.12:
		_move_lane(-1 if delta_value.x < 0.0 else 1)
		gesture_consumed = true
	elif delta_value.y < -34.0:
		_request_jump()
		gesture_consumed = true

func _handle_crouch_swipe_drag(position: Vector2) -> void:
	if game_state != "RUNNING":
		return
	var delta_from_last := position - swipe_last_position
	var delta_from_start := position - swipe_origin
	if jump_active:
		# Airborne swipes remain trick inputs in either control scheme.
		_handle_gesture(delta_from_last)
		swipe_last_position = position
		return

	if swipe_control_stage == 0:
		if absf(delta_from_start.x) > 42.0 and absf(delta_from_start.x) > absf(delta_from_start.y) * 1.15:
			_move_lane(-1 if delta_from_start.x < 0.0 else 1)
			swipe_control_stage = 3
			gesture_consumed = true
		elif delta_from_start.y >= 42.0 and delta_from_start.y > absf(delta_from_start.x) * 1.10:
			swipe_control_stage = 1
			swipe_crouch_low_y = position.y
			swipe_crouch_target = 1.0
			gesture_consumed = true
			_play_runner_sound("turn", 0.18)
			_set_message("LOAD THE TAIL", 0.45)
	elif swipe_control_stage == 1:
		if position.y <= swipe_crouch_low_y - 34.0:
			swipe_control_stage = 2
			swipe_crouch_target = 0.82
			gesture_consumed = true
			_play_runner_sound("pop", 0.18)
			_set_message("OLLIE READY  ·  RELEASE", 0.60)
	swipe_last_position = position


func _finish_crouch_swipe() -> void:
	if game_state == "RUNNING" and swipe_control_stage == 2:
		_request_jump()
	swipe_control_stage = 0
	swipe_crouch_target = 0.0
	swipe_last_position = Vector2.ZERO


func _move_lane(direction: int) -> void:
	if game_state != "RUNNING":
		return
	var old_lane := lane_index
	lane_index = clampi(lane_index + direction, 0, 2)
	if old_lane != lane_index:
		_play_runner_sound("turn", 0.34)
		# Start from the current interpolated position, not from the lane
		# centre, so a quick counter-steer never snaps the skater sideways.
		lane_transition_from_x = lane_position
		lane_transition_to_x = float(LANE_POSITIONS[lane_index])
		lane_transition_direction = signf(lane_transition_to_x - lane_transition_from_x)
		lane_transition_initial_bank = lane_bank
		lane_transition_clock = 0.0
		lane_transition_initial_yaw = lane_turn_yaw
		_set_message("NICE LINE", 0.35)

func _get_super_jump_flight_duration() -> float:
	# Flight includes the treads and a short run-out on the lower road.
	var traverse_distance := float(world.call("get_stair_jump_traverse_distance"))
	var total_traverse_time := traverse_distance / maxf(scroll_speed, BASE_SPEED)
	return clampf(total_traverse_time - OLLIE_PRELOAD_DURATION, SUPER_JUMP_MIN_FLIGHT_DURATION, SUPER_JUMP_MAX_FLIGHT_DURATION)


func _request_jump(force_stairs: bool = false, ramp_height: float = 0.0) -> void:
	# Preserve the original Ollie input path: an ordinary jump is not coupled
	# to special-feature state. Only the approach to a stair drop or pit
	# substitutes its own traversal arc.
	if game_state != "RUNNING" or jump_active or grind_timer > 0.0 or grind_exit_timer > 0.0:
		return
	stair_jump_landing_armed = stair_jump_landing_armed or force_stairs or bool(world.call("is_player_on_stair_steps"))
	jump_active = true
	# Grounded anticipation before the tail pop.
	jump_clock = -OLLIE_PRELOAD_DURATION
	jump_height = 0.0
	var stairs_approaching := force_stairs or bool(world.call("is_super_jump_approaching"))
	jump_ballistic = false
	jump_velocity_y = 0.0
	active_traversal_kind = "stairs" if stairs_approaching else ("ramp" if ramp_height > 0.0 else "")
	super_jump_active = stairs_approaching
	if stairs_approaching:
		active_jump_duration = _get_super_jump_flight_duration()
		active_jump_height = JUMP_HEIGHT
	elif ramp_height > 0.0:
		# Preserve the standard Ollie as the base jump, then add the vertical
		# velocity needed to climb the ramp's measured rise.
		var total_jump_height := JUMP_HEIGHT + ramp_height
		# Energy is additive in height: v²/(2g) = base Ollie rise + ramp rise.
		# This avoids incorrectly summing two velocities and over-launching the rider.
		jump_velocity_y = sqrt(2.0 * RUNNER_GRAVITY * total_jump_height)
		active_jump_duration = 2.0 * jump_velocity_y / RUNNER_GRAVITY
		active_jump_height = total_jump_height
		jump_ballistic = true
	else:
		active_jump_duration = JUMP_DURATION
		active_jump_height = JUMP_HEIGHT
	skater.set("air_duration_estimate", active_jump_duration)
	_play_runner_sound("pop", 0.62)
	if active_traversal_kind == "stairs":
		_set_message("STAIR OLLIE!", 0.72)
		_play_runner_sound("stair", 0.42)
	else:
		_set_message("OLLIE!", 0.72)

func _request_trick(swipe_direction: int = 0) -> void:
	if game_state != "RUNNING":
		return
	if not jump_active and grind_timer <= 0.0:
		_set_message("POP FIRST — THEN TRICK", 0.75)
		return
	if trick_active:
		return

	skater.call("begin_runner_trick_pose")
	var trick: Dictionary
	match swipe_direction:
		-1:
			trick = TRICKS[1] # Swipe left: pop shove-it.
		1:
			trick = TRICKS[0] # Swipe right: kickflip.
		-2:
			trick = TRICKS[2] # Swipe up: heelflip.
		2:
			trick = TRICKS[3] # Swipe down: 360 flip.
		_:
			trick = TRICKS[trick_index % TRICKS.size()]
			trick_index += 1

	trick_name = str(trick["name"])
	trick_points = int(trick["points"])
	current_trick_duration = maxf(active_jump_duration - maxf(jump_clock, 0.0), 0.01) if jump_active else TRICK_DURATION
	trick_clock = 0.0
	trick_active = true
	skater.set("trick_active", true)
	skater.set("trick_clock", 0.0)
	skater.set("trick_duration", current_trick_duration)
	skater.set("runner_trick_catch_locked", false)
	skater.set("trick_name", trick_name)
	skater.set("trick_flip", float(trick["flip"]))
	skater.set("trick_shove", float(trick["shove"]))
	skater.set("trick_spin", float(trick["spin"]))
	_play_runner_sound("pop", 0.42)
	_set_message(trick_name, 0.75)

func _update_lane(delta: float) -> void:
	var target_x := float(LANE_POSITIONS[lane_index])
	if lane_transition_clock < LANE_SHIFT_DURATION:
		lane_transition_clock = minf(LANE_SHIFT_DURATION, lane_transition_clock + delta)
		var progress := clampf(lane_transition_clock / LANE_SHIFT_DURATION, 0.0, 1.0)
		var eased_progress := smoothstep(0.0, 1.0, progress)
		lane_position = lerpf(lane_transition_from_x, lane_transition_to_x, eased_progress)
		# Lean into the lane change, peak halfway through, then recover to
		# a neutral stance exactly as the board reaches the new lane.
		var target_bank := lane_transition_direction * sin(progress * PI) * 1.55
		lane_bank = lerpf(lane_transition_initial_bank, target_bank, eased_progress)
		# Positive Y rotation turns the board's -Z forward axis toward -X.
		# Lane direction uses screen/world X, so negate it to make the nose
		# point into the lane being entered (left -> left, right -> right).
		var target_yaw := -lane_transition_direction * deg_to_rad(35.0) * sin(progress * PI)
		# Keep the full 35-degree peak on a normal transition. If the player
		# reverses mid-shift, fade the previous yaw back to neutral without a snap.
		lane_turn_yaw = target_yaw + lane_transition_initial_yaw * (1.0 - eased_progress)
		if progress >= 1.0:
			lane_position = lane_transition_to_x
			lane_bank = 0.0
			lane_turn_yaw = 0.0
	else:
		lane_position = lerpf(lane_position, target_x, 1.0 - exp(-14.0 * delta))
		lane_bank = lerpf(lane_bank, 0.0, 1.0 - exp(-14.0 * delta))

func _update_jump_motion(delta: float) -> void:
	var previous_skater_y := skater.position.y
	if jump_active:
		var previous_jump_clock := jump_clock
		jump_clock += delta
		if previous_jump_clock < 0.0 and jump_clock >= 0.0:
			# The tail strikes the ground at the actual pop, after the crouch preload.
			_play_runner_sound("clack", 0.92)
		var flight_time := maxf(0.0, jump_clock)
		var progress := clampf(flight_time / maxf(active_jump_duration, 0.01), 0.0, 1.0)
		# Ordinary jumps and staircase traversals keep their authored runner arc.
		# Ramps use a real projectile profile; duration and apex come from v_y/g.
		if jump_ballistic:
			jump_height = maxf(0.0, jump_velocity_y * flight_time - 0.5 * RUNNER_GRAVITY * flight_time * flight_time)
		else:
			jump_height = pow(maxf(0.0, sin(progress * PI)), 0.92) * active_jump_height
		if progress >= 1.0:
			if trick_active:
				jump_clock = active_jump_duration
				jump_height = maxf(jump_height, 0.14)
			else:
				jump_active = false
				jump_height = 0.0
				_play_runner_sound("landing", 0.70)
				_play_runner_sound("clack", 0.36)
				Input.vibrate_handheld(22)
				if combo_points > 0:
					var landing_bonus := 110 + combo_points
					if combo_count > 1:
						landing_bonus = int(float(landing_bonus) * minf(2.5, 1.0 + float(combo_count - 1) * 0.22))
					score += landing_bonus
					_set_message("CLEAN LANDING  +%d" % landing_bonus, 1.0)
				else:
					score += 35
					_set_message("LANDED", 0.45)
				combo_points = 0
				combo_count = 0
				trick_active = false
				skater.set("trick_active", false)
				active_jump_duration = JUMP_DURATION
				active_jump_height = JUMP_HEIGHT
				jump_ballistic = false
				jump_velocity_y = 0.0
				current_trick_duration = TRICK_DURATION
				super_jump_active = false
				active_traversal_kind = ""
				skater.set("air_duration_estimate", JUMP_DURATION)
	else:
		jump_height = 0.0

	var airborne_stair_ollie := jump_active and active_traversal_kind == "stairs"
	ground_height_offset = float(world.call("get_super_jump_ground_height", airborne_stair_ollie))
	var total_skater_y := ground_height_offset + jump_height
	var vertical_velocity := (total_skater_y - previous_skater_y) / maxf(delta, 0.001)
	skater.position.y = total_skater_y
	if not jump_active and grind_timer <= 0.0 and total_skater_y > -4.5:
		runner_checkpoint_position = Vector3(lane_position, ground_height_offset, 0.0)
	skater.set("velocity", Vector3(0.0, vertical_velocity, -scroll_speed))



func _update_grind(delta: float) -> void:
	if grind_timer > 0.0:
		grind_timer = maxf(0.0, grind_timer - delta)
		var rail_passed := not is_instance_valid(current_grind_rail)
		if is_instance_valid(current_grind_rail):
			var rail_half_length := float(current_grind_rail.get_meta("grind_half_length", GRIND_RAIL_HALF_LENGTH))
			rail_passed = current_grind_rail.global_position.z - rail_half_length >= 0.12
		if rail_passed or grind_timer <= 0.0:
			grind_timer = 0.0
			grind_exit_height = float(current_grind_rail.get_meta("grind_deck_height", GRIND_RIDE_HEIGHT)) if is_instance_valid(current_grind_rail) else GRIND_RIDE_HEIGHT
			current_grind_rail = null
			grind_exit_timer = GRIND_EXIT_DURATION
			skater.set("grinding", false)
			skater.set("pushing_requested", false)
		else:
			if is_instance_valid(current_grind_rail) and bool(current_grind_rail.get_meta("is_stair_grind_rail", false)):
				# Keep the board directly on the elevated handrail as it slopes
				# through the stair flight; do not snap it back to deck height.
				var rail_local_player := current_grind_rail.to_local(skater.global_position)
				var rail_contact_point := current_grind_rail.to_global(Vector3(0.0, 0.0, rail_local_player.z))
				skater.global_position.y = rail_contact_point.y - 0.16
			else:
				var deck_height := float(current_grind_rail.get_meta("grind_deck_height", GRIND_RIDE_HEIGHT)) if is_instance_valid(current_grind_rail) else GRIND_RIDE_HEIGHT
				skater.position.y = ground_height_offset + deck_height
			skater.set("grinding", true)
			skater.set("current_grind_style", active_grind_style)
			grind_score_clock += delta
			if grind_score_clock >= 0.32:
				grind_score_clock = 0.0
				score += 65
				_set_message("%s  +65" % active_grind_style, 0.42)
		return

	skater.set("grinding", false)
	if grind_exit_timer > 0.0:
		grind_exit_timer = maxf(0.0, grind_exit_timer - delta)
		var exit_progress := 1.0 - grind_exit_timer / GRIND_EXIT_DURATION
		var settle := 1.0 - smoothstep(0.0, 1.0, exit_progress)
		var small_pop := 0.055 * sin(exit_progress * PI)
		skater.position.y = ground_height_offset + grind_exit_height * settle + small_pop
	# Do not write the skater's Y position here when no grind is active.
	# _update_jump_and_slide() has already placed the rider on the Ollie arc;
	# resetting to ground height here cancelled every ordinary jump each frame.

func _mount_grind(rail: Node3D) -> void:
	current_grind_rail = rail
	var boardslide_from_pop_shove := trick_active and trick_name == "POP SHOVE-IT"
	var rail_style := str(rail.get_meta("grind_style", ""))
	active_grind_style = rail_style if not rail_style.is_empty() else ("BOARDSLIDE" if boardslide_from_pop_shove else "50-50 GRIND")
	if boardslide_from_pop_shove:
		# Convert the in-flight pop shove-it into a perpendicular deck slide.
		# Keep the trick in the combo, but let the grind pose own the board.
		combo_points += trick_points
		combo_count += 1
		trick_active = false
		skater.set("trick_active", false)
		skater.set("runner_trick_catch_locked", false)
	skater.set("current_grind_style", active_grind_style)
	var rail_half_length := float(rail.get_meta("grind_half_length", GRIND_RAIL_HALF_LENGTH))
	var remaining_distance := maxf(0.0, rail_half_length - rail.global_position.z)
	var is_stair_rail := bool(rail.get_meta("is_stair_grind_rail", false))
	var grind_duration_cap := 1.15 if is_stair_rail else GRIND_MAX_DURATION
	grind_timer = clampf(remaining_distance / maxf(scroll_speed, 1.0) + 0.18, 0.20, grind_duration_cap)
	if is_stair_rail:
		stair_jump_landing_armed = false
		var stair_marker := rail.get_meta("stair_drop_marker") as Node3D
		if is_instance_valid(stair_marker) and not bool(world.get("super_jump_cleared")):
			world.call("begin_super_jump_descent", stair_marker)
		stair_drop_bonus_pending = true
	grind_exit_timer = 0.0
	grind_score_clock = 0.0
	jump_active = false
	jump_height = 0.0
	active_jump_duration = JUMP_DURATION
	active_jump_height = JUMP_HEIGHT
	active_traversal_kind = ""
	super_jump_active = false
	skater.set("air_duration_estimate", JUMP_DURATION)
	if is_stair_rail:
		var rail_local_player := rail.to_local(skater.global_position)
		var rail_contact_point := rail.to_global(Vector3(0.0, 0.0, rail_local_player.z))
		skater.global_position.y = rail_contact_point.y - 0.16
	else:
		var grind_deck_height := float(rail.get_meta("grind_deck_height", GRIND_RIDE_HEIGHT))
		skater.position.y = ground_height_offset + grind_deck_height
	skater.set("velocity", Vector3(0.0, 0.0, -scroll_speed))
	skater.set("grinding", true)
	skater.set("pushing_requested", false)
	_play_runner_sound("grind", 0.68)
	_play_runner_sound("rattle", 0.28)
	_set_message("STAIR RAIL %s!" % active_grind_style if is_stair_rail else "%s!" % active_grind_style, 0.8)

func _is_trick_catch_ready(duration_reached: bool, landed: bool) -> bool:
	# A timer may finish the animation envelope, but only a landing event can
	# commit the trick and award points.
	return duration_reached and landed


func _update_trick(delta: float) -> void:
	if not trick_active:
		return
	# Early trick input is buffered through the grounded anticipation. Rotation
	# begins exactly when the tail leaves the ground.
	if jump_active and jump_clock < 0.0:
		trick_clock = 0.0
	else:
		trick_clock += delta
	trick_clock = minf(trick_clock, current_trick_duration)
	skater.set("trick_clock", trick_clock)
	# The jump controller holds the final catch frame while a trick is active.
	# Reaching the ballistic/arc endpoint is therefore the landing event even
	# though jump_active is cleared on the following update tick.
	var jump_reached_landing := not jump_active or jump_clock >= active_jump_duration - 0.0001
	var landed := jump_reached_landing and grind_timer <= 0.0 and grind_exit_timer <= 0.0
	if _is_trick_catch_ready(trick_clock >= current_trick_duration, landed):
		# Commit only on ground contact. The timer controls the pose envelope;
		# landing is the authoritative catch event.
		skater.set("trick_clock", current_trick_duration)
		skater.call("_apply_air_trick_pose")
		skater.call("finish_runner_trick")
		trick_active = false
		skater.set("trick_active", false)
		combo_points += trick_points
		combo_count += 1
		_set_message("%s  +%d" % [trick_name, trick_points], 0.75)
	elif landed and trick_clock < current_trick_duration * 0.82:
		# An early/failed landing cannot be converted into a completed trick
		# by letting its timer continue after the board has touched down.
		trick_active = false
		skater.set("trick_active", false)
		skater.call("cancel_runner_trick_pose")
		trick_clock = 0.0
		_set_message("TRICK NOT CAUGHT", 0.8)
		_hit_obstacle("FAILED TRICK CATCH")

func _update_skater_animation(delta: float) -> void:
	var push_phase := fposmod(push_clock, 1.0)
	var push_amount := smoothstep(0.28, 0.36, push_phase) * (1.0 - smoothstep(0.54, 0.62, push_phase))
	# Regular: left/front foot remains on the deck; right/rear foot performs the push.
	# The skater rig mirrors the paired limbs after posing for goofy stance.
	var push_side := 1.0
	skater.set("longitudinal_speed", scroll_speed)
	skater.set("anim_clock", float(skater.get("anim_clock")) + delta)
	skater.set("push_cycle", push_phase)
	skater.set("push_side", push_side)
	# Use the authored one-foot skate push clip instead of imitating a kick
	# with an extra set of leg rotations layered over the standing animation.
	var push_pose := not jump_active and grind_timer <= 0.0 and grind_exit_timer <= 0.0 and swipe_crouch_value < 0.12
	skater.set("pushing_requested", push_pose)
	skater.set("runner_push_amount", 0.0)
	skater.set("runner_push_side", push_side)
	var preload_phase := clampf(-jump_clock / OLLIE_PRELOAD_DURATION, 0.0, 1.0) if jump_active and jump_clock < 0.0 else 0.0
	var flight_phase := clampf(maxf(jump_clock, 0.0) / maxf(active_jump_duration, 0.01), 0.0, 1.0) if jump_active else 0.0
	var runner_is_grounded := (not jump_active or jump_clock < 0.0) and grind_timer <= 0.0 and grind_exit_timer <= 0.0
	var landing_phase := smoothstep(0.78, 1.0, flight_phase) if jump_active else 0.0
	skater.set("air_time", maxf(jump_clock, 0.0) if jump_active else 0.0)
	skater.set("runner_jump_preload", preload_phase)
	skater.set("runner_jump_pop", smoothstep(0.10, 0.20, flight_phase) * (1.0 - smoothstep(0.26, 0.42, flight_phase)))
	skater.set("runner_jump_catch", landing_phase)
	skater.set("runner_grounded", runner_is_grounded)
	skater.set("runner_ground_height", to_global(Vector3(0.0, ground_height_offset, 0.0)).y)
	# Touch-control crouch is a continuous pose load, not a button flash.
	# Releasing into Ollie lets the authored jump-preload animation take over.
	var crouch_target := swipe_crouch_target if not jump_active and grind_timer <= 0.0 else 0.0
	swipe_crouch_value = move_toward(swipe_crouch_value, crouch_target, delta * (5.8 if crouch_target > swipe_crouch_value else 8.5))
	skater.set("runner_crouch", swipe_crouch_value)
	var ramp_progress := 1.0 - clampf(ramp_approach_clock / RAMP_APPROACH_DURATION, 0.0, 1.0)
	var ramp_turn_envelope := sin(ramp_progress * PI) if ramp_approach_clock > 0.0 else 0.0
	var ramp_turn := active_ramp_yaw * ramp_turn_envelope
	skater.set("steer_amount", lane_bank + ramp_turn * 1.25)
	skater.call("_update_pose", delta, runner_is_grounded)
	if push_pose and push_amount > 0.06 and previous_push_amount <= 0.06:
		_play_runner_sound("push", 0.24)
	previous_push_amount = push_amount
	if is_instance_valid(skater_visual):
		skater_visual.position.y = lerpf(skater_visual.position.y, 0.205, 1.0 - exp(-12.0 * delta))
		if invulnerability_timer > 0.0:
			skater_visual.visible = fposmod(invulnerability_timer * 12.0, 1.0) > 0.22
		else:
			skater_visual.visible = true
	skater.position.x = lane_position
	skater.rotation.y = lane_turn_yaw + ramp_turn
	skater.rotation.z = lerpf(skater.rotation.z, -lane_bank * 0.19 - ramp_turn * 0.10, 1.0 - exp(-11.0 * delta))
	skater.call("_update_rolling_audio", delta)

func _check_obstacles() -> void:
	for record in world.call("get_obstacle_records"):
		var obstacle := record.get("node") as Node3D
		if not is_instance_valid(obstacle) or bool(obstacle.get_meta("resolved", false)):
			continue
		if obstacle == current_grind_rail:
			continue
		var kind := str(record.get("kind", "wall"))
		var z := obstacle.global_position.z
		var previous_z := float(obstacle.get_meta("runner_previous_z", z))
		obstacle.set_meta("runner_previous_z", z)
		var trigger_range := float(obstacle.get_meta("grind_trigger_range", GRIND_TRIGGER_RANGE)) if kind in ["rail", "bench_rail"] else float(obstacle.get_meta("approach_trigger_range", 0.82))

		if kind == "super_jump":
			# This trigger is at the stair lip, not above the steps. Start the
			# descending ground profile; only a later landing on a tread hurts.
			if z < -0.12:
				continue
			obstacle.set_meta("resolved", true)
			if bool(world.call("begin_super_jump_descent", obstacle)):
				stair_drop_bonus_pending = jump_active or grind_timer > 0.0
				stair_jump_landing_armed = jump_active
				_set_message("STAIR DROP", 0.65)
			continue

		if kind == "stair_ramp":
			var swept_stair_ramp_entry := previous_z < -0.82 and z > 0.82
			if z > 0.82 and not swept_stair_ramp_entry:
				obstacle.set_meta("resolved", true)
				continue
			if z < -0.82 and not swept_stair_ramp_entry:
				continue
			if int(record.get("lane", 1)) != lane_index:
				if z > 0.82 or swept_stair_ramp_entry:
					obstacle.set_meta("resolved", true)
				continue
			if jump_active:
				if jump_height > 0.34:
					obstacle.set_meta("resolved", true)
				# A low landing on the ramp is a surface contact, not a fatal wall.
				continue
			if grind_timer > 0.0 or grind_exit_timer > 0.0:
				# Let a rider finish the rail transition; never turn a ramp into
				# a collision just because the short post-grind lock is active.
				continue
			_request_jump(true)
			if jump_active:
				obstacle.set_meta("resolved", true)
				stair_drop_bonus_pending = true
				stair_jump_landing_armed = true
				_set_message("RAMP OLLIE!", 0.8)
			continue

		if kind == "ramp":
			if z > trigger_range:
				obstacle.set_meta("resolved", true)
				continue
			if z < -trigger_range or int(record.get("lane", 1)) != lane_index:
				continue
			obstacle.set_meta("resolved", true)
			if not jump_active and grind_timer <= 0.0 and grind_exit_timer <= 0.0:
				active_ramp_yaw = float(obstacle.get_meta("ramp_approach_yaw", 0.24))
				ramp_approach_clock = RAMP_APPROACH_DURATION
				var ramp_launch_height := float(obstacle.get_meta("ramp_launch_height", 0.20))
				_request_jump(false, ramp_launch_height)
				if jump_active:
					score += 80
					_set_message("ANGLED RAMP OLLIE  +80", 0.9)
			continue

		if z > trigger_range:
			obstacle.set_meta("resolved", true)
			continue
		if z < -trigger_range:
			continue
		if kind in ["pedestrian", "rolling_stroller"]:
			if z > trigger_range:
				obstacle.set_meta("resolved", true)
				continue
			if z < -trigger_range:
				continue
			var contact_detected := false
			if kind == "rolling_stroller":
				contact_detected = bool(obstacle.get_meta("player_contact", false))
			else:
				contact_detected = _obstacle_visually_contacts_skater(obstacle)
			if not contact_detected:
				continue
			if kind == "rolling_stroller" and jump_active and jump_height >= 0.72:
				obstacle.set_meta("resolved", true)
				score += 140
				_set_message("BABY STROLLER CLEARED  +140", 0.9)
				continue
			obstacle.set_meta("resolved", true)
			world.call("animate_pedestrian_fall", obstacle)
			_hit_obstacle("PEDESTRIAN" if kind == "pedestrian" else "STROLLER")
			continue

		if z > trigger_range:
			obstacle.set_meta("resolved", true)
			continue
		if z < -trigger_range:
			continue
		if int(record.get("lane", 1)) != lane_index:
			continue
		if not _obstacle_visually_contacts_skater(obstacle):
			continue

		if kind in ["rail", "bench_rail"]:
			obstacle.set_meta("resolved", true)
			var is_stair_rail := bool(obstacle.get_meta("is_stair_grind_rail", false))
			var is_bench_rail := kind == "bench_rail"
			# Stair rails are a true no-jump alternative: selecting that lane
			# carries the skater straight into the grind down the staircase.
			if is_stair_rail and not jump_active:
				_mount_grind(obstacle)
				continue
			if not jump_active:
				_hit_obstacle("BENCH" if is_bench_rail else "RAIL")
				continue
			# A low approach clips the bar; a very high ollie clears it.
			# Only the vertical band that can actually land the deck on the
			# rail enters a normal or stair grind.
			if jump_height > GRIND_ENTRY_MAX_HEIGHT:
				continue
			var required_grind_height := float(obstacle.get_meta("grind_entry_min_height", 0.34)) if is_bench_rail else GRIND_ENTRY_MIN_HEIGHT
			if jump_height >= required_grind_height:
				_mount_grind(obstacle)
			else:
				_hit_obstacle("BENCH" if is_bench_rail else "RAIL")
			continue

		obstacle.set_meta("resolved", true)
		if kind == "bin":
			_play_runner_sound("trash", 0.58)
		match kind:
			"jump", "barrier", "bin", "bench", "cone", "debris":
				var required_height := 0.34 if kind == "cone" else (0.40 if kind == "debris" else 0.52)
				if not jump_active or jump_height < required_height:
					_hit_obstacle("CONE" if kind == "cone" else ("DEBRIS" if kind == "debris" else ("TRASH" if kind == "bin" else ("BENCH" if kind == "bench" else "BARRIER"))))
			"pothole":
				if not jump_active or jump_height < 0.30:
					_hit_obstacle("POTHOLE")
			"wall":
				_hit_obstacle("BLOCKED!")
			"ramp":
				if not jump_active:
					_request_jump()
					score += 80
					_set_message("RAMP BOOST  +80", 0.8)
	_check_stair_landing()


func _obstacle_visually_contacts_skater(obstacle: Node3D) -> bool:
	if not is_instance_valid(obstacle) or not is_instance_valid(skater):
		return false
	var obstacle_bounds := AABB()
	var has_bounds := false
	for mesh_value in obstacle.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if not is_instance_valid(mesh_instance) or mesh_instance.mesh == null:
			continue
		var bounds := mesh_instance.global_transform * mesh_instance.get_aabb()
		if bounds.size.length() <= 0.0001:
			continue
		obstacle_bounds = obstacle_bounds.merge(bounds) if has_bounds else bounds
		has_bounds = true
	if not has_bounds:
		return false
	# Bounds describe the visible skater capsule, not an inflated lane trigger.
	var player_bounds := AABB(
		skater.global_position + Vector3(-0.28, 0.0, -0.44),
		Vector3(0.56, 1.80, 0.88)
	)
	return obstacle_bounds.intersects(player_bounds)


func _check_coins() -> void:
	for record in world.call("get_coin_records"):
		var coin := record.get("node") as Node3D
		if not is_instance_valid(coin) or bool(coin.get_meta("collected", false)):
			continue
		var z := coin.global_position.z
		if z > 0.72:
			coin.set_meta("collected", true)
			continue
		if z < -0.42:
			continue
		if int(record.get("lane", 1)) != lane_index:
			continue
		coin.set_meta("collected", true)
		coin.visible = false
		coins += 1
		score += 100
		_play_runner_sound("coin", 0.34)
		if coins % 5 == 0:
			_set_message("COIN STREAK  +500", 0.65)
			score += 500


func _check_stair_landing() -> void:
	if stair_drop_bonus_pending and not bool(world.get("super_jump_pending")):
		stair_drop_bonus_pending = false
		stair_jump_landing_armed = false
		score += 1200
		_set_message("STAIR DROP CLEARED  +1200", 1.4)
		camera_shake = maxf(camera_shake, 0.20)

	# Rolling onto the steps is not itself a collision. Damage is armed only
	# by an Ollie and applied if that Ollie actually lands on a tread.
	if not stair_jump_landing_armed or not bool(world.call("is_player_on_stair_steps")):
		return
	if jump_active or grind_timer > 0.0 or grind_exit_timer > 0.0:
		return
	var stair_root := world.get("super_jump_root") as Node3D
	if not is_instance_valid(stair_root) or bool(stair_root.get_meta("stair_contact_resolved", false)):
		return
	if invulnerability_timer > 0.0:
		return
	stair_root.set_meta("stair_contact_resolved", true)
	stair_drop_bonus_pending = false
	stair_jump_landing_armed = false
	_hit_obstacle("STAIR LANDING")

func _hit_obstacle(reason: String) -> void:
	if invulnerability_timer > 0.0 or game_state != "RUNNING":
		return
	lives -= 1
	invulnerability_timer = 1.45
	camera_shake = 0.7
	Input.vibrate_handheld(48)
	_play_runner_sound("bail", 0.48)
	_set_message("%s  ·  -1 HEART" % reason, 1.0)
	if is_instance_valid(skater_visual):
		skater_visual.rotation.z = 0.42
	if lives <= 0:
		_begin_game_over_sequence(reason)

func _fail_super_jump(reason: String) -> void:
	_begin_game_over_sequence(reason)

func _update_surface_haptics(delta: float) -> void:
	if game_state != "RUNNING" or jump_active or grind_timer > 0.0:
		return
	var surface := str(world.call("get_current_surface_type"))
	if surface == "pavers":
		tile_haptic_clock += delta
		if tile_haptic_clock >= 0.28:
			tile_haptic_clock = 0.0
			Input.vibrate_handheld(13)
	else:
		tile_haptic_clock = 0.0

func _update_camera(delta: float) -> void:
	if not is_instance_valid(camera):
		return
	var origin_rebase := float(world.call("consume_origin_rebase_delta"))
	if absf(origin_rebase) > 0.001:
		camera.position.y += origin_rebase
	var default_tangent := tan(deg_to_rad(36.0))
	var requested_tangent := tan(deg_to_rad(camera_angle_degrees))
	var angle_focus_offset := (requested_tangent - default_tangent) * 14.54
	var focus := Vector3(lane_position * 0.15 - 0.65, ground_height_offset + 0.95 - angle_focus_offset + jump_height * 0.16, -5.4)
	var desired := Vector3(lane_position * 0.16 + 6.9, camera_height + ground_height_offset + jump_height * 0.10, 12.8)
	var blend := 1.0 - exp(-5.2 * delta)
	camera.global_position = camera.global_position.lerp(desired, blend)
	camera.look_at(focus, Vector3.UP)
	if camera_shake > 0.0:
		camera_shake = maxf(0.0, camera_shake - delta * 2.3)
		var phase := float(Time.get_ticks_msec()) * 0.045
		camera.global_position += Vector3(sin(phase) * camera_shake * 0.13, absf(cos(phase)) * camera_shake * 0.08, 0.0)

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "RunnerUI"
	canvas.layer = 20
	add_child(canvas)
	ui_root = Control.new()
	ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(ui_root)

	var viewport := get_viewport().get_visible_rect().size
	hud_root = Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hud_root)

	var hud_panel := PanelContainer.new()
	hud_panel.position = Vector2(24.0, 24.0)
	hud_panel.size = Vector2(viewport.x - 48.0, 142.0)
	hud_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.055, 0.075, 0.095, 0.82), 22, 4, Color(0.76, 0.84, 0.78, 0.24)))
	hud_root.add_child(hud_panel)

	score_label = _label(hud_root, "SCORE 000000", Vector2(50.0, 35.0), Vector2(380.0, 54.0), 34, Color("#fff3df"), HORIZONTAL_ALIGNMENT_LEFT)
	coins_label = _label(hud_root, "COINS  0", Vector2(52.0, 94.0), Vector2(190.0, 42.0), 22, Color("#f4c96a"), HORIZONTAL_ALIGNMENT_LEFT)
	distance_label = _label(hud_root, "0 m", Vector2(260.0, 94.0), Vector2(150.0, 42.0), 22, Color("#c9dfd9"), HORIZONTAL_ALIGNMENT_LEFT)
	best_label = _label(hud_root, "BEST  0", Vector2(435.0, 94.0), Vector2(210.0, 42.0), 20, Color("#c4b4d9"), HORIZONTAL_ALIGNMENT_LEFT)
	lives_label = _label(hud_root, "♥  ♥  ♥", Vector2(viewport.x - 205.0, 42.0), Vector2(118.0, 44.0), 25, Color("#f17c72"), HORIZONTAL_ALIGNMENT_CENTER)
	_button(hud_root, "Ⅱ", Rect2(viewport.x - 78.0, 48.0, 58.0, 58.0), Color("#58697a"), 26, Callable(self, "_toggle_pause"))
	state_label = _label(hud_root, "SPEED 45 KM/H", Vector2(650.0, 94.0), Vector2(maxf(130.0, viewport.x - 820.0), 42.0), 16, Color("#e2c7a7"), HORIZONTAL_ALIGNMENT_LEFT)
	message_label = _label(hud_root, "", Vector2(viewport.x * 0.08, viewport.y * 0.27), Vector2(viewport.x * 0.84, 64.0), 30, Color("#fff1c8"), HORIZONTAL_ALIGNMENT_CENTER)
	message_label.add_theme_color_override("font_shadow_color", Color(0.1, 0.04, 0.02, 0.8))
	message_label.add_theme_constant_override("shadow_offset_x", 2)
	message_label.add_theme_constant_override("shadow_offset_y", 3)
	fps_label = _label(hud_root, "FPS: 60 | DC: 0 | OBJ: 0 | PRIM: 0", Vector2(maxf(12.0, viewport.x - 344.0), viewport.y - 48.0), Vector2(minf(332.0, viewport.x - 24.0), 32.0), 12, Color("#c3d6cf"), HORIZONTAL_ALIGNMENT_RIGHT)

	main_menu = MainMenuScene.instantiate() as Control
	if main_menu == null:
		push_error("MAIN_MENU_FAILED: res://scenes/main_menu.tscn did not instantiate")
	else:
		ui_root.add_child(main_menu)
		main_menu.connect("new_game_requested", Callable(self, "_start_run"))
		main_menu.connect("leaderboard_requested", Callable(self, "_show_leaderboard"))
		main_menu.connect("customization_requested", Callable(self, "_show_customization"))
		main_menu.connect("exit_requested", Callable(self, "_exit_game"))
		if main_menu.has_signal("camera_settings_requested"):
			main_menu.connect("camera_settings_requested", Callable(self, "_show_camera_settings"))
		main_menu.call("set_progress_data", best_score, save_config.get_value("runner", "scores", []))
	title_overlay = main_menu

	pause_overlay = _build_overlay(
		"PAUSED", "Take a breath. Your run is waiting.", "RESUME",
		Callable(self, "_resume_run"), viewport, "RESTART LEVEL", Callable(self, "_start_run")
	)
	game_over_overlay = _build_overlay(
		"SESSION WIPED", "Your score: 0", "RESTART",
		Callable(self, "_start_run"), viewport, "MAIN MENU", Callable(self, "_show_title")
	)
	leaderboard_overlay = _build_overlay(
		"LEADERBOARD", "", "BACK TO MENU",
		Callable(self, "_show_title"), viewport
	)
	customization_overlay = _build_customization_overlay(viewport)
	camera_settings_overlay = _build_camera_settings_overlay(viewport)

	if is_instance_valid(main_menu) and main_menu.has_method("set_progress_data"):
		main_menu.call("set_progress_data", best_score, save_config.get_value("runner", "scores", []))
	if is_instance_valid(title_overlay):
		title_overlay.visible = true
	pause_overlay.visible = false
	game_over_overlay.visible = false
	leaderboard_overlay.visible = false
	customization_overlay.visible = false
	camera_settings_overlay.visible = false
	hud_root.visible = false


func _refresh_leaderboard() -> void:
	if not is_instance_valid(leaderboard_list):
		return
	leaderboard_list.clear()
	var scores: Array = save_config.get_value("runner", "scores", [])
	if scores.is_empty():
		leaderboard_list.add_item("NO SCORES YET")
		leaderboard_list.add_item("Finish a run to set the first record.")
		return
	for index in range(mini(scores.size(), 10)):
		leaderboard_list.add_item("%02d      %06d" % [index + 1, int(scores[index])])


func _show_leaderboard() -> void:
	game_state = "TITLE"
	if is_instance_valid(title_overlay):
		title_overlay.visible = false
	_refresh_leaderboard()
	if is_instance_valid(leaderboard_overlay):
		leaderboard_overlay.visible = true
	if is_instance_valid(customization_overlay):
		customization_overlay.visible = false
	if is_instance_valid(camera_settings_overlay):
		camera_settings_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = false


func _show_customization() -> void:
	game_state = "TITLE"
	if is_instance_valid(title_overlay):
		title_overlay.visible = false
	if is_instance_valid(leaderboard_overlay):
		leaderboard_overlay.visible = false
	if is_instance_valid(customization_overlay):
		customization_overlay.visible = true
	if is_instance_valid(camera_settings_overlay):
		camera_settings_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = false
	_apply_customization()


func _show_camera_settings() -> void:
	game_state = "TITLE"
	if is_instance_valid(title_overlay):
		title_overlay.visible = false
	if is_instance_valid(leaderboard_overlay):
		leaderboard_overlay.visible = false
	if is_instance_valid(customization_overlay):
		customization_overlay.visible = false
	if is_instance_valid(camera_settings_overlay):
		camera_settings_overlay.visible = true
	pause_overlay.visible = false
	game_over_overlay.visible = false
	hud_root.visible = false


func _add_settings_slider(
	parent: VBoxContainer,
	caption: String,
	minimum: float,
	maximum: float,
	step_value: float,
	initial_value: float,
	value_format: String,
	changed: Callable
) -> HSlider:
	var heading := HBoxContainer.new()
	var name_label := Label.new()
	name_label.text = caption
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", Color("#d8e2db"))
	name_label.add_theme_font_size_override("font_size", 16)
	heading.add_child(name_label)
	var value_label := Label.new()
	value_label.text = value_format % initial_value
	value_label.add_theme_color_override("font_color", Color("#72e7df"))
	value_label.add_theme_font_size_override("font_size", 16)
	heading.add_child(value_label)
	parent.add_child(heading)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step_value
	slider.value = initial_value
	slider.custom_minimum_size.y = 30.0
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(value: float):
		value_label.text = value_format % value
		changed.call(value)
	)
	parent.add_child(slider)
	return slider


func _build_camera_settings_overlay(viewport: Vector2) -> Control:
	var overlay := ColorRect.new()
	overlay.name = "CameraSettingsOverlay"
	overlay.color = Color(0.015, 0.02, 0.04, 0.94)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(viewport.x * 0.88, viewport.y * 0.90)
	panel.add_theme_stylebox_override("panel", _panel_style(Color("#111925"), 24, 2, Color("#56d7ca")))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "CAMERA & CONTROL"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 28)
	heading.add_theme_color_override("font_color", Color("#fff0dd"))
	column.add_child(heading)
	var hint := Label.new()
	hint.text = "TUNE YOUR VIEW  /  CHOOSE YOUR OLLIE INPUT"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color("#72e7df"))
	column.add_child(hint)

	_add_settings_slider(column, "CAMERA HEIGHT", 8.0, 16.0, 0.2, camera_height, "%.1f m", func(value: float):
		camera_height = value
		_save_runner_settings()
	)
	_add_settings_slider(column, "CAMERA ANGLE", 25.0, 55.0, 1.0, camera_angle_degrees, "%.0f°", func(value: float):
		camera_angle_degrees = value
		_save_runner_settings()
	)
	_add_settings_slider(column, "PERSPECTIVE FOV", 40.0, 75.0, 1.0, camera_fov, "%.0f°", func(value: float):
		camera_fov = value
		_apply_camera_settings()
		_save_runner_settings()
	)

	var projection_row := HBoxContainer.new()
	var projection_label := Label.new()
	projection_label.text = "CAMERA PROJECTION"
	projection_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	projection_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	projection_label.add_theme_color_override("font_color", Color("#d8e2db"))
	projection_row.add_child(projection_label)
	var projection_option := OptionButton.new()
	projection_option.custom_minimum_size = Vector2(190.0, 42.0)
	projection_option.add_item("ISOMETRIC")
	projection_option.add_item("PERSPECTIVE")
	projection_option.select(1 if camera_perspective else 0)
	projection_option.item_selected.connect(func(index: int):
		camera_perspective = index == 1
		_apply_camera_settings()
		_save_runner_settings()
	)
	projection_row.add_child(projection_option)
	column.add_child(projection_row)

	var control_row := HBoxContainer.new()
	var control_label := Label.new()
	control_label.text = "TOUCH OLLIE CONTROL"
	control_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	control_label.add_theme_color_override("font_color", Color("#d8e2db"))
	control_row.add_child(control_label)
	var control_option := OptionButton.new()
	control_option.custom_minimum_size = Vector2(230.0, 42.0)
	control_option.add_item("CLASSIC SWIPES")
	control_option.add_item("CROUCH → SWIPE UP")
	control_option.select(control_scheme)
	control_option.item_selected.connect(func(index: int):
		control_scheme = index
		_save_runner_settings()
		_set_message("CROUCH DOWN · SWIPE UP · RELEASE TO OLLIE" if index == 1 else "CLASSIC SWIPE CONTROLS", 1.4)
	)
	control_row.add_child(control_option)
	column.add_child(control_row)

	var help := Label.new()
	help.text = "NEW CONTROL: SWIPE DOWN TO LOAD YOUR LEGS, SWIPE UP WHILE STILL HOLDING, THEN RELEASE TO POP."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.custom_minimum_size.y = 60.0
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color("#b8bfcd"))
	column.add_child(help)

	var back := Button.new()
	back.text = "SAVE  /  BACK TO MENU"
	back.custom_minimum_size = Vector2(0.0, 54.0)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.add_theme_font_size_override("font_size", 20)
	_style_button(back, Color("#4c9788"))
	back.pressed.connect(Callable(self, "_show_title"))
	column.add_child(back)
	return overlay


func _build_customization_overlay(viewport: Vector2) -> Control:
	var overlay := ColorRect.new()
	overlay.name = "CustomizationOverlay"
	overlay.color = Color(0.02, 0.03, 0.045, 0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(viewport.x * 0.88, viewport.y * 0.94)
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.07, 0.09, 0.12, 0.98), 24, 2, Color("#8aa99f")))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var heading := Label.new()
	heading.text = "SKATER CUSTOMIZATION"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 24)
	heading.add_theme_color_override("font_color", Color("#f5ead8"))
	column.add_child(heading)

	hoodie_picker = _add_color_picker_row(column, "HOODIE / TOP", hoodie_tint)
	hair_picker = _add_color_picker_row(column, "HAIR", hair_tint)
	pants_picker = _add_color_picker_row(column, "PANTS", pants_tint)

	var stance_row := HBoxContainer.new()
	stance_row.add_theme_constant_override("separation", 12)
	column.add_child(stance_row)
	var stance_label := Label.new()
	stance_label.text = "STANCE"
	stance_label.custom_minimum_size = Vector2(150.0, 36.0)
	stance_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stance_label.add_theme_color_override("font_color", Color("#d8e2db"))
	stance_row.add_child(stance_label)
	stance_option = OptionButton.new()
	stance_option.custom_minimum_size = Vector2(180.0, 36.0)
	stance_option.add_item("REGULAR", 0)
	stance_option.add_item("GOOFY", 1)
	stance_option.select(1 if goofy_stance else 0)
	stance_option.item_selected.connect(_on_stance_changed)
	stance_row.add_child(stance_option)

	var back := Button.new()
	back.text = "SAVE  /  BACK"
	back.custom_minimum_size = Vector2(0.0, 42.0)
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.add_theme_font_size_override("font_size", 20)
	_style_button(back, Color("#4c9788"))
	back.pressed.connect(Callable(self, "_show_title"))
	column.add_child(back)
	return overlay


func _add_color_picker_row(parent: VBoxContainer, caption: String, initial_color: Color) -> ColorPickerButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var text_label := Label.new()
	text_label.text = caption
	text_label.custom_minimum_size = Vector2(150.0, 36.0)
	text_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	text_label.add_theme_color_override("font_color", Color("#d8e2db"))
	row.add_child(text_label)
	var picker := ColorPickerButton.new()
	picker.color = initial_color
	picker.custom_minimum_size = Vector2(180.0, 36.0)
	picker.color_changed.connect(_on_customization_changed)
	row.add_child(picker)
	return picker


func _on_customization_changed(_color: Color) -> void:
	_apply_customization()


func _on_stance_changed(index: int) -> void:
	goofy_stance = index == 1
	_apply_customization()


func _apply_customization() -> void:
	if is_instance_valid(hoodie_picker):
		hoodie_tint = hoodie_picker.color
	if is_instance_valid(hair_picker):
		hair_tint = hair_picker.color
	if is_instance_valid(pants_picker):
		pants_tint = pants_picker.color
	if is_instance_valid(stance_option):
		goofy_stance = stance_option.selected == 1
	save_config.set_value("customization", "hoodie", hoodie_tint)
	save_config.set_value("customization", "hair", hair_tint)
	save_config.set_value("customization", "pants", pants_tint)
	save_config.set_value("customization", "goofy", goofy_stance)
	save_config.save("user://neon_push_runner.cfg")
	if is_instance_valid(skater):
		skater.call("apply_runner_customization", hoodie_tint, hair_tint, pants_tint, goofy_stance)


func _exit_game() -> void:
	get_tree().quit()


func _build_overlay(title_text: String, subtitle_text: String, primary_text: String, primary_action: Callable, viewport: Vector2, secondary_text: String = "", secondary_action: Callable = Callable()) -> Control:
	var overlay := ColorRect.new()
	overlay.color = Color(0.025, 0.035, 0.055, 0.78)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	ui_root.add_child(overlay)

	var panel := PanelContainer.new()
	var is_leaderboard := title_text == "LEADERBOARD"
	panel.position = Vector2(viewport.x * 0.075, viewport.y * (0.08 if is_leaderboard else 0.29))
	panel.size = Vector2(viewport.x * 0.85, viewport.y * (0.84 if is_leaderboard else 0.42))
	panel.add_theme_stylebox_override("panel", _panel_style(Color(0.075, 0.10, 0.13, 0.96), 30, 2, Color(0.79, 0.78, 0.66, 0.38)))
	overlay.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10 if is_leaderboard else 18)
	panel.add_child(column)

	var title := Label.new()
	title.text = title_text
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 38 if is_leaderboard else (58 if title_text == "NEON PUSH" else 48))
	title.add_theme_color_override("font_color", Color("#fff1df"))
	column.add_child(title)

	if is_leaderboard:
		leaderboard_list = ItemList.new()
		leaderboard_list.name = "LeaderboardList"
		leaderboard_list.custom_minimum_size = Vector2(0.0, viewport.y * 0.36)
		leaderboard_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
		leaderboard_list.focus_mode = Control.FOCUS_NONE
		leaderboard_list.add_theme_font_size_override("font_size", 16)
		leaderboard_list.add_theme_color_override("font_color", Color("#d7e4dc"))
		leaderboard_list.add_theme_stylebox_override("panel", _panel_style(Color(0.025, 0.045, 0.055, 0.72), 10, 1, Color(0.72, 0.84, 0.76, 0.18)))
		column.add_child(leaderboard_list)
	else:
		var subtitle := Label.new()
		subtitle.text = subtitle_text
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		subtitle.add_theme_font_size_override("font_size", 22)
		subtitle.add_theme_color_override("font_color", Color("#c7d7d0"))
		column.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 3.0 if is_leaderboard else 8.0)
	column.add_child(spacer)

	var primary := Button.new()
	primary.text = primary_text
	primary.custom_minimum_size = Vector2(0.0, 60.0 if is_leaderboard else 88.0)
	primary.add_theme_font_size_override("font_size", 21 if is_leaderboard else 28)
	_style_button(primary, Color("#4f9c8f"))
	primary.pressed.connect(primary_action)
	column.add_child(primary)

	if not secondary_text.is_empty() and secondary_action.is_valid():
		var secondary := Button.new()
		secondary.text = secondary_text
		secondary.custom_minimum_size = Vector2(0.0, 68.0)
		secondary.add_theme_font_size_override("font_size", 22)
		_style_button(secondary, Color("#59697a"))
		secondary.pressed.connect(secondary_action)
		column.add_child(secondary)
	return overlay

func _panel_style(color: Color, radius: int, border_width: int, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.corner_radius_top_left = radius
	style.corner_radius_top_right = radius
	style.corner_radius_bottom_left = radius
	style.corner_radius_bottom_right = radius
	style.border_width_left = border_width
	style.border_width_top = border_width
	style.border_width_right = border_width
	style.border_width_bottom = border_width
	style.border_color = border_color
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 22.0
	style.content_margin_bottom = 22.0
	return style

func _style_button(button: Button, base_color: Color) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_color_override("font_color", Color("#fff6e8"))
	button.add_theme_color_override("font_hover_color", Color("#ffffff"))
	button.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	var normal := _panel_style(base_color, 20, 2, base_color.lightened(0.30))
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 8.0
	normal.content_margin_bottom = 8.0
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = base_color.lightened(0.12)
	button.add_theme_stylebox_override("hover", hover)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = base_color.darkened(0.18)
	button.add_theme_stylebox_override("pressed", pressed)

func _label(parent: Control, text_value: String, position_value: Vector2, size_value: Vector2, font_size: int, color: Color, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = text_value
	label.position = position_value
	label.size = size_value
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _button(parent: Control, text_value: String, rect: Rect2, color: Color, font_size: int, action: Callable) -> Button:
	var button := Button.new()
	button.text = text_value
	button.position = rect.position
	button.size = rect.size
	button.add_theme_font_size_override("font_size", font_size)
	_style_button(button, color)
	button.pressed.connect(action)
	parent.add_child(button)
	return button

func _add_bottom_button(parent: Control, text_value: String, position_value: Vector2, size_value: Vector2, color: Color, action: Callable, font_size: int) -> void:
	_button(parent, text_value, Rect2(position_value, size_value), color, font_size, action)

func _show_title() -> void:
	game_state = "TITLE"
	var ui_canvas := ui_root.get_parent() as CanvasLayer
	if is_instance_valid(ui_canvas):
		ui_canvas.layer = 20
	if is_instance_valid(wipeout_layer):
		wipeout_layer.queue_free()
		wipeout_layer = null
	if is_instance_valid(leaderboard_overlay):
		leaderboard_overlay.visible = false
	if is_instance_valid(customization_overlay):
		customization_overlay.visible = false
	if is_instance_valid(camera_settings_overlay):
		camera_settings_overlay.visible = false
	if is_instance_valid(skater):
		skater.set("pushing_requested", false)
	if is_instance_valid(title_overlay):
		title_overlay.visible = true
		pause_overlay.visible = false
		game_over_overlay.visible = false
		hud_root.visible = false
	if is_instance_valid(skater_visual):
		skater_visual.visible = true
		skater_visual.scale = Vector3.ONE
		skater_visual.position.y = 0.205

func _start_run() -> void:
	# A runner restart must also reset the authored skater rig. Bail hides the
	# attached deck and can move the character mesh into the ragdoll root.
	# The regular skater reset restores both before runner-specific state is set.
	if is_instance_valid(skater):
		skater.call("_reset_run")
		skater.call("apply_runner_customization", hoodie_tint, hair_tint, pants_tint, goofy_stance)
		skater.set_physics_process(false)
		skater.collision_layer = 2
		skater.collision_mask = 0
		skater.set("runner_mode_active", true)
		skater.set("runner_grounded", true)
		skater.set("runner_jump_preload", 0.0)
		skater.set("runner_jump_pop", 0.0)
		skater.set("runner_jump_catch", 0.0)
		skater.set("runner_crouch", 0.0)
		skater.set("runner_push_amount", 0.0)
		skater.set("pushing_requested", false)
		skater.set("anim_clock", 0.0)
		skater.set("push_cycle", 0.0)
		skater.set("runner_crouch", 0.0)
		skater.set("runner_push_amount", 0.0)
		skater.set("runner_trick_catch_locked", false)
		skater.set("steer_amount", 0.0)
		if is_instance_valid(skater_visual):
			skater_visual.visible = true
	game_state = "RUNNING"
	var ui_canvas := ui_root.get_parent() as CanvasLayer
	if is_instance_valid(ui_canvas):
		ui_canvas.layer = 20
	world.call("reset_world")
	next_super_jump_score = FIRST_SUPER_JUMP_SCORE
	super_jump_active = false
	tile_haptic_clock = 0.0
	active_jump_duration = JUMP_DURATION
	active_jump_height = JUMP_HEIGHT
	jump_ballistic = false
	jump_velocity_y = 0.0
	current_trick_duration = TRICK_DURATION
	runner_checkpoint_position = Vector3.ZERO
	lane_index = 1
	lane_position = 0.0
	lane_bank = 0.0
	lane_transition_from_x = 0.0
	lane_transition_to_x = 0.0
	lane_transition_clock = LANE_SHIFT_DURATION
	lane_transition_direction = 0.0
	lane_transition_initial_bank = 0.0
	lane_transition_initial_yaw = 0.0
	lane_turn_yaw = 0.0
	active_ramp_yaw = 0.0
	ramp_approach_clock = 0.0
	scroll_speed = BASE_SPEED
	run_clock = 0.0
	distance_m = 0.0
	score = 0
	coins = 0
	lives = 3
	next_extra_life_score = 10000
	invulnerability_timer = 0.0
	camera_shake = 0.0
	jump_active = false
	jump_clock = 0.0
	jump_height = 0.0
	jump_ballistic = false
	jump_velocity_y = 0.0
	ground_height_offset = 0.0
	skater.set("runner_jump_preload", 0.0)
	skater.set("runner_jump_pop", 0.0)
	skater.set("runner_jump_catch", 0.0)
	active_jump_duration = JUMP_DURATION
	active_jump_height = JUMP_HEIGHT
	skater.set("air_duration_estimate", JUMP_DURATION)
	grind_timer = 0.0
	grind_score_clock = 0.0
	grind_exit_timer = 0.0
	current_grind_rail = null
	active_grind_style = "50-50 GRIND"
	stair_drop_bonus_pending = false
	stair_jump_landing_armed = false
	active_traversal_kind = ""
	push_clock = 0.0
	previous_push_amount = 0.0
	gesture_consumed = false
	swipe_control_stage = 0
	swipe_crouch_target = 0.0
	swipe_crouch_value = 0.0
	trick_active = false
	trick_clock = 0.0
	current_trick_duration = TRICK_DURATION
	trick_points = 0
	combo_points = 0
	combo_count = 0
	message_timer = 0.0
	skater.global_position = to_global(Vector3.ZERO)
	skater.rotation = Vector3.ZERO
	skater.set("runner_grounded", true)
	skater.set("grinding", false)
	skater.set("trick_active", false)
	skater.set("longitudinal_speed", BASE_SPEED)
	skater.set("velocity", Vector3.ZERO)
	if is_instance_valid(skater_visual):
		skater_visual.visible = true
		skater_visual.scale = Vector3.ONE
		skater_visual.position = Vector3(0.0, 0.205, 0.0)
		skater_visual.rotation.x = 0.0
		skater_visual.rotation.z = 0.0
		# _reset_run restored the model's normal skate stance yaw.
		var rider_board := skater.get("board") as Node3D
		var rider_board_spin := skater.get("board_spin") as Node3D
		if is_instance_valid(rider_board):
			rider_board.visible = true
			rider_board.position = Vector3(0.0, 0.16, 0.0)
		if is_instance_valid(rider_board_spin):
			rider_board_spin.rotation = Vector3.ZERO
	title_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = false
	leaderboard_overlay.visible = false
	customization_overlay.visible = false
	leaderboard_overlay.visible = false
	customization_overlay.visible = false
	camera_settings_overlay.visible = false
	game_over_sequence_active = false
	if is_instance_valid(wipeout_layer):
		wipeout_layer.queue_free()
		wipeout_layer = null
	hud_root.visible = true
	_update_hud()
	_set_message("READY? LET'S ROLL", 1.3)

func _toggle_pause() -> void:
	if game_state == "RUNNING":
		game_state = "PAUSED"
		pause_overlay.visible = true
		hud_root.visible = false
	elif game_state == "PAUSED":
		_resume_run()

func _resume_run() -> void:
	if game_state != "PAUSED":
		return
	game_state = "RUNNING"
	pause_overlay.visible = false
	hud_root.visible = true

func _begin_game_over_sequence(reason: String) -> void:
	if game_over_sequence_active or game_state == "GAME_OVER":
		return
	game_over_sequence_active = true
	lives = 0
	game_state = "CRASH_SEQUENCE"
	camera_shake = 1.0
	Input.vibrate_handheld(110)
	_set_message(reason, 2.2)
	if is_instance_valid(skater):
		# Reuse the imported fall clip and the board-ejection wipeout animation.
		skater.call("_trigger_bail", reason, Vector3(0.0, 1.5, -scroll_speed))
	# Keep the fall animation unobstructed. The final screen and both actions
	# appear together after the short crash beat; there is no intermediate UI.
	await get_tree().create_timer(GAME_OVER_PRESENT_DELAY).timeout
	if game_over_sequence_active:
		_game_over()


func _show_wipeout_feedback() -> void:
	if is_instance_valid(wipeout_layer):
		wipeout_layer.queue_free()
	wipeout_layer = CanvasLayer.new()
	wipeout_layer.name = "WipeoutFeedback"
	wipeout_layer.layer = 40
	add_child(wipeout_layer)

	var viewport := get_viewport().get_visible_rect().size
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	wipeout_layer.add_child(root)

	var darken := ColorRect.new()
	darken.color = Color(0.015, 0.018, 0.025, 0.0)
	darken.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(darken)

	var impact_flash := ColorRect.new()
	impact_flash.color = Color(0.92, 0.24, 0.08, 0.0)
	impact_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(impact_flash)

	# Tilted impact bars and a stamped title give the wipeout its own identity.
	var slash_top := ColorRect.new()
	slash_top.color = Color(0.86, 0.29, 0.10, 0.88)
	slash_top.size = Vector2(viewport.x * 1.18, 9.0)
	slash_top.position = Vector2(-viewport.x * 0.30, viewport.y * 0.37)
	slash_top.rotation = -0.075
	root.add_child(slash_top)
	var slash_bottom := ColorRect.new()
	slash_bottom.color = Color(0.94, 0.72, 0.39, 0.82)
	slash_bottom.size = Vector2(viewport.x * 1.12, 4.0)
	slash_bottom.position = Vector2(viewport.x * 0.22, viewport.y * 0.66)
	slash_bottom.rotation = -0.075
	root.add_child(slash_bottom)

	var title := Label.new()
	title.text = "SESSION WIPED"
	title.position = Vector2(viewport.x * 0.055, viewport.y * 0.40)
	title.size = Vector2(viewport.x * 0.89, viewport.y * 0.16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", Color("#f5c17b"))
	title.add_theme_color_override("font_outline_color", Color("#201c22"))
	title.add_theme_constant_override("outline_size", 8)
	title.rotation = -0.035
	title.modulate.a = 0.0
	root.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "NO MORE PUSH. THE STREET WON THIS ROUND."
	subtitle.position = Vector2(viewport.x * 0.06, viewport.y * 0.57)
	subtitle.size = Vector2(viewport.x * 0.88, 48.0)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 17)
	subtitle.add_theme_color_override("font_color", Color("#f3e5d2"))
	subtitle.modulate.a = 0.0
	root.add_child(subtitle)

	var stamp := Label.new()
	stamp.text = "NEON PUSH  /  INCIDENT REPORT"
	stamp.position = Vector2(24.0, viewport.y * 0.94)
	stamp.size = Vector2(viewport.x - 48.0, 28.0)
	stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp.add_theme_font_size_override("font_size", 13)
	stamp.add_theme_color_override("font_color", Color("#d5b4a2"))
	stamp.modulate.a = 0.0
	root.add_child(stamp)

	var stats := Label.new()
	stats.text = "SCORE  %06d     DISTANCE  %d m     COINS  %d" % [score, int(distance_m), coins]
	stats.position = Vector2(viewport.x * 0.06, viewport.y * 0.73)
	stats.size = Vector2(viewport.x * 0.88, 34.0)
	stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats.add_theme_font_size_override("font_size", 17)
	stats.add_theme_color_override("font_color", Color("#f3d5ac"))
	root.add_child(stats)

	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(darken, "color:a", 0.78, 0.28)
	tween.tween_property(impact_flash, "color:a", 0.48, 0.06)
	tween.tween_property(title, "modulate:a", 1.0, 0.32).set_delay(0.12)
	tween.tween_property(subtitle, "modulate:a", 1.0, 0.40).set_delay(0.52)
	tween.tween_property(stamp, "modulate:a", 0.92, 0.36).set_delay(0.68)
	tween.tween_property(slash_top, "position:x", -viewport.x * 0.02, 0.24).set_delay(0.04)
	tween.tween_property(slash_bottom, "position:x", -viewport.x * 0.01, 0.26).set_delay(0.12)
	tween.tween_property(impact_flash, "color:a", 0.0, 0.46).set_delay(0.10)


func _game_over() -> void:
	game_over_sequence_active = false
	if is_instance_valid(skater):
		skater.set("pushing_requested", false)
	game_state = "GAME_OVER"
	_save_best()
	hud_root.visible = false
	title_overlay.visible = false
	pause_overlay.visible = false
	game_over_overlay.visible = true
	leaderboard_overlay.visible = false
	customization_overlay.visible = false
	var ui_canvas := ui_root.get_parent() as CanvasLayer
	if is_instance_valid(ui_canvas):
		ui_canvas.layer = 50
	var labels := game_over_overlay.find_children("*", "Label", true, false)
	for item in labels:
		var label := item as Label
		if label.text.begins_with("Your score:"):
			label.text = "Your score: %d\\nDistance: %d m · Coins: %d" % [score, int(distance_m), coins]
	_show_wipeout_feedback()


func _award_extra_lives_for_score() -> void:
	while score >= next_extra_life_score:
		lives += 1
		next_extra_life_score += 10000
		_play_runner_sound("coin", 0.55)
		_set_message("10,000 POINTS  ·  +1 LIFE", 1.15)


func _update_hud() -> void:
	if not is_instance_valid(score_label):
		return
	score_label.text = "SCORE  %06d" % score
	coins_label.text = "COINS  %d" % coins
	distance_label.text = "%d m" % int(distance_m)
	best_label.text = "BEST  %d" % max(best_score, score)
	lives_label.text = "♥  x%d" % lives
	if message_timer > 0.0:
		message_label.text = message_text
		message_label.visible = true
	else:
		message_label.visible = false
	if game_state == "RUNNING" and is_instance_valid(state_label):
		state_label.text = "SPEED  %d KM/H" % int(scroll_speed * 3.6)
	if is_instance_valid(fps_label):
		var frame_rate := Engine.get_frames_per_second()
		var draw_calls := int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		var render_objects := int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
		var render_primitives := int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		fps_label.text = "FPS: %d | DC: %d | OBJ: %d | PRIM: %d" % [
			frame_rate,
			draw_calls,
			render_objects,
			render_primitives
		]

func _set_message(value: String, duration: float) -> void:
	message_text = value
	message_timer = duration
	if is_instance_valid(message_label):
		message_label.text = value
		message_label.visible = true

func _play_runner_sound(sound_name: String, intensity: float = 0.5) -> void:
	if is_instance_valid(skater):
		skater.call("_play_skate_sfx", sound_name, intensity)

func _press_left() -> void:
	_move_lane(-1)

func _press_right() -> void:
	_move_lane(1)
