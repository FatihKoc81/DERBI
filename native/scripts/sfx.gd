class_name Sfx
extends Node
## Maç sesleri. 3.31: tribün uğultusu artık hazır döngülerden (sakin uğultu + tezahürat + coşku) ses düzeyi karıştırılarak çalınır;
## eskiden her örnek (saniyede 22050) GDScript'te hesaplanıyor, telefonda her karede işlemci yiyor, takılmadan sonra birikip
## yeni takılma yaratıyordu. Sesler tools/audio/make_sfx.py ile üretilir (tamamı sentez).

const ONE := ["kick", "kick2", "soft", "bounce", "whistle", "whistle_long", "post", "net", "goal", "ooh"]
var excitement := 0.2
var _target_ex := 0.2
var _pool: Array[AudioStreamPlayer] = []
var _layers: Array[AudioStreamPlayer] = []
var _vol := [0.0, 0.0, 0.0]
var _t := 0.0
var _crowd_floor := 0.20
var _mic_db := 0.0
var _duck := 0.0
var _roar := 0.0
var _wave := 0.0
static var _streams := {}

static func _load_streams() -> void:
	if not _streams.is_empty():
		return
	for n in ONE:
		_streams[n] = load("res://assets/audio/%s.wav" % n)
	for n in ["crowd_calm", "crowd_roar", "crowd_chant"]:
		var w: AudioStreamWAV = load("res://assets/audio/%s.wav" % n)
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = int(w.get_length() * w.mix_rate)
		_streams[n] = w

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load_streams()
	for n in ["crowd_calm", "crowd_chant", "crowd_roar"]:
		var p := AudioStreamPlayer.new()
		p.stream = _streams[n]
		p.volume_db = -60.0
		add_child(p)
		p.play(randf() * 4.0)
		_layers.append(p)
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

func play(name: String, vol_db := 0.0, pitch := 1.0) -> void:
	if not _streams.has(name):
		return
	var field := name in ["kick", "kick2", "soft", "post", "bounce", "net"]
	if name in ["whistle", "whistle_long"]: _duck = 0.55
	if name == "goal": _roar = 2.6
	for p in _pool:
		if not p.playing:
			p.stream = _streams[name]
			p.volume_db = vol_db + (_mic_db if field else 0.0)
			p.pitch_scale = pitch
			p.play()
			return

func set_play(danger: float, late: float, pitch_z: float, shot: bool) -> void:
	# Ana kameraya yakın taçta saha mikrofonu öne çıkar. Düdükte tribün kısılır.
	_mic_db = lerpf(-3.6, 0.8, smoothstep(-34.0, 32.0, pitch_z))
	_crowd_floor = 0.22 + danger * 0.32 + late * (0.05 + danger * 0.10)
	if shot: _crowd_floor = maxf(_crowd_floor, 0.74)
	_wave = late * 0.22

func set_excitement(v: float) -> void:
	_target_ex = clampf(v, 0.0, 1.0)

func _process(delta: float) -> void:
	var paused := get_tree().paused
	var activity := maxf(_target_ex, maxf(_crowd_floor, smoothstep(0.0, 1.6, _roar)))
	excitement = lerpf(excitement, activity, 1.0 - exp(-delta * (4.4 if activity > excitement else 1.65)))
	_target_ex = lerpf(_target_ex, 0.2, 1.0 - exp(-delta * 0.68))
	_crowd_floor = move_toward(_crowd_floor, 0.20, delta * 0.18)
	_duck = maxf(0.0, _duck - delta)
	_roar = maxf(0.0, _roar - delta)
	_t += delta
	var ex := excitement
	# tezahürat dalga dalga gelir (yaklaşık 40 sn'de bir, 16 sn), heyecan yükselince uğultuya karışır
	var ch := smoothstep(0.35, 0.65, sin(_t * 0.157 + 0.6)) * (1.0 - smoothstep(0.55, 0.85, ex))
	var gain := (0.18 if paused else 1.0) * (1.0 - 0.45 * smoothstep(0.0, 0.35, _duck))
	for i in 3:
		var target := 0.23 + 0.16 * ex
		if i == 1: target = (0.17 + 0.13 * _wave) * ch
		if i == 2: target = 0.58 * smoothstep(0.25, 1.0, ex)
		var v: float = lerpf(_vol[i], target * gain, 1.0 - exp(-delta * 6.0))
		_vol[i] = v
		_layers[i].volume_db = linear_to_db(maxf(v, 0.0005))
