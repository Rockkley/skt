extends SceneTree

const AudioManagerScript = preload("res://scripts/audio_manager.gd")

func _initialize() -> void:
	var manager := AudioManagerScript.new() as SkateAudioManager
	if manager == null:
		push_error("AUDIO_MANAGER_SMOKE: manager could not be created")
		quit(1)
		return

	var rolling_stream := manager.build_rolling_loop()
	if rolling_stream == null or not rolling_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD:
		push_error("AUDIO_MANAGER_SMOKE: rolling loop is not configured to loop")
		quit(1)
		return

	for sound_name in ["push", "pop", "landing", "grind", "bail", "coin", "turn", "scrape", "stair", "trash", "clack", "rattle"]:
		var stream := manager.build_sfx_stream(sound_name)
		if stream == null or stream.data.is_empty() or stream.mix_rate != 22050:
			push_error("AUDIO_MANAGER_SMOKE: invalid Foley stream: " + sound_name)
			quit(1)
			return

	var emitter := Node3D.new()
	root.add_child(emitter)
	emitter.add_child(manager)
	var rolling_player := manager.create_rolling_player(emitter)
	if not is_instance_valid(rolling_player) or rolling_player.stream == null:
		push_error("AUDIO_MANAGER_SMOKE: rolling player could not be created")
		quit(1)
		return

	var foley_player := manager.play_sfx(emitter, "pop", 0.48)
	if not is_instance_valid(foley_player) or foley_player.stream == null:
		push_error("AUDIO_MANAGER_SMOKE: Foley player could not be created")
		quit(1)
		return

	print("AUDIO_MANAGER_SMOKE_OK")
	quit(0)
