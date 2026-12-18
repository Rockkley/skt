extends CharacterBody3D

const TrickSystemScript = preload("res://scripts/trick_system.gd")
const TrickConfig = preload("res://resources/trick_config.tres")
const RagdollManagerScript = preload("res://scripts/ragdoll_manager.gd")
const AudioManagerScript = preload("res://scripts/audio_manager.gd")

signal score_changed(total: int, trick: String, points: int)
signal message_changed(message: String)
signal bailed
signal landed(impact: float)
signal popped(nollie: bool)
signal lap_completed(total_score: int, run_number: int)

const GRAVITY := 22.0
const MAX_SPEED := 11.5
const OLLIE_IMPULSE := 6.48
const SKATE_STANCE_YAW := 0.488692
const RUNNER_OLLIE_TAIL_PIVOT_Z := 0.29
const RECOVERY_SOURCE_TO_TARGET := {
	"pelvis": "hips",
	"spine01": "spine",
	"spine02": "spine1",
	"spine03": "spine2",
	"neck01": "neck",
	"head": "head",
	"claviclel": "leftshoulder",
	"upperarml": "leftarm",
	"lowerarml": "leftforearm",
	"handl": "lefthand",
	"thighl": "leftupleg",
	"calfl": "leftleg",
	"footl": "leftfoot",
	"balll": "lefttoebase",
	"clavicler": "rightshoulder",
	"upperarmr": "rightarm",
	"lowerarmr": "rightforearm",
	"handr": "righthand",
	"thighr": "rightupleg",
	"calfr": "rightleg",
	"footr": "rightfoot",
	"ballr": "righttoebase"
}

var level: Node3D
var board: Node3D
var skater_visual: Node3D
var hero_skeleton: Skeleton3D
var hero_bones: Dictionary = {}
var using_imported_hero := false
# Kenney's licensed skate rig provides authored skate/drive/air/grab/stand clips.
# It remains hidden and drives the higher-detail production mesh through a
# rest-space retarget bridge; the low-poly source mesh is never rendered.
var authored_animation_root: Node3D
var authored_animation_skeleton: Skeleton3D
var authored_animation_player: AnimationPlayer
var authored_animation_ready := false
var authored_animation_name := ""
var recovery_animation_root: Node3D
var recovery_animation_player: AnimationPlayer
var recovery_source_nodes: Dictionary = {}
var recovery_source_local_rests: Dictionary = {}
var recovery_source_parent_rests: Dictionary = {}
var recovery_animation_ready := false
var recovery_active := false
var recovery_clock := 0.0
var recovery_duration := 1.5
const RECOVERY_ANIMATION_NAME := "Move_get_up_from_the_ground"
var torso: Node3D
var head: Node3D
var left_arm: Node3D
var right_arm: Node3D
var left_leg: Node3D
var right_leg: Node3D
var camera_target: Node3D
var player_collision: CollisionShape3D
var longitudinal_speed := 0.0
var heading_yaw := 0.0
var skater_visual_home_transform := Transform3D.IDENTITY
var ragdoll_simulator: PhysicalBoneSimulator3D
var ragdoll_physical_bones: Array[PhysicalBone3D] = []
var score := 0
var combo_points := 0
var combo_names: Array[String] = []
var air_time := 0.0
var air_duration_estimate := 0.68
var trick_clock := 0.0
var trick_duration := 0.72
var trick_active := false
var trick_name := ""
var trick_flip := 0.0
var trick_shove := 0.0
var trick_spin := 0.0
var movement_input := Vector2.ZERO
var trick_stick_input := Vector2.ZERO
var manual_stick_active := false
var pushing_requested := false
# Runner-only pose overlays; the legacy free-skate controller remains separate.
var runner_mode_active := false
var runner_grounded := true
var runner_crouch := 0.0
var runner_push_amount := 0.0
var runner_push_side := 1.0
var runner_trick_catch_locked := false
var throttle_input := 0.0
var brake_input := 0.0
var acceleration_state := 0.0
var queued_jump_type := ""
var queued_air_trick: Dictionary = {}
var pop_is_nollie := false
var pop_clock := 0.0
var manual_clock := 0.0
var grind_clock := 0.0
var grinding := false
var current_rail: Dictionary = {}
var bailed_state := false
var bail_clock := 0.0
var ragdoll_instance: Node3D
var ragdoll_ready := false
var trick_system: Resource
var audio_manager: Node
var current_grind_style := "50-50 GRIND"
var run_number := 1
var finish_z := -124.0
var landing_shake := 0.0
var base_board_rotation := Vector3.ZERO
var steer_amount := 0.0
var wheel_nodes: Array[Node3D] = []
var board_spin_offset := 0.0
var ground_shadow: MeshInstance3D
var ground_shadow_material: ShaderMaterial
var steering_yaw := 0.0
var anim_clock := 0.0
var push_cycle := 0.0
var push_side := 1.0
var jump_buffer := 0.0
var coyote_clock := 0.0
var landing_pose_clock := 0.0
var grind_spark_clock := 0.0
var wheel_dust_clock := 0.0
var dust_trail_clock := 0.0
var combo_multiplier := 1.0
var combo_window_remaining := 0.0
var combo_chain_count := 0
var roll_audio_player: AudioStreamPlayer3D
var pelvis_pitch_spring := Vector2.ZERO
var pelvis_roll_spring := Vector2.ZERO
var pelvis_yaw_spring := Vector2.ZERO
var chest_pitch_spring := Vector2.ZERO
var head_yaw_spring := Vector2.ZERO

func _ready() -> void:
	trick_system = (TrickConfig as Resource).duplicate()
	_setup_input()
	_build_collision()
	_build_board()
	_build_skater()
	if is_instance_valid(skater_visual):
		skater_visual.rotation.y = SKATE_STANCE_YAW
		skater_visual_home_transform = skater_visual.transform
	_build_contact_shadow()
	_build_rolling_audio()
	floor_snap_length = 0.48
	floor_max_angle = deg_to_rad(52.0)
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED

func _setup_input() -> void:
	_bind_action("push", [KEY_W, KEY_UP])
	_bind_action("brake", [KEY_S, KEY_DOWN])
	_bind_action("reverse", [KEY_X])
	_bind_action("flip", [KEY_J])
	_bind_action("shove", [KEY_K])
	_bind_action("spin", [KEY_L])
	_bind_action("pause", [KEY_ESCAPE])
	_bind_action("steer_left", [KEY_A, KEY_LEFT])
	_bind_action("steer_right", [KEY_D, KEY_RIGHT])
	_bind_action("ollie", [KEY_SPACE])
	_bind_action("nollie", [KEY_SHIFT])
	_bind_action("grind", [KEY_E])
	_bind_action("manual", [KEY_M])
	_bind_action("reset_run", [KEY_R])

func _bind_action(action_name: String, keys: Array) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = int(key)
		if not InputMap.action_has_event(action_name, event):
			InputMap.action_add_event(action_name, event)

func _build_rolling_audio() -> void:
	audio_manager = AudioManagerScript.new()
	audio_manager.name = "Skate Audio Manager"
	add_child(audio_manager)
	roll_audio_player = AudioStreamPlayer3D.new()
	roll_audio_player.name = "Continuous wheel roll"
	roll_audio_player.stream = audio_manager.call("build_rolling_loop")
	roll_audio_player.volume_db = -54.0
	roll_audio_player.unit_size = 6.0
	roll_audio_player.max_distance = 48.0
	roll_audio_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(roll_audio_player)
	roll_audio_player.play()

