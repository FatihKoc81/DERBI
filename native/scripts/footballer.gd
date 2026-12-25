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
var space_pt := Vector3.ZERO
var wants_ball := false           # pas istiyor (insan takımında başında işaret)
var call_lbl: Label3D = null
var ms := {}                      # maç istatistiği: pas, pas_ok, sut, isabet, kapma, kurtaris, faul
var _kit: Dictionary = {}
var look: Dictionary = {}
var model: PlayerModel
## Top sürme duruşu hedefi: Match top sahibine her kare 1 yazar, tick tüketir
var drib_tgt := 0.0
var blob: MeshInstance3D
var marker: MeshInstance3D
var name_lbl: Label3D
var ring: MeshInstance3D
var _prev_facing := 0.0
var _prev_speed := 0.0
var _lv := Vector2.ZERO
var _look := Vector2.ZERO

static var _blobs := {}
static var _blob_shader: Shader
static var _ring_mat: ShaderMaterial
static var _marker_mesh: Mesh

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
	marker = MeshInstance3D.new()
	marker.mesh = _marker()
	marker.position.y = 2.32
	var mk := StandardMaterial3D.new()
	mk.albedo_color = Color(0.2, 1.0, 0.85)
	mk.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mk.no_depth_test = true
	mk.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	marker.material_override = mk
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible = false
	add_child(marker)
	name_lbl = Label3D.new()
	name_lbl.text = pname
	name_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_lbl.fixed_size = true
	name_lbl.pixel_size = 0.00026
	name_lbl.font_size = 30
	name_lbl.outline_size = 8
	name_lbl.outline_modulate = Color(0, 0, 0, 0.7)
	name_lbl.no_depth_test = true
	name_lbl.position.y = 2.72
	name_lbl.visible = false
	add_child(name_lbl)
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
	name_lbl.text = pname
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

static func _marker() -> Mesh:
	if _marker_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.add_vertex(Vector3(-0.16, 0.2, 0))
		st.add_vertex(Vector3(0.16, 0.2, 0))
		st.add_vertex(Vector3(0, -0.06, 0))
		_marker_mesh = st.commit()
	return _marker_mesh

func set_controlled(on: bool) -> void:
	ring.visible = on      # 3.34: baş üstü işaret arayüzde (MatchHud._update_tag)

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
	phase += delta * ((4.6 + 0.75 * spd) if spd > 0.3 else 2.2)
	if delta > 0.0:
		var turn := wrapf(facing - _prev_facing, -PI, PI) / delta
		var accel := (spd - _prev_speed) / delta
		lean.x = lerpf(lean.x, clampf(-turn * spd * 0.012, -0.32, 0.32), 1.0 - exp(-10.0 * delta))
		lean.y = lerpf(lean.y, clampf(accel * 0.02, -0.18, 0.2), 1.0 - exp(-6.0 * delta))
	_prev_facing = facing
	_prev_speed = spd
	model.dribble = move_toward(model.dribble, drib_tgt, delta * 5.0)
	model.touch_t += delta
	model.gk_ready = move_toward(model.gk_ready, gk_tgt if anim == "run" else 0.0, delta * 3.0)
	drib_tgt = 0.0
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
	_look = _look.lerp(want, 1.0 - exp(-7.0 * delta))
	# Poz (iskelet) kare başına bir kez: bir karede birden çok fizik adımı işlense de yalnız sonuncusu çizilir
	_pose_dirty = true
	if marker.visible:
		marker.position.y = 2.32 + sin(phase * 0.6) * 0.04

var _pose_dirty := false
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
	return [model_anim(), anim_t, phase, Vector2(vel.x, vel.z).length(), anim_side, lean, _lv, _look, stance]

## Tekrar: iki kayıt arasında evre ve eğilmeyi yumuşatarak çizer.
func apply_state(a: Array, b: Array, f: float) -> void:
	var ph := lerpf(a[2], b[2], f)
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
