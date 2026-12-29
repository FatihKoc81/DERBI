class_name Footballer
extends Node3D
## Sahadaki oyuncu: maç durumu (hız, yön, eylem) + iskeletli PlayerModel görünümü. Poz saf fonksiyondur;
## tekrar oynatımı pose_state() kayıtlarını apply_state() ile çizer.

const BOOTS := [Color(0.05, 0.05, 0.06), Color(0.95, 0.95, 0.96), Color(0.98, 0.42, 0.05), Color(0.1, 0.75, 0.95),
	Color(0.95, 0.25, 0.55), Color(0.85, 0.7, 0.2), Color(0.55, 0.95, 0.2), Color(0.85, 0.1, 0.1)]

var team := 0
var index := 0
var role := "MID"
var pname := ""
var number := 1
var stats: Dictionary = {}
var slot := Vector2.ZERO
var vel := Vector3.ZERO
var facing := 0.0
var stamina := 1.0
var anim := "run"           # run, kick, slide, tackle, dive, celebrate, throw, fall, header, trap, skill, drag, stepover, roulette, elastico, ballroll, feint, catch, card, dejected, clap
var anim_t := 0.0
var anim_side := 1.0
var windup := 0.0
var _wu_tgt := 0.0
var _wu_hold := 0.0
var _wu_pow := 0.5
var _wu_in := 0.0
var kick_kind := "pass"     # pass, shot, lob, chip, volley, gk_kick
var dive_kind := "dive"     # dive_low, dive, dive_high
var cel_kind := "cel_run"
var phase := 0.0
var stun := 0.0
var touch_cd := 0.0
var tackle_cd := 0.0
var think_t := 0.0
var lean := Vector2.ZERO          # x: yana yatma (dönüş), y: öne eğilme (ivme)
var stance := 0                   # PlayerModel.ST_*
var look_target := Vector3.ZERO
var look_on := false
var yellow := 0
var sent_off := false
var rating := 6.0                 # maç notu
var goals := 0
var assists := 0
var energy := 1.0                 # maç boyu yorgunluk (1 dinç, 0.25 bitkin)
var skill_cd := 0.0
var skill_stars := 2
var evade_t := 0.0                # >0: çalım sırasında top koruma (müdahaleye karşı)
var skill_v := Vector3.ZERO       # çalımın hız vektörü (skill_dur boyunca korunur)
var skill_dur := 0.0
var last_skill := ""
# 3.31 iki evreli çalım: başlangıç yönü, yan (+1 sol), çıkış anı (0..1), süre, aldatma evresinin hızı; top saklama
var skill_f := Vector3(0, 0, 1)
var skill_side := 1.0
var skill_go := 0.4
var skill_len := 0.4
var skill_pre := Vector3.ZERO
var shield_t := 0.0
var phase_s := 0.0                # saklamada geçen süre
const SKILL_ANIMS := ["skill", "drag", "cruyff", "stepover", "double", "roulette", "elastico", "ballroll", "feint", "rainbow"]

## Topun oyuncuya göre yeri (model uzayı): çalım ve top sürmede ayak topa uzanır.
var skill_request_side := 0.0
var skill_ist := 0.0                # R2'ye basıldı, ayağın topa yetişmesi bekleniyor
var iste := Vector3.ZERO           # topla gitmek istediği hız (Match._accel yazar; top sürme dokunuşu buna göre yönlenir)
func set_ball_local(b: Vector3) -> void:
	var d := b - position
	var c := cos(facing)
	var sn := sin(facing)
	model.ball_l = Vector3(d.x * c - d.z * sn, d.y, d.x * sn + d.z * c) / maxf(model.scale.y, 0.5)
