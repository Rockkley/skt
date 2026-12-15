extends Node3D

const Level3D = preload("res://scripts/level_3d.gd")
const Skater3D = preload("res://scripts/skater_3d.gd")
const PlayerScene = preload("res://scenes/player/player.tscn")
const TrickJoystick = preload("res://scripts/trick_joystick.gd")
const MovementJoystick = preload("res://scripts/movement_joystick.gd")

const LEVELS := [
	{"name": "COASTLINE PLAZA", "subtitle": "Concrete park · oceanfront · bowls", "difficulty": "BEGINNER", "description": "An open seaside plaza with flowing transitions, mellow rails and long lines."},
	{"name": "CITY STREET", "subtitle": "Stair sets · ledges · technical lines", "difficulty": "INTERMEDIATE", "description": "A dense downtown spot built around stair sets, gaps, ledges and handrails."},
	{"name": "FREIGHT YARD", "subtitle": "Industrial ramps · containers · gaps", "difficulty": "ADVANCED", "description": "A raw industrial yard with loading docks, steel obstacles and long transfers."},
	{"name": "HILLSIDE RUN", "subtitle": "Downhill · banks · speed lines", "difficulty": "EXPERT", "description": "A fast hillside course with sweeping banks, barriers and high-speed transfers."}
]

var world_environment: WorldEnvironment
var sun: DirectionalLight3D
var level: Node3D
var skater: CharacterBody3D
var camera: Camera3D
var hud_layer: CanvasLayer
var menu_layer: CanvasLayer
var pause_layer: CanvasLayer
var game_paused := false
var score_label: Label
var trick_label: Label
var spot_label: Label
var speed_label: Label
var lap_label: Label
var active_level := 0
var score := 0
var lap := 1
var camera_shake := 0.0
var speed_meter: ColorRect
var combo_label: Label
var state_label: Label
var trick_joystick: Control
var movement_joystick: Control
var camera_follow_velocity := Vector3.ZERO
var camera_fov_velocity := 0.0
var session_time := 0.0
var menu_hero: TextureRect
var menu_hero_clock := 0.0
var menu_hero_frame := 0

func _ready() -> void:
	_build_lighting(0)
	_show_menu()

