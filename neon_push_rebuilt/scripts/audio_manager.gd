extends Node3D

var rolling_player: AudioStreamPlayer3D
var effect_players: Dictionary = {}
var effect_streams: Dictionary = {}
var quiet_volume_db := -52.0
var loud_volume_db := -17.0
var reference_speed := 11.5

func _ready() -> void:
	rolling_player = AudioStreamPlayer3D.new()
	rolling_player.name = "Generated skateboard rolling loop"
	rolling_player.max_distance = 38.0
	rolling_player.unit_size = 8.0
	rolling_player.volume_db = quiet_volume_db
	rolling_player.stream = _build_rolling_loop()
	add_child(rolling_player)
	rolling_player.play()
	for effect_name in ["pop", "land", "grind", "bail"]:
		var player := AudioStreamPlayer3D.new()
		player.name = "Generated " + effect_name + " sound"
		player.max_distance = 28.0
		player.unit_size = 7.0
		add_child(player)
		effect_players[effect_name] = player
		effect_streams[effect_name] = _build_effect(effect_name)

func _build_rolling_loop(sample_rate: int = 22050, duration: float = 0.48) -> AudioStreamWAV:
	var sample_count := maxi(1, int(sample_rate * duration))
	var pcm := PackedByteArray()
	pcm.resize(sample_count * 2)
	for index in range(sample_count):
		var t := float(index) / float(sample_rate)
		var fade := minf(1.0, minf(float(index) / 100.0, float(sample_count - index) / 100.0))
		var rumble := sin(TAU * 41.0 * t) * 0.20 + sin(TAU * 67.0 * t) * 0.11 + sin(TAU * 109.0 * t) * 0.055
		var grit := randf_range(-1.0, 1.0) * 0.025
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

func _build_effect(kind: String, sample_rate: int = 22050) -> AudioStreamWAV:
	var duration := 0.22
	match kind:
		"pop": duration = 0.16
		"land": duration = 0.24
		"grind": duration = 0.30
		"bail": duration = 0.38
	var count := int(sample_rate * duration)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var base_frequency := 120.0
	var noise_amount := 0.12
	match kind:
		"pop":
			base_frequency = 185.0
			noise_amount = 0.48
		"land":
			base_frequency = 72.0
			noise_amount = 0.32
		"grind":
			base_frequency = 930.0
			noise_amount = 0.24
		"bail":
			base_frequency = 96.0
			noise_amount = 0.56
	for index in range(count):
		var t := float(index) / float(sample_rate)
		var progress := float(index) / float(maxi(count - 1, 1))
		var envelope := pow(1.0 - progress, 2.2)
		var sweep := base_frequency * (1.0 + (1.0 - progress) * (1.5 if kind == "pop" else 0.35))
		var tone := sin(TAU * sweep * t) * (1.0 - noise_amount)
		var noise := randf_range(-1.0, 1.0) * noise_amount
		var sample := clampf((tone + noise) * envelope * 0.72, -1.0, 1.0)
		pcm.encode_s16(index * 2, int(sample * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = pcm
	return stream

func update_rolling(speed: float, grinding: bool, delta: float) -> void:
	if not is_instance_valid(rolling_player):
		return
	var speed_ratio := clampf(absf(speed) / maxf(reference_speed, 0.1), 0.0, 1.0)
	var target_volume := lerpf(quiet_volume_db, loud_volume_db, pow(speed_ratio, 0.72))
	if grinding:
		target_volume = maxf(target_volume, -20.0)
	rolling_player.volume_db = lerpf(rolling_player.volume_db, target_volume, 1.0 - exp(-4.5 * delta))
	rolling_player.pitch_scale = lerpf(rolling_player.pitch_scale, 0.72 + speed_ratio * 0.64, 1.0 - exp(-5.0 * delta))

func play_effect(kind: String) -> void:
	if not effect_players.has(kind) or not effect_streams.has(kind):
		return
	var player := effect_players[kind] as AudioStreamPlayer3D
	player.stream = effect_streams[kind]
	player.play()