var foot := "R"
var pos_label := ""
var overall := 70
var assist_from: Footballer = null
var assist_t := -100.0
# Topsuz oyun (YZ): savunma arkasına koşu, pas istasyonu, pas isteme
var run_t := 0.0                  # >0: savunma arkasına koşuda
var run_goal := Vector3.ZERO
var run_cd := 0.0
var space_t := 0.0                # boş alan aramasının yenilenme sayacı
var space_pt := Vector3.ZERO       # Pas istasyonu veya dizilişe göre fark. space_rank ile eşleşir.
var space_rank := -2
var space_owner: Footballer
var wants_ball := false           # pas istiyor (insan takımında başında işaret)
var call_lbl: Label3D = null
var ms := {}                      # maç istatistiği: pas, pas_ok, sut, isabet, kapma, kurtaris, faul
var _kit: Dictionary = {}
var look: Dictionary = {}
var model: PlayerModel
## Top sürme duruşu hedefi: Match top sahibine her kare 1 yazar, tick tüketir
var drib_tgt := 0.0
var ring: MeshInstance3D
var _prev_facing := 0.0
var _prev_speed := 0.0
var _lv := Vector2.ZERO
var _look := Vector2.ZERO

static var _ring_mat: ShaderMaterial

func setup(t: int, i: int, data: Dictionary, kit: Dictionary, keeper_kit: Dictionary) -> void:
	team = t
	index = i
	role = data.role
	pname = data.name
	number = data.number
	stats = data.stats
	slot = data.slot
	pos_label = data.get("pos", role)
	overall = int(data.get("overall", 70))
	skill_stars = int(data.get("skill", 2))
	foot = data.get("foot", "R")
	ms = {"pas": 0, "pas_ok": 0, "sut": 0, "isabet": 0, "kapma": 0, "kurtaris": 0, "faul": 0}
	var gs := get_node_or_null("/root/GameState")
	var q: int = gs.quality if gs else 2
	var k: Dictionary = (keeper_kit if role == "GK" else kit).duplicate()
	if role == "GK":
		k["keeper"] = true
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(pname) + t * 977 + i * 31
	_js = absi(hash(pname) + t * 977 + i * 31)
	if not k.has("boots"):
		k["boots"] = BOOTS[rng.randi() % BOOTS.size()] if role != "REF" else BOOTS[0]
	look = data.get("look", {}).duplicate()
	if look.is_empty():
		look = {"skin": int(data.get("skin", 1)), "hair_color": int(data.get("hair", 0)), "hair_style": rng.randi() % PlayerModel.HAIR_STYLES,
			"beard": [0.0, 0.0, 0.4, 0.8][rng.randi() % 4], "height": rng.randf_range(0.95, 1.05)}
	_kit = k
	model = PlayerModel.new()
	add_child(model)
	model.build(look, k, 0, q >= 1)
	model.set_number(number if role != "REF" else -1, PlayerModel.shirt_name(pname))
	ring = MeshInstance3D.new()
	var rp := PlaneMesh.new()
	rp.size = Vector2(3.4, 3.4)
	ring.mesh = rp
	ring.position.y = 0.025
	ring.material_override = _ring()
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)
	_apply()

## Oyuncu değişikliği: aynı düğüm yeni oyuncunun kimliğini ve görünümünü alır (mevki/slot korunur).
func replace_identity(data: Dictionary) -> void:
	pname = data.name
	number = data.number
	stats = data.stats
	pos_label = data.get("pos", role)
	overall = int(data.get("overall", 70))
	skill_stars = int(data.get("skill", 2))
	foot = data.get("foot", "R")
	if data.has("role") and data.role == "GK":
		role = "GK"
	look = data.get("look", look).duplicate()
	energy = 1.0
	stamina = 1.0
	yellow = 0
	goals = 0
	assists = 0
	rating = 6.0
	ms = {"pas": 0, "pas_ok": 0, "sut": 0, "isabet": 0, "kapma": 0, "kurtaris": 0, "faul": 0}
	anim = "run"
	anim_t = 0.0
	var gs := get_node_or_null("/root/GameState")
	var q: int = gs.quality if gs else 2
	var wet := 0.0
	if model:
		wet = model.wet_amount
		model.queue_free()
	model = PlayerModel.new()
	add_child(model)
	model.build(look, _kit, 0, q >= 1)
	model.set_number(number, PlayerModel.shirt_name(pname))
	PlayerModel.plate_flush()
	model.set_wet(wet)
	_apply()