func _update_rolling_audio(delta: float) -> void:
	if not is_instance_valid(roll_audio_player) or not is_instance_valid(audio_manager):
		return
	audio_manager.call("update_rolling", roll_audio_player, longitudinal_speed, grinding, delta)

func _build_collision() -> void:
	player_collision = CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.78
	player_collision.shape = capsule
	player_collision.position.y = 0.90
	add_child(player_collision)
	collision_layer = 2
	collision_mask = 1

func _build_board() -> void:
	board = Node3D.new()
	board.name = "Skateboard"
	board.position = Vector3(0.0, 0.16, 0.0)
	add_child(board)

	var board_resource := load("res://assets/skateboard.glb")
	if board_resource is PackedScene:
		var imported_board := (board_resource as PackedScene).instantiate() as Node3D
		if imported_board != null:
			imported_board.name = "Imported textured skateboard"
			board.add_child(imported_board)
			_normalize_board_model(imported_board)
			_collect_wheels(imported_board)
			return

	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(0.245, 0.055, 0.82)
	var deck_material := _material(Color("252b31"), 0.58, 0.12)
	_add_mesh(board, "Maple deck", deck_mesh, deck_material, Vector3.ZERO)

	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(0.205, 0.009, 0.72)
	_add_mesh(board, "Grip tape", top_mesh, _material(Color("141a20"), 0.98), Vector3(0, 0.032, 0))
	var graphic := BoxMesh.new()
	graphic.size = Vector3(0.115, 0.006, 0.48)
	_add_mesh(board, "Deck graphic", graphic, _material(Color("d26e4a"), 0.72), Vector3(0, -0.031, 0))
	var graphic_line := BoxMesh.new()
	graphic_line.size = Vector3(0.014, 0.007, 0.46)
	_add_mesh(board, "Graphic stripe", graphic_line, _material(Color("e8c18a"), 0.64), Vector3(0, -0.035, 0))

	for z in [-0.25, 0.25]:
		var truck_mesh := BoxMesh.new()
		truck_mesh.size = Vector3(0.30, 0.055, 0.075)
		_add_mesh(board, "Aluminium truck", truck_mesh, _material(Color("a8b1b4"), 0.30, 0.82), Vector3(0, -0.068, z))
		for x in [-0.132, 0.132]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.066
			wheel.bottom_radius = 0.066
			wheel.height = 0.052
			wheel.radial_segments = 24
			var wheel_node := _add_mesh(board, "Urethane wheel", wheel, _material(Color("dfd4bd"), 0.50), Vector3(x, -0.12, z))
			wheel_node.rotation.z = PI * 0.5
			var hub := CylinderMesh.new()
			hub.top_radius = 0.023
			hub.bottom_radius = 0.023
			hub.height = 0.055
			hub.radial_segments = 16
			var hub_node := _add_mesh(board, "Wheel hub", hub, _material(Color("5d747b"), 0.34, 0.64), Vector3(x, -0.12, z))
			hub_node.rotation.z = PI * 0.5

func _build_skater() -> void:
	var hero_resource := load("res://assets/skateboarder.glb")
	if hero_resource is PackedScene:
		skater_visual = Node3D.new()
		skater_visual.name = "Skater model"
		add_child(skater_visual)
		var imported_hero := (hero_resource as PackedScene).instantiate() as Node3D
		if imported_hero != null:
			imported_hero.name = "Skater character mesh"
			imported_hero.rotation.y = PI
			skater_visual.add_child(imported_hero)
			_hide_imported_props(imported_hero)
			_force_character_rendering(imported_hero)
			if _normalize_character_model(imported_hero):
				hero_skeleton = _find_skeleton(imported_hero)
				if hero_skeleton != null and hero_skeleton.get_bone_count() >= 15:
					skater_visual.visible = true
					imported_hero.visible = true
					print("SKATER_RENDER_CHECK meshes=", _force_character_rendering(imported_hero), " model_bounds=", _get_visual_bounds(imported_hero).size)
					using_imported_hero = true
					_cache_hero_bones()
					_setup_authored_skate_animation_source()
					skater_visual_home_transform = skater_visual.transform
					return
			if is_instance_valid(skater_visual):
				skater_visual.free()
				skater_visual = null
			hero_skeleton = null
	_build_procedural_skater()

func _setup_authored_skate_animation_source() -> void:
	if not is_instance_valid(skater_visual) or not is_instance_valid(hero_skeleton):
		return
	var source_path := "res://assets/kenney_mini_skate/Models/GLB format/character-skate-boy.glb"
	var packed := load(source_path) as PackedScene
	if packed == null:
		push_warning("Authored skate animation source is not available: " + source_path)
		return
	var source := packed.instantiate() as Node3D
	if source == null:
		push_warning("Kenney skate animation scene did not instantiate as Node3D.")
		return
	source.name = "Kenney Skate Animation Source"
	skater_visual.add_child(source)
	authored_animation_root = source
	authored_animation_skeleton = _find_skeleton(source)
	var players := source.find_children("*", "AnimationPlayer", true, false)
	if authored_animation_skeleton == null or players.is_empty():
		push_warning("Kenney skate animation source has no Skeleton3D or AnimationPlayer.")
		source.queue_free()
		authored_animation_root = null
		return
	authored_animation_player = players[0] as AnimationPlayer
	authored_animation_player.process_priority = -10
	# Render only the current high-detail hero. The source rig stays alive so
	# its authored AnimationPlayer can drive the target skeleton every frame.
	for node in source.find_children("*", "VisualInstance3D", true, false):
		if node is VisualInstance3D:
			var visual := node as VisualInstance3D
			visual.visible = false
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.layers = 0
	for clip_name in ["drive", "skate", "skate-air", "skate-grab", "skate-stand", "idle"]:
		if authored_animation_player.has_animation(clip_name):
			var clip := authored_animation_player.get_animation(clip_name)
			clip.loop_mode = Animation.LOOP_LINEAR
	var required_clips := ["drive", "skate", "skate-air", "skate-grab", "skate-stand", "fall", "jump"]
	for clip_name in required_clips:
		if not authored_animation_player.has_animation(clip_name):
			push_warning("Kenney skate animation clip missing: " + clip_name)
			return
	authored_animation_ready = true
	_play_authored_skate_animation("skate-stand", 0.0, 1.0)
	_setup_ground_getup_animation_source()
	print("SKATE_ANIMATION_BRIDGE_READY source_bones=", authored_animation_skeleton.get_bone_count(),
		" clips=", authored_animation_player.get_animation_list(),
		" target_bones=", hero_skeleton.get_bone_count())

func _play_authored_skate_animation(clip_name: String, blend: float = 0.12, speed: float = 1.0) -> void:
	if not authored_animation_ready or not is_instance_valid(authored_animation_player):
		return
	if not authored_animation_player.has_animation(clip_name):
		return
	if authored_animation_player.current_animation == clip_name and authored_animation_player.is_playing():
		return
	authored_animation_name = clip_name
	authored_animation_player.play(clip_name, blend, speed)

