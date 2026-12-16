extends Node3D

const ParkBuilderScript = preload("res://scripts/park_builder.gd")
const SkaterScript = preload("res://scripts/skater.gd")
const GameUIScript = preload("res://scripts/game_ui.gd")

var camera: Camera3D
var environment_node: WorldEnvironment
var park_builder
var park_root: Node3D
var skater
var game_ui
var active_venue := 0
var mobile_controls: Dictionary = {
	"push": false,
	"brake": false,
	"left": false,
	"right": false,
	"manual": false,
	"nose_manual": false
}
var camera_velocity := Vector3.ZERO
var camera_target_offset := Vector3(0.0, 4.35, 8.4)
var game_active := false

func _ready() -> void:
	name = "NEON PUSH REBUILT"
	_setup_environment()
	_setup_camera()
	_build_menu_park()
	game_ui = GameUIScript.new()
	game_ui.name = "Game UI"
	add_child(game_ui)
	game_ui.connect("control_changed", Callable(self, "_on_control_changed"))
	game_ui.connect("action_requested", Callable(self, "_on_action_requested"))
	game_ui.connect("venue_started", Callable(self, "_start_venue"))
	game_ui.connect("pause_changed", Callable(self, "_on_pause_changed"))
	game_ui.connect("restart_requested", Callable(self, "_restart_spot"))
	game_ui.connect("menu_requested", Callable(self, "_return_to_menu"))

func _setup_environment() -> void:
	environment_node = WorldEnvironment.new()
	environment_node.name = "Custom atmospheric sky"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#1d344b")
	sky_material.sky_horizon_color = Color("#d38b75")
	sky_material.ground_bottom_color = Color("#202a34")
	sky_material.ground_horizon_color = Color("#59656a")
	sky_material.sun_angle_max = 18.0
	sky_material.sun_curve = 0.12
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#98aab6")
	environment.ambient_light_energy = 0.62
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.glow_enabled = true
	environment.glow_intensity = 0.38
	environment.glow_strength = 0.78
	environment_node.environment = environment
	add_child(environment_node)
	var sun := DirectionalLight3D.new()
	sun.name = "Late afternoon key light"
	sun.rotation_degrees = Vector3(-47.0, -28.0, 0.0)
	sun.light_color = Color("#ffe2bd")
	sun.light_energy = 1.38
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 64.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Cool sky fill"
	fill.rotation_degrees = Vector3(-24.0, 148.0, 0.0)
	fill.light_color = Color("#86b4d0")
	fill.light_energy = 0.32
	fill.shadow_enabled = false
	add_child(fill)

func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "Chase camera"
	camera.fov = 68.0
	camera.near = 0.08
	camera.far = 260.0
	camera.current = true
	add_child(camera)
	camera.global_position = Vector3(20.0, 16.0, 27.0)
	camera.look_at(Vector3(0.0, 0.0, -47.0), Vector3.UP)

func _build_menu_park() -> void:
	park_builder = ParkBuilderScript.new()
	park_root = park_builder.call("build", self, active_venue) as Node3D
	camera.global_position = Vector3(20.0, 16.0, 27.0)
	camera.look_at(Vector3(0.0, 0.0, -47.0), Vector3.UP)

func _start_venue(venue_id: int) -> void:
	active_venue = clampi(venue_id, 0, 4)
	get_tree().paused = false
	if is_instance_valid(skater):
		remove_child(skater)
		skater.queue_free()
		skater = null
	if is_instance_valid(park_root):
		remove_child(park_root)
		park_root.queue_free()
	park_builder = ParkBuilderScript.new()
	park_root = park_builder.build(self, active_venue)
	skater = SkaterScript.new()
	skater.name = "Skater"
	add_child(skater)
	skater.global_position = Vector3(0.0, 0.10, 8.0)
	skater.connect("score_changed", Callable(self, "_on_score_changed"))
	skater.connect("state_changed", Callable(self, "_on_state_changed"))
	skater.connect("bailed", Callable(self, "_on_bailed"))
	game_active = true
	mobile_controls = {"push": false, "brake": false, "left": false, "right": false, "manual": false}
	game_ui.call("show_game", active_venue)
	game_ui.call("set_score", 0)
	game_ui.call("set_message", "BUILD SPEED  /  FIND YOUR LINE")
	camera.global_position = skater.global_position + Vector3(0.0, 4.3, 8.5)
	camera.look_at(skater.global_position + Vector3(0.0, 1.2, -4.0), Vector3.UP)
	camera_velocity = Vector3.ZERO

func _process(delta: float) -> void:
	if not game_active or not is_instance_valid(skater):
		return
	_apply_keyboard_controls()
	var desired_offset: Vector3 = skater.global_transform.basis * camera_target_offset
	var desired_position: Vector3 = skater.global_position + desired_offset
	var look_direction: Vector3 = -skater.global_transform.basis.z
	var target: Vector3 = skater.global_position + Vector3.UP * 1.08 + look_direction * 3.8
	var camera_query := PhysicsRayQueryParameters3D.create(target, desired_position)
	camera_query.collision_mask = 1
	camera_query.exclude = [skater.get_rid()]
	var camera_hit := get_world_3d().direct_space_state.intersect_ray(camera_query)
	if not camera_hit.is_empty():
		desired_position = camera_hit.position + camera_hit.normal * 0.38
	var blend := 1.0 - exp(-5.0 * delta)
	camera.global_position = camera.global_position.lerp(desired_position, blend)
	camera.look_at(target, Vector3.UP)
	var speed_ratio := clampf(absf(float(skater.get("longitudinal_speed"))) / 13.2, 0.0, 1.0)
	camera.fov = lerpf(camera.fov, 68.0 + speed_ratio * 7.0, blend)
	game_ui.call("set_speed", absf(float(skater.get("longitudinal_speed"))))

func _apply_keyboard_controls() -> void:
	if not is_instance_valid(skater):
		return
	var keys := {
		"push": Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP),
		"brake": Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN),
		"left": Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT),
		"right": Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT),
		"manual": Input.is_key_pressed(KEY_M),
		"nose_manual": Input.is_key_pressed(KEY_N)
	}
	for action in keys:
		skater.call("set_control", action, bool(mobile_controls.get(action, false)) or bool(keys[action]))

func _on_control_changed(action: String, pressed: bool) -> void:
	mobile_controls[action] = pressed
	if is_instance_valid(skater):
		skater.call("set_control", action, pressed)

func _on_action_requested(action: String) -> void:
	if not is_instance_valid(skater):
		return
	skater.call("request_action", action)

func _on_score_changed(total: int, label: String, points: int) -> void:
	game_ui.call("set_score", total, label, points)

func _on_state_changed(label: String) -> void:
	game_ui.call("set_message", label)

func _on_bailed() -> void:
	game_ui.call("set_message", "WIPEOUT  /  BACK ON THE BOARD")

func _on_pause_changed(paused: bool) -> void:
	get_tree().paused = paused

func _restart_spot() -> void:
	if is_instance_valid(skater):
		skater.call("_respawn")

func _return_to_menu() -> void:
	get_tree().paused = false
	game_active = false
	if is_instance_valid(skater):
		remove_child(skater)
		skater.queue_free()
		skater = null
	if is_instance_valid(park_root):
		remove_child(park_root)
		park_root.queue_free()
	active_venue = 0
	_build_menu_park()
	game_ui.call("show_menu")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE and game_active:
			game_ui.call("_toggle_pause")