func _process(delta: float) -> void:
	if is_instance_valid(skater) and Input.is_action_just_pressed("pause"):
		_toggle_pause()
	session_time += delta
	if is_instance_valid(menu_hero):
		if is_instance_valid(camera) and not is_instance_valid(skater):
			var orbit_phase := session_time * 0.055
			camera.position = Vector3(27.0 + sin(orbit_phase) * 2.6, 18.0 + sin(orbit_phase * 0.7) * 0.45, 26.0 + cos(orbit_phase) * 2.6)
			camera.look_at(Vector3(0.0, 0.9, -50.0), Vector3.UP)
		menu_hero_clock += delta
		if menu_hero_clock >= 0.14:
			menu_hero_clock = fmod(menu_hero_clock, 0.14)
			menu_hero_frame = (menu_hero_frame + 1) % 8
			var animated_atlas := menu_hero.texture as AtlasTexture
			if animated_atlas != null:
				animated_atlas.region = Rect2(float(menu_hero_frame % 4) * 128.0, float(menu_hero_frame / 4) * 170.0, 128.0, 170.0)
				menu_hero.queue_redraw()
	if is_instance_valid(sun) and is_instance_valid(skater):
		# A slow golden-hour drift keeps the world from feeling like a frozen test scene.
		var daylight := sin(session_time * 0.0018)
		sun.rotation_degrees.x = -47.0 + daylight * 13.0
		sun.rotation_degrees.y = -32.0 + cos(session_time * 0.0011) * 7.0
		sun.light_energy = 0.94 + (daylight + 1.0) * 0.13
	if is_instance_valid(skater) and is_instance_valid(camera):
		var horizontal_velocity := Vector3(skater.velocity.x, 0.0, skater.velocity.z)
		var speed := horizontal_velocity.length()
		var speed_ratio := clampf(speed / Skater3D.MAX_SPEED, 0.0, 1.0)
		var steer: float = skater.steer_amount
		var airborne := not skater.is_on_floor()
		var travel_direction := horizontal_velocity.normalized()
		if speed < 0.35:
			travel_direction = -skater.global_transform.basis.z.normalized()
		var camera_behind := -travel_direction
		var camera_right := skater.global_transform.basis.x.normalized()
		# Keep the rider large and readable; speed adds only a small pull-back.
		var jump_height := maxf(0.0, skater.global_position.y)
		var camera_height := 1.92 + speed_ratio * 0.20 + minf(jump_height * 0.16, 0.42) + (0.12 if airborne else 0.0)
		var camera_distance := 3.25 + speed_ratio * 0.48 + minf(jump_height * 0.10, 0.24)
		var camera_side: float = -steer * (0.28 + speed_ratio * 0.22)
		var focus_point := skater.global_position + Vector3.UP * (1.05 + (0.12 if airborne else 0.0))
		var target_position := skater.global_position + camera_behind * camera_distance + camera_right * camera_side + Vector3.UP * camera_height
		# Keep the camera on the focus-to-camera ray when an obstacle blocks it.
		# Offsetting along the hit normal can cause large sideways jumps at edges.
		var camera_ray := target_position - focus_point
		var camera_ray_length := camera_ray.length()
		if camera_ray_length > 0.001:
			var camera_query := PhysicsRayQueryParameters3D.create(focus_point, target_position, 1)
			camera_query.exclude = [skater.get_rid()]
			var camera_hit := skater.get_world_3d().direct_space_state.intersect_ray(camera_query)
			if not camera_hit.is_empty():
				var hit_distance := focus_point.distance_to(camera_hit.position)
				var safe_distance := clampf(hit_distance - 0.20, 0.45, camera_ray_length)
				target_position = focus_point + camera_ray / camera_ray_length * safe_distance
		# Exact critically damped integration is stable across Android frame-time
		# spikes. Explicit Euler acceleration here can become unstable at low FPS,
		# launching the camera far away and leaving only the sky visible.
		var follow_frequency := lerpf(5.5, 7.5, speed_ratio)
		var follow_omega := TAU * follow_frequency
		var camera_displacement := camera.global_position - target_position
		var follow_decay := exp(-follow_omega * delta)
		var follow_temp := (camera_follow_velocity + camera_displacement * follow_omega) * delta
		camera.global_position = target_position + (camera_displacement + follow_temp) * follow_decay
		camera_follow_velocity = (camera_follow_velocity - follow_temp * follow_omega) * follow_decay
		var velocity_lookahead := horizontal_velocity * 0.035 + Vector3(0.0, clampf(skater.velocity.y * 0.025, -0.20, 0.28), 0.0)
		var look_target := skater.global_position + travel_direction * (0.48 + speed_ratio * 0.42) + velocity_lookahead + Vector3.UP * 1.02
		if camera_shake > 0.0:
			camera_shake = maxf(0.0, camera_shake - delta * 4.8)
			var shake_phase := Time.get_ticks_msec() * 0.055
			camera.global_position += Vector3(sin(shake_phase) * camera_shake * 0.085, absf(cos(shake_phase * 0.73)) * camera_shake * 0.045, 0.0)
			look_target.y += sin(shake_phase * 0.63) * camera_shake * 0.025
		camera.look_at(look_target, Vector3.UP)
		var desired_bank: float = -steer * deg_to_rad(2.8) * speed_ratio
		camera.rotation.z = lerpf(camera.rotation.z, desired_bank, 1.0 - exp(-5.5 * delta))
		var trick_intensity: float = 1.0 if skater.trick_active else 0.0
		var big_air_bonus := clampf(skater.air_time * 1.6, 0.0, 1.0) if airborne else 0.0
		var desired_fov := 66.0 + speed_ratio * 8.0 + big_air_bonus * 3.2 + trick_intensity * 2.8
		# Use the same stable critically damped step for FOV; avoid overshoot on
		# the first rendered frame after a shader/import stall.
		var fov_omega := 8.0
		var fov_displacement := camera.fov - desired_fov
		var fov_decay := exp(-fov_omega * delta)
		var fov_temp := (camera_fov_velocity + fov_displacement * fov_omega) * delta
		camera.fov = clampf(desired_fov + (fov_displacement + fov_temp) * fov_decay, 62.0, 80.0)
		camera_fov_velocity = (camera_fov_velocity - fov_temp * fov_omega) * fov_decay
		if is_instance_valid(speed_label):
			speed_label.text = "%02d KM/H" % int(speed * 3.6)
		if is_instance_valid(speed_meter):
			speed_meter.size.x = 176.0 * speed_ratio
			var meter_color := Color("56c6ad").lerp(Color("e8b16d"), clampf(speed_ratio * 1.2, 0.0, 1.0))
			if speed_ratio > 0.82:
				meter_color = meter_color.lerp(Color("e56b55"), (speed_ratio - 0.82) / 0.18)
			speed_meter.color = meter_color
		if is_instance_valid(state_label):
			var ride_state := "WIPEOUT"
			var ride_state_color := Color("e56b55")
			if not skater.bailed_state:
				if skater.grinding:
					ride_state = "GRIND"
					ride_state_color = Color("e8b16d")
				elif airborne and skater.trick_active:
					ride_state = "TRICK"
					ride_state_color = Color("f3d39f")
				elif airborne:
					ride_state = "AIR"
					ride_state_color = Color("e8b16d")
				elif Input.is_action_pressed("manual") or skater.manual_stick_active:
					ride_state = "MANUAL"
					ride_state_color = Color("e8b16d")
				elif skater.pushing_requested:
					ride_state = "PUSH"
					ride_state_color = Color("82cdbb")
				elif speed < 0.35:
					ride_state = "READY"
					ride_state_color = Color("82cdbb")
				else:
					ride_state = "RIDE"
					ride_state_color = Color("82cdbb")
			state_label.text = ride_state
			state_label.add_theme_color_override("font_color", ride_state_color)
		if is_instance_valid(trick_joystick) and trick_joystick.has_method("set_context"):
			trick_joystick.call("set_context", not airborne and not skater.grinding, speed > 0.35)

