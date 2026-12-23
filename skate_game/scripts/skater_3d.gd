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
const GOOFY_STANCE_YAW_OFFSET := PI
const GOOFY_HEAD_LOOK_YAW := PI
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
var board_spin: Node3D
var skater_visual: Node3D
var hero_skeleton: Skeleton3D
var hero_bones: Dictionary = {}
var left_foot_ik: SkeletonIK3D
var right_foot_ik: SkeletonIK3D
var left_foot_ik_target: Node3D
var right_foot_ik_target: Node3D
var left_board_foot_anchor := Vector3.ZERO
var right_board_foot_anchor := Vector3.ZERO
var runner_ground_height := 0.0
var push_ground_anchor_world := Vector3.ZERO
var push_ground_anchor_valid := false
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
var last_safe_checkpoint := Vector3(0.0, 0.0, 7.0)
var stance_goofy := false
var runner_trick_start_visual_yaw := SKATE_STANCE_YAW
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
var runner_jump_preload := 0.0
var runner_jump_pop := 0.0
var runner_jump_catch := 0.0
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
		skater_visual.rotation.y = _get_visual_stance_yaw()
		skater_visual_home_transform = skater_visual.transform
	_build_contact_shadow()
	_build_rolling_audio()
	up_direction = Vector3.UP
	floor_snap_length = 0.60
	floor_max_angle = deg_to_rad(52.0)
	motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	last_safe_checkpoint = global_position

func _get_visual_stance_yaw(base_yaw: float = SKATE_STANCE_YAW) -> float:
	return wrapf(base_yaw + (GOOFY_STANCE_YAW_OFFSET if stance_goofy else 0.0), -PI, PI)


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
	# Fixed root yaw maps board-local +X to forward travel (-Z).
	# BoardSpin is the animated pivot: X=longitudinal, Y=vertical, Z=lateral.
	board.rotation.y = PI * 0.5
	add_child(board)
	board_spin = Node3D.new()
	board_spin.name = "BoardSpin"
	board.add_child(board_spin)

	var board_resource := load("res://assets/skateboard.glb")
	if board_resource is PackedScene:
		var imported_board := (board_resource as PackedScene).instantiate() as Node3D
		if imported_board != null:
			imported_board.name = "Imported textured skateboard"
			board_spin.add_child(imported_board)
			_normalize_board_model(imported_board)
			_collect_wheels(imported_board)
			return

	var geometry := Node3D.new()
	geometry.name = "BoardGeometry"
	geometry.rotation.y = PI * 0.5
	board_spin.add_child(geometry)
	var deck_mesh := BoxMesh.new()
	deck_mesh.size = Vector3(0.245, 0.055, 0.82)
	var deck_material := _material(Color("252b31"), 0.58, 0.12)
	_add_mesh(geometry, "Maple deck", deck_mesh, deck_material, Vector3.ZERO)
	var top_mesh := BoxMesh.new()
	top_mesh.size = Vector3(0.205, 0.009, 0.72)
	_add_mesh(geometry, "Grip tape", top_mesh, _material(Color("141a20"), 0.98), Vector3(0, 0.032, 0))
	var graphic := BoxMesh.new()
	graphic.size = Vector3(0.115, 0.006, 0.48)
	_add_mesh(geometry, "Deck graphic", graphic, _material(Color("d26e4a"), 0.72), Vector3(0, -0.031, 0))
	var graphic_line := BoxMesh.new()
	graphic_line.size = Vector3(0.014, 0.007, 0.46)
	_add_mesh(geometry, "Graphic stripe", graphic_line, _material(Color("e8c18a"), 0.64), Vector3(0, -0.035, 0))
	for z in [-0.25, 0.25]:
		var truck_mesh := BoxMesh.new()
		truck_mesh.size = Vector3(0.30, 0.055, 0.075)
		_add_mesh(geometry, "Aluminium truck", truck_mesh, _material(Color("a8b1b4"), 0.30, 0.82), Vector3(0, -0.068, z))
		for x in [-0.132, 0.132]:
			var wheel := CylinderMesh.new()
			wheel.top_radius = 0.066
			wheel.bottom_radius = 0.066
			wheel.height = 0.052
			wheel.radial_segments = 24
			var wheel_node := _add_mesh(geometry, "Urethane wheel", wheel, _material(Color("dfd4bd"), 0.50), Vector3(x, -0.12, z))
			wheel_node.rotation.z = PI * 0.5
			var hub := CylinderMesh.new()
			hub.top_radius = 0.023
			hub.bottom_radius = 0.023
			hub.height = 0.055
			hub.radial_segments = 16
			var hub_node := _add_mesh(geometry, "Wheel hub", hub, _material(Color("5d747b"), 0.34, 0.64), Vector3(x, -0.12, z))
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
					_setup_runner_foot_ik()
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
	var mapped_target_name := _get_stance_mapped_bone_name(target_name)
	if not hero_bones.has(mapped_target_name):
		return
	var target_index := int(hero_bones[mapped_target_name])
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
	pose_rotation = _apply_goofy_head_look(target_name, pose_rotation, target_index)
	hero_skeleton.set_bone_pose_rotation(target_index, pose_rotation)

func _blend_authored_bone_pose(source_name: String, target_name: String, weight: float) -> void:
	if not is_instance_valid(authored_animation_skeleton) or not is_instance_valid(hero_skeleton):
		return
	if not hero_bones.has(target_name):
		return
	var source_index := authored_animation_skeleton.find_bone(source_name)
	if source_index < 0:
		return
	var mapped_target_name := _get_stance_mapped_bone_name(target_name)
	if not hero_bones.has(mapped_target_name):
		return
	var target_index := int(hero_bones[mapped_target_name])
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
	var pre_basis := target_parent_rest.basis.inverse() * source_parent_rest.basis
	var post_basis := source_rest.basis.inverse() * source_parent_rest.basis.inverse() * target_parent_rest.basis * target_rest.basis
	var extracted_basis := pre_basis * authored_animation_skeleton.get_bone_pose(source_index).basis * post_basis
	var authored_rotation := _apply_goofy_head_look(target_name, extracted_basis.get_rotation_quaternion(), target_index)
	var current_rotation := hero_skeleton.get_bone_pose_rotation(target_index)
	hero_skeleton.set_bone_pose_rotation(target_index, current_rotation.slerp(authored_rotation, clampf(weight, 0.0, 1.0)))


func _update_runner_authored_animation_clip() -> void:
	if not authored_animation_ready or not is_instance_valid(authored_animation_player):
		return
	var clip_name := "skate-stand"
	var clip_speed := 1.0
	if grinding or trick_active or runner_trick_catch_locked:
		clip_name = "skate-grab"
	elif not runner_grounded:
		var airtime_progress := clampf(air_time / maxf(air_duration_estimate, 0.01), 0.0, 1.0)
		clip_name = "jump" if airtime_progress < 0.30 else "skate-air"
	elif pushing_requested:
		clip_name = "drive"
		clip_speed = 0.88
	elif absf(longitudinal_speed) > 0.5:
		clip_name = "skate"
	else:
		clip_name = "skate-stand"
	_play_authored_skate_animation(clip_name, 0.14, clip_speed)


func _apply_runner_authored_animation_pose() -> void:
	if not runner_mode_active or not authored_animation_ready or not is_instance_valid(authored_animation_player) or not authored_animation_player.is_playing() or not is_instance_valid(hero_skeleton):
		return
	# The authored Kenney cycle is a low-weight motion layer. The detailed
	# runner pose remains authoritative for foot placement, crouch depth,
	# trick flicks and grind alignment. These upper-body transfers add the
	# source clip's shoulder/torso/head timing without flattening those mechanics.
	var blend_weight := 0.14
	if trick_active or runner_trick_catch_locked or grinding:
		blend_weight = 0.08
	_blend_authored_bone_pose("root", "hips", blend_weight * 0.55)
	_blend_authored_bone_pose("torso", "spine1", blend_weight)
	_blend_authored_bone_pose("torso", "spine2", blend_weight * 0.45)
	_blend_authored_bone_pose("head", "head", blend_weight * 0.72)
	_blend_authored_bone_pose("arm-left", "leftarm", blend_weight * 0.32)
	_blend_authored_bone_pose("arm-right", "rightarm", blend_weight * 0.32)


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
	if (not pushing_requested and push_cycle <= 0.001) or not is_on_floor() or grinding:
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

func _process(delta: float) -> void:
	# The fall clip owns the full body during a bail. Reapplying the normal
	# runner stance on top of it was partially cancelling the fall motion.
	if bailed_state:
		_apply_authored_skate_animation_pose()
		_apply_goofy_stance_mirror()
		_set_runner_foot_ik_influence(left_foot_ik, 0.0)
		_set_runner_foot_ik_influence(right_foot_ik, 0.0)
		return
	if recovery_active:
		_apply_ground_getup_animation_pose()
		_apply_goofy_stance_mirror()
	elif runner_mode_active:
		_update_runner_authored_animation_clip()
		# The procedural runner rig is the sole visible animation layer. Blending
		# the hidden Kenney source rig here used to double-transform the same bones.
		_apply_runner_animation_pose(delta)
		if trick_active or runner_trick_catch_locked:
			_apply_air_trick_pose()
		_apply_goofy_stance_mirror()
		_update_runner_foot_ik()
	else:
		_apply_authored_skate_animation_pose()
		_apply_runner_skate_overlays()
		_apply_air_trick_pose()
		_apply_goofy_stance_mirror()
		_set_runner_foot_ik_influence(left_foot_ik, 0.0)
		_set_runner_foot_ik_influence(right_foot_ik, 0.0)


func _add_hero_bone_pose_offset(bone_name: String, euler: Vector3, blend: float) -> void:
	var mapped_bone_name := _get_stance_mapped_bone_name(bone_name)
	if not hero_bones.has(mapped_bone_name):
		return
	var index := int(hero_bones[mapped_bone_name])
	var current := hero_skeleton.get_bone_pose_rotation(index)
	var target := current * Quaternion.from_euler(euler)
	hero_skeleton.set_bone_pose_rotation(index, current.slerp(target, clampf(blend, 0.0, 1.0)))


func _apply_runner_riding_sway(delta: float) -> void:
	if not runner_grounded or grinding or trick_active or runner_trick_catch_locked:
		return
	if not using_imported_hero or not is_instance_valid(hero_skeleton):
		return
	var crouch := clampf(maxf(runner_crouch, runner_jump_preload * 0.48), 0.0, 1.0)
	var intensity := 1.0 - crouch * 0.55
	var phase := anim_clock * 2.05
	var sway := sin(phase) * intensity
	var bob := sin(phase * 2.0 + 0.45) * intensity
	var blend := 1.0 - exp(-18.0 * maxf(delta, 0.001))
	# Small, asynchronous pelvis/chest counter-rotation keeps the rider alive
	# without turning the stance into a walk or exaggerated balancing gesture.
	_add_hero_bone_pose_offset("hips", Vector3(0.012 * bob, 0.008 * sway, 0.022 * sway + steer_amount * 0.018), blend)
	_add_hero_bone_pose_offset("spine", Vector3(-0.010 * bob, -0.005 * sway, -0.019 * sway - steer_amount * 0.014), blend)
	_add_hero_bone_pose_offset("spine1", Vector3(-0.004 * bob, 0.003 * sway, -0.009 * sway), blend)
	_add_hero_bone_pose_offset("head", Vector3(0.002 * bob, -0.003 * sway, -0.006 * sway), blend)


func _apply_runner_compact_arm_pose() -> void:
	if not using_imported_hero or not is_instance_valid(hero_skeleton):
		return
	# The source rig is a T-pose: left +X and right -X. Opposite Z signs
	# rotate both upper arms down, close to the torso, instead of lifting them.
	var airborne := not runner_grounded
	var crouch := clampf(maxf(runner_crouch, runner_jump_preload * 0.48), 0.0, 1.0)
	if grinding and current_grind_style == "BLUNTSLIDE":
		# One arm opens over the nose while the other checks behind the hips,
		# matching the tail-heavy, off-axis balance of a blunt slide.
		_set_hero_bone_pose("leftarm", Vector3(-0.16, -0.12, -0.58), 0.94)
		_set_hero_bone_pose("rightarm", Vector3(-0.06, 0.22, 0.42), 0.94)
		_set_hero_bone_pose("leftforearm", Vector3(-0.20, 0.0, -0.22), 0.90)
		_set_hero_bone_pose("rightforearm", Vector3(-0.14, 0.0, 0.18), 0.90)
		return
	if grinding and current_grind_style == "BOARDSLIDE":
		# Arms stay low and asymmetrical: lead arm checks rotation, trailing
		# arm opens just enough to balance. Elbows remain flexed.
		_set_hero_bone_pose("leftarm", Vector3(-0.10, -0.10, -0.48), 0.94)
		_set_hero_bone_pose("rightarm", Vector3(-0.02, 0.14, 0.34), 0.94)
		_set_hero_bone_pose("leftforearm", Vector3(-0.24, 0.0, -0.18), 0.90)
		_set_hero_bone_pose("rightforearm", Vector3(-0.18, 0.0, 0.12), 0.90)
		return
	var arm_drop := 1.24 - crouch * 0.05
	if airborne:
		arm_drop = 1.12
	if grinding:
		arm_drop = 1.18
	var arm_counter := sin(anim_clock * 2.05) * 0.025 if runner_grounded else 0.0
	var elbow_bend := 0.16 if not airborne else 0.19
	_set_hero_bone_pose("leftarm", Vector3(-0.06, -0.025, -arm_drop + arm_counter), 1.0)
	_set_hero_bone_pose("rightarm", Vector3(-0.06, 0.025, arm_drop - arm_counter), 1.0)
	_set_hero_bone_pose("leftforearm", Vector3(-0.02, 0.0, -elbow_bend), 1.0)
	_set_hero_bone_pose("rightforearm", Vector3(-0.02, 0.0, elbow_bend), 1.0)

func finish_runner_trick() -> void:
	# Compute the exact completed trick orientation from its authored parameters.
	# Never wrap the previous rendered frame: that was the source of the visible
	# backwards snap when the catch happened between two process ticks.
	if not is_instance_valid(board):
		return
	board_spin.quaternion = _get_runner_trick_board_rotation(1.0)
	board.position.y = 0.18
	if absf(trick_spin) > 0.001 and is_instance_valid(skater_visual):
		skater_visual.rotation.y = runner_trick_start_visual_yaw + PI * trick_spin + steering_yaw * 0.45
	runner_trick_catch_locked = true


func begin_runner_trick_pose() -> void:
	if is_instance_valid(skater_visual):
		runner_trick_start_visual_yaw = skater_visual.rotation.y
	else:
		runner_trick_start_visual_yaw = _get_visual_stance_yaw()


func cancel_runner_trick_pose() -> void:
	runner_trick_catch_locked = false
	if is_instance_valid(skater_visual):
		skater_visual.rotation.y = runner_trick_start_visual_yaw

func _get_runner_trick_board_rotation(phase: float) -> Quaternion:
	var normalized_phase := clampf(phase, 0.0, 1.0)
	var rotation_progress := smoothstep(0.15, 0.65, normalized_phase)
	var flip_angle := TAU * trick_flip * rotation_progress
	var yaw_angle := (TAU * trick_shove + PI * trick_spin) * rotation_progress
	return Quaternion(Vector3.UP, yaw_angle + steering_yaw * 0.12) * Quaternion(Vector3.RIGHT, flip_angle)


