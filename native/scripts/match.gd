extends Node3D
## DERBİ maç motoru: takım taktiği, top sürme, pas/şut/orta, kaleci, kurallar, tekrar, kamera.

const HX := 54.0
const HZ := 35.0
const GOAL_W := 3.66
const GOAL_H := 2.44
const HALF_GAME := 2700.0      # oyun saniyesi (45 dk)

signal finished(result: Dictionary)

var GS: Node
var players: Array[Footballer] = []
var teams := [[], []]          # Array[Footballer] her takım
var team_data := [{}, {}]
var attack_dir := [1.0, -1.0]
var ball: Ball
var camera: Camera3D
var hud: MatchHud
var sfx: Sfx
var crowd_mat: ShaderMaterial
var stadium_st: Dictionary = {}
var screen_t := 0.0
var rain_node: Node3D = null

var state := "kickoff"          # kickoff, play, restart, goal, replay, halftime, fulltime
var state_t := 0.0
var half := 1
var game_time := 0.0
var time_rate := 1.0
var score := [0, 0]
var stats := {"completed": [0, 0], "saves": [0, 0], "shots": [0, 0], "on_target": [0, 0], "passes": [0, 0], "poss": [0.0, 0.0], "fouls": [0, 0], "corners": [0, 0]}
var scorers: Array = []
# Kayıt vuruş anında yapılır. Yön devre değişse bile ev sahibi soldaki kaleye hücum eder.
var shot_map: Array = []

func _record_shot(p: Footballer) -> void:
	if shootout: return
	stats.shots[p.team] += 1
	p.ms.sut += 1
	var side := (-1.0 if p.team == 0 else 1.0) * dir_of(p.team)
	shot_map.append({"team": p.team, "x": clampf(ball.position.x * side / HX, -1, 1),
		"z": clampf(ball.position.z * side / HZ, -1, 1), "outcome": "miss"})

func _mark_shot(team: int, outcome: String) -> void:
	if shootout or not shot_live or shot_by == null or shot_by.team != team or shot_map.is_empty(): return
	var mark: Dictionary = shot_map.back()
	if mark.team == team and mark.outcome == "miss": mark.outcome = outcome


var holder: Footballer = null
var referee: Footballer
var yan_hakem: Array = []             # 3.36: iki yardımcı hakem (uzak ve yakın taç çizgisi); ofsayt çizgisini izler
var last_touch: Footballer = null
var last_kicker: Footballer = null
var kick_lock := 0.0
var pass_target: Footballer = null
var offside_flag: Footballer = null
var shot_live := false
# 3.30: isabetli şut artık hedefe göre değil sonuca göre sayılır (gol ya da kaleci kurtarışı). Eskiden istatistikte
# isabetli şut, gol + kurtarıştan az görünebiliyordu (ör. 2 gol, 1 isabetli).
var shot_by: Footballer = null
var shot_team := -1
var keeper_plan := {}
var keeper_hold := 0.0

var local_two := false
var online := false
var net: Node
var _net_target := {}
var _net_result_done := false
var _side_state := [{}, {}]
const LOCAL_FIELDS := ["controlled", "switch_cd", "charge", "charging", "pressing", "full_press", "slide_wait", "recv_auto", "recv_free", "second_press", "buffered", "buffered_t", "buffered_dir", "buffered_power", "buffered_player", "def_chord_latched", "special_chord_latched", "trigger_wait", "trigger_side"]
var human_team := 0
var controlled: Footballer = null
var switch_cd := 0.0
var charge := 0.0
var charging := ""
var pressing := false
var full_press := false
var slide_wait := -1.0
var def_chord_latched := false
var special_chord_latched := false
var trigger_wait := -1.0
var trigger_side := 0.0
var recv_auto := false               # pas sonrası alıcı (insan) analog bırakılana dek topa kendisi yönelir
var recv_free := false
# 3.41: yalnız top sahibi pas hazırlayabilir. Nişan ve işaret o oyuncuya aittir.
var preview_owner: Footballer
var preview_receiver: Footballer
var preview_point := Vector3.ZERO
var preview_danger := false
var preview_kind := ""
var preview_wait := 0.0
var pass_aim := Vector3.ZERO
var pass_aim_time := 0.0
var pass_kind := ""
var pass_pt := Vector3.ZERO
const PASS_VMAX := 28.0
const PASS_VMIN := 6.0
const PATH_DT := 0.05
var _path := PackedVector3Array()
var _path_frame := -1
var _line_frame := [-1, -1]
var _line_val := [0.0, 0.0]

var restart_kind := ""
var restart_team := 0
var restart_taker: Footballer = null
var restart_pos := Vector3.ZERO
var kickoff_team := 0

var replay_buf: Array = []
var replay_i := 0.0
var rec_t := 0.0
var cam_focus := Vector3.ZERO
var cam_vel := Vector3.ZERO
var cam_lead := Vector3.ZERO
var cam_look := Vector3.ZERO
var cam_mode := 0
var cam_cut := false             # sinematik çekimden yayın kamerasına kesme
var celebrate_player: Footballer = null
var commentary_cd := 0.0
var diff := {}
var rng := RandomNumberGenerator.new()
# Derinlik: kartlar, avantaj, baraj, uzatmalar, penaltı atışları, oyuncu değişikliği
var match_kind := "friendly"          # friendly, league, cup
var added := [0, 0, 0, 0]             # yarı başına uzatma dakikası (-1: henüz gösterilmedi)
var half_stats := {"goals": 0, "fouls": 0, "subs": 0, "cards": 0}
var bench := [[], []]                 # yedek oyuncu verileri
var subs_left := [5, 5]
var sub_queue := [[], []]             # [Footballer, yedek sırası]
var sub_log: Array = []
var cards: Array = []
var wall: Array = []
var adv := {}                         # avantaj: takım, konum, süre, kart, faul yapan
var pending_foul := []                # [faul yapılan takım, konum, ceza sahası mı, faul yapan, kart]
var shootout := false
var so_hist := [[], []]
var so_order := [[], []]
var so_turn := 0
var so_first := 0
var so_taker: Footballer = null
var pen_active := false
var pen_dive := 0.0
var pen_guess := 0.0
var styles := ["balanced", "balanced"]
var leaving: Array = []               # kırmızı kart görüp saha dışına yürüyenler

func _ready() -> void:
	GS = get_node("/root/GameState")
	net = get_node_or_null("/root/OnlineSession")
	online = net != null and net.active
	GS.apply_render_scale(get_viewport(), self)
	rng.randomize()
	human_team = -1 if GS.demo else clampi(GS.human_side, 0, 1)
	local_two = (GS.local_two or online) and not GS.demo
	if local_two:
		human_team = 0
		for side in 2:
			for field in LOCAL_FIELDS:
				_side_state[side][field] = get(field)
	cam_mode = GS.camera_mode
	var d: int = GS.difficulty
	diff = {
		# 3.25 (sahip: Normal'de savunma sertleşsin): Normal tepki 0.38 → 0.31, hız 0.96 → 0.99, müdahale 0.45 → 0.52
		"react": [0.55, 0.31, 0.24, 0.14][d],
		"speed": [0.88, 0.99, 1.02, 1.07][d],
		"pass_err": [0.16, 0.09, 0.05, 0.025][d],
		"shot_err": [1.7, 1.15, 0.8, 0.55][d],
		"tackle": [0.3, 0.52, 0.58, 0.7][d],
		"keeper": [0.55, 0.72, 0.84, 0.92][d],
	}
	time_rate = HALF_GAME / (GS.match_seconds() * 0.5)
	match_kind = GS.match_kind
	var th: Dictionary = Teams.get_team(GS.home_team)
	var ta: Dictionary = Teams.get_team(GS.away_team)
	Ball.wet = GS.weather == 1
	Stadium.fan_colors = [th.shirt, th.trim, ta.shirt, ta.trim]
	Stadium.team_names = [th.short, ta.short]
	Stadium.time_of_day = GS.time_of_day
	Stadium.night = GS.time_of_day == 2
	Stadium.rain = GS.weather == 1
	PlayerModel.golge_ac = true
	stadium_st = Stadium.build(self, GS.quality)
	Stadium.saha_renk(PlayerModel.golge_mat())
	PlayerModel.golge_mat().set_shader_parameter("koyuluk", [0.64, 0.58, 0.65][clampi(GS.time_of_day, 0, 2)])
	PlayerModel.golge_mat().set_shader_parameter("boy", [1.0, 1.0, 0.6][clampi(GS.time_of_day, 0, 2)])
	var gy: Vector3 = stadium_st.sun.global_basis.z
	Ball.gunes = -Vector2(gy.x, gy.z) / maxf(gy.y, 0.2)
	Stadium.fan_colors = []
	crowd_mat = stadium_st.crowd
	var formalar: Array = GS.maclik_formalar()
	team_data[0] = formalar[0]
	team_data[1] = formalar[1]
	for t in 2:
		styles[t] = team_data[t].get("style", "balanced")
	if human_team >= 0 and GS.user_style != "":
		styles[human_team] = GS.user_style
	_spawn_teams()
	ball = Ball.new()
	add_child(ball)
	sfx = Sfx.new()
	add_child(sfx)
	camera = Camera3D.new()
	camera.fov = 40
	camera.far = 400
	camera.current = true
	add_child(camera)
	if Stadium.rain:
		rain_node = Stadium.make_rain(GS.quality)
		camera.add_child(rain_node)
		for p in players:
			p.set_wet(1.0)
		referee.set_wet(1.0)
		if GS.quality >= 1:
			su = Islak.new()
			add_child(su)
			su.kur(GS.quality)
	if GS.quality >= 1:
		# Yayın rengi (HUD'un altında, 3B görüntünün üstünde)
		var post := CanvasLayer.new()
		post.layer = 1
		add_child(post)
		var pr := ColorRect.new()
		pr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pm := ShaderMaterial.new()
		pm.shader = load("res://shaders/broadcast.gdshader")
		post.visible = not Stadium.phone()   # telefonda ekran kopyası pahalı (2.14: ağır çekim)
		pm.set_shader_parameter("sharpen", 0.2 if GS.quality == 1 else 0.35)
		pr.material = pm
		post.add_child(pr)
	hud = MatchHud.new()
	hud.match_node = self
	add_child(hud)
	hud.setup(team_data[0], team_data[1])
	kickoff_team = 0
	_kickoff(0)
	cam_focus = Vector3.ZERO
	camera.position = Vector3(0, 20, 45)
	hud.say("%s - %s  •  Maç başlıyor!" % [team_data[0].name, team_data[1].name])
	state = "intro"
	state_t = 0.0
	if match_kind != "penalties":
		_lineup_place()
	if match_kind == "penalties":
		hud.intro_banner(team_data[0], team_data[1])
	sfx.set_excitement(0.7)
	hiz_ozellik(GS.hiz.ozellik if Stadium.phone() and GS.auto_quality else 0)
	if online and net.seat == 1:
		_seat_enter(1)
		net.remote_snapshot.connect(_online_receive)
		if not net.last_snapshot.is_empty(): _online_receive(net.last_snapshot)
	if GS.pad_audit_enabled:
		print("DERBI_PAD_MATCH_READY kind=" + match_kind)

var _keeper_kits := [{}, {}]
func _keeper_kit(team: int) -> Dictionary:
	if _keeper_kits[team].is_empty():
		var other: Dictionary = _keeper_kit(0) if team == 1 else {}
		_keeper_kits[team] = Teams.keeper_kit(team_data[team], team_data[1 - team], other.get("shirt", Color(-1, -1, -1)))
	return _keeper_kits[team]

func _ref_kit() -> Dictionary:
	var opts := [Color(0.95, 0.85, 0.06), Color(0.06, 0.06, 0.07), Color(0.95, 0.15, 0.2), Color(0.2, 0.85, 0.95)]
	var best: Color = opts[0]
	var bs := -1.0
	for c: Color in opts:
		var sc := minf(minf(Teams.color_dist(c, team_data[0].shirt), Teams.color_dist(c, team_data[1].shirt)),
			minf(Teams.color_dist(c, _keeper_kit(0).shirt), Teams.color_dist(c, _keeper_kit(1).shirt)) + 0.15)
		if c == opts[0] and sc > 0.42:      # 3.34: sarı yeterince ayrışıyorsa hep sarı
			sc += 9.0
		if sc > bs:
			bs = sc
			best = c
	var dark := Color(0.05, 0.05, 0.06)
	return {"shirt": best, "trim": dark if best.v > 0.4 else Color(0.85, 0.85, 0.85), "shorts": dark, "socks": best if best.v > 0.4 else dark}

func _spawn_teams() -> void:
	PlayerModel.plate_reset()
	for t in 2:
		var idx: int = GS.home_team if t == 0 else GS.away_team
		var form := ""
		if t == human_team and GS.user_formation != "":
			form = GS.user_formation
		var sq := Teams.squad(idx, form)
		bench[t] = sq.slice(11)
		for i in 11:
			var p := Footballer.new()
			add_child(p)
			p.setup(t, i, sq[i], team_data[t], _keeper_kit(t))
			p.name = "T%d_%d" % [t, i]
			players.append(p)
			teams[t].append(p)
	# Hakem (oyuna karışmaz, topu çapraz izler)
	referee = Footballer.new()
	add_child(referee)
	referee.setup(2, 0, {"role": "REF", "name": "Hakem", "number": 0, "stats": {}, "slot": Vector2.ZERO,
		"look": {"skin": 1, "hair_color": 4, "hair_style": 1, "beard": 0.0, "height": 1.0}}, _ref_kit(), {})
	referee.name = "Hakem"
	referee.position = Vector3(-6, 0, 10)
	for k in 2:
		var y := Footballer.new()
		add_child(y)
		y.setup(2, 1 + k, {"role": "REF", "name": "Yardımcı", "number": 0, "stats": {}, "slot": Vector2.ZERO,
			"look": {"skin": k, "hair_color": 1 + k, "hair_style": 2 + k, "beard": 0.0, "height": 0.99}}, _ref_kit(), {})
		y.name = "Yardimci%d" % k
		y.position = Vector3(-20.0 + 40.0 * k, 0, (HZ + 0.9) * (-1.0 if k == 0 else 1.0))
		y.facing = 0.0 if k == 0 else PI
		yan_hakem.append(y)
	# yedeklerin forması da şimdiden dizilir (değişiklikte kare atlamasın)
	for t in 2:
		for d in bench[t]:
			PlayerModel.plate_cell(PlayerModel.shirt_name(d.name), int(d.number))
	PlayerModel.plate_flush()

# ---------------------------------------------------------------- yardımcılar
func dir_of(team: int) -> float:
	return attack_dir[team]

func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