func _build_lighting(level_id: int) -> void:
	if is_instance_valid(world_environment):
		world_environment.queue_free()
	if is_instance_valid(sun):
		sun.queue_free()

	var sky_material := ProceduralSkyMaterial.new()
	var top_colors := [Color("36799b"), Color("26394e"), Color("52606a"), Color("586a87")]
	var horizon_colors := [Color("e8b88b"), Color("e28b64"), Color("d09b72"), Color("e0b39a")]
	sky_material.sky_top_color = top_colors[level_id]
	sky_material.sky_horizon_color = horizon_colors[level_id]
	sky_material.ground_bottom_color = Color("202a31")
	sky_material.ground_horizon_color = Color("59616a")
	sky_material.sun_angle_max = 18.0
	var sky := Sky.new()
	sky.sky_material = sky_material

	var environment := Environment.new()
	var use_forward_plus := str(RenderingServer.get_current_rendering_method()) == "forward_plus"
	# Desktop uses SDFGI, screen-space reflections and TAA; Android keeps the Mobile renderer.
	environment.sdfgi_enabled = use_forward_plus
	environment.ssr_enabled = use_forward_plus
	environment.ssao_enabled = use_forward_plus
	if use_forward_plus:
		environment.sdfgi_energy = 1.08
		environment.ssr_max_steps = 96
	get_viewport().use_taa = use_forward_plus
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.88
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.tonemap_exposure = 1.02
	environment.glow_enabled = true
	environment.glow_intensity = 0.36
	environment.glow_strength = 0.62
	environment.glow_bloom = 0.08
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_DEPTH
	environment.fog_light_color = Color("9eacb3")
	environment.fog_depth_begin = 68.0
	environment.fog_depth_end = 220.0
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.12
	environment.adjustment_saturation = 1.16
	world_environment = WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_color = [Color("ffe2c0"), Color("ffd2aa"), Color("d6dce5"), Color("ffe0b8")][level_id]
	sun.light_energy = 1.15 if level_id != 1 else 0.68
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 56.0
	sun.shadow_bias = 0.038
	sun.shadow_normal_bias = 0.95
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	add_child(sun)

func _clear_game_nodes() -> void:
	for node in [level, skater, camera, hud_layer, menu_layer, pause_layer]:
		if is_instance_valid(node):
			node.queue_free()
	level = null
	skater = null
	camera = null
	camera_follow_velocity = Vector3.ZERO
	camera_fov_velocity = 0.0
	trick_joystick = null
	movement_joystick = null
	hud_layer = null
	menu_layer = null
	pause_layer = null
	game_paused = false
	get_tree().paused = false

