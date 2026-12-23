extends Node
class_name SkateAudioManager

signal rolling_intensity_changed(speed_ratio: float)

@export var quiet_volume_db: float = -54.0
@export var loud_volume_db: float = -19.0
@export var reference_speed: float = 11.5

func build_rolling_loop(sample_rate: int = 22050, duration: float = 0.40) -> AudioStreamWAV:
	var sample_count := maxi(1, int(sample_rate * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for index in range(sample_count):
		var t := float(index) / float(sample_rate)
		var fade := minf(1.0, minf(float(index) / 90.0, float(sample_count - index) / 90.0))
		var rumble := sin(TAU * 43.0 * t) * 0.22 + sin(TAU * 71.0 * t) * 0.12 + sin(TAU * 113.0 * t) * 0.06
		var grit := randf_range(-1.0, 1.0) * 0.035
		pcm.encode_s16(index * 2, int(clampf((rumble + grit) * fade, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = sample_count
	return stream

func build_sfx_stream(sound_name: String, intensity: float = 0.55) -> AudioStreamWAV:
	# Short synthesized Foley stays self-contained and cheap on mobile hardware.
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
	return stream

func create_rolling_player(owner: Node3D) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = "Continuous wheel roll"
	player.stream = build_rolling_loop()
	player.volume_db = quiet_volume_db
	player.unit_size = 6.0
	player.max_distance = 48.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	owner.add_child(player)
	player.play()
	return player

func play_sfx(emitter: Node3D, sound_name: String, intensity: float = 0.55) -> AudioStreamPlayer3D:
	if not is_instance_valid(emitter) or emitter.get_parent() == null:
		return null
	var player := AudioStreamPlayer3D.new()
	player.name = "Skate Foley " + sound_name
	player.stream = build_sfx_stream(sound_name, intensity)
	player.volume_db = -7.0
	player.unit_size = 5.5
	player.max_distance = 42.0
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	emitter.get_parent().add_child(player)
	player.global_position = emitter.global_position + Vector3(0.0, 0.35, 0.0)
	player.finished.connect(player.queue_free)
	player.play()
	return player

func update_rolling(player: AudioStreamPlayer3D, speed: float, grinding: bool, delta: float) -> void:
	if not is_instance_valid(player):
		return
	var speed_ratio := clampf(absf(speed) / maxf(reference_speed, 0.1), 0.0, 1.0)
	var target_volume := lerpf(quiet_volume_db, loud_volume_db, pow(speed_ratio, 0.72))
	if grinding:
		target_volume = maxf(target_volume, -21.0)
	player.volume_db = lerpf(player.volume_db, target_volume, 1.0 - exp(-4.5 * delta))
	player.pitch_scale = lerpf(player.pitch_scale, 0.72 + speed_ratio * 0.64, 1.0 - exp(-5.0 * delta))
	rolling_intensity_changed.emit(speed_ratio)