func _retarget_authored_bone(source_name: String, target_name: String, weight: float = 1.0) -> void:
	if not is_instance_valid(authored_animation_skeleton) or not is_instance_valid(hero_skeleton):
		return
	var source_index := authored_animation_skeleton.find_bone(source_name)
	if source_index < 0 or not hero_bones.has(target_name):
		return
	var target_index := int(hero_bones[target_name])
	var source_parent := authored_animation_skeleton.get_bone_parent(source_index)
	var target_parent := hero_skeleton.get_bone_parent(target_index)
	var source_parent_rest := Transform3D.IDENTITY
	var target_parent_rest := Transform3D.IDENTITY
	if source_parent >= 0:
		source_parent_rest = authored_animation_skeleton.get_bone_global_rest(source_parent)
	if target_parent >= 0:
		target_parent_rest = hero_skeleton.get_bone_global_rest(target_parent)
	var source_rest := authored_animation_skeleton.get_bone_rest(source_index)
	var target_rest := hero_skeleton.get_bone_rest(target_index)
	# This is the same model-space rest compensation used by Godot's
	# RetargetModifier3D, generalized to the seven-bone Kenney skate rig.
	var pre_basis := target_parent_rest.basis.inverse() * source_parent_rest.basis
	var post_basis := source_rest.basis.inverse() * source_parent_rest.basis.inverse() * target_parent_rest.basis * target_rest.basis
	var extracted_basis := pre_basis * authored_animation_skeleton.get_bone_pose(source_index).basis * post_basis
	var pose_rotation := Quaternion.IDENTITY.slerp(extracted_basis.get_rotation_quaternion(), clampf(weight, 0.0, 1.0))
	hero_skeleton.set_bone_pose_rotation(target_index, pose_rotation)

func _get_recovery_node_transform_to_root(root_node: Node3D, target_node: Node3D) -> Transform3D:
	var accumulated := Transform3D.IDENTITY
	var cursor: Node = target_node
	while cursor != null and cursor != root_node:
		if cursor is Node3D:
			accumulated = (cursor as Node3D).transform * accumulated
		cursor = cursor.get_parent()
	return accumulated

func _setup_ground_getup_animation_source() -> void:
	if not is_instance_valid(skater_visual) or not is_instance_valid(hero_skeleton):
		return
	var source_path := "res://assets/animations/kinemiq/GLB/Move_get_up_from_the_ground.glb"
	var packed := load(source_path) as PackedScene
	if packed == null:
		push_warning("Ground get-up source is missing: " + source_path)
		return
	var source := packed.instantiate() as Node3D
	if source == null:
		push_warning("Ground get-up animation scene could not be instantiated.")
		return
	# Preserve the imported child path Move_get_up_from_the_ground/Scene/...:
	# the source AnimationPlayer uses that path relative to its AuxScene root.
	skater_visual.add_child(source)
	recovery_animation_root = source
	var players := source.find_children("*", "AnimationPlayer", true, false)
	if players.is_empty():
		push_warning("Ground get-up animation source has no AnimationPlayer.")
		source.queue_free()
		recovery_animation_root = null
		return
	recovery_animation_player = players[0] as AnimationPlayer
	recovery_animation_player.process_priority = -11
	recovery_animation_player.stop()
	recovery_source_nodes.clear()
	recovery_source_local_rests.clear()
	recovery_source_parent_rests.clear()
	for node in source.find_children("*", "Node3D", true, false):
		if not node is Node3D:
			continue
		var source_node := node as Node3D
		var source_key := _canonical_bone_name(str(source_node.name))
		if not RECOVERY_SOURCE_TO_TARGET.has(source_key):
			continue
		var target_bone_name := str(RECOVERY_SOURCE_TO_TARGET[source_key])
		if not hero_bones.has(target_bone_name):
			continue
		var source_parent := source_node.get_parent() as Node3D
		if source_parent == null:
			continue
		recovery_source_nodes[target_bone_name] = source_node
		recovery_source_local_rests[target_bone_name] = source_node.transform
		recovery_source_parent_rests[target_bone_name] = _get_recovery_node_transform_to_root(source, source_parent)
	var required_targets := ["hips", "spine", "spine1", "spine2", "head", "leftarm", "rightarm", "leftupleg", "rightupleg", "leftleg", "rightleg"]
	var missing_targets: Array[String] = []
	for target_bone_name in required_targets:
		if not recovery_source_nodes.has(target_bone_name):
			missing_targets.append(target_bone_name)
	if not recovery_animation_player.has_animation(RECOVERY_ANIMATION_NAME) or not missing_targets.is_empty():
		push_warning("Ground get-up source is incomplete. Missing target bones: " + str(missing_targets))
		return
	recovery_duration = recovery_animation_player.get_animation(RECOVERY_ANIMATION_NAME).length
	recovery_animation_ready = true
	print("GROUND_RECOVERY_BRIDGE_READY clip=", RECOVERY_ANIMATION_NAME,
		" duration=", recovery_duration,
		" mapped_targets=", recovery_source_nodes.keys())

func _apply_ground_getup_animation_pose() -> void:
	if not recovery_animation_ready or not recovery_active or not is_instance_valid(recovery_animation_player) or not is_instance_valid(hero_skeleton):
		return
	for target_bone_name in recovery_source_nodes.keys():
		if not hero_bones.has(target_bone_name):
			continue
		var source_node := recovery_source_nodes[target_bone_name] as Node3D
		if not is_instance_valid(source_node):
			continue
		var target_index := int(hero_bones[target_bone_name])
		var source_rest_local: Transform3D = recovery_source_local_rests[target_bone_name]
		var source_parent_global_rest: Transform3D = recovery_source_parent_rests[target_bone_name]
		var target_parent_index := hero_skeleton.get_bone_parent(target_index)
		var target_parent_global_rest := Transform3D.IDENTITY
		if target_parent_index >= 0:
			target_parent_global_rest = hero_skeleton.get_bone_global_rest(target_parent_index)
		var target_rest := hero_skeleton.get_bone_rest(target_index)
		# Same parent/rest-space compensation as Godot's RetargetModifier3D.
		# The KinemIQ clip animates real 66-bone source nodes; these transforms
		# are transferred to the matching joints of the production skater rig.
		var pre_basis := target_parent_global_rest.basis.inverse() * source_parent_global_rest.basis
		var post_basis := source_rest_local.basis.inverse() * source_parent_global_rest.basis.inverse() * target_parent_global_rest.basis * target_rest.basis
		var target_pose_basis := pre_basis * source_node.transform.basis * post_basis
		hero_skeleton.set_bone_pose_rotation(target_index, target_pose_basis.get_rotation_quaternion())