func _show_menu() -> void:
	get_tree().paused = false
	game_paused = false
	_clear_game_nodes()
	_build_lighting(active_level)

	# Render the selected skate spot as a live 3D diorama behind the menu.
	# This replaces the previous empty dark panel with an actual view of the game.
	level = Level3D.new()
	level.name = "MenuPreviewLevel"
	level.configure(active_level)
	add_child(level)
	camera = Camera3D.new()
	camera.name = "MenuPreviewCamera"
	camera.fov = 54.0
	camera.near = 0.05
	camera.far = 280.0
	camera.position = Vector3(27.0, 18.0, 26.0)
	add_child(camera)
	camera.look_at(Vector3(0.0, 0.9, -50.0), Vector3.UP)
	camera.current = true

	menu_layer = CanvasLayer.new()
	menu_layer.layer = 20
	menu_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_layer.add_child(root)

	# Cinematic tint and edge vignette keep the 3D scene readable beneath UI.
	var tint := ColorRect.new()
	tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tint.color = Color(0.025, 0.018, 0.045, 0.48)
	root.add_child(tint)
	var left_shade := ColorRect.new()
	left_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left_shade.anchor_right = 0.43
	left_shade.anchor_bottom = 1.0
	left_shade.color = Color(0.012, 0.010, 0.026, 0.72)
	root.add_child(left_shade)
	var top_line := ColorRect.new()
	top_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_line.position = Vector2(0.0, 92.0)
	top_line.anchor_right = 1.0
	top_line.offset_bottom = 1.0
	top_line.color = Color(0.94, 0.78, 0.82, 0.42)
	root.add_child(top_line)

	# Brand block.
	var crown := Label.new()
	crown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crown.position = Vector2(54, 28)
	crown.size = Vector2(460, 26)
	crown.text = "♛"
	crown.add_theme_font_size_override("font_size", 28)
	crown.add_theme_color_override("font_color", Color("ffc76d"))
	root.add_child(crown)
	var title := Label.new()
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.position = Vector2(48, 47)
	title.size = Vector2(540, 148)
	title.text = "NEON\nPUSH"
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_color_override("font_color", Color("fff2ed"))
	title.add_theme_color_override("font_shadow_color", Color(0.98, 0.08, 0.34, 0.9))
	title.add_theme_constant_override("shadow_offset_x", 5)
	title.add_theme_constant_override("shadow_offset_y", 6)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle.position = Vector2(62, 190)
	subtitle.size = Vector2(430, 32)
	subtitle.text = "SKATE ARCADE  /  STREET CULTURE"
	subtitle.add_theme_font_size_override("font_size", 16)
	subtitle.add_theme_color_override("font_color", Color("ffc3d5"))
	root.add_child(subtitle)

	# Use the supplied illustrated skater atlas as the menu hero artwork.
	var hero_frame := AtlasTexture.new()
	hero_frame.atlas = load("res://assets/skater_atlas.svg") as Texture2D
	hero_frame.region = Rect2(0.0, 0.0, 128.0, 170.0)
	menu_hero = TextureRect.new()
	menu_hero.name = "AnimatedSkaterArtwork"
	menu_hero.position = Vector2(28.0, 248.0)
	menu_hero.size = Vector2(590.0, 590.0)
	menu_hero.texture = hero_frame
	menu_hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	menu_hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	menu_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(menu_hero)

	var tagline := Label.new()
	tagline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tagline.position = Vector2(54.0, 805.0)
	tagline.size = Vector2(500.0, 34.0)
	tagline.text = "BUILD SPEED.  POP HIGHER.  OWN THE SPOT."
	tagline.add_theme_font_size_override("font_size", 15)
	tagline.add_theme_color_override("font_color", Color("f5d7c9"))
	root.add_child(tagline)
	var score_caption := Label.new()
	score_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_caption.position = Vector2(54.0, 850.0)
	score_caption.size = Vector2(240.0, 24.0)
	score_caption.text = "PERSONAL BEST"
	score_caption.add_theme_font_size_override("font_size", 12)
	score_caption.add_theme_color_override("font_color", Color("c3a9b8"))
	root.add_child(score_caption)
	var score_value := Label.new()
	score_value.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_value.position = Vector2(54.0, 868.0)
	score_value.size = Vector2(260.0, 32.0)
	score_value.text = "%07d" % score
	score_value.add_theme_font_size_override("font_size", 25)
	score_value.add_theme_color_override("font_color", Color("fff1e9"))
	root.add_child(score_value)

	# Navigation strip.
	var nav_items := ["PLAY", "SKATER", "TRICKS", "PROGRESS", "OPTIONS"]
	var nav_x := 625.0
	for nav_name in nav_items:
		var nav := Button.new()
		nav.text = nav_name
		nav.position = Vector2(nav_x, 25.0)
		nav.size = Vector2(142.0, 48.0)
		nav.focus_mode = Control.FOCUS_NONE
		nav.add_theme_font_size_override("font_size", 17)
		nav.add_theme_color_override("font_color", Color("fff1f2") if nav_name == "PLAY" else Color("d6cbd8"))
		var nav_style := StyleBoxFlat.new()
		nav_style.bg_color = Color(0.88, 0.10, 0.36, 0.90) if nav_name == "PLAY" else Color(0.06, 0.05, 0.10, 0.38)
		nav_style.set_corner_radius_all(8)
		nav.add_theme_stylebox_override("normal", nav_style)
		nav.add_theme_stylebox_override("hover", nav_style)
		nav.add_theme_stylebox_override("pressed", nav_style)
		if nav_name != "PLAY":
			nav.disabled = true
		root.add_child(nav)
		nav_x += 151.0

	var section := Label.new()
	section.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.position = Vector2(668.0, 112.0)
	section.size = Vector2(720.0, 48.0)
	section.text = "SELECT YOUR SPOT"
	section.add_theme_font_size_override("font_size", 30)
	section.add_theme_color_override("font_color", Color("fff0e9"))
	root.add_child(section)
	var section_subtitle := Label.new()
	section_subtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section_subtitle.position = Vector2(670.0, 151.0)
	section_subtitle.size = Vector2(740.0, 28.0)
	section_subtitle.text = "FOUR LOCATIONS  /  TWENTY SKATE LINES  /  NO LIMITS"
	section_subtitle.add_theme_font_size_override("font_size", 12)
	section_subtitle.add_theme_color_override("font_color", Color("d8c5d4"))
	root.add_child(section_subtitle)

	for i in range(LEVELS.size()):
		_build_menu_level_card(root, i, Vector2(670.0, 198.0 + float(i) * 145.0), Vector2(850.0, 126.0))

	var play_button := Button.new()
	play_button.mouse_filter = Control.MOUSE_FILTER_STOP
	play_button.process_mode = Node.PROCESS_MODE_ALWAYS
	play_button.position = Vector2(1240.0, 806.0)
	play_button.size = Vector2(286.0, 78.0)
	play_button.text = "▶   DROP IN"
	play_button.focus_mode = Control.FOCUS_NONE
	play_button.add_theme_font_size_override("font_size", 27)
	play_button.add_theme_color_override("font_color", Color("fff7f3"))
	var play_style := StyleBoxFlat.new()
	play_style.bg_color = Color("ed2b70")
	play_style.border_color = Color("ffc0d7")
	play_style.set_border_width_all(2)
	play_style.set_corner_radius_all(14)
	play_button.add_theme_stylebox_override("normal", play_style)
	var play_hover := play_style.duplicate()
	play_hover.bg_color = Color("ff4d8b")
	play_button.add_theme_stylebox_override("hover", play_hover)
	play_button.add_theme_stylebox_override("pressed", play_style)
	play_button.pressed.connect(_start_level.bind(active_level))
	root.add_child(play_button)