func _apply_runner_skate_overlays() -> void:
	if not using_imported_hero or not is_instance_valid(hero_skeleton):
		return
	var crouch := clampf(maxf(runner_crouch, runner_jump_preload * 0.48), 0.0, 1.0)
	var delta := get_process_delta_time()
	var blend := 1.0 - exp(-16.0 * maxf(delta, 0.001))
	# Use the actual CharacterBody floor state in free-skate mode. runner_grounded
	# is owned by runner_game and remains stale when the free-skate controller runs.
	var grounded_for_pose := runner_grounded if runner_mode_active else is_on_floor()
	var airborne := not grounded_for_pose
	var air_phase := clampf(air_time / maxf(air_duration_estimate, 0.01), 0.0, 1.0) if airborne else 0.0
	var air_peak := sin(air_phase * PI)
	var pushing := (pushing_requested or push_cycle > 0.001) and grounded_for_pose and not grinding and crouch < 0.08
	var boardsliding := grinding and current_grind_style == "BOARDSLIDE"
	var bluntsliding := grinding and current_grind_style == "BLUNTSLIDE"

	# Clear temporary translations every frame; offsets are output, not accumulated state.
	_set_hero_bone_position_offset("rightupleg", Vector3.ZERO, blend)
	_set_hero_bone_position_offset("leftupleg", Vector3.ZERO, blend)
	_set_hero_bone_position_offset("rightfoot", Vector3.ZERO, blend)
	_set_hero_bone_position_offset("leftfoot", Vector3.ZERO, blend)
	_set_hero_bone_position_offset("hips", Vector3(0.0, -0.285 * crouch, 0.0), blend)

	if bluntsliding:
		# Tail-heavy seat slide: hips settle behind the front foot and the
		# trailing foot stays loaded over the raised tail of the board.
		var blunt_bob := sin(anim_clock * 8.0) * 0.018
		_set_hero_bone_position_offset("leftfoot", Vector3(0.0, 0.0, -0.18), 0.96)
		_set_hero_bone_position_offset("rightfoot", Vector3(0.0, 0.0, 0.12), 0.96)
		_set_hero_bone_pose("hips", Vector3(0.34 + blunt_bob, SKATE_STANCE_YAW * 0.64, -0.06), 0.96)
		_set_hero_bone_pose("spine", Vector3(0.14, -SKATE_STANCE_YAW * 0.25, 0.08), 0.90)
		_set_hero_bone_pose("spine1", Vector3(0.06, -0.10, 0.02), 0.82)
		_set_hero_bone_pose("head", Vector3(-0.04, -0.18, -0.02), 0.84)
		_set_hero_bone_pose("leftupleg", Vector3(-0.38, -0.18, 0.04), 0.96)
		_set_hero_bone_pose("rightupleg", Vector3(-0.22, 0.15, -0.04), 0.96)
		_set_hero_bone_pose("leftleg", Vector3(0.76, 0.0, 0.0), 0.98)
		_set_hero_bone_pose("rightleg", Vector3(0.54, 0.0, 0.0), 0.96)
		_set_hero_bone_pose("leftfoot", Vector3(-0.30, 0.14, 0.04), 0.94)
		_set_hero_bone_pose("rightfoot", Vector3(-0.18, -0.12, -0.04), 0.94)
		_set_hero_bone_pose("leftarm", Vector3(-0.15, -0.10, -0.48), 0.88)
		_set_hero_bone_pose("rightarm", Vector3(-0.05, 0.16, 0.38), 0.88)
		_set_hero_bone_pose("leftforearm", Vector3(-0.20, 0.0, -0.18), 0.82)
		_set_hero_bone_pose("rightforearm", Vector3(-0.16, 0.0, 0.14), 0.82)
	elif boardsliding:
		# Boardslide: the centre of the deck bears on the rail. Feet straddle
		# the deck length; hips and shoulders counter-rotate to spot down the rail.
		_set_hero_bone_position_offset("leftupleg", Vector3(0.0, 0.0, -0.13), 0.96)
		_set_hero_bone_position_offset("rightupleg", Vector3(0.0, 0.0, 0.13), 0.96)
		_set_hero_bone_position_offset("leftfoot", Vector3(0.0, 0.0, -0.24), 0.98)
		_set_hero_bone_position_offset("rightfoot", Vector3(0.0, 0.0, 0.24), 0.98)
		_set_hero_bone_pose("hips", Vector3(0.24, SKATE_STANCE_YAW * 0.88, -0.045), 0.94)
		_set_hero_bone_pose("spine", Vector3(0.17, -SKATE_STANCE_YAW * 0.52, 0.10), 0.90)
		_set_hero_bone_pose("spine1", Vector3(0.07, -0.12, 0.035), 0.78)
		_set_hero_bone_pose("head", Vector3(-0.035, -0.22, -0.025), 0.82)
		_set_hero_bone_pose("leftupleg", Vector3(-0.30, -0.20, 0.045), 0.96)
		_set_hero_bone_pose("rightupleg", Vector3(-0.27, 0.16, -0.045), 0.96)
		_set_hero_bone_pose("leftleg", Vector3(0.66, 0.0, 0.0), 0.98)
		_set_hero_bone_pose("rightleg", Vector3(0.62, 0.0, 0.0), 0.98)
		_set_hero_bone_pose("leftfoot", Vector3(-0.28, 0.16, 0.035), 0.94)
		_set_hero_bone_pose("rightfoot", Vector3(-0.24, -0.12, -0.035), 0.94)
		_set_hero_bone_pose("leftarm", Vector3(-0.10, -0.04, -0.30), 0.82)
		_set_hero_bone_pose("rightarm", Vector3(-0.08, 0.04, 0.30), 0.82)
	elif grinding:
		# 50-50: both trucks remain loaded; the feet stay above the two trucks.
		# This differs from a boardslide, where the deck centre bears on the rail.
		var grind_bob := sin(anim_clock * 8.0) * 0.025
		_set_hero_bone_position_offset("leftfoot", Vector3(0.0, 0.0, -0.10), 0.94)
		_set_hero_bone_position_offset("rightfoot", Vector3(0.0, 0.0, 0.10), 0.94)
		_set_hero_bone_pose("hips", Vector3(0.27 + grind_bob, SKATE_STANCE_YAW * 0.70, -steer_amount * 0.035), 0.90)
		_set_hero_bone_pose("spine", Vector3(0.20 - grind_bob * 0.5, -SKATE_STANCE_YAW * 0.20, steer_amount * 0.06), 0.86)
		_set_hero_bone_pose("head", Vector3(-0.025, -steer_amount * 0.10, 0.0), 0.80)
		_set_hero_bone_pose("leftupleg", Vector3(-0.28, -0.16, 0.025), 0.92)
		_set_hero_bone_pose("rightupleg", Vector3(-0.30, 0.13, -0.025), 0.92)
		_set_hero_bone_pose("leftleg", Vector3(0.68, 0.0, 0.0), 0.94)
		_set_hero_bone_pose("rightleg", Vector3(0.64, 0.0, 0.0), 0.94)
		_set_hero_bone_pose("leftfoot", Vector3(-0.30, 0.16, 0.025), 0.90)
		_set_hero_bone_pose("rightfoot", Vector3(-0.28, -0.12, -0.025), 0.90)
		_set_hero_bone_pose("leftarm", Vector3(-0.10, -0.05, -0.52), 0.78)
		_set_hero_bone_pose("rightarm", Vector3(-0.08, 0.05, 0.48), 0.78)
		_set_hero_bone_pose("leftforearm", Vector3(-0.12, 0.0, -0.35), 0.72)
		_set_hero_bone_pose("rightforearm", Vector3(-0.12, 0.0, 0.32), 0.72)
	elif crouch > 0.015:
		# A controlled athletic load only during explicit preload_amount, not while cruising.
		var thigh := -0.22 - crouch * 0.56
		var knee := 0.16 + crouch * 1.18
		var ankle := -thigh - knee
		_set_hero_bone_pose("hips", Vector3(0.18 + crouch * 0.22, SKATE_STANCE_YAW * 0.68, -0.025), 0.88)
		_set_hero_bone_pose("spine", Vector3(0.22 + crouch * 0.42, -SKATE_STANCE_YAW * 0.20, 0.025), 0.84)
		_set_hero_bone_pose("spine1", Vector3(0.09 + crouch * 0.15, -SKATE_STANCE_YAW * 0.08, 0.0), 0.72)
		_set_hero_bone_pose("head", Vector3(0.03 + crouch * 0.07, 0.0, 0.0), 0.66)
		_set_hero_bone_pose("leftarm", Vector3(-0.12 - crouch * 0.12, 0.0, -0.18 - crouch * 0.08), 0.76)
		_set_hero_bone_pose("rightarm", Vector3(0.12 + crouch * 0.10, 0.0, 0.18 + crouch * 0.08), 0.76)
		_set_hero_bone_pose("leftforearm", Vector3(-0.12 - crouch * 0.08, 0.0, -0.10), 0.68)
		_set_hero_bone_pose("rightforearm", Vector3(-0.12 - crouch * 0.08, 0.0, 0.10), 0.68)
		_set_hero_bone_pose("leftupleg", Vector3(thigh, -0.20, 0.02), 0.96)
		_set_hero_bone_pose("rightupleg", Vector3(thigh, 0.16, -0.02), 0.96)
		_set_hero_bone_pose("leftleg", Vector3(knee, 0.0, 0.0), 0.98)
		_set_hero_bone_pose("rightleg", Vector3(knee, 0.0, 0.0), 0.98)
		_set_hero_bone_pose("leftfoot", Vector3(ankle, 0.16, 0.025), 0.90)
		_set_hero_bone_pose("rightfoot", Vector3(ankle, -0.12, -0.025), 0.90)
		_set_hero_bone_pose("leftarm", Vector3(-0.12, -0.03, -0.16), 0.76)
		_set_hero_bone_pose("rightarm", Vector3(-0.12, 0.03, 0.16), 0.76)
	elif pushing:
		# Regular: left/front stays planted on the deck; right/rear reaches down,
		# plants behind the rider, drives, folds, then returns. Goofy mirrors this.
		var phase := fposmod(push_cycle, 1.0)
		var swing := smoothstep(0.02, 0.14, phase) * (1.0 - smoothstep(0.22, 0.30, phase))
		var drive := smoothstep(0.24, 0.38, phase) * (1.0 - smoothstep(0.56, 0.70, phase))
		var recover := smoothstep(0.64, 0.78, phase) * (1.0 - smoothstep(0.88, 0.98, phase))
		var side_sign := 1.0 if push_side > 0.0 else -1.0
		var active_thigh := -0.18 - swing * 0.52 - drive * 0.26 + recover * 0.18
		var active_knee := 0.24 + swing * 0.72 + drive * 0.46 + recover * 0.34
		var active_ankle := -active_thigh - active_knee + drive * 0.14
		var active_thigh_y := side_sign * (0.14 + swing * 0.16 - drive * 0.10)
		var active_thigh_z := side_sign * (0.025 + swing * 0.18 + drive * 0.14)
		var active_foot_y := -side_sign * (0.12 + swing * 0.10 + drive * 0.08)
		if side_sign > 0.0:
			_set_hero_bone_pose("leftupleg", Vector3(-0.18, -0.20, 0.02), 0.90)
			_set_hero_bone_pose("leftleg", Vector3(0.28, 0.0, 0.0), 0.92)
			_set_hero_bone_pose("leftfoot", Vector3(-0.08, 0.16, 0.025), 0.90)
			_set_hero_bone_pose("rightupleg", Vector3(active_thigh, active_thigh_y, active_thigh_z), 0.96)
			_set_hero_bone_pose("rightleg", Vector3(active_knee, 0.0, 0.0), 0.96)
			_set_hero_bone_pose("rightfoot", Vector3(active_ankle, active_foot_y, -0.025), 0.94)
			_set_hero_bone_position_offset("rightfoot", Vector3(0.0, -0.11 * drive, 0.20 * drive), 0.94)
		else:
			_set_hero_bone_pose("rightupleg", Vector3(-0.18, 0.16, -0.02), 0.90)
			_set_hero_bone_pose("rightleg", Vector3(0.28, 0.0, 0.0), 0.92)
			_set_hero_bone_pose("rightfoot", Vector3(-0.08, -0.12, -0.025), 0.90)
			_set_hero_bone_pose("leftupleg", Vector3(active_thigh, active_thigh_y, active_thigh_z), 0.96)
			_set_hero_bone_pose("leftleg", Vector3(active_knee, 0.0, 0.0), 0.96)
			_set_hero_bone_pose("leftfoot", Vector3(active_ankle, active_foot_y, 0.025), 0.94)
			_set_hero_bone_position_offset("leftfoot", Vector3(0.0, -0.11 * drive, 0.20 * drive), 0.94)
		_set_hero_bone_pose("hips", Vector3(0.19 + drive * 0.08, SKATE_STANCE_YAW * 0.70, -side_sign * (0.045 + drive * 0.055)), 0.52)
		_set_hero_bone_pose("spine", Vector3(0.24 - drive * 0.06, -SKATE_STANCE_YAW * 0.22, side_sign * 0.07), 0.44)
		_set_hero_bone_pose("leftarm", Vector3(-0.12 + side_sign * drive * 0.08, -0.05, -0.18 + side_sign * drive * 0.12), 0.44)
		_set_hero_bone_pose("rightarm", Vector3(0.10 - side_sign * drive * 0.06, 0.05, 0.18 - side_sign * drive * 0.12), 0.44)
	elif airborne:
		# Ollie: load, tail release, front-foot slide, tuck, catch and compression.
		# Regular stance uses left/front and right/rear; goofy mirrors after pose.
		var preload_amount := clampf(runner_jump_preload, 0.0, 1.0)
		var pop_progress := 1.0 - clampf(pop_clock / 0.16, 0.0, 1.0)
		var pop_snap := sin(pop_progress * PI) if pop_clock > 0.0 else 0.0
		var pop_extension := maxf(
			smoothstep(0.08, 0.20, air_phase) * (1.0 - smoothstep(0.26, 0.40, air_phase)),
			pop_snap
		)
		var front_slide := smoothstep(0.10, 0.43, air_phase) * (1.0 - smoothstep(0.70, 0.90, air_phase))
		var landing := maxf(smoothstep(0.78, 1.0, air_phase), landing_pose_clock / 0.18)
		var tuck := air_peak
		var front_thigh := -0.18 - preload_amount * 0.14 - front_slide * 0.34 - tuck * 0.30 + landing * 0.12
		var front_knee := 0.24 + preload_amount * 0.64 + tuck * 0.78 - landing * 0.18
		var rear_thigh := -0.20 - preload_amount * 0.16 - tuck * 0.38 + landing * 0.10
		var rear_knee := 0.22 + preload_amount * 0.58 + tuck * 0.72 - landing * 0.16
		# Tail leg extends without driving its knee through a locked angle.
		rear_thigh = lerpf(rear_thigh, 0.18, pop_extension)
		rear_knee = lerpf(rear_knee, 0.12, pop_extension)
		_set_hero_bone_position_offset("hips", Vector3(0.0, -0.07 * preload_amount + 0.025 * pop_extension + 0.025 * landing, 0.0), 0.88)
		_set_hero_bone_position_offset("leftupleg", Vector3(0.0, 0.0, -0.11 * front_slide), 0.88)
		_set_hero_bone_position_offset("leftfoot", Vector3(0.0, 0.0, -0.08 * front_slide), 0.88)
		_set_hero_bone_position_offset("rightfoot", Vector3(0.0, -0.045 * pop_extension, 0.0), 0.86)
		_set_hero_bone_pose("hips", Vector3(0.18 + tuck * 0.08 + landing * 0.05, SKATE_STANCE_YAW * 0.62, -steer_amount * 0.05), 0.82)
		_set_hero_bone_pose("leftupleg", Vector3(front_thigh, -0.20 - front_slide * 0.08, 0.025 + front_slide * 0.035), 0.88)
		_set_hero_bone_pose("rightupleg", Vector3(rear_thigh, 0.16, -0.025), 0.88)
		_set_hero_bone_pose("leftleg", Vector3(front_knee, 0.0, 0.0), 0.90)
		_set_hero_bone_pose("rightleg", Vector3(rear_knee, 0.0, 0.0), 0.90)
		_set_hero_bone_pose("leftfoot", Vector3(-front_thigh - front_knee, 0.16 - front_slide * 0.10, 0.035), 0.88)
		_set_hero_bone_pose("rightfoot", Vector3(-rear_thigh - rear_knee + pop_extension * 0.10, -0.12, -0.035), 0.88)
		_set_hero_bone_pose("leftarm", Vector3(-0.04 - tuck * 0.06, -0.03 - steer_amount * 0.03, -0.13 - tuck * 0.08), 0.76)
		_set_hero_bone_pose("rightarm", Vector3(-0.04 - tuck * 0.06, 0.03 + steer_amount * 0.03, 0.13 + tuck * 0.08), 0.76)
		_set_hero_bone_pose("leftforearm", Vector3(-0.10 - tuck * 0.08, 0.0, -0.08), 0.72)
		_set_hero_bone_pose("rightforearm", Vector3(-0.10 - tuck * 0.08, 0.0, 0.08), 0.72)
	else:
		if hero_bones.has("hips"):
			var hips_index := int(hero_bones["hips"])
			var hips_rest := hero_skeleton.get_bone_rest(hips_index)
			hero_skeleton.set_bone_pose_position(hips_index,
				hero_skeleton.get_bone_pose_position(hips_index).lerp(hips_rest.origin, blend))