func set_kit(kit: Dictionary) -> void:
	var k := kit.duplicate()
	if role == "GK":
		k["keeper"] = true
	model.set_kit(k)

func set_wet(w: float) -> void:
	model.set_wet(w)

## Seçili oyuncu halkası: parlak halka + bakış yönünü gösteren ok (FIFA/PES tarzı gösterge).
static func _ring() -> ShaderMaterial:
	if _ring_mat == null:
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.12, 0.93, 0.76);
void fragment(){
	// 3.34: ince, geniş turkuaz halka; dışında koşu yönünü gösteren küçük üçgen
	vec2 p = (UV - 0.5) * 3.4;                                  // m
	float r = length(p);
	float w = fwidth(r) + 0.004;
	float ring = smoothstep(1.09 - w, 1.09, r) * (1.0 - smoothstep(1.155, 1.155 + w, r));
	float y = p.y - 1.27;                                       // model önü +Z -> UV.y artışı
	float tri = step(0.0, y) * step(abs(p.x), 0.2 - y * 0.62);
	float a = max(ring, tri);
	ALBEDO = tint;
	ALPHA = a * 0.95;
}
"""
		_ring_mat = ShaderMaterial.new()
		_ring_mat.shader = sh
	return _ring_mat

func set_controlled(_on: bool) -> void:
	ring.visible = false      # 3.36: yerde halka yok; baş üstündeki üçgen yeter (MatchHud._update_tag)

func set_call(on: bool) -> void:
	if on and call_lbl == null:
		call_lbl = Label3D.new()
		call_lbl.text = "▼"
		call_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		call_lbl.fixed_size = true
		call_lbl.pixel_size = 0.0003
		call_lbl.font_size = 24
		call_lbl.modulate = Color(1.0, 0.92, 0.45, 0.85)
		call_lbl.outline_size = 8
		call_lbl.outline_modulate = Color(0, 0, 0, 0.7)
		call_lbl.no_depth_test = true
		call_lbl.position.y = 2.25
		add_child(call_lbl)
	if call_lbl:
		call_lbl.visible = on

func forward() -> Vector3:
	return Vector3(sin(facing), 0.0, cos(facing))

func stat(k: String) -> float:
	return float(stats.get(k, 70.0)) / 100.0

func play(a: String, side := 1.0) -> void:
	anim = a
	anim_t = 0.0
	anim_side = side

## Basılı tutulan vuruş için bacak kurulumu (her kare çağrılır; bırakılınca söner).
func set_windup(amount: float, power: float, inside: float) -> void:
	_wu_tgt = clampf(amount, 0.0, 1.0)
	_wu_hold = 0.06
	_wu_pow = power
	_wu_in = inside

func play_kick(kind: String, side := 1.0) -> void:
	model.kick_wu = windup
	windup = 0.0
	_wu_hold = 0.0
	kick_kind = kind
	play("kick", side)

func model_anim() -> String:
	match anim:
		"kick":
			return kick_kind
		"dive":
			return dive_kind
		"throw":
			return "gk_throw" if role == "GK" else "throw"
		"celebrate":
			return cel_kind
	return anim

func cur_length() -> float:
	return PlayerModel.anim_length(model_anim())

func in_skill() -> bool:
	return anim in SKILL_ANIMS and anim_t < cur_length()

func busy() -> bool:
	return stun > 0.0 or ((anim in ["slide", "dive", "fall", "throw", "tackle", "card", "dejected"] or (anim == "kick" and kick_kind == "bicycle")) and anim_t < cur_length())

static func anim_length(a: String) -> float:
	match a:
		"kick": return 0.4
		"dive": return 1.1
		"throw": return 0.75
		"celebrate": return 99.0
	return PlayerModel.anim_length(a)

func turn_toward(dir: Vector3, rate: float, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	var target := atan2(dir.x, dir.z)
	var diff := wrapf(target - facing, -PI, PI)
	facing += clampf(diff, -rate * delta, rate * delta)

func tick(delta: float) -> void:
	anim_t += delta
	stun = maxf(0.0, stun - delta)
	touch_cd = maxf(0.0, touch_cd - delta)
	tackle_cd = maxf(0.0, tackle_cd - delta)
	skill_cd = maxf(0.0, skill_cd - delta)
	evade_t = maxf(0.0, evade_t - delta)
	skill_dur = maxf(0.0, skill_dur - delta)
	shield_t = maxf(0.0, shield_t - delta)
	phase_s = phase_s + delta if shield_t > 0.0 else 0.0
	model.shield = move_toward(model.shield, 1.0 if shield_t > 0.0 else 0.0, delta * 6.0)
	var spd := Vector2(vel.x, vel.z).length()
	# Yorgunluk ve boy adım ritmini hafifçe değiştirir. Küçük adımda döngü aniden sıçramaz.
	var gait := lerpf(2.2, 4.6 + 0.75 * spd, smoothstep(0.12, 0.88, spd))
	var cadence := clampf(1.0 / maxf(model.scale.y, 0.85), 0.93, 1.08)
	phase += delta * gait * lerpf(1.0, cadence * (1.0 + 0.035 * (1.0 - energy)), smoothstep(1.0, 4.0, spd))
	if delta > 0.0:
		var turn := wrapf(facing - _prev_facing, -PI, PI) / delta
		var accel := (spd - _prev_speed) / delta
		lean.x = lerpf(lean.x, clampf(-turn * spd * 0.012, -0.32, 0.32), 1.0 - exp(-10.0 * delta))
		lean.y = lerpf(lean.y, clampf(accel * 0.02, -0.18, 0.2), 1.0 - exp(-6.0 * delta))
	_prev_facing = facing
	_prev_speed = spd
	model.dribble = move_toward(model.dribble, drib_tgt, delta * 5.0)
	model.omuz = model.omuz.lerp(temas, 1.0 - exp(-(11.0 if temas != Vector2.ZERO else 6.0) * delta))
	model.hazir = move_toward(model.hazir, hazir, delta * 3.0)
	temas_t = temas_t + delta if temas != Vector2.ZERO else maxf(0.0, temas_t - delta * 2.0)
	temas = Vector2.ZERO
	saril_t -= delta
	model.touch_t += delta
	model.gk_ready = move_toward(model.gk_ready, gk_tgt if anim == "run" else 0.0, delta * 3.0)
	drib_tgt = 0.0
	model.kontrol.y += delta
	_jest_adim(delta, spd)
	if _wu_hold > 0.0:
		_wu_hold -= delta
		windup = move_toward(windup, _wu_tgt, delta * 7.0)
	else:
		windup = move_toward(windup, 0.0, delta * 6.0)
	if anim != "run" and anim_t >= cur_length():
		anim = "run"
	rotation.y = facing
	var fwd := forward()
	var left := Vector3(cos(facing), 0.0, -sin(facing))
	_lv = Vector2(vel.dot(left), vel.dot(fwd))
	var want := Vector2.ZERO
	if look_on:
		var to := look_target - (position + Vector3(0, 1.65, 0))
		var hz := Vector2(to.x, to.z).length()
		if hz > 0.3:
			want.x = clampf(wrapf(atan2(to.x, to.z) - facing, -PI, PI), -1.15, 1.15)
			want.y = clampf(atan2(-to.y, hz) * 0.7, -0.35, 0.5)
			# 3.38: topsuz oyuncu ara sıra omzunun üstünden etrafına bakar
			_omuz_bak += delta
			if _omuz_bak > 3.0 and hz > 12.0 and spd > 0.8:
				if _omuz_bak > 3.65:
					_omuz_bak = -3.5 * _jr()
				else:
					want = Vector2(-1.1 if want.x > 0.0 else 1.1, 0.0)
	_look = _look.lerp(want, 1.0 - exp(-7.0 * delta))
	# Poz (iskelet) kare başına bir kez: bir karede birden çok fizik adımı işlense de yalnız sonuncusu çizilir
	_pose_dirty = true

var _pose_dirty := false
var temas := Vector2.ZERO      # 3.36: bu adımdaki temas (Match._temas yazar), modele yumuşayarak geçer
var temas_t := 0.0             # kesintisiz omuz teması süresi
var hazir := 0.0
## 3.38 beden dili. bekle: Match her adım yazar (1 oyun durdu ya da top çok uzakta, 2 tören); tick okuyup sıfırlar.
var bekle := 0
var _bekle_t := 0.0
var _jest := 0
var _jest_t := 0.0
var _jest_ara := 0.0
var _js := 0
var _jc := 0
var _omuz_bak := 0.0
func _jr() -> float:           # maçın rastgele sayı sırasını bozmayan, oyuncuya özgü sayı
	_jc += 1
	return fposmod(sin(float(_js % 10007) * 0.731 + _jc * 12.9898) * 43758.5453, 1.0)

func _jest_adim(delta: float, spd: float) -> void:
	_jest_t -= delta
	_jest_ara -= delta
	var uygun := anim == "run" and stance == PlayerModel.ST_NONE and stun <= 0.0
	if not uygun:
		_jest = 0
		_bekle_t = 0.0
	elif bekle > 0:
		_bekle_t += delta
		if _jest_t <= 0.0 and _bekle_t > 0.35 + 1.4 * fposmod(float(_js % 97) * 0.137, 1.0):
			var l: Array
			if bekle == 2:
				l = [PlayerModel.J_ARKADA, PlayerModel.J_RAHAT, PlayerModel.J_ARMA, PlayerModel.J_ARKADA, PlayerModel.J_TEKEL]
			elif role == "GK":
				l = [PlayerModel.J_GOSTER_R, PlayerModel.J_ALKIS, PlayerModel.J_RAHAT, PlayerModel.J_GOSTER_L, PlayerModel.J_BELDE]
			elif energy < 0.62:
				l = [PlayerModel.J_DIZDE, PlayerModel.J_BELDE, PlayerModel.J_TER, PlayerModel.J_DIZDE, PlayerModel.J_TEKEL, PlayerModel.J_FORMA]
			else:
				l = [PlayerModel.J_BELDE, PlayerModel.J_RAHAT, PlayerModel.J_TEKEL, PlayerModel.J_GOSTER_R, PlayerModel.J_TER, PlayerModel.J_FORMA, PlayerModel.J_GOSTER_L, PlayerModel.J_RAHAT, PlayerModel.J_ALKIS, PlayerModel.J_ESNE]
			_jest = l[int(_jr() * l.size()) % l.size()]
			_jest_t = 1.6 + _jr() if _jest in [PlayerModel.J_GOSTER_R, PlayerModel.J_GOSTER_L, PlayerModel.J_ALKIS, PlayerModel.J_TER, PlayerModel.J_FORMA] else 5.0 + 4.0 * _jr()
		if spd > 2.4 and not _jest in [PlayerModel.J_GOSTER_R, PlayerModel.J_GOSTER_L, PlayerModel.J_ALKIS]:
			_jest = 0
			_jest_t = 0.0
	else:
		_bekle_t = 0.0
		if _jest_t <= 0.0 or not _jest in [PlayerModel.J_ISTE_R, PlayerModel.J_ISTE_L]:
			_jest = 0
		if wants_ball and _jest == 0 and _jest_ara <= 0.0 and look_on:
			_jest = PlayerModel.J_ISTE_L if _look.x > 0.0 else PlayerModel.J_ISTE_R      # topa yakın kolunu kaldırır
			_jest_t = 0.9 + 0.7 * _jr()
			_jest_ara = _jest_t + 2.5 + 4.0 * _jr()
	bekle = 0
	var j := model.jest
	if int(j.x) == _jest and _jest != 0:
		j.y = move_toward(j.y, 1.0, delta * (3.6 if _jest in [PlayerModel.J_ISTE_R, PlayerModel.J_ISTE_L] else 2.2))
	else:
		j.y = move_toward(j.y, 0.0, delta * (4.5 if spd > 2.4 else 2.6))
		if j.y <= 0.0:
			j.x = _jest
	model.jest = j

## 3.38 topu alırken: yükseklik ve hıza göre ayak içi, uyluk ya da göğüs (yalnız görünüş)
func kontrol_et(b: Vector3, hiz: float) -> void:
	set_ball_local(b)
	var tur := 3 if b.y > 1.0 else (2 if b.y > 0.5 else 1)
	if tur == 1 and hiz < 4.5 or b.y > 1.75:
		return
	model.kontrol = Vector2((-1.0 if model.ball_l.x > 0.0 else 1.0) * tur, 0.0)

var saril := Vector3.INF       # savunmacının mücadeleye girdiği taraf (Match)
var saril_t := 0.0
## Görsel ara değerleme (Match yönetir): son iki fizik adımındaki konum
var ip_prev := Vector3.ZERO
var ip_cur := Vector3.ZERO
var ip_vis := Vector3.INF

var on_screen := true
var su_adim := 0            # 3.33: ıslak zeminde ayak basışı sayacı
## Kaleci hazır duruş hedefi (Match ayarlar)
var gk_tgt := 0.0
func _process(d: float) -> void:
	if _pose_dirty and on_screen:
		_pose_dirty = false
		_apply()
	model.life(d, model_anim(), Vector2(vel.x, vel.z).length())

func _apply() -> void:
	model.windup = windup if anim == "run" else 0.0
	model.windup_pow = _wu_pow
	model.windup_in = _wu_in
	model.windup_right = foot != "L"
	model.pose(model_anim(), anim_t, phase, Vector2(vel.x, vel.z).length(), anim_side, lean, _lv, _look, stance)

func pose_state() -> Array:
	return [model_anim(), anim_t, phase, Vector2(vel.x, vel.z).length(), anim_side, lean, _lv, _look, stance, model.omuz, model.jest, model.kontrol]

## Tekrar: iki kayıt arasında evre ve eğilmeyi yumuşatarak çizer.
func apply_state(a: Array, b: Array, f: float) -> void:
	var ph := lerpf(a[2], b[2], f)
	model.omuz = (a[9] as Vector2).lerp(b[9], f)
	model.jest = a[10] if (a[10] as Vector2).x != (b[10] as Vector2).x else (a[10] as Vector2).lerp(b[10], f)
	model.kontrol = a[11]
	var t: float = a[1] + (float(b[1]) - float(a[1])) * f if a[0] == b[0] else float(a[1])
	model.pose(a[0], t, ph, lerpf(a[3], b[3], f), a[4], (a[5] as Vector2).lerp(b[5], f), (a[6] as Vector2).lerp(b[6], f),
		(a[7] as Vector2).lerp(b[7], f), a[8])

## Eski kayıt biçimi ile uyum (anim, t, evre, hız, taraf, eğilme)
func apply_pose(a: String, t: float, ph: float, spd: float, side: float, ln := Vector2.ZERO) -> void:
	model.pose(a, t, ph, spd, side, ln, Vector2(0, spd), Vector2.ZERO, 0)

## 3.26: top sürmede dokunuş (side: 1 sağ ayak, -1 sol ayak)
func drib_touch(side: float) -> void:
	model.touch_t = 0.0
	model.touch_side = side