func _build_menu_level_card(root: Control, index: int, position_value: Vector2, size_value: Vector2) -> void:
	var data: Dictionary = LEVELS[index]
	var selected := index == active_level
	var card := PanelContainer.new()
	card.name = "MenuLevelCard_%02d" % index
	card.position = position_value
	card.size = size_value
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.035, 0.075, 0.80)
	panel_style.border_color = Color("ff5b9a") if selected else Color(0.78, 0.76, 0.84, 0.62)
	panel_style.set_border_width_all(3 if selected else 1)
	panel_style.set_corner_radius_all(13)
	card.add_theme_stylebox_override("panel", panel_style)
	root.add_child(card)

	var accent_bar := ColorRect.new()
	accent_bar.position = Vector2(0.0, 0.0)
	accent_bar.size = Vector2(7.0, size_value.y)
	accent_bar.color = Color("ff4e91") if selected else Color("8e879e")
	card.add_child(accent_bar)

	var title := Label.new()
	title.position = Vector2(25.0, 13.0)
	title.size = Vector2(590.0, 34.0)
	title.text = str(data.name)
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("fff0ed"))
	card.add_child(title)
	var subtitle := Label.new()
	subtitle.position = Vector2(26.0, 48.0)
	subtitle.size = Vector2(660.0, 26.0)
	subtitle.text = str(data.subtitle)
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color("e0cad6"))
	card.add_child(subtitle)
	var difficulty := Label.new()
	difficulty.position = Vector2(26.0, 82.0)
	difficulty.size = Vector2(400.0, 24.0)
	difficulty.text = "%s  /  %s" % [str(data.difficulty), str(data.description)]
	difficulty.add_theme_font_size_override("font_size", 12)
	difficulty.add_theme_color_override("font_color", Color("c9b9ca"))
	card.add_child(difficulty)

	var badge := Label.new()
	badge.position = Vector2(size_value.x - 148.0, 43.0)
	badge.size = Vector2(116.0, 36.0)
	badge.text = "✦ SELECTED" if selected else "VIEW SPOT"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 12)
	badge.add_theme_color_override("font_color", Color("ffc1d6") if selected else Color("ded4e0"))
	card.add_child(badge)

	var hit := Button.new()
	hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.process_mode = Node.PROCESS_MODE_ALWAYS
	hit.flat = true
	hit.focus_mode = Control.FOCUS_NONE
	hit.pressed.connect(_select_menu_level.bind(index))
	card.add_child(hit)

func _select_menu_level(index: int) -> void:
	active_level = clampi(index, 0, LEVELS.size() - 1)
	_show_menu()