func _apply_runner_animation_pose(delta: float) -> void:
	if not using_imported_hero or not is_instance_valid(hero_skeleton):
		return
	var blend := 1.0 - exp(-24.0 * maxf(delta, 0.001))
	var air_phase := clampf(air_time / maxf(air_duration_estimate, 0.01), 0.0, 1.0)
	var air_arc := sin(air_phase * PI) if not runner_grounded else 0.0
	var preload_phase := clampf(runner_jump_preload, 0.0, 1.0)
	var pop := clampf(runner_jump_pop, 0.0, 1.0)
	var landing := clampf(runner_jump_catch, 0.0, 1.0)
	var preload_load := clampf(preload_phase, 0.0, 1.0)
	var crouch_load := smoothstep(0.0, 1.0, clampf(runner_crouch, 0.0, 1.0))
	var speed_ratio := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
	var idle_riding := runner_grounded and not pushing_requested and not trick_active and not grinding
	var rider_sway := sin(anim_clock * 2.05) * 0.025 if idle_riding else 0.0

	# Upright rolling stance: no duck/low-sign squat. Ollie preload only adds
	# a small knee/hip load so the tail pop still reads without lowering the body.
	var hips_position := Vector3(0.0, -0.045 * preload_load + (sin(anim_clock * 2.05) * 0.008 if idle_riding else 0.0), 0.0)
	var hips_rotation := Vector3(0.18 + preload_load * 0.08, SKATE_STANCE_YAW * 0.72, -steer_amount * 0.15 + rider_sway)
	var spine_rotation := Vector3(0.14 + preload_load * 0.06, -SKATE_STANCE_YAW * 0.20, steer_amount * 0.12 - rider_sway * 0.55)
	var spine1_rotation := Vector3(0.065, -0.035, steer_amount * 0.035)
	var head_rotation := Vector3(-0.025, -steer_amount * 0.10 - rider_sway * 0.18, -steer_amount * 0.025)
	var left_arm := Vector3(-0.05, -0.035, -1.10 + rider_sway)
	var right_arm := Vector3(-0.05, 0.035, 1.10 - rider_sway)
	var left_shoulder := Vector3(0.035, -0.02, -0.10 - rider_sway * 0.18)
	var right_shoulder := Vector3(-0.035, 0.02, 0.10 + rider_sway * 0.18)
	var left_forearm := Vector3(-0.08, 0.0, -0.43)
	var right_forearm := Vector3(-0.08, 0.0, 0.43)
	var left_thigh := Vector3(-0.18, -0.19, 0.025)
	var right_thigh := Vector3(-0.18, 0.16, -0.025)
	var left_knee := Vector3(0.30, 0.0, 0.0)
	var right_knee := Vector3(0.30, 0.0, 0.0)
	var left_foot := Vector3(-0.31, 0.16, 0.025)
	var right_foot := Vector3(-0.30, -0.12, -0.025)
	var left_foot_offset := Vector3.ZERO
	var right_foot_offset := Vector3.ZERO
	var left_leg_offset := Vector3.ZERO
	var right_leg_offset := Vector3.ZERO

	if grinding:
		var grind_bob := sin(anim_clock * 8.0) * 0.025
		hips_rotation.x = 0.32 + grind_bob
		spine_rotation.x = 0.30 - grind_bob * 0.5
		left_thigh.x = -0.37
		right_thigh.x = -0.37
		left_knee.x = 0.76
		right_knee.x = 0.76
		left_arm.z = -0.88
		right_arm.z = 0.68
		left_forearm.z = -0.48
		right_forearm.z = 0.36
		if current_grind_style == "BOARDSLIDE":
			# Rotate the pelvis across the rail; the head spots forward and the
			# feet stay planted near opposite deck edges.
			hips_rotation.y = SKATE_STANCE_YAW + PI * 0.5
			spine_rotation.y = -0.34
			head_rotation.y = -0.16
			left_thigh.y = -0.26
			right_thigh.y = 0.26
			left_thigh.z = -0.26
			right_thigh.z = 0.26
			left_knee.x = 0.62
			right_knee.x = 0.62
			left_foot_offset.z = -0.12
			right_foot_offset.z = 0.12
			left_arm.z = -1.02
			right_arm.z = 1.02
			left_forearm.z = -0.56
			right_forearm.z = 0.56
		else:
			# 50-50 keeps both feet over the trucks and the deck parallel to rail.
			hips_rotation.y = SKATE_STANCE_YAW * 0.72
			left_thigh.y = -0.12
			right_thigh.y = 0.10
	elif (not runner_grounded or preload_phase > 0.01) and not trick_active:
		# Regular stance: left/front slides toward the nose; right/rear snaps
		# the tail, then folds. Neither knee is allowed to hyperextend.
		var front_slide := smoothstep(0.10, 0.43, air_phase) * (1.0 - smoothstep(0.70, 0.90, air_phase))
		var front_thigh := -0.18 - preload_phase * 0.14 - front_slide * 0.34 - air_arc * 0.30 + landing * 0.12
		var front_knee := 0.34 + preload_phase * 0.10 + air_arc * 0.52 + landing * 0.20
		var rear_thigh := -0.18 - preload_phase * 0.16 - air_arc * 0.38 + landing * 0.12
		var rear_knee := 0.34 + preload_phase * 0.12 + air_arc * 0.48 + landing * 0.18
		rear_thigh = lerpf(rear_thigh, 0.20, pop)
		rear_knee = lerpf(rear_knee, 0.12, pop)
		hips_position.y = -0.045 * preload_phase + 0.025 * pop + 0.025 * landing
		hips_rotation.x = 0.20 + 0.14 * preload_phase + 0.15 * air_arc - 0.10 * pop + 0.08 * landing
		spine_rotation.x = 0.15 + 0.10 * preload_phase + 0.08 * air_arc
		spine_rotation.y = -0.10 * steer_amount
		left_arm = Vector3(-0.12 - preload_phase * 0.08, -0.06 - air_arc * 0.08, -0.76 - air_arc * 0.18)
		right_arm = Vector3(-0.10 - preload_phase * 0.08, 0.06 + air_arc * 0.08, 0.76 + air_arc * 0.18)
		left_forearm = Vector3(-0.14, 0.0, -0.46)
		right_forearm = Vector3(-0.14, 0.0, 0.46)
		left_thigh.x = front_thigh
		left_thigh.y = -0.19 - front_slide * 0.08
		right_thigh.x = rear_thigh
		right_thigh.y = 0.16
		left_knee.x = front_knee
		right_knee.x = rear_knee
		left_foot.x = -front_thigh - front_knee
		right_foot.x = -rear_thigh - rear_knee + pop * 0.10
		left_foot_offset.z = -0.18 * front_slide
		right_foot_offset.y = air_arc * 0.10
		left_foot_offset.y = air_arc * 0.10
		left_arm.z = lerpf(left_arm.z, -0.66, preload_phase)
		right_arm.z = lerpf(right_arm.z, 0.66, preload_phase)
		left_forearm.z = lerpf(left_forearm.z, -0.58, preload_phase)
		right_forearm.z = lerpf(right_forearm.z, 0.58, preload_phase)
	elif pushing_requested:
		# Eight explicit skate-push phases. The support foot remains on the deck;
		# only the rear foot leaves it, plants, drives, releases and returns.
		var push_phase := fposmod(push_cycle, 1.0)
		var weight_shift := smoothstep(0.00, 0.06, push_phase) * (1.0 - smoothstep(0.10, 0.16, push_phase))
		var unload := smoothstep(0.10, 0.16, push_phase) * (1.0 - smoothstep(0.18, 0.24, push_phase))
		var backswing := smoothstep(0.18, 0.25, push_phase) * (1.0 - smoothstep(0.28, 0.34, push_phase))
		var planted_drive := smoothstep(0.30, 0.38, push_phase) * (1.0 - smoothstep(0.52, 0.62, push_phase))
		var toe_off := smoothstep(0.56, 0.64, push_phase) * (1.0 - smoothstep(0.64, 0.70, push_phase))
		var leg_return := smoothstep(0.64, 0.72, push_phase) * (1.0 - smoothstep(0.78, 0.84, push_phase))
		var deck_replant := smoothstep(0.78, 0.84, push_phase) * (1.0 - smoothstep(0.86, 0.91, push_phase))
		var inertia := smoothstep(0.88, 0.94, push_phase)
		var side_sign := 1.0 if push_side > 0.0 else -1.0
		var active_thigh := -0.18 - unload * 0.22 - backswing * 0.50 - planted_drive * 0.60 + toe_off * 0.12 + leg_return * 0.34 + deck_replant * 0.10
		var active_knee := 0.30 + unload * 0.42 + backswing * 0.58 + planted_drive * 0.10 + toe_off * 0.62 + leg_return * 0.72 + deck_replant * 0.10
		var active_ankle := -active_thigh - active_knee + planted_drive * 0.20 - toe_off * 0.08
		var foot_lift := unload * 0.10 + backswing * 0.14 + toe_off * 0.12 + leg_return * 0.18 - deck_replant * 0.10
		var foot_travel := -backswing * 0.12 + planted_drive * 0.24 - toe_off * 0.02 - leg_return * 0.16 - deck_replant * 0.04
		var active_foot_offset := Vector3(0.0, foot_lift, foot_travel)
		if side_sign > 0.0:
			right_thigh.x = lerpf(active_thigh, -0.18, inertia)
			right_thigh.y = 0.16 + backswing * 0.10 - planted_drive * 0.08
			right_knee.x = lerpf(active_knee, 0.30, inertia)
			right_foot.x = lerpf(active_ankle, -0.30, inertia)
			right_foot_offset = active_foot_offset * (1.0 - inertia)
		else:
			left_thigh.x = lerpf(active_thigh, -0.18, inertia)
			left_thigh.y = -0.19 - backswing * 0.10 + planted_drive * 0.08
			left_knee.x = lerpf(active_knee, 0.30, inertia)
			left_foot.x = lerpf(active_ankle, -0.31, inertia)
			left_foot_offset = active_foot_offset * (1.0 - inertia)
		# The pelvis loads the support side before plant, rises through drive,
		# then recentres as the returning foot reaches the deck.
		hips_position.x = side_sign * (0.045 * weight_shift + 0.055 * planted_drive - 0.035 * leg_return)
		hips_rotation.z = side_sign * (0.055 * weight_shift + 0.075 * planted_drive - 0.035 * leg_return)
		spine_rotation.z = -side_sign * (0.035 * weight_shift + 0.060 * planted_drive)
		left_arm.z -= side_sign * (0.05 * weight_shift + 0.12 * planted_drive)
		right_arm.z += side_sign * (0.05 * weight_shift + 0.12 * planted_drive)
		# Phase 8 is rolling inertia: both shoes are back on the deck and only
		# subtle asynchronous balance motion remains; it is not a walk cycle.
		if inertia > 0.01:
			var balance := sin(anim_clock * 2.0) * 0.018 * inertia
			hips_position.x *= 1.0 - inertia
			hips_rotation.z = lerpf(hips_rotation.z, balance, inertia)
			spine_rotation.z = lerpf(spine_rotation.z, -balance * 0.55, inertia)
	else:
		hips_rotation.x += speed_ratio * 0.035

	if runner_trick_catch_locked and not runner_grounded:
		hips_position.y = maxf(hips_position.y, -0.04)
		hips_rotation.x = maxf(hips_rotation.x, 0.34)
		left_knee.x = maxf(left_knee.x, 0.78)
		right_knee.x = maxf(right_knee.x, 0.78)

	# The imported skate clips are blended every frame, so crouch must be
	# applied to the final retargeted pose, not only to the hidden source rig.
	# This gives the down-swipe a visible hips drop, deep knee bend and chest
	# counter-lean while both feet stay planted over the deck.
	if runner_grounded and crouch_load > 0.01 and not grinding and preload_phase <= 0.01:
		hips_position.y -= 0.34 * crouch_load
		hips_rotation.x += 0.25 * crouch_load
		spine_rotation.x += 0.30 * crouch_load
		spine_rotation.z += 0.035 * crouch_load
		left_thigh.x -= 0.46 * crouch_load
		right_thigh.x -= 0.46 * crouch_load
		left_knee.x += 1.08 * crouch_load
		right_knee.x += 1.08 * crouch_load
		left_foot.x -= 0.62 * crouch_load
		right_foot.x -= 0.62 * crouch_load
		left_arm.x -= 0.08 * crouch_load
		right_arm.x -= 0.08 * crouch_load
		left_forearm.z = lerpf(left_forearm.z, -0.56, crouch_load)
		right_forearm.z = lerpf(right_forearm.z, 0.56, crouch_load)

	_set_hero_bone_position_offset("hips", hips_position, blend)
	_set_hero_bone_position_offset("leftupleg", left_leg_offset, blend)
	_set_hero_bone_position_offset("rightupleg", right_leg_offset, blend)
	_set_hero_bone_position_offset("leftfoot", left_foot_offset, blend)
	_set_hero_bone_position_offset("rightfoot", right_foot_offset, blend)
	_set_hero_bone_pose("hips", hips_rotation, blend)
	_set_hero_bone_pose("spine", spine_rotation, blend)
	_set_hero_bone_pose("spine1", spine1_rotation, blend)
	_set_hero_bone_pose("spine2", Vector3(-0.035, -hips_rotation.y * 0.10, rider_sway * 0.18), blend)
	_set_hero_bone_pose("neck", Vector3(-0.025, head_rotation.y * 0.35, 0.0), blend)
	_set_hero_bone_pose("head", head_rotation, blend)
	_set_hero_bone_pose("leftshoulder", left_shoulder, blend)
	_set_hero_bone_pose("rightshoulder", right_shoulder, blend)
	_set_hero_bone_pose("leftarm", left_arm, blend)
	_set_hero_bone_pose("rightarm", right_arm, blend)
	_set_hero_bone_pose("leftforearm", left_forearm, blend)
	_set_hero_bone_pose("rightforearm", right_forearm, blend)
	_set_hero_bone_pose("lefthand", Vector3.ZERO, blend)
	_set_hero_bone_pose("righthand", Vector3.ZERO, blend)
	_set_hero_bone_pose("leftupleg", left_thigh, blend)
	_set_hero_bone_pose("rightupleg", right_thigh, blend)
	_set_hero_bone_pose("leftleg", left_knee, blend)
	_set_hero_bone_pose("rightleg", right_knee, blend)
	_set_hero_bone_pose("leftfoot", left_foot, blend)
	_set_hero_bone_pose("rightfoot", right_foot, blend)
	_set_hero_bone_pose("lefttoebase", Vector3(0.02, 0.0, 0.0), blend)
	_set_hero_bone_pose("righttoebase", Vector3(0.02, 0.0, 0.0), blend)


