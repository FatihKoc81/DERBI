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
	_t += delta
	var ex := excitement
	# tezahürat dalga dalga gelir (yaklaşık 40 sn'de bir, 16 sn), heyecan yükselince uğultuya karışır
	var ch := smoothstep(0.35, 0.65, sin(_t * 0.157 + 0.6)) * (1.0 - smoothstep(0.55, 0.85, ex))
	var want := [0.26 + 0.2 * ex, 0.17 * ch, 0.62 * smoothstep(0.28, 1.0, ex)]
	for i in 3:
		var v: float = lerpf(_vol[i], want[i], clampf(delta * 3.0, 0.0, 1.0))
		_vol[i] = v
		_layers[i].volume_db = linear_to_db(maxf(v, 0.0005))