func dist2d(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func opp_goal(team: int) -> Vector3:
	return Vector3(HX * dir_of(team), 0, 0)

func own_goal(team: int) -> Vector3:
	return Vector3(-HX * dir_of(team), 0, 0)

func rel_x(team: int, x: float) -> float:
	return x * dir_of(team)

func keeper_of(team: int) -> Footballer:
	return teams[team][0]

func is_human(p: Footballer) -> bool:
	return p != null and p == seat_player(p.team)

func ai_factor(p: Footballer) -> float:
	return 1.0 if _human_side(p.team) else float(diff.speed)

func max_speed(p: Footballer, sprint: bool) -> float:
	# Gerçek ölçek: üst düzey depar ~8.5 m/s, tempolu koşu ~5.5-6 m/s (saha 108×70 m)
	var base := 5.3 + p.stat("pace") * 1.7
	var s := base * (1.08 + 0.18 * p.stamina) if sprint else base * 0.82   # 2.18: depar her zaman belirgin hızlı (yorgunken de)
	if p == holder:
		s *= 0.9
	s *= 0.8 + 0.2 * p.energy
	if p.stance == PlayerModel.ST_JOCKEY:
		s *= 0.62
	return s * ai_factor(p)

# ---------------------------------------------------------------- yerleşim
## Oyun planı kaydırıcısı (-1..1): yalnız insan takımında; CPU takımı 0 (kulüp anlayışı `styles` ile).
func tac(team: int, k: String) -> float:
	if _human_side(team):
		return (float(GS.tac.get(k, 50)) - 50.0) / 50.0 if team == 0 or not local_two else 0.0
	# Son bölümde skor değiştirebilmeli. Güçler ve hızlar aynı, yalnız takımın risk iştahı değişir.
	if half < 2 or score[team] == score[1-team] or shootout: return 0.0
	var late := smoothstep(3900.0, 5200.0, game_time) if half == 2 else 0.85
	var behind: bool = score[team] < score[1-team]
	match k:
		"baski": return late * (0.70 if behind else -0.26)
		"hat": return late * (0.62 if behind else -0.45)
		"katilim": return late * (0.83 if behind else -0.52)
		"genislik": return late * (0.32 if behind else -0.12)
	return 0.0

func formation_pos(p: Footballer, kickoff := false) -> Vector3:
	var d := dir_of(p.team)
	var sx := p.slot.x
	var sz := p.slot.y
	if kickoff:
		return Vector3(sx * d, 0, sz * d)
	var bx := rel_x(p.team, ball.position.x)
	# Kontrollü pas sürerken bloklar orta sahaya dönmez. Seken topun sahibi belirsiz.
	var owning_team := holder.team if holder != null else -1
	if holder == null and pass_target != null and last_touch == last_kicker and last_touch != null and not shot_live:
		owning_team = last_touch.team
	var poss := owning_team == p.team
	var opp_poss := owning_team >= 0 and not poss
	var st: String = styles[p.team]
	var lshift := 0.0
	if opp_poss:
		lshift = {"press": 6.0, "counter": -7.0, "possession": 2.0}.get(st, 0.0)
	elif poss:
		lshift = {"counter": -3.0, "possession": 3.0, "wing": 1.0}.get(st, 0.0)
	# Blok topu izler: savunma çizgisi topun konumuna göre ileri/geri kayar, hatlar arası mesafe savunmada sıkışır.
	var def_line: float
	if poss:
		def_line = clampf(bx - 30.0 + lshift, -44.0, 20.0)
	elif opp_poss:
		def_line = clampf(bx - 17.0 + lshift, -46.0, 10.0)
	else:
		def_line = clampf(bx - 22.0, -45.0, 14.0)
	def_line += tac(p.team, "hat") * (6.0 if not poss else 4.0)
	var compress := 1.0 if poss else 0.82
	var tx: float = sx
	if p.role != "GK":
		tx = def_line + (sx + 37.0) * compress
	if p.role == "DEF":
		tx = clampf(tx, -48.0, 22.0 if poss else 10.0)
	elif p.role == "FWD":
		tx = clampf(tx, -24.0, 47.0)
	tx = clampf(tx, -HX + 2.0, HX - 3.0)
	# Yanal kayma: top hangi kanattaysa takım o tarafa yığılır
	# 3.36: hücumda kanatlar çizgiye açılır (eskiden iki takım da ortada toplanıyordu)
	# son bölgede ters kanat içeri, arka direğe girer
	var width := (lerpf(1.2, 0.92, clampf((bx - 20.0) / 14.0, 0.0, 1.0)) if poss else 0.72) + (0.1 if st == "wing" and poss else 0.0) - (0.05 if st == "counter" and opp_poss else 0.0)
	width *= 1.0 + tac(p.team, "genislik") * (0.16 if poss else 0.1)
	var side := 0.22 if poss else 0.5
	var tz := sz * width + ball.position.z * d * side
	tz = clampf(tz, -HZ + 2.5, HZ - 2.5)
	# Kendi takım savunma çizgisine göre ofsayt sınırı: forvetler son defansın gerisinde bekler.
	if p.role == "FWD" and poss:
		var line := second_last_defender_x(1 - p.team)
		tx = minf(tx, maxf(line - 0.8, bx))
	return Vector3(tx * d, 0, tz * d)

func second_last_defender_x(def_team: int) -> float:
	## Savunan takımın sondan ikinci oyuncusunun hücum eden takım açısından rel_x değeri (kare başına önbellekli).
	var f := Engine.get_physics_frames()
	if _line_frame[def_team] == f:
		return _line_val[def_team]
	_line_frame[def_team] = f
	_line_val[def_team] = _second_last_x(def_team)
	return _line_val[def_team]

func _second_last_x(def_team: int) -> float:
	var att := 1 - def_team
	var last := -INF
	var second := -INF
	for q in teams[def_team]:
		var x := rel_x(att, q.position.x)
		if x >= last:
			second = last
			last = x
		elif x > second:
			second = x
	return second if second != -INF else last

# ---------------------------------------------------------------- maç öncesi tören (3.0)
const INTRO_SHORT := 4.4
# 3.33 (sahip: "Kamera önlerinden hızlı geçiyor, insanın başı döner, açısını değiştir"): sabit ya da çok yavaş kayan çekimler,
# aralarında kesme. [süre, tür, takım]
const TOREN := [[3.8, "stat", 0], [3.2, "takim", 0], [3.8, "stat", 1], [3.2, "takim", 1]]      # 3.34: tribün + kadro kartı, sonra sıradaki takım
var _toren_i := -1
var dokunuldu := false          # tören/tekrar sırasında ekrana dokunuş: geç
var _lineup_x: Array = []

## Tören dizilişi: iki takım orta çizginin önünde yan yana, ana tribüne (kameraya) bakar; hakem ortada.
func _lineup_place() -> void:
	_lineup_x.clear()
	for t in 2:
		var arr: Array = teams[t].duplicate()
		arr.sort_custom(func(a, b): return (0 if a.role == "GK" else 1) * 100 + a.number < (0 if b.role == "GK" else 1) * 100 + b.number)
		for i in arr.size():
			var p: Footballer = arr[i]
			var x := (1.2 + i * 0.92) * (-1.0 if t == 0 else 1.0)
			p.position = Vector3(x, 0, 4.0)
			p.vel = Vector3.ZERO
			p.facing = 0.0
			p.rotation.y = 0.0
			p.play("lineup")
			p.stun = 0.0
			p.set_controlled(false)
			_lineup_x.append([x, p])
	if referee:
		referee.position = Vector3(0, 0, 4.0)
		referee.vel = Vector3.ZERO
		referee.facing = 0.0
		referee.rotation.y = 0.0
	ball.position = Vector3(0, Ball.R, 4.55)      # hakemin ayağının önünde

func _toren_sure() -> float:
	var t := 0.0
	for c in TOREN:
		t += float(c[0])
	return t

## Kaptan: takımın en yüksek puanlı saha oyuncusu
func _kaptan(t: int) -> Footballer:
	var best: Footballer = teams[t][teams[t].size() - 1]
	for p in teams[t]:
		if p.role != "GK" and p.overall > best.overall:
			best = p
	return best

func dokun() -> void:
	if (state == "intro" and state_t > 0.5) or (state == "replay" and state_t > 0.6) or (state == "halftime" and state_t > 1.2):
		dokunuldu = true

func _intro_total() -> float:
	return INTRO_SHORT if match_kind == "penalties" else _toren_sure()

func skip_intro() -> void:
	if state == "intro":
		state_t = _intro_total() + 1.0

func _intro_step(delta: float) -> void:
	var lineup := match_kind != "penalties"
	for p in players:
		if lineup:
			p.vel = Vector3.ZERO
			p.turn_toward(Vector3(0, 0, 1), 3.0, delta)
			p.bekle = 2
		p.tick(delta)
	if referee:
		referee.tick(delta)
	var skip := state_t > 0.5 and (dokunuldu or _any_just("pass_ball") or _any_just("pause"))
	dokunuldu = false
	if not lineup:
		var k := clampf(state_t / 4.2, 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		var a := lerpf(-0.42, -0.2, e)
		var r := lerpf(33.0, 40.0, e)
		camera.position = Vector3(sin(a) * r, lerpf(11.0, 15.5, e), cos(a) * r * 0.9 + 4.0)
		cam_look = Vector3(0, lerpf(1.2, 0.0, e), 0)
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = 38.0
	else:
		var i := 0
		var t0 := 0.0
		while i < TOREN.size() - 1 and state_t >= t0 + float(TOREN[i][0]):
			t0 += float(TOREN[i][0])
			i += 1
		var c: Array = TOREN[i]
		var k := clampf((state_t - t0) / float(c[0]), 0.0, 1.0)
		var e := k * k * (3.0 - 2.0 * k)
		if i != _toren_i:
			_toren_i = i
			if i > 0 and hud.intro_panel:
				hud.intro_banner({}, {})
			_ip_ready = false        # kesme: ara değerleme önceki çekimden kaymasın
		var bo := get_viewport().get_visible_rect().size
		var oran := bo.x / maxf(bo.y, 1.0)
		var yon := -1.0 if c[2] == 0 else 1.0
		match c[1]:
			"stat":
				# saha kenarından tribüne bakış: bayraklar, meşaleler, kalabalık; önde ilk 11 kartı
				camera.position = Vector3(yon * lerpf(27.0, 25.5, e), 3.4, 16.0)
				cam_look = camera.position + Vector3(yon * 4.0, 1.5, -40.0)
				camera.fov = 40.0
				hud.lineup_caption("", "", Color.WHITE)
				hud.kadro_karti(c[2], e)
			"takim":
				# bütün takım kadrajda; 3,2 saniyede yalnız 60 cm kayar
				hud.kadro_karti(-1, 0.0)
				var ox := yon * 5.8
				camera.position = Vector3(ox + lerpf(-0.3, 0.3, e), 1.55, 4.0 + 9.4)
				cam_look = Vector3(ox + lerpf(-0.12, 0.12, e), 1.02, 4.0)
				camera.fov = clampf(rad_to_deg(2.0 * atan(5.35 / 9.4 / oran)), 24.0, 42.0)
				var td: Dictionary = team_data[c[2]]
				hud.lineup_caption(Teams.ad_buyuk(int(td.index)), "İLK 11", td.shirt)
		camera.look_at(cam_look, Vector3.UP)
	if state_t > _intro_total() or skip:
		hud.intro_banner({}, {})
		hud.lineup_caption("", "", Color.WHITE)
		hud.kadro_karti(-1, 0.0)
		hud.perde()
		cam_focus = Vector3.ZERO
		cam_cut = true
		if match_kind == "penalties":
			# Yalnız penaltı atışları: doğrudan seriye geçilir
			half = 4
			game_time = half_end(4)
			state = "et_break"
			state_t = 1.6
			hud.banner("PENALTI ATIŞLARI", 1.6)
		else:
			_place_for_kickoff(kickoff_team)
			if referee:
				referee.position = Vector3(-6.0, 0, -9.0)
			if human_team >= 0 and controlled:
				controlled.set_controlled(true)
			_begin_restart("kickoff", kickoff_team, Vector3(0, Ball.R, 0), restart_taker)

func _place_for_kickoff(team_kicking: int) -> void:
	for p in players:
		var pos := formation_pos(p, true)
		var d := dir_of(p.team)
		pos.x = minf(pos.x * d, -1.0) * d
		if p.team != team_kicking and pos.length() < 10.0:
			pos = pos.normalized() * 10.0
		p.position = pos
		p.vel = Vector3.ZERO
		p.facing = atan2(d, 0.0)
		p.anim = "run"
		p.stun = 0.0
	var pair := _front_two(team_kicking)
	var fwd: Footballer = pair[0]
	var mate: Footballer = pair[1]
	var d2 := dir_of(team_kicking)
	fwd.position = Vector3(-0.6 * d2, 0, 0.2)
	mate.position = Vector3(-1.0 * d2, 0, -4.0)
	restart_taker = fwd

func _kickoff(team: int) -> void:
	kickoff_team = team
	holder = null
	ball.vel = Vector3.ZERO
	ball.spin = Vector3.ZERO
	ball.position = Vector3(0, Ball.R, 0)
	_place_for_kickoff(team)
	_begin_restart("kickoff", team, Vector3(0, Ball.R, 0), restart_taker)

# ---------------------------------------------------------------- duran toplar
func _begin_restart(kind: String, team: int, pos: Vector3, taker: Footballer = null) -> void:
	if GS.pad_audit_enabled:
		print("DERBI_PAD_RESTART kind=" + kind + " team=" + str(team))
	state = "restart"
	_clear_preview()
	state_t = 0.0
	restart_kind = kind
	restart_team = team
	_reset_buffer()
	charging = ""
	charge = 0.0
	if kind == "corner":
		# Çeyrek dairenin içinde, direğin önünde. Nişan ve vuruş aynı noktadan başlar.
		pos = Vector3(signf(pos.x) * (HX - 0.62), 0, signf(pos.z) * (HZ - 0.39))
	restart_pos = pos
	holder = null
	pass_target = null
	offside_flag = null
	shot_live = false
	keeper_plan.clear()
	for player in players:
		player.run_t = 0.0
		player.space_rank = -2
		player.space_owner = null
	ball.position = Vector3(pos.x, Ball.R, pos.z)
	ball.vel = Vector3.ZERO
	ball.spin = Vector3.ZERO
	ball.sifirla()
	haz.clear()
	drib_owner = null
	if taker == null:
		if kind == "goal_kick":
			taker = keeper_of(team)
		else:
			var best := INF
			for p in teams[team]:
				if p.role == "GK" and kind != "free_kick":
					continue
				var dd: float = dist2d(p.position, pos)
				if dd < best:
					best = dd
					taker = p
	_process_subs()
	_clear_wall()
	if kind == "penalty" and not shootout:
		var best_shot := -1.0
		for p in teams[team]:
			if p.stat("shooting") > best_shot:
				best_shot = p.stat("shooting")
				taker = p
	restart_taker = taker
	var toward := (opp_goal(team) - pos).normalized() if kind != "throw_in" else Vector3(0, 0, -signf(pos.z))
	if kind == "corner":
		toward = (Vector3(opp_goal(team).x * 0.85, 0, 0) - pos).normalized()
	taker.position = pos - toward * (0.55 if kind != "throw_in" else 0.3)
	taker.facing = atan2(toward.x, toward.z)
	if kind == "corner":
		# 3.36: atıcı topun yanında, birkaç adım geride bekler; vuruşta (kamera kesilirken) topun başına geçer
		taker.position = pos + Vector3(-dir_of(team) * 2.7, 0, -signf(pos.z) * 0.1)
		taker.facing = atan2(pos.x - dir_of(team) * 1.0 - taker.position.x, -signf(pos.z) * 1.6)
	taker.vel = Vector3.ZERO
	var opp := 1 - team
	var keep := 9.15 if kind in ["corner", "free_kick", "goal_kick", "kickoff"] else 2.5
	if kind == "penalty":
		_place_penalty(team, taker)
	else:
		for p in teams[opp]:
			var dd: float = dist2d(p.position, pos)
			if dd < keep and p.role != "GK":
				var away := flat(p.position - pos)
				if away.length() < 0.1:
					away = -toward
				p.position = pos + away.normalized() * keep
				p.position.x = clampf(p.position.x, -HX + 0.5, HX - 0.5)
				p.position.z = clampf(p.position.z, -HZ + 0.5, HZ - 0.5)
		if kind == "corner":
			_place_corner(team)
		if kind == "goal_kick":
			for p in teams[opp]:
				if absf(p.position.x - pos.x) < 17.0 and absf(p.position.z) < 21.0:
					p.position.x = pos.x + 18.0 * dir_of(team)
		if kind == "free_kick":
			var gd := dist2d(pos, opp_goal(team))
			if gd < 33.0 and absf(pos.z) < 27.0:
				_build_wall(team, pos)
				# 3.36: vuruşun arkasındaki kamerayla atıcının arasında kimse durmasın
				var arka := flat(pos - opp_goal(team)).normalized()
				var yana := arka.cross(Vector3.UP)
				for p in players:
					if p == taker or p.role == "GK":
						continue
					var r := flat(p.position - pos)
					var yl := r.dot(yana)
					if r.dot(arka) > -1.0 and r.dot(arka) < 16.0 and absf(yl) < 4.5:
						p.position += yana * ((4.5 if yl >= 0.0 else -4.5) - yl) + arka * -3.0 * float(p.team != team)
						p.position = _clamp_pitch(p.position, 0.6)
	if local_two:
		for side in 2:
			var previous := _seat_enter(side)
			_reset_buffer()
			charging = ""; charge = 0.0; second_press = null; recv_auto = false; recv_free = false
			if side == team:
				_set_controlled(taker)
			else:
				_auto_switch(true)
			_seat_leave(previous)
	elif human_team == team:
		_set_controlled(taker)
	elif human_team >= 0:
		_auto_switch(true)
	var names := {"kickoff": "Santra", "throw_in": "Taç atışı", "corner": "Korner", "goal_kick": "Kale vuruşu", "free_kick": "Serbest vuruş", "penalty": "PENALTI!"}
	if kind != "kickoff" and not shootout:
		hud.banner(names.get(kind, ""), 1.2)
	pen_dive = 0.0
	pen_guess = [-1.0, 0.0, 1.0, -1.0, 1.0][rng.randi() % 5]
	if kose_cizgi:
		kose_cizgi.visible = false
	if kind == "corner":
		stats.corners[team] += 1
		kose_hedef = Vector3(opp_goal(team).x - dir_of(team) * 8.0, 0, signf(pos.z) * 1.0)

func _place_corner(team: int) -> void:
	var g := opp_goal(team)
	var spots := [Vector3(-6, 0, -3), Vector3(-8, 0, 3), Vector3(-11, 0, 0), Vector3(-4, 0, 1.5), Vector3(-14, 0, -6)]
	var att: Array = []
	for p in teams[team]:
		if p.role != "GK" and p != restart_taker:
			att.append(p)
	att.sort_custom(func(a, b): return a.stat("shooting") > b.stat("shooting"))
	for i in mini(spots.size(), att.size()):
		var s: Vector3 = spots[i]
		att[i].position = Vector3(g.x - dir_of(team) * absf(s.x), 0, s.z)
	# kısa korner seçeneği: bir arkadaş köşeye yakın bekler (PAS düğmesi)
	if att.size() > spots.size():
		var kisa: Footballer = att[att.size() - 1]
		kisa.position = restart_pos + Vector3(-dir_of(team) * 7.5, 0, -signf(restart_pos.z) * 5.0)
		kisa.facing = atan2(restart_pos.x - kisa.position.x, restart_pos.z - kisa.position.z)
	var defs: Array = teams[1 - team].duplicate()
	for i in range(1, defs.size()):
		if i - 1 < att.size() and i <= 6:
			defs[i].position = att[i - 1].position + Vector3(dir_of(team) * 0.9, 0, 0.5)

func _place_penalty(team: int, taker: Footballer) -> void:
	var g := opp_goal(team)
	var spot := Vector3(g.x - dir_of(team) * 11.0, Ball.R, 0)
	restart_pos = spot
	ball.position = spot
	taker.position = spot - Vector3(dir_of(team) * 1.2, 0, 0)
	taker.facing = atan2(dir_of(team), 0)
	var gk := keeper_of(1 - team)
	gk.position = Vector3(g.x - dir_of(team) * 0.3, 0, 0)
	gk.facing = atan2(-dir_of(team), 0)
	var i := 0
	for p in players:
		if p == taker or p == gk:
			continue
		if shootout:
			# Penaltı atışlarında oyuncular orta yuvarlakta kol kola bekler
			var tside := -1.0 if p.team == 0 else 1.0
			p.position = Vector3(-1.5 + (i % 2) * 0.8, 0, tside * (1.2 + (i / 2) * 0.75))
			p.facing = atan2(1.0, 0.0)
		else:
			p.position = Vector3(g.x - dir_of(team) * (19.0 + (i % 3) * 1.5), 0, -14.0 + i * 1.5)
		p.vel = Vector3.ZERO
		i += 1

func _restart_update(delta: float) -> void:
	var previous := _seat_enter(restart_taker.team) if local_two else human_team
	if local_two and restart_kind == "penalty":
		var st2 := _seat_stick(1 - restart_taker.team)
		if st2.length() > 0.4:
			pen_dive = signf(st2.z) if absf(st2.z) > absf(st2.x) * 0.5 else 0.0
	_restart_update_seat(delta)
	_seat_leave(previous)

func _restart_update_seat(delta: float) -> void:
	var taker := restart_taker
	ball.position = Vector3(restart_pos.x, Ball.R if restart_kind != "throw_in" else 1.9, restart_pos.z)
	if restart_kind == "throw_in":
		ball.position = taker.position + taker.forward() * 0.1 + Vector3(0, 2.0, 0)
	ball.vel = Vector3.ZERO
	ball.sifirla()
	var wait := 1.6 if restart_kind == "penalty" else (1.2 if restart_kind in ["corner", "goal_kick"] else 0.7)
	if restart_kind == "penalty" and human_team >= 0 and taker.team != human_team:
		var st2 := _stick()
		if st2.length() > 0.4:
			pen_dive = signf(st2.z) if absf(st2.z) > absf(st2.x) * 0.5 else 0.0
	if state_t < wait:
		return
	if taker.team == human_team:
		var stick := _stick()
		if restart_kind == "corner":
			# 3.36: korner nişanı: analog hedefi ceza sahasında gezdirir, çizgi topun yolunu gösterir
			var gk := opp_goal(taker.team)
			var dk := dir_of(taker.team)
			if stick.length() > 0.15:
				kose_hedef += stick * 11.0 * delta
			kose_hedef.x = gk.x - dk * clampf(absf(gk.x - kose_hedef.x), 2.5, 19.0)
			kose_hedef.z = clampf(kose_hedef.z, -17.0, 17.0)
			_kose_ciz()
		elif stick.length() > 0.2:
			taker.turn_toward(stick, 3.0, delta)
		var timeout := state_t > 12.0
		if restart_kind == "penalty":
			if GS.pad_audit_enabled and _just_pressed("shoot"):
				print("DERBI_PAD_RESTART_INPUT action=shoot kind=penalty")
			if _just_pressed("shoot") or timeout:
				charging = "shoot"
				charge = 0.0
			if charging == "shoot" and (_just_released("shoot") or timeout):
				_restart_go()
				_human_shoot(maxf(charge, 0.45))
				charging = ""
			elif charging == "shoot":
				charge = minf(charge + delta, 1.2)
			return
		if restart_kind == "free_kick" and not wall.is_empty() and dist2d(taker.position, opp_goal(taker.team)) < 32.0:
			# 3.21: direkt serbest vuruşta şut gücü basılı tutarak ayarlanır (kısa = falsolu aşırtma, uzun = sert)
			if _just_pressed("shoot"):
				charging = "shoot"
				charge = 0.0
			if charging == "shoot":
				if _just_released("shoot") or timeout:
					_restart_go()
					fk_shot = true
					_human_shoot(maxf(charge, 0.35))
					charging = ""
				else:
					charge = minf(charge + delta, 1.2)
					taker.set_windup(0.45 + 0.55 * charge / 1.2, clampf(0.5 + charge, 0.5, 1.0), 0.0)
				return
		var act := ""
		for a in ["pass_ball", "lob", "through_ball", "shoot"]:
			if _just_pressed(a):
				act = a
				if GS.pad_audit_enabled:
					print("DERBI_PAD_RESTART_INPUT action=" + a + " kind=" + restart_kind)
		if timeout:
			act = "pass_ball" if restart_kind != "corner" else "lob"
		if act == "":
			return
		_restart_go()
		if act == "shoot" and restart_kind == "free_kick" and dist2d(taker.position, opp_goal(taker.team)) < 32.0:
			fk_shot = not wall.is_empty()
			_human_shoot(0.75)
		elif restart_kind == "corner" and act != "pass_ball":
			_cross(taker, Vector3.ZERO, kose_hedef)
		elif restart_kind == "throw_in" and act == "lob":
			_cross(taker, _stick())
		else:
			_human_pass(act)
	else:
		if state_t < wait + 0.45:
			return
		_restart_go()
		var g := opp_goal(taker.team)
		match restart_kind:
			"penalty":
				_ai_shoot(taker, 0.7)
			"corner":
				_cross(taker, Vector3.ZERO)
			"goal_kick":
				_ai_long_ball(taker)
			"free_kick":
				if dist2d(taker.position, g) < 28.0 and rng.randf() < 0.65:
					fk_shot = not wall.is_empty()
					_ai_shoot(taker, 0.75)
				else:
					_ai_pass(taker, true)
			_:
				_ai_pass(taker, true)

## Korner nişan çizgisi: topun gideceği yay, hedefe doğru silinen ince turkuaz şerit ve yerde hedef halkası
var kose_hedef := Vector3.ZERO
var kose_cizgi: MeshInstance3D = null
func _kose_ciz() -> void:
	if kose_cizgi == null:
		kose_cizgi = MeshInstance3D.new()
		kose_cizgi.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		kose_cizgi.material_override = m
		kose_cizgi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kose_cizgi.extra_cull_margin = 60.0
		add_child(kose_cizgi)
	kose_cizgi.visible = true
	var im: ImmediateMesh = kose_cizgi.mesh
	im.clear_surfaces()
	var a := Vector3(ball.position.x, 0.15, ball.position.z)
	var yol := flat(kose_hedef - a)
	var h := yol.length() * 0.17
	var yan := yol.normalized().cross(Vector3.UP) * 0.022
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var t := i / 32.0 * 0.62                    # yayın yalnız ilk yarısı: gerisi kestirilir
		var p := a + yol * t + Vector3.UP * (4.0 * h * t * (1.0 - t))
		im.surface_set_color(Color(0.35, 0.85, 1.0, 0.9 * (1.0 - t / 0.62)))
		im.surface_add_vertex(p - yan * (1.0 + t * 3.0))
		im.surface_set_color(Color(0.35, 0.85, 1.0, 0.9 * (1.0 - t / 0.62)))
		im.surface_add_vertex(p + yan * (1.0 + t * 3.0))
	im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 33:
		var w := i / 32.0 * TAU
		var y := Vector3(cos(w), 0, sin(w))
		for r in [0.95, 1.2]:
			im.surface_set_color(Color(0.35, 0.9, 1.0, 0.8))
			im.surface_add_vertex(Vector3(kose_hedef.x, 0.03, kose_hedef.z) + y * r)
	im.surface_end()

func _restart_go() -> void:
	var taker := restart_taker
	if kose_cizgi:
		kose_cizgi.visible = false
	if restart_kind == "corner":
		var yk := flat(kose_hedef - restart_pos).normalized()
		taker.position = restart_pos - yk * 0.55
		taker.facing = atan2(yk.x, yk.z)
	state = "play"
	state_t = 0.0
	holder = taker
	pen_active = restart_kind == "penalty"
	for q in wall:
		q.play("header", 1.0)
	ball.position = taker.position + taker.forward() * 0.5 + Vector3(0, Ball.R, 0)
	if restart_kind == "throw_in":
		taker.play("throw")
		ball.position = taker.position + taker.forward() * 0.3 + Vector3(0, 2.0, 0)
	if restart_kind in ["kickoff", "penalty"]:
		sfx.play("whistle", -10.0)

# ---------------------------------------------------------------- giriş

func _human_side(team: int) -> bool:
	return local_two or team == human_team

func _seat_value(team: int, field: String) -> Variant:
	if not local_two or team == human_team:
		return get(field)
	return _side_state[team][field]

func _seat_set(team: int, field: String, value: Variant) -> void:
	if not local_two or team == human_team:
		set(field, value)
	else:
		_side_state[team][field] = value

func seat_player(team: int) -> Footballer:
	if not _human_side(team):
		return null
	return _seat_value(team, "controlled")

func _seat_enter(team: int) -> int:
	var prev := human_team
	if local_two and team != prev:
		for field in LOCAL_FIELDS:
			_side_state[prev][field] = get(field)
		human_team = team
		for field in LOCAL_FIELDS:
			set(field, _side_state[team][field])
	return prev

func _seat_leave(prev: int) -> void:
	if local_two and prev != human_team:
		_seat_enter(prev)

func _pressed(action: String) -> bool:
	if online: return net.remote_action(action) if human_team == 1 else Input.is_action_pressed(action)
	return GS.pad_action(human_team, action) if local_two else Input.is_action_pressed(action)

func _just_pressed(action: String) -> bool:
	if online: return net.remote_action(action, 1) if human_team == 1 else Input.is_action_just_pressed(action)
	return GS.pad_action(human_team, action, 1) if local_two else Input.is_action_just_pressed(action)

func _just_released(action: String) -> bool:
	if online: return net.remote_action(action, -1) if human_team == 1 else Input.is_action_just_released(action)
	return GS.pad_action(human_team, action, -1) if local_two else Input.is_action_just_released(action)

func _pad_chord(a: String, b: String) -> bool:
	if online: return _pressed(a) and _pressed(b)
	return GS.physical_pad_chord(a, b, human_team if local_two else -1)

func _any_just(action: String) -> bool:
	if online: return Input.is_action_just_pressed(action) or net.remote_action(action, 1)
	return (GS.pad_action(0, action, 1) or GS.pad_action(1, action, 1)) if local_two else Input.is_action_just_pressed(action)

func _seat_stick(team: int) -> Vector3:
	var prev := _seat_enter(team)
	var result := _stick()
	_seat_leave(prev)
	return result

func _stick() -> Vector3:
	var v: Vector2 = GS.pad_vector(human_team) if local_two else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if online:
		v = net.remote_stick if human_team == 1 else _online_local_stick()
	elif not local_two and hud and hud.touch_stick.length() > 0.08:
		v = hud.touch_stick
	if camera == null:
		return Vector3(v.x, 0, v.y)
	# Kameraya göre yön: yayın kamerasında x sağ, y aşağı; penaltı kamerasında da ekranla aynı yön.
	var b := camera.global_transform.basis
	var r := Vector3(b.x.x, 0, b.x.z)
	var f := Vector3(-b.z.x, 0, -b.z.z)
	if r.length() < 0.1 or f.length() < 0.1:
		return Vector3(v.x, 0, v.y)
	return r.normalized() * v.x - f.normalized() * v.y

func _set_controlled(p: Footballer) -> void:
	if local_two and p != null and p.team != human_team:
		var previous := _seat_enter(p.team)
		_set_controlled(p)
		_seat_leave(previous)
		return
	if human_team < 0 or p == null or p.team != human_team:
		return
	if controlled == p:
		return
	if buffered_player != p:
		_reset_buffer()
	if controlled:
		controlled.set_controlled(false)
	controlled = p
	p.set_controlled(true)
	switch_cd = 0.35

func _auto_switch(force := false) -> void:
	if human_team < 0:
		return
	if not force and switch_cd > 0.0:
		return
	var target := ball.predict(0.4)
	var best: Footballer = null
	var bd := INF
	for p in teams[human_team]:
		if p.role == "GK" and dist2d(p.position, target) > 6.0:
			continue
		var dd: float = _switch_cost(p, target)
		if dd < bd:
			bd = dd
			best = p
	if best and (controlled == null or _switch_cost(controlled, target) > bd + 4.0 or force):
		_set_controlled(best)

var _pad_audit_sprint := false
var _pad_audit_press := false

func _human_update(delta: float) -> void:
	if GS.pad_audit_enabled:
		for action in ["pass_ball", "shoot", "lob", "through_ball", "switch_player", "sprint", "finesse", "skill", "pause", "camera"]:
			if _just_pressed(action):
				print("DERBI_PAD_MATCH action=" + action + " side=" + str(human_team))
	if controlled == null:
		return
	var p := controlled
	if p.role == "GK" and (shot_live or p.anim == "dive") and holder != p:
		return
	switch_cd = maxf(0.0, switch_cd - delta)
	var stick := _stick()
	if holder == p:
		if preview_owner != p:
			_clear_preview()
			preview_owner = p
		pass_aim_time = maxf(0.0, pass_aim_time - delta)
		if stick.length() > 0.3:
			if pass_aim.dot(stick.normalized()) < 0.99:
				preview_wait = 0.0
			pass_aim = stick.normalized()
			pass_aim_time = 0.105
	var sprint := _pressed("sprint") and p.stamina > 0.05
	if _just_pressed("switch_player"):
		_manual_switch(stick)
		p = controlled
		if GS.pad_audit_enabled: print("DERBI_PAD_EXEC player switch")
	var have := holder == p
	var opp_ball := holder != null and holder.team != p.team
	# A+X is a defensive chord from the same physical controller/seat only.
	# Once triggered, suppress ordinary A/X until BOTH have been released;
	# winning the ball mid-chord must not accidentally pass or shoot.
	if not _pressed("pass_ball") and not _pressed("shoot"):
		def_chord_latched = false
	if not _pressed("right_trigger") and not _pressed("shoot"):
		special_chord_latched = false
	var incoming_ball := holder == null and (pass_target == p or (last_touch != null and last_touch.team == p.team and dist2d(ball.predict(0.6), p.position) < 4.0))
	var defensive := not have and not incoming_ball and (holder == null or opp_ball)
	full_press = defensive and _pad_chord("pass_ball", "shoot")
	if full_press:
		def_chord_latched = true
		slide_wait = -1.0
		charging = ""; buffered = ""; buffered_t = 0.0
	if GS.pad_audit_enabled and full_press != _pad_audit_press:
		print("DERBI_PAD_EXEC defensive chord active=" + str(full_press) + " side=" + str(human_team))
		_pad_audit_press = full_press
	# R2+X special finish: only own possession / incoming own pass near goal.
	# Latch on the overlap so a held or released X cannot fire a normal shot.
	if not def_chord_latched and not special_chord_latched and (have or incoming_ball) and _pad_chord("right_trigger", "shoot"):
		special_chord_latched = true
		charging = ""; charge = 0.0; trigger_wait = -1.0
		p.skill_ist = 0.0
		if have:
			_special_finish(p)
		elif dist2d(p.position, opp_goal(p.team)) <= 30.0:
			buffered = "special_finish"; buffered_t = 2.4
			buffered_player = p

	# Savunmada yalnız A basılı: baskı (top sahibine koşar)
	pressing = full_press or (not have and not special_chord_latched and _pressed("pass_ball") and opp_ball)
	var jockey := not have and not pressing and _pressed("finesse") and opp_ball
	p.stance = PlayerModel.ST_JOCKEY if jockey else PlayerModel.ST_NONE
	var desire := stick
	if pressing:
		var tgt: Vector3
		if holder != null:
			tgt = holder.position + holder.vel * (0.35 if full_press else 0.25) - holder.forward() * 0.3
		else:
			tgt = ball.predict(clampf(dist2d(p.position, ball.position) / max_speed(p, true), 0.0, 1.5))
		desire = flat(tgt - p.position).normalized()
	elif desire.length() < 0.15 and not have:
		desire = Vector3.ZERO
	# Pas alıcısı: analog bırakılıp yeniden itilene dek topu kendisi karşılar (pası veren yönde basılı tutulan
	# analog alıcıyı toptan uzaklaştırmasın).
	var auto_recv := false
	if not have and holder == null and pass_target == p and recv_auto and not pressing:
		if stick.length() < 0.2:
			recv_free = true
		elif recv_free and stick.length() > 0.5:
			recv_auto = false
		if recv_auto:
			var rp := _receive_point(p)
			if rp.has("point"):
				auto_recv = true
				var to_r := flat(rp.point - p.position)
				var Lr := to_r.length()
				desire = to_r / Lr * clampf((Lr * 2.6 + 0.4) / max_speed(p, true), 0.0, 1.0) if Lr > 0.15 else Vector3.ZERO
				sprint = sprint or rp.need > rp.t - 0.35 or Lr > 6.0
	if p.busy():
		desire = Vector3.ZERO
	var spd := max_speed(p, sprint or full_press) * clampf(desire.length(), 0.0, 1.0)
	if full_press:
		spd *= 1.12
	var target_v := desire.normalized() * spd if desire.length() > 0.05 else Vector3.ZERO
	_accel(p, target_v, delta, have)
	if GS.pad_audit_enabled:
		var actual_sprint := sprint and stick.length() > 0.15 and target_v.length() > 0.1
		if actual_sprint and not _pad_audit_sprint:
			print("DERBI_PAD_EXEC sprint active movement")
		_pad_audit_sprint = actual_sprint
	if full_press and target_v.length() > 0.1:
		# Ek ivme: tam güç baskıda oyuncu hemen hızlanır ve topa döner
		p.vel = p.vel.move_toward(target_v, 15.0 * delta)
		p.stamina = clampf(p.stamina - 0.05 * delta, 0.0, 1.0)
		if opp_ball and dist2d(p.position, holder.position) < 2.0 and p.tackle_cd <= 0.0 and not p.busy():
			_try_tackle(p, false, true)
	# 3.2: yalnız A ile baskıda da top sahibine 1.7 m'den yakınken kendiliğinden faulsüz ayak uzatır
	if pressing and not full_press and opp_ball and dist2d(p.position, holder.position) < 1.7 and p.tackle_cd <= 0.0 and not p.busy():
		_try_tackle(p, false, true)
	if jockey:
		p.turn_toward(flat(holder.position - p.position), 10.0, delta)
	if auto_recv and dist2d(p.position, ball.position) < 12.0:
		p.turn_toward(flat(ball.position - p.position), 7.0, delta)
	if p.stamina < 1.0 or sprint:
		p.stamina = clampf(p.stamina + (-0.05 if sprint and desire.length() > 0.3 else 0.05) * delta, 0.0, 1.0)
	# Eylemler
	if have and not haz.is_empty() and haz.p == p:
		charging = ""
	elif have:
		slide_wait = -1.0
		# L2 and R2 execute two distinct existing, controlled feints:
		# left ball roll, right stepover/elastico. Briefly defer the trigger
		# first action so a nearly simultaneous R2+X can claim the input.
		if not special_chord_latched and not def_chord_latched:
			if _just_pressed("skill"):
				trigger_side = -1.0; trigger_wait = 0.15
			elif _just_pressed("finesse"):
				trigger_side = 1.0; trigger_wait = 0.12
			if trigger_wait >= 0.0:
				trigger_wait -= delta
				if trigger_wait < 0.0 and not _pressed("shoot"):
					p.skill_request_side = trigger_side; p.skill_ist = 0.45
			var hold := _pressed("skill") or _pressed("finesse")
			if hold and not _pressed("shoot") and p.skill_dur <= 0.0 and charging == "" and not p.busy():
				var near := _nearest_opp_dist(p) < 3.0
				if stick.length() < 0.3 or near:
					p.shield_t = maxf(p.shield_t, 0.12)
					p.evade_t = maxf(p.evade_t, 0.12)
			if p.skill_ist > 0.0:
				p.skill_ist -= delta
				if p.skill_cd <= 0.0 and charging == "" and not _pressed("shoot") and not p.busy() and _top_ayakta(p):
					p.skill_ist = 0.0
					_skill_move(p, stick, p.skill_request_side)
		else:
			trigger_wait = -1.0
			p.skill_ist = 0.0
		if special_chord_latched or def_chord_latched:
			charging = ""
		elif _just_pressed("shoot"):
			charging = "shoot"; charge = 0.0
		elif _just_pressed("lob"):
			charging = "lob"; charge = 0.0
		elif _just_pressed("through_ball"):
			charging = "through_ball"; charge = 0.0
		elif _just_pressed("pass_ball"):
			charging = "pass_ball"; charge = 0.0
		if charging != "":
			charge = minf(charge + delta, 1.2)
			if charging == "shoot":
				p.set_windup(0.45 + 0.55 * charge / 1.2, clampf(0.5 + charge, 0.5, 1.0), 0.0)
			else:
				p.set_windup(0.35 + 0.4 * charge / 1.2, 0.35 + 0.4 * charge / 1.2, 1.0 if charging == "pass_ball" else 0.3)
			if charging in ["pass_ball", "through_ball", "lob"] and not (charging == "lob" and absf(p.position.z) > 18.0 and rel_x(p.team, p.position.x) > 25.0):
				_pass_preview(p, stick, delta)
			else:
				preview_receiver = null
			if _just_released(charging) or charge >= 1.2:
				match charging:
					"shoot": _human_shoot(charge)
					"lob":
						if absf(p.position.z) > 18.0 and rel_x(p.team, p.position.x) > 25.0:
							_cross(p, stick)
						else:
							_human_pass("lob")
					_: _human_pass(charging)
				charging = ""
	else:
		charging = ""; trigger_wait = -1.0
		if incoming_ball:
			for a in ["pass_ball", "shoot", "through_ball", "lob"]:
				if _just_pressed(a) and not ((a == "pass_ball" or a == "shoot") and (def_chord_latched or special_chord_latched)):
					buffered = a
					buffered_player = p
					buffered_dir = stick if stick.length() > 0.3 else Vector3.ZERO
					buffered_power = 0.0
					# 3.25: ortada tuş top gelene dek akılda kalır (orta 1-2 s uçar; eskiden 0.7 s'de unutuluyordu)
					buffered_t = 2.4 if pass_kind == "cross" and pass_target == p else 0.7
			buffered_t -= delta
			if buffered != "" and buffered_t > 0.0 and buffered_player == p:
				# Tek dokunuş: tuş bırakılınca o andaki yön ve güç korunur.
				# Alıcıya gelirken etkinleşen sonraki koşu komutu pas yönünü değiştirmez.
				if buffered != "special_finish" and _pressed(buffered):
					if stick.length() > 0.3: buffered_dir = stick
					buffered_power = minf(1.2, buffered_power + delta)
				return
		_reset_buffer()
		# X: kayarak müdahale. A ile birlikte basılırsa (kısa pencere) kayma yerine tam güç baskı olur.
		if _just_pressed("shoot") and not _pressed("pass_ball") and not def_chord_latched and not special_chord_latched:
			slide_wait = 0.15
		if slide_wait >= 0.0:
			slide_wait -= delta
			if _pressed("pass_ball") or def_chord_latched or special_chord_latched:
				slide_wait = -1.0
			elif slide_wait < 0.0:
				slide_wait = -1.0
				_try_tackle(p, true)
		if _just_pressed("through_ball"):
			_call_second_press()
		if _just_pressed("lob"):
			if ball.position.y > 1.0 and dist2d(p.position, ball.position) < 2.0:
				_header(p)
			elif opp_ball:
				# B: kaymadan müdahale (ayakta ayak uzatma); uzaksa önce top sahibine döner
				if dist2d(p.position, holder.position) < 2.4:
					p.turn_toward(flat(holder.position - p.position), 40.0, 0.1)
				_try_tackle(p, false)

var second_press: Footballer = null
var buffered := ""
var buffered_t := 0.0
var buffered_dir := Vector3.ZERO
var buffered_power := 0.0
var buffered_player: Footballer

func _reset_buffer() -> void:
	buffered = ""
	buffered_t = 0.0
	buffered_dir = Vector3.ZERO
	buffered_power = 0.0
	buffered_player = null

func _call_second_press() -> void:
	if holder == null:
		return
	var best: Footballer = null
	var bd := INF
	for q in teams[human_team]:
		if q == controlled or q.role == "GK":
			continue
		var dd: float = dist2d(q.position, holder.position)
		if dd < bd:
			bd = dd
			best = q
	second_press = best

## Adam değiştirme maliyeti: topa uzaklık + topun gerisinde (kendi kalemize doğru) kalan adama güçlü ceza (L1 öndeki adamı seçer).
func _switch_cost(q: Footballer, target: Vector3) -> float:
	# 3.2 (sahip: "topun önündeki değil arkasındaki oyuncuyu seçiyor"): "ön" savunmada topla kendi kalemiz
	# arasındaki taraf, top hızlı gidiyorsa topun gittiği yön. Topun gerisinde kalan (yetişemeyecek) oyuncu cezalı.
	var ahead := Vector3(-dir_of(human_team), 0, 0)
	var bv := flat(ball.vel)
	if holder != null and holder.team == human_team:
		ahead = Vector3(dir_of(human_team), 0, 0)
	elif holder == null and bv.length() > 5.0:
		ahead = (bv.normalized() * 0.7 + ahead * 0.3).normalized()
	elif holder != null:
		ahead = (ahead * 0.7 + flat(holder.vel).limit_length(1.0) * 0.3).normalized()
	var rel := flat(q.position - target)
	var behind := maxf(0.0, -rel.dot(ahead) - 1.0)
	return rel.length() + behind * 1.4

func _manual_switch(stick: Vector3) -> void:
	var best: Footballer = null
	var bs := -INF
	for q in teams[human_team]:
		if q == controlled or (q.role == "GK" and dist2d(q.position, ball.position) > 12.0):
			continue
		var to := flat(q.position - ball.predict(0.5))
		var sc: float = -_switch_cost(q, ball.predict(0.5))
		if stick.length() > 0.3:
			sc = -to.length() * 0.4 + flat(q.position - controlled.position).normalized().dot(stick.normalized()) * 14.0
		if sc > bs:
			bs = sc
			best = q
	if best:
		if holder == controlled:
			pass
		else:
			_set_controlled(best)
			switch_cd = 2.5   # 2.18: otomatik değişim hemen geri almasın

func _clear_preview() -> void:
	preview_owner = null
	preview_receiver = null
	preview_kind = ""
	preview_wait = 0.0
	pass_aim = Vector3.ZERO
	pass_aim_time = 0.0

func _pass_choice(p: Footballer, stick: Vector3, kind: String, ch: float) -> Dictionary:
	# Parmak ve analog tuştan birkaç kare önce kalkabilir. Yeni top sahibine eski yön taşınmaz.
	if stick.length() <= 0.3 and preview_owner == p and pass_aim_time > 0.0:
		stick = pass_aim
	var strict := stick.length() > 0.3
	var aim := stick.normalized() if strict else p.forward()
	var pick := _choose_pass(p, aim, kind, strict, ch)
	if pick.is_empty() and strict:
		pick = _choose_pass(p, aim, kind, false, ch)
	if not pick.is_empty() and strict:
		pick.plan["input_dir"] = aim
	return pick

func _pass_preview(p: Footballer, stick: Vector3, delta: float) -> void:
	# Pahalı ara pas çözümünü her karede çalıştırma. Bırakıldığı anda yeni konumlarla tekrar çöz.
	preview_wait -= delta
	if preview_kind == charging and preview_wait > 0.0:
		return
	preview_kind = charging
	preview_wait = 0.09 if charging == "through_ball" else 0.065
	var pick := _pass_choice(p, stick, charging, charge)
	preview_receiver = pick.get("q", null)
	if preview_receiver:
		preview_point = pick.plan.point
		preview_danger = float(pick.plan.risk) > 0.73 or not pick.plan.reach or _check_offside(p, preview_receiver) != null

func _human_pass(kind: String, requested := Vector3.INF) -> void:
	if GS.pad_audit_enabled:
		print("DERBI_PAD_EXEC " + kind)
	var p := controlled
	var stick := _stick() if requested == Vector3.INF else requested
	if stick.length() <= 0.3 and preview_owner == p and pass_aim_time > 0.0:
		stick = pass_aim
	var aim := stick.normalized() if stick.length() > 0.3 else p.forward()
	var ch := clampf(charge, 0.0, 1.2)
	var pick := _pass_choice(p, stick, kind, ch)
	_clear_preview()
	if pick.is_empty():
		var pw := 12.0 + ch * 20.0
		_kick(p, aim * pw + Vector3.UP * (pw * 0.35 if kind == "lob" else 0.5), "pass")
		return
	# Koşu + Pas ile verkaç. Karar tuş bırakılırken kaydedilir, dönüş sırasında değişmez.
	pick.plan["go"] = kind == "pass_ball" and _pressed("sprint")
	_pass_to(p, pick.q, kind, ch, pick.plan)

## Eski arayüz (validate/araçlar): yalnız hedef oyuncuyu döndürür.
func _best_pass_target(p: Footballer, aim: Vector3, through: bool, strict: bool) -> Footballer:
	var pick := _choose_pass(p, aim, "through_ball" if through else "pass_ball", strict, 0.4)
	return pick.get("q", null)

# ---------------------------------------------------------------- pas motoru
## Pas hedefi seçimi: yön (analog), alıcının varış noktası, pas koridoru riski, mesafe, ilerleme, boş alan ve
## pas isteyen koşucular birlikte puanlanır. Analog varsa önce o koni; kimse yoksa koni gevşetilir.
func _choose_pass(p: Footballer, aim: Vector3, kind: String, strict: bool, ch: float, only_runners := false) -> Dictionary:
	var res := {}
	var line := second_last_defender_x(1 - p.team)
	var brx := rel_x(p.team, ball.position.x)
	for pass_i in 2:
		var cone := (0.55 if pass_i == 0 else 0.2) if strict else -2.0
		var bs := -INF
		for q in teams[p.team]:
			if q == p or q.sent_off:
				continue
			if only_runners and not (q.wants_ball and q.run_t > 0.0):
				continue
			var raw: float = dist2d(q.position, p.position)
			if raw > 60.0 or raw < 1.30:
				continue
			var to_q := flat(q.position - p.position).normalized()
			# Dar alandaki duvar pasını özellikle gösterilmiş yakın hedefle sınırla.
			if raw < 3.0 and (kind != "pass_ball" or not strict or not _human_side(p.team) or to_q.dot(aim) < 0.94 or ch >= 0.50):
				continue
			if strict and to_q.dot(aim) < cone - 0.3:
				continue
			var plan := _plan_pass(p, q, kind, ch, aim if strict else Vector3.ZERO)
			var to := flat(plan.point - p.position)
			var dd := to.length()
			var al := maxf(to.normalized().dot(aim) if dd > 0.5 else 1.0, to_q.dot(aim))
			if strict and al < cone:
				continue
			var sc: float = al * (3.0 if strict else 0.8) - float(plan.risk) * (3.2 if _human_side(p.team) else 2.6) - dd * 0.018
			if strict and _human_side(p.team):
				# 3.17.0: insan analogla kimi gösterdiyse pas ona gider. Açı farkı baskın ceza (10° ≈ -1.2, 30° ≈ -3.7);
				# risk/boş alan/ilerleme yalnız aynı yöndeki adaylar arasında karar verir (önceden %35 isabet).
				var ang := acos(clampf(al, -1.0, 1.0))
				sc = -ang * 7.0 - float(plan.risk) * 1.2 - dd * 0.012
			if _human_side(p.team) and ch > 0.55:
				sc += (ch - 0.55) * dd * 0.09          # tuşa uzun basış: uzaktaki arkadaş
			sc += clampf(rel_x(p.team, plan.point.x - p.position.x), -10.0, 25.0) * (0.05 if kind == "through_ball" else 0.025)
			sc += clampf(_space_at(plan.point, 1 - p.team), 0.0, 8.0) * 0.08
			if not _human_side(p.team):
				# Topu geriye dolaştırmaya karşı, güvenli koridorda bir hat kıran pası ödüllendir.
				var progress := rel_x(p.team, plan.point.x - p.position.x)
				var central := (absf(p.position.z) - absf(plan.point.z)) * smoothstep(1.0, 26.0, brx)
				var gain := clampf(progress + 0.56 * central, -12.0, 19.0)
				var route := 1.0 - smoothstep(0.30, 0.84, float(plan.risk))
				sc += gain * (0.071 if styles[p.team] == "counter" else 0.054) * route
				if q == p.assist_from and game_time-p.assist_t < 58.0 and progress < 0.0:
					sc -= 0.86
			if q.wants_ball:
				sc += 0.9 if kind == "through_ball" else 0.4
			if not plan.reach:
				sc -= 2.0
			if q.role == "GK":
				sc -= 2.0
			var qrx := rel_x(q.team, q.position.x)
			if qrx > 0.0 and qrx > brx and qrx > line + 0.4:
				sc -= 1.6          # ofsayttaki oyuncu
			if strict and _human_side(p.team) and kind != "through_ball":
				# Ayak pasında asıl hedef oyuncunun bugünkü yeri. İleri koşan alıcının
				# buluşma noktası komşu koridoru yanlışlıkla sahiplenmesin.
				var direct := acos(clampf(to_q.dot(aim), -1.0, 1.0))
				var flight := acos(clampf(al, -1.0, 1.0))
				var angle := lerpf(direct, flight, 0.12 if kind == "pass_ball" else 0.4)
				var power := smoothstep(0.34, 0.87, ch)
				var depth := clampf((raw - 6.0) / 26.0, 0.0, 1.55)
				var depth_bias := lerpf(-0.74, 1.55, power)
				# Aynı doğrultuda kısa dokunuş yakını, basılı tutmak uzağı seçer.
				sc = -angle * 15.0 + depth * depth_bias
				# Neredeyse tam gösterilen oyuncu yan koridordaki daha yakın adaya yenilmesin.
				sc += (1.0 - smoothstep(0.0, 0.12, direct)) * 0.30
				if raw < 3.0: sc += (1.0 - smoothstep(0.16, 0.33, ch)) * 0.48
				sc -= float(plan.risk) * lerpf(0.36, 0.64, smoothstep(0.02, 0.10, direct))
				if qrx > 0.0 and qrx > brx and qrx > line + 0.4: sc -= 1.65
				if q.role == "GK": sc -= 0.45
				if not plan.reach: sc -= 1.5
			if sc > bs:
				bs = sc
				res = {"q": q, "plan": plan, "score": sc}
		if not res.is_empty() or not strict:
			break
	return res

## Yerde yuvarlanan topun yavaşlaması (Ball.step ile aynı model: sürtünme + hava direnci).
func _roll_decel(f: float) -> float:
	return Ball.surt(f) + 0.0105 * f * f

## Yuvarlanma tablosu: hızdan durmaya kalan yol S(v) ve süre T(v) (0.1 m/s adım). Pas planı kare başına
## yüzlerce kez sorduğu için adım adım entegrasyon yerine tablodan okunur (telefonda takılmayı önler).
const ROLL_DV := 0.1
const ROLL_N := 700
const ROLL_DS := 0.05
var _roll_tab := {}

func _roll_table() -> Array:
	var key := Ball.wet
	if _roll_tab.has(key):
		return _roll_tab[key]
	var S := PackedFloat32Array()
	var T := PackedFloat32Array()
	S.resize(ROLL_N)
	T.resize(ROLL_N)
	var ss := 0.0
	var tt := 0.0
	for i in range(1, ROLL_N):
		var v0 := (i - 1) * ROLL_DV
		var v1 := i * ROLL_DV
		var a0 := _roll_decel(v0)
		var a1 := _roll_decel(v1)
		ss += (v0 / a0 + v1 / a1) * 0.5 * ROLL_DV
		tt += (1.0 / a0 + 1.0 / a1) * 0.5 * ROLL_DV
		S[i] = ss
		T[i] = tt
	# 3.9: ters tablo (yol → hız, 5 cm adım): ikili arama yerine doğrudan okunur (pas planı çok sık sorar)
	var n := int(S[ROLL_N - 1] / ROLL_DS) + 2
	var SI := PackedFloat32Array()
	SI.resize(n)
	var j := 0
	for k in n:
		var sk := k * ROLL_DS
		while j < ROLL_N - 2 and S[j + 1] < sk:
			j += 1
		SI[k] = (j + clampf((sk - S[j]) / maxf(S[j + 1] - S[j], 1e-6), 0.0, 1.0)) * ROLL_DV
	_roll_tab[key] = [S, T, SI]
	return _roll_tab[key]

func _tab_at(arr: PackedFloat32Array, v: float) -> float:
	var x := clampf(v / ROLL_DV, 0.0, ROLL_N - 1.001)
	var i := int(x)
	return lerpf(arr[i], arr[i + 1], x - i)

## S tablosunda s yoluna karşılık gelen hız (ters tablodan).
func _tab_speed(S: PackedFloat32Array, SI: PackedFloat32Array, s: float) -> float:
	if s >= S[ROLL_N - 1]:
		return (ROLL_N - 1) * ROLL_DV + (s - S[ROLL_N - 1]) / 4.0
	var x := maxf(s, 0.0) / ROLL_DS
	var i := mini(int(x), SI.size() - 2)
	return lerpf(SI[i], SI[i + 1], x - i)

## Topun dist metreye end_speed hızla varması için gereken ilk hız (x) ve süre (y).
func _roll_solve(dist: float, end_speed: float) -> Vector2:
	var tab := _roll_table()
	var S: PackedFloat32Array = tab[0]
	var T: PackedFloat32Array = tab[1]
	var v := maxf(end_speed, 0.5)
	var v0 := _tab_speed(S, tab[2], _tab_at(S, v) + dist)
	return Vector2(v0, _tab_at(T, v0) - _tab_at(T, v))

## v0 ile atılan top dist metreye kaç saniyede (x), hangi hızla (y) varır; varamazsa x = INF.
func _roll_time(v0: float, dist: float) -> Vector2:
	var tab := _roll_table()
	var S: PackedFloat32Array = tab[0]
	var T: PackedFloat32Array = tab[1]
	var rest := _tab_at(S, v0) - dist
	if rest <= _tab_at(S, 0.05):
		return Vector2(INF, 0.0)
	var v := _tab_speed(S, tab[2], rest)
	var t := _tab_at(T, v0) - _tab_at(T, v)
	if t > 8.0:
		return Vector2(INF, 0.0)
	return Vector2(t, v)

## Bir oyuncunun bir noktaya varış süresi: mevcut hızından hızlanma, dönüş kaybı ve tepki süresi.
func _run_time(q: Footballer, pt: Vector3, react := 0.12, reach := 0.0) -> float:
	var to := flat(pt - q.position)
	var L := to.length()
	if L <= reach + 0.05:
		return 0.0
	var dir := to / L
	L -= reach
	var vmax := max_speed(q, true)
	var u := clampf(flat(q.vel).dot(dir), 0.0, vmax)
	var A := 7.0
	var ta := (vmax - u) / A
	var da := (u + vmax) * 0.5 * ta
	var t: float
	if L <= da:
		t = (-u + sqrt(u * u + 2.0 * A * L)) / A
	else:
		t = ta + (L - da) / vmax
	return t + (1.0 - q.forward().dot(dir)) * 0.16 + react

func _clamp_pitch(v: Vector3, m: float) -> Vector3:
	return Vector3(clampf(v.x, -HX + m, HX - m), 0.0, clampf(v.z, -HZ + m, HZ - m))

func _space_at(pt: Vector3, opp: int) -> float:
	var best := INF
	for o in teams[opp]:
		best = minf(best, dist2d(o.position, pt))
	return best

## Pas planı: alıcının topu karşılayacağı nokta, ilk hız, uçuş süresi, koridor riski (0 güvenli … 1 kesilir).
func _plan_pass(p: Footballer, q: Footballer, kind: String, ch: float, aim := Vector3.ZERO) -> Dictionary:
	if kind == "through_ball":
		return _plan_through(p, q, ch, aim)
	var from := flat(ball.position)
	var qp := flat(q.position)
	var qv := flat(q.vel)
	var pt := qp
	var v0 := 0.0
	var t := 0.0
	for it in 3:
		var d := dist2d(from, pt)
		if kind == "lob":
			var lv := _lob_solve(d, _lob_ang(d, ch, _human_side(p.team)))
			v0 = lv.x
			t = lv.y
		else:
			# Pas şiddeti mesafeye göre: kısa paslar yumuşak, uzunlar yeterince hızlı varır
			var end := clampf(5.0 + d * 0.13, 6.0, 10.0) + ch * (1.5 if not _human_side(p.team) else 4.0)
			var r := _roll_solve(d, end)
			v0 = r.x
			t = r.y
			if v0 > PASS_VMAX:
				v0 = PASS_VMAX
				t = minf(_roll_time(v0, d).x, 4.0)
		# Alıcı koşuyorsa topu önünde karşılar (uzun yolda tahmin biraz kısaltılır: alıcı zaten topa yönelir)
		pt = _clamp_pitch(qp + qv * (minf(t, 1.6) * 0.85 if kind != "lob" else minf(t, 1.2) * 0.6), 1.2)
	return {"point": pt, "v0": v0, "t": t, "risk": _pass_risk(p, from, pt, v0, t, kind), "reach": true, "kind": kind}

## Ara pas: top, alıcının koşu yönündeki boş alana; topun ve alıcının varış süreleri eşlenir, rakiplerin
## o noktaya yetişme süresi ölçülür. Koşmayan oyuncuya kısa ara pas.
func _plan_through(p: Footballer, q: Footballer, ch: float, aim: Vector3) -> Dictionary:
	var from := flat(ball.position)
	var qp := flat(q.position)
	var qv := flat(q.vel)
	var spd := qv.length()
	var g := opp_goal(p.team)
	var att := Vector3(dir_of(p.team), 0, 0)
	if rel_x(p.team, q.position.x) > 26.0:
		att = (att + flat(g - qp).normalized()).normalized()
	var rd := att
	if spd > 2.0:
		var vd := qv / spd
		if vd.dot(att) > -0.25:
			rd = (vd * 0.7 + att * 0.3).normalized()       # yan / çapraz koşular dahil
	if aim.length() > 0.1 and aim.dot(att) > -0.3:
		rd = (rd * 0.65 + aim.normalized() * 0.35).normalized()
	var vmax := max_speed(q, true)
	var runf := clampf(maxf(qv.dot(rd), 0.0) / vmax, 0.0, 1.0)
	var smax := 4.5 + runf * 9.0 + ch * 7.0
	# 3.9: rakip bilgisi bir kez toplanır (konum, hız, depar hızı, bakış); her aday nokta için yeniden
	# hesaplanmaz. Telefonda ara pas düşünürken oluşan 10+ ms'lik takılmayı giderir (sonuç aynı).
	var opps: Array = teams[1 - p.team]
	var on := opps.size()
	var op := PackedVector3Array()
	var ov := PackedVector3Array()
	var of := PackedVector3Array()
	var om := PackedFloat32Array()
	var og := PackedByteArray()
	op.resize(on)
	ov.resize(on)
	of.resize(on)
	om.resize(on)
	og.resize(on)
	for i in on:
		var o: Footballer = opps[i]
		op[i] = flat(o.position)
		ov[i] = flat(o.vel)
		of[i] = o.forward()
		om[i] = max_speed(o, true)
		og[i] = 1 if o.role == "GK" else 0
	var qf := q.forward()
	var best := {}
	var bs := -INF
	var s := 2.0
	var side := Vector3(-rd.z, 0, rd.x)
	while s <= smax + 0.01:
		for lat in [0.0, -2.5, 2.5]:
			var pt := _clamp_pitch(qp + rd * s + side * lat * clampf(s / 8.0, 0.0, 1.0), 2.2)
			var dd := dist2d(from, pt)
			var bdir := flat(pt - from).normalized()
			var tr := _run_time_v(qp, qv, qf, vmax, pt, 0.05, 0.5)
			# Şiddet: topun varışı koşucunun varışıyla eşleşecek biçimde seçilir (uzak ara pas daha sert)
			var v0 := 0.0
			var tb := INF
			var e0 := clampf(5.2 + 2.5 * bdir.dot(rd), 4.0, 8.0)
			for end in [e0, e0 + 1.5, e0 + 3.0, e0 + 4.5, e0 + 6.0, e0 + 8.0]:
				var r := _roll_solve(dd, end)
				var cv := r.x
				var ct := r.y
				if cv > PASS_VMAX:
					cv = PASS_VMAX
					ct = minf(_roll_time(cv, dd).x, 4.0)
				if v0 == 0.0 or absf(ct - tr - 0.15) < absf(tb - tr - 0.15):
					v0 = cv
					tb = ct
				if ct <= tr + 0.35:
					break
			var sc := -absf(tb - tr - 0.15) * 2.5 + s * (0.04 + 0.06 * ch) - absf(lat) * 0.08
			if sc + 2.0 <= bs:
				continue          # rakip payı en çok +2 ekler: bu nokta en iyiyi geçemez
			var opp := INF
			for i in on:
				opp = minf(opp, _run_time_v(op[i], ov[i], of[i], om[i], pt, 0.3, 1.3 if og[i] == 1 else 0.7))
			var arrive := maxf(tb, tr)
			sc += clampf(opp - arrive, -1.0, 1.0) * 2.0
			if sc <= bs:
				continue          # koridor riski yalnız düşürür: bu nokta en iyiyi geçemez
			var lane := _pass_risk_v(op, om, og, from, pt, v0, tb, false)
			sc -= lane * 3.4
			if sc > bs:
				bs = sc
				best = {"point": pt, "v0": v0, "t": tb, "tr": tr, "margin": opp - arrive, "kind": "through_ball", "lane": lane}
		s += 2.0
	best["risk"] = maxf(float(best.lane), clampf(0.5 - float(best.margin) * 1.25, 0.0, 1.0))
	best["reach"] = float(best.tr) < float(best.t) + 0.7
	return best

## _run_time ile aynı hesap, önceden toplanmış konum/hız/bakış/depar hızıyla.
func _run_time_v(pos: Vector3, vel: Vector3, fwd: Vector3, vmax: float, pt: Vector3, react: float, reach: float) -> float:
	var to := pt - pos
	to.y = 0.0
	var L := to.length()
	if L <= reach + 0.05:
		return 0.0
	var dir := to / L
	L -= reach
	var u := clampf(vel.dot(dir), 0.0, vmax)
	var ta := (vmax - u) / 7.0
	var da := (u + vmax) * 0.5 * ta
	var t: float
	if L <= da:
		t = (-u + sqrt(u * u + 14.0 * L)) / 7.0
	else:
		t = ta + (L - da) / vmax
	return t + (1.0 - fwd.dot(dir)) * 0.16 + react

## _pass_risk ile aynı hesap, önceden toplanmış rakip bilgisiyle.
func _pass_risk_v(op: PackedVector3Array, om: PackedFloat32Array, og: PackedByteArray, from: Vector3, pt: Vector3, v0: float, t: float, lob: bool) -> float:
	var ab := flat(pt - from)
	var D := ab.length()
	if D < 0.5 or t <= 0.0:
		return 0.0
	var ve := maxf(2.0 * D / t - v0, 0.5)
	var a := (v0 - ve) / t
	var worst := 0.0
	var dd2 := D * D
	for i in op.size():
		var ao := op[i] - from
		var u := clampf(ao.dot(ab) / dd2, 0.0, 1.0)
		if lob and u > 0.12 and u < 0.82:
			continue
		var dperp := (ao - ab * u).length()
		var sd := u * D
		var tb: float
		if lob:
			tb = t * u
		elif a > 0.01:
			tb = (v0 - sqrt(maxf(v0 * v0 - 2.0 * a * sd, 0.0))) / a
		else:
			tb = sd / maxf(v0, 0.1)
		var reach := 1.4 if og[i] == 1 else 0.85
		var td := maxf(0.0, dperp - reach) / (om[i] * 0.9) + 0.28
		worst = maxf(worst, clampf(0.5 - (td - tb) * 1.25, 0.0, 1.0))
	return worst

## Havadan pas: topun d metre ötede yere inmesi için gereken hız (x) ve uçuş süresi (y); hava direnciyle simülasyon.
## Havadan pas açısı; insan oyuncu tuşa uzun basarsa daha düz ve sert (uzun top).
func _lob_ang(d: float, ch: float, human: bool) -> float:
	var a := 32.0 + clampf(d, 0, 50) * 0.2
	if human:
		a -= clampf((ch - 0.3) / 0.9, 0.0, 1.0) * 14.0
	return a

func _lob_solve(d: float, ang_deg := -1.0, land_h := 0.0) -> Vector2:
	## Havadan top: d metre ötede (inişte land_h yüksekliğinde) olması için ilk hız (x) ve uçuş süresi (y); topun
	## hava direnci dahil top fiziğiyle benzetimle çözülür (ortalar alıcının kafasına/ayağına gerçekten iner).
	var ang := deg_to_rad(ang_deg if ang_deg > 0.0 else 32.0 + clampf(d, 0, 50) * 0.2)
	var sp := sqrt(9.81 * maxf(d, 1.0) / sin(2.0 * ang)) * (1.04 + d * 0.0016)
	var t := 0.0
	var lh := maxf(land_h, Ball.R)
	for it in 4:
		var pv := Vector2(sp * cos(ang), sp * sin(ang))
		var pos := Vector2(0, Ball.R)
		var dt := 0.02
		t = 0.0
		while t < 5.0:
			var sv := pv.length()
			pv += (Vector2(0, -Ball.G) - pv * (0.0105 * sv)) * dt
			pos += pv * dt
			t += dt
			if pos.y <= lh and pv.y < 0.0:
				break
		if pos.x < 0.5:
			break
		sp *= clampf(sqrt(maxf(d, 1.0) / pos.x), 0.8, 1.25)
	return Vector2(sp, t)

## Pas koridoru: her rakibin top çizgisine (en yakın noktaya) topun oraya varmasından önce yetişip yetişemeyeceği.
func _pass_risk(p: Footballer, from: Vector3, pt: Vector3, v0: float, t: float, kind: String) -> float:
	var ab := flat(pt - from)
	var D := ab.length()
	if D < 0.5 or t <= 0.0:
		return 0.0
	var lob := kind == "lob"
	var ve := maxf(2.0 * D / t - v0, 0.5)
	var a := (v0 - ve) / t
	var worst := 0.0
	for o in teams[1 - p.team]:
		var ao := flat(o.position - from)
		var u := clampf(ao.dot(ab) / (D * D), 0.0, 1.0)
		if lob and u > 0.12 and u < 0.82:
			continue                    # top havada: araya giren yetişemez
		var dperp := (ao - ab * u).length()
		var s := u * D
		var tb: float
		if lob:
			tb = t * u
		elif a > 0.01:
			tb = (v0 - sqrt(maxf(v0 * v0 - 2.0 * a * s, 0.0))) / a
		else:
			tb = s / maxf(v0, 0.1)
		var reach := 1.4 if o.role == "GK" else 0.85
		var td := maxf(0.0, dperp - reach) / (max_speed(o, true) * 0.9) + 0.28
		worst = maxf(worst, clampf(0.5 - (td - tb) * 1.25, 0.0, 1.0))
	return worst

func _lane_safety(a: Vector3, b: Vector3, opp: int) -> float:
	var ab := flat(b - a)
	var L := ab.length()
	var worst := 6.0
	for o in teams[opp]:
		var ao := flat(o.position - a)
		var t := clampf(ao.dot(ab) / maxf(L * L, 0.01), 0.0, 1.0)
		var d := (ao - ab * t).length()
		worst = minf(worst, d / (0.5 + t * 1.4))
	return clampf(worst, 0.0, 6.0)

# Contextual real finish: a reachable aerial ball gives bicycle when
# back-facing, volley otherwise. Ground possession near goal attempts a
# slower lofted chip with the existing chip animation and real shot physics.
func _special_finish(p: Footballer) -> bool:
	if p == null or p.role == "GK" or state != "play" or p.busy():
		return false
	if dist2d(p.position, opp_goal(p.team)) > 30.0 or dist2d(p.position, ball.position) > 1.6 or ball.position.y > 2.3:
		return false
	if holder != p and not (holder == null and last_touch != null and last_touch.team == p.team):
		return false
	var to_goal := flat(opp_goal(p.team) - p.position).normalized()
	if ball.position.y >= 1.2 and p.forward().dot(to_goal) < 0.15:
		air_kind = "bicycle"
	elif ball.position.y >= 0.65:
		air_kind = "volley"
		p.facing = atan2(to_goal.x, to_goal.z)
	elif holder == p:
		air_kind = "chip_finish"
		p.facing = atan2(to_goal.x, to_goal.z)
	else:
		return false
	buffered = ""; buffered_t = 0.0; charging = ""; charge = 0.0
	if GS.pad_audit_enabled: print("DERBI_PAD_EXEC special_finish " + air_kind)
	_shoot(p, 0.85, _stick(), false, 1.0)
	p.touch_cd = 0.5
	return true

func _human_shoot(ch: float) -> void:
	if GS.pad_audit_enabled:
		print("DERBI_PAD_EXEC shoot")
	var p := controlled
	var stick := _stick()
	var finesse := _pressed("finesse")
	_shoot(p, clampf(ch / 1.0, 0.15, 1.2), stick, finesse, 1.0)

# ---------------------------------------------------------------- vuruşlar
## 3.35 vuruş hazırlığı: oyuncu topu yalnız bakabildiği yöne vurur. Hedef yanında ya da arkasındaysa önce topla birlikte döner
## (en çok 0.16 sn insan, 0.32 sn YZ), sonra vurur. Eskiden pasların yarısı oyuncunun bakmadığı yöne, gövdesinin içinden çıkıyordu.
var haz := {}             # {p, dir, t, cb}
var haz_calis := false
func _hazirla(p: Footballer, dir: Vector3, cb: Callable) -> bool:
	if haz_calis or state != "play" or shootout or state_t < 0.25 or holder != p or p.role == "GK" and keeper_hold > 0.0:
		return false
	if ball.position.y > 0.5 or p.busy() or dir.length() < 0.1:
		return false
	var dn := flat(dir).normalized()
	if absf(p.forward().signed_angle_to(dn, Vector3.UP)) < deg_to_rad(52.0) and flat(ball.position - p.position).dot(dn) > -0.05:
		return false
	haz = {"p": p, "dir": dn, "t": 0.0, "cb": cb, "en": 0.16 if is_human(p) else 0.32}
	return true

func _haz_adim(delta: float) -> void:
	if haz.is_empty():
		return
	var p: Footballer = haz.p
	if holder != p or state != "play" or p.busy():
		haz.clear()
		return
	haz.t += delta
	p.turn_toward(haz.dir, 15.0 if is_human(p) else 11.0, delta)
	p.vel = p.vel.move_toward(haz.dir * minf(flat(p.vel).length(), 2.6), 22.0 * delta)
	var hazir := absf(p.forward().signed_angle_to(haz.dir, Vector3.UP)) < deg_to_rad(38.0) and flat(ball.position - p.position).dot(haz.dir) > 0.1
	if hazir or haz.t >= float(haz.en):
		var cb: Callable = haz.cb
		haz.clear()
		haz_calis = true
		cb.call()
		haz_calis = false

func _kick(p: Footballer, v: Vector3, kind: String, spin := Vector3.ZERO) -> void:
	_clear_preview()
	var in_hands := p.role == "GK" and holder == p and ball.position.y > 0.6
	if holder == p and not in_hands:
		# 3.5: dokunuşlu sürmede top önde olabilir; vuruş ayağın yetiştiği yerden olsun
		var rel := flat(ball.position - p.position)
		if rel.length() > 0.85:
			ball.position = Vector3(p.position.x, ball.position.y, p.position.z) + rel.normalized() * 0.85
	if kind == "shot": _record_shot(p)
	holder = null
	last_touch = p
	last_kicker = p
	kick_lock = 0.28
	_path_frame = -1
	ball.vel = v
	ball.spin = spin
	ball.struck(v, spin)
	ball.hop = 0.0
	if p.anim != "throw" and air_kind == "":
		# 3.35: ayak topa değene dek (vuruş hareketinin ilk ~0.05 sn'si) top ayakla gider, sonra çıkar
		ball.tut = 0.05
		ball.tut_v = flat(p.vel)
	if ball.position.y < 0.4:
		_su_dokunus(ball.position, flat(v).limit_length(9.0), 5 if kind == "pass" else 12, 2.2 if kind == "pass" else 3.2)
	ball.position.y = maxf(ball.position.y, Ball.R + 0.01)
	if p.anim != "throw":
		var kk := "pass"
		if kind == "shot":
			kk = "volley" if ball.position.y > 0.55 else ("chip" if v.y > 6.5 and v.length() < 22.0 else "shot")
			if air_kind == "bicycle" or air_kind == "volley":
				kk = air_kind
			elif air_kind == "chip_finish":
				kk = "chip"
			elif air_kind == "half_volley":
				kk = "shot"
		elif kind == "cross" or v.y > 4.0:
			kk = "lob"
		if p.role == "GK" and (in_hands or (state == "play" and restart_kind == "goal_kick" and state_t < 0.2)):
			kk = "gk_kick" if v.length() > 17.0 else ("gk_roll" if in_hands and v.y < 2.0 else ("gk_throw" if in_hands else "pass"))
		var side := 1.0 if p.foot == "R" else -1.0
		p.play_kick(kk, side)
	p.touch_cd = 0.3
	sfx.play("kick2" if v.length() > 20.0 else "kick", -1.0 if v.length() > 20.0 else -6.0, rng.randf_range(0.92, 1.08))
	if kind != "shot":
		shot_live = false
		shot_by = null

## 3.30: canlı şut gol olduysa ya da kaleci kurtardıysa isabetli sayılır (şut başına bir kez)
func _count_on_target(team: int) -> void:
	if shootout or not shot_live or shot_by == null or shot_by.team != team:
		shot_by = null
		return
	stats.on_target[team] += 1
	shot_by.ms.isabet += 1
	shot_by = null

func _pass_to(p: Footballer, q: Footballer, kind: String, ch: float, plan := {}) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_pass_to_seat(p, q, kind, ch, plan)
	_seat_leave(previous)

func _turn_pass(p: Footballer, q: Footballer, kind: String, ch: float, aim: Vector3, go: bool) -> void:
	if q.sent_off or holder != p: return
	var plan := _plan_pass(p, q, kind, ch, aim)
	plan["go"] = go
	_pass_to(p, q, kind, ch, plan)

func _pass_to_seat(p: Footballer, q: Footballer, kind: String, ch: float, plan := {}) -> void:
	if plan.is_empty():
		plan = _plan_pass(p, q, kind, ch)
	var tgt: Vector3 = plan.point
	# Gövde dönerken koşucunun konumu güncellenir, kullanıcının seçtiği koridor saklanır.
	if _hazirla(p, flat(tgt - p.position), _turn_pass.bind(p, q, kind, ch, plan.get("input_dir", Vector3.ZERO), plan.get("go", false))):
		return
	var acc_err: float = (1.05 - p.stat("passing")) * 0.6 + (0.0 if _human_side(p.team) else float(diff.pass_err))
	var to := flat(tgt - ball.position)
	var d := to.length()
	# Baskı altında ve uzun paslarda isabet düşer; hız da biraz sapar (top bazen taca / kale vuruşuna gider)
	if _nearest_opp_dist(p) < 2.5:
		acc_err *= 1.15 if _human_side(p.team) else 1.5
	acc_err *= 1.0 + clampf((d - 18.0) / 40.0, 0.0, 0.8)
	# Yerde, baskısız ve dengeli paslarda ayak içi isabeti. Uzun veya zor paslarda hata kalır.
	if kind == "pass_ball" and _human_side(p.team):
		var set_foot := 1.0 - smoothstep(3.8, 7.2, flat(p.vel).length())
		var free := smoothstep(1.4, 3.6, _nearest_opp_dist(p))
		acc_err *= 1.0 - 0.42 * set_foot * free * (1.0 - smoothstep(18.0, 36.0, d))
	# 3.2: insan pası adamını bulsun (sapma eskinin yarısı)
	to = to.rotated(Vector3.UP, rng.randf_range(-1, 1) * acc_err * (0.07 if _human_side(p.team) else 0.3))
	var sp_err := 1.0 + rng.randf_range(-1, 1) * acc_err * (0.05 if _human_side(p.team) else 0.18)
	var v: Vector3
	if kind == "lob":
		var ang_d := _lob_ang(d, ch, _human_side(p.team))
		var ang := deg_to_rad(ang_d)
		var sp := _lob_solve(d, ang_d).x * sp_err
		v = to.normalized() * sp * cos(ang) + Vector3.UP * sp * sin(ang)
	else:
		var sp := clampf(float(plan.v0) * sp_err, PASS_VMIN, PASS_VMAX)
		v = to.normalized() * sp + Vector3.UP * 0.6
	stats.passes[p.team] += 1
	p.ms.pas += 1
	pass_target = q
	pass_kind = kind
	pass_pt = tgt
	recv_auto = true
	recv_free = false
	q.run_t = 0.0
	_give_and_go(p, q, kind, plan.get("go", false))
	offside_flag = _check_offside(p, q)
	_kick(p, v, "pass")
	if _human_side(p.team):
		_set_controlled(q)

## Koşu + Pas'ta kaleci hariç pasör boş koridora çıkar. Diğer koşular taktiğe bağlı.
func _give_and_go(p: Footballer, q: Footballer, kind: String, requested := false) -> void:
	if kind in ["lob", "cross"] or p.role == "GK" or p.sent_off or state != "play":
		return
	var prx := rel_x(p.team, p.position.x)
	if prx > HX - 5.0: return
	if not requested and (p.role == "DEF" or prx < -8.0 or prx > 40.0 or rng.randf() > (0.65 if _human_side(p.team) else 0.5)):
		return
	var d := dir_of(p.team)
	var advance := clampf(rel_x(p.team, q.position.x) - prx + 8.0, 8.0, 14.0)
	var gx := minf(prx + advance, HX - 3.5) * d
	var best := -INF
	var chosen := p.position
	# Çapraz koşu alıcıya çarpmasın. İki taraftaki boş alanı ve aradaki yolu karşılaştır.
	for offset in [-6.0, -2.5, 2.5, 6.0]:
		var target := _clamp_pitch(Vector3(gx, 0, p.position.z + offset), 2.0)
		var room := minf(_space_at(target, 1 - p.team), 8.0)
		var clearance := minf(_seg_dist2d(p.position, target, q.position), 4.0)
		var score_run := room + clearance * 0.70 - absf(target.z) * 0.04 - _mate_crowd(p, target)
		if score_run > best:
			best = score_run
			chosen = target
	p.run_goal = chosen
	p.run_t = 2.65 if requested else 1.9
	p.run_cd = 0.0
	p.wants_ball = true

## Pas çıkmadan önce son savunmacı hizasında yavaşlayıp yana açıl.
## Alıcı seçildiği anda koşunun devamına _receive_point karar verir.
func _timed_run(p: Footballer, target: Vector3, line: float) -> Vector3:
	var d := dir_of(p.team)
	var margin := maxf(0.0, flat(p.vel).x * d)
	var brake := minf(1.5, margin * margin / 36.0)
	var limit := maxf(0.0, maxf(line, rel_x(p.team, ball.position.x))) - 0.65
	var out := target
	if out.x * d > limit:
		var gap := limit - p.position.x * d
		var curl := 1.0 - smoothstep(0.5, 5.5, gap)
		var side := signf(target.z + 0.01)
		out.x = (limit - brake) * d
		out.z = lerpf(out.z, target.z + side * 1.35, curl)
	return _clamp_pitch(out, 1.4)

## Pas alıcısının topu karşılayacağı nokta: topa doğru hareket ederek en erken yetişebildiği yer (ilk kontrol).
## Ara pasta koşucu planlanan noktaya doğru koşusunu sürdürür (geri dönüp topu karşılamaz); normal pasta
## topa en çok birkaç metre gelir (rakip pas yoluna girmişse en erken noktayı seçer).
func _receive_point(q: Footballer) -> Dictionary:
	var path := _ball_path()
	var n := path.size()
	var first := {}
	var keep := 2.5 if pass_kind == "through_ball" else 4.0
	var urgent := pass_kind != "through_ball" and _space_at(q.position, 1 - q.team) < 4.0
	for k in range(1, n):
		var bp := path[k]
		if bp.y > 1.9:
			continue
		var t := k * PATH_DT
		var need := _run_time(q, bp, 0.0, 0.1)
		if need <= t:
			var r := {"point": Vector3(bp.x, 0, bp.z), "t": t, "need": need}
			if first.is_empty():
				first = r
				if urgent or pass_target != q:
					return r
			if dist2d(bp, pass_pt) < keep or rel_x(q.team, bp.x) > rel_x(q.team, pass_pt.x):
				return r
	if not first.is_empty():
		return first
	# Yetişemiyor: topun ilk yere ineceği / duracağı yere koşar
	for k in range(1, n):
		if path[k].y <= 1.8 and path[k - 1].y > path[k].y:
			return {"point": Vector3(path[k].x, 0, path[k].z), "t": k * PATH_DT, "need": INF, "chase": true}
	var last := path[n - 1]
	return {"point": Vector3(last.x, 0, last.z), "t": (n - 1) * PATH_DT, "need": INF, "chase": true}

## Topun önümüzdeki 3 sn'lik yolu (kare başına bir kez hesaplanır; vuruşta yenilenir).
func _ball_path() -> PackedVector3Array:
	var f := Engine.get_physics_frames()
	if f != _path_frame:
		_path_frame = f
		_path = ball.predict_path(3.0, PATH_DT)
	return _path

func _receiver_move(q: Footballer, delta: float) -> bool:
	## YZ alıcı: karşılama noktasına koşar, topa döner. Yetişemiyorsa false.
	var rp := _receive_point(q)
	var tgt: Vector3 = rp.point
	var sprint: bool = rp.need > rp.t - 0.35 or dist2d(q.position, tgt) > 6.0
	_move_to(q, tgt, sprint, delta)
	if dist2d(q.position, ball.position) < 12.0:
		q.turn_toward(flat(ball.position - q.position), 7.0, delta)
	return true

func _seg_dist2d(a: Vector3, b: Vector3, c: Vector3) -> float:
	var ab := Vector2(b.x - a.x, b.z - a.z)
	var ac := Vector2(c.x - a.x, c.z - a.z)
	var L2 := ab.length_squared()
	var u := clampf(ac.dot(ab) / L2, 0.0, 1.0) if L2 > 0.0001 else 0.0
	return (ac - ab * u).length()

func _check_offside(passer: Footballer, q: Footballer) -> Footballer:
	if (state == "restart" or (state == "play" and state_t == 0.0 and passer == restart_taker)) and restart_kind in ["throw_in", "corner", "goal_kick"]:
		return null
	var rx := rel_x(q.team, q.position.x)
	if rx <= 0.0:
		return null
	if rx <= rel_x(q.team, ball.position.x):
		return null
	if rx > second_last_defender_x(1 - q.team) + 0.4:
		return q
	return null

func _cross(p: Footballer, stick: Vector3, nokta := Vector3.INF) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_cross_seat(p, stick, nokta)
	_seat_leave(previous)

func _cross_seat(p: Footballer, stick: Vector3, nokta := Vector3.INF) -> void:
	var g := opp_goal(p.team)
	if _hazirla(p, flat(g - Vector3(dir_of(p.team) * 9.0, 0, 0) - p.position), _cross.bind(p, stick, nokta)):
		return
	var box_target := Vector3(g.x - dir_of(p.team) * rng.randf_range(6.0, 11.0), 0, rng.randf_range(-4.0, 4.0)) if nokta == Vector3.INF else nokta
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p or q.role == "GK":
			continue
		var in_box := absf(q.position.x - g.x) < 17.0 and absf(q.position.z) < 18.0
		var sc: float = (8.0 if in_box else 0.0) - dist2d(q.position, box_target) * (0.3 if nokta == Vector3.INF else 2.0) + q.stat("shooting") * 2.0
		if stick.length() > 0.3:
			sc += flat(q.position - p.position).normalized().dot(stick.normalized()) * 4.0
		if sc > bs:
			bs = sc
			best = q
	pass_kind = "cross"
	var ok := keeper_of(1 - p.team)
	cross_claim = ok != null and not is_human(ok) and rng.randf() < ok.stat("keeping") * (0.45 if _human_side(p.team) else 0.8)
	recv_auto = true      # 3.2: ortanın alıcısı (insan) topun ineceği yere kendiliğinden koşar
	recv_free = false
	# Uzun basış: daha sert ve düz (yarı yükseklikte kesme orta); kısa basış: yüksek, yumuşak orta
	var ch := clampf(charge, 0.0, 1.2) if _human_side(p.team) else 0.4
	var ang_d := lerpf(30.0, 17.0, clampf(ch / 1.2, 0.0, 1.0))
	var sol := Vector2.ZERO
	if best:
		pass_target = best
		# Alıcının koşusu topun uçuş süresiyle öngörülür (iki yineleme); top kafa hizasına iner
		var bt := best.position
		for it in 2:
			sol = _lob_solve(dist2d(ball.position, bt), ang_d, 1.6)
			bt = _clamp_pitch(best.position + flat(best.vel) * minf(sol.y, 1.4) * 0.75, 1.0) if nokta == Vector3.INF else nokta
		box_target = bt
		pass_pt = bt
	var cerr: float = (1.15 - p.stat("passing")) * (0.7 if _human_side(p.team) else 4.0)
	box_target += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * cerr
	var to := flat(box_target - ball.position)
	var d := to.length()
	sol = _lob_solve(d, ang_d, 1.6 if best else 0.0)
	var ang := deg_to_rad(ang_d)
	var sp := sol.x * (1.0 + rng.randf_range(-0.03, 0.04) * cerr)
	var v := to.normalized() * sp * cos(ang) + Vector3.UP * sp * sin(ang)
	var curl := Vector3.UP * (-signf(to.cross(Vector3.UP).dot(Vector3(dir_of(p.team), 0, 0))) * 9.0)
	stats.passes[p.team] += 1
	p.ms.pas += 1
	var fz := _falso(v, sol.y, curl)
	_kick(p, fz[0], "cross", fz[1])
	if _human_side(p.team) and best:
		_set_controlled(best)
	commentary("Ceza sahasına orta!", false, p, "Orta geldi!")

func _shoot(p: Footballer, power: float, stick: Vector3, finesse: bool, human_mul: float) -> void:
	var g := opp_goal(p.team)
	if air_kind == "" and _hazirla(p, flat(g - p.position), _shoot.bind(p, power, stick, finesse, human_mul)):
		return
	var d: float = dist2d(p.position, g)
	var aim_z: float
	if stick.length() > 0.3:
		aim_z = clampf(stick.z * dir_of(p.team) * 1.0, -1.0, 1.0) * 2.9 * dir_of(p.team)
		aim_z = clampf(stick.z * 3.0, -2.9, 2.9)
	else:
		aim_z = -signf(p.position.z + rng.randf_range(-0.5, 0.5)) * 2.3
	var pw := clampf(power, 0.15, 1.2)
	# 2.16: şutlar sert ve düz (eskiden 14-29 m/s ve yüksek kavis: orta gibi görünüyordu)
	# 3.2: daha sert (23-35 m/s)
	var speed := lerpf(23.0, 35.0, minf(pw, 1.0)) * (0.84 if finesse else 1.0) * float({"bicycle": 0.92, "volley": 1.08, "half_volley": 1.06, "chip_finish": 0.65}.get(air_kind, 1.0))
	var err: float = (1.12 - p.stat("shooting")) * 2.6 + d * 0.04 + maxf(0.0, d - 20.0) * 0.08 + maxf(0.0, pw - (1.12 if _human_side(p.team) else 0.95)) * 4.0   # 3.19: 20 m ötesi uzaktan şut belirgin dağınık
	err *= float({"bicycle": 1.7, "volley": 1.3, "half_volley": 1.12, "chip_finish": 1.2}.get(air_kind, 1.0))
	if not _human_side(p.team):
		err *= float(diff.shot_err)
		if stick.length() <= 0.3 or not pen_active:
			aim_z = signf(aim_z if aim_z != 0.0 else 1.0) * rng.randf_range(1.9, 3.1)
	if finesse:
		err *= 0.7
	if _human_side(p.team):
		err *= 0.4   # 2.17/3.2: insan şutları daha isabetli
	if pen_active:
		err *= 0.45
	var pressure := _nearest_opp_dist(p)
	if pressure < 2.0:
		err *= 1.4
	var aim_y := lerpf(0.3, 1.75, clampf(pw * 0.9, 0.0, 1.0)) + maxf(0.0, pw - 1.0) * 2.0 - (0.25 if air_kind == "volley" else 0.0)
	if _human_side(p.team):
		aim_y = minf(aim_y, 1.85 + maxf(0.0, pw - 1.15) * 4.0)   # 3.2: dolu basış topu auta değil üst köşeye
	if air_kind == "chip_finish": aim_y = 1.65
	var tgt := Vector3(g.x, aim_y, aim_z + rng.randf_range(-1, 1) * err)
	if _human_side(p.team):
		tgt.y += rng.randf_range(-0.6, 0.5) * err * 0.5
	else:
		tgt.y += rng.randf_range(-0.6, 1.0) * err * 0.7
	var flat_to := flat(tgt - ball.position)
	var t := flat_to.length() / speed
	var vy := (tgt.y - ball.position.y + 0.5 * 9.81 * t * t) / t
	var v := flat_to.normalized() * speed + Vector3.UP * clampf(vy, 0.2, 14.0)
	var spin := Vector3.ZERO
	if fk_shot:
		pass
	elif finesse:
		# 3.33: plase gözle görülür yay çizer: önce direğin dışına açılır, sonra köşeye döner (varış noktası aynı)
		var fz := _falso(v, t, Vector3.UP * signf(aim_z - p.position.z + 0.01) * -15.0 * dir_of(p.team))
		v = fz[0]
		spin = fz[1]
	else:
		# sert şut da hafif falsolu ve üstten dönüşlüdür: sonlara doğru dalar
		var fz2 := _falso(v, t, Vector3.UP * (4.5 if (p.foot == "R") == (dir_of(p.team) > 0.0) else -4.5) + Vector3.UP.cross(flat(v).normalized()) * 5.0)
		v = fz2[0]
		spin = fz2[1]
	if fk_shot:
		# 3.21: direkt serbest vuruş barajın üstünden, falso ve düşen (topspin) vuruşla
		fk_shot = false
		var fk := _fk_solve(p, aim_z, pw, err)
		v = fk.v
		spin = fk.spin
		tgt = fk.tgt
	if GS.pad_audit_enabled and _human_side(p.team):
		print("DERBI_PAD_EXEC shot recorded")
	shot_by = p
	shot_live = true
	shot_team = p.team
	pass_target = null
	offside_flag = null
	keeper_plan.clear()
	var ak := air_kind
	_kick(p, v, "shot", spin)
	air_kind = ""
	sfx.set_excitement(0.75 if ak == "" else 0.95)
	var sn := _surname(p)
	if ak != "":
		commentary({"bicycle": "RÖVAŞATA! %s havada!" % sn, "volley": "%s voleyi gönderdi!" % sn, "half_volley": "%s yarım voleyle vurdu!" % sn, "chip_finish": "%s aşırtmalı şutu denedi!" % sn}[ak])
		return
	commentary(["%s şutunu çekti!" % sn, "%s kaleyi yokluyor!" % sn, "Sert vurdu %s!" % sn, ("%s plase denedi!" if finesse else "%s füze gibi vurdu!") % sn][rng.randi() % 4])

## 3.33 falso: s dönüşünün t saniyede yapacağı sapmayı (Ball.step'teki Magnus terimi) başlangıç hızından geri alır; top yay çizer
## ama aynı noktaya varır. Döner: [hız, dönüş].
func _falso(v: Vector3, t: float, s: Vector3) -> Array:
	var a := s.cross(v) * 0.0105 * (1.0 - 0.15 * minf(t, 2.0))
	return [v - a * t * 0.5, s]

## 3.21: direkt serbest vuruş çözümü. Hedef üst köşe/köşe hizası (y ~2.05), yan falso barajın dışından yay çizer,
## topspin topu barajdan sonra düşürür. Top fiziğiyle (Ball.step ile aynı model) atış yöntemi: kale çizgisindeki varış
## noktası hedefe oturana dek yön ve dikey hız düzeltilir; barajın üstü 2.3 m'den alçaksa topspin ve hedef yüksekliği artar.
var fk_shot := false
func _fk_solve(p: Footballer, aim_z: float, pw: float, err: float) -> Dictionary:
	var g := opp_goal(p.team)
	var b0 := ball.position
	var speed := lerpf(21.0, 28.0, minf(pw, 1.0))
	var e2 := err * 1.1 + 0.35   # serbest vuruş zor: temel dağılım
	var ty := clampf(2.0 + rng.randf_range(-0.7, 0.5) * e2 + maxf(0.0, pw - 1.0) * 1.6, 0.4, 3.4)
	var tz := aim_z + rng.randf_range(-1.0, 1.0) * e2 * 1.1
	var tgt := Vector3(g.x, ty, tz)
	var wc := Vector3.ZERO
	for q in wall:
		wc += q.position
	var has_wall := not wall.is_empty()
	if has_wall:
		wc /= float(wall.size())
	var whalf := float(wall.size()) * 0.3 + 0.35
	var top := 6.0
	var aimp := Vector3(tgt.x, 0, tgt.z)
	var t0 := flat(tgt - b0).length() / speed * 1.12
	var vy := (tgt.y - b0.y + 0.5 * (Ball.G + top * 0.0105 * speed) * t0 * t0) / t0
	var best := {}
	for attempt in 4:
		for it in 8:
			var fwd := flat(aimp - b0).normalized()
			var side := fwd.cross(Vector3.UP)
			var curl := 0.0
			if has_wall:
				var off := (wc - b0).dot(side)
				curl = -signf(off if absf(off) > 0.3 else (tz - b0.z) * side.z + 0.001) * 7.0
			var sp := Vector3.UP * curl + Vector3.UP.cross(fwd) * top
			var v0 := fwd * speed + Vector3.UP * vy
			var r := _fk_sim(b0, v0, sp, g.x, wc, has_wall)
			if r.is_empty():
				vy += 1.5
				continue
			best = {"v": v0, "spin": sp, "hw": r.hw, "wl": r.wl}
			var hit: Vector3 = r.hit
			aimp.z += tgt.z - hit.z
			vy += (tgt.y - hit.y) / maxf(0.25, float(r.t))
		if best.is_empty() or not has_wall:
			break
		if float(best.hw) >= 2.3 or absf(float(best.wl)) > whalf:
			break
		top += 5.0
		tgt.y = minf(tgt.y + 0.1, 2.38 + maxf(0.0, pw - 1.0) * 1.6)
		vy += 0.8
	if best.is_empty():
		var t := flat(tgt - b0).length() / speed
		return {"v": flat(tgt - b0).normalized() * speed + Vector3.UP * ((tgt.y - b0.y + 0.5 * 9.81 * t * t) / t), "spin": Vector3.ZERO, "tgt": tgt}
	return {"v": best.v, "spin": best.spin, "tgt": tgt}

## Serbest vuruş benzetimi: kale çizgisine varış noktası/süresi, baraj hizasındaki yükseklik ve barajın ortasına yanal uzaklık.
func _fk_sim(b0: Vector3, v0: Vector3, sp0: Vector3, gx: float, wc: Vector3, has_wall: bool) -> Dictionary:
	var pp := b0
	var v := v0
	var sp := sp0
	var dt := 1.0 / 120.0
	var wd := flat(wc - b0).length()
	var hw := 99.0
	var wl := 99.0
	var passed := not has_wall
	var sgn := signf(gx - b0.x)
	var t := 0.0
	for i in 480:
		var s := v.length()
		v += (Vector3(0, -Ball.G, 0) - v * (0.0105 * s) + sp.cross(v) * 0.0105) * dt
		sp *= 1.0 - 0.45 * dt
		var prev := pp
		pp += v * dt
		t += dt
		if not passed and flat(pp - b0).length() >= wd:
			passed = true
			hw = pp.y
			var fw := flat(v).normalized()
			wl = flat(pp - wc).dot(fw.cross(Vector3.UP))
		if (pp.x - gx) * sgn >= 0.0:
			var k := (gx - prev.x) / (pp.x - prev.x) if absf(pp.x - prev.x) > 1e-5 else 1.0
			return {"hit": prev.lerp(pp, k), "t": t, "hw": hw, "wl": wl}
		if pp.y < Ball.R:
			return {}
	return {}

## Havadaki topa vuruş: rövaşata (sırtı kaleye, top ≥ 1.2 m), vole (≥ 0.75 m), yarım vole (sekerken, alçak).
var air_kind := ""
func _air_shot(p: Footballer) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_air_shot_seat(p)
	_seat_leave(previous)

func _air_shot_seat(p: Footballer) -> void:
	var g := opp_goal(p.team)
	var to_goal := flat(g - p.position).normalized()
	var y := ball.position.y
	if y > 1.2 and p.forward().dot(to_goal) < 0.15:
		air_kind = "bicycle"
	elif y > 0.75:
		air_kind = "volley"
	else:
		air_kind = "half_volley"
	if air_kind != "bicycle":
		p.facing = atan2(to_goal.x, to_goal.z)
	var human := is_human(p)
	if human:
		buffered = ""
	_shoot(p, 0.9 if human else rng.randf_range(0.75, 0.95), _stick() if human else Vector3(0, 0, rng.randf_range(-1, 1)), false, 1.0)
	p.touch_cd = 0.5

func _ai_shoot(p: Footballer, power: float) -> void:
	var aim := Vector3(0, 0, rng.randf_range(-1, 1))
	_shoot(p, power + rng.randf_range(-0.1, 0.15), aim, rng.randf() < 0.35, 1.0)

func _ai_pass(p: Footballer, safe: bool) -> void:
	var pick := _choose_pass(p, Vector3(dir_of(p.team), 0, 0), "pass_ball", false, 0.3 if safe else 0.5)
	if pick.is_empty():
		_kick(p, p.forward() * 14.0 + Vector3.UP * 4.0, "pass")
		return
	var q: Footballer = pick.q
	if dist2d(p.position, q.position) < 28.0:
		_pass_to(p, q, "pass_ball", 0.4, pick.plan)
	else:
		_pass_to(p, q, "lob", 0.4)

func _ai_clear(p: Footballer) -> void:
	var d := dir_of(p.team)
	var side := signf(p.position.z) if absf(p.position.z) > 4.0 else (1.0 if rng.randf() < 0.5 else -1.0)
	var tgt := Vector3(p.position.x + d * rng.randf_range(26.0, 48.0), 0, side * rng.randf_range(12.0, 40.0))
	var to := flat(tgt - ball.position)
	if _hazirla(p, to, _ai_clear.bind(p)):
		return
	var dist := to.length()
	var ang := deg_to_rad(rng.randf_range(30.0, 42.0))
	var sp := sqrt(9.81 * dist / sin(2.0 * ang)) * (1.05 + dist * 0.0016) * rng.randf_range(0.92, 1.12)
	pass_target = null
	offside_flag = null
	_kick(p, to.normalized() * sp * cos(ang) + Vector3.UP * sp * sin(ang), "pass")
	commentary(["%s uzaklaştırdı." % _surname(p), "Savunma tehlikeyi uzaklaştırdı.", "%s topu uzağa gönderdi." % _surname(p)][rng.randi() % 3])

func _ai_long_ball(p: Footballer) -> void:
	var best: Footballer = null
	var bs := -INF
	for q in teams[p.team]:
		if q == p:
			continue
		var sc: float = rel_x(p.team, q.position.x) * 0.05 + _lane_safety(p.position, q.position, 1 - p.team) * 0.4 - absf(dist2d(p.position, q.position) - 35.0) * 0.05
		if sc > bs:
			bs = sc
			best = q
	_pass_to(p, best, "lob" if dist2d(p.position, best.position) > 22 else "pass_ball", 0.6)

func _header(p: Footballer) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_header_seat(p)
	_seat_leave(previous)

func _header_seat(p: Footballer) -> void:
	var g := opp_goal(p.team)
	var in_box := absf(p.position.x - g.x) < 17.0 and absf(p.position.z) < 18.0
	p.play("header")
	if in_box:
		# 3.22: kafa vuruşu mesafeye ve şut gücüne göre dağılır; uzaktan kafa yavaş ve çoğu zaman çerçeve dışı
		var hd := dist2d(p.position, g)
		var spread := 2.4 + hd * 0.11 + (1.0 - p.stat("shooting")) * 1.2
		var tgt := Vector3(g.x, rng.randf_range(0.2, 2.3 + hd * 0.05), rng.randf_range(-spread, spread))
		var hsp := rng.randf_range(11.0, 17.0)
		if is_human(p):
			# 3.25: insan kafası analogla nişanlanır (analog boşsa kalecinin uzak tarafı), aşağı doğru, daha sert
			var st := _stick()
			var gk := keeper_of(1 - p.team)
			var side := signf(st.z) if absf(st.z) > 0.3 else (-signf(gk.position.z - g.z) if gk and absf(gk.position.z - g.z) > 0.3 else (1.0 if rng.randf() < 0.5 else -1.0))
			var herr := 0.9 + hd * 0.07 + (1.0 - p.stat("shooting")) * 0.8
			tgt = Vector3(g.x, rng.randf_range(0.25, 1.6), side * (GOAL_W - 1.1) + rng.randf_range(-herr, herr))
			hsp = rng.randf_range(14.0, 18.5)
		var v := (tgt - ball.position).normalized() * hsp * clampf(1.15 - hd * 0.02, 0.8, 1.05)
		shot_by = p
		shot_live = true
		shot_team = p.team
		keeper_plan.clear()
		_kick(p, v, "shot")
		commentary("Kafa vuruşu!", false, p, "Kafa vuruşu!")
	else:
		var fwd := Vector3(dir_of(p.team), 0, -p.position.z * 0.02).normalized()
		_kick(p, fwd * 14.0 + Vector3.UP * 5.0, "pass")
	p.anim = "header"

# ---------------------------------------------------------------- top kapma / müdahale
## clean: A+X ile faulsüz top kapma (omuz omuza / topa dokunma): başarısızlıkta faul olmaz, kısa sendeleme.
func _try_tackle(p: Footballer, slide: bool, clean := false) -> void:
	if p.busy() or p.tackle_cd > 0.0:
		return
	p.tackle_cd = (0.45 if clean else 0.6) if not slide else 1.2
	if slide:
		p.play("slide")
		p.vel = p.forward() * 9.5
		return
	if holder == null or holder.team == p.team or holder.role == "GK" and keeper_hold > 0.0:
		return
	var reach := (2.2 if clean else 2.1) + (0.35 if _human_side(p.team) else 0.0)   # 3.2: insan ayağı biraz daha uzağa yetişir
	if dist2d(p.position, holder.position) > reach:
		return
	var front := flat(p.position - holder.position).normalized().dot(holder.forward())
	var chance := 0.28 + (p.stat("defending") - holder.stat("dribbling") * 0.6 - 0.2) + front * 0.12 + (0.1 if p.stance == PlayerModel.ST_JOCKEY else 0.0)
	if not _human_side(p.team):
		chance += float(diff.tackle) - 0.45
	if clean:
		chance += 0.06
	# 2.17: insan topu daha kolay kapar, YZ insandan daha zor alır
	# 3.2 (sahip: "topu rakipten zor alıyorum, kolay kaptırıyorum"): insan +0.3 ve en az %45; YZ insandan çok daha zor alır,
	# arkadan gelen / yandan gelen YZ insan top sürücüsünü kolay düşüremez (top koruma)
	if _human_side(p.team):
		chance = maxf(chance + 0.32, 0.55)
	elif _human_side(holder.team):
		chance -= 0.24 + (0.1 if front < 0.2 else 0.0)
	var evading := holder.evade_t > 0.0
	if evading:
		# 3.27: çalım anında müdahale çoğu zaman boşa gider (insan çalımı güçlü korur)
		chance -= 0.48 if _human_side(holder.team) else 0.16
	p.play("kick", 1.0)
	if rng.randf() < chance:
		var loser := holder
		p.ms.kapma += 1
		if rng.randf() < (0.88 if _human_side(p.team) else 0.55):
			_gain(p)
		else:
			holder = null
			ball.vel = flat(p.position - loser.position).normalized().rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * rng.randf_range(5.0, 8.0)
			last_touch = p
		loser.stun = 0.45
		sfx.play("soft", -8)
	else:
		p.stun = (0.25 if clean else 0.4) * (0.5 if _human_side(p.team) else 1.0)
		if evading:
			p.stun = maxf(p.stun, 0.5)   # çalımı yedi
			if _human_side(holder.team) and rng.randf() < 0.5:
				commentary(["Ayağını boşa uzattı!", "Çalımı yedi!"][rng.randi() % 2])
			return
		if clean:
			return
		var foul_p := 0.13 + (0.25 if front < -0.4 else (0.08 if front < 0.2 else 0.0)) + (0.05 if styles[p.team] == "press" else 0.0) - p.stat("defending") * 0.08
		if _in_own_box(p, holder.position):
			foul_p *= 0.5   # ceza sahasında savunmacı daha temkinli
		if rng.randf() < foul_p:
			_foul(p, holder, "tackle")

func _slide_contact(p: Footballer) -> void:
	if p.anim != "slide" or p.anim_t > 0.55:
		if p.has_meta("dodged"):
			p.remove_meta("dodged")
		return
	var foot := p.position + p.forward() * 0.9
	if holder != null and holder.team != p.team and holder.role != "GK":
		var victim := holder
		var ball_d := dist2d(foot, ball.position)
		var body_d := dist2d(foot, victim.position)
		if victim.evade_t > 0.0 and ball_d < 1.65 and not p.has_meta("dodged"):
			p.set_meta("dodged", true)
			if rng.randf() < (0.8 if _human_side(victim.team) else 0.4):
				p.anim_t = 0.56   # kayma boşa gitti, top sürücü üstünden atladı
				commentary("Kayan rakibin üstünden atladı!")
				return
		if ball_d < (1.65 if _human_side(p.team) else 1.15):
			holder = null
			last_touch = p
			p.ms.kapma += 1
			ball.vel = p.forward() * rng.randf_range(7.0, 11.0) + Vector3.UP * 0.5
			victim.stun = 0.6
			if body_d < 0.9 and rng.randf() < 0.35:
				victim.play("fall", [1.0, 2.0, -1.0, -2.0][(victim.index + int(game_time)) % 4])
			p.anim_t = 0.56
			sfx.play("soft", -6)
		elif body_d < 1.0:
			p.anim_t = 0.56
			_foul(p, victim, "slide")
	elif holder == null and dist2d(foot, ball.position) < 1.0 and ball.position.y < 0.6:
		last_touch = p
		ball.vel = p.forward() * 9.0 + Vector3.UP * 0.4
		p.anim_t = 0.56

func _foul(offender: Footballer, victim: Footballer, kind := "tackle") -> void:
	if state != "play" or not adv.is_empty():
		return
	victim.play("fall", [1.0, 2.0, -1.0, -2.0][(victim.index + int(game_time)) % 4])
	stats.fouls[offender.team] += 1
	offender.ms.faul += 1
	half_stats.fouls += 1
	var pos := victim.position
	pos.x = clampf(pos.x, -HX + 1, HX - 1)
	pos.z = clampf(pos.z, -HZ + 1, HZ - 1)
	var g := own_goal(offender.team)
	var in_box := absf(pos.x - g.x) < 16.5 and absf(pos.z) < 20.16
	# Kart kararı: arkadan, sert kayarak ya da net gol şansını engelleme
	var from_behind := flat(offender.position - victim.position).normalized().dot(victim.forward()) < -0.35
	var dogso := _is_dogso(offender, victim)
	var card := ""
	var p_y: float = {"tackle": 0.09, "slide": 0.3}.get(kind, 0.08) + (0.3 if from_behind else 0.0) + (0.12 if victim.vel.length() > 6.5 else 0.0)
	if dogso and not in_box:
		card = "red"
	elif kind == "slide" and from_behind and victim.vel.length() > 5.0 and rng.randf() < 0.14:
		card = "red"
	elif dogso or rng.randf() < p_y:
		card = "yellow"
	if offender.role == "GK" and card == "red":
		card = "yellow"
	if holder == victim:
		holder = null
		ball.vel *= 0.3
	# Avantaj: faul yapılan takım topla devam edebiliyorsa oyun durmaz
	if not in_box and card != "red" and _advantage_possible(victim):
		adv = {"team": victim.team, "pos": pos, "t": 0.0, "card": card, "offender": offender}
		hud.banner("AVANTAJ", 1.2)
		referee.look_on = false
		commentary("Hakem avantaj verdi, oyun devam ediyor.")
		return
	sfx.play("whistle", -6)
	hud.banner("FAUL!", 1.1)
	commentary("Hakem düdüğü çaldı, faul.")
	pending_foul = [victim.team, pos, in_box, offender, card]
	state = "foul"
	state_t = 0.0
	shot_live = false
	pass_target = null

func _advantage_possible(victim: Footballer) -> bool:
	if rel_x(victim.team, ball.position.x) < -5.0:
		return false
	for q in teams[victim.team]:
		if q == victim or q.role == "GK":
			continue
		if dist2d(q.position, ball.position) < 6.0 and _nearest_opp_dist(q) > 2.5:
			return true
	return false

func _is_dogso(off: Footballer, vic: Footballer) -> bool:
	var g := own_goal(off.team)
	var dg := dist2d(vic.position, g)
	if dg > 30.0 or absf(vic.position.z) > 22.0:
		return false
	if dist2d(vic.position, ball.position) > 2.5:
		return false
	if vic.forward().dot(flat(g - vic.position).normalized()) < 0.3:
		return false
	for q in teams[off.team]:
		if q == off or q.role == "GK":
			continue
		if dist2d(q.position, g) < dg - 1.0 and absf(q.position.z - vic.position.z) < 12.0:
			return false
	return true

func _foul_update(delta: float) -> void:
	_idle_players(delta)
	_camera(delta)
	var off: Footballer = pending_foul[3]
	var card: String = pending_foul[4]
	if card != "" and is_instance_valid(off):
		var to := flat(off.position - referee.position)
		if to.length() > 2.2 and state_t < 1.4:
			referee.vel = referee.vel.move_toward(to.normalized() * 6.0, 14.0 * delta)
		else:
			referee.vel = referee.vel.move_toward(Vector3.ZERO, 14.0 * delta)
		referee.position += referee.vel * delta
		referee.turn_toward(to, 8.0, delta)
		referee.tick(delta)
		if state_t > 1.0 and pending_foul[4] != "":
			pending_foul[4] = ""
			referee.play("card", 1.0 if card == "yellow" else -1.0)
			_give_card(off, card)
	var wait := 2.6 if card != "" else 1.0
	if state_t > wait:
		var team: int = pending_foul[0]
		var pos: Vector3 = pending_foul[1]
		var in_box: bool = pending_foul[2]
		pending_foul = []
		_begin_restart("penalty" if in_box else "free_kick", team, pos)

func _advantage_update(delta: float) -> void:
	if adv.is_empty():
		return
	adv.t += delta
	var lost: bool = holder != null and holder.team != adv.team
	if lost and adv.t < 2.6:
		# Avantaj işlemedi: faulün olduğu yerden serbest vuruş
		var a := adv
		adv = {}
		sfx.play("whistle", -6)
		hud.banner("FAUL! (avantaj geri alındı)", 1.2)
		pending_foul = [a.team, a.pos, false, a.offender, a.card]
		state = "foul"
		state_t = 0.0
		holder = null
		shot_live = false
		return
	if adv.t >= 2.6:
		var card: String = adv.card
		var off: Footballer = adv.offender
		adv = {}
		if card != "" and is_instance_valid(off):
			_give_card(off, card)

func _give_card(p: Footballer, color: String) -> void:
	if color == "" or not is_instance_valid(p) or p.sent_off:
		return
	var minute := int(game_time / 60.0) + 1
	var shown := color
	if color == "yellow":
		p.yellow += 1
		p.rating -= 0.35
		if p.yellow >= 2:
			shown = "second"
	half_stats.cards += 1
	cards.append({"team": p.team, "name": p.pname, "minute": minute, "color": shown})
	hud.card_event(p.team, p.pname, shown, minute)
	if shown == "yellow":
		commentary("Sarı kart: %s." % p.pname)
	else:
		p.rating -= 1.5
		commentary(("İkinci sarıdan kırmızı! " if shown == "second" else "Doğrudan kırmızı kart! ") + "%s oyundan atıldı." % p.pname, true)
		sfx.set_excitement(0.8)
		_send_off(p)

func _send_off(p: Footballer) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_send_off_seat(p)
	_seat_leave(previous)

func _send_off_seat(p: Footballer) -> void:
	p.sent_off = true
	players.erase(p)
	teams[p.team].erase(p)
	if controlled == p:
		p.set_controlled(false)
		controlled = null
	for k in ["holder", "last_touch", "last_kicker", "pass_target", "offside_flag", "second_press", "celebrate_player", "shot_by"]:
		if get(k) == p:
			set(k, null)
	if restart_taker == p:
		restart_taker = _front_two(p.team)[0]
	wall.erase(p)
	replay_buf.clear()
	# Diziliş dengesi: atılan savunmacının yerine orta saha, orta sahanın yerine forvet geçer
	var fill_role: String = {"DEF": "MID", "MID": "FWD"}.get(p.role, "")
	if fill_role != "":
		var best: Footballer = null
		for q in teams[p.team]:
			if q.role == fill_role and (best == null or q.slot.x < best.slot.x):
				best = q
		var same := 0
		for q in teams[p.team]:
			if q.role == fill_role:
				same += 1
		if best and same > 1:
			best.slot = p.slot
			best.role = p.role
	# Saha kenarına yürüyüp çıkar
	p.vel = Vector3.ZERO
	p.stance = PlayerModel.ST_NONE
	p.set_meta("exit", Vector3(clampf(p.position.x, -20.0, 20.0), 0, HZ + 4.5))
	leaving.append(p)
	if human_team >= 0 and controlled == null:
		_auto_switch(true)

func _front_two(team: int) -> Array:
	var arr: Array = teams[team].filter(func(q): return q.role != "GK")
	arr.sort_custom(func(a, b): return a.slot.x > b.slot.x)
	if arr.size() < 2:
		arr.append(teams[team][0])
	return arr

# ---------------------------------------------------------------- baraj ve bloklar
func _build_wall(team: int, pos: Vector3) -> void:
	var g := opp_goal(team)
	var n := clampi(int(round(5.0 - (dist2d(pos, g) - 18.0) / 4.0)), 2, 5)
	var near_post := Vector3(g.x, 0, signf(pos.z) * GOAL_W * 0.5) if absf(pos.z) > 2.0 else Vector3(g.x, 0, 0)
	var to_np := flat(near_post - pos).normalized()
	var center := pos + to_np * 9.15
	var side := to_np.cross(Vector3.UP).normalized()
	var cand: Array = teams[1 - team].filter(func(q): return q.role != "GK")
	cand.sort_custom(func(a, b): return dist2d(a.position, center) < dist2d(b.position, center))
	for i in mini(n, cand.size()):
		var q: Footballer = cand[i]
		q.position = center + side * ((i - (n - 1) * 0.5) * 0.6)
		q.vel = Vector3.ZERO
		q.facing = atan2(-to_np.x, -to_np.z)
		q.stance = PlayerModel.ST_HOLD
		wall.append(q)
	if not wall.is_empty():
		commentary("Baraj kuruldu: %d oyuncu." % wall.size())

func _clear_wall() -> void:
	for q in wall:
		if is_instance_valid(q):
			q.stance = PlayerModel.ST_NONE
	wall.clear()

## Şut ya da serbest vuruş savunmacıya (barajdaysa barajdaki oyuncuya) çarparsa sekip yön değiştirir.
func _blocks() -> void:
	if not shot_live or ball.vel.length() < 8.0:
		return
	var def_team := 1 - shot_team
	for q in teams[def_team]:
		if q.role == "GK" or q.touch_cd > 0.0:
			continue
		var d := dist2d(q.position, ball.position)
		var top := 2.2 if (q.anim == "header" and q.anim_t < 0.45) else 1.8
		if d < 0.42 and ball.position.y < top:
			var in_wall := wall.has(q)
			q.touch_cd = 0.5
			if not in_wall and rng.randf() < 0.45:
				continue
			var n := flat(ball.position - q.position)
			if n.length() < 0.05:
				n = -flat(ball.vel)
			n = n.normalized()
			var v := ball.vel
			ball.vel = (v - n * (1.6 * minf(v.dot(n), 0.0)) - Vector3(v.x, 0, v.z) * 0.35) * 0.5 + Vector3(0, rng.randf_range(0.8, 4.0), 0)
			if ball.vel.dot(v) > 0.6 * v.length_squared():
				ball.vel = -v * 0.25 + Vector3(rng.randf_range(-3, 3), 2.5, rng.randf_range(-3, 3))
			ball.position = Vector3(q.position.x, ball.position.y, q.position.z) + n * 0.45
			last_touch = q
			shot_live = false
			keeper_plan.clear()
			sfx.play("soft", -3)
			hud.banner("BARAJDA KALDI!" if in_wall else "BLOK!", 0.9)
			commentary("Top barajdan döndü!" if in_wall else "Savunma şutu blokladı!")
			return

# ---------------------------------------------------------------- çalım
## 3.27 (sahip 2026-12-19: "R2'ye bastığı zaman değişik hareketler yapsın, topu kaptırmasın"): çeşitli çalımlar.
## ang: gidiş yönünün öne göre açısı, spd: hız çarpanı, dur: yönün korunduğu süre, st: YZ'nin bu çalım için gereken yıldızı.
## 3.31: her çalım iki evreli: aldatma (go'ya kadar; hız ×pre) ve çıkış (yön ang, hız ×spd). Topun yolu `_skill_ball`,
## ayakların topa değmesi PlayerModel'de (ters kinematik). st: YZ'nin yapması için gereken yıldız.
const SKILL_MOVES := [
	{"n": "feint", "ang": 0.62, "pre": 0.72, "go": 0.42, "spd": 1.12, "dur": 0.5, "st": 1, "txt": ["Vücut çalımıyla geçti!", "Omuz attı, rakibini boşa düşürdü!"]},
	{"n": "stepover", "ang": 0.66, "pre": 0.72, "go": 0.55, "spd": 1.1, "dur": 0.6, "st": 2, "txt": ["Makas!", "Makasla rakibini salladı!"]},
	{"n": "double", "ang": 0.74, "pre": 0.62, "go": 0.68, "spd": 1.14, "dur": 0.86, "st": 4, "txt": ["Çift makas!", "Çift makasla rakibini dondurdu!"]},
	{"n": "ballroll", "ang": 1.3, "pre": 0.55, "go": 0.12, "spd": 0.7, "dur": 0.52, "st": 2, "txt": ["Tabanla yana çekti!", "Taban çekişle kurtuldu!"]},
	{"n": "skill", "ang": 0.8, "pre": 0.75, "go": 0.35, "spd": 1.08, "dur": 0.46, "st": 1, "txt": ["Ayaktan ayağa aldı, geçti!", "Müthiş bir çalım!"]},
	{"n": "roulette", "ang": 0.62, "pre": 0.5, "go": 0.5, "spd": 0.95, "dur": 0.78, "st": 3, "txt": ["Marsilya dönüşü!", "Topun etrafında döndü, rakip boşta!"]},
	{"n": "elastico", "ang": 0.72, "pre": 0.74, "go": 0.48, "spd": 1.16, "dur": 0.52, "st": 4, "txt": ["Elastiko!", "Elastikoyla rakibini yere oturttu!"]},
]

## Çalım sırasında topun oyuncuya göre yeri (x: çalımın gittiği yan +, y: yükseklik, z: ileri; metre). k: 0..1
func _skill_ball(n: String, k: float) -> Vector3:
	match n:
		"feint":
			var o := smoothstep(0.42, 0.85, k)
			return Vector3(-0.05 * sin(clampf(k / 0.42, 0.0, 1.0) * PI) + 0.42 * o, 0.0, 0.44 + 0.1 * o)
		"stepover":
			var o := smoothstep(0.55, 0.95, k)
			return Vector3(0.4 * o, 0.0, 0.46 + 0.1 * o)
		"double":
			var o := smoothstep(0.7, 0.98, k)
			return Vector3(0.44 * o, 0.0, 0.48 + 0.1 * o)
		"ballroll":
			return Vector3(lerpf(-0.16, 0.5, smoothstep(0.05, 0.72, k)), 0.0, 0.34)
		"skill":
			# iki ayak arası: bir ayağın içinden öbürünün içine, oradan ileri
			var o := smoothstep(0.05, 0.42, k)
			return Vector3(lerpf(-0.22, 0.3, o), 0.0, 0.32 + 0.3 * smoothstep(0.5, 0.95, k))
		"roulette":
			# tabanla geri çekilir, gövde üstünden dönerken öbür tabanla yana-ileri çıkarılır
			var bk := smoothstep(0.05, 0.36, k)
			var o := smoothstep(0.52, 0.95, k)
			return Vector3(0.34 * o, 0.0, 0.46 - 0.4 * bk * (1.0 - o) + 0.1 * o)
		"elastico":
			# ayağın dışıyla dışarı, aynı ayağın içiyle hemen içeri
			var ot := smoothstep(0.05, 0.4, k)
			var inn := smoothstep(0.44, 0.78, k)
			return Vector3(-0.3 * ot + 0.72 * inn, 0.0, 0.44 + 0.08 * inn)
		"rainbow":
			var u := clampf((k - 0.3) / 0.62, 0.0, 1.0)
			return Vector3(0.0, 0.1 * smoothstep(0.2, 0.3, k) + 2.4 * 4.0 * u * (1.0 - u) * (0.86 + 0.14 * u), -0.16 * smoothstep(0.0, 0.25, k) + 0.3 * (1.0 - smoothstep(0.0, 0.2, k)) + 1.1 * u)
		"drag":
			return Vector3(0.05, 0.0, lerpf(0.46, -0.42, smoothstep(0.08, 0.62, k)))
		"cruyff":
			# içe kesme: ayağın içiyle topu destek bacağının arkasından geçirir
			var o := smoothstep(0.28, 0.75, k)
			return Vector3(-0.1 + 0.5 * o * (1.0 - 0.4 * o), 0.0, lerpf(0.48, -0.3, o))
	return Vector3(0, 0, 0.45)

func _nearest_opp(p: Footballer) -> Footballer:
	var best: Footballer = null
	var bd := INF
	for o in teams[1 - p.team]:
		if o.role == "GK" or o.sent_off:
			continue
		var d := dist2d(o.position, p.position)
		if d < bd:
			bd = d
			best = o
	return best

func _skill_move(p: Footballer, stick: Vector3, forced_side: float = 0.0) -> void:
	var fwd := p.forward()
	var human := _human_side(p.team)
	var opp := _nearest_opp(p)
	var od := dist2d(opp.position, p.position) if opp != null else INF
	var back := forced_side == 0.0 and stick.length() > 0.4 and stick.normalized().dot(fwd) < -0.5
	var mv: Dictionary = {}
	var side := -1.0
	if back:
		mv = [{"n": "drag", "dur": 0.52, "go": 0.5, "txt": ["Topu geri çekti!", "Geri çekip döndü!"]}, {"n": "cruyff", "dur": 0.56, "go": 0.5, "txt": ["Bacağının arkasından geçirip döndü!", "İçe kesti, rakibi ters köşede!"]}][0 if p.last_skill != "drag" else 1]
	else:
		# Yön: analog yana itilmişse o yana; değilse rakibin olmadığı yana
		if stick.length() > 0.3 and absf(fwd.cross(stick.normalized()).y) > 0.2:
			side = 1.0 if fwd.cross(stick).y > 0.0 else -1.0
		elif opp != null and od < 5.0:
			side = -1.0 if fwd.cross(flat(opp.position - p.position)).y > 0.0 else 1.0
		elif rng.randf() < 0.5:
			side = 1.0
		# Çalım seçimi: insan hepsini yapar (art arda aynısı gelmez); YZ yıldızına göre
		var pool := []
		for m in SKILL_MOVES:
			if m.n != p.last_skill and (human or int(m.st) <= p.skill_stars):
				pool.append(m)
		if pool.is_empty():
			pool = [SKILL_MOVES[0]]
		# rakip önde ve çok yakınsa dönüşlü/yana çekişli çalımlar daha olası
		if opp != null and od < 2.2 and flat(opp.position - p.position).normalized().dot(fwd) > 0.3 and rng.randf() < 0.45:
			var close := pool.filter(func(m): return m.n in ["roulette", "ballroll", "skill", "elastico"])
			if not close.is_empty():
				pool = close
		mv = pool[rng.randi() % pool.size()]
	# hızla giderken önündeki rakibin üstünden aşırtma (gökkuşağı): seyrek ve gösterişli
	if not back and opp != null and od > 1.6 and od < 3.6 and flat(p.vel).length() > 5.5 and p.last_skill != "rainbow" \
			and (p.skill_stars >= (3 if human else 5)) and flat(opp.position - p.position).normalized().dot(fwd) > 0.86 and rng.randf() < (0.05 if human else 0.02):
		mv = {"n": "rainbow", "ang": 0.0, "pre": 0.9, "go": 0.3, "spd": 1.05, "dur": 0.95, "txt": ["Rakibinin üstünden aşırdı!", "Gökkuşağı! İnanılmaz bir hareket!"]}
	if forced_side != 0.0:
		side = forced_side
		mv = SKILL_MOVES[3] if forced_side > 0.0 else SKILL_MOVES[1]
		if GS.pad_audit_enabled: print("DERBI_PAD_EXEC feint " + ("left_ballroll" if forced_side > 0.0 else "right_stepover"))
	p.last_skill = mv.n
	p.skill_f = fwd
	p.skill_side = side
	p.skill_go = float(mv.get("go", 0.3))
	if back:
		# geri çekme / içe kesme: top tabanla (ya da destek bacağının arkasından) geriye, oyuncu topun üstünden döner
		var turn := 1.0 if fwd.cross(stick).y >= 0.0 else -1.0
		p.skill_side = turn
		p.play(mv.n, turn)
		p.skill_pre = fwd * minf(flat(p.vel).length() * 0.3, 1.6)
		p.skill_v = stick.normalized() * 4.4
		p.skill_cd = (0.1 if human else 0.5) + float(mv.dur)
	else:
		var dirv := fwd.rotated(Vector3.UP, side * float(mv.ang))
		var v0 := flat(p.vel).length()
		var sp := minf(maxf(v0, 4.8) * float(mv.spd), max_speed(p, true) * 1.08)
		if mv.n == "ballroll":
			sp = clampf(sp, 2.8, 4.0)
		p.skill_pre = fwd * clampf(v0 * float(mv.pre), 1.0, 5.5)
		p.skill_v = dirv * sp
		p.play(mv.n, side)
		# insan basılı tutarsa çalımlar zincirlenir (bekleme kısa); YZ aralıklı yapar
		p.skill_cd = (0.06 if human else 0.8) + float(mv.dur)
	p.skill_dur = float(mv.dur)
	p.skill_len = float(mv.dur)
	p.evade_t = float(mv.dur) + (0.22 if human else 0.05)
	drib_force = true
	sfx.play("soft", -11.0, rng.randf_range(1.05, 1.25))
	var q := p.stat("dribbling") + p.skill_stars * 0.04
	var beat := false
	for o in teams[1 - p.team]:
		if o.role == "GK":
			continue
		if dist2d(o.position, p.position) < 3.2 and rng.randf() < 0.25 + q * 0.5 - o.stat("defending") * 0.3 + (0.22 if human else 0.0):
			o.stun = maxf(o.stun, 0.5)
			o.vel *= 0.3
			beat = true
	if human or beat or od < 4.0:
		var txt: Array = mv.txt
		commentary(txt[rng.randi() % txt.size()] if beat or back else txt[0])

func _gain(p: Footballer) -> void:
	var previous := _seat_enter(p.team) if local_two else human_team
	_gain_seat(p)
	_seat_leave(previous)

func _gain_seat(p: Footballer) -> void:
	_clear_preview()
	keeper_plan.clear()
	if offside_flag != null and p == offside_flag:
		var pos := p.position
		offside_flag = null
		hud.banner("OFSAYT", 1.3)
		sfx.play("whistle", -6)
		commentary("Yan hakem bayrağı kaldırdı: ofsayt.")
		_begin_restart("free_kick", 1 - p.team, pos)
		return
	offside_flag = null
	if holder != null and holder.team != p.team:
		holder.stun = maxf(holder.stun, 0.3)
	if last_touch != null and last_touch != p and last_touch.team == p.team and is_instance_valid(last_touch):
		if pass_target == p:
			last_touch.ms.pas_ok += 1
			stats.completed[p.team] += 1
			if _human_side(p.team):
				commentary("İyi pas!", false, p, "İyi pas!")
		p.assist_from = last_touch
		p.assist_t = game_time
	elif last_touch != null and last_touch.team != p.team:
		p.assist_from = null
	if p.role != "GK" or not _in_own_box(p, ball.position):
		p.kontrol_et(ball.position, ball.vel.length())
	if last_touch and last_touch.team != p.team:
		for mate in teams[last_touch.team]:
			mate.run_t = 0.0
			mate.wants_ball = false
	p.run_t = 0.0
	# Önceki topla oynama süresinden kalmış karar beklemesini yeni hücuma taşıma.
	if not _human_side(p.team):
		p.think_t = clampf(float(diff.react) * (0.78 - 0.48 * p.stat("passing")), 0.07, 0.24)
	holder = p
	drib_owner = null   # yeni sahiplik: ilk kontrol baştan yapılır, eski sürüşün hızı kalmaz
	last_touch = p
	pass_target = null
	shot_live = false
	if ball.position.y > Ball.R + 0.04 and not (p.role == "GK" and _in_own_box(p, ball.position)):
		# havadan gelen top ayağa/göğse alınınca yere düşer, küçük sekmelerle söner (eskiden bir karede yere atlıyordu)
		ball.indir(ball.position.y - Ball.R, minf(ball.vel.y * 0.4, -1.4 * (ball.position.y - Ball.R)))
		ball.position.y = Ball.R
	if _human_side(p.team):
		_set_controlled(p)
		if buffered != "" and buffered_t > 0.0 and p.role != "GK" and buffered_player == p:
			var act := buffered
			var input_dir := buffered_dir if buffered_dir.length() > 0.3 else _stick()
			charge = clampf(buffered_power, 0.14, 1.2)
			_reset_buffer()
			if act == "special_finish":
				if not _special_finish(p): return
			elif act == "shoot":
				_shoot(p, maxf(0.52, charge), input_dir, _pressed("finesse"), 1.0)
			elif act == "lob" and absf(p.position.z) > 18.0 and rel_x(p.team, p.position.x) > 25.0:
				_cross(p, input_dir)
			else:
				_human_pass(act, input_dir)
			commentary("Tek dokunuş!", false, p, "Tek dokunuş!")
			return
	if p.role == "GK" and _in_own_box(p, ball.position):
		keeper_hold = 1.6

func _in_own_box(p: Footballer, pos: Vector3) -> bool:
	var g := own_goal(p.team)
	return absf(pos.x - g.x) < 16.5 and absf(pos.z) < 20.16

func _nearest_opp_dist(p: Footballer) -> float:
	var best := INF
	for o in teams[1 - p.team]:
		best = minf(best, dist2d(o.position, p.position))
	return best

# ---------------------------------------------------------------- yapay zekâ
func _interceptor(team: int) -> Footballer:
	var best: Footballer = null
	var bt := INF
	var path := _ball_path()
	for p in teams[team]:
		if p.role == "GK" and not _in_own_box(p, ball.position):
			continue
		var sp := max_speed(p, true)
		for k in range(0, 16):
			var t := k * 0.15
			var bp := path[mini(k * 3, path.size() - 1)]
			if bp.y > 2.4:
				continue
			var need := maxf(0.0, dist2d(p.position, bp) - 0.6) / sp + 0.15
			if need <= t or k == 15:
				var total := maxf(need, t)
				if total < bt:
					bt = total
					best = p
				break
	return best

# Pas kanalı ve derin koşu takibi. Baskıcı + kademeyi ayır, her koşuya en çok
# bir savunmacı ver. Önce kaleye yakın ve iç koridordaki tehlikeyi kapat.
var marking := {}
var mark_due := 0.0
var mark_carrier: Footballer
var mark_press: Footballer
var mark_cover: Footballer

func _assign_marks(h: Footballer, presser: Footballer, cover: Footballer, delta: float) -> void:
	mark_due -= delta
	if mark_carrier == h and mark_press == presser and mark_cover == cover and mark_due > 0.0: return
	mark_due = 0.18
	mark_carrier = h
	mark_press = presser
	mark_cover = cover
	var old := marking
	marking = {}
	var g := opp_goal(h.team)
	var threats: Array[Footballer] = []
	for q in teams[h.team]:
		if q == h or q.role == "GK" or q.sent_off: continue
		if dist2d(q.position, g) < 39.0: threats.append(q)
	threats.sort_custom(func(a, b): return a.position.distance_squared_to(g) < b.position.distance_squared_to(g))
	for q in threats:
		var dest := q.position + flat(q.vel) * 0.34
		var guard: Footballer
		var cost := 15.0
		for p in teams[1 - h.team]:
			if p == presser or p == cover or is_human(p) or p.role == "GK" or p.sent_off or p.busy() or marking.has(p): continue
			var v := dist2d(p.position, dest)
			if old.get(p) == q: v -= 2.25
			if p.role == "FWD": v += 3.0
			if v < cost:
				guard = p
				cost = v
		if guard != null: marking[guard] = q

func _mark_point(p: Footballer, q: Footballer, zone: Vector3) -> Vector3:
	var g := own_goal(p.team)
	var danger := 1.0 - smoothstep(9.0, 36.0, dist2d(q.position, g))
	var run := flat(q.vel) * (0.18 + p.stat("defending") * 0.18)
	var shoulder := flat(g - q.position).normalized() * lerpf(2.2, 1.1, danger)
	var to_mark := q.position + run + shoulder
	# Markajcı pası da görebilsin. Uzakta ise hattı tümüyle bozma.
	to_mark += flat(holder.position - q.position).normalized() * 0.55
	return _clamp_pitch(zone.lerp(to_mark, lerpf(0.46, 0.88, danger)), 0.85)

func _screen_lane(cover: Footballer, carrier: Footballer) -> Vector3:
	var best := Vector3.INF
	var cost := INF
	var g := own_goal(cover.team)
	for runner in teams[carrier.team]:
		if runner == carrier or runner.role == "GK" or runner.busy(): continue
		var receive: Vector3 = runner.position + flat(runner.vel) * 0.42
		var lane := flat(receive - carrier.position)
		if lane.length_squared() < 16.0 or lane.length_squared() > 576.0: continue
		if lane.x * dir_of(carrier.team) < -2.0: continue
		var intercept := carrier.position + lane.limit_length(4.7) * 0.86
		var reach := dist2d(cover.position, intercept)
		if reach > 9.0: continue
		var risk := dist2d(receive, g) + reach * 1.7 + absf(receive.z) * 0.18
		if runner.run_t > 0.0: risk -= 4.0
		if risk < cost:
			cost = risk
			best = intercept
	return best

var cross_marker: Footballer = null
var cross_claim := false
func _ai_update(delta: float) -> void:
	var chasers := [null, null]
	var pressers := [null, null]
	var covers := [null, null]
	var chasers2 := [null, null]
	var recv_ok := false
	var supp: Array = []
	cross_marker = null
	if holder == null:
		chasers[0] = _interceptor(0)
		chasers[1] = _interceptor(1)
		# Pas yolda: alıcı topa yetişebiliyorsa topa o gider (takım arkadaşı araya girip pası kesmez)
		if pass_target != null and is_instance_valid(pass_target) and last_touch != null and last_touch.team == pass_target.team:
			recv_ok = is_human(pass_target) or _receive_point(pass_target).need != INF
			if recv_ok:
				chasers[pass_target.team] = pass_target
		# 3.22: ortada savunma, ortanın hedefindeki hücumcuyu topun ineceği yere kadar takip eder (hava topu mücadelesi)
		if pass_kind == "cross" and pass_target != null and is_instance_valid(pass_target) and last_touch != null and last_touch.team == pass_target.team:
			var dtm := 1 - pass_target.team
			var bm := INF
			for q in teams[dtm]:
				if q.role == "GK" or is_human(q) or q == chasers[dtm] or q.busy():
					continue
				var dm: float = dist2d(q.position, pass_target.position) + dist2d(q.position, pass_pt) * 0.5
				if dm < bm:
					bm = dm
					cross_marker = q
		for tm in 2:
			var bd2 := INF
			for q in teams[tm]:
				if q == chasers[tm] or q.role == "GK" or is_human(q) or q == cross_marker:
					continue
				var dq: float = dist2d(q.position, ball.position)
				if dq < bd2:
					bd2 = dq
					chasers2[tm] = q
	else:
		var def := 1 - holder.team
		var near := INF
		var next := INF
		for q in teams[def]:
			if q.role == "GK" or q.busy(): continue
			var dist: float = q.position.distance_squared_to(holder.position)
			if dist < near:
				covers[def] = pressers[def]
				next = near
				pressers[def] = q
				near = dist
			elif dist < next:
				covers[def] = q
				next = dist
		_assign_marks(holder, pressers[def], covers[def], delta)
		supp = _support_ranks(holder)
		_box_slots(holder)
	for side in ([0, 1] if local_two else [human_team]):
		if side < 0:
			continue
		var previous := _seat_enter(side)
		if holder == null and chasers[side] != null and controlled != chasers[side]:
			if last_touch == null or last_touch.team != side or pass_target == null:
				_auto_switch()
		elif holder != null and holder.team != side:
			_auto_switch()
		_seat_leave(previous)
	# Sıra her karede tersine döner: aynı karedeki ikili mücadelede hep aynı takım önce davranmasın.
	var order: Array = players
	if Engine.get_physics_frames() % 2 == 1:
		order = players.duplicate()
		order.reverse()
	for p in order:
		p.wants_ball = false
		if is_human(p) and not (p.role == "GK" and (shot_live or p.anim == "dive")):
			p.gk_tgt = 0.0
			continue
		if p.role == "GK" and p.anim == "dive":
			_keeper_ai(p, delta)
			continue
		if p.busy():
			p.vel = p.vel.move_toward(Vector3.ZERO, 10.0 * delta) if p.anim != "slide" else p.vel.move_toward(Vector3.ZERO, 11.0 * delta)
			continue
		if p.role == "GK":
			_keeper_ai(p, delta)
			continue
		if p == holder:
			_carrier_ai(p, delta)
			continue
		# İkili mücadele: top sürene çok yakın (önünde/yanında) her savunmacı omuz omuza girer ya da ayağını uzatır
		if holder != null and holder.team != p.team and p.tackle_cd <= 0.0 and holder.role != "GK":
			if dist2d(p.position, holder.position) < 1.25 and rng.randf() < delta * (1.1 if _human_side(holder.team) else 2.4):
				_try_tackle(p, false)
				if p.busy():
					continue
		var target := formation_pos(p)
		var sprint := false
		if holder == null and pass_target and p.team == pass_target.team and p != pass_target and p.run_t > 0.0 and not shot_live:
			# Verkaççı pas yoldayken de devam eder. Eski kod pasöre kendi pasını kovalatıyordu.
			p.run_t = maxf(0.0, p.run_t - delta)
			target = _timed_run(p, p.run_goal, second_last_defender_x(1-p.team))
			sprint = dist2d(p.position, target) > 3.5
		elif holder == null and p == chasers[p.team] and not (recv_ok and pass_target == p):
			var t := clampf(dist2d(p.position, ball.position) / max_speed(p, true), 0.0, 2.0)
			target = ball.predict(t)
			sprint = true
		elif holder == null and pass_target == p:
			target = ball.predict(0.5)
			sprint = true
			if recv_ok and _receiver_move(p, delta):
				p.stance = PlayerModel.ST_NONE
				continue
		elif holder == null and p == cross_marker:
			target = pass_pt.lerp(own_goal(p.team), 0.05) + flat(pass_target.vel) * 0.15
			sprint = true
		elif holder == null and p == chasers2[p.team] and not (pass_target and p.team == pass_target.team and recv_ok):
			# İkinci adam: sahipsiz topa destek için yaklaşır (sekenleri toplar)
			var t2 := clampf(dist2d(p.position, ball.position) / max_speed(p, true), 0.0, 2.0)
			target = target.lerp(ball.predict(t2), 0.65)
			sprint = dist2d(p.position, target) > 2.5
		elif holder != null and holder.team != p.team:
			if p == pressers[p.team] or p == _seat_value(p.team, "second_press"):
				var g := own_goal(p.team)
				var hd := dist2d(p.position, holder.position)
				var kale := flat(g - holder.position).normalized()
				sprint = hd > 4.5 - 1.6 * tac(p.team, "baski")
				# 3.36: önce kale tarafında 1.7 m'de karşılar, sonra topun yanından girer; koşan rakibe omuz verip yanında koşar.
				# Eskiden doğrudan top sahibinin gövdesine yürüyor, iki oyuncu iç içe kalıyordu.
				if p.saril_t < -0.55 and hd < 2.6 and rng.randf() < delta * 2.6:
					p.saril_t = rng.randf_range(0.7, 1.2)
				var hv := flat(holder.vel)
				if p.saril_t > 0.0 and hd < 3.0:
					var ileri := hv.normalized() if hv.length() > 1.5 else holder.forward()
					var yan := ileri.cross(Vector3.UP)
					yan *= 1.0 if flat(p.position - holder.position).dot(yan) >= 0.0 else -1.0
					target = holder.position + yan * 0.76 + ileri * 0.22 + hv * 0.24
					sprint = hv.length() > 5.0
				else:
					target = holder.position + hv * 0.35 + kale * 1.7
				if dist2d(p.position, holder.position) < 2.0 and p.tackle_cd <= 0.0 and rng.randf() < delta / float(diff.react if not _human_side(p.team) else 0.4) * (0.3 if _human_side(holder.team) else 0.55):
					if rng.randf() < 0.08 and not _in_own_box(p, holder.position):
						p.facing = atan2(holder.position.x - p.position.x, holder.position.z - p.position.z)
						_try_tackle(p, true)
					else:
						_try_tackle(p, false)
			elif p == covers[p.team]:
				var g2 := own_goal(p.team)
				target = holder.position.lerp(g2, clampf(0.25 - 0.14 * tac(p.team, "baski"), 0.1, 0.38))
				# İkinci savunmacı koşanı görür ve pas açısına girer. İlk adamla aynı noktaya basmaz.
				var screen := _screen_lane(p, holder)
				if screen != Vector3.INF:
					target = target.lerp(screen, 0.62)
					sprint = dist2d(p.position, target) > 4.8
				if styles[p.team] == "press" and rel_x(p.team, holder.position.x) < 25.0:
					target = holder.position.lerp(g2, 0.08)
					sprint = dist2d(p.position, holder.position) > 6.0
			else:
				var mark: Footballer = marking.get(p)
				if mark and mark != holder and not mark.sent_off:
					target = _mark_point(p, mark, target)
				# Topa yakın olanlar alanı daraltır (pas yollarını kapatır)
				var db := dist2d(p.position, holder.position)
				if db < 16.0:
					target = target.lerp(holder.position.lerp(own_goal(p.team), 0.3), 0.3 * (1.0 - db / 16.0))
				sprint = dist2d(p.position, target) > (5.5 if mark and mark.run_t > 0.0 else 10.0)
		elif holder != null and holder.team == p.team:
			target = _support_run(p, target, supp.find(p), delta)
			sprint = p.run_t > 0.0 or dist2d(p.position, target) > 5.0
		if _human_side(p.team) and _seat_value(p.team, "second_press") == p and (holder == null or holder.team == p.team):
			_seat_set(p.team, "second_press", null)
		var jk: bool = holder != null and holder.team != p.team and not sprint and dist2d(p.position, holder.position) < 2.6 and (p == pressers[p.team] or p == covers[p.team])
		p.stance = PlayerModel.ST_JOCKEY if jk else (PlayerModel.ST_HOLD if wall.has(p) else PlayerModel.ST_NONE)
		_move_to(p, target, sprint, delta)
		if jk:
			p.turn_toward(flat(holder.position - p.position), 9.0, delta)

	# Pas isteyen takım arkadaşları: top insandayken başlarında işaret
	if human_team >= 0:
		for side in ([0, 1] if local_two else [human_team]):
			var c := seat_player(side)
			var show := holder != null and holder == c and state == "play"
			for q in teams[side]:
				q.set_call(cam_mode != 0 and show and q.wants_ball and q != c)

func _nearest_attacker(p: Footballer) -> Footballer:
	var best: Footballer = null
	var bd := 14.0
	for o in teams[1 - p.team]:
		if o.role == "GK":
			continue
		var dd: float = dist2d(o.position, p.position)
		if dd < bd:
			bd = dd
			best = o
	return best

## Top sahibine en yakın iki saha oyuncusu: kısa pas / duvar pası istasyonu olurlar.
func _support_ranks(h: Footballer) -> Array:
	var arr: Array = []
	for q in teams[h.team]:
		if q != h and q.role != "GK" and q.run_t <= 0.0:
			arr.append(q)
	arr.sort_custom(func(a, b): return dist2d(a.position, h.position) < dist2d(b.position, h.position))
	return arr.slice(0, 2)

var _box := {}
## Kanattan orta pozisyonu: ceza sahasına zamanlamalı koşu noktaları (ön direk, penaltı noktası, arka direk, ceza yayı).
func _box_slots(h: Footballer) -> void:
	_box.clear()
	var bx := rel_x(h.team, h.position.x)
	if bx < 22.0 or absf(h.position.z) < 13.0:
		return
	var d := dir_of(h.team)
	var g := opp_goal(h.team)
	var sz := signf(h.position.z)
	var late := bx > 34.0          # top çizgiye yaklaştı: koşucular ceza sahasına girer
	var depth := 0.0 if late else 5.0
	var spots := [Vector3(g.x - d * (5.5 + depth), 0, sz * 2.5), Vector3(g.x - d * (7.0 + depth), 0, -sz * 4.0),
		Vector3(g.x - d * (11.0 + depth), 0, 0.0), Vector3(g.x - d * 17.5, 0, -sz * 6.0)]
	var cands: Array = []
	for q in teams[h.team]:
		if q != h and (q.role == "FWD" or (q.role == "MID" and q.slot.x > -22.0)):
			cands.append(q)
	for spot in spots:
		var best: Footballer = null
		var bd := INF
		for q in cands:
			if _box.has(q):
				continue
			var dd: float = dist2d(q.position, spot)
			if dd < bd:
				bd = dd
				best = q
		if best:
			_box[best] = spot

## Topsuz oyuncu: savunma arkasına koşu, kanat genişliği, pas istasyonu, ceza sahası koşuları, boş alan arayışı.
## Ofsayt çizgisi gözetilir; oyuncular birbirinin koşu yolunu kapatmaz (ayrışma), dizilişin iskeleti korunur.
func _support_run(p: Footballer, base: Vector3, rank: int, delta: float) -> Vector3:
	var d := dir_of(p.team)
	var bx := rel_x(p.team, holder.position.x)
	var line := second_last_defender_x(1 - p.team)
	var lim := maxf(0.0, maxf(line - 0.8, bx))
	var prx := rel_x(p.team, p.position.x)
	# Rol değişince eski mutlak konumu dizilişe eklenecek bir fark gibi kullanma.
	if p.space_rank != rank or p.space_owner != holder:
		p.space_t = 0.0
		p.space_rank = rank
		p.space_owner = holder
	p.run_cd -= delta
	# 1) Savunma arkasına koşu sürüyor
	if p.run_t > 0.0:
		p.run_t -= delta
		if p.run_t <= 0.0 or prx > rel_x(p.team, p.run_goal.x) - 1.5:
			p.run_t = 0.0
			p.run_cd = rng.randf_range(3.5, 6.0)
		else:
			p.wants_ball = prx <= maxf(line, bx) + 0.25
			return _timed_run(p, p.run_goal, line)
	# 2) Orta pozisyonu: ceza sahasına koşu
	if _box.has(p):
		var spot: Vector3 = _box[p]
		spot = _timed_run(p, spot, line)
		p.wants_ball = dist2d(p.position, spot) < 3.0 and prx <= maxf(line,bx) + 0.25
		return spot
	var t := base
	var wide := absf(p.slot.y) >= 17.0 and p.role != "DEF"
	# 3) Koşu başlat (3.36: karşılayan rakip artık 1.7 m'de durduğu için sınır 1.2 m; kanat koşusu daha sık): top sahibi rahat ve ileri bakabiliyor, oyuncu çizgide (ofsaytta değil), arkada alan var
	if p.run_cd <= 0.0 and p.role != "DEF" and (p.role == "FWD" or wide or p.slot.x > -12.0):
		var room := line < 42.0 and line > bx + 4.0
		var ready := prx <= line + 0.2 and prx > line - (18.0 if p.role == "FWD" else 10.0)
		var calm := _nearest_opp_dist(holder) > 1.2 and  holder.role != "GK" and bx > -25.0
		var att_k := tac(p.team, "katilim")
		var rate := (1.4 if p.role == "FWD" else (0.6 if wide else 0.35)) * (1.4 if styles[p.team] == "counter" else 1.0) * (1.0 + 0.6 * att_k)
		if room and ready and calm and _runners(p.team) < 3 and rng.randf() < rate * delta:
			p.run_t = rng.randf_range(2.0, 2.8)
			var gx := minf(line + rng.randf_range(9.0, 15.0), 45.0)
			var gz: float
			if wide:
				gz = p.position.z * 0.6                                # kanattan içeri çapraz koşu
			else:
				var side := -signf(p.position.z) if absf(p.position.z) > 4.0 else (1.0 if rng.randf() < 0.5 else -1.0)
				gz = p.position.z + side * rng.randf_range(2.0, 8.0)   # çapraz / yan koşu
			p.run_goal = _clamp_pitch(Vector3(gx * d, 0, gz), 3.0)
			p.wants_ball = true
			return _timed_run(p, p.run_goal, line)
	# 4) Kanat oyuncusu çizgiye açılır (top kendi kanadında ve yakınsa içeri pas seçeneği olur)
	if wide:
		var sz := signf(p.slot.y * d) if p.slot.y != 0.0 else 1.0
		var near_wing := signf(holder.position.z) == sz and absf(holder.position.z) > 12.0 and dist2d(holder.position, p.position) < 22.0
		t.z = sz * (HZ - (9.0 if near_wing else 3.5))
		t.x = clampf(bx + (6.0 if p.role == "FWD" else 3.0), -30.0, 46.0) * d
	# Forvet son savunmacının omzunda bekler (topun en çok 25 m önünde): koşuya hazır, ofsayta düşmeden
	if p.role == "FWD" and not wide and rank < 0:
		t.x = maxf(rel_x(p.team, t.x), minf(lim - 1.5, bx + 25.0)) * d
	# 5) Pas istasyonu: en yakın iki oyuncu açık pas yolunda, uygun mesafede (biri duvar pası için yakın)
	if rank >= 0:
		p.space_t -= delta
		if p.space_t <= 0.0 or p.space_pt == Vector3.ZERO:
			p.space_t = rng.randf_range(0.35, 0.5)
			p.space_pt = _find_station(p, rank, lim)
		t = p.space_pt
	elif p.role != "DEF":
		# 6) Diğerleri: dizilişteki yerine yakın en boş alan (birkaç adayda periyodik arama)
		p.space_t -= delta
		if p.space_t <= 0.0:
			p.space_t = rng.randf_range(0.5, 0.8)
			p.space_pt = _find_space(p, t, lim) - t
		t += p.space_pt
	# Ofsayt: koşu dışında çizginin gerisinde kal
	if rel_x(p.team, t.x) > lim:
		t.x = lim * d
	# Kendini pas için aç: dibindeki rakipten uzaklaş
	var o := _nearest_attacker(p)
	if o and dist2d(o.position, p.position) < 3.5:
		t += flat(p.position - o.position).normalized() * 2.5
	t = _clamp_pitch(t, 1.5)
	t.x = d * minf(t.x * d, lim)
	var ln := _lane_safety(holder.position, p.position, 1 - p.team)
	var dh := dist2d(p.position, holder.position)
	p.wants_ball = p.wants_ball or (ln > 2.2 and dh > 6.0 and dh < 28.0 and _space_at(p.position, 1 - p.team) > 3.5 and rank >= 0)
	return t

func _runners(team: int) -> int:
	var n := 0
	for q in teams[team]:
		if q.run_t > 0.0:
			n += 1
	return n

func _mate_crowd(p: Footballer, c: Vector3) -> float:
	## Takım arkadaşlarına yakınlık cezası (yığılma ve koşu yolu kapatma olmasın).
	var pen := 0.0
	for m in teams[p.team]:
		if m == p or m == holder:
			continue
		var dm: float = dist2d(m.position, c)
		if dm < 7.0:
			pen += (7.0 - dm) * 0.3
	return pen

func _find_station(p: Footballer, rank: int, lim: float) -> Vector3:
	var h := holder
	var d := dir_of(p.team)
	var r := 9.0 if rank == 0 else 14.0
	var best := p.position
	var bs := -INF
	var fpos := formation_pos(p)
	for deg in [-150.0, -110.0, -70.0, -40.0, -15.0, 15.0, 40.0, 70.0, 110.0, 150.0]:
		var dirv := Vector3(d, 0, 0).rotated(Vector3.UP, deg_to_rad(deg))
		var c := _clamp_pitch(h.position + dirv * r, 2.0)
		if rel_x(p.team, c.x) > lim:
			continue
		var sc := clampf(_lane_safety(h.position, c, 1 - p.team), 0.0, 4.0) * 0.6
		sc += clampf(_space_at(c, 1 - p.team), 0.0, 8.0) * 0.26
		if p.space_owner == h:
			sc += 0.22 * (1.0 - smoothstep(1.0, 5.0, dist2d(p.space_pt, c)))
		sc += clampf(rel_x(p.team, c.x - h.position.x), -10.0, 14.0) * (0.03 if rank == 0 else 0.06)
		sc -= _mate_crowd(p, c)
		sc -= dist2d(p.position, c) * 0.06
		sc -= dist2d(fpos, c) * 0.03
		# İkinci pas seçeneği ilk istasyonla aynı çizgiye yığılmasın.
		if rank == 1:
			for other in teams[p.team]:
				if other == p or other.space_owner != h or other.space_rank != 0: continue
				var angle := dirv.dot(flat(other.space_pt - h.position).normalized())
				sc -= smoothstep(0.52, 0.96, angle) * 2.6
				break
		if sc > bs:
			bs = sc
			best = c
	return best

func _find_space(p: Footballer, base: Vector3, lim: float) -> Vector3:
	var best := base
	var bs := -INF
	for off in [Vector3.ZERO, Vector3(0, 0, 5), Vector3(0, 0, -5), Vector3(4, 0, 0), Vector3(-4, 0, 0), Vector3(4, 0, 4), Vector3(4, 0, -4), Vector3(-4, 0, 4), Vector3(-4, 0, -4)]:
		var c := _clamp_pitch(base + off, 2.0)
		if rel_x(p.team, c.x) > lim and off != Vector3.ZERO:
			continue
		var sc := clampf(_lane_safety(holder.position, c, 1 - p.team), 0.0, 4.0) * 0.4
		sc += clampf(_space_at(c, 1 - p.team), 0.0, 8.0) * 0.19
		sc -= _mate_crowd(p, c)
		sc -= off.length() * 0.08
		if sc > bs:
			bs = sc
			best = c
	return best

func _carrier_ai(p: Footballer, delta: float) -> void:
	p.think_t -= delta
	var g := opp_goal(p.team)
	var d := dir_of(p.team)
	var dist_g := dist2d(p.position, g)
	var pressure := _nearest_opp_dist(p)
	var react: float = diff.react if not _human_side(p.team) else 0.3
	# Sürüş yönü: kaleye doğru, rakiplerden kaçınarak
	var want := flat(g - p.position).normalized()
	if rel_x(p.team, p.position.x) < 20.0:
		want = Vector3(d, 0, -p.position.z * 0.01).normalized()
	# 3.20: kanattaki top sürücü içeri kesmek yerine çoğunlukla çizgiye iner (orta için)
	var rx := rel_x(p.team, p.position.x)
	if absf(p.position.z) > 15.0 and rx > 10.0 and rx < 36.0 and p.role != "DEF" and p.role != "GK":
		var kw := 0.67 if styles[p.team] == "wing" else 0.28
		want = (want * (1.0 - kw) + Vector3(d, 0, signf(p.position.z) * 0.08).normalized() * kw).normalized()
	for o in teams[1 - p.team]:
		var to := flat(o.position - p.position)
		var L := to.length()
		if L < 7.0 and to.normalized().dot(want) > -0.2:
			var side := to.cross(Vector3.UP).normalized()
			if side.dot(want) < 0.0:
				side = -side
			want += side * (7.0 - L) * 0.18 - to.normalized() * (7.0 - L) * 0.06
	want = want.normalized()
	if absf(p.position.z) > HZ - 3.0:
		want.z -= signf(p.position.z) * 0.6
	if absf(p.position.x) > HX - 3.0:
		want.x -= signf(p.position.x) * 0.6
	var space := true
	for o in teams[1 - p.team]:
		var to2 := flat(o.position - p.position)
		if to2.length() < 6.0 and to2.normalized().dot(want) > 0.5:
			space = false
	var sprint := (space or pressure > 3.5) and p.stamina > 0.25
	if pressure < 2.4 and p.skill_cd <= 0.0 and _top_ayakta(p) and p.role != "GK" and rng.randf() < delta * (0.4 + p.skill_stars * 0.35):
		_skill_move(p, want.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)))
	_accel(p, want.normalized() * max_speed(p, sprint), delta, true)
	p.stamina = clampf(p.stamina + (-0.05 if sprint else 0.03) * delta, 0.0, 1.0)
	if p.think_t > 0.0 or state != "play" or not haz.is_empty():
		return
	p.think_t = react + rng.randf_range(0.0, 0.25)
	# Kendi ceza sahası önünde baskı altındaysa topu uzağa (çoğu zaman kenara) gönder
	if p.role != "GK" and rel_x(p.team, p.position.x) < -22.0 and pressure < 3.6 and rng.randf() < (0.7 if p.role == "DEF" else 0.35):
		_ai_clear(p)
		return
	# Çizgide son pas: geriden boş gelen orta sahayı ya da uzak direkteki koşucuyu bul.
	if rx > 31.0 and absf(p.position.z) > 9.0:
		var cutback := _cutback(p)
		if not cutback.is_empty():
			_pass_to(p, cutback.q, "pass_ball", 0.39, cutback.plan)
			return
	var angle_ok := absf(p.position.z) < 17.0 or dist_g < 15.0
	# 3.29: ceza sahası önünde (17-34 m) YZ önce içerideki daha iyi konumdaki arkadaşı arar (eskiden 18-30 m'den
	# hemen şut çekiyor, ceza sahasına pek girmiyordu; şutların yarısı uzaktandı)
	if dist_g > 17.0 and dist_g < 34.0 and rng.randf() < 0.6:
		var bp := _box_pass(p, dist_g)
		if not bp.is_empty():
			_pass_to(p, bp.q, "pass_ball", 0.4, bp.plan)
			return
	if dist_g < 36.0 and angle_ok:
		var shoot_p := 0.38 + (36.0 - dist_g) * 0.052      # 3.36: karşılayan savunmacı şutu azaltmıştı
		if dist_g > 24.0:
			shoot_p *= 0.55   # 3.19: YZ uzaktan daha seçici şut atar (önceden şutların yarısı 25 m+ idi)
		if _lane_safety(p.position, g, 1 - p.team) < 0.4:
			shoot_p *= 0.6
		# 3.29: önü boş ve baskı yoksa ceza sahası dışından şut yerine topu içeri sürer
		if dist_g > 17.0 and space and pressure > 3.0:
			shoot_p *= 0.4
		if rng.randf() < shoot_p:
			_ai_shoot(p, clampf(0.5 + dist_g * 0.022, 0.55, 0.98))
			return
	var sty: String = styles[p.team]
	if absf(p.position.z) > 17.0 and rel_x(p.team, p.position.x) > 30.0 and rng.randf() < (0.65 if sty == "wing" else 0.45):
		_cross(p, Vector3.ZERO)
		return
	var pass_chance := (0.055 if pressure > 4.5 else 0.19) + (0.44 if pressure < 2.2 else 0.0) + (0.08 if rx < -10.0 else 0.0) - (0.1 if dist_g < 32.0 else 0.0)
	if space and pressure > 2.8 and rx > -28.0:
		pass_chance *= 0.42
	pass_chance += {"possession": 0.1, "counter": 0.04}.get(sty, 0.0)
	var want_pass := rng.randf() < pass_chance
	if want_pass or _runner_ready(p):
		var aim := Vector3(d, 0, 0)
		# Savunma arkasına koşan (ofsaytta olmayan) takım arkadaşına ara pas
		var thr := _choose_pass(p, aim, "through_ball", false, 0.4, true)
		if not thr.is_empty() and float(thr.plan.risk) < 0.45 and rng.randf() < (0.85 if sty == "counter" else 0.65):
			_pass_to(p, thr.q, "through_ball", 0.4, thr.plan)
			return
		if not want_pass:
			return
		var pick := _choose_pass(p, aim, "pass_ball", false, 0.3)
		if pick.is_empty():
			return
		var need := 0.0 if pressure > 2.6 else -INF
		if pressure > 4.5 and dist_g < 32.0:
			need = 0.6
		if float(pick.score) < need:
			return
		var q: Footballer = pick.q
		var kind := "pass_ball"
		var plan: Dictionary = pick.plan
		if float(plan.risk) > 0.5 and dist2d(p.position, q.position) > 16.0:
			var lp := _plan_pass(p, q, "lob", 0.4)
			if float(lp.risk) < float(plan.risk):
				kind = "lob"
				plan = lp
		_pass_to(p, q, kind, 0.4, plan)

