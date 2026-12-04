class_name Sfx
extends Node
## Prosedürel sesler: kalabalık uğultusu (akış), vuruş, düdük, direk, file.

const RATE := 22050
var crowd_player: AudioStreamPlayer
var crowd_pb: AudioStreamGeneratorPlayback
var excitement := 0.2
var _target_ex := 0.2
var _lp := 0.0
var _lp2 := 0.0
var _t := 0.0
var _pool: Array[AudioStreamPlayer] = []
var _streams := {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = RATE
	gen.buffer_length = 0.25
	crowd_player = AudioStreamPlayer.new()
	crowd_player.stream = gen
	crowd_player.volume_db = -9.0
	add_child(crowd_player)
	crowd_player.play()
	crowd_pb = crowd_player.get_stream_playback() as AudioStreamGeneratorPlayback
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_streams["kick"] = _make(0.14, func(t: float) -> float: return (sin(TAU * (70.0 + 60.0 * exp(-t * 40.0)) * t) * 0.9 + randf_range(-1, 1) * exp(-t * 90.0) * 0.6) * exp(-t * 26.0))
	_streams["soft"] = _make(0.1, func(t: float) -> float: return (sin(TAU * 110.0 * t) * 0.5 + randf_range(-1, 1) * exp(-t * 120.0) * 0.3) * exp(-t * 35.0))
	_streams["whistle"] = _make(0.45, func(t: float) -> float: return sin(TAU * 2900.0 * t + sin(TAU * 32.0 * t) * 6.0) * 0.45 * minf(1.0, t * 40.0) * minf(1.0, (0.45 - t) * 30.0))
	_streams["whistle_long"] = _make(1.3, func(t: float) -> float: return sin(TAU * 2850.0 * t + sin(TAU * 30.0 * t) * 6.0) * 0.45 * minf(1.0, t * 40.0) * minf(1.0, (1.3 - t) * 20.0) * (0.6 if fmod(t, 0.45) > 0.38 else 1.0))
	_streams["post"] = _make(0.6, func(t: float) -> float: return (sin(TAU * 1250.0 * t) * 0.5 + sin(TAU * 2310.0 * t) * 0.25) * exp(-t * 9.0))
	_streams["net"] = _make(0.35, func(t: float) -> float: return randf_range(-1, 1) * 0.35 * exp(-t * 12.0))

func _make(length: float, f: Callable) -> AudioStreamWAV:
	var n := int(length * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var v := clampf(f.call(float(i) / RATE), -1.0, 1.0)
		data.encode_s16(i * 2, int(v * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w

func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(name):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _streams[name]
			p.volume_db = vol_db
			p.pitch_scale = pitch
			p.play()
			return

func set_excitement(v: float) -> void:
	_target_ex = clampf(v, 0.0, 1.0)

func _process(delta: float) -> void:
	excitement = lerpf(excitement, _target_ex, clampf(delta * 1.6, 0.0, 1.0))
	_target_ex = lerpf(_target_ex, 0.2, clampf(delta * 0.25, 0.0, 1.0))
	if crowd_pb == null:
		return
	var frames := crowd_pb.get_frames_available()
	var vol := 0.18 + excitement * 0.55
	var bright := 0.06 + excitement * 0.22
	for i in frames:
		_t += 1.0 / RATE
		var w := randf_range(-1.0, 1.0)
		_lp += (w - _lp) * bright
		_lp2 += (_lp - _lp2) * 0.25
		var swell := 0.75 + 0.25 * sin(_t * 0.7) * sin(_t * 0.31 + 1.0)
		var chant := 0.0
		if excitement < 0.5:
			chant = sin(TAU * 220.0 * _t) * 0.04 * maxf(0.0, sin(_t * 2.6)) * maxf(0.0, sin(_t * 0.2))
		var s := (_lp2 * 2.2 * swell + chant) * vol
		crowd_pb.push_frame(Vector2(s, s * 0.96))