func _apply_air_trick_pose() -> void:
	if (not trick_active and not runner_trick_catch_locked) or not using_imported_hero or not is_instance_valid(hero_skeleton):
		return

	# All tricks share real event timing, but front-foot flick and rear-foot scoop
	# are independent actions. No body segment inherits the board's spin.
	var phase := 1.0 if runner_trick_catch_locked and not trick_active else clampf(trick_clock / maxf(trick_duration, 0.01), 0.0, 1.0)
	var preload_phase := 1.0 - smoothstep(0.0, 0.25, phase)
	var pop := smoothstep(0.04, 0.14, phase) * (1.0 - smoothstep(0.22, 0.30, phase))
	var flick_scoop := smoothstep(0.25, 0.31, phase) * (1.0 - smoothstep(0.41, 0.48, phase))
	var air := smoothstep(0.44, 0.50, phase) * (1.0 - smoothstep(0.72, 0.78, phase))
	var catch_phase := smoothstep(0.74, 0.86, phase)
	var landing := smoothstep(0.90, 1.0, phase)
	# Body yaw is a real part of backside 180 / 360 Ollie, not just a deck spin.
	# Rotate the character root continuously so the rider does not snap at catch.
	if is_instance_valid(skater_visual) and absf(trick_spin) > 0.001:
		var body_spin_progress := smoothstep(0.15, 0.65, phase)
		var body_spin_yaw := runner_trick_start_visual_yaw + PI * trick_spin * body_spin_progress + steering_yaw * 0.45 * body_spin_progress
		skater_visual.rotation.y = body_spin_yaw

	var flip_direction := signf(trick_flip)
	var shove_direction := signf(trick_shove)
	var spin_direction := signf(trick_spin)
	var flick := flick_scoop * absf(trick_flip)
	var scoop := flick_scoop * absf(trick_shove)
	var counter := sin(phase * TAU)
	var arm_counter := counter * 0.24 * air
	var tuck := air

	# The pelvis leads with the pop; the chest and head counter the board
	# instead of copying its flip or shove rotation.
	_set_hero_bone_position_offset("hips", Vector3(
		-shove_direction * (air * 0.02 + scoop * 0.015),
		-0.075 * preload_phase + 0.035 * pop + 0.025 * landing,
		shove_direction * air * 0.02
	), 0.88)
	_set_hero_bone_pose("hips", Vector3(
		deg_to_rad(16.0) + preload_phase * deg_to_rad(4.0) + air * deg_to_rad(14.0) + catch_phase * deg_to_rad(4.0) + landing * deg_to_rad(3.0) - pop * deg_to_rad(6.0),
		SKATE_STANCE_YAW * 0.60 + arm_counter * spin_direction * 0.42 + shove_direction * scoop * 0.10,
		-shove_direction * (air * 0.08 + scoop * 0.045)
	), 0.88)
	_set_hero_bone_pose("spine", Vector3(
		deg_to_rad(15.0) + preload_phase * deg_to_rad(2.0) + tuck * deg_to_rad(8.0) - catch_phase * deg_to_rad(2.0),
		-SKATE_STANCE_YAW * 0.22 - arm_counter * spin_direction * 0.48 - shove_direction * scoop * 0.06,
		shove_direction * air * 0.075
	), 0.84)
	_set_hero_bone_pose("spine1", Vector3(deg_to_rad(5.0) + tuck * 0.10, -arm_counter * spin_direction * 0.30, 0.0), 0.78)
	_set_hero_bone_pose("head", Vector3(-0.04, -arm_counter * spin_direction * 0.78, -shove_direction * air * 0.055), 0.84)

	# Arms counterbalance the board; elbows remain flexed.
	_set_hero_bone_pose("leftarm", Vector3(-0.10 - flick_scoop * 0.05, arm_counter, -0.30 - air * deg_to_rad(20.0) - preload_phase * 0.06), 0.84)
	_set_hero_bone_pose("rightarm", Vector3(-0.08 - flick_scoop * 0.05, -arm_counter, 0.30 + air * deg_to_rad(20.0) + preload_phase * 0.06), 0.84)
	_set_hero_bone_pose("leftforearm", Vector3(-0.12 - air * 0.12, 0.0, -0.26 - air * 0.08), 0.80)
	_set_hero_bone_pose("rightforearm", Vector3(-0.12 - air * 0.12, 0.0, 0.26 + air * 0.08), 0.80)

	# In regular stance the front foot is LEFT for BOTH kickflip and heelflip.
	# Their difference is the toe/heel action, not a different flicking leg.
	# The rear RIGHT foot drives the tail and performs the scoop.
	var left_thigh := -0.24 - preload_phase * 0.12 - pop * 0.08 - tuck * deg_to_rad(38.0) + landing * 0.08
	var right_thigh := -0.22 - preload_phase * 0.10 - pop * 0.12 - tuck * deg_to_rad(38.0) + landing * 0.08
	var left_thigh_y := -0.20 - shove_direction * (air * 0.10 + scoop * 0.12)
	var right_thigh_y := 0.16 + shove_direction * (air * 0.12 + scoop * 0.16)
	var left_foot_y := 0.16
	var right_foot_y := -0.12
	var left_foot_pitch := -0.14 - air * 0.10 + landing * 0.12
	var right_foot_pitch := -0.14 - air * 0.10 + landing * 0.12
	var left_foot_roll := 0.025
	var right_foot_roll := -0.025
	var left_toe_pitch := 0.02
	var right_toe_pitch := 0.02
	var left_knee := 0.34 + tuck * deg_to_rad(70.0) + catch_phase * 0.18 + landing * 0.16
	var right_knee := 0.34 + tuck * deg_to_rad(70.0) + catch_phase * 0.18 + landing * 0.16

	# Tail pop extends the rear hip while retaining a safe amount of knee flexion.
	right_thigh += pop * 0.14
	right_knee = lerpf(right_knee, 0.14, pop)
	right_foot_pitch += pop * 0.12

	if flip_direction > 0.0:
		# Kickflip: front shoe flicks from the toe-side edge.
		left_thigh -= flick * 0.16
		left_knee += flick * 0.20
		left_thigh_y -= flick * 0.16
		left_foot_pitch += flick * 0.34
		left_foot_y += flick * 0.14
		left_foot_roll -= flick * 0.16
		left_toe_pitch += flick * 0.30
		right_thigh += flick * 0.06
		right_knee += flick * 0.12
	elif flip_direction < 0.0:
		# Heelflip: same front leg, heel leads with opposite ankle dorsiflexion
		# and shoe roll; this is not merely a negative kickflip board rotation.
		left_thigh -= flick * 0.10
		left_knee += flick * 0.14
		left_thigh_y += flick * 0.13
		left_foot_pitch -= flick * 0.31
		left_foot_y -= flick * 0.12
		left_foot_roll += flick * 0.17
		left_toe_pitch -= flick * 0.24
		right_thigh += flick * 0.04
		right_knee += flick * 0.10

	# Shove-only and Tre Flip use the rear foot for scoop; the front foot flicks
	# only when trick_flip is non-zero.
	right_thigh_y += shove_direction * scoop * 0.18
	right_knee += scoop * 0.14
	right_foot_y -= shove_direction * scoop * 0.20
	right_foot_pitch += scoop * 0.10
	right_foot_roll += shove_direction * scoop * 0.08

	# Clear the rotating deck and return both feet over it for catch.
	left_thigh = lerpf(left_thigh, -0.16, catch_phase * 0.32)
	right_thigh = lerpf(right_thigh, -0.14, catch_phase * 0.32)
	left_knee = lerpf(left_knee, 0.42, catch_phase * 0.42)
	right_knee = lerpf(right_knee, 0.40, catch_phase * 0.42)
	left_foot_pitch = lerpf(left_foot_pitch, -0.18, catch_phase * 0.35)
	right_foot_pitch = lerpf(right_foot_pitch, -0.18, catch_phase * 0.35)

	_set_hero_bone_pose("leftupleg", Vector3(left_thigh, left_thigh_y, -0.025 - air * 0.035), 0.86)
	_set_hero_bone_pose("rightupleg", Vector3(right_thigh, right_thigh_y, 0.025 + air * 0.035), 0.86)
	_set_hero_bone_pose("leftleg", Vector3(left_knee, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("rightleg", Vector3(right_knee, 0.0, 0.0), 0.86)
	_set_hero_bone_pose("leftfoot", Vector3(left_foot_pitch, left_foot_y, left_foot_roll), 0.84)
	_set_hero_bone_pose("rightfoot", Vector3(right_foot_pitch, right_foot_y, right_foot_roll), 0.84)
	_set_hero_bone_pose("lefttoebase", Vector3(left_toe_pitch, 0.0, 0.0), 0.72)
	_set_hero_bone_pose("righttoebase", Vector3(right_toe_pitch, 0.0, 0.0), 0.72)


func apply_runner_customization(hoodie_color: Color, hair_color: Color, pants_color: Color, goofy: bool) -> void:
	stance_goofy = goofy
	if is_instance_valid(skater_visual):
		skater_visual.rotation.y = _get_visual_stance_yaw()
	if not is_instance_valid(skater_visual):
		return
	for mesh_value in skater_visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_value as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		for surface_index in range(mesh_instance.mesh.get_surface_count()):
			var cache_key := "runner_custom_source_material_%d" % surface_index
			var source_material: StandardMaterial3D = mesh_instance.get_meta(cache_key) as StandardMaterial3D if mesh_instance.has_meta(cache_key) else null
			if source_material == null:
				source_material = mesh_instance.get_active_material(surface_index) as StandardMaterial3D
				if source_material == null:
					continue
				mesh_instance.set_meta(cache_key, source_material)
			var hint := (mesh_instance.name + " " + source_material.resource_name).to_lower()
			var tint := Color.TRANSPARENT
			# The imported CC0 rig calls trousers "shorts" and keeps the beanie
			# separate from the hair mesh; include both so no part stays untinted.
			if "hair" in hint or "beanie" in hint or "cap" in hint:
				tint = hair_color
			elif "short" in hint or "pant" in hint or "trouser" in hint or "jean" in hint:
				tint = pants_color
			elif "hood" in hint or "shirt" in hint or "jacket" in hint or "torso" in hint or "tee" in hint or "top" in hint:
				tint = hoodie_color
			if tint.a > 0.0:
				# Deep-copy the original once; maps stay intact when colours are changed again.
				var customized := source_material.duplicate(true) as StandardMaterial3D
				customized.albedo_color = tint
				customized.resource_name = source_material.resource_name + "_PlayerTint"
				mesh_instance.set_surface_override_material(surface_index, customized)


func _get_stance_mapped_bone_name(bone_name: String) -> String:
	if not stance_goofy:
		return bone_name
	if bone_name.begins_with("left"):
		return "right" + bone_name.substr(4)
	if bone_name.begins_with("right"):
		return "left" + bone_name.substr(5)
	return bone_name


func _apply_goofy_head_look(bone_name: String, pose_rotation: Quaternion, bone_index: int) -> Quaternion:
	if not stance_goofy or bone_name != "head":
		return pose_rotation
	var rest_rotation := hero_skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
	var local_pose := rest_rotation.inverse() * pose_rotation
	# Compose a true local-space half-turn. Euler decomposition at PI can
	# represent the same quaternion through an X/Z flip and a zero Y angle.
	return rest_rotation * (local_pose * Quaternion(Vector3.UP, PI))


func _apply_goofy_stance_mirror() -> void:
	# Left/right targets are mapped as each animation pose is written.
	# Swapping already-smoothed quaternions here causes arm jitter.
	return


func _get_visual_bounds(root_node: Node3D) -> AABB:
	var combined := AABB()
	var has_bounds := false
	var root_inverse := root_node.global_transform.affine_inverse()
	for node in root_node.find_children("*", "VisualInstance3D", true, false):
		if not node is VisualInstance3D:
			continue
		var visual := node as VisualInstance3D
		var transform_to_root := root_inverse * visual.global_transform
		var bounds := transform_to_root * visual.get_aabb()
		if bounds.size.length() <= 0.0001:
			continue
		if has_bounds:
			combined = combined.merge(bounds)
		else:
			combined = bounds
			has_bounds = true
	return combined

func _normalize_character_model(model: Node3D) -> bool:
	var bounds := _get_visual_bounds(model)
	if bounds.size.y < 0.25 or bounds.size.y > 10.0:
		return false
	var target_height := 1.72
	var scale_factor := target_height / bounds.size.y
	model.scale = Vector3.ONE * scale_factor
	model.position = Vector3(
		-bounds.get_center().x * scale_factor,
		-bounds.position.y * scale_factor,
		-bounds.get_center().z * scale_factor
	)
	# The skater's sole plane now sits just above the deck's grip-tape surface.
	skater_visual.position.y = 0.205
	return true

func _normalize_board_model(model: Node3D) -> void:
	var bounds := _get_visual_bounds(model)
	if bounds.size.length() < 0.05:
		return
	# GLB skateboards commonly use local Z as their long axis. Rotate the
	# model into BoardSpin-local X, then centre after orientation.
	var axis_yaw := PI * 0.5 if bounds.size.z >= bounds.size.x else 0.0
	model.rotation.y = axis_yaw
	var oriented_bounds := Transform3D(Basis(Vector3.UP, axis_yaw), Vector3.ZERO) * bounds
	var longest_axis := maxf(oriented_bounds.size.x, oriented_bounds.size.z)
	var scale_factor := 0.84 / maxf(longest_axis, 0.001)
	model.scale = Vector3.ONE * scale_factor
	model.position = -(oriented_bounds.get_center() * scale_factor)



func _play_skate_sfx(sound_name: String, intensity: float = 0.55) -> void:
	# Short synthesized Foley avoids a completely silent board while keeping the
	# package self-contained and cheap on mobile hardware.
	var sample_rate := 22050
	var duration := 0.16
	var base_frequency := 140.0
	var sweep := -90.0
	var noise_amount := 0.10
	match sound_name:
		"push":
			duration = 0.10
			base_frequency = 185.0
			sweep = -55.0
			noise_amount = 0.14
		"pop":
			duration = 0.13
			base_frequency = 230.0
			sweep = -125.0
			noise_amount = 0.22
		"landing":
			duration = 0.22
			base_frequency = 74.0
			sweep = -34.0
			noise_amount = 0.30
		"grind":
			duration = 0.18
			base_frequency = 720.0
			sweep = 190.0
			noise_amount = 0.42
		"bail":
			duration = 0.32
			base_frequency = 108.0
			sweep = -185.0
			noise_amount = 0.36
		"coin":
			duration = 0.11
			base_frequency = 880.0
			sweep = 360.0
			noise_amount = 0.025
		"turn":
			duration = 0.13
			base_frequency = 410.0
			sweep = -230.0
			noise_amount = 0.42
		"scrape":
			duration = 0.24
			base_frequency = 320.0
			sweep = 175.0
			noise_amount = 0.62
		"stair":
			duration = 0.24
			base_frequency = 58.0
			sweep = -20.0
			noise_amount = 0.50
		"trash":
			duration = 0.30
			base_frequency = 145.0
			sweep = -65.0
			noise_amount = 0.72
		"clack":
			duration = 0.075
			base_frequency = 560.0
			sweep = -280.0
			noise_amount = 0.24
		"rattle":
			duration = 0.18
			base_frequency = 460.0
			sweep = -190.0
			noise_amount = 0.66
	var sample_count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for index in range(sample_count):
		var time_value := float(index) / float(sample_rate)
		var progress := float(index) / float(sample_count)
		var envelope := pow(1.0 - progress, 1.75)
		var frequency := base_frequency + sweep * progress
		var tone := sin(TAU * frequency * time_value)
		var noise := randf_range(-1.0, 1.0) * noise_amount
		var sample := clampf((tone * (1.0 - noise_amount) + noise) * envelope * intensity, -1.0, 1.0)
		pcm.encode_s16(index * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	var player := AudioStreamPlayer3D.new()
	player.name = "Skate Foley " + sound_name
	player.stream = stream
	player.volume_db = -7.0
	player.unit_size = 5.5
	player.max_distance = 42.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	get_parent().add_child(player)
	player.global_position = global_position + Vector3(0.0, 0.35, 0.0)
	player.finished.connect(player.queue_free)
	player.play()

func _build_contact_shadow() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.9, 2.35)
	ground_shadow = MeshInstance3D.new()
	ground_shadow.name = "Soft contact shadow"
	ground_shadow.mesh = plane
	ground_shadow.position.y = 0.008
	ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground_shadow_material = ShaderMaterial.new()
	ground_shadow_material.shader = load("res://shaders/contact_shadow.gdshader") as Shader
	ground_shadow.material_override = ground_shadow_material
	add_child(ground_shadow)

func _update_contact_shadow(delta: float) -> void:
	if not is_instance_valid(ground_shadow):
		return
	var height := maxf(global_position.y, 0.0)
	ground_shadow.global_position = Vector3(global_position.x, 0.008, global_position.z)
	var scale_factor := 1.0 + minf(height * 0.11, 0.48)
	var speed_stretch := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0) * 0.36
	ground_shadow.scale = Vector3(scale_factor, 1.0, scale_factor + speed_stretch)
	var opacity := 0.34 * (1.0 - clampf(height / 3.2, 0.0, 0.82))
	if ground_shadow_material != null:
		ground_shadow_material.set_shader_parameter("opacity", opacity)

func _build_procedural_skater() -> void:
	skater_visual = Node3D.new()
	skater_visual.name = "Skater model"
	add_child(skater_visual)

	var hoodie := _material(Color("bd704d"), 0.90)
	var pants := _material(Color("263440"), 0.95)
	var shoes := _material(Color("e1d8c8"), 0.78)
	var skin := _material(Color("b98163"), 0.84)
	var helmet_material := _material(Color("d9d9d1"), 0.36, 0.08)
	var trim := _material(Color("e5b77c"), 0.62)

	torso = Node3D.new()
	torso.position = Vector3(0, 1.30, 0)
	skater_visual.add_child(torso)
	_add_capsule(torso, "Hoodie torso", 0.245, 0.74, hoodie, Vector3.ZERO)
	_add_box(torso, "Hoodie chest seam", Vector3(0.29, 0.035, 0.025), trim, Vector3(0, 0.08, -0.225))
	_add_capsule(torso, "Neck", 0.085, 0.18, skin, Vector3(0, 0.43, 0))

	head = Node3D.new()
	head.position = Vector3(0, 1.82, 0.015)
	skater_visual.add_child(head)
	_add_sphere(head, "Head", 0.17, skin, Vector3.ZERO)
	_add_sphere(head, "Skate helmet", 0.185, helmet_material, Vector3(0, 0.105, 0.005), Vector3(0, 0, 0))
	_add_box(head, "Helmet visor lip", Vector3(0.25, 0.035, 0.12), helmet_material, Vector3(0, 0.055, -0.13))
	_add_box(head, "Helmet strap", Vector3(0.018, 0.11, 0.018), _material(Color("303a40")), Vector3(0.145, -0.01, -0.025))

	left_leg = _make_leg(-1.0, pants, shoes)
	right_leg = _make_leg(1.0, pants, shoes)
	left_arm = _make_arm(-1.0, hoodie, skin)
	right_arm = _make_arm(1.0, hoodie, skin)

	var backpack := SphereMesh.new()
	backpack.radius = 0.17
	backpack.height = 0.33
	var bag := _add_mesh(torso, "Small backpack", backpack, _material(Color("37464c")), Vector3(0, -0.03, 0.215))
	bag.scale = Vector3(1.0, 1.0, 0.56)
	skater_visual.position.y = 0.205
	skater_visual_home_transform = skater_visual.transform

func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	for child in root_node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null

func _is_imported_board_prop(node_name: String, visual: VisualInstance3D = null) -> bool:
	var normalized := node_name.to_lower().replace("_", "").replace("-", "").replace(" ", "")
	if normalized in ["skateboarderprop", "skateboarderoutline", "prop", "skateboard"]:
		return true
	if normalized.ends_with("boardprop") or normalized.contains("boardmesh"):
		return true
	# Geometry fallback catches renamed variants of the upright hand-held board.
	if visual != null and visual is GeometryInstance3D:
		var bounds := (visual as GeometryInstance3D).get_aabb()
		if bounds.size.y > 0.55 and bounds.size.x < 0.32 and bounds.size.z < 0.20 and bounds.position.x < -0.55:
			return true
	return false

func _hide_imported_props(root_node: Node) -> void:
	for child in root_node.get_children():
		if child is VisualInstance3D:
			var visual := child as VisualInstance3D
			if _is_imported_board_prop(str(child.name), visual):
				visual.visible = false
				visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				visual.layers = 0
		_hide_imported_props(child)

func _force_character_rendering(root_node: Node) -> int:
	if root_node is Node3D:
		(root_node as Node3D).visible = true
	var renderable_count := 0
	for node in root_node.find_children("*", "VisualInstance3D", true, false):
		if not node is VisualInstance3D:
			continue
		var visual := node as VisualInstance3D
		var is_board_prop := _is_imported_board_prop(str(node.name), visual)
		if is_board_prop:
			visual.visible = false
			visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			visual.layers = 0
		else:
			visual.visible = true
			visual.layers = 1
			renderable_count += 1
	return renderable_count

func _cache_hero_bones() -> void:
	hero_bones.clear()
	for index in range(hero_skeleton.get_bone_count()):
		# Mixamo exports may use either mixamorig:LeftArm or mixamorig_LeftArm.
		# Normalize both formats to the exact short names used by the pose rig.
		var bone_name := _canonical_bone_name(hero_skeleton.get_bone_name(index))
		hero_bones[bone_name] = index


func _setup_runner_foot_ik() -> void:
	if not is_instance_valid(hero_skeleton) or not is_instance_valid(board):
		return
	hero_skeleton.force_update_all_bone_transforms()
	left_foot_ik_target = _create_runner_foot_ik("left")
	right_foot_ik_target = _create_runner_foot_ik("right")
	if hero_bones.has("leftfoot") and hero_bones.has("rightfoot"):
		var left_foot_pose := hero_skeleton.global_transform * hero_skeleton.get_bone_global_pose(int(hero_bones["leftfoot"]))
		var right_foot_pose := hero_skeleton.global_transform * hero_skeleton.get_bone_global_pose(int(hero_bones["rightfoot"]))
		left_board_foot_anchor = board.global_transform.affine_inverse() * left_foot_pose.origin
		right_board_foot_anchor = board.global_transform.affine_inverse() * right_foot_pose.origin


func _create_runner_foot_ik(side: String) -> Node3D:
	var upper_name := side + "upleg"
	var lower_name := side + "leg"
	var foot_name := side + "foot"
	if not hero_bones.has(upper_name) or not hero_bones.has(lower_name) or not hero_bones.has(foot_name):
		return null
	var target := Node3D.new()
	target.name = "RunnerFootIKTarget_" + side.capitalize()
	hero_skeleton.add_child(target)
	var ik := SkeletonIK3D.new()
	ik.name = "RunnerFootIK_" + side.capitalize()
	ik.root_bone = hero_skeleton.get_bone_name(int(hero_bones[upper_name]))
	ik.tip_bone = hero_skeleton.get_bone_name(int(hero_bones[foot_name]))
	ik.target_node = NodePath("../" + target.name)
	ik.use_magnet = true
	ik.max_iterations = 18
	ik.min_distance = 0.015
	ik.override_tip_basis = false
	hero_skeleton.add_child(ik)
	ik.start()
	ik.influence = 0.0
	if side == "left":
		left_foot_ik = ik
	else:
		right_foot_ik = ik
	return target


func _set_runner_foot_ik_influence(ik: SkeletonIK3D, amount: float) -> void:
	if not is_instance_valid(ik):
		return
	ik.influence = clampf(amount, 0.0, 1.0)
	if ik.influence > 0.01:
		var knee_name := "leftleg" if ik == left_foot_ik else "rightleg"
		if hero_bones.has(knee_name):
			ik.magnet = hero_skeleton.get_bone_global_pose(int(hero_bones[knee_name])).origin


func get_runner_push_contact_load() -> float:
	if not runner_mode_active or not runner_grounded or not pushing_requested or grinding or trick_active or not push_ground_anchor_valid:
		return 0.0
	var push_ik := left_foot_ik if stance_goofy else right_foot_ik
	if not is_instance_valid(push_ik):
		return 0.0
	return clampf(push_ik.influence, 0.0, 1.0)


func _update_runner_foot_ik() -> void:
	if not runner_mode_active or not is_instance_valid(hero_skeleton) or not is_instance_valid(board):
		_set_runner_foot_ik_influence(left_foot_ik, 0.0)
		_set_runner_foot_ik_influence(right_foot_ik, 0.0)
		return
	if not is_instance_valid(left_foot_ik_target) or not is_instance_valid(right_foot_ik_target):
		return
	var left_anchor := left_board_foot_anchor
	var right_anchor := right_board_foot_anchor
	if stance_goofy:
		var swap_anchor := left_anchor
		left_anchor = right_anchor
		right_anchor = swap_anchor
	left_foot_ik_target.global_position = board.global_transform * left_anchor
	right_foot_ik_target.global_position = board.global_transform * right_anchor

	var grounded := (runner_grounded or grinding) and not trick_active and not runner_trick_catch_locked
	var left_influence := 0.0
	var right_influence := 0.0
	if grounded:
		left_influence = 1.0
		right_influence = 1.0
		if pushing_requested and not grinding:
			var phase := fposmod(push_cycle, 1.0)
			var drive := smoothstep(0.30, 0.38, phase) * (1.0 - smoothstep(0.52, 0.62, phase))
			var push_side_name := "left" if stance_goofy else "right"
			if drive > 0.01:
				var push_foot_index := int(hero_bones["leftfoot"] if push_side_name == "left" else hero_bones["rightfoot"])
				if not push_ground_anchor_valid:
					hero_skeleton.force_update_all_bone_transforms()
					var foot_world := hero_skeleton.global_transform * hero_skeleton.get_bone_global_pose(push_foot_index)
					push_ground_anchor_world = foot_world.origin
					push_ground_anchor_world.y = runner_ground_height + 0.075
					push_ground_anchor_valid = true
				if push_side_name == "left":
					left_foot_ik_target.global_position = push_ground_anchor_world
					left_influence = drive
					right_influence = 1.0
				else:
					right_foot_ik_target.global_position = push_ground_anchor_world
					right_influence = drive
					left_influence = 1.0
			else:
				push_ground_anchor_valid = false
				if phase < 0.88:
					if push_side_name == "left":
						left_influence = 0.0
					else:
						right_influence = 0.0
		else:
			push_ground_anchor_valid = false
	else:
		push_ground_anchor_valid = false
	_set_runner_foot_ik_influence(left_foot_ik, left_influence)
	_set_runner_foot_ik_influence(right_foot_ik, right_influence)


func _set_hero_bone_pose(bone_name: String, euler: Vector3, blend: float) -> void:
	var mapped_bone_name := _get_stance_mapped_bone_name(bone_name)
	if not hero_bones.has(mapped_bone_name):
		return
	var index := int(hero_bones[mapped_bone_name])
	var current := hero_skeleton.get_bone_pose_rotation(index)
	var rest_rotation := hero_skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	var target := rest_rotation * Quaternion.from_euler(euler)
	if stance_goofy and bone_name == "head":
		target = target * Quaternion(Vector3.UP, PI)
	hero_skeleton.set_bone_pose_rotation(index, current.slerp(target, blend))

func _set_hero_bone_position_offset(bone_name: String, offset: Vector3, blend: float) -> void:
	var mapped_bone_name := _get_stance_mapped_bone_name(bone_name)
	if not hero_bones.has(mapped_bone_name):
		return
	var index := int(hero_bones[mapped_bone_name])
	var rest_position := hero_skeleton.get_bone_rest(index).origin
	var target := rest_position + offset
	var current := hero_skeleton.get_bone_pose_position(index)
	hero_skeleton.set_bone_pose_position(index, current.lerp(target, blend))

func _spring_scalar(state: Vector2, target: float, frequency: float, delta: float) -> Vector2:
	# Exact critically-damped spring integration stays stable across variable mobile FPS.
	var omega := TAU * frequency
	var displacement := state.x - target
	var temp := (state.y + omega * displacement) * delta
	var decay := exp(-omega * delta)
	var next_value := target + (displacement + temp) * decay
	var next_velocity := (state.y - omega * temp) * decay
	return Vector2(next_value, next_velocity)

func _update_hero_bones(delta: float, grounded: bool, crouch: float, stride: float, push_pose: bool) -> void:
	var blend := 1.0 - exp(-13.5 * delta)
	var speed_ratio := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
	var lateral := steer_amount
	var turn_load := lateral * speed_ratio
	var breath := sin(anim_clock * 1.7) * 0.012
	var idle_sway := sin(anim_clock * 0.83) * (1.0 - speed_ratio) * 0.025
	var landing := clampf(landing_pose_clock / 0.18, 0.0, 1.0)
	var pop := clampf(pop_clock / 0.16, 0.0, 1.0) if pop_clock > 0.0 else 0.0
	var air_phase := clampf(air_time / maxf(air_duration_estimate, 0.35), 0.0, 1.0)
	var air_arc := sin(air_phase * PI)
	var trick_phase := clampf(trick_clock / maxf(trick_duration, 0.01), 0.0, 1.0) if trick_active else 0.0
	var trick_peak := sin(trick_phase * PI) if trick_active else 0.0
	var trick_counter := sin(trick_phase * TAU) if trick_active else 0.0
	# A true one-foot skate push: swing away from the deck, plant, drive
	# backwards against the ground, fold the knee and return to the tail.
	# The same leg performs every stroke; alternating sides reads as walking.
	var push_phase := fposmod(push_cycle, 1.0)
	var push_swing := smoothstep(0.01, 0.15, push_phase) * (1.0 - smoothstep(0.20, 0.29, push_phase))
	var push_drive := smoothstep(0.20, 0.34, push_phase) * (1.0 - smoothstep(0.53, 0.64, push_phase))
	var push_recover := smoothstep(0.57, 0.72, push_phase) * (1.0 - smoothstep(0.84, 0.96, push_phase))
	var push_wave := clampf(maxf(push_swing * 0.72, maxf(push_drive, push_recover * 0.78)), 0.0, 1.0) if push_pose else 0.0
	var right_push := push_wave if push_side > 0.0 else 0.0
	var left_push := push_wave if push_side < 0.0 else 0.0
	var push_load := (1.0 - smoothstep(0.0, 0.17, push_phase)) if push_pose else 0.0
	var push_weight_shift := (right_push - left_push) * (push_swing * 0.10 - push_drive * 0.06 + push_recover * 0.02)
	var manual_weight := 1.0 if grounded and Input.is_action_pressed("manual") else 0.0
	var grind_weight := 1.0 if grinding else 0.0

	# Skate stance: the pelvis stays low over the deck while the chest counterbalances.
	var stance := (0.18 + speed_ratio * 0.11) if grounded else (0.13 + air_arc * 0.16)
	stance += pop * 0.20 + landing * 0.32 + manual_weight * 0.08
	stance = maxf(stance, crouch * 0.68)
	var target_chest_pitch := 0.20 + stance * 0.34 - manual_weight * 0.16 + (push_drive * 0.16 if push_pose else 0.0)
	var target_pelvis_pitch := 0.18 + stance * 0.40 + (push_drive * 0.09 if push_pose else 0.0)
	var target_pelvis_roll := -turn_load * 0.20 + idle_sway + push_weight_shift
	pelvis_pitch_spring = _spring_scalar(pelvis_pitch_spring, target_pelvis_pitch, 4.8, delta)
	pelvis_roll_spring = _spring_scalar(pelvis_roll_spring, target_pelvis_roll, 4.2, delta)
	chest_pitch_spring = _spring_scalar(chest_pitch_spring, target_chest_pitch, 4.5, delta)
	var pelvis_pitch := pelvis_pitch_spring.x
	var pelvis_roll := pelvis_roll_spring.x
	var chest_pitch := chest_pitch_spring.x
	var target_pelvis_yaw := SKATE_STANCE_YAW * (0.72 if grounded else 0.60) - turn_load * 0.08
	pelvis_yaw_spring = _spring_scalar(pelvis_yaw_spring, target_pelvis_yaw, 4.6, delta)
	var pelvis_yaw := pelvis_yaw_spring.x

	_set_hero_bone_pose("hips", Vector3(pelvis_pitch, pelvis_yaw, pelvis_roll), blend)
	_set_hero_bone_pose("spine", Vector3(chest_pitch + breath, -pelvis_yaw * 0.38 - turn_load * 0.14, -pelvis_roll * 0.78), blend)
	_set_hero_bone_pose("spine1", Vector3(0.09 + stance * 0.14 + breath * 0.5, -pelvis_yaw * 0.22 - turn_load * 0.16, -pelvis_roll * 0.42), blend)
	_set_hero_bone_pose("spine2", Vector3(-0.035 - landing * 0.05, -pelvis_yaw * 0.10 - turn_load * 0.08, pelvis_roll * 0.18), blend)
	_set_hero_bone_pose("neck", Vector3(-0.035, -turn_load * 0.18, turn_load * 0.08), blend)
	head_yaw_spring = _spring_scalar(head_yaw_spring, -turn_load * 0.28 - pelvis_yaw * 0.14, 5.2, delta)
	_set_hero_bone_pose("head", Vector3(0.025, head_yaw_spring.x, turn_load * 0.05), blend)

	# Arms are asymmetric counterweights, not decorative horizontal wings.
	var arm_drop := 0.98 + (0.12 if not grounded else 0.0)
	var arm_tuck := trick_peak * 0.20
	var arm_air_spread := air_arc * 0.10
	var board_flick_counter := trick_peak * signf(trick_flip) * 0.12
	var push_counter := (push_drive * 0.34 + push_recover * 0.18 + push_load * 0.08) if push_pose else 0.0
	var left_arm_swing := (right_push - left_push) * (push_drive * 0.44 + push_recover * 0.20)
	var right_arm_swing := (left_push - right_push) * (push_drive * 0.44 + push_recover * 0.20)
	var left_arm_z := -arm_drop - arm_air_spread + arm_tuck + grind_weight * 0.08 + board_flick_counter
	var right_arm_z := arm_drop + arm_air_spread - arm_tuck - grind_weight * 0.08 - board_flick_counter
	var left_arm_y := -turn_load * 0.12 + trick_counter * 0.08
	var right_arm_y := -turn_load * 0.12 - trick_counter * 0.08
	_set_hero_bone_pose("leftshoulder", Vector3(0.035, left_arm_y, -0.10 - turn_load * 0.05), blend)
	_set_hero_bone_pose("rightshoulder", Vector3(-0.035, right_arm_y, 0.10 - turn_load * 0.05), blend)
	_set_hero_bone_pose("leftarm", Vector3(-0.08 + left_arm_swing + push_counter + arm_air_spread, left_arm_y, left_arm_z), blend)
	_set_hero_bone_pose("rightarm", Vector3(0.08 + right_arm_swing - push_counter - arm_air_spread, right_arm_y, right_arm_z), blend)
	_set_hero_bone_pose("leftforearm", Vector3(-0.06 - air_arc * 0.10, 0.0, -0.68 + trick_peak * 0.20 + left_push * 0.12), blend)
	_set_hero_bone_pose("rightforearm", Vector3(-0.06 + air_arc * 0.10, 0.0, 0.68 - trick_peak * 0.20 - right_push * 0.12), blend)
	_set_hero_bone_pose("lefthand", Vector3(0.0, 0.0, -0.08), blend)
	_set_hero_bone_pose("righthand", Vector3(0.0, 0.0, 0.08), blend)

	# Feet stay close to the deck. During a push one leg reaches back and down,
	# then folds and returns; the stance leg remains flexed under the pelvis.
	var stance_thigh := -0.18 - stance * 0.12
	var stance_knee := 0.44 + stance * 0.62
	var stance_ankle := -stance_knee * 0.34
	var left_thigh := stance_thigh - left_push * (push_drive * 0.88) + left_push * push_recover * 0.18
	var right_thigh := stance_thigh - right_push * (push_drive * 0.88) + right_push * push_recover * 0.18
	var left_knee := stance_knee + left_push * (push_drive * 0.16 + push_recover * 1.02 + push_swing * 0.34)
	var right_knee := stance_knee + right_push * (push_drive * 0.16 + push_recover * 1.02 + push_swing * 0.34)
	var left_ankle := stance_ankle + left_push * (push_drive * 0.40 - push_recover * 0.12)
	var right_ankle := stance_ankle + right_push * (push_drive * 0.40 - push_recover * 0.12)
	var left_thigh_y := -0.20 - turn_load * 0.035 - left_push * push_swing * 0.32 + left_push * push_drive * 0.12
	var right_thigh_y := 0.16 - turn_load * 0.035 + right_push * push_swing * 0.32 - right_push * push_drive * 0.12
	var left_thigh_z := 0.025 + turn_load * 0.045 - left_push * (push_swing * 0.30 + push_drive * 0.18)
	var right_thigh_z := -0.025 + turn_load * 0.045 + right_push * (push_swing * 0.30 + push_drive * 0.18)
	var left_foot_y := 0.16 - left_push * (push_swing * 0.18 + push_drive * 0.12)
	var right_foot_y := -0.12 + right_push * (push_swing * 0.18 + push_drive * 0.12)

	if not grounded:
		var tuck := air_arc * 0.40
		left_thigh -= tuck
		right_thigh -= tuck
		left_knee += tuck * 1.38
		right_knee += tuck * 1.38
		left_ankle -= tuck * 0.30
		right_ankle -= tuck * 0.30
	if pop > 0.0:
		# Tail-pop and nose-pop have visibly different lead-leg preparation.
		if pop_is_nollie:
			left_thigh -= pop * 0.16
			right_thigh -= pop * 0.04
		else:
			right_thigh -= pop * 0.16
			left_thigh -= pop * 0.04
	var left_flick_ankle := 0.0
	var right_scoop_ankle := 0.0
	var left_toe_pitch := 0.02
	if trick_active:
		var flip_strength := trick_peak * clampf(absf(trick_flip), 0.0, 1.0)
		# Both flip tricks use the front-left foot in regular stance. Only
		# the toe/heel ankle action changes; the rear/right foot clears the deck.
		if flip_strength > 0.0:
			left_thigh -= flip_strength * (0.16 if trick_flip >= 0.0 else 0.10)
			left_knee += flip_strength * (0.22 if trick_flip >= 0.0 else 0.16)
			left_thigh_y += flip_strength * (-0.14 if trick_flip >= 0.0 else 0.13)
			left_flick_ankle += flip_strength * (0.34 if trick_flip >= 0.0 else -0.30)
			left_foot_y += flip_strength * (0.14 if trick_flip >= 0.0 else -0.12)
			left_toe_pitch += flip_strength * (0.30 if trick_flip >= 0.0 else -0.24)
			right_thigh += flip_strength * 0.06
			right_knee += flip_strength * 0.12
		var shove_strength := trick_peak * clampf(absf(trick_shove), 0.0, 1.0)
		if shove_strength > 0.0:
			# Rear-foot scoop remains independent from the front-foot flick.
			right_thigh_y += shove_strength * 0.18
			right_knee += shove_strength * 0.14
			right_foot_y -= shove_strength * 0.20
			right_scoop_ankle += shove_strength * 0.10
			left_thigh_y -= shove_strength * 0.08
			left_foot_y += shove_strength * 0.06
		if absf(trick_spin) > 0.0:
			var spin_load := trick_peak * signf(trick_spin)
			left_thigh_y -= spin_load * 0.05
			right_thigh_y -= spin_load * 0.05
	if landing > 0.0:
		left_knee += landing * 0.28
		right_knee += landing * 0.28
	# Keep shoes aligned to the deck: local joint rotations add along the leg chain.
	left_ankle = -left_thigh - left_knee + left_push * (push_drive * 0.30 + push_recover * 0.10) + left_flick_ankle
	right_ankle = -right_thigh - right_knee + right_push * (push_drive * 0.30 + push_recover * 0.10) + right_scoop_ankle

	_set_hero_bone_pose("leftupleg", Vector3(left_thigh, left_thigh_y, left_thigh_z), blend)
	_set_hero_bone_pose("rightupleg", Vector3(right_thigh, right_thigh_y, right_thigh_z), blend)
	_set_hero_bone_pose("leftleg", Vector3(left_knee, 0.0, 0.0), blend)
	_set_hero_bone_pose("rightleg", Vector3(right_knee, 0.0, 0.0), blend)
	_set_hero_bone_pose("leftfoot", Vector3(left_ankle, left_foot_y, 0.025), blend)
	_set_hero_bone_pose("rightfoot", Vector3(right_ankle, right_foot_y, -0.025), blend)
	_set_hero_bone_pose("lefttoebase", Vector3(left_toe_pitch, 0.0, 0.0), blend)
	_set_hero_bone_pose("righttoebase", Vector3(0.02, 0.0, 0.0), blend)

func _collect_wheels(root_node: Node) -> void:
	for child in root_node.get_children():
		if child is Node3D and str(child.name).to_lower().contains("wheel"):
			wheel_nodes.append(child as Node3D)
		_collect_wheels(child)

func _make_leg(side: float, pants: Material, shoes: Material) -> Node3D:
	var hip := Node3D.new()
	hip.name = "Left leg" if side < 0 else "Right leg"
	hip.position = Vector3(side * 0.145, 1.05, 0)
	skater_visual.add_child(hip)
	_add_capsule(hip, "Upper pant leg", 0.105, 0.57, pants, Vector3(0, -0.245, 0))
	var knee := Node3D.new()
	knee.name = "Knee joint"
	knee.position = Vector3(0, -0.42, 0)
	hip.add_child(knee)
	_add_capsule(knee, "Lower pant leg", 0.085, 0.51, pants, Vector3(0, -0.16, 0))
	_add_box(knee, "Skate shoe", Vector3(0.18, 0.13, 0.29), shoes, Vector3(0, -0.28, -0.045))
	_add_box(knee, "Shoe sole", Vector3(0.185, 0.028, 0.295), _material(Color("303338")), Vector3(0, -0.345, -0.045))
	return hip

func _make_arm(side: float, sleeve_material: Material, skin: Material) -> Node3D:
	var shoulder := Node3D.new()
	shoulder.name = "Left arm" if side < 0 else "Right arm"
	shoulder.position = Vector3(side * 0.255, 1.48, 0)
	skater_visual.add_child(shoulder)
	_add_capsule(shoulder, "Hoodie sleeve", 0.09, 0.47, sleeve_material, Vector3(side * 0.035, -0.22, 0))
	var elbow := Node3D.new()
	elbow.position = Vector3(side * 0.06, -0.43, 0)
	shoulder.add_child(elbow)
	_add_capsule(elbow, "Forearm", 0.072, 0.40, sleeve_material, Vector3(side * 0.02, -0.18, 0))
	_add_sphere(elbow, "Hand", 0.075, skin, Vector3(side * 0.025, -0.39, -0.01))
	return shoulder

func _material(color: Color, roughness: float = 0.78, metallic_value: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic_value
	return material

func _add_mesh(parent: Node3D, node_name: String, mesh: Mesh, material: Material, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.material_override = material
	instance.position = position_value
	instance.rotation = rotation_value
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance

func _add_capsule(parent: Node3D, node_name: String, radius: float, height: float, material: Material, position_value: Vector3) -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 6
	return _add_mesh(parent, node_name, mesh, material, position_value)

func _add_sphere(parent: Node3D, node_name: String, radius: float, material: Material, position_value: Vector3, rotation_value: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 12
	return _add_mesh(parent, node_name, mesh, material, position_value, rotation_value)

func _add_box(parent: Node3D, node_name: String, size: Vector3, material: Material, position_value: Vector3) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add_mesh(parent, node_name, mesh, material, position_value)

func get_movement_tuning() -> Dictionary:
	return {
		"max_speed": MAX_SPEED,
		"ollie_impulse": OLLIE_IMPULSE,
		"gravity": GRAVITY,
		"ollie_height": pow(OLLIE_IMPULSE, 2.0) / (2.0 * GRAVITY),
		"max_ollie_height": pow(OLLIE_IMPULSE + 0.12, 2.0) / (2.0 * GRAVITY),
		"skate_stance_yaw": SKATE_STANCE_YAW
	}

func set_level(value: Node3D) -> void:
	level = value
	finish_z = -124.0

func set_movement_input(value: Vector2) -> void:
	movement_input = value.limit_length(1.0)

func set_trick_stick_input(value: Vector2) -> void:
	trick_stick_input = value.limit_length(1.0)
	manual_stick_active = is_on_floor() and not grinding and trick_stick_input.x < -0.58 and absf(trick_stick_input.y) < 0.52

func _get_authored_skate_clip(grounded: bool, accelerating: bool, grinding_now: bool) -> String:
	if grinding_now:
		return "skate-grab"
	if not grounded:
		return "jump" if air_time < 0.16 else "skate-air"
	# Runner mode uses a fixed sideways stance; the one-foot push is generated
	# below on the target skeleton. Never play the generic alternating gait.
	if runner_mode_active:
		return "skate-stand"
	return "skate" if accelerating else "skate-stand"

func _get_push_contact_weight(grounded: bool) -> float:
	if not pushing_requested or not grounded or grinding:
		return 0.0
	var phase := fposmod(push_cycle, 1.0)
	# Acceleration is delivered only while the rear shoe is planted and driving
	# against the ground, not during its airborne swing or recovery.
	return smoothstep(0.24, 0.38, phase) * (1.0 - smoothstep(0.56, 0.70, phase))


func _update_longitudinal_speed(delta: float, throttle: float, brake: float, grounded: bool) -> void:
	var effective_throttle := throttle * _get_push_contact_weight(grounded) if grounded else 0.0
	var target_acceleration := 0.0
	if effective_throttle > 0.02:
		target_acceleration = 7.2 * effective_throttle
	elif brake > 0.02:
		if longitudinal_speed > 0.10:
			target_acceleration = -(14.0 if grounded else 5.0) * brake
		elif longitudinal_speed < -0.10:
			target_acceleration = (14.0 if grounded else 5.0) * brake
		else:
			target_acceleration = -6.0 * brake
	else:
		target_acceleration = -signf(longitudinal_speed) * 0.72
	# The acceleration ramp keeps the board's response continuous at contact edges.
	var response := 38.0 if effective_throttle > 0.02 or brake <= 0.02 else 76.0
	acceleration_state = move_toward(acceleration_state, target_acceleration, response * delta)
	longitudinal_speed = clampf(longitudinal_speed + acceleration_state * delta, -7.5, MAX_SPEED)
	if throttle <= 0.02 and brake <= 0.02 and absf(longitudinal_speed) < 0.045 and absf(acceleration_state) < 0.18:
		longitudinal_speed = 0.0
		acceleration_state = 0.0


func _quantize_stick_direction(value: Vector2) -> Vector2:
	if value.length() < 0.35:
		return Vector2.ZERO
	var direction := value.normalized()
	var has_horizontal := absf(direction.x) >= 0.34
	var has_vertical := absf(direction.y) >= 0.34
	if has_horizontal and has_vertical:
		return Vector2(signf(direction.x), signf(direction.y))
	if has_horizontal:
		return Vector2(signf(direction.x), 0.0)
	if has_vertical:
		return Vector2(0.0, signf(direction.y))
	return Vector2.ZERO

func _resolve_air_trick(direction: Vector2) -> Dictionary:
	return trick_system.call("resolve_direction", _quantize_stick_direction(direction), combo_names.size())

func get_grind_preview(direction: Vector2) -> String:
	return str(trick_system.call("resolve_grind_style_from_sector", _quantize_stick_direction(direction)))

func handle_joystick_flick(direction: Vector2) -> void:
	if bailed_state:
		return
	var sector := _quantize_stick_direction(direction)
	if sector == Vector2.ZERO:
		return
	if grinding:
		if absf(sector.x) < 0.1 and sector.y < -0.5:
			queued_jump_type = "OLLIE"
		elif absf(sector.x) < 0.1 and sector.y > 0.5:
			queued_jump_type = "NOLLIE"
		else:
			var revised_style := str(trick_system.call("resolve_grind_style_from_sector", sector))
			if not revised_style.is_empty():
				current_grind_style = revised_style
				message_changed.emit(current_grind_style + "  ·  KEEP YOUR LINE")
		return
	if is_on_floor() or coyote_clock > 0.0:
		if absf(sector.x) < 0.1 and sector.y < -0.5:
			queued_jump_type = "OLLIE"
		elif absf(sector.x) < 0.1 and sector.y > 0.5:
			queued_jump_type = "NOLLIE"
		elif sector.x > 0.5 or (sector.x < -0.5 and absf(sector.y) > 0.5):
			var grind_style := str(trick_system.call("resolve_grind_style_from_sector", sector))
			_try_grind(grind_style)
	elif air_time > 0.025:
		var trick := _resolve_air_trick(sector)
		if not trick.is_empty():
			queued_air_trick = trick

func _physics_process(delta: float) -> void:
	anim_clock += delta
	if combo_window_remaining > 0.0:
		combo_window_remaining = maxf(0.0, combo_window_remaining - delta)
		if combo_window_remaining <= 0.0:
			combo_chain_count = 0
			combo_multiplier = 1.0
	pop_clock = maxf(0.0, pop_clock - delta)
	landing_pose_clock = maxf(0.0, landing_pose_clock - delta)
	if Input.is_action_just_pressed("ollie"):
		queued_jump_type = "OLLIE"
		jump_buffer = 0.14
	elif Input.is_action_just_pressed("nollie"):
		queued_jump_type = "NOLLIE"
		jump_buffer = 0.14
	else:
		jump_buffer = maxf(0.0, jump_buffer - delta)
	if Input.is_action_just_pressed("reset_run"):
		_reset_run()
	if global_position.y < -5.0:
		# Last-resort recovery for a fall that bypasses ordinary bail detection.
		# _respawn clears PhysicalBoneSimulator3D before moving the character.
		_respawn()
		return
	if bailed_state:
		bail_clock -= delta
		_update_contact_shadow(delta)
		_update_rolling_audio(delta)
		if bail_clock <= 0.0:
			_respawn()
		return
	if recovery_active:
		recovery_clock += delta
		velocity = Vector3.ZERO
		longitudinal_speed = 0.0
		steer_amount = 0.0
		if recovery_clock >= recovery_duration:
			recovery_active = false
			if is_instance_valid(recovery_animation_player):
				recovery_animation_player.stop()
			if is_instance_valid(authored_animation_player):
				authored_animation_ready = true
				_play_authored_skate_animation("skate-stand", 0.08, 1.0)
			message_changed.emit("GETTING BACK UP  ·  RECOVERY" if recovery_active else "BACK ON THE BOARD  ·  PUSH")
		_update_contact_shadow(delta)
		_update_rolling_audio(delta)
		return

	var was_grounded := is_on_floor()
	if was_grounded:
		if global_position.y > -4.5:
			last_safe_checkpoint = global_position
		coyote_clock = 0.12
		if Input.is_action_just_pressed("grind"):
			_try_grind(_requested_grind_style())
	else:
		coyote_clock = maxf(0.0, coyote_clock - delta)
		if air_time <= delta:
			air_duration_estimate = maxf(0.42, 2.0 * maxf(velocity.y, 0.5) / GRAVITY)
	var impact_speed := absf(velocity.y)
	if grinding:
		_process_grind(delta)
		_update_pose(delta, false)
		_update_contact_shadow(delta)
		_update_rolling_audio(delta)
		return

	var keyboard_steer := Input.get_axis("steer_left", "steer_right")
	var steer := clampf(keyboard_steer + movement_input.x, -1.0, 1.0)
	steer_amount = move_toward(steer_amount, steer, 7.5 * delta)
	var speed_ratio := clampf(absf(longitudinal_speed) / MAX_SPEED, 0.0, 1.0)
	throttle_input = maxf(movement_input.y, 0.0)
	brake_input = maxf(-movement_input.y, 0.0)
	if Input.is_action_pressed("push"):
		throttle_input = 1.0
	if Input.is_action_pressed("brake") or Input.is_action_pressed("reverse"):
		brake_input = 1.0
	if was_grounded and queued_jump_type != "" and coyote_clock > 0.0:
		_consume_ground_jump_request()
	if was_grounded:
		var wants_push := throttle_input > 0.16 and longitudinal_speed < MAX_SPEED - 0.18
		if wants_push:
			if not pushing_requested and push_cycle <= 0.001:
				# Start immediately before the rear-foot plant/contact window.
				push_cycle = 0.22
			pushing_requested = true
			var old_push_cycle := push_cycle
			push_cycle = fposmod(push_cycle + delta * lerpf(0.72, 1.18, speed_ratio), 1.0)
			if push_cycle < old_push_cycle:
				_play_skate_sfx("push", 0.30)
		else:
			pushing_requested = false
			# Complete the current swing/drive/recovery smoothly after release.
			if push_cycle > 0.001:
				push_cycle += delta * 1.05
				if push_cycle >= 1.0:
					push_cycle = 0.0
		_update_longitudinal_speed(delta, throttle_input, brake_input, true)

		var travel_sign := -1.0 if longitudinal_speed < -0.45 else 1.0
		var turn_rate := lerpf(0.55, 1.35, speed_ratio)
		heading_yaw = wrapf(heading_yaw - steer_amount * turn_rate * travel_sign * delta, -TAU, TAU)
		rotation.y = heading_yaw
		var forward_direction := -global_transform.basis.z.normalized()
		velocity.x = forward_direction.x * longitudinal_speed
		velocity.z = forward_direction.z * longitudinal_speed

		if (Input.is_action_pressed("manual") or manual_stick_active) and absf(longitudinal_speed) > 4.0:
			manual_clock += delta
			if manual_clock >= 0.62:
				manual_clock = 0.0
				_add_points(120, "MANUAL")
		else:
			manual_clock = 0.0
	else:
		pushing_requested = false
		push_cycle = 0.0
		_update_longitudinal_speed(delta, throttle_input, brake_input, false)
		air_time += delta
		var keyboard_trick: Dictionary = trick_system.call("resolve_keyboard", Input.is_action_just_pressed("flip"), Input.is_action_just_pressed("shove"), Input.is_action_just_pressed("spin"), combo_names.size())
		if not keyboard_trick.is_empty():
			queued_air_trick = keyboard_trick
		heading_yaw = wrapf(heading_yaw - steer_amount * 0.52 * delta, -TAU, TAU)
		rotation.y = heading_yaw
		var air_forward := -global_transform.basis.z.normalized()
		velocity.x = move_toward(velocity.x, air_forward.x * longitudinal_speed, 4.5 * delta)
		velocity.z = move_toward(velocity.z, air_forward.z * longitudinal_speed, 4.5 * delta)
		if not queued_air_trick.is_empty() and not trick_active:
			var trick_request := queued_air_trick.duplicate(true)
			queued_air_trick.clear()
			_start_trick(
				str(trick_request["name"]),
				int(trick_request["points"]),
				float(trick_request["flip"]),
				float(trick_request["shove"]),
				float(trick_request["spin"])
			)
		if Input.is_action_just_pressed("grind"):
			_try_grind(_requested_grind_style())

	if trick_active:
		trick_clock += delta
		if trick_clock >= trick_duration:
			trick_clock = trick_duration
			trick_active = false
			# Normalize the completed orientation; do not interpolate a completed
			# 360-degree spin backwards during the idle blend.
			board_spin.rotation.x = wrapf(board_spin.rotation.x, -PI, PI)
			board_spin.rotation.y = wrapf(board_spin.rotation.y, -PI, PI)
			board_spin.rotation.z = wrapf(board_spin.rotation.z, -PI, PI)
			if absf(trick_spin) > 0.0:
				# Commit the 180 as a stance change while preserving world-space travel.
				heading_yaw = wrapf(heading_yaw + PI * signf(trick_spin), -TAU, TAU)
				rotation.y = heading_yaw
				longitudinal_speed = -longitudinal_speed
				board_spin.rotation = Vector3.ZERO
				if is_instance_valid(skater_visual):
					skater_visual.rotation = Vector3(0.0, SKATE_STANCE_YAW, 0.0)

	if not was_grounded and not grinding:
		velocity.y -= GRAVITY * delta
	var impact_velocity := velocity
	move_and_slide()
	# Course slab spans x=-52..52; keep the rider on its playable surface.
	position.x = clampf(position.x, -49.0, 49.0)

	if _check_hard_collision(impact_velocity):
		return
	if not was_grounded and is_on_floor():
		_land(absf(impact_velocity.y))
	elif not is_on_floor() and position.y < -14.0:
		_trigger_bail("MISSED THE LANDING", impact_velocity)

	_update_pose(delta, is_on_floor())
	_update_contact_shadow(delta)
	_update_rolling_audio(delta)
	if is_on_floor() and not grinding and absf(longitudinal_speed) > 5.5:
		wheel_dust_clock += delta
		if wheel_dust_clock >= 0.32:
			wheel_dust_clock = 0.0
			_spawn_wheel_dust()
	else:
		wheel_dust_clock = 0.0

	# The finish is a real course trigger, not a decorative arch. Complete the
	# run only when the board rolls through the gate on the ground.
	if not bailed_state and is_on_floor() and not grinding and position.z <= finish_z and velocity.z < -0.5:
		_complete_lap()
		_update_pose(delta, true)
		_update_contact_shadow(delta)
		_update_rolling_audio(delta)
		return

func _check_hard_collision(pre_collision_velocity: Vector3) -> bool:
	if bailed_state or get_slide_collision_count() == 0:
		return false
	var horizontal_velocity := Vector3(pre_collision_velocity.x, 0.0, pre_collision_velocity.z)
	if horizontal_velocity.length() < 6.0:
		return false
	for index in range(get_slide_collision_count()):
		var hit := get_slide_collision(index)
		var normal := hit.get_normal()
		if absf(normal.y) > 0.48:
			continue
		var impact := absf(horizontal_velocity.dot(normal))
		if impact >= 6.2:
			_trigger_bail("HARD COLLISION", pre_collision_velocity)
			return true
	return false

func _consume_ground_jump_request() -> bool:
	if queued_jump_type.is_empty():
		return false
	var nollie := queued_jump_type == "NOLLIE"
	queued_jump_type = ""
	jump_buffer = 0.0
	coyote_clock = 0.0
	# No minimum-speed requirement: the pop is available while stationary.
	_ollie(nollie)
	return true

func _ollie(nollie: bool = false) -> void:
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	# The revised pop raises the stationary apex to about 0.86 m. The
	# speed bonus stays capped so a fast approach remains trickable, not floaty.
	velocity.y = OLLIE_IMPULSE * (0.96 if nollie else 1.0) + minf(horizontal_speed * 0.018, 0.12)
	air_time = 0.0
	air_duration_estimate = maxf(0.48, 2.0 * velocity.y / GRAVITY)
	pop_clock = 0.16
	pop_is_nollie = nollie
	landing_pose_clock = 0.0
	combo_points = 0
	combo_names.clear()
	trick_active = false
	trick_name = "NOLLIE" if nollie else "OLLIE"
	_play_skate_sfx("pop", 0.48)
	popped.emit(nollie)
	board.position.y = 0.23
	message_changed.emit(("NOLLIE" if nollie else "OLLIE") + "  ·  FLICK A TRICK")

func _start_trick(name_value: String, points: int, flip: float, shove_value: float, spin: float) -> void:
	if trick_active or combo_names.size() >= int(trick_system.get("max_tricks_per_combo")):
		return
	if combo_window_remaining > 0.0:
		combo_chain_count += 1
	else:
		combo_chain_count = 1
	combo_window_remaining = float(trick_system.get("combo_window"))
	combo_multiplier = float(trick_system.call("combo_score_multiplier", combo_chain_count))
	trick_name = name_value
	combo_names.append(name_value)
	trick_system.emit_signal("trick_resolved", name_value, points, combo_multiplier)
	combo_points += points
	trick_flip = flip
	trick_shove = shove_value
	trick_spin = spin
	trick_clock = 0.0
	match name_value:
		"KICKFLIP", "HEELFLIP": trick_duration = 0.34
		"POP SHOVE-IT": trick_duration = 0.31
		"VARIAL KICKFLIP", "VARIAL HEELFLIP": trick_duration = 0.40
		"360 FLIP", "INWARD 360 FLIP", "360 SHOVE-IT", "BIGSPIN", "INWARD HARDFLIP": trick_duration = 0.44
		"HARDFLIP": trick_duration = 0.40
		_: trick_duration = 0.36
	trick_active = true
	message_changed.emit(name_value + "  ·  LAND CLEAN")

func _requested_grind_style() -> String:
	return str(trick_system.call("resolve_grind_style", Input.is_action_pressed("flip"), Input.is_action_pressed("shove")))

func _try_grind(style_name: String = "50-50 GRIND") -> void:
	if not is_instance_valid(level) or not level.has_method("get_rail_near"):
		return
	var rail: Dictionary = level.call("get_rail_near", global_position, 1.25)
	var rail_is_x_axis := str(rail.get("orientation", "z")) == "x"
	var rail_axis := Vector3.RIGHT if rail_is_x_axis else Vector3.BACK
	var travel_heading := -global_transform.basis.z.normalized()
	if rail.is_empty() or absf(longitudinal_speed) < 5.0 or absf(travel_heading.dot(rail_axis)) < 0.68:
		message_changed.emit("ALIGN WITH A RAIL")
		return
	current_rail = rail
	current_grind_style = style_name
	grinding = true
	_play_skate_sfx("grind", 0.38)
	velocity.y = 0.0
	velocity.x = 0.0
	if rail_is_x_axis:
		position.z = float(rail.z)
	else:
		position.x = float(rail.x)
	position.y = float(rail.height) - 0.12
	grind_clock = 0.0
	message_changed.emit(current_grind_style + "  ·  OLLIE TO EXIT")

func _process_grind(delta: float) -> void:
	grind_spark_clock += delta
	if grind_spark_clock >= 0.12:
		grind_spark_clock = 0.0
		_spawn_grind_sparks()
	if queued_jump_type != "" or Input.is_action_just_pressed("ollie") or Input.is_action_just_pressed("nollie") or Input.is_action_just_pressed("brake") or movement_input.y < -0.72:
		grinding = false
		velocity.y = OLLIE_IMPULSE * 0.7 * (0.96 if queued_jump_type == "NOLLIE" or Input.is_action_just_pressed("nollie") else 1.0)
		position.y += 0.08
		air_time = 0.0
		air_duration_estimate = maxf(0.42, 2.0 * velocity.y / GRAVITY)
		pop_clock = 0.16
		pop_is_nollie = queued_jump_type == "NOLLIE" or Input.is_action_just_pressed("nollie")
		queued_jump_type = ""
		return
	var grind_sign := signf(longitudinal_speed) if absf(longitudinal_speed) > 0.1 else 1.0
	longitudinal_speed = move_toward(longitudinal_speed, 14.0 * grind_sign, 3.0 * delta)
	var grind_direction := -global_transform.basis.z.normalized()
	velocity.x = grind_direction.x * longitudinal_speed
	velocity.z = grind_direction.z * longitudinal_speed
	position += velocity * delta
	var rail_is_x_axis := str(current_rail.get("orientation", "z")) == "x"
	var rail_progress := position.x if rail_is_x_axis else position.z
	if rail_is_x_axis:
		position.z = float(current_rail.z)
		grinding = rail_progress >= float(current_rail.x_min) - 0.25 and rail_progress <= float(current_rail.x_max) + 0.25
	else:
		position.x = float(current_rail.x)
		grinding = rail_progress >= float(current_rail.z_min) - 0.25 and rail_progress <= float(current_rail.z_max) + 0.25
	grind_clock += delta
	if grind_clock >= 0.5:
		grind_clock = 0.0
		_add_points(int(trick_system.call("grind_points", current_grind_style)), current_grind_style)
	if not grinding:
		velocity.y = -0.5

func _land(impact_speed: float) -> void:
	landing_pose_clock = 0.18
	var missed_trick := trick_active and not combo_names.is_empty()
	var board_not_under_feet := absf(board_spin.rotation.z) > 0.48 or absf(board_spin.rotation.x) > 0.48
	trick_active = false
	queued_air_trick.clear()
	board.position.y = 0.16
	landing_shake = clampf(impact_speed / 19.0, 0.0, 1.0)
	if impact_speed > 16.7 or missed_trick or (not combo_names.is_empty() and board_not_under_feet):
		_trigger_bail("FAILED TRICK" if missed_trick or board_not_under_feet else "HEAVY LANDING", velocity)
		return
	board_spin.rotation = Vector3(0.0, steering_yaw, 0.0)
	if air_time > 0.14:
		var clean_bonus := int(100.0 + air_time * 130.0 + absf(longitudinal_speed) * 8.0)
		var landing_grade := "PERFECT" if impact_speed < 4.8 else ("CLEAN" if impact_speed < 9.5 else "ROUGH")
		var grade_bonus := 180 if landing_grade == "PERFECT" else (80 if landing_grade == "CLEAN" else 0)
		var points := clean_bonus + combo_points + grade_bonus
		if combo_names.size() > 1:
			points = int(float(points) * combo_multiplier)
		else:
			combo_multiplier = 1.0
		var label := ("OLLIE" if combo_names.is_empty() else " + ".join(combo_names)) + "  ·  " + landing_grade
		_add_points(points, label)
		message_changed.emit(label + "  +" + str(points))
		_play_skate_sfx("landing", clampf(impact_speed / 18.0, 0.22, 0.85))
		landed.emit(impact_speed)
		_spawn_landing_dust(impact_speed)
		_spawn_landing_sparks(impact_speed)
	air_time = 0.0
	combo_points = 0
	combo_names.clear()
	combo_window_remaining = 0.0
	combo_chain_count = 0
	combo_multiplier = 1.0

func _add_points(points: int, label: String) -> void:
	score += points
	trick_name = label
	score_changed.emit(score, label, points)

func _spawn_wheel_dust() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Wheel dust trail"
	particles.amount = 7
	particles.lifetime = 0.34
	particles.one_shot = true
	particles.explosiveness = 1.0
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.8, 0.0)
	process.spread = 46.0
	process.initial_velocity_min = 0.25
	process.initial_velocity_max = 0.95
	process.gravity = Vector3(0.0, -1.8, 0.0)
	process.scale_min = 0.018
	process.scale_max = 0.052
	process.color = Color(0.68, 0.66, 0.60, 0.34)
	particles.process_material = process
	var dust_mesh := SphereMesh.new()
	dust_mesh.radius = 0.025
	dust_mesh.height = 0.05
	var dust_material := StandardMaterial3D.new()
	dust_material.albedo_color = Color(0.68, 0.66, 0.60, 0.34)
	dust_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dust_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust_mesh.material = dust_material
	particles.draw_pass_1 = dust_mesh
	get_parent().add_child(particles)
	particles.global_position = global_position + global_transform.basis.z * 0.28 + Vector3(0.0, 0.07, 0.0)
	var timer := get_tree().create_timer(0.7)
	timer.timeout.connect(func():
		if is_instance_valid(particles):
			particles.queue_free()
	)

func _spawn_grind_sparks() -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Rail grind sparks"
	particles.amount = 18
	particles.lifetime = 0.26
	particles.one_shot = true
	particles.explosiveness = 1.0
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = 42.0
	process.initial_velocity_min = 1.2
	process.initial_velocity_max = 4.6
	process.gravity = Vector3(0.0, -9.0, 0.0)
	process.scale_min = 0.022
	process.scale_max = 0.045
	var spark_color := Color("ffb45c")
	match current_grind_style:
		"NOSEGRIND": spark_color = Color("f0d18a")
		"CROOKED GRIND": spark_color = Color("75d8c5")
		"BLUNTSLIDE": spark_color = Color("f07858")
	process.color = spark_color
	particles.process_material = process
	var spark_mesh := SphereMesh.new()
	spark_mesh.radius = 0.018
	spark_mesh.height = 0.036
	var spark_material := StandardMaterial3D.new()
	spark_material.albedo_color = spark_color
	spark_material.emission_enabled = true
	spark_material.emission = spark_color
	spark_material.emission_energy_multiplier = 2.2
	spark_mesh.material = spark_material
	particles.draw_pass_1 = spark_mesh
	get_parent().add_child(particles)
	particles.global_position = global_position + Vector3(0.0, 0.72, 0.0)
	var timer := get_tree().create_timer(0.5)
	timer.timeout.connect(func():
		if is_instance_valid(particles):
			particles.queue_free()
	)

func _spawn_landing_sparks(impact_speed: float) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Skateboard landing sparks"
	particles.amount = 12 if impact_speed < 9.0 else 20
	particles.lifetime = 0.19
	particles.one_shot = true
	particles.explosiveness = 0.96
	particles.emitting = true
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3(0.0, 0.58, 0.0)
	process.spread = 74.0
	process.initial_velocity_min = 0.7
	process.initial_velocity_max = 2.1
	process.gravity = Vector3(0.0, -8.0, 0.0)
	process.scale_min = 0.012
	process.scale_max = 0.028
	process.color = Color("f0bb78")
	particles.process_material = process
	var mesh := SphereMesh.new()
	mesh.radius = 0.018
	mesh.height = 0.036
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f4c57f")
	material.emission_enabled = true
	material.emission = Color("ef9c4c")
	material.emission_energy_multiplier = 1.5
	mesh.material = material
	particles.draw_pass_1 = mesh
	get_parent().add_child(particles)
	particles.global_position = global_position + Vector3(0.0, 0.15, 0.0)
	var timer := get_tree().create_timer(0.45)
	timer.timeout.connect(func():
		if is_instance_valid(particles):
			particles.queue_free()
	)

func _spawn_landing_dust(impact_speed: float) -> void:
	var particles := GPUParticles3D.new()
	particles.name = "Landing dust burst"
	particles.amount = 18 if impact_speed < 9.0 else 28
	particles.lifetime = 0.38
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emitting = true
	var process := ParticleProcessMaterial.new()
	process.direction = Vector3.UP
	process.spread = 78.0
	process.initial_velocity_min = 0.8
	process.initial_velocity_max = 2.8 + minf(impact_speed * 0.06, 1.0)
	process.gravity = Vector3(0.0, -7.0, 0.0)
	process.scale_min = 0.035
	process.scale_max = 0.075
	process.color = Color(0.72, 0.68, 0.59, 0.58)
	particles.process_material = process
	var puff := SphereMesh.new()
	puff.radius = 0.035
	puff.height = 0.07
	var puff_material := StandardMaterial3D.new()
	puff_material.albedo_color = Color(0.72, 0.68, 0.59, 0.58)
	puff_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = puff_material
	particles.draw_pass_1 = puff
	get_parent().add_child(particles)
	particles.global_position = global_position + Vector3(0.0, 0.16, 0.0)
	var timer := get_tree().create_timer(0.8)
	timer.timeout.connect(func():
		if is_instance_valid(particles):
			particles.queue_free()
	)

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
	var push_pose := (pushing_requested or push_cycle > 0.001) and grounded and not grinding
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
	steering_yaw = -steer_amount * lerpf(0.18, 0.34, steer_speed)
	if trick_active:
		var phase := clampf(trick_clock / trick_duration, 0.0, 1.0)
		# A fast flick at the beginning followed by a controlled catch near landing.
		# The deck's local origin is its geometric centre, so rotations stay centred.
		var tail_pop_pitch := 0.24 * (1.0 - smoothstep(0.10, 0.34, phase))
		board_spin.quaternion = _get_runner_trick_board_rotation(phase) * Quaternion(Vector3.BACK, tail_pop_pitch)
		board.position.y = 0.23 + sin(phase * PI) * 0.095
		if absf(trick_spin) > 0.0:
			if runner_mode_active:
				# The deck completes the 360; the rider only counterbalances.
				skater_visual.rotation.y = _get_visual_stance_yaw(SKATE_STANCE_YAW + sin(phase * TAU) * 0.10 * signf(trick_spin) + steering_yaw * 0.45)
			else:
				skater_visual.rotation.y = _get_visual_stance_yaw(SKATE_STANCE_YAW + phase * PI * trick_spin + steering_yaw * 0.45)
	elif runner_trick_catch_locked and not grounded:
		# Hold the caught deck orientation through the jump. The idle blend must
		# not animate a completed 360-degree deck spin backwards.
		board.position.y = lerpf(board.position.y, 0.23, 1.0 - exp(-10.0 * delta))
	else:
		runner_trick_catch_locked = false
		var target_roll := -steer_amount * (0.22 + steer_speed * 0.17)
		var target_pitch := -0.16 if grounded and (Input.is_action_pressed("manual") or manual_stick_active) else 0.0
		if not grounded:
			target_pitch = clampf(-velocity.y * 0.008, -0.10, 0.12)
			if runner_mode_active:
				target_pitch = 0.0
		var blend := 1.0 - exp(-9.0 * delta)
		board_spin.rotation.z = lerpf(board_spin.rotation.z, target_pitch, blend)
		board_spin.rotation.y = lerp_angle(board_spin.rotation.y, steering_yaw, blend)
		board_spin.rotation.x = lerpf(board_spin.rotation.x, target_roll, blend)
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
		board_spin.rotation.z = lerpf(board_spin.rotation.z, target_pitch + pop_pitch + runner_ollie_pitch, blend)
		board.position.y = lerpf(board.position.y, target_deck_height + pop_snap * 0.045 + runner_deck_bob + tail_pivot_lift, 1.0 - exp(-12.0 * delta))
		skater_visual.rotation.y = lerp_angle(skater_visual.rotation.y, _get_visual_stance_yaw(SKATE_STANCE_YAW + steering_yaw * 0.78), 1.0 - exp(-7.0 * delta))
		skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -steer_amount * 0.15, blend)
	if grinding:
		var grind_phase := sin(anim_clock * 7.2) * 0.035
		match current_grind_style:
			"NOSEGRIND":
				board_spin.rotation = Vector3(0.10 + grind_phase, 0.0, -0.10)
				board.position.y = 0.145
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -0.055, 0.18)
			"CROOKED GRIND":
				board_spin.rotation = Vector3(0.04, 0.22 + grind_phase, -0.12)
				board.position.y = 0.145
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, 0.07, 0.18)
			"BLUNTSLIDE":
				board_spin.rotation = Vector3(0.16, 0.0, 0.34 + grind_phase)
				board.position.y = 0.14
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, -0.12, 0.18)
			"BOARDSLIDE":
				# Board deck is perpendicular to the rail; the trucks slide sideways.
				board_spin.rotation = Vector3(0.015 + grind_phase * 0.18, PI * 0.5 + grind_phase * 0.24, 0.0)
				board.position.y = 0.16
				if is_instance_valid(skater_visual):
					skater_visual.rotation.z = lerpf(skater_visual.rotation.z, 0.025, 0.18)
			_:
				board_spin.rotation = Vector3(grind_phase, 0.0, 0.0)
				board.position.y = 0.16
	if grounded and absf(longitudinal_speed) > 0.6:
		board_spin.rotation.x = lerpf(board_spin.rotation.x, -0.025, 1.0 - exp(-8.0 * delta))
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
	bail_clock = 4.20
	_spawn_flying_board(inherited_velocity)
	_play_stable_wipeout()
	# Keep the authored fall readable for a moment before transferring to the
	# physical ragdoll. The runner's game-over delay is longer than this blend.
	call_deferred("_start_authored_fall_then_ragdoll", inherited_velocity)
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
	await get_tree().create_timer(0.58).timeout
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
	var timer := get_tree().create_timer(4.20)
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
		_clear_ragdoll_simulator()
		if is_instance_valid(skater_visual):
			skater_visual.reparent(self, false)
			skater_visual.transform = skater_visual_home_transform
			skater_visual.visible = true
		if is_instance_valid(ragdoll_instance):
			ragdoll_instance.queue_free()
		ragdoll_instance = null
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