func _apply_authored_skate_animation_pose() -> void:
	if recovery_active:
		return
	if not authored_animation_ready or not is_instance_valid(authored_animation_player) or not is_instance_valid(hero_skeleton):
		return
	if not authored_animation_player.is_playing():
		return
	# Kenney's source rig has seven authored bones. Transfer the animated
	# parent/limb motions to the corresponding Mixamo chains on the hero mesh.
	_retarget_authored_bone("root", "hips", 1.0)
	_retarget_authored_bone("torso", "spine1", 0.62)
	_retarget_authored_bone("torso", "spine2", 0.38)
	_retarget_authored_bone("head", "head", 1.0)
	_retarget_authored_bone("arm-left", "leftarm", 1.0)
	_retarget_authored_bone("arm-right", "rightarm", 1.0)
	_retarget_authored_bone("leg-left", "leftupleg", 1.0)
	_retarget_authored_bone("leg-right", "rightupleg", 1.0)
	# Keep the elbows close to a natural skating stance instead of letting the
	# generic source clip hold both arms out like a permanent balance pose.
	_set_hero_bone_pose("leftarm", Vector3(-0.04, -0.02, -0.12), 0.76)
	_set_hero_bone_pose("rightarm", Vector3(-0.04, 0.02, 0.12), 0.76)
	# Keep the target's additional Mixamo joints articulated. These are small
	# secondary bends; the main silhouette and phase now come from real clips.
	var grounded_for_animation := runner_grounded if runner_mode_active else is_on_floor()
	var knee_bend := 0.36 if grounded_for_animation else 0.08
	_set_hero_bone_pose("leftleg", Vector3(knee_bend, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("rightleg", Vector3(knee_bend, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("leftfoot", Vector3(-knee_bend * 0.48, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("rightfoot", Vector3(-knee_bend * 0.48, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("leftforearm", Vector3(-0.06, 0.0, -0.10), 0.88)
	_set_hero_bone_pose("rightforearm", Vector3(-0.06, 0.0, 0.10), 0.88)
	# The source skate clip is authored for a generic rolling push. Overlay the
	# actual one-foot mechanics after retargeting so it cannot turn into a
	# sideways walk: one foot remains planted on the deck, the other drives back.
	if not runner_mode_active:
		_apply_authored_push_leg_pose()

func _apply_authored_push_leg_pose() -> void:
	if not pushing_requested or not is_on_floor() or grinding:
		return
	var phase := fposmod(push_cycle, 1.0)
	var swing := smoothstep(0.01, 0.15, phase) * (1.0 - smoothstep(0.20, 0.29, phase))
	var drive := smoothstep(0.20, 0.34, phase) * (1.0 - smoothstep(0.53, 0.64, phase))
	var recover := smoothstep(0.57, 0.72, phase) * (1.0 - smoothstep(0.84, 0.96, phase))
	var stance_thigh := -0.20
	var stance_knee := 0.54
	var active_thigh := stance_thigh - drive * 0.88 + recover * 0.18
	var active_knee := stance_knee + drive * 0.16 + recover * 1.02 + swing * 0.34
	var active_ankle := -active_thigh - active_knee + drive * 0.30 + recover * 0.10
	var side_sign := 1.0 if push_side > 0.0 else -1.0
	var active_thigh_y := side_sign * (0.14 + swing * 0.30 - drive * 0.12)
	var active_thigh_z := side_sign * (0.025 + swing * 0.30 + drive * 0.18)
	var active_foot_y := -side_sign * (0.14 - swing * 0.18 - drive * 0.12)
	var left_thigh := active_thigh if side_sign < 0.0 else stance_thigh
	var right_thigh := active_thigh if side_sign > 0.0 else stance_thigh
	var left_knee := active_knee if side_sign < 0.0 else stance_knee
	var right_knee := active_knee if side_sign > 0.0 else stance_knee
	var left_ankle := active_ankle if side_sign < 0.0 else -stance_thigh - stance_knee
	var right_ankle := active_ankle if side_sign > 0.0 else -stance_thigh - stance_knee
	var left_y := active_thigh_y if side_sign < 0.0 else -0.20
	var right_y := active_thigh_y if side_sign > 0.0 else 0.16
	var left_z := active_thigh_z if side_sign < 0.0 else 0.025
	var right_z := active_thigh_z if side_sign > 0.0 else -0.025
	var left_foot_y := active_foot_y if side_sign < 0.0 else 0.16
	var right_foot_y := active_foot_y if side_sign > 0.0 else -0.12
	_set_hero_bone_pose("leftupleg", Vector3(left_thigh, left_y, left_z), 0.94)
	_set_hero_bone_pose("rightupleg", Vector3(right_thigh, right_y, right_z), 0.94)
	_set_hero_bone_pose("leftleg", Vector3(left_knee, 0.0, 0.0), 0.94)
	_set_hero_bone_pose("rightleg", Vector3(right_knee, 0.0, 0.0), 0.94)
	_set_hero_bone_pose("leftfoot", Vector3(left_ankle, left_foot_y, 0.025), 0.94)
	_set_hero_bone_pose("rightfoot", Vector3(right_ankle, right_foot_y, -0.025), 0.94)
	# Small pelvis/chest counterweight follows the kicking side, not the board's
	# sideways-facing model axes.
	_set_hero_bone_pose("hips", Vector3(0.20 + drive * 0.08, SKATE_STANCE_YAW * 0.70, -side_sign * (0.045 + drive * 0.06)), 0.38)
	_set_hero_bone_pose("spine", Vector3(0.27 - drive * 0.08, -SKATE_STANCE_YAW * 0.22, side_sign * 0.07), 0.30)

func _process(_delta: float) -> void:
	# AnimationPlayers run first; the sampled source pose is retargeted to the production rig.
	if recovery_active:
		_apply_ground_getup_animation_pose()
	else:
		_apply_authored_skate_animation_pose()
		_apply_runner_skate_overlays()
		_apply_air_trick_pose()
		if runner_mode_active:
			_apply_runner_compact_arm_pose()


func _apply_runner_compact_arm_pose() -> void:
	if not using_imported_hero or not is_instance_valid(hero_skeleton):
		return
	# The imported rig's neutral arm rest is a broad T-pose. The mirrored
	# shoulder signs below rotate both arms down toward the torso, not upward.
	# This runs after clip/trick overlays so they cannot reopen the arms.
	var airborne := not runner_grounded
	var crouch := clampf(runner_crouch, 0.0, 1.0)
	var arm_drop := 1.15 - crouch * 0.06
	if airborne:
		arm_drop = 1.02
	if grinding:
		arm_drop = 1.08
	var elbow_bend := -0.16 if not airborne else -0.22
	_set_hero_bone_pose("leftarm", Vector3(-0.08, -0.025, arm_drop), 1.0)
	_set_hero_bone_pose("rightarm", Vector3(-0.08, 0.025, -arm_drop), 1.0)
	_set_hero_bone_pose("leftforearm", Vector3(elbow_bend, 0.0, 0.06), 1.0)
	_set_hero_bone_pose("rightforearm", Vector3(elbow_bend, 0.0, -0.06), 1.0)


func _update_pose(delta: float, grounded: bool) -> void:
	var crouch := 0.12 + clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0) * 0.10 if grounded else 0.10 + clampf(air_time * 0.10, 0.0, 0.16)
	crouch += runner_crouch * 0.66
	if grounded and (Input.is_action_pressed("ollie") or Input.is_action_pressed("nollie") or pop_clock > 0.0):
		crouch += 0.16
	if landing_pose_clock > 0.0:
		crouch += landing_pose_clock * 1.0
	var speed_ratio := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
	# Rolling is a planted skate stance, not a walk cycle. Leg extension is
	# driven only by the explicit push phase while the rider kicks the ground.
	var push_pose := pushing_requested and grounded and not grinding
	var push_phase := fposmod(push_cycle, 1.0)
	var stride := 0.0
	var speed_sway := sin(anim_clock * 2.4) * minf(speed_ratio, 0.10)
	if is_instance_valid(torso):
		torso.rotation.x = lerpf(torso.rotation.x, -crouch - speed_sway, 1.0 - exp(-9.0 * delta))
		torso.rotation.z = lerpf(torso.rotation.z, -steer_amount * 0.13, 1.0 - exp(-8.0 * delta))
	if is_instance_valid(head):
		head.rotation.z = lerpf(head.rotation.z, steer_amount * 0.08, 1.0 - exp(-7.0 * delta))
	if is_instance_valid(left_arm):
		left_arm.rotation.z = lerpf(left_arm.rotation.z, 0.20 + steer_amount * 0.18, 1.0 - exp(-8.0 * delta))
	if is_instance_valid(right_arm):
		right_arm.rotation.z = lerpf(right_arm.rotation.z, -0.20 + steer_amount * 0.18, 1.0 - exp(-8.0 * delta))
	var push_swing := smoothstep(0.01, 0.15, push_phase) * (1.0 - smoothstep(0.20, 0.29, push_phase))
	var push_drive := smoothstep(0.20, 0.34, push_phase) * (1.0 - smoothstep(0.53, 0.64, push_phase))
	var push_recover := smoothstep(0.57, 0.72, push_phase) * (1.0 - smoothstep(0.84, 0.96, push_phase))
	var push_blend := 1.0 - exp(-13.0 * delta)
	if is_instance_valid(left_leg):
		var left_active := push_pose and push_side < 0.0
		var left_target := Vector3(0.04 if grounded else 0.30, 0.0, 0.0)
		if left_active:
			left_target.x -= push_drive * 0.92
			left_target.x += push_recover * 0.24
			left_target.y -= push_swing * 0.30 + push_drive * 0.14
			left_target.z -= push_swing * 0.30 + push_drive * 0.18
			left_leg.position.x = lerpf(left_leg.position.x, -0.145 - push_swing * 0.075, push_blend)
		else:
			left_leg.position.x = lerpf(left_leg.position.x, -0.145, push_blend)
		left_leg.rotation.x = lerpf(left_leg.rotation.x, left_target.x, push_blend)
		left_leg.rotation.y = lerpf(left_leg.rotation.y, left_target.y, push_blend)
		left_leg.rotation.z = lerpf(left_leg.rotation.z, left_target.z, push_blend)
		var left_knee := left_leg.get_node_or_null("Knee joint") as Node3D
		if left_knee != null:
			left_knee.rotation.x = lerpf(left_knee.rotation.x, push_recover * 0.80 if left_active else 0.0, push_blend)
	if is_instance_valid(right_leg):
		var right_active := push_pose and push_side > 0.0
		var right_target := Vector3(-0.04 if grounded else -0.30, 0.0, 0.0)
		if right_active:
			right_target.x -= push_drive * 0.92
			right_target.x += push_recover * 0.24
			right_target.y += push_swing * 0.30 + push_drive * 0.14
			right_target.z += push_swing * 0.30 + push_drive * 0.18
			right_leg.position.x = lerpf(right_leg.position.x, 0.145 + push_swing * 0.075, push_blend)
		else:
			right_leg.position.x = lerpf(right_leg.position.x, 0.145, push_blend)
		right_leg.rotation.x = lerpf(right_leg.rotation.x, right_target.x, push_blend)
		right_leg.rotation.y = lerpf(right_leg.rotation.y, right_target.y, push_blend)
		right_leg.rotation.z = lerpf(right_leg.rotation.z, right_target.z, push_blend)
		var right_knee := right_leg.get_node_or_null("Knee joint") as Node3D
		if right_knee != null:
			right_knee.rotation.x = lerpf(right_knee.rotation.x, push_recover * 0.80 if right_active else 0.0, push_blend)
	var steer_speed := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
	steering_yaw = -steer_amount * lerpf(0.12, 0.24, steer_speed)
	if trick_active:
		var phase := clampf(trick_clock / trick_duration, 0.0, 1.0)
		# A fast flick at the beginning followed by a controlled catch near landing.
		# The deck's local origin is its geometric centre, so rotations stay centred.
		var rotation_ease := 1.0 - pow(1.0 - phase, 1.65)
		board.rotation.x = sin(phase * PI) * 0.065
		board.rotation.z = TAU * trick_flip * rotation_ease - steer_amount * 0.025
		board.rotation.y = TAU * trick_shove * rotation_ease + PI * trick_spin * rotation_ease + steering_yaw * 0.12
		board.position.y = 0.23 + sin(phase * PI) * 0.095
		if absf(trick_spin) > 0.0:
			skater_visual.rotation.y = SKATE_STANCE_YAW + phase * PI * trick_spin + steering_yaw * 0.45
	elif runner_trick_catch_locked and not grounded:
		# Hold the caught deck orientation through the jump. The idle blend must
		# not animate a completed 360-degree deck spin backwards.
		board.position.y = lerpf(board.position.y, 0.23, 1.0 - exp(-10.0 * delta))
	else:
		runner_trick_catch_locked = false
		var target_roll := -steer_amount * (0.08 + steer_speed * 0.10)
		var target_pitch := -0.16 if grounded and (Input.is_action_pressed("manual") or manual_stick_active) else 0.0
		if not grounded:
			target_pitch = clampf(-velocity.y * 0.008, -0.10, 0.12)
			if runner_mode_active:
				target_pitch = 0.0
		var blend := 1.0 - exp(-9.0 * delta)
		board.rotation.x = lerpf(board.rotation.x, target_pitch, blend)
		board.rotation.y = lerp_angle(board.rotation.y, steering_yaw, blend)
		board.rotation.z = lerpf(board.rotation.z, target_roll, blend)
		var target_deck_height := 0.16 if grounded else 0.18
		var pop_progress := 1.0 - clampf(pop_clock / 0.16, 0.0, 1.0)
		var pop_snap := sin(pop_progress * PI) if pop_clock > 0.0 else 0.0
		var pop_pitch := (0.24 if not pop_is_nollie else -0.24) * pop_snap
		var runner_air_phase := clampf(air_time / maxf(air_duration_estimate, 0.01), 0.0, 1.0) if runner_mode_active and not grounded else 0.0
		# The rear foot snaps the tail down first; the front foot's slide then
		# levels the deck before the skater catches it over the trucks.
		var runner_pop := smoothstep(0.035, 0.14, runner_air_phase) * (1.0 - smoothstep(0.24, 0.42, runner_air_phase))
		var runner_landing := smoothstep(0.78, 1.0, runner_air_phase)
		var runner_ollie_pitch := 0.36 * runner_pop
		runner_ollie_pitch = lerpf(runner_ollie_pitch, 0.0, runner_landing)
		var runner_deck_bob := sin(runner_air_phase * PI) * 0.055 if runner_mode_active and not grounded else 0.0
		var tail_pivot_lift := sin(runner_ollie_pitch) * RUNNER_OLLIE_TAIL_PIVOT_Z
		board.rotation.x = lerpf(board.rotation.x, target_pitch + pop_pitch + runner_ollie_pitch, blend)
		board.position.y = lerpf(board.position.y, target_deck_height + pop_snap * 0.045 + runner_deck_bob + tail_pivot_lift, 1.0 - exp(-12.0 * delta))
		skater_visual.rotation.y = lerp_angle(skater_visual.rotation.y, SKATE_STANCE_YAW + steering_yaw * 0.25, 1.0 - exp(-7.0 * delta))
		skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -steer_amount * 0.045, blend)
	if grinding:
		var grind_phase := sin(anim_clock * 7.2) * 0.035
		match current_grind_style:
			"NOSEGRIND":
				board.rotation = Vector3(0.10 + grind_phase, 0.0, -0.10)
				board.position.y = 0.145
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -0.055, 0.18)
			"CROOKED GRIND":
				board.rotation = Vector3(0.04, 0.22 + grind_phase, -0.12)
				board.position.y = 0.145
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, 0.07, 0.18)
			"BLUNTSLIDE":
				board.rotation = Vector3(0.16, 0.0, 0.34 + grind_phase)
				board.position.y = 0.14
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -0.12, 0.18)
			"BOARDSLIDE":
				# Board deck is perpendicular to the rail; the trucks slide sideways.
				board.rotation = Vector3(0.015 + grind_phase * 0.18, PI * 0.5 + grind_phase * 0.24, 0.0)
				board.position.y = 0.16
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, 0.025, 0.18)
			_:
				board.rotation = Vector3(0.0, 0.0, grind_phase)
				board.position.y = 0.16
	if grounded and absf(longitudinal_speed) > 0.6:
		board.rotation.x = lerpf(board.rotation.x, -0.025, 1.0 - exp(-8.0 * delta))
	if using_imported_hero:
		if authored_animation_ready:
			var authored_clip := "skate-stand"
			var authored_speed := 1.0
			authored_clip = _get_authored_skate_clip(grounded, push_pose, grinding)
			if push_pose:
				authored_speed = 0.88
			_play_authored_skate_animation(authored_clip, 0.16, authored_speed)
		else:
			_update_hero_bones(delta, grounded, crouch, stride, push_pose)
	for wheel in wheel_nodes:
		wheel.rotation.x += longitudinal_speed * delta / 0.066

func _trigger_bail(reason: String, impact_velocity: Vector3 = Vector3.ZERO) -> void:
	if bailed_state:
		return
	bailed_state = true
	bailed.emit()
	_play_skate_sfx("bail", 0.78)
	message_changed.emit(reason + "  ·  WIPEOUT")
	trick_active = false
	grinding = false
	var inherited_velocity := impact_velocity if impact_velocity.length() > 0.1 else velocity
	velocity = Vector3.ZERO
	longitudinal_speed = 0.0
	if is_instance_valid(player_collision):
		player_collision.disabled = true
	collision_layer = 0
	collision_mask = 0
	bail_clock = 2.45
	_spawn_flying_board(inherited_velocity)
	_play_stable_wipeout()
	combo_points = 0
	combo_names.clear()


func _play_stable_wipeout() -> void:
	# Keep the production skinned mesh intact. A free physical-bone takeover
	# makes limbs stretch apart on mobile during collision spikes.
	if not is_instance_valid(skater_visual):
		return
	skater_visual.visible = true
	if using_imported_hero and authored_animation_ready and is_instance_valid(authored_animation_player):
		if authored_animation_player.has_animation("fall"):
			authored_animation_player.get_animation("fall").loop_mode = Animation.LOOP_NONE
			_play_authored_skate_animation("fall", 0.04, 1.0)
			return
	skater_visual.position.y -= 0.24
	skater_visual.rotation = Vector3(0.0, SKATE_STANCE_YAW, 1.20)

func _start_authored_fall_then_ragdoll(inherited_velocity: Vector3) -> void:
	# Let the authored fall motion establish the impact silhouette before the
	# physical skeleton takes over. The ragdoll then inherits the same momentum.
	await get_tree().create_timer(0.20).timeout
	if not bailed_state or not is_instance_valid(hero_skeleton):
		return
	if is_instance_valid(authored_animation_player):
		authored_animation_player.stop()
	authored_animation_ready = false
	_spawn_skeletal_ragdoll(inherited_velocity)

func _spawn_flying_board(inherited_velocity: Vector3 = Vector3.ZERO) -> void:
	if not is_instance_valid(board):
		return
	board.visible = false
	var flying := RigidBody3D.new()
	flying.name = "Bailed skateboard"
	flying.mass = 1.15
	flying.collision_layer = 4
	flying.collision_mask = 1
	get_parent().add_child(flying)
	flying.global_transform = board.global_transform
	for child in board.get_children():
		flying.add_child(child.duplicate())
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.25, 0.08, 0.82)
	collision.shape = shape
	flying.add_child(collision)
	flying.apply_central_impulse(inherited_velocity * 0.48 + Vector3(randf_range(-2.5, 2.5), 3.0, randf_range(-2.8, 2.8)))
	flying.apply_torque_impulse(Vector3(randf_range(-2.0, 2.0), randf_range(-4.0, 4.0), randf_range(-2.0, 2.0)))
	var timer := get_tree().create_timer(2.1)
	timer.timeout.connect(func():
		if is_instance_valid(flying):
			flying.queue_free()
	)

func _spawn_skeletal_ragdoll(inherited_velocity: Vector3) -> void:
	ragdoll_ready = false
	# Reuse the actual textured, skinned skater. PhysicalBone3D drives its imported Skeleton3D.
	var rag := Node3D.new()
	rag.name = "Animated skater ragdoll"
	get_parent().add_child(rag)
	rag.global_transform = global_transform
	ragdoll_instance = rag
	skater_visual.visible = true
	skater_visual.reparent(rag, true)

	ragdoll_physical_bones.clear()
	# Flush the latest procedural pose into the Skeleton3D before creating
	# physical bodies. The GLB's imported bone cache otherwise may lag a frame.
	hero_skeleton.force_update_all_bone_transforms()
	ragdoll_simulator = PhysicalBoneSimulator3D.new()
	ragdoll_simulator.name = "PhysicalBoneSimulator3D"
	ragdoll_simulator.active = false
	hero_skeleton.add_child(ragdoll_simulator)
	await get_tree().process_frame

	print("RAGDOLL_DIAGNOSTIC skeleton_count=", hero_skeleton.get_bone_count(),
		" simulator_parent=", ragdoll_simulator.get_parent().get_path())
	for bone_index in range(hero_skeleton.get_bone_count()):
		var exact_bone_name := String(hero_skeleton.get_bone_name(bone_index))
		var normalized_name := _canonical_bone_name(exact_bone_name)
		if not _is_ragdoll_bone(normalized_name):
			continue
		var physical := PhysicalBone3D.new()
		physical.name = "Physical Bone " + exact_bone_name
		physical.mass = _ragdoll_bone_mass(normalized_name)
		physical.linear_damp = 1.55
		physical.angular_damp = 3.4
		physical.friction = 0.92
		physical.bounce = 0.02
		physical.can_sleep = false
		physical.collision_layer = 4
		physical.collision_mask = 1
		physical.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		_configure_ragdoll_joint(physical, normalized_name)
		# Assign the target bone before entering the scene tree; otherwise Godot
		# briefly registers bone_id = -1 and emits invalid parent-index errors.
		physical.set("bone_name", exact_bone_name)
		ragdoll_simulator.add_child(physical)
		physical.global_transform = hero_skeleton.global_transform * hero_skeleton.get_bone_global_pose(bone_index)
		_add_physical_bone_shape(physical, bone_index, normalized_name)
		ragdoll_physical_bones.append(physical)

	var mapped_bones: Array[PhysicalBone3D] = []
	var mapped_names: Dictionary = {}
	# Godot resolves PhysicalBone3D -> Skeleton3D bone IDs asynchronously.
	# The ragdoll is deliberately limited to the major anatomical chain:
	# pelvis, three spine segments, head, and the main limb segments.
	for attempt in range(12):
		await get_tree().process_frame
		hero_skeleton.force_update_all_bone_transforms()
		mapped_bones.clear()
		mapped_names.clear()
		for physical in ragdoll_physical_bones:
			if physical.get_bone_id() >= 0:
				mapped_bones.append(physical)
				mapped_names[_canonical_bone_name(str(physical.get("bone_name")))] = true
		if mapped_bones.size() == _required_ragdoll_bones().size():
			break
	ragdoll_physical_bones = mapped_bones
	var missing_bones: Array[String] = []
	for required_name in _required_ragdoll_bones():
		if not mapped_names.has(required_name):
			missing_bones.append(required_name)
	print("RAGDOLL_DIAGNOSTIC mapped_bones=", ragdoll_physical_bones.size(),
		" required=", _required_ragdoll_bones().size(),
		" missing=", missing_bones,
		" attempts=", 12)
	if not missing_bones.is_empty() or ragdoll_physical_bones.size() != _required_ragdoll_bones().size():
		push_error("Skater ragdoll setup failed: anatomical chain is incomplete. Missing: " + ", ".join(missing_bones))
		return
	RagdollManagerScript.start_simulation(ragdoll_simulator)
	ragdoll_ready = true
	print("RAGDOLL_READY active=", ragdoll_simulator.active, " mapped=", ragdoll_physical_bones.size())
	_apply_ragdoll_impulse.call_deferred(inherited_velocity)

func _canonical_bone_name(raw_name: String) -> String:
	var result := raw_name.to_lower()
	for separator in [":", "|", "/", ".", " "]:
		if separator in result:
			result = result.get_slice(separator, result.get_slice_count(separator) - 1)
	result = result.replace("mixamorig", "")
	result = result.replace("armature", "")
	result = result.replace("_", "").replace("-", "")
	return result

func _required_ragdoll_bones() -> Array[String]:
	return [
		"hips", "spine", "spine1", "spine2", "head",
		"leftupleg", "rightupleg", "leftleg", "rightleg", "leftfoot", "rightfoot",
		"leftarm", "rightarm", "leftforearm", "rightforearm"
	]

func _is_ragdoll_bone(bone_name: String) -> bool:
	return bone_name in _required_ragdoll_bones()

func _configure_ragdoll_joint(physical: PhysicalBone3D, bone_name: String) -> void:
	# Runtime joint limits are in degrees. A narrow spine chain prevents the
	# torso from folding like fabric; limbs retain enough range for a believable bail.
	var swing_span := 42.0
	var twist_span := 24.0
	if bone_name in ["spine", "spine1", "spine2"]:
		swing_span = 19.0 if bone_name == "spine" else 24.0
		twist_span = 14.0 if bone_name == "spine" else 18.0
	elif bone_name == "head":
		swing_span = 27.0
		twist_span = 20.0
	elif "upleg" in bone_name:
		swing_span = 58.0
		twist_span = 28.0
	elif bone_name in ["leftleg", "rightleg"]:
		swing_span = 36.0
		twist_span = 16.0
	elif "arm" in bone_name and bone_name not in ["leftforearm", "rightforearm"]:
		swing_span = 68.0
		twist_span = 34.0
	elif "forearm" in bone_name:
		swing_span = 48.0
		twist_span = 20.0
	elif "foot" in bone_name:
		swing_span = 32.0
		twist_span = 16.0
	physical.set("joint_constraints/swing_span", swing_span)
	physical.set("joint_constraints/twist_span", twist_span)
	physical.set("joint_constraints/bias", 0.32)
	physical.set("joint_constraints/softness", 0.72)
	physical.set("joint_constraints/relaxation", 1.0)

func _ragdoll_bone_mass(bone_name: String) -> float:
	if bone_name == "hips":
		return 4.6
	if bone_name == "spine":
		return 1.55
	if bone_name == "spine1":
		return 1.45
	if bone_name == "spine2":
		return 1.35
	if bone_name == "head":
		return 1.10
	if "upleg" in bone_name:
		return 1.85
	if bone_name in ["leftleg", "rightleg"]:
		return 1.15
	if "forearm" in bone_name:
		return 0.62
	if "arm" in bone_name:
		return 0.92
	if "foot" in bone_name:
		return 0.38
	return 0.40

func _add_physical_bone_shape(physical: PhysicalBone3D, bone_index: int, normalized_name: String) -> void:
	var shape_node := CollisionShape3D.new()
	shape_node.name = "Ragdoll collider"
	if normalized_name == "hips":
		var pelvis := BoxShape3D.new()
		pelvis.size = Vector3(0.30, 0.18, 0.22)
		shape_node.shape = pelvis
		shape_node.position = Vector3(0.0, 0.015, 0.0)
	elif normalized_name == "head":
		var head_shape := SphereShape3D.new()
		head_shape.radius = 0.135
		shape_node.shape = head_shape
	else:
		var bone_pose := hero_skeleton.get_bone_global_pose(bone_index)
		var segment_local := Vector3.ZERO
		var segment_length := 0.0
		for child_index in hero_skeleton.get_bone_children(bone_index):
			var child_pose := hero_skeleton.get_bone_global_pose(child_index)
			var candidate := bone_pose.basis.inverse() * (child_pose.origin - bone_pose.origin)
			if candidate.length() > segment_length:
				segment_local = candidate
				segment_length = candidate.length()
		var radius := 0.052
		if normalized_name in ["spine", "spine1", "spine2"]:
			radius = 0.105
		elif "upleg" in normalized_name:
			radius = 0.073
		elif normalized_name in ["leftleg", "rightleg"]:
			radius = 0.058
		elif "arm" in normalized_name:
			radius = 0.050
		elif "forearm" in normalized_name:
			radius = 0.043
		elif "foot" in normalized_name or "hand" in normalized_name:
			radius = 0.047
		if segment_length > 0.055:
			var capsule := CapsuleShape3D.new()
			capsule.radius = radius
			capsule.height = maxf(segment_length + radius * 1.7, radius * 2.2)
			shape_node.shape = capsule
			shape_node.position = segment_local * 0.5
			shape_node.rotation = Quaternion(Vector3.UP, segment_local.normalized()).get_euler()
		else:
			var sphere := SphereShape3D.new()
			sphere.radius = radius
			shape_node.shape = sphere
			shape_node.position = segment_local
	physical.add_child(shape_node)

func _apply_ragdoll_impulse(inherited_velocity: Vector3) -> void:
	await get_tree().physics_frame
	var pelvis: PhysicalBone3D
	# Preserve momentum as a shared initial velocity. Never inject independent
	# random impulses into every limb: that tears the articulated body apart.
	var inherited_motion := inherited_velocity * 0.72
	for physical in ragdoll_physical_bones:
		if not is_instance_valid(physical):
			continue
		physical.set_linear_velocity(inherited_motion)
		physical.set_angular_velocity(Vector3.ZERO)
		if _canonical_bone_name(str(physical.get("bone_name"))) == "hips":
			pelvis = physical
	if pelvis == null:
		push_error("Skater ragdoll could not find its pelvis body for impact transfer.")
		return
	var travel := inherited_velocity.normalized()
	var tumble_axis := Vector3(-travel.z, 0.12, travel.x).normalized()
	var tumble_speed := clampf(inherited_velocity.length() * 0.13, 0.85, 2.6)
	# A small angular kick at the pelvis is transmitted through the spine and
	# joints, so the whole body rolls as one articulated mass.
	pelvis.set_angular_velocity(tumble_axis * tumble_speed)
	pelvis.apply_central_impulse(Vector3(0.0, 0.28, 0.0) * pelvis.mass)

func _spawn_fallback_ragdoll(inherited_velocity: Vector3) -> void:
	skater_visual.visible = false
	var rag := Node3D.new()
	rag.name = "Physics ragdoll"
	get_parent().add_child(rag)
	rag.global_position = global_position
	ragdoll_instance = rag
	var body_material := _material(Color("bd704d"), 0.9)
	var pants_material := _material(Color("263440"), 0.95)
	var skin_material := _material(Color("b98163"), 0.84)
	var parts: Dictionary = {}
	parts["Torso"] = _ragdoll_part(rag, "Torso", Vector3(0, 1.20, 0), 0.22, 0.67, body_material)
	parts["Head"] = _ragdoll_part(rag, "Head", Vector3(0, 1.82, 0), 0.15, 0.32, skin_material)
	parts["LeftLeg"] = _ragdoll_part(rag, "LeftLeg", Vector3(-0.17, 0.58, 0), 0.10, 0.62, pants_material)
	parts["RightLeg"] = _ragdoll_part(rag, "RightLeg", Vector3(0.17, 0.58, 0), 0.10, 0.62, pants_material)
	parts["LeftArm"] = _ragdoll_part(rag, "LeftArm", Vector3(-0.34, 1.36, 0), 0.075, 0.55, body_material)
	parts["RightArm"] = _ragdoll_part(rag, "RightArm", Vector3(0.34, 1.36, 0), 0.075, 0.55, body_material)
	_make_pin_joint(rag, "NeckJoint", "Torso", "Head", Vector3(0, 1.57, 0))
	_make_pin_joint(rag, "LeftHipJoint", "Torso", "LeftLeg", Vector3(-0.15, 0.88, 0))
	_make_pin_joint(rag, "RightHipJoint", "Torso", "RightLeg", Vector3(0.15, 0.88, 0))
	_make_pin_joint(rag, "LeftShoulderJoint", "Torso", "LeftArm", Vector3(-0.27, 1.45, 0))
	_make_pin_joint(rag, "RightShoulderJoint", "Torso", "RightArm", Vector3(0.27, 1.45, 0))
	for part in parts.values():
		part.apply_central_impulse(inherited_velocity * 0.45 + Vector3(randf_range(-2.2, 2.2), randf_range(1.5, 3.4), randf_range(-3.0, 3.0)))
	var timer := get_tree().create_timer(2.1)
	timer.timeout.connect(func():
		if is_instance_valid(rag):
			rag.queue_free()
	)

func _ragdoll_part(parent: Node3D, name_value: String, local_position: Vector3, radius: float, height: float, material: Material) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = name_value
	body.position = local_position
	body.mass = 2.4 if name_value == "Torso" else 0.9
	body.collision_layer = 4
	body.collision_mask = 1
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius
	shape.height = height
	collision.shape = shape
	body.add_child(collision)
	var visual := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	visual.mesh = mesh
	visual.material_override = material
	body.add_child(visual)
	return body

func _make_pin_joint(parent: Node3D, joint_name: String, body_a: String, body_b: String, local_position: Vector3) -> void:
	var joint := PinJoint3D.new()
	joint.name = joint_name
	joint.position = local_position
	joint.node_a = NodePath("../" + body_a)
	joint.node_b = NodePath("../" + body_b)
	parent.add_child(joint)

func _respawn() -> void:
	ragdoll_ready = false
	if is_instance_valid(ragdoll_simulator):
		RagdollManagerScript.stop_simulation(ragdoll_simulator)
		ragdoll_simulator.queue_free()
	ragdoll_simulator = null
	ragdoll_physical_bones.clear()
	if is_instance_valid(hero_skeleton):
		hero_skeleton.reset_bone_poses()
		hero_skeleton.force_update_all_bone_transforms()
	recovery_active = false
	recovery_clock = 0.0
	if is_instance_valid(recovery_animation_player):
		recovery_animation_player.stop()
	if is_instance_valid(authored_animation_player):
		authored_animation_ready = true
		if recovery_animation_ready and is_instance_valid(recovery_animation_player):
			authored_animation_ready = false
			recovery_active = true
			recovery_animation_player.play(RECOVERY_ANIMATION_NAME, 0.08, 1.0)
		else:
			_play_authored_skate_animation("skate-stand", 0.08, 1.0)
	if is_instance_valid(skater_visual):
		skater_visual.reparent(self, true)
		skater_visual.transform = skater_visual_home_transform
		skater_visual.rotation.y = SKATE_STANCE_YAW
		skater_visual.visible = true
	if is_instance_valid(ragdoll_instance):
		ragdoll_instance.queue_free()
	ragdoll_instance = null
	global_position = Vector3(0, 0.0, 7.0)
	apply_floor_snap()
	rotation.y = 0.0
	heading_yaw = 0.0
	longitudinal_speed = 0.0
	velocity = Vector3.ZERO
	if is_instance_valid(player_collision):
		player_collision.disabled = false
	collision_layer = 2
	collision_mask = 1
	if is_instance_valid(board):
		board.visible = true
		board.rotation = Vector3.ZERO
		board.position.y = 0.16
	bailed_state = false
	air_time = 0.0
	air_duration_estimate = 0.68
	trick_clock = 0.0
	trick_active = false
	jump_buffer = 0.0
	coyote_clock = 0.0
	landing_pose_clock = 0.0
	push_cycle = 0.0
	push_side = 1.0
	movement_input = Vector2.ZERO
	trick_stick_input = Vector2.ZERO
	manual_stick_active = false
	pushing_requested = false
	throttle_input = 0.0
	brake_input = 0.0
	acceleration_state = 0.0
	queued_jump_type = ""
	queued_air_trick.clear()
	pop_clock = 0.0
	pop_is_nollie = false
	combo_multiplier = 1.0
	message_changed.emit("GETTING BACK UP  ·  RECOVERY" if recovery_active else "BACK ON THE BOARD  ·  PUSH")

func _complete_lap() -> void:
	run_number += 1
	lap_completed.emit(score, run_number)
	global_position = Vector3(0, 0.0, 7.0)
	apply_floor_snap()
	rotation.y = 0.0
	heading_yaw = 0.0
	longitudinal_speed = 0.0
	velocity = Vector3.ZERO
	steer_amount = 0.0
	steering_yaw = 0.0
	grinding = false
	current_rail.clear()
	trick_active = false
	trick_clock = 0.0
	queued_jump_type = ""
	queued_air_trick.clear()
	push_cycle = 0.0
	push_side = 1.0
	board.visible = true
	board.rotation = Vector3.ZERO
	board.position.y = 0.16
	combo_points = 0
	combo_names.clear()
	air_time = 0.0
	landing_pose_clock = 0.0
	finish_z = -124.0

func _reset_run() -> void:
	score = 0
	run_number = 1
	jump_buffer = 0.0
	coyote_clock = 0.0
	landing_pose_clock = 0.0
	push_cycle = 0.0
	push_side = 1.0
	movement_input = Vector2.ZERO
	trick_stick_input = Vector2.ZERO
	manual_stick_active = false
	pushing_requested = false
	throttle_input = 0.0
	brake_input = 0.0
	acceleration_state = 0.0
	queued_jump_type = ""
	queued_air_trick.clear()
	pop_clock = 0.0
	pop_is_nollie = false
	anim_clock = 0.0
	combo_multiplier = 1.0
	global_position = Vector3(0, 0.0, 7.0)
	apply_floor_snap()
	rotation.y = 0.0
	heading_yaw = 0.0
	longitudinal_speed = 0.0
	velocity = Vector3.ZERO
	combo_points = 0
	combo_names.clear()
	air_time = 0.0
	trick_active = false
	trick_clock = 0.0
	grinding = false
	current_rail.clear()
	bailed_state = false
	recovery_active = false
	recovery_clock = 0.0
	if is_instance_valid(recovery_animation_player):
		recovery_animation_player.stop()
	if is_instance_valid(hero_skeleton):
		hero_skeleton.reset_bone_poses()
		hero_skeleton.force_update_all_bone_transforms()
	if is_instance_valid(authored_animation_player):
		authored_animation_ready = true
		_play_authored_skate_animation("skate-stand", 0.08, 1.0)
	if is_instance_valid(player_collision):
		player_collision.disabled = false
	collision_layer = 2
	collision_mask = 1
	if is_instance_valid(skater_visual):
		skater_visual.visible = true
		if skater_visual.get_parent() != self:
			skater_visual.reparent(self, true)
		skater_visual.transform = skater_visual_home_transform
	if is_instance_valid(ragdoll_instance):
		ragdoll_instance.queue_free()
	ragdoll_instance = null
	if is_instance_valid(board):
		board.visible = true
		board.rotation = Vector3.ZERO
		board.position.y = 0.16
	score_changed.emit(score, "SESSION RESET", 0)
	message_changed.emit("SESSION RESET  ·  BUILD A NEW LINE")
func _on_floor() -> bool:
	return is_on_floor()