func _cutback(p: Footballer) -> Dictionary:
	var best := {}
	var score_best := -INF
	var g := opp_goal(p.team)
	for q in teams[p.team]:
		if q == p or q.busy() or q.role == "GK" or absf(q.position.z) > 10: continue
		var goal_gap := dist2d(q.position, g)
		if goal_gap > 18.5 or goal_gap < 3 or dist2d(q.position,p.position) < 4: continue
		if _check_offside(p, q) != null: continue
		var space := _space_at(q.position, 1-p.team)
		if space < 1.8: continue
		var plan := _plan_pass(p, q, "pass_ball", 0.39)
		if plan.risk >= 0.50 or absf(plan.point.z) > absf(p.position.z) - 3.0: continue
		var value: float = minf(5.5,space) - goal_gap*0.17 - float(plan.risk)*4.0 + q.stat("shooting")
		if value > score_best:
			score_best = value
			best = {"q":q, "plan":plan}
	return best

## 3.29: ceza sahasında, kaleye top sürücüden daha yakın, ofsaytta olmayan ve pas yolu güvenli arkadaş (yoksa boş).
func _box_pass(p: Footballer, dist_g: float) -> Dictionary:
	var g := opp_goal(p.team)
	var line := second_last_defender_x(1 - p.team)
	var brx := rel_x(p.team, ball.position.x)
	var best := {}
	var bs := -INF
	for q in teams[p.team]:
		if q == p or q.role == "GK" or q.busy():
			continue
		var dq := dist2d(q.position, g)
		if dq > 16.5 or dq > dist_g - 4.0 or absf(q.position.z - g.z) > 13.0:
			continue
		var qrx := rel_x(q.team, q.position.x)
		if qrx > brx and qrx > line + 0.3:
			continue
		var raw := dist2d(q.position, p.position)
		if raw < 4.0 or raw > 26.0:
			continue
		var plan := _plan_pass(p, q, "pass_ball", 0.4)
		if not plan.reach or float(plan.risk) > 0.42:
			continue
		var sc := -float(plan.risk) * 3.0 - dq * 0.12 + _lane_safety(q.position, g, 1 - p.team) * 1.5 + clampf(_space_at(q.position, 1 - p.team), 0.0, 6.0) * 0.15
		if sc > bs:
			bs = sc
			best = {"q": q, "plan": plan}
	return best