func _start_level(level_id: int) -> void:
	get_tree().paused = false
	game_paused = false
	active_level = clampi(level_id, 0, LEVELS.size() - 1)
	score = 0
	lap = 1
	_clear_game_nodes()
	_build_lighting(active_level)

	level = Level3D.new()
	level.name = "Level"
	level.configure(active_level)
	add_child(level)

	skater = PlayerScene.instantiate() as CharacterBody3D
	skater.name = "Skater"
	skater.position = Vector3(0.0, 0.0, 7.0)
	add_child(skater)
	skater.apply_floor_snap()
	skater.score_changed.connect(_on_score_changed)
	skater.message_changed.connect(_on_message_changed)
	skater.bailed.connect(_on_bail)
	skater.landed.connect(_on_landing)
	skater.popped.connect(_on_pop)
	skater.lap_completed.connect(_on_lap_completed)
	skater.set_level(level)

	camera = Camera3D.new()
	camera.fov = 67.0
	camera.near = 0.04
	camera.far = 260.0
	add_child(camera)
	# Initialize the camera in world space only after it has entered the tree.
	# This avoids a one-frame transform mismatch on devices with delayed frames.
	camera.global_position = skater.global_position + Vector3(0.0, 1.92, 3.25)
	camera.look_at(skater.global_position + Vector3(0.0, 1.02, -0.48), Vector3.UP)
	camera.current = true
	camera_follow_velocity = Vector3.ZERO
	camera_fov_velocity = 0.0
	print("CAMERA_START position=", camera.global_position, " focus=", skater.global_position + Vector3(0.0, 1.02, -0.48))

	_build_hud()
	_on_message_changed("LEFT STICK: TURN / ACCELERATE / BRAKE   ·   RIGHT: POP / TRICKS / MANUAL / GRIND")

func _toggle_pause() -> void:
	if not is_instance_valid(skater):
		return
	if game_paused:
		_resume_game()
		return
	game_paused = true
	pause_layer = CanvasLayer.new()
	pause_layer.name = "Pause Overlay"
	pause_layer.layer = 40
	pause_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(pause_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_layer.add_child(root)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.008, 0.014, 0.02, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-210, -180)
	panel.size = Vector2(420, 360)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.055, 0.072, 0.98)
	panel_style.border_color = Color("c59b6c")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	panel.add_theme_stylebox_override("panel", panel_style)
	root.add_child(panel)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation", 14)
	stack.add_theme_constant_override("margin_left", 24)
	stack.add_theme_constant_override("margin_right", 24)
	stack.add_theme_constant_override("margin_top", 22)
	stack.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(stack)
	var title := Label.new()
	title.text = "SESSION PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("f0d3a9"))
	stack.add_child(title)
	_add_pause_option(stack, "RESUME SESSION", _resume_game)
	_add_pause_option(stack, "RESTART SPOT", func(): _start_level(active_level))
	_add_pause_option(stack, "CHANGE SPOT", _show_menu)
	get_tree().paused = true

func _add_pause_option(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 58)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color("f2eee6"))
	button.pressed.connect(callback)
	parent.add_child(button)

func _resume_game() -> void:
	get_tree().paused = false
	game_paused = false
	if is_instance_valid(pause_layer):
		pause_layer.queue_free()
	pause_layer = null

