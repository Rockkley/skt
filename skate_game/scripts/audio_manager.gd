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