## Takım arkadaşı koşuya yeni çıktı ve hâlâ ofsayt çizgisinin gerisinde: pası geciktirmeden değerlendir.
func _runner_ready(p: Footballer) -> bool:
	for q in teams[p.team]:
		if q != p and q.run_t > 1.4 and q.wants_ball:
			return true
	return false

## 3.41. Kaleci ve kale çizgisinde aynı fizik yolunu kes. Yerden sekme, falso ve
## ıslak zeminin etkisi Ball.step ile aynı. Her şutta bir kez, direkte yeniden.
func _shot_track(k: Footballer) -> Dictionary:
	var d := -dir_of(k.team)
	var gx := own_goal(k.team).x
	var dt := 1.0 / maxf(60.0, float(Engine.physics_ticks_per_second))
	var path := ball.predict_path(2.1, dt)
	var meet := Vector3.INF
	var at := 0.0
	var goal := Vector3.INF
	for i in range(1, path.size()):
		var a := path[i - 1]
		var b := path[i]
		if (b.x - a.x) * d <= 0.00001: break
		if meet == Vector3.INF and (b.x - k.position.x) * d >= 0.0:
			var u := clampf((k.position.x - a.x) / (b.x - a.x), 0.0, 1.0)
			meet = a.lerp(b, u)
			at = (float(i - 1) + u) * dt
		if (b.x - gx) * d >= 0.0:
			goal = a.lerp(b, clampf((gx - a.x) / (b.x - a.x), 0.0, 1.0))
			break
	if meet == Vector3.INF: return {}
	return {"at": at, "meet": meet, "goal": goal,
		"on": goal != Vector3.INF and absf(goal.z) <= GOAL_W + 0.14 and goal.y <= GOAL_H + 0.14}