func _clear_ragdoll_simulator() -> void:
	if is_instance_valid(ragdoll_simulator):
		RagdollManagerScript.stop_simulation(ragdoll_simulator)
		var simulator_parent := ragdoll_simulator.get_parent()
		if simulator_parent != null:
			simulator_parent.remove_child(ragdoll_simulator)
		ragdoll_simulator.queue_free()
	ragdoll_simulator = null
	ragdoll_physical_bones.clear()
	ragdoll_ready = false


func _respawn() -> void:
	_clear_ragdoll_simulator()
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
		skater_visual.rotation.y = _get_visual_stance_yaw()
		skater_visual.visible = true
	if is_instance_valid(ragdoll_instance):
		ragdoll_instance.queue_free()
	ragdoll_instance = null
	var respawn_position := last_safe_checkpoint
	if respawn_position.y < -5.0:
		respawn_position = Vector3(0.0, 0.0, 7.0)
	global_position = respawn_position
	last_safe_checkpoint = respawn_position
	# Runner mode controls Y explicitly; floor snap can inherit an old terrain height.
	if not runner_mode_active:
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
		board_spin.rotation = Vector3.ZERO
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
	# Runner mode controls Y explicitly; floor snap can inherit an old terrain height.
	if not runner_mode_active:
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
	board_spin.rotation = Vector3.ZERO
	board.position.y = 0.16
	combo_points = 0
	combo_names.clear()
	air_time = 0.0
	landing_pose_clock = 0.0
	finish_z = -124.0

func _reset_run() -> void:
	_clear_ragdoll_simulator()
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
	runner_jump_preload = 0.0
	runner_jump_pop = 0.0
	runner_jump_catch = 0.0
	anim_clock = 0.0
	combo_multiplier = 1.0
	global_position = Vector3(0, 0.0, 7.0)
	last_safe_checkpoint = global_position
	# Runner mode controls Y explicitly; floor snap can inherit an old terrain height.
	if not runner_mode_active:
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
		if skater_visual.get_parent() != self:
			skater_visual.reparent(self, false)
		skater_visual.transform = skater_visual_home_transform
		skater_visual.visible = true
	if is_instance_valid(ragdoll_instance):
		ragdoll_instance.queue_free()
	ragdoll_instance = null
	if is_instance_valid(board):
		board.visible = true
		board_spin.rotation = Vector3.ZERO
		board.position.y = 0.16
	score_changed.emit(score, "SESSION RESET", 0)
	message_changed.emit("SESSION RESET  ·  BUILD A NEW LINE")
func _on_floor() -> bool:
	return is_on_floor()