func _build_hud() -> void:
	hud_layer = CanvasLayer.new()
	hud_layer.layer = 10
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_panel.position = Vector2(20, 50)
	top_panel.size = Vector2(340, 102)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.04, 0.05, 0.78)
	style.set_corner_radius_all(8)
	top_panel.add_theme_stylebox_override("panel", style)
	root.add_child(top_panel)
	var top := VBoxContainer.new()
	top.add_theme_constant_override("separation", 2)
	top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top.add_theme_constant_override("margin_left", 14)
	top.add_theme_constant_override("margin_top", 9)
	top.add_theme_constant_override("margin_right", 14)
	top.add_theme_constant_override("margin_bottom", 9)
	top_panel.add_child(top)

	spot_label = Label.new()
	spot_label.text = LEVELS[active_level].name
	spot_label.add_theme_font_size_override("font_size", 17)
	spot_label.add_theme_color_override("font_color", Color("e9b87f"))
	top.add_child(spot_label)
	score_label = Label.new()
	score_label.text = "SCORE  000000"
	score_label.add_theme_font_size_override("font_size", 20)
	score_label.add_theme_color_override("font_color", Color("f2eee6"))
	top.add_child(score_label)
	lap_label = Label.new()
	lap_label.text = "RUN  01"
	lap_label.add_theme_font_size_override("font_size", 13)
	lap_label.add_theme_color_override("font_color", Color("a7babe"))
	top.add_child(lap_label)

	speed_label = Label.new()
	speed_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_label.position = Vector2(20, 164)
	speed_label.size = Vector2(190, 38)
	speed_label.add_theme_font_size_override("font_size", 22)
	speed_label.add_theme_color_override("font_color", Color("f2eee6"))
	root.add_child(speed_label)

	var speed_meter_bg := ColorRect.new()
	speed_meter_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_meter_bg.position = Vector2(20, 204)
	speed_meter_bg.size = Vector2(176, 7)
	speed_meter_bg.color = Color(0.06, 0.09, 0.10, 0.72)
	root.add_child(speed_meter_bg)
	speed_meter = ColorRect.new()
	speed_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	speed_meter.position = Vector2(20, 204)
	speed_meter.size = Vector2.ZERO
	speed_meter.color = Color("e8b16d")
	root.add_child(speed_meter)

	var session_hint := Label.new()
	session_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	session_hint.position = Vector2(20, 214)
	session_hint.size = Vector2(290, 24)
	session_hint.text = "CARVE  ·  POP  ·  COMBO"
	session_hint.add_theme_font_size_override("font_size", 12)
	session_hint.add_theme_color_override("font_color", Color("b6c5c4"))
	root.add_child(session_hint)

	combo_label = Label.new()
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	combo_label.position = Vector2(20, 238)
	combo_label.size = Vector2(220, 24)
	combo_label.text = "COMBO  x1.0"
	combo_label.add_theme_font_size_override("font_size", 13)
	combo_label.add_theme_color_override("font_color", Color("e8b16d"))
	root.add_child(combo_label)

	state_label = Label.new()
	state_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	state_label.anchor_left = 1.0
	state_label.anchor_right = 1.0
	state_label.position = Vector2(-218, 112)
	state_label.size = Vector2(110, 22)
	state_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	state_label.text = "RIDE"
	state_label.add_theme_font_size_override("font_size", 13)
	state_label.add_theme_color_override("font_color", Color("82cdbb"))
	root.add_child(state_label)

	trick_label = Label.new()
	trick_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trick_label.anchor_left = 0.28
	trick_label.anchor_right = 0.72
	trick_label.anchor_top = 0.09
	trick_label.anchor_bottom = 0.22
	trick_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trick_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	trick_label.add_theme_font_size_override("font_size", 27)
	trick_label.add_theme_color_override("font_color", Color("f6d5a4"))
	root.add_child(trick_label)

	var pause_button := Button.new()
	pause_button.name = "PauseButton"
	pause_button.text = "Ⅱ"
	pause_button.anchor_left = 1.0
	pause_button.anchor_right = 1.0
	pause_button.offset_left = -306.0
	pause_button.offset_right = -164.0
	pause_button.offset_top = 22.0
	pause_button.offset_bottom = 96.0
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.mouse_filter = Control.MOUSE_FILTER_STOP
	pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	pause_button.z_index = 100
	pause_button.add_theme_font_size_override("font_size", 24)
	pause_button.pressed.connect(_toggle_pause)
	root.add_child(pause_button)

	var menu_button := Button.new()
	menu_button.name = "MenuButton"
	menu_button.text = "MENU"
	menu_button.anchor_left = 1.0
	menu_button.anchor_right = 1.0
	menu_button.offset_left = -150.0
	menu_button.offset_right = -14.0
	menu_button.offset_top = 22.0
	menu_button.offset_bottom = 96.0
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.mouse_filter = Control.MOUSE_FILTER_STOP
	menu_button.process_mode = Node.PROCESS_MODE_ALWAYS
	menu_button.z_index = 100
	menu_button.add_theme_font_size_override("font_size", 16)
	menu_button.pressed.connect(_show_menu)
	root.add_child(menu_button)

	# Two large multitouch sticks: left owns motion; right owns skate actions.
	movement_joystick = MovementJoystick.new()
	movement_joystick.name = "MovementJoystick"
	movement_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	movement_joystick.process_mode = Node.PROCESS_MODE_ALWAYS
	movement_joystick.anchor_left = 0.0
	movement_joystick.anchor_right = 0.0
	movement_joystick.anchor_top = 1.0
	movement_joystick.anchor_bottom = 1.0
	movement_joystick.offset_left = 24.0
	movement_joystick.offset_top = -304.0
	movement_joystick.offset_right = 304.0
	movement_joystick.offset_bottom = -24.0
	movement_joystick.connect("axis_changed", Callable(self, "_on_movement_joystick_axis_changed"))
	root.add_child(movement_joystick)

	trick_joystick = TrickJoystick.new()
	trick_joystick.name = "TrickJoystick"
	trick_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	trick_joystick.process_mode = Node.PROCESS_MODE_ALWAYS
	trick_joystick.anchor_left = 1.0
	trick_joystick.anchor_right = 1.0
	trick_joystick.anchor_top = 1.0
	trick_joystick.anchor_bottom = 1.0
	trick_joystick.offset_left = -304.0
	trick_joystick.offset_top = -304.0
	trick_joystick.offset_right = -24.0
	trick_joystick.offset_bottom = -24.0
	trick_joystick.connect("axis_changed", Callable(self, "_on_joystick_axis_changed"))
	trick_joystick.connect("flicked", Callable(self, "_on_joystick_flicked"))
	root.add_child(trick_joystick)

	var stick_hint := Label.new()
	stick_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stick_hint.anchor_left = 0.35
	stick_hint.anchor_right = 0.65
	stick_hint.anchor_top = 1.0
	stick_hint.anchor_bottom = 1.0
	stick_hint.offset_left = -150.0
	stick_hint.offset_top = -42.0
	stick_hint.offset_right = 150.0
	stick_hint.offset_bottom = -18.0
	stick_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stick_hint.text = "LEFT: RIDE   ·   RIGHT: POP / TRICKS"
	stick_hint.add_theme_font_size_override("font_size", 11)
	stick_hint.add_theme_color_override("font_color", Color("d4d8d1"))
	root.add_child(stick_hint)