func _keeper_handling(k: Footballer) -> bool:
	# Göğüs hizasına gelen sakin topu tut. Uzandığı sert veya ıslak topu yana it.
	var offset := absf(ball.position.z - k.position.z)
	var cost := (ball.vel - k.vel).length() + offset * 2.8 + absf(ball.position.y - 1.0) * 1.7
	# Yerden yeni seken top ve ters ayakta yakalanma tutuşu zorlaştırır.
	if ball.position.y < 0.70 and ball.vel.y > 1.0: cost += 1.6
	if (ball.position.z - k.position.z) * k.vel.z < -0.5: cost += 1.2
	if k.anim == "dive": cost += 2.0
	if Ball.wet: cost += 2.2
	return cost <= 12.0 + k.stat("keeping") * 10.0

func _parry_direction(k: Footballer) -> float:
	# Uzanarak kurtarışta elin dışına, ortadan gelen topta boş kanada çel.
	var dz := ball.position.z - k.position.z
	if absf(dz) > 0.62: return signf(dz)
	var danger := [0.0, 0.0]
	for o in teams[1 - k.team]:
		var to := flat(o.position - k.position)
		if to.length_squared() > 225.0: continue
		danger[0 if to.z < 0.0 else 1] += 1.0 / maxf(1.0, to.length())
	if absf(danger[0] - danger[1]) > 0.04:
		return 1.0 if danger[0] > danger[1] else -1.0
	return signf(ball.position.z + 0.01)

# Ara pasta kaleci, topun mevcut yerine değil erişebileceği ilk güvenli noktaya çıkar.
# Topu bırakıp çıkan savunmanın arkasında karar yalnız ceza sahası içinde uygulanır.
func _sweep_point(k: Footballer) -> Vector3:
	if holder or shot_live or pass_target == null or pass_kind != "through_ball" or last_touch != last_kicker or last_touch == null:
		return Vector3.INF
	var g := own_goal(k.team)
	if last_touch.team == k.team or absf(g.x - ball.position.x) > 32.0 or ball.vel.x * dir_of(k.team) > -1.5:
		return Vector3.INF
	var path := _ball_path()
	var reaction := 0.22 - 0.15 * k.stat("keeping")
	for i in range(3, mini(29, path.size()), 2):
		var pt := path[i]
		if (pt.x - g.x) * dir_of(k.team) < 0.4: break
		if pt.y > 1.5 or absf(pt.z) > 13.0 or absf(pt.x - g.x) > 13.5: continue
		var t := i * PATH_DT
		if _run_time(k, pt, reaction, 1.0) > t: continue
		if _run_time(pass_target, pt, 0.0, 0.85) < t + 0.075: return Vector3.INF
		for o in teams[pass_target.team]:
			if o != pass_target and dist2d(o.position, pt) < 10 and _run_time(o, pt, 0.08, 0.65) < t:
				return Vector3.INF
		return flat(pt)
	return Vector3.INF

func _keeper_ai(k: Footballer, delta: float) -> void:
	var g := own_goal(k.team)
	var d := dir_of(k.team)
	k.gk_tgt = 0.0
	if holder == k:
		keeper_hold -= delta
		_accel(k, Vector3.ZERO, delta, true)
		if keeper_hold <= 0.0 and not is_human(k):
			if rng.randf() < 0.5:
				_ai_pass(k, true)
			else:
				_ai_long_ball(k)
		return
	if not shot_live:
		keeper_plan.clear()
	elif shot_team != k.team and not keeper_plan.has(k.team) and ball.vel.x * -d > 3.0:
		var gap := (g.x - ball.position.x) / ball.vel.x
		if gap > 0.0 and gap <= 1.65:
			var track := _shot_track(k)
			keeper_plan[k.team] = {}  # Top kaleci çizgisine ulaşmadığında her karede yeniden çözme.
			if not track.is_empty() and track.at > 0.0:
				var t: float = track.at
				var pz: float = track.meet.z
				var py: float = track.meet.y
				var skill := k.stat("keeping") * (float(diff.keeper) if not _human_side(k.team) else 0.82)
				var wrong_way := maxf(0.0, -signf(pz - k.position.z) * k.vel.z)
				var react := 0.05 if pen_active else 0.10 + (1.0 - skill) * 0.19 + minf(0.12, wrong_way * 0.027)
				var reach := 1.04 + 3.2 * skill * clampf((t - react) / 0.42, 0.0, 1.0)
				var dz := absf(pz - k.position.z)
				var speed := ball.vel.length()
				var save_p := clampf(skill * 1.35 - maxf(0.0, dz - 1.2) * 0.12 - maxf(0.0, speed - 22.0) * 0.018 - (0.12 if py > 1.9 and dz > 1.8 else 0.0), 0.08, 0.95)
				var will: bool = track.on and dz <= reach and py < 2.86 and rng.randf() < save_p
				var dive_z := pz
				if pen_active:
					var choice := pen_dive if _human_side(k.team) else pen_guess
					var ball_side := 0.0 if absf(pz) < 0.9 else signf(pz)
					will = track.on and choice == ball_side and rng.randf() < (0.8 if choice == 0.0 else 0.55 + skill * 0.12) - maxf(0.0, speed - 24.0) * 0.03
					dive_z = pz if will else (k.position.z + choice * 2.6 if choice != 0.0 else k.position.z)
				keeper_plan[k.team] = {"t": t, "z": pz, "y": py, "will": will, "on": track.on or pen_active, "react": react, "dz": dive_z}
	var plan: Dictionary = keeper_plan.get(k.team, {})
	if not plan.is_empty() and plan.on and plan.t > -0.09:
		k.gk_tgt = 1.0
		plan.react -= delta
		plan.t -= delta
		if k.anim == "dive" and plan.t > 0.0:
			k.vel.z = clampf((float(plan.dz) - k.position.z) / maxf(plan.t, 0.12), -8.5, 8.5)
		if plan.react <= 0.0 and plan.t <= 0.47 and k.anim != "dive" and plan.on:
			var dz2: float = float(plan.get("dz", plan.z)) - k.position.z
			if absf(dz2) > 0.9 or plan.y > 1.7:
				k.dive_kind = "dive_low" if plan.y < 0.55 else ("dive_high" if plan.y > 1.55 else "dive")
				k.play("dive", signf(dz2) * d if absf(dz2) > 0.9 else 0.0)
				k.anim_side = signf(dz2) * (1.0 if d > 0 else -1.0)
				k.vel = Vector3(0, 0, clampf(dz2 / maxf(plan.t, 0.25), -8.5, 8.5))
				plan.react = 99.0
		if k.anim == "dive" and k.anim_t > 0.7:
			k.vel = k.vel.move_toward(Vector3.ZERO, 6.0 * delta)
		var hand := k.position + Vector3(0, 1.0 if k.anim != "dive" else 0.6, 0)
		var stretch := smoothstep(0.02, 0.23, k.anim_t) if k.anim == "dive" else 0.0
		var arm_reach := lerpf(0.83, 1.46, stretch)
		if k.anim != "dive":
			var lat := clampf(float(plan.dz) - k.position.z, -1.0, 1.0) if plan.react <= 0.0 else 0.0
			k.vel = k.vel.move_toward(Vector3(0, 0, lat * 6.0), 40.0 * delta)
		if plan.will and dist2d(hand, ball.position) < arm_reach and ball.position.y < 2.16 + stretch * 0.64:
			_keeper_save(k, _keeper_handling(k))
		return
	# Konumlanma
	var bp := ball.position
	var to_ball := flat(bp - g)
	var dist := to_ball.length()
	var out := clampf(dist * 0.1, 0.8, 6.5)
	# 3.12: açıortay: top ile iki direk arasındaki açının ortasında durur (yandan gelen topta yakın direğe kayar)
	var d1 := dist2d(bp, Vector3(g.x, 0, -GOAL_W))
	var d2 := dist2d(bp, Vector3(g.x, 0, GOAL_W))
	var gp := Vector3(g.x, 0, (d2 * -GOAL_W + d1 * GOAL_W) / maxf(d1 + d2, 0.01))
	var tgt := gp + flat(bp - gp).normalized() * out
	tgt.z = clampf(tgt.z, -GOAL_W + 0.3, GOAL_W - 0.3)
	var sprint := false
	# 3.23: kale önüne inen ortayı kaleci çıkıp alır (karar orta atılırken verilir: kaleci gücüne göre)
	var claim := holder == null and cross_claim and pass_kind == "cross" and pass_target != null and last_touch != null \
			and last_touch.team != k.team and absf(pass_pt.x - g.x) < 7.5 and absf(pass_pt.z) < 8.5 and ball.position.y > 0.8
	var sweep := _sweep_point(k)
	if sweep != Vector3.INF:
		tgt = sweep
		sprint = true
		k.gk_tgt = 0.92
	elif claim:
		tgt = pass_pt
		sprint = true
	elif holder == null and _in_own_box(k, bp) and bp.y < 2.6 and (ball.vel.length() < 14.0 or dist2d(k.position, bp) < 3.0):
		var nearest_att := INF
		for o in teams[1 - k.team]:
			nearest_att = minf(nearest_att, dist2d(o.position, bp))
		if dist2d(k.position, bp) < nearest_att + 1.5:
			tgt = bp
			sprint = true
	elif holder != null and holder.team != k.team and _in_own_box(k, holder.position) and dist2d(holder.position, g) < 13.5:
		# Açı daralırken açık köşeyi koru. Rakip çaprazdan geliyorsa yakın direkte kal.
		var central := 1.0 - smoothstep(3.0, 10.0, absf(bp.z))
		var approach := clampf(0.40 + central * 0.29, 0.40, 0.69)
		var anticipated := flat(bp + flat(holder.vel) * 0.16)
		tgt = gp.lerp(anticipated, approach)
		tgt.z = clampf(tgt.z, -GOAL_W + 0.22, GOAL_W - 0.22)
		tgt.x = g.x + d * clampf(d * (tgt.x - g.x), 0.32, 7.25)
		sprint = dist2d(k.position, tgt) > 2.0
		k.gk_tgt = 1.0
	var f0 := k.facing
	_move_to(k, tgt, sprint, delta, true)
	# 3.12: kaleci topa dönük kalır, yana adımlarla kayar; tehlike yaklaşınca hazır duruşa geçer
	var far := dist2d(k.position, tgt) > 6.0 and flat(k.vel).length() > 4.5
	if not far and not (sprint and tgt == bp):
		k.facing = f0
		k.turn_toward(flat(bp - k.position), 8.0, delta)
	if not sprint and dist < 34.0 and rel_x(1 - k.team, bp.x) > 0.0:
		k.gk_tgt = lerpf(0.55, 1.0, smoothstep(34.0, 16.0, dist))

func _keeper_save(k: Footballer, catch: bool) -> void:
	keeper_plan.clear()
	if shot_live and not shootout and shot_by != null and shot_by.team != k.team:
		_mark_shot(1 - k.team, "save")
		_count_on_target(1 - k.team)
		stats.saves[k.team] += 1
		k.ms.kurtaris += 1
	shot_by = null
	shot_live = false
	last_touch = k
	if catch:
		holder = k
		keeper_hold = 1.4
		ball.vel = Vector3.ZERO
		hud.banner("KALECİ YAKALADI", 1.0)
		commentary("%s topu kontrol etti." % _surname(k), false, k, "Top kalecide!")
	else:
		var d := dir_of(k.team)
		holder = null
		var zs := _parry_direction(k)
		var impact := clampf(ball.vel.length() * 0.33, 5.0, 11.5)
		ball.spin *= 0.22
		_path_frame = -1
		if absf(ball.position.z) > 1.6 and rng.randf() < 0.44:
			# Direğin yanından / üstten kornere çeldi: kale çizgisine doğru, dışarı ve yukarı
			var v := Vector3(-d * rng.randf_range(2.0, 4.0), rng.randf_range(5.0, 7.5), zs * rng.randf_range(4.0, 7.0))
			var gx := own_goal(k.team).x
			var t := absf(gx - ball.position.x) / maxf(absf(v.x), 0.1)
			var z_at := ball.position.z + v.z * t
			var y_at := ball.position.y + v.y * t - 4.9 * t * t
			if absf(z_at) < GOAL_W + 0.4 and y_at < GOAL_H + 0.5:
				v.y = (GOAL_H + 0.9 - ball.position.y + 4.9 * t * t) / maxf(t, 0.05)
			ball.vel = v
		else:
			var safe_side := lerpf(0.47, 0.86, k.stat("keeping"))
			ball.vel = Vector3(d * sqrt(1.0 - safe_side * safe_side), 0.0, zs * safe_side) * impact
			ball.vel.y = clampf(1.2 + ball.position.y * 1.3, 1.2, 4.5)
		kick_lock = 0.35
		last_kicker = k
		hud.banner("NE KURTARIŞ!", 1.2)
		var kn := _surname(k)
		commentary(["Kaleci %s uzandı ve çeldi!" % kn, "Müthiş kurtarış! %s ayakta." % kn, "%s gole izin vermedi!" % kn][rng.randi() % 3], false, k, "Ne kurtarış!")
	sfx.set_excitement(0.8)
	sfx.play("soft", -4)
	if _human_side(k.team):
		_set_controlled(k)

func _move_to(p: Footballer, target: Vector3, sprint: bool, delta: float, keeper := false) -> void:
	var to := flat(target - p.position)
	var L := to.length()
	var v := Vector3.ZERO
	if L > 0.35:
		var sp := minf(max_speed(p, sprint), L * 2.2 + 0.6)
		v = to / L * sp
	_accel(p, v, delta, false)
	if not keeper and L < 1.2 and holder != null:
		p.turn_toward(flat(ball.position - p.position), 6.0, delta)
	p.stamina = clampf(p.stamina + (-0.05 if sprint else 0.035) * delta, 0.0, 1.0)

func _accel(p: Footballer, target_v: Vector3, delta: float, with_ball: bool) -> void:
	if with_ball:
		if not haz.is_empty() and haz.p == p:
			return          # vuruşa dönüyor (bkz. _haz_adim)
		p.iste = target_v
		target_v = _topa_kos(p, target_v)
	if with_ball and p.skill_dur > 0.0 and p.in_skill():
		# çalım: önce aldatma evresi (kısa yavaşlama, gövde öbür yana), sonra çıkış yönüne patlama
		var k := 1.0 - p.skill_dur / maxf(p.skill_len, 0.05)
		var burst := k >= p.skill_go
		p.vel = p.vel.move_toward(p.skill_v if burst else p.skill_pre, (34.0 if burst else 24.0) * delta)
		if burst:
			p.turn_toward(p.skill_v, 13.0 if p.anim in ["drag", "cruyff"] else 7.5, delta)
		return
	if with_ball and p.shield_t > 0.0:
		# 3.31 top saklama: gövde rakiple top arasında, yan dönük; küçük adımlarla yer değiştirir
		p.vel = p.vel.move_toward(target_v.limit_length(1.7), 14.0 * delta)
		var so := _nearest_opp(p)
		if so != null:
			var away := flat(p.position - so.position).normalized()
			p.turn_toward(away.rotated(Vector3.UP, 0.9 * p.skill_side), 7.0, delta)
		return
	var a := 12.0 if target_v.length() > p.vel.length() else 16.0
	if with_ball:
		a *= 0.85
		if is_human(p) and p.role != "GK":
			# İlk adım ve duruş çevik, tam deparın dönüş yarıçapı korunur.
			var close := 1.0 - smoothstep(2.5, 6.4, flat(p.vel).length())
			a *= 1.0 + close * (0.16 + 0.18 * p.stat("dribbling")) * (0.7 + 0.3 * p.stamina)
			if Ball.wet: a *= 0.96
	var sp := flat(p.vel).length()
	var tl := target_v.length()
	var cut := 0.0
	# insanın topsuz oyuncusu (baskı/müdahale) eski çevik dönüşü korur
	if sp > 2.2 and tl > 0.5 and p.role != "GK" and p.stance != PlayerModel.ST_JOCKEY and (with_ball or not is_human(p)):
		cut = absf(p.vel.signed_angle_to(target_v, Vector3.UP))
	var hm := is_human(p)
	if cut > (0.7 if hm else 0.55):
		# 3.4.1: koşu yayı ve ayak basıp dönme. Hızlı koşan oyuncunun hız yönü bir anda dönmez (buz üstünde kayar
		# gibi yan gitmez): yanal ivme sınırıyla yay çizer, keskin dönüşte önce fren yapar, yavaşlayınca hızla döner.
		var lat_a := (11.0 if not with_ball else 9.0) * (0.85 + 0.3 * p.stat("pace")) * (1.4 if hm else 1.0)
		var w := lat_a / maxf(sp, 1.0)
		var ang := p.vel.signed_angle_to(target_v, Vector3.UP)
		var dirv := flat(p.vel).normalized().rotated(Vector3.UP, clampf(ang, -w * delta, w * delta))
		var keep := tl * cos(minf(cut, PI * 0.5))
		var brake := (20.0 if not with_ball else 16.0) * clampf((cut - 0.55) / 1.2, 0.35, 1.0) * (1.3 if hm else 1.0)
		var nsp := move_toward(sp, minf(keep, sp), brake * delta) if keep < sp else move_toward(sp, tl, a * delta)
		p.vel = dirv * nsp
	else:
		p.vel = p.vel.move_toward(target_v, a * delta)
	if target_v.length() > 0.3:
		var rate := 9.0 if not with_ball else (6.5 if p.vel.length() < 7.0 else 4.6)
		if hm and with_ball: rate += 2.8 * (1.0 - smoothstep(2.2, 5.8, sp))
		var face_v := target_v
		# 3.15.0: yay çizerken gövde hedefe değil gidiş yönüne bakar, dönüş içine en çok ~26° önden eğilir
		# (önceden gövde hedefe dönüp hız yönü geride kalınca oyuncu yan yan kayıyordu).
		if cut > (0.7 if hm else 0.55) and flat(p.vel).length() > 2.5:
			var lead := clampf(p.vel.signed_angle_to(target_v, Vector3.UP), -0.45, 0.45)
			face_v = flat(p.vel).rotated(Vector3.UP, lead)
		p.turn_toward(face_v, rate, delta)
		# Dönüşte hız kaybı (ağırlık hissi)
		var align := p.forward().dot(target_v.normalized())
		if align < 0.3 and p.role != "GK" and face_v == target_v:   # yay dalı kendi frenini zaten uyguladı          # kaleci topa dönük yana kayar: yavaşlamaz
			p.vel *= 1.0 - (0.3 - align) * 2.0 * delta

# ---------------------------------------------------------------- top
func _ball_update(delta: float) -> void:
	kick_lock = maxf(0.0, kick_lock - delta)
	if holder != null:
		var p := holder
		if p.role == "GK" and keeper_hold > 0.0:
			ball.position = p.position + p.forward() * 0.35 + Vector3(0, 1.05, 0)
			ball.vel = p.vel
			ball.roll_visual(delta)
			return
		p.drib_tgt = 1.0
		_dribble(p, delta)
		ball.roll_visual(delta)
		p.set_ball_local(ball.position + ball.goz)
		if ball.bounced > 0.7:
			_su_carpma(ball.position, flat(ball.vel), ball.bounced)
		ball.bounced = 0.0
		_steal_checks()
		return
	var prev := ball.position
	ball.step(delta)
	if ball.bounced > 0.7:
		_su_carpma(ball.position, flat(ball.vel), ball.bounced)
	if ball.bounced > 2.2:
		sfx.play("bounce", clampf(-16.0 + ball.bounced * 1.2, -16.0, -5.0), rng.randf_range(0.9, 1.1))
	ball.bounced = 0.0
	_frame_collisions()
	_blocks()
	# Ground passes become live as soon as the ball leaves the kicking foot.
	# Keep the original cooldown for shots, lobs and deflections; only the kicker is
	# protected for an ordinary pass. Short receivers and opponents can play it.
	var live_ground_pass := pass_target != null and last_touch != null and last_touch == last_kicker and pass_target.team == last_touch.team and pass_kind in ["pass_ball", "through_ball"] and not shot_live and ball.tut <= 0.0 and ball.position.y < 0.3
	if kick_lock > 0.0 and not live_ground_pass:
		return
	# Boştaki topa en yakın oyuncu önce bakar (liste sırası değil): yoksa çekişmeli toplarda hep 1. takım kazanır.
	var cands: Array = []
	for p in players:
		if p.touch_cd > 0.0 or p.busy() and p.anim != "slide":
			continue
		if p == last_kicker and kick_lock > 0.0:
			continue
		# Bir arkadaşın önünden geçen hedefli topu bırak. Hedef geçildiyse,
		# top yavaşladıysa ya da rakip dokunduysa tekrar serbest mücadele var.
		if live_ground_pass and p.team == pass_target.team and p != pass_target and flat(ball.vel).length_squared() > 12.25:
			var remaining := flat(pass_pt - ball.position)
			if remaining.dot(flat(ball.vel)) > 0.0 and remaining.length_squared() > 1.0:
				continue
		# Bu karedeki top yolu (hızlı top oyuncunun yanından tek karede geçip gitmesin)
		var dd: float = _seg_dist2d(prev, ball.position, p.position)
		if dd < 1.3:
			cands.append([dd, p])
	if cands.size() > 1:
		cands.sort_custom(func(a, b): return a[0] < b[0])
	for c in cands:
		var d: float = c[0]
		var p: Footballer = c[1]
		var recv := p == pass_target and p.role != "GK"
		var reach := (1.0 if recv else 0.75) if p.role != "GK" else (1.3 if _in_own_box(p, ball.position) else 0.75)
		# Duran kalecinin gövde teması ile zamanlanmış uzanışın erişimi farklı.
		if p.role == "GK" and shot_live and shot_team != p.team:
			reach = 0.63 if ball.position.y < 1.95 else 0.38
		var hmax := (2.3 if recv and pass_kind != "cross" else (1.5 if recv else 1.0)) if p.role != "GK" else (2.5 if _in_own_box(p, ball.position) else 1.0)
		# Havadan gelen topa vole / yarım vole / rövaşata: insan şut tuşunu top gelirken basmışsa; YZ kale önünde ortaya
		if p.role != "GK" and d < 1.25 and ball.position.y > 0.3 and ball.position.y < 2.3 and ball.vel.length() > 4.0 and not p.busy() \
				and last_touch != null and last_touch.team == p.team and last_touch != p:
			var near_goal := dist2d(p.position, opp_goal(p.team)) < 24.0
			var want := false
			if is_human(p):
				var special: bool = _seat_value(p.team, "buffered") == "special_finish" and _seat_value(p.team, "buffered_t") > 0.0
				if special and near_goal and ball.position.y >= 0.65:
					if _aerial_duel(p): return
					var prev_seat := _seat_enter(p.team) if local_two else human_team
					var finished := _special_finish(p)
					_seat_leave(prev_seat)
					if finished: return
				want = _seat_value(p.team, "buffered") == "shoot" and _seat_value(p.team, "buffered_t") > 0.0
				# 3.25 (sahip: "ortada oyuncum kafa atsın, rövaşata çeksin"): ceza sahasında ortayı karşılayan insan oyuncu
				# tuşa basmasa da vurur (A/pas basılıysa topu kontrol eder)
				if not want and pass_kind == "cross" and p == pass_target and ball.position.y > 0.6 \
						and dist2d(p.position, opp_goal(p.team)) < 18.0 and _seat_value(p.team, "buffered") != "pass_ball" and not (net.remote_action("pass_ball") if online and p.team == 1 else (Input.is_action_pressed("pass_ball") if online else (GS.pad_action(p.team, "pass_ball") if local_two else Input.is_action_pressed("pass_ball")))):
					want = true
			elif near_goal and (ball.position.y > 0.5 or pass_kind == "cross"):
				want = rng.randf() < 0.5
			if want:
				if _aerial_duel(p):
					return
				# 3.22: YZ yüksek topa çoğunlukla kafa vurur; rövaşata seyrek (sırtı kaleye ise %10)
				if ball.position.y > 1.2 and ball.position.y < 2.28:
					var back := p.forward().dot(flat(opp_goal(p.team) - p.position).normalized()) < 0.15
					# 3.25: insan oyuncu sırtı kaleye ise sık sık rövaşata (%45), değilse kafa; YZ rövaşatası seyrek (%10)
					var bike := 0.45 if is_human(p) else 0.1
					if not (back and rng.randf() < bike):
						_header(p)
						p.touch_cd = 0.5
						return
				_air_shot(p)
				return
		if d < reach and ball.position.y < hmax:
			var sp := ball.vel.length()
			var ctrl := p.stat("passing") * 0.5 + 0.5
			if p.role == "GK" and _in_own_box(p, ball.position):
				if shot_live and ball.position.y > 2.15: continue
				if shot_live and shot_team != p.team:
					_keeper_save(p, _keeper_handling(p))
				else:
					_gain(p)
				return
			if recv and p != offside_flag and _heavy_touch(p, sp, ctrl):
				return
			if sp < 13.0 + ctrl * 8.0 or p == pass_target or rng.randf() < ctrl * 0.4:
				_gain(p)
				sfx.play("soft", -14)
				return
			else:
				ball.vel = ball.vel * -0.25 + Vector3(rng.randf_range(-2, 2), 1.5, rng.randf_range(-2, 2))
				last_touch = p
				p.touch_cd = 0.4
				shot_live = false
				return
		elif d < 0.9 and ball.position.y >= 1.2 and ball.position.y < (2.28 if shot_live and ball.vel.length() > 16.0 else 2.5) and not (recv and pass_kind != "cross") and (p == pass_target or p.team != (last_touch.team if last_touch else -1)) and p.role != "GK":
			if _aerial_duel(p):
				return
			_header(p)
			p.touch_cd = 0.5
			return

## 3.22: ortada hava topu mücadelesi. Hücumcunun 1.7 m yakınındaki savunmacı fizik/savunma gücüyle topa önce yükselebilir ve
## uzaklaştırır (eskiden savunmacı bekliyor, kornerlerin ~%38'i gol oluyordu). Savunmacı kazanırsa true.
func _aerial_duel(p: Footballer) -> bool:
	if pass_kind != "cross" or last_touch == null or p.team != last_touch.team:
		return false
	var duel: Footballer = null
	var dbest := 1.7
	for q in teams[1 - p.team]:
		if q.role == "GK" or q.busy() or q.touch_cd > 0.0:
			continue
		var dq := dist2d(q.position, p.position)
		if dq < dbest:
			dbest = dq
			duel = q
	if duel == null:
		return false
	var win := 0.5 + (duel.stat("defending") * 0.6 + duel.stat("physical") * 0.4 - p.stat("shooting") * 0.5 - p.stat("physical") * 0.5) * 0.8 - dbest * 0.12
	if is_human(p):
		win -= 0.2       # 3.25: kullanıcının ortası daha sık kendi oyuncusuna ulaşır
	if rng.randf() >= win:
		return false
	_header(duel)
	duel.touch_cd = 0.5
	p.touch_cd = 0.5
	p.play("header")
	return true

## 3.4 / 3.35: dokunuşlu top sürme. Top ayağa yapışık değildir: ayak dokunur, top kendi hızıyla DÜZ yuvarlanıp yavaşlar, oyuncu
## yetişince yeniden dokunur; yönü yalnız dokunuşta değişir. Dönüşte top oyuncunun gitmek istediği yöne (p.iste) çıkarılır ve oyuncu
## ona koşar (3.35; eskiden top oyuncunun çevresinde ip bağlıymış gibi dönüyordu). Yavaşken top yerde durur, gerekince tabanla çekilir.
var drib_bv := Vector3.ZERO
var drib_owner: Footballer = null
var drib_force := false
var drib_touches := 0
var drib_cd := 0.0
var drib_side := 1.0
var drib_hazir := false            # ayak yaklaşan dokunuşa başladı
const DRIB_DECEL := 5.5
const DRIB_ERIM := 0.8            # ayağın yetiştiği en uzak yer (m)

## Topu hedefe götürür; oyuncuya göre hızı sınırlıdır (bir karede yer değiştirmez)
func _top_gotur(p: Footballer, tg: Vector3, k: float, vmax: float, delta: float) -> void:
	var pb := ball.position
	var adim := pb.lerp(tg, 1.0 - exp(-k * delta)) - pb
	var tasi := p.vel * delta
	ball.position = pb + tasi + (adim - tasi).limit_length(vmax * delta)
	ball.position.y = tg.y
	ball.vel = flat(ball.position - pb) / maxf(delta, 0.001)

## 3.35 (sahip: "Top ayağından açılmış, direk dönmesin, önce topu kontrol etsin sonra dönsün"): top ayaktan uzaktayken oyuncu yeni
## yöne dönmez; önce topa koşar, ayağı değince topu yeni yöne çıkarır ve ancak o zaman kendisi döner.
func _top_ayakta(p: Footballer) -> bool:
	return dist2d(ball.position, p.position) < 0.85

func _topa_kos(p: Footballer, target_v: Vector3) -> Vector3:
	if holder != p or p.role == "GK" and keeper_hold > 0.0 or p.skill_dur > 0.0 or p.shield_t > 0.0 or drib_owner != p:
		return target_v
	var rel := flat(ball.position + drib_bv * 0.1 - p.position)
	var uz := rel.length()
	if uz < 0.3:
		return target_v
	var tl := target_v.length()
	var sp := flat(p.vel).length()
	if tl < 0.6:
		# durmak istiyor: top açıksa önce ona yetişir
		return rel / uz * clampf((uz - 0.45) * 5.0, 0.0, maxf(sp, 2.5)) if uz > 0.8 else target_v
	var a := rel.signed_angle_to(target_v, Vector3.UP)
	if absf(a) < deg_to_rad(16.0) and p.skill_ist <= 0.0:
		return target_v
	# top ayağa ne kadar yakınsa istenen yöne o kadar dönebilir; uzaksa doğrudan topa
	var serbest := deg_to_rad(16.0) * clampf((1.0 - uz) / 0.5, 0.0, 1.0)
	var yon := (rel / uz).rotated(Vector3.UP, signf(a) * serbest)
	# topa yetişecek hız: topun hızının biraz üstü, yaklaşınca keser
	var hiz := clampf(drib_bv.dot(rel / uz) + (uz - 0.4) * 9.0, 2.2, max_speed(p, true) * 1.1)
	return yon * hiz

# İlk temas, gelen hızın gövdeye göre yönünü ve istenen çıkışı kullanır.
# İsabetli kontrol dar alanda topu yakında, açık alanda ilk adımın önünde tutar.
func _first_touch(p: Footballer, fwd: Vector3) -> Dictionary:
	var exit_dir := p.iste.normalized() if p.iste.length() > 0.8 else fwd
	var incoming := flat(ball.vel - p.vel)
	var alignment := maxf(0.0, exit_dir.dot(incoming.normalized()))
	var control := clampf(0.58 * p.stat("dribbling") + 0.42 * p.stat("passing"), 0.35, 1.0)
	var space := smoothstep(1.3, 4.3, _nearest_opp_dist(p))
	var run := smoothstep(1.0, 6.5, p.iste.length()) * space
	var along := lerpf(0.40, 0.68, run) + 0.07 * alignment * run
	var point := p.position + exit_dir * along
	var speed := smoothstep(5.0, 19.0, incoming.length())
	var difficulty := speed * (1.0 - 0.5 * alignment) * (1.1 if Ball.wet else 1.0)
	var absorb := lerpf(0.22, 0.16, control) + 0.04 * difficulty
	var carry := incoming.limit_length(11.0) * lerpf(0.082, 0.024, control)
	var exit_vel := p.vel + (flat(point - ball.position) / absorb).limit_length(4.2) + carry
	var delay := 0.19 - 0.085 * control + 0.052 * difficulty
	return {"velocity":exit_vel, "delay":delay}

func _dribble(p: Footballer, delta: float) -> void:
	var spd := flat(p.vel).length()
	var fwd := p.forward()
	if drib_owner != p:
		# ilk kontrol: ayak topu yumuşatır, top ayağın önünde söner; hemen ardından ilk dokunuş gelir
		drib_owner = p
		var touch := _first_touch(p, fwd)
		drib_bv = touch.velocity
		drib_force = true
		drib_hazir = false
		drib_cd = touch.delay
		p.drib_touch(1.0 if flat(ball.position - p.position).dot(fwd.cross(Vector3.UP)) > 0.0 else -1.0)
	# insan pas/şut tuşunu basılı tutarken (bacak kurulurken) topu ayağının önüne alır: vuruş topa değer
	var haz_p: bool = not haz.is_empty() and haz.p == p
	var setting: bool = is_human(p) and _seat_value(p.team, "charging") != "" or haz_p
	if p.skill_dur > 0.0 and p.in_skill() and not setting:
		# 3.31: top çalımın kendi yolunu izler (`_skill_ball`), ayak ona değer; eskiden sabit bir noktaya yapışıktı
		var k := 1.0 - p.skill_dur / maxf(p.skill_len, 0.05)
		var o := _skill_ball(p.anim, k)
		var lft := Vector3.UP.cross(p.skill_f)
		var tg := p.position + lft * (o.x * p.skill_side) + p.skill_f * o.z + p.vel * 0.03
		# çıkışta top gidiş yönüne devredilir
		if k > 0.72 and p.anim != "rainbow":
			tg = tg.lerp(p.position + p.skill_v.normalized() * 0.55 + p.vel * 0.03, smoothstep(0.72, 1.0, k))
		tg.y = Ball.R + o.y
		_top_gotur(p, tg, 26.0, 7.5, delta)
		drib_bv = p.vel
		drib_force = true
		return
	if p.shield_t > 0.0 and not setting:
		# top saklama: top rakibin ters yanında, tabanla sağa-sola oynatılır
		var so := _nearest_opp(p)
		var away := flat(p.position - so.position).normalized() if so != null else fwd
		var lft := Vector3.UP.cross(away)
		var tg := p.position + away * 0.42 + lft * sin(p.phase_s * 5.2) * 0.2 + p.vel * 0.03
		tg.y = Ball.R
		_top_gotur(p, tg, 15.0, 5.0, delta)
		drib_bv = p.vel
		drib_force = true
		return
	if setting or p.busy() and not p.in_skill():
		# vuruşa hazırlanırken top ayağın önüne alınır
		var on: Vector3 = haz.dir if haz_p else fwd
		var tgt := p.position + on * (0.44 + spd * 0.03) + p.vel * 0.05
		tgt.y = Ball.R
		_top_gotur(p, tgt, 16.0 if haz_p else 9.0, 6.5 if haz_p else 4.0, delta)
		drib_bv = p.vel
		drib_force = true
		return
	drib_cd -= delta
	var human := _human_side(p.team)
	var rel := flat(ball.position - p.position)
	var uz := rel.length()
	var dirv := flat(p.vel).normalized() if spd > 0.4 else fwd
	var want := p.iste.normalized() if p.iste.length() > 0.6 else dirv
	var bsp := drib_bv.length()
	var touch := false
	var aim := Vector3.ZERO
	var T := 0.3
	if spd < 1.6 and p.iste.length() < 1.6:
		# yakın kontrol: top yerde durur; oyuncu dönünce ya da top uzaklaşınca tabanla/iç ayakla kısa bir çekiş
		var ac := absf(rel.signed_angle_to(want, Vector3.UP)) if uz > 0.05 else PI
		if drib_cd <= 0.0 and (uz > 0.72 or uz < 0.26 or ac > deg_to_rad(48.0) or drib_force):
			touch = true
			var yon := want
			if ac > deg_to_rad(115.0):
				# arkada kalan top gövdenin yanından dolaşır, içinden geçmez
				yon = want.rotated(Vector3.UP, signf(want.signed_angle_to(rel, Vector3.UP)) * deg_to_rad(70.0))
			T = 0.24
			aim = p.position + p.vel * T + yon * 0.46
			drib_cd = 0.26
	else:
		var ahead := rel.dot(dirv)
		var lat := absf(rel.dot(dirv.cross(Vector3.UP)))
		# dokunuş sonrası topun oyuncunun önüne açıldığı yol: yürürken kısa, deparda uzun
		var lead := clampf(0.14 + spd * (0.036 if human else 0.055), 0.22, 0.42 if human else 0.6)
		var cut_control := (1.0 - smoothstep(3.2, 6.4, spd)) * smoothstep(0.08, 0.65, 1.0 - dirv.dot(want))
		if human:
			lead *= 1.0 - 0.25 * cut_control
			drib_cd = minf(drib_cd, lerpf(0.27, 0.105, cut_control))
		var touch_at := 0.36 + spd * 0.02
		var bdir := drib_bv.normalized() if bsp > 0.3 else dirv
		var yakin := uz < DRIB_ERIM and ahead > -0.35
		var don := absf(bdir.signed_angle_to(want, Vector3.UP))
		var kapan := spd - drib_bv.dot(dirv)              # topa yetişme hızı
		if not drib_hazir and drib_cd <= 0.08 and kapan > 0.2 and (ahead - touch_at) / kapan < 0.12 and uz < 1.4:
			# ayak dokunuştan önce topa uzanır
			drib_hazir = true
			p.drib_touch(1.0 if rel.dot(dirv.cross(Vector3.UP)) > 0.0 else -1.0)
		touch = drib_force and yakin and drib_cd <= 0.0 or drib_cd <= 0.0 and (ahead < touch_at and yakin or don > deg_to_rad(24.0) and yakin)
		if uz > 2.6 or ahead < -0.7 or lat > 1.5:
			# top kaçtı (ani duruş/dönüş): oyuncu topa uzanır (güvenlik sınırı)
			_top_gotur(p, p.position + want * touch_at + Vector3(0, Ball.R, 0), 9.0, 7.0, delta)
			drib_bv = ball.vel
			return
		if touch:
			var rv := sqrt(2.0 * DRIB_DECEL * lead)
			T = 2.0 * rv / DRIB_DECEL
			# bir dokunuşta top en çok ~100° döner; oyuncunun yayı da hesaba katılır
			var ang := dirv.signed_angle_to(want, Vector3.UP)
			var yon := dirv.rotated(Vector3.UP, clampf(ang, -1.75, 1.75))
			var kes := clampf(absf(ang) / 1.75, 0.0, 1.0)
			T *= lerpf(1.0, 0.7, kes)
			aim = p.position + (p.vel * 0.5 + yon * spd * 0.5) * T * lerpf(1.0, 0.72, kes) + yon * touch_at
			drib_side = -drib_side
			aim += yon.cross(Vector3.UP) * drib_side * 0.045
			drib_cd = lerpf(0.27, 0.155, cut_control) if human else 0.3
	if touch:
		drib_force = false
		drib_touches += 1
		if not drib_hazir:
			p.drib_touch(1.0 if rel.dot(fwd.cross(Vector3.UP)) > 0.0 else -1.0)
		drib_hazir = false
		var to := flat(aim - ball.position)
		var u := to.length() / T + DRIB_DECEL * T * 0.5
		drib_bv = to.normalized() * clampf(u, 0.3, maxf(spd + 4.2, 3.0))
		_su_dokunus(ball.position, drib_bv, 2, 0.9)
	ball.position += drib_bv * delta
	ball.position.y = Ball.R
	ball.vel = drib_bv
	drib_bv = drib_bv.move_toward(Vector3.ZERO, DRIB_DECEL * delta)