func _on_movement_joystick_axis_changed(value: Vector2) -> void:
	if is_instance_valid(skater) and skater.has_method("set_movement_input"):
		skater.call("set_movement_input", value)

func _on_joystick_axis_changed(value: Vector2) -> void:
	if is_instance_valid(skater) and skater.has_method("set_trick_stick_input"):
		skater.call("set_trick_stick_input", value)
	if not is_instance_valid(trick_joystick) or not is_instance_valid(skater):
		return
	var preview := ""
	if skater.is_on_floor():
		if absf(value.x) < 0.24 and value.y < -0.35:
			preview = "OLLIE"
		elif absf(value.x) < 0.24 and value.y > 0.35:
			preview = "NOLLIE"
		elif absf(value.x) >= 0.24:
			preview = "MANUAL" if value.x < 0.0 else "GRIND"
	else:
		var trick: Dictionary = skater.call("_resolve_air_trick", value)
		preview = str(trick.get("name", "")) if not trick.is_empty() else ""
	if trick_joystick.has_method("set_preview"):
		trick_joystick.call("set_preview", preview)

func _on_joystick_flicked(direction: Vector2) -> void:
	if is_instance_valid(skater) and skater.has_method("handle_joystick_flick"):
		skater.call("handle_joystick_flick", direction)
		Input.vibrate_handheld(18, 0.18)
	if is_instance_valid(trick_joystick) and is_instance_valid(skater) and trick_joystick.has_method("set_preview"):
		if not skater.is_on_floor():
			var trick: Dictionary = skater.call("_resolve_air_trick", direction)
			trick_joystick.call("set_preview", str(trick.get("name", "")))
		else:
			var grind_preview := str(skater.call("get_grind_preview", direction))
			if not grind_preview.is_empty():
				trick_joystick.call("set_preview", grind_preview)

func _on_score_changed(total: int, trick: String, points: int) -> void:
	score = total
	if is_instance_valid(score_label):
		score_label.text = "SCORE  %06d" % score
	if is_instance_valid(trick_label):
		trick_label.text = "%s   +%d" % [trick, points] if points > 0 else trick
		trick_label.pivot_offset = trick_label.size * 0.5
		trick_label.scale = Vector2.ONE * 1.12
		var pulse := create_tween()
		pulse.tween_property(trick_label, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_instance_valid(combo_label) and is_instance_valid(skater):
		combo_label.text = "COMBO  x%.1f" % float(skater.combo_multiplier)

func _on_message_changed(message: String) -> void:
	if is_instance_valid(trick_label):
		trick_label.text = message

func _on_bail() -> void:
	camera_shake = 1.0
	Input.vibrate_handheld(95, 0.72)

func _on_pop(nollie: bool) -> void:
	camera_shake = maxf(camera_shake, 0.18)
	Input.vibrate_handheld(22 if nollie else 18, 0.22)

func _on_landing(impact: float) -> void:
	camera_shake = maxf(camera_shake, clampf(impact / 25.0, 0.12, 0.52))
	Input.vibrate_handheld(int(clampf(impact * 4.0, 22.0, 72.0)), clampf(impact / 22.0, 0.16, 0.58))

func _on_lap_completed(total_score: int, run_number: int) -> void:
	lap = run_number
	if is_instance_valid(lap_label):
		lap_label.text = "RUN  %02d" % lap
	_on_message_changed("LINE COMPLETE  ·  %06d POINTS" % total_score)