## İlk kontrol: çok sert gelen top (oyuncunun kontrol yeteneğine ve baskıya göre) ayaktan biraz sekebilir;
## alıcı topu kovalamaya devam eder. Planlı paslar yumuşak vardığı için çoğu temiz kontrol edilir.
func _heavy_touch(p: Footballer, sp: float, ctrl: float) -> bool:
	var limit := 15.0 + ctrl * 9.0
	var chance := clampf((sp - limit) / 14.0, 0.0, 0.5)
	if _nearest_opp_dist(p) < 1.8:
		chance += 0.06 * (1.2 - ctrl)
	if _human_side(p.team):
		chance *= 0.4
	if chance <= 0.0 or rng.randf() >= chance:
		return false
	var dirv := (flat(ball.vel).normalized() * 0.6 + p.forward() * 0.4).normalized()
	ball.vel = dirv * rng.randf_range(2.5, 4.5) + Vector3.UP * 0.8
	pass_target = null
	last_touch = p
	p.touch_cd = 0.3
	_path_frame = -1
	sfx.play("soft", -12)
	return true

func _steal_checks() -> void:
	# Hareket halindeki top sahibine çok yakın rakip omuz omuza mücadelede topu kapabilir.
	if holder == null or holder.role == "GK" and keeper_hold > 0.0 or holder.evade_t > 0.0:
		return
	for o in teams[1 - holder.team]:
		if o.busy() or is_human(o):
			continue
		var d: float = dist2d(o.position, ball.position)
		if d < 0.55 and rng.randf() < 0.006 * o.stat("defending") * (1.0 if _human_side(o.team) else float(diff.tackle) * 2.0 * (0.2 if _human_side(holder.team) else 1.0)):
			_gain(o)
			return

func _frame_collisions() -> void:
	var b := ball
	for sx in [-1.0, 1.0]:
		var x: float = sx * HX
		# Direkler
		for z in [-GOAL_W, GOAL_W]:
			var dx: float = b.position.x - x
			var dz: float = b.position.z - z
			var dd: float = sqrt(dx * dx + dz * dz)
			if dd < Ball.R + 0.06 and b.position.y < GOAL_H:
				var n := Vector3(dx, 0, dz) / maxf(dd, 0.001)
				b.vel = b.vel - n * (2.0 * b.vel.dot(n)) * 0.85
				b.position = Vector3(x, b.position.y, z) + n * (Ball.R + 0.07)
				keeper_plan.clear()
				_path_frame = -1
				sfx.play("post", -2)
				sfx.play("ooh", -4.0)
				commentary("Direkten döndü!")
				hud.banner("DİREK!", 0.9)
		# Üst direk
		var dx2: float = b.position.x - x
		var dy2 := b.position.y - GOAL_H
		var d2 := sqrt(dx2 * dx2 + dy2 * dy2)
		if d2 < Ball.R + 0.06 and absf(b.position.z) < GOAL_W:
			var n2 := Vector3(dx2, dy2, 0) / maxf(d2, 0.001)
			b.vel = b.vel - n2 * (2.0 * b.vel.dot(n2)) * 0.85
			b.position = Vector3(x, GOAL_H, b.position.z) + n2 * (Ball.R + 0.07)
			keeper_plan.clear()
			_path_frame = -1
			sfx.play("post", -2)
			sfx.play("ooh", -4.0)
			hud.banner("ÜST DİREK!", 0.9)
		# File
		if absf(b.position.x) > HX and signf(b.position.x) == sx and absf(b.position.z) < GOAL_W and b.position.y < GOAL_H:
			var back := HX + 2.1
			if absf(b.position.x) > back:
				b.position.x = sx * back
				b.vel.x *= -0.15
				b.vel *= 0.35
				sfx.play("net", -4)
			if absf(b.position.z) > GOAL_W - Ball.R:
				b.vel.z *= -0.2
			if b.position.y > GOAL_H - Ball.R:
				b.vel.y = -absf(b.vel.y) * 0.2

func _rules() -> void:
	var b := ball.position
	if state != "play":
		return
	# Gol
	if absf(b.x) > HX + Ball.R and absf(b.z) < GOAL_W - Ball.R * 0.5 and b.y < GOAL_H - Ball.R * 0.5:
		var side := signf(b.x)
		var scoring_team := 0 if side == dir_of(0) else 1
		_goal(scoring_team)
		return
	if shootout and (absf(b.z) > HZ + Ball.R or absf(b.x) > HX + Ball.R):
		_so_result(false)
		return
	if absf(b.z) > HZ + Ball.R:
		var team := 1 - (last_touch.team if last_touch else 0)
		_whistle_out("throw_in", team, Vector3(clampf(b.x, -HX + 0.5, HX - 0.5), 0, signf(b.z) * HZ))
		return
	if absf(b.x) > HX + Ball.R:
		var side2 := signf(b.x)
		var defending := 0 if side2 == -dir_of(0) else 1
		var lt := last_touch.team if last_touch else defending
		if lt == defending:
			_whistle_out("corner", 1 - defending, Vector3(side2 * (HX - 0.3), 0, signf(b.z) * (HZ - 0.3)))
		else:
			_whistle_out("goal_kick", defending, Vector3(side2 * (HX - 5.5), 0, signf(b.z) * 4.5))

func _whistle_out(kind: String, team: int, pos: Vector3) -> void:
	state = "out"
	state_t = 0.0
	holder = null
	shot_live = false
	set_meta("pending", [kind, team, pos])
	if kind == "corner":
		commentary("Korner kazandı %s." % team_data[team].short)

func _goal(team: int) -> void:
	if shootout:
		var gs2 := signf(ball.position.x)
		Stadium.net_hit(stadium_st, Vector3(gs2 * (HX + Stadium.GOAL_D * 0.85), clampf(ball.position.y, 0.3, 2.2), clampf(ball.position.z, -3.4, 3.4)), 0.35)
		_so_result(true)
		return
	state = "goal"
	state_t = 0.0
	_mark_shot(team, "goal")
	_count_on_target(team)
	score[team] += 1
	half_stats.goals += 1
	var scorer := last_touch
	var own := scorer != null and scorer.team != team
	var minute := int(game_time / 60.0) + 1
	var who := scorer.pname if scorer else "?"
	var assist := ""
	if scorer and not own:
		scorer.goals += 1
		if scorer.assist_from != null and is_instance_valid(scorer.assist_from) and game_time - scorer.assist_t < 25.0 * time_rate:
			scorer.assist_from.assists += 1
			assist = scorer.assist_from.pname
	scorers.append({"team": team, "name": who + (" (k.k.)" if own else ""), "minute": minute, "assist": assist})
	hud.goal_banner(team_data[team].short, who + (" (KK)" if own else ""), minute)
	hud.update_score()
	sfx.set_excitement(1.0)
	sfx.play("net", 0)
	sfx.play("goal", 0.0 if team == 0 else -7.0)
	GS.buzz("concede" if human_team >= 0 and team != human_team else "goal")
	var gs := signf(ball.position.x) if absf(ball.position.x) > 1.0 else (1.0 if dir_of(team) > 0.0 else -1.0)
	Stadium.net_hit(stadium_st, Vector3(gs * (HX + Stadium.GOAL_D * 0.85), clampf(ball.position.y, 0.3, 2.2), clampf(ball.position.z, -3.4, 3.4)), clampf(ball.vel.length() * 0.025, 0.2, 0.55))
	Stadium.goal_flash(stadium_st, team_data[team].shirt)
	_update_screens()
	celebrate_player = null if own else scorer
	if celebrate_player:
		celebrate_player.cel_kind = ["cel_run", "cel_slide", "cel_jump", "cel_point", "cel_plane", "cel_fist", "cel_kulak", "cel_arma", "cel_kucak"][rng.randi() % 9]
		celebrate_player.play("celebrate")
	for q in teams[1 - team]:
		if q.role != "GK" and rng.randf() < 0.5:
			q.play("dejected")
	var line: String
	if own:
		line = "Kendi kalesine! %s talihsiz bir dokunuş yaptı." % (_surname(scorer) if scorer else "")
	else:
		var sn2: String = _surname(scorer) if scorer else str(team_data[team].short)
		line = ["GOOOL! %s ağları havalandırdı!" % sn2, "GOOOL! %s affetmedi!" % sn2, "Muhteşem gol! %s!" % sn2, "GOOOL! Tribünler ayakta, %s!" % sn2][rng.randi() % 4]
		if assist != "":
			line += " Pası veren %s." % assist
	line += " Skor %d - %d." % [score[0], score[1]]
	commentary(line, true)
	kickoff_team = 1 - team

func _update_screens() -> void:
	var mins := int(game_time / 60.0)
	var top := "%s  %d - %d  %s" % [team_data[0].short, score[0], score[1], team_data[1].short]
	Stadium.set_screens(stadium_st, top, "%02d:%02d" % [mins, int(game_time) % 60])

# ---------------------------------------------------------------- akış
func _process(delta: float) -> void:
	if not get_tree().paused:
		Stadium.tick(stadium_st, delta)
		_hiz_uygula()
		_interp_apply()
		_cull_poses()
		hud.cine(state in ["intro", "replay", "goal", "halftime", "fulltime", "et_break"])
		_yakin_tribun()

# ---------------------------------------------------------------- görsel ara değerleme
## Oyun mantığı 60 Hz fizik adımında; telefon 60 FPS tutturamayınca bir karede 0, 1 ya da 2 adım işlenir ve görüntü
## sarsılır/takılır. Oyuncu, top ve kamera son iki adım arasında kare anına göre ara değerlenerek çizilir; bir sonraki
## fizik adımı başında mantıksal konumlar geri yüklenir (o arada başka kod taşıdıysa ona dokunulmaz).
var _ip_cam_prev := Transform3D()
var _ip_cam_cur := Transform3D()
var _ip_cam_vis := Transform3D()
var _ip_ball_prev := Vector3.ZERO
var _ip_ball_cur := Vector3.ZERO
var _ip_ball_vis := Vector3.INF
var _ip_ready := false

var _tracked_bodies: Array = []
func _ip_bodies() -> Array:
	# Saha kadrosu ancak ihraçta değişir. Aynı listeyi kamera ve poz güncellemeleri paylaşır.
	if _tracked_bodies.size() != players.size() + yan_hakem.size() + int(referee != null):
		_tracked_bodies = players.duplicate()
		if referee: _tracked_bodies.append(referee)
		_tracked_bodies.append_array(yan_hakem)
	return _tracked_bodies

func _interp_restore() -> void:
	if not _ip_ready:
		return
	if camera and camera.transform.is_equal_approx(_ip_cam_vis):
		camera.transform = _ip_cam_cur
	if ball and ball.position == _ip_ball_vis:
		ball.position = _ip_ball_cur
	for p in _ip_bodies():
		if p.position == p.ip_vis:
			p.position = p.ip_cur

func _interp_record() -> void:
	if camera:
		_ip_cam_prev = _ip_cam_cur if _ip_ready else camera.transform
		_ip_cam_cur = camera.transform
		_ip_cam_vis = _ip_cam_cur
	if ball:
		_ip_ball_prev = _ip_ball_cur if _ip_ready else ball.position
		_ip_ball_cur = ball.position
		_ip_ball_vis = _ip_ball_cur
	for p in _ip_bodies():
		p.ip_prev = p.ip_cur if (_ip_ready and p.ip_vis != Vector3.INF) else p.position
		p.ip_cur = p.position
		p.ip_vis = p.ip_cur
	_ip_ready = true

func _interp_apply() -> void:
	if not _ip_ready or Engine.time_scale < 0.99:
		return
	var f := Engine.get_physics_interpolation_fraction()
	if camera and camera.transform.is_equal_approx(_ip_cam_cur) and _ip_cam_prev.origin.distance_to(_ip_cam_cur.origin) < 6.0:
		camera.transform = _ip_cam_prev.interpolate_with(_ip_cam_cur, f)
		_ip_cam_vis = camera.transform
	if ball and ball.position == _ip_ball_cur and _ip_ball_prev.distance_to(_ip_ball_cur) < 3.0:
		ball.position = _ip_ball_prev.lerp(_ip_ball_cur, f)
		_ip_ball_vis = ball.position
		ball.goster(f)
	for p in _ip_bodies():
		if p.position == p.ip_cur and p.ip_prev.distance_to(p.ip_cur) < 1.5:
			p.position = p.ip_prev.lerp(p.ip_cur, f)
			p.ip_vis = p.position

## 3.11: ekran dışındaki oyuncunun iskeleti her karede yeniden kurulmaz (ekrana girdiği karede güncellenir).
## Gerçek güneş gölgesi açıkken pay geniş tutulur: ekran dışındaki oyuncunun gölgesi ekrana düşebilir.
func _cull_poses() -> void:
	if camera == null or not is_instance_valid(camera):
		return
	var planes := camera.get_frustum()
	var r := 8.0 if Stadium.real_sun_shadow(GS.quality) else 3.0
	var tk := tan(deg_to_rad(camera.fov) * 0.5)
	for p in _ip_bodies():
		var c: Vector3 = p.position + Vector3(0, 1.0, 0)
		var vis := true
		for pl in planes:
			if pl.distance_to(c) > r:
				vis = false
				break
		p.on_screen = vis
		# 3.33: ayrıntılı gövde ve kafa uzaklığa değil ekrandaki boya göre seçilir: kafa en az ~35 piksel olunca (yakın çekim, tören)
		var boy := camera.global_position.distance_to(c) * tk
		# havadan çekimde birkaç oyuncunun ayrıntılı takımı önceden çizilir: gölgelendiriciler yakın çekime hazır olsun (ilk karelerde kararma)
		var isin: bool = state == "intro" and p.index < 4 and state_t < 3.2
		var detail := [0.88, 1.0, 1.12][clampi(GS.quality, 0, 2)] as float
		p.model.yakin(vis and boy < (3.7 if p.model.yakin_mi else 3.3) * detail or isin, isin, boy > (8.5 if p.model.uzak_mi else 9.0) * detail)
		# 3.31: yüz ifadesi ve kumaş dalgası yalnız yüzü seçilecek kadar yakın çekimde
		p.model.near_cam = p.model.yakin_mi

## 3.33: akıcılık yöneticisi (perf.gd) çözünürlüğü sonuna kadar indirdiği halde yavaşsa buradan özellik kapatır; sahne
## yeniden kurulmaz. Değişiklik oyun durduğunda (taç, korner, gol) yapılır ki göze çarpmasın.
## 3.34: yayın kamerasında yakın kenarın panoları, kulübesi ve seyircisi görüntüyü kapatmasın (ve işlenmesin)
var _yakin_gor := true
const YAKIN_KES := 46.0
const YAY_Y := 41.0
const YAY_Z := 76.0
const YAY_X := 37.0
const YAY_FOV := 20.0
var cam_yay := Vector3.INF
func _yakin_tribun() -> void:
	# oyunun durumuna değil kameranın duruşuna bakılır: top taca/kornere çıkınca ("out") tribün geri gelip ekranı karartıyordu
	var on := not (cam_mode == 0 and absf(camera.position.z - YAY_Z) < 0.01 and absf(camera.position.y - YAY_Y) < 0.01)
	if on != _yakin_gor:
		_yakin_gor = on
		Stadium.yakin_goster(stadium_st, on)
	# 3.35: taç çizgisinde kamera yakın tribünün içine kadar geriler; koltuk ve basamaklar tek ağ olduğundan yakın kesme düzlemi
	# ekranın altındaki çimin (30 m) hemen önüne alınır (eskiden korner ve taçta ekran ~0.8 sn kararıyordu)
	camera.near = 0.08 if on else YAKIN_KES
	# korner kamerası tribünün içinden bakar: önündeki duvar yakın düzlemle kesilir, panoların sırtı çizilmez
	var kose := on and state == "restart" and restart_kind == "corner" and absf(camera.position.z) > HZ + 3.0
	if kose:
		camera.near = 5.55
	(stadium_st.pano_arka0 as Node3D).visible = not kose
	(stadium_st.pano_arka1 as Node3D).visible = on and not kose

var _hiz_oz := 0
var _hiz_ist := 0
func hiz_ozellik(k: int) -> void:
	_hiz_ist = k

func _hiz_uygula() -> void:
	if _hiz_ist == _hiz_oz or state == "play" and state_t > 0.2:
		return
	_hiz_oz = _hiz_ist
	stadium_st.sun.shadow_enabled = Stadium.real_sun_shadow(GS.quality) and _hiz_oz < 1
	if stadium_st.has("fans_mm"):
		for mm in stadium_st.fans_mm:
			mm.visible_instance_count = int(mm.instance_count * 0.55) if _hiz_oz >= 2 else -1

func _leaving_update(delta: float) -> void:
	for p in leaving.duplicate():
		var to := flat(p.get_meta("exit") - p.position)
		if to.length() < 0.6:
			leaving.erase(p)
			p.queue_free()
			continue
		p.vel = to.normalized() * 2.2
		p.position += p.vel * delta
		p.turn_toward(to, 5.0, delta)
		p.tick(delta)

func _online_local_stick() -> Vector2:
	var v := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if hud and hud.touch_stick.length() > 0.08: v = hud.touch_stick
	return v.limit_length()

func _net_vec(v: Vector3) -> Array:
	return [snappedf(v.x, 0.01), snappedf(v.y, 0.01), snappedf(v.z, 0.01)]

func _net_read(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))

func _net_id(p: Footballer) -> String:
	return str(p.name) if is_instance_valid(p) else ""

func _net_player(id: String) -> Footballer:
	return get_node_or_null(NodePath(id)) as Footballer if not id.is_empty() else null

func _online_pack() -> Dictionary:
	var roster := []
	# Absolute scene node ids survive substitution; absent sent-off players hide on guest.
	for p in _ip_bodies():
		if not is_instance_valid(p): continue
		roster.append([_net_id(p), _net_vec(p.position), _net_vec(p.vel), snappedf(p.facing, 0.001), p.anim, snappedf(p.anim_t, 0.01), snappedf(p.phase, 0.01), p.anim_side, p.stamina, p.energy, p.pname, p.number, p.sent_off, p.kick_kind, p.dive_kind, p.cel_kind, p.windup])
	var result := {"state": state, "st": state_t, "clock": game_time, "half": half, "score": score, "added": added, "dir": attack_dir, "players": roster,
		"ball": _net_vec(ball.position), "bv": _net_vec(ball.vel), "camera": _net_vec(camera.position), "rot": _net_vec(camera.rotation), "fov": camera.fov,
		"holder": _net_id(holder), "controlled": [_net_id(seat_player(0)), _net_id(seat_player(1))], "restart": restart_kind, "restart_team": restart_team,
		"taker": _net_id(restart_taker), "charge": [_seat_value(0, "charge"), _seat_value(1, "charge")], "charging": [_seat_value(0, "charging"), _seat_value(1, "charging")]}
	if state == "fulltime": result["result"] = GS.last_result
	return result

func _online_receive(s: Dictionary) -> void:
	if not s.has_all(["players", "state", "score", "ball", "camera", "clock", "controlled"]): return
	if s.players is not Array or s.players.size() > 25: return
	_net_target = s

func _online_guest(delta: float) -> void:
	if _net_target.is_empty() or not net.paired: return
	var s := _net_target
	var blend := 1.0 - exp(-delta * 22.0)
	var previous := state
	state = str(s.state)
	state_t = float(s.st)
	game_time = float(s.clock)
	half = clampi(int(s.half), 1, 4)
	added = s.added.duplicate()
	attack_dir = s.dir.duplicate()
	var new_score := [int(s.score[0]), int(s.score[1])]
	if new_score != score:
		score = new_score
		hud.update_score()
	restart_kind = str(s.restart)
	restart_team = int(s.restart_team)
	restart_taker = _net_player(str(s.taker))
	holder = _net_player(str(s.holder))
	for side in 2:
		_seat_set(side, "controlled", _net_player(str(s.controlled[side])))
		_seat_set(side, "charge", float(s.charge[side]))
		_seat_set(side, "charging", str(s.charging[side]))
	var seen := {}
	for a in s.players:
		var p := _net_player(str(a[0]))
		if p == null: continue
		seen[p] = true
		p.visible = not bool(a[12])
		p.sent_off = bool(a[12])
		if p.pname != str(a[10]) and p.team in [0, 1]:
			# Match host and guest use the same exact bundled roster.
			for d in Teams.squad(GS.home_team if p.team == 0 else GS.away_team):
				if str(d.name) == str(a[10]) and int(d.number) == int(a[11]):
					p.replace_identity(d)
					break
		var target := _net_read(a[1])
		p.position = target if p.position.distance_to(target) > 6.0 or previous != state else p.position.lerp(target, blend)
		p.vel = _net_read(a[2])
		p.facing = lerp_angle(p.facing, float(a[3]), blend)
		p.anim = str(a[4])
		p.anim_t = float(a[5])
		p.phase = float(a[6])
		p.anim_side = float(a[7])
		p.stamina = float(a[8])
		p.energy = float(a[9])
		p.kick_kind = str(a[13])
		p.dive_kind = str(a[14])
		p.cel_kind = str(a[15])
		p.windup = float(a[16])
		p.tick(delta)
	for p in _ip_bodies():
		if is_instance_valid(p) and not seen.has(p): p.visible = false
	var b := _net_read(s.ball)
	ball.position = b if ball.position.distance_to(b) > 3.0 or previous != state else ball.position.lerp(b, blend)
	ball.vel = _net_read(s.bv)
	ball.goster(1.0)
	var c := _net_read(s.camera)
	camera.position = c if camera.position.distance_to(c) > 6.0 or previous != state else camera.position.lerp(c, blend)
	var rot := _net_read(s.rot)
	camera.rotation = rot
	camera.fov = float(s.fov)
	hud.refresh(delta)
	if state == "fulltime" and s.has("result") and not _net_result_done:
		_net_result_done = true
		hud.show_results(s.result)

func _online_tick(delta: float) -> void:
	# No silent bot takeover: either connection missing freezes authoritative match.
	if not net.game_ready():
		Engine.time_scale = 1.0
		return
	if net.seat == 1:
		net.capture_local(_online_local_stick())
		_online_guest(delta)
		return
	_interp_restore()
	_physics_step(delta)
	# Snapshots are canonical authoritative state, before interpolation alters coordinates.
	if net.snapshot_due(): net.send_snapshot(_online_pack())
	_interp_record()
	net.flush_remote_edges()

func _physics_process(delta: float) -> void:
	if online:
		_online_tick(delta)
		return
	_interp_restore()
	if not local_two or GS.pads_ready():
		_physics_step(delta)
	else:
		for side in 2:
			_seat_set(side, "charging", "")
			_seat_set(side, "buffered", "")
			_seat_set(side, "slide_wait", -1.0)
	_interp_record()
	if local_two:
		GS.flush_pad_edges()

func _physics_step(delta: float) -> void:
	if get_tree().paused:
		return
	_leaving_update(delta)
	state_t += delta
	commentary_cd -= delta
	if state != "replay" and state != "intro":
		_referee_update(delta)
	match state:
		"intro":
			_intro_step(delta)
			return
		"replay":
			_replay_step(delta)
			return
		"halftime", "fulltime", "et_break":
			_idle_players(delta)
			_camera(delta)
			if state == "halftime" and (state_t > 7.0 or (state_t > 1.2 and (dokunuldu or _any_just("pass_ball")))):
				dokunuldu = false
				hud.halftime_hide()
				_start_half(half + 1)
			elif state == "et_break" and state_t > 3.0:
				if half >= 4:
					_start_shootout()
				else:
					_start_half(half + 1)
			return
		"foul":
			_foul_update(delta)
			hud.refresh(delta)
			return
		"so_result":
			_idle_players(delta)
			ball.step(delta)
			_frame_collisions()
			_camera(delta)
			if state_t > 1.8:
				_next_pen()
			return
		"out":
			_ai_update(delta)
			_move_all(delta)
			ball.step(delta)
			_camera(delta)
			if state_t > 0.85:
				var pend: Array = get_meta("pending")
				_begin_restart(pend[0], pend[1], pend[2])
			return
		"goal":
			Engine.time_scale = 0.45 if state_t < 1.0 else 1.0
			ball.step(delta)
			_frame_collisions()
			# Gol sonrası top ağın içinde kalır (çok hızlı top ağın kenarından kaçıp sahanın dışına yuvarlanıyordu)
			if absf(ball.position.x) > HX:
				var bp := ball.position
				var cl := Vector3(clampf(bp.x, -(HX + Stadium.GOAL_D - 0.15), HX + Stadium.GOAL_D - 0.15), clampf(bp.y, Ball.R, GOAL_H - 0.1), clampf(bp.z, -(GOAL_W - 0.15), GOAL_W - 0.15))
				if not cl.is_equal_approx(bp):
					ball.position = cl
					ball.vel *= 0.2
			if celebrate_player:
				var corner := Vector3(dir_of(celebrate_player.team) * HX * 0.92, 0, signf(celebrate_player.position.z + 0.01) * HZ * 0.85)
				var to := flat(corner - celebrate_player.position)
				celebrate_player.vel = celebrate_player.vel.move_toward(to.normalized() * 6.0 if to.length() > 2.0 else Vector3.ZERO, 12.0 * delta)
				celebrate_player.turn_toward(celebrate_player.vel, 6.0, delta)
			_idle_players(delta, celebrate_player)
			if celebrate_player:
				var k2 := 0
				for q in teams[celebrate_player.team]:
					if q == celebrate_player or q.role == "GK" or k2 >= 3:
						continue
					var tq := flat(celebrate_player.position - q.position)
					if tq.length() < 26.0:
						k2 += 1
						q.vel = q.vel.move_toward(tq.normalized() * 6.5 if tq.length() > 2.2 else Vector3.ZERO, 12.0 * delta)
						q.position += q.vel * delta
						q.turn_toward(tq, 6.0, delta)
						if tq.length() < 3.0 and q.anim != "celebrate":
							q.cel_kind = "cel_join"
							q.play("celebrate")
			_camera(delta)
			if state_t > 3.2:
				Engine.time_scale = 1.0
				_start_replay()
			return
	if state == "restart":
		_restart_update(delta)
		_idle_players(delta, restart_taker if restart_taker and restart_taker.team != human_team else null)
		if restart_taker:
			restart_taker.tick(delta)
		_camera(delta)
		hud.refresh(delta)
		return
	# Oyun
	if shootout:
		_shootout_play(delta)
		return
	game_time += delta * time_rate
	if holder:
		stats.poss[holder.team] += delta
	if local_two:
		# Alternate first move each physics frame to avoid a fixed-seat advantage.
		for side in ([0, 1] if Engine.get_physics_frames() % 2 == 0 else [1, 0]):
			var previous := _seat_enter(side)
			_human_update(delta)
			_seat_leave(previous)
	elif human_team >= 0:
		_human_update(delta)
	_ai_update(delta)
	_haz_adim(delta)
	_move_all(delta)
	_ball_update(delta)
	_advantage_update(delta)
	if state != "play":
		return
	if not wall.is_empty() and state_t > 2.0:
		_clear_wall()
	if pen_active and (state_t > 3.0 or not shot_live and state_t > 0.6):
		pen_active = false
	_rules()
	_camera(delta)
	_record(delta)
	hud.refresh(delta)
	if crowd_mat:
		crowd_mat.set_shader_parameter("excite", sfx.excitement)
	if stadium_st.has("crowd_volume"):
		stadium_st.crowd_volume.set_shader_parameter("excite", sfx.excitement)
	screen_t -= delta
	if screen_t <= 0.0:
		screen_t = 1.0
		_update_screens()
	var danger := smoothstep(21.0, 49.0, absf(ball.position.x)) * (1.0 - 0.45 * smoothstep(8.0, 32.0, absf(ball.position.z)))
	if holder and holder.role == "GK": danger *= 0.22
	var late := smoothstep(4200.0, 5370.0, game_time) if absi(score[0] - score[1]) <= 1 else 0.0
	sfx.set_play(danger, late, ball.position.z, shot_live)
	var h_end := half_end(half)
	if game_time >= h_end - 60.0 and added[half - 1] <= 0:
		_announce_added()
	if game_time >= h_end + added[half - 1] * 60.0 and state == "play" and not (absf(ball.position.x) > HX - 18.0 and shot_live):
		_end_half()

# ---- 3.33 ıslak zemin sıçraması (yalnız yağmurda; bkz. islak.gd)
var su: Islak = null
var _su_t := 0.0
func _su_dokunus(p: Vector3, v: Vector3, n: int, guc: float) -> void:
	if su:
		su.sic(p, v * 0.55, n, guc, n > 4)

func _su_carpma(p: Vector3, v: Vector3, vy: float) -> void:
	if su:
		su.sic(p, v * 0.5, int(clampf(5.0 + vy * 3.0, 5.0, 26.0)), clampf(vy * 0.42, 0.8, 3.0))
		su.halka(p, clampf(0.35 + vy * 0.09, 0.35, 0.9))

func _su_adim(delta: float) -> void:
	if su == null:
		return
	su.ilerle(delta)
	_su_t -= delta
	var tik := _su_t <= 0.0
	if tik:
		_su_t = 0.05
	var bs := flat(ball.vel).length()
	if tik and bs > 4.0 and ball.position.y + ball.hop < Ball.R + 0.05 and state != "goal":
		# hızlı yerden top arkasında ince su çizgisi bırakır
		su.sic(ball.position - flat(ball.vel).normalized() * 0.1, flat(ball.vel) * 0.45, 1 if bs < 10.0 else 3, clampf(bs * 0.1, 0.6, 2.0), bs > 13.0)
		if bs > 8.0:
			su.iz(ball.position, ball.vel, 0.2, 1.6)
	for p in players:
		if not p.on_screen:
			continue
		var v := flat(p.vel)
		var sp := v.length()
		if p.anim == "slide" and p.anim_t < 0.6 and sp > 1.5:
			if tik:
				su.sic(p.position + p.forward() * 0.75, v * 0.7, 9, 2.9)
				su.iz(p.position + p.forward() * 0.3, v, 0.5, 5.0)
			continue
		var f := int(floor(p.phase / PI))
		if f != p.su_adim:
			p.su_adim = f
			if sp > 3.0 and dist2d(p.position, cam_focus) < 26.0:
				var yan := p.forward().cross(Vector3.UP) * (0.13 if f % 2 == 0 else -0.13)
				su.sic(p.position + yan, v * 0.35 - p.forward() * 0.5, 2 if sp < 6.0 else 3, clampf(sp * 0.2, 0.7, 1.7), sp > 6.5)

func _move_all(delta: float) -> void:
	_su_adim(delta)
	for p in players:
		if p.anim == "slide":
			_slide_contact(p)
		var spd := flat(p.vel).length()
		p.energy = maxf(0.25, p.energy - delta * time_rate * 1.4e-4 * (0.5 + spd / 8.0) * (1.35 - p.stat("stamina")))
		p.stamina = minf(p.stamina, 0.35 + 0.65 * p.energy)
		p.position += p.vel * delta
		p.position.y = 0.0
		p.position.x = clampf(p.position.x, -HX - 3.0, HX + 3.0)
		p.position.z = clampf(p.position.z, -HZ - 2.5, HZ + 2.5)
	_temas(delta)
	var glance := ball.position + ball.vel * 0.095
	for p in players:
		p.look_on = state == "play" and p.anim not in ["dive", "fall", "slide"]
		if p.look_on:
			if p == holder:
				# Pas öncesi başını kaldır, top sürerken kısa aralıklarla ayağını kontrol et.
				if preview_owner == p and is_instance_valid(preview_receiver):
					p.look_target = preview_receiver.position + Vector3.UP * 1.25
				else:
					var head_up := 0.5 + 0.5 * sin(p.phase * 0.48)
					p.look_target = ball.position + p.forward() * (0.65 + 4.5 * head_up) + Vector3.UP * head_up
			else:
				p.look_target = glance
		p.tick(delta)

## 3.36 gövde teması: oyuncular iç içe geçmez. Rakipler omuz omuza (yan yana ~0.75 m, önde/arkada ~0.95 m) durur; üstüne yürüyen
## hızını kaybeder, güçlü olan yerini korur, ikisi de birbirine yaslanır (PlayerModel._omuz_pose). Takım arkadaşları 0.85 m aralık bırakır.
func _temas(delta: float) -> void:
	var oyun := state == "play"
	for i in players.size():
		var a := players[i]
		a.hazir = 1.0 if oyun and a.role != "GK" else 0.0
		if oyun and a.role != "GK" and absf(a.vel.x) + absf(a.vel.z) < 0.6 and dist2d(a.position, ball.position) > 42.0:
			a.hazir = 0.0      # 3.38: top öbür uçtayken savunmacı dinlenir
			a.bekle = 1
		for j in range(i + 1, players.size()):
			var b := players[j]
			var dx := a.position.x - b.position.x
			var dz := a.position.z - b.position.z
			var d2 := dx * dx + dz * dz
			if d2 > 1.44 or d2 < 0.0001:
				continue
			var d := sqrt(d2)
			var n := Vector3(dx / d, 0, dz / d)                 # b'den a'ya
			var yere := a.anim in ["slide", "fall", "dive"] or b.anim in ["slide", "fall", "dive"]
			var rakip := a.team != b.team
			var R := 0.7 if yere else 0.85
			if rakip and not yere:
				# yan yana daha yakın, biri öbürünün önünde/arkasındayken bacaklar girmesin diye daha uzak
				R = 0.74 + 0.22 * maxf(absf(n.dot(a.forward())), absf(n.dot(b.forward())))
			# güç: fizik + hız + top sahibinin gövdeyi araya koyması
			var ga := 0.5
			if rakip:
				ga = clampf(0.5 + (a.stat("physical") - b.stat("physical")) * 0.7 + (0.12 if a == holder else 0.0) - (0.12 if b == holder else 0.0), 0.22, 0.78)
			if d < R:
				var push := (R - d) * minf(1.0, 14.0 * delta + 0.12)
				a.position += n * push * (1.0 - ga)
				b.position -= n * push * ga
				if d < 0.6:                                      # üst üste binme hiç kalmaz
					a.position += n * (0.6 - d) * 0.5
					b.position -= n * (0.6 - d) * 0.5
			if not rakip or yere or not oyun:
				continue
			var yk := -(a.vel - b.vel).dot(n)                       # yaklaşma hızı
			if yk > 0.0 and d < R + 0.06:
				a.vel += flat(n) * yk * (1.0 - ga)
				b.vel -= flat(n) * yk * ga
			if d < R + 0.2 and (a == holder or b == holder or holder == null and dist2d(a.position, ball.position) < 2.2):
				var g := clampf((R + 0.2 - d) / 0.22, 0.0, 1.0)
				for q in [a, b]:
					var ke: Vector3 = n if q == b else -n           # q'dan rakibe
					var f: Vector3 = q.forward()
					var t := Vector2(ke.dot(Vector3(f.z, 0, -f.x)), ke.dot(f)) * g
					if t.length() > q.temas.length():
						q.temas = t

func _idle_players(delta: float, except: Footballer = null) -> void:
	for p in players:
		if p != except and p != restart_taker and not wall.has(p):
			p.bekle = 1
			p.hazir = 0.0
		if p == except:
			p.position += p.vel * delta
			p.tick(delta)
			continue
		if state == "restart" and wall.has(p):
			p.vel = Vector3.ZERO
			p.stance = PlayerModel.ST_HOLD
			p.turn_toward(flat(ball.position - p.position), 6.0, delta)
			p.tick(delta)
			continue
		if state == "restart" and p != restart_taker:
			var tgt := formation_pos(p) if restart_kind in ["throw_in", "free_kick", "goal_kick"] else p.position
			if restart_kind in ["throw_in", "free_kick", "goal_kick"] and p.role != "GK":
				var to := flat(tgt - p.position)
				p.vel = p.vel.move_toward(to.normalized() * minf(to.length(), 5.0) if to.length() > 0.5 else Vector3.ZERO, 12.0 * delta)
				p.position += p.vel * delta
				p.turn_toward(p.vel if p.vel.length() > 0.5 else flat(ball.position - p.position), 5.0, delta)
				if p.team != restart_team and dist2d(p.position, ball.position) < 2.5:
					p.position = ball.position + flat(p.position - ball.position).normalized() * 2.5
				p.position.y = 0
				p.tick(delta)
				continue
			p.vel = Vector3.ZERO
			p.turn_toward(flat(ball.position - p.position), 4.0, delta)
		else:
			p.vel = p.vel.move_toward(Vector3.ZERO, 8.0 * delta)
			p.position += p.vel * delta
			p.position.y = 0
		if p != restart_taker:
			p.tick(delta)

func half_end(h: int) -> float:
	return [HALF_GAME, HALF_GAME * 2.0, HALF_GAME * 2.0 + 900.0, HALF_GAME * 2.0 + 1800.0][clampi(h, 1, 4) - 1]

func _announce_added() -> void:
	var et := half >= 3
	var n: float = 1 + half_stats.goals * 0.5 + half_stats.fouls * 0.12 + half_stats.subs * 0.35 + half_stats.cards * 0.3 + rng.randf_range(0.0, 1.4)
	added[half - 1] = clampi(roundi(n), 1, 2 if et else 6)
	hud.added_time(added[half - 1])
	commentary("Dördüncü hakem %d dakika uzatma gösterdi." % added[half - 1])

func _end_half() -> void:
	sfx.play("whistle_long", -4)
	holder = null
	shot_live = false
	_clear_wall()
	var draw: bool = score[0] == score[1]
	if half == 1:
		state = "halftime"
		state_t = 0.0
		hud.banner("", 0.0)
		hud.halftime_show("İLK YARI SONA ERDİ", [team_data[0].name, team_data[1].name], score, _stat_rows())
		commentary("İlk yarı sona erdi. %s %d, %s %d." % [team_data[0].name, score[0], team_data[1].name, score[1]], true)
	elif half == 2 and draw and match_kind == "cup":
		state = "et_break"
		state_t = 0.0
		hud.banner("UZATMALARA GİDİLİYOR", 3.0)
		commentary("Eşitlik bozulmadı, uzatmalar oynanacak.", true)
	elif half == 3:
		state = "et_break"
		state_t = 0.0
		hud.banner("UZATMALARIN İLK YARISI BİTTİ", 2.5)
	elif half == 4 and draw and match_kind == "cup":
		state = "et_break"
		state_t = 0.0
		hud.banner("PENALTI ATIŞLARI", 3.0)
		commentary("Kazanan penaltılarla belli olacak!", true)
	else:
		_finish()

func _pass_summary(team: int) -> String:
	var all_passes: int = stats.passes[team]
	if all_passes == 0: return "0  –"
	var percent := roundi(100.0 * stats.completed[team] / all_passes)
	return "%d  %%%d" % [all_passes, percent]

func _stat_rows() -> Array:
	var total: float = stats.poss[0] + stats.poss[1]
	var pa := roundi(stats.poss[0] / maxf(total, 0.01) * 100.0) if total > 0.0 else 50
	return [["Topla oynama", pa, 100 - pa, "%%%d" % pa, "%%%d" % (100 - pa)],
		["Şut", stats.shots[0], stats.shots[1], str(stats.shots[0]), str(stats.shots[1])],
		["İsabetli şut", stats.on_target[0], stats.on_target[1], str(stats.on_target[0]), str(stats.on_target[1])],
		["Pas  ·  İsabet", stats.passes[0], stats.passes[1], _pass_summary(0), _pass_summary(1)],
		["Korner", stats.corners[0], stats.corners[1], str(stats.corners[0]), str(stats.corners[1])],
		["Faul", stats.fouls[0], stats.fouls[1], str(stats.fouls[0]), str(stats.fouls[1])]]

func _finish(pens := []) -> void:
	state = "fulltime"
	state_t = 0.0
	shootout = false
	hud.shootout_show(false)
	var winner := 0 if score[0] > score[1] else (1 if score[1] > score[0] else -1)
	if not pens.is_empty():
		winner = 0 if pens[0] > pens[1] else 1
	var txt := "MAÇ SONA ERDİ"
	if not pens.is_empty():
		txt = "%s PENALTILARLA KAZANDI (%d-%d)" % [team_data[winner].short, pens[0], pens[1]]
	hud.banner(txt, 3.5)
	var fin := "Maç sona erdi. %s %d, %s %d." % [team_data[0].name, score[0], team_data[1].name, score[1]]
	if not pens.is_empty():
		fin = "%s penaltılarla kazandı!" % team_data[winner].name
	commentary(fin, true)
	_final_ratings(winner)
	var total: float = stats.poss[0] + stats.poss[1]
	var motm: Footballer = null
	for p in players:
		if motm == null or p.rating > motm.rating:
			motm = p
	var ratings := [[], []]
	for t in 2:
		for p in teams[t]:
			ratings[t].append({"name": p.pname, "number": p.number, "pos": p.pos_label, "rating": snappedf(p.rating, 0.1), "goals": p.goals, "assists": p.assists})
		ratings[t].sort_custom(func(a, b): return a.rating > b.rating)
	var result := {"home": team_data[0].name, "away": team_data[1].name, "home_idx": GS.home_team, "away_idx": GS.away_team,
		"score": score.duplicate(), "scorers": scorers.duplicate(), "pens": pens, "winner": winner, "kind": match_kind,
		"shots": stats.shots.duplicate(), "on_target": stats.on_target.duplicate(), "passes": stats.passes.duplicate(),
		"completed": stats.completed.duplicate(), "saves": stats.saves.duplicate(), "shot_map": shot_map.duplicate(true),
		"fouls": stats.fouls.duplicate(), "corners": stats.corners.duplicate(), "cards": cards.duplicate(), "subs": sub_log.duplicate(),
		"poss": [roundi(stats.poss[0] / maxf(total, 0.01) * 100.0), roundi(stats.poss[1] / maxf(total, 0.01) * 100.0)],
		"motm": {"name": motm.pname, "team": motm.team, "rating": snappedf(motm.rating, 0.1)} if motm else {}, "ratings": ratings,
		"et": half >= 3 and match_kind != "penalties", "comp": GS.comp, "title": GS.match_title, "human": -1 if local_two else human_team, "local_two": local_two}
	GS.last_result = result
	GS.on_match_finished(result, human_team)
	if human_team >= 0:
		for p in players:
			p.look_on = false
			if p.team == winner:
				p.cel_kind = "clap"
				p.play("celebrate")
			elif winner >= 0 and p.role != "GK":
				p.play("dejected")
	hud.show_results(result)
	finished.emit(result)

func _final_ratings(winner: int) -> void:
	for t in 2:
		var conceded: int = score[1 - t]
		for p in teams[t]:
			var m: Dictionary = p.ms
			var r: float = p.rating + p.goals * 1.0 + p.assists * 0.6 + m.pas_ok * 0.022 - (m.pas - m.pas_ok) * 0.04
			r += m.kapma * 0.15 + m.kurtaris * 0.35 + m.isabet * 0.12 - m.faul * 0.08
			if p.role in ["GK", "DEF"]:
				r += 0.6 if conceded == 0 else -0.22 * conceded
			r += 0.35 if winner == t else (-0.3 if winner == 1 - t else 0.0)
			p.rating = clampf(r, 3.0, 10.0)

func _start_half(h: int) -> void:
	half = h
	game_time = half_end(h - 1)
	half_stats = {"goals": 0, "fouls": 0, "subs": 0, "cards": 0}
	attack_dir = [-attack_dir[0], -attack_dir[1]]
	for p in players:
		p.stamina = minf(1.0, p.stamina + 0.35)
		p.energy = minf(1.0, p.energy + (0.1 if h == 2 else 0.04))
	_kickoff(1 if h == 2 else (rng.randi() % 2 if h == 3 else 1 - kickoff_team))
	hud.banner(["", "", "İKİNCİ YARI", "UZATMALAR BAŞLIYOR", "UZATMALARIN İKİNCİ YARISI"][h], 1.5)

func _second_half() -> void:
	_start_half(2)

# ---------------------------------------------------------------- penaltı atışları
func _start_shootout() -> void:
	shootout = true
	so_hist = [[], []]
	so_turn = 0
	so_first = rng.randi() % 2
	for t in 2:
		var arr: Array = teams[t].filter(func(q): return q.role != "GK")
		arr.sort_custom(func(a, b): return a.stat("shooting") > b.stat("shooting"))
		arr.append(teams[t][0])
		so_order[t] = arr
	hud.shootout_show(true)
	hud.shootout_update(so_hist, team_data)
	commentary("Penaltı atışları başlıyor. İlk atış %s takımında." % team_data[so_first].name, true)
	_next_pen()

func _so_decided() -> int:
	var a: int = so_hist[0].count(true)
	var b: int = so_hist[1].count(true)
	var ka: int = so_hist[0].size()
	var kb: int = so_hist[1].size()
	if ka <= 5 and kb <= 5:
		if a + (5 - ka) < b:
			return 1
		if b + (5 - kb) < a:
			return 0
		if ka == 5 and kb == 5 and a != b:
			return 0 if a > b else 1
		return -1
	if ka == kb and a != b:
		return 0 if a > b else 1
	return -1

func _next_pen() -> void:
	var dec := _so_decided()
	if dec >= 0:
		var pens := [so_hist[0].count(true), so_hist[1].count(true)]
		_finish(pens)
		return
	var team := so_first if so_turn % 2 == 0 else 1 - so_first
	so_turn += 1
	var order: Array = so_order[team]
	var taker: Footballer = order[so_hist[team].size() % order.size()]
	if not is_instance_valid(taker) or not teams[team].has(taker):
		taker = _front_two(team)[0]
	so_taker = taker
	attack_dir[team] = 1.0
	attack_dir[1 - team] = -1.0
	holder = null
	ball.vel = Vector3.ZERO
	ball.spin = Vector3.ZERO
	for p in players:
		p.anim = "run"
		p.stance = PlayerModel.ST_NONE
	_begin_restart("penalty", team, Vector3(HX - 11.0, Ball.R, 0), taker)
	hud.banner("%s  •  %s" % [team_data[team].short, taker.pname], 1.4)

func _so_result(goal: bool) -> void:
	if state == "so_result":
		return
	var team := restart_team
	so_hist[team].append(goal)
	state = "so_result"
	state_t = 0.0
	shot_live = false
	pen_active = false
	holder = null
	hud.shootout_update(so_hist, team_data)
	if goal:
		sfx.set_excitement(1.0)
		sfx.play("net", -2)
		sfx.play("goal", -3.0)
		GS.buzz("concede" if human_team >= 0 and team != human_team else "goal")
		Stadium.goal_flash(stadium_st, team_data[team].shirt)
		hud.banner("GOL!", 1.2)
		if so_taker:
			so_taker.cel_kind = "cel_point"
			so_taker.play("celebrate")
		commentary(["Ağları buldu!", "Soğukkanlı bir vuruş!", "Kaleciyi ters köşeye yatırdı!"][rng.randi() % 3], true)
	else:
		sfx.set_excitement(0.85)
		sfx.play("ooh", -3.0)
		hud.banner("KAÇTI!", 1.2)
		if so_taker:
			so_taker.play("dejected")
		commentary(["Kaleci kurtardı!", "Kaçırdı!", "Top dışarıda!"][rng.randi() % 3], true)

func _shootout_play(delta: float) -> void:
	var gk := keeper_of(1 - restart_team)
	_keeper_ai(gk, delta)
	if human_team >= 0 and controlled and controlled != gk and controlled != so_taker:
		controlled.vel = Vector3.ZERO
	_ball_update(delta)
	for p in players:
		if p != gk:
			p.vel = p.vel.move_toward(Vector3.ZERO, 8.0 * delta)
		p.position += p.vel * delta
		p.position.y = 0.0
		p.tick(delta)
	_camera(delta)
	hud.refresh(delta)
	if state != "play":
		return
	_rules()
	if state != "play":
		return
	if holder == gk or (state_t > 0.8 and ball.vel.length() < 1.2) or state_t > 4.5:
		_so_result(false)

# ---------------------------------------------------------------- oyuncu değişikliği
## İnsan takımı için değişiklik isteği (duraklatma menüsünden); bir sonraki duran topta yapılır.
func request_sub(out_p: Footballer, bench_i: int) -> bool:
	if out_p == null or out_p.team != human_team or subs_left[human_team] - sub_queue[human_team].size() <= 0:
		return false
	if bench_i < 0 or bench_i >= bench[human_team].size():
		return false
	for q in sub_queue[human_team]:
		if q[0] == out_p or q[1] == bench_i:
			return false
	sub_queue[human_team].append([out_p, bench_i])
	hud.banner("Değişiklik ilk duran topta yapılacak", 1.4)
	return true

func _process_subs() -> void:
	if shootout:
		return
	for t in 2:
		var q: Array = sub_queue[t]
		# Bekleyen isteklerde yedek sırası kaymasın diye büyükten küçüğe uygula
		q.sort_custom(func(a, b): return a[1] > b[1])
		for it in q:
			if is_instance_valid(it[0]) and teams[t].has(it[0]) and subs_left[t] > 0:
				_substitute(it[0], it[1])
		sub_queue[t] = []
		var auto: bool = t != human_team or GS.auto_subs
		if auto and game_time > 55.0 * 60.0 and subs_left[t] > 0 and rng.randf() < 0.35:
			_auto_subs(t)

func _auto_subs(t: int) -> void:
	var tired: Array = teams[t].filter(func(q): return q.role != "GK" and q != holder and q != restart_taker and (q.energy < 0.55 or (q.yellow > 0 and q.role == "DEF" and game_time > 70.0 * 60.0)))
	tired.sort_custom(func(a, b): return a.energy < b.energy)
	var n := 0
	for p in tired:
		if n >= 2 or subs_left[t] <= 0:
			break
		var bi := -1
		var best := -INF
		for i in bench[t].size():
			var bd: Dictionary = bench[t][i]
			if bd.role == "GK":
				continue
			var sc := float(bd.overall) + (15.0 if bd.role == p.role else 0.0)
			if sc > best:
				best = sc
				bi = i
		if bi >= 0:
			_substitute(p, bi)
			n += 1

func _substitute(p: Footballer, bi: int) -> void:
	var data: Dictionary = bench[p.team][bi]
	bench[p.team].remove_at(bi)
	var old_name := p.pname
	subs_left[p.team] -= 1
	half_stats.subs += 1
	var d := data.duplicate()
	d["slot"] = p.slot
	p.replace_identity(d)
	var minute := int(game_time / 60.0) + 1
	sub_log.append({"team": p.team, "in": data.name, "out": old_name, "minute": minute})
	hud.sub_event(p.team, data.name, old_name)
	commentary("Oyuncu değişikliği: %s çıktı, %s girdi." % [old_name, data.name])

# ---------------------------------------------------------------- tekrar
func _record(delta: float) -> void:
	rec_t += delta
	if rec_t < 1.0 / 30.0:
		return
	rec_t = 0.0
	var fr := {"ball": ball.gorunen(), "p": []}
	for p in players:
		fr.p.append([p.position, p.facing, p.pose_state()])
	replay_buf.append(fr)
	if replay_buf.size() > 180:
		replay_buf.pop_front()

func _start_replay() -> void:
	if replay_buf.size() < 30:
		_after_goal()
		return
	state = "replay"
	state_t = 0.0
	replay_i = maxf(0.0, replay_buf.size() - 125.0)
	set_meta("rep0", replay_i)
	hud.replay(true)
	hud.perde()
	for p in players:
		p.set_controlled(false)

func _replay_step(delta: float) -> void:
	replay_i += delta * 30.0 * 0.6
	var skip := state_t > 0.6 and (dokunuldu or _any_just("pass_ball") or _any_just("pause") or _any_just("shoot"))
	dokunuldu = false
	if int(get_meta("rep_shot", -1)) == 1:
		replay_i -= delta * 30.0 * 0.6 * 0.4        # ağlara gidiş de ağır
	var bitti := replay_i >= replay_buf.size() - 2
	if bitti and not skip:
		# son karede kısa bekleme: top ağda görülsün
		replay_i = replay_buf.size() - 2.01
		_rep_son += delta
	if _rep_son > 0.68:
		hud.perde_kapat()
	if _rep_son > 0.9 or skip:
		_rep_son = 0.0
		hud.replay(false)
		hud.perde()
		_after_goal()
		return
	var i := int(replay_i)
	var f := replay_i - i
	var a: Dictionary = replay_buf[i]
	var b: Dictionary = replay_buf[i + 1]
	ball.position = a.ball.lerp(b.ball, f)
	ball.sifirla_yer()
	ball.roll_visual(delta * 0.6)
	var rep_near: Footballer = null
	var rnd := 1.4
	for p in players:
		var rd := dist2d(p.position, ball.position)
		if rd < rnd:
			rnd = rd
			rep_near = p
	for k in players.size():
		var p := players[k]
		var pa: Array = a.p[k]
		var pb: Array = b.p[k]
		p.position = pa[0].lerp(pb[0], f)
		p.facing = lerp_angle(pa[1], pb[1], f)
		p.rotation.y = p.facing
		if pa[2][0] in Footballer.SKILL_ANIMS or p == rep_near:
			p.set_ball_local(ball.position)
		p.apply_state(pa[2], pb[2], f)
	# Sinematik tekrar: üç sakin çekim (yan tribünden → kale arkasından → atanı yakın plan, son bölüm ağır çekim). 3.33: kamera
	# çekim içinde yer değiştirmez, yalnız topu yumuşakça izler; bakış yerden yükselmez (yüksek topta gökyüzü ve tabela kalmasın).
	var bp := ball.position
	var r0: float = get_meta("rep0", 0.0)
	if not has_meta("rep_vurus"):
		set_meta("rep_vurus", _vurus_ani())
	# yan kamera → vuruş anında atanın yakın çekimi (ağır) → kale arkasından topun ağlara gidişi
	var vur := int(get_meta("rep_vurus"))
	var shot := 0
	if vur > 0:
		shot = 0 if replay_i < vur - 15 else (2 if replay_i < vur + 7 else 1)
	elif replay_i > r0 + (replay_buf.size() - r0) * 0.6:
		shot = 1
	var tgt := Vector3(bp.x, clampf(bp.y * 0.55, 0.7, 2.2), bp.z)
	var hero: Footballer = celebrate_player if celebrate_player else last_touch
	if shot != int(get_meta("rep_shot", -1)):
		set_meta("rep_shot", shot)
		_ip_ready = false
		var gx := signf(replay_buf[replay_buf.size() - 1].ball.x + 0.001)
		match shot:
			0:
				# golün atılacağı uca bakan sabit yan kamera: oyuncular ~6-9 m'lik kadrajda
				var orta: Vector3 = replay_buf[mini(i + int((replay_buf.size() - i) * 0.3), replay_buf.size() - 1)].ball
				# 3.34: taç çizgisinden, yere yakın (tribün, bayrak ve panolar arkada görünür)
				camera.position = Vector3(clampf(orta.x - gx * 4.0, -HX, HX), 1.9, minf(HZ + 1.5, bp.z + 17.0))
			1:
				camera.position = Vector3(gx * (HX + 7.0), 3.6, 6.5 if bp.z < 0.0 else -6.5)
			_:
				_yakin_a = INF
		cam_look = tgt
		camera.fov = 32.0
	var fov := 32.0
	if shot < 2 or hero == null:
		cam_look = cam_look.lerp(tgt, 1.0 - exp(-5.5 * delta))
		var uz := camera.position.distance_to(cam_look)
		fov = clampf(rad_to_deg(2.0 * atan((3.5 if shot == 0 else 4.0) / maxf(uz, 4.0))), 13.0, 40.0)
	else:
		replay_i -= delta * 30.0 * 0.6 * 0.45   # ağır çekim
		tgt = hero.position + Vector3(0, 1.15, 0)
		_yakin_cekim(hero, 5.6, 1.75, delta)
		cam_look = cam_look.lerp(tgt, 1.0 - exp(-7.0 * delta)) if not _yakin_kesme else tgt
		fov = 25.0
	camera.look_at(cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, fov, 1.0 - exp(-2.5 * delta))

## Golü atanın topa son dokunduğu tekrar karesi (bulunamazsa -1)
func _vurus_ani() -> int:
	var h: Footballer = celebrate_player if celebrate_player else null
	var idx := players.find(h) if h else -1
	if idx < 0:
		return -1
	for i in range(replay_buf.size() - 3, maxi(replay_buf.size() - 90, 20), -1):
		if dist2d(replay_buf[i].p[idx][0], replay_buf[i].ball) < 1.1:
			return i
	return -1

## 3.33 yakın çekim: oyuncunun önünde, objektifin önünü kimsenin kapatmadığı bir açı seçer ve orada kalır; açı en çok 0,35 rad/sn
## döner (eskiden oyuncu döndükçe kamera çevresinde savruluyor, bir oyuncunun kafası ekranı kapatabiliyordu). Önü kapanırsa keser.
var _rep_son := 0.0
var _yakin_a := INF
var _yakin_t := 0.0
var _yakin_kesme := false
func _yakin_acik(h: Footballer, a: float, r: float) -> bool:
	var o := h.position + Vector3(sin(a), 0, cos(a)) * r
	if absf(o.x) > HX + 1.8 or absf(o.z) > HZ + 2.3:
		return false
	var ab := h.position - o
	for p in _ip_bodies():
		if p == h or not p.visible:
			continue
		var ao := flat(p.position - o)
		var u := ao.dot(ab) / (r * r)
		if ao.length() < 1.1 or (u > 0.0 and u < 0.86 and (ao - ab * u).length() < 0.25 + 0.75 * (1.0 - u)):
			return false
	return true

func _yakin_cekim(h: Footballer, r: float, y: float, delta: float) -> void:
	var fw := flat(h.vel)
	fw = fw.normalized() if fw.length() > 0.8 else h.forward()
	var on := atan2(fw.x, fw.z)
	_yakin_kesme = false
	_yakin_t += delta
	if _yakin_a == INF or (_yakin_t > 1.1 and not _yakin_acik(h, _yakin_a, r)):
		var sec := INF
		for d in [0.3, -0.3, 0.65, -0.65, 1.0, -1.0, 1.4, -1.4, 1.9, -1.9, 2.5, -2.5, PI]:
			if _yakin_acik(h, on + d, r):
				sec = on + d
				break
		if sec != INF or _yakin_a == INF:
			_yakin_a = sec if sec != INF else on + 0.4
			_yakin_t = 0.0
			_yakin_kesme = true
			_ip_ready = false
	else:
		var fark := wrapf(on - _yakin_a, -PI, PI)
		if absf(fark) > 0.8:
			_yakin_a += signf(fark) * minf(0.35 * delta, absf(fark) - 0.8)
	var w := h.position + Vector3(sin(_yakin_a) * r, y, cos(_yakin_a) * r)
	w.x = clampf(w.x, -(HX + 1.8), HX + 1.8)
	w.z = clampf(w.z, -(HZ + 2.3), HZ + 2.3)
	camera.position = w if _yakin_kesme else camera.position.lerp(w, 1.0 - exp(-3.2 * delta))

func _after_goal() -> void:
	replay_buf.clear()
	if has_meta("rep_shot"):
		remove_meta("rep_shot")
	if has_meta("rep_vurus"):
		remove_meta("rep_vurus")
	camera.fov = 40
	if celebrate_player:
		celebrate_player.anim = "run"
	celebrate_player = null
	if human_team >= 0 and controlled:
		controlled.set_controlled(true)
	_kickoff(kickoff_team)

# ---------------------------------------------------------------- kamera
func cycle_camera() -> void:
	if online:
		return
	cam_mode = (cam_mode + 1) % GS.CAMERA_NAMES.size()
	GS.camera_mode = cam_mode
	GS.save()
	hud.banner("KAMERA: " + GS.CAMERA_NAMES[cam_mode], 0.9)

func _camera(delta: float) -> void:
	if _any_just("camera"):
		cycle_camera()
	if (state == "restart" and restart_kind == "penalty") or pen_active or (shootout and state in ["play", "so_result"]):
		# Penaltı kamerası: atıcının arkasından, kaleye bakar
		var d := dir_of(restart_team)
		var spot := Vector3(restart_pos.x, 0, restart_pos.z)
		var want := spot - Vector3(d * 8.5, 0, 0) + Vector3(0, 2.6, 1.4)
		camera.position = camera.position.lerp(want, 1.0 - exp(-4.0 * delta))
		cam_look = cam_look.lerp(Vector3(spot.x + d * 11.0, 1.0, 0), 1.0 - exp(-5.0 * delta))
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, 40.0, 1.0 - exp(-3.0 * delta))
		cam_focus = spot
		return
	if state == "restart" and restart_kind == "free_kick" and not wall.is_empty():
		# Serbest vuruş kamerası: topun arkasından, barajı ve kaleyi birlikte gösterir
		var g := opp_goal(restart_team)
		var bp2 := Vector3(restart_pos.x, 0, restart_pos.z)
		var back_dir := flat(bp2 - g).normalized()
		var want2 := bp2 + back_dir * 9.0 + Vector3(0, 4.2, 0)
		camera.position = camera.position.lerp(want2, 1.0 - exp(-4.0 * delta))
		cam_look = cam_look.lerp(bp2.lerp(g, 0.55) + Vector3(0, 1.0, 0), 1.0 - exp(-5.0 * delta))
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, 46.0, 1.0 - exp(-3.0 * delta))
		cam_focus = bp2
		cam_vel = Vector3.ZERO
		return
	if state == "restart" and restart_kind == "goal_kick" and restart_taker and state_t < 1.1:
		# Kale vuruşu (3.36): yayın yönetmeni önce kaleciyi yakından gösterir, sonra geniş açıya döner
		var kg := restart_taker.position
		var one := Vector3(dir_of(restart_team), 0, 0)
		var yer := kg + one * 6.2 + Vector3(0, 1.25, signf(kg.z + 0.01) * 2.6)
		camera.position = yer + Vector3(0, 0, state_t * 0.12)
		camera.look_at(kg + Vector3(0, 1.12, 0), Vector3.UP)
		camera.fov = 23.0
		cam_cut = true
		cam_look = kg
		cam_focus = kg
		cam_vel = Vector3.ZERO
		return
	if state == "restart" and restart_kind == "corner" and restart_taker and (_human_side(restart_taker.team) or state_t < 1.2):
		# Korner kamerası (3.36): bayrağın arkasından, göz hizasının biraz üstü; atıcı yanda, ceza sahası ve kale karşıda.
		# Atan insansa vuruşa kadar böyle kalır (nişan çizgisi görünür), vuruşla birlikte yayın kamerasına kesilir.
		var cp := Vector3(restart_pos.x, 0, restart_pos.z)
		var dk := dir_of(restart_team)
		var lookc := Vector3(opp_goal(restart_team).x - dk * 12.5, 1.2, 0.0)
		# top ekranın altında ortada, atıcı yanında; kamera tribünün içinde kalır, önündeki duvar ve pano yakın düzlemle kesilir
		var yon := (lookc - cp)
		yon.y = 0.0
		yon = (yon.normalized() * 0.62 + Vector3(0, 0, -signf(cp.z)) * 0.55).normalized()
		var wantc := cp - yon * 8.3 + Vector3(0, 2.6, 0)
		var bak := wantc + yon * 10.0 + Vector3(0, -1.0, 0)
		if _human_side(restart_taker.team):
			bak += flat(kose_hedef - Vector3(opp_goal(restart_team).x - dk * 8.0, 0, 0)) * 0.03
		if not cam_cut or state_t < delta * 1.5:
			cam_look = bak
			cam_cut = true
		cam_look = cam_look.lerp(bak, 1.0 - exp(-4.0 * delta))
		camera.position = wantc
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = 38.0
		cam_focus = cp
		cam_vel = Vector3.ZERO
		return
	if state == "goal" and celebrate_player and state_t > 0.9:
		# Gol sevinci: oyuncunun önünden sakin yakın çekim, sarsıntısız; önü kapanırsa başka açıya keser
		var cpl := celebrate_player
		if not cam_cut:
			_yakin_a = INF
			cam_cut = true
		_yakin_cekim(cpl, 5.4, 1.65, delta)
		var lookg := cpl.position + Vector3(0, 1.25, 0)
		cam_look = lookg if _yakin_kesme else cam_look.lerp(lookg, 1.0 - exp(-7.0 * delta))
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = 31.0
		cam_focus = flat(cpl.position)
		cam_vel = Vector3.ZERO
		return
	var snap := cam_cut
	cam_cut = false
	# TV kamerası top sürüşündeki tek tek dokunuşlara değil koşana bakar.
	# Uzun pasta alıcıya önden pan yapar, yavaşlarken geri sekmez.
	var lead := flat(ball.vel) * 0.45
	if cam_mode == 0 and state == "play":
		if holder:
			lead = flat(holder.vel) * 0.63
			if holder.role != "GK":
				lead.x += dir_of(holder.team) * smoothstep(0.6, 4.0, holder.vel.length()) * 1.7
		elif pass_target != null and not shot_live and last_touch != null and last_touch.team == pass_target.team:
			var to_receiver := flat(pass_pt - ball.position)
			lead = lead.lerp(to_receiver.limit_length(14.0), 0.46)
		lead = lead.limit_length(14.0)
	elif state != "play":
		lead = Vector3.ZERO
	var response := 3.8 if cam_mode == 0 and not holder else 2.4
	cam_lead = lead if snap else cam_lead.lerp(lead, 1.0 - exp(-response * delta))
	var focus := ball.position + cam_lead
	if cam_mode == 0 and holder and state == "play":
		focus = holder.position + flat(ball.position - holder.position) * 0.22 + cam_lead
	if state == "goal" and celebrate_player:
		focus = celebrate_player.position
	focus.y = 0
	focus.x = clampf(focus.x, -HX + 6, HX - 6)
	if snap:
		cam_focus = focus
		cam_vel = Vector3.ZERO
	# Kritik sönümlü yay: ani dönüşlerde sarsılmaz, hızlanınca takılmaz.
	var omega := 3.0
	if cam_mode == 0:
		omega = 3.8 + smoothstep(5.5, 16.0, flat(focus - cam_focus).length()) * 1.75
	var offset := cam_focus - focus
	var j := cam_vel + offset * omega
	var decay := exp(-omega * delta)
	cam_focus = focus + (offset + j * delta) * decay
	cam_vel = (cam_vel - j * omega * delta) * decay
	var near_goal := clampf((absf(cam_focus.x) - 30.0) / 20.0, 0.0, 1.0)
	if cam_mode == 0:
		# Yakın taçta aşağı doğru bak, ceza alanında kadrajı kaleye aç.
		# Şut veya uzun top anında mercek genişler. Duran topun küçük hareketleri yakınlaşmayı etkilemez.
		var hz := clampf(cam_focus.z, -HZ, HZ)
		var edge := smoothstep(12.0, 33.0, absf(hz))
		var near_line := smoothstep(12.0, HZ, hz)
		var at_box := smoothstep(21.0, 41.0, absf(cam_focus.x))
		var fast_ball := smoothstep(9.0, 22.0, flat(ball.vel).length()) if not holder else 0.0
		var ax := clampf(cam_focus.x + signf(cam_focus.x) * at_box * 2.15, -YAY_X - 3.5, YAY_X + 3.5)
		# Keep the far terrace visible in the upper broadcast band; near touchline still
		# tracks the ball and the existing safety FOV may widen the frame.
		var aimt := Vector3(ax, lerpf(3.7, 1.6, near_line), 0.8 + 0.36 * hz + 6.8 * near_line)
		var fovt := 20.7 - 0.45 * at_box + 1.3 * edge + 1.2 * near_line + 2.0 * fast_ball
		if state == "goal": fovt = YAY_FOV - 3.5
		if snap or cam_yay == Vector3.INF:
			cam_yay = aimt
			camera.fov = fovt
		cam_yay = cam_yay.lerp(aimt, 1.0 - exp(-5.0 * delta))
		camera.position = Vector3(cam_yay.x * 0.6, YAY_Y, YAY_Z)
		cam_look = cam_yay
		camera.look_at(cam_look, Vector3.UP)
		camera.fov = lerpf(camera.fov, fovt, 1.0 - exp(-(4.0 if fovt > camera.fov else 1.8) * delta))
		# Top hızla kadrajdan kaçarken, özellikle yakın kanatta, bitiş çizgisine kadar emniyet payı bırak.
		var eye := camera.to_local(ball.position)
		var ratio := get_viewport().get_visible_rect().size.aspect()
		var min_half := atan2(maxf(absf(eye.y) / 0.84, absf(eye.x) / (0.91 * ratio)), maxf(-eye.z, 1.0))
		camera.fov = maxf(camera.fov, minf(25.0, rad_to_deg(min_half) * 2.0))
		return
	if cam_mode == 1 and state != "goal":
		# DİNAMİK GENİŞ: ana tribünden, top boyunca dönerek izler (konsol futbol oyunlarının yayın açısı).
		# 2.13: daha yüksek ve geniş yayın açısı (sahanın yarısı görünür, ~36° yukarıdan)
		# Kamera yakın tribünün çatısı/üst katının önünde kalır (z ≤ HZ+17, üst kat z HZ+20'de başlar)
		# Sabit ~32° bakış: kamera topla birlikte ileri-geri kayar (tribün ince şerit, top hep ekranda); yakın tribünün çatısına girmez (z ≤ HZ+17)
		var lz := clampf(cam_focus.z - 2.0, -16.0, HZ)
		var wantd := Vector3(cam_focus.x * 0.8, 22.0, minf(lz + 44.0, HZ + 17.0))
		camera.position = camera.position.lerp(wantd, 1.0 - exp(-2.5 * delta))
		cam_look = cam_look.lerp(Vector3(cam_focus.x, 0.0, lz), 1.0 - exp(-5.0 * delta))
		camera.look_at(cam_look, Vector3.UP)
		var spd := flat(ball.vel).length()
		var fovd := 30.0 - near_goal * 1.5 + clampf(spd / 30.0, 0.0, 1.0) * 1.5
		camera.fov = lerpf(camera.fov, fovd, 1.0 - exp(-1.5 * delta))
		return
	var cm := clampi(cam_mode - 2, 0, 2)
	var height: float = [17.5, 10.0, 28.0][cm]
	var back: float = [19.5, 17.0, 40.0][cm]
	var fov: float = [44.0, 42.0, 38.0][cm]
	if state == "goal":
		height = 7.0
		back = 14.0
		fov = 38.0
	if state != "goal":
		height -= near_goal * 2.0
		back -= near_goal * 3.0
	var want := Vector3(cam_focus.x * 0.9, height, cam_focus.z * 0.35 + HZ * 0.18 + back)
	camera.position = camera.position.lerp(want, 1.0 - exp(-3.0 * delta))
	cam_look = cam_look.lerp(Vector3(cam_focus.x, 0.0, cam_focus.z * 0.72), 1.0 - exp(-6.0 * delta))
	camera.look_at(cam_look, Vector3.UP)
	camera.fov = lerpf(camera.fov, fov, 1.0 - exp(-3.0 * delta))

func _referee_update(delta: float) -> void:
	var b := ball.position
	var target := Vector3(clampf(b.x * 0.85 - signf(b.z + 0.01) * 7.0, -HX + 4, HX - 4), 0, clampf(b.z * 0.55 - signf(b.z + 0.01) * 9.0, -HZ + 3, HZ - 3))
	var d := flat(target - referee.position)
	var want := Vector3.ZERO
	if d.length() > 1.5:
		want = d.normalized() * minf(d.length() * 0.9, 7.0)
	referee.vel = referee.vel.lerp(want, 1.0 - exp(-3.0 * delta))
	referee.position += referee.vel * delta
	referee.turn_toward(flat(b - referee.position), 6.0, delta)
	referee.tick(delta)
	# yardımcılar: her biri kendi yarısında sondan ikinci savunmacının (ya da topun) hizasında, yüzü sahaya dönük kayar
	for k in 2:
		var y: Footballer = yan_hakem[k]
		var sx := -1.0 if k == 0 else 1.0
		var tk := 0 if own_goal(0).x * sx > 0.0 else 1
		var ox := dir_of(1 - tk) * second_last_defender_x(tk)
		var hx := sx * clampf(maxf(ox * sx, b.x * sx), 0.0, HX)
		var dx := hx - y.position.x
		var wx := clampf(dx * 1.6, -6.5, 6.5) if absf(dx) > 0.5 else 0.0
		y.vel = y.vel.move_toward(Vector3(wx, 0, 0), 9.0 * delta)
		y.position += y.vel * delta
		var ic := Vector3(0, 0, 1.0 if k == 0 else -1.0)
		y.turn_toward(ic if absf(y.vel.x) < 3.2 else Vector3(signf(y.vel.x), 0, ic.z * 0.5), 7.0, delta)
		y.tick(delta)

func commentary(text: String, important := false, subject: Footballer = null, short_text := "") -> void:
	if hud == null or (commentary_cd > 0.0 and not important):
		return
	commentary_cd = 2.2
	hud.say(text, important, subject, short_text)

func _surname(p: Footballer) -> String:
	if p == null:
		return ""
	var parts := p.pname.split(" ")
	return parts[parts.size() - 1]

func quit_to_menu() -> void:
	if online: net.leave()
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func restart_match() -> void:
	if online:
		quit_to_menu()
		return
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
