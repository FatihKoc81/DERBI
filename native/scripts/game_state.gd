extends Node
## Ayarlar, takım seçimi, rekorlar ve giriş haritası (autoload: GameState).

const VERSION_CODE := 98
const VERSION_NAME := "3.46.0"
const CFG_PATH := "user://derbi.cfg"
const CAREER_PATH := "user://derbi_kariyer.cfg"
const LEGACY_CAREER_PATH := "user://derbi_legacy_career_v96.cfg"
var _legacy_archive_ok := true
const DIFF_NAMES := ["KOLAY", "NORMAL", "ZOR", "EFSANE"]
const DURATIONS := [3, 5, 8, 10, 15, 20, 30]   # gerçek dakika (iki yarı toplamı); 3.2: varsayılan 5, en çok 30
const CAMERA_NAMES := ["TV YAYINI", "DİNAMİK GENİŞ", "YAYIN", "YAKIN", "GENİŞ"]
const QUALITY_NAMES := ["DÜŞÜK", "ORTA", "YÜKSEK"]

var difficulty := 1
var duration_idx := 1
var camera_mode := 0
const DEFAULT_QUALITY := 0  # New installs: DÜŞÜK; stored choices remain authoritative.
var quality := DEFAULT_QUALITY
var pad_audit_enabled := false  # Opt-in temporary CI log; normal gameplay unaffected.
var night := false
var time_of_day := 2           # 0 gündüz, 1 akşam, 2 gece
var weather := 0               # 0 açık, 1 yağmur
var match_kind := "friendly"   # friendly, league, cup (kupada beraberlik → uzatma + penaltı)
var user_formation := ""       # boş: kulübün dizilişi
var user_style := ""           # boş: kulübün oyun anlayışı
var auto_subs := true          # insan takımında da otomatik oyuncu değişikliği
# Oyun planı (0..100, 50 = kulübün varsayılanı): maç motoru `Match.tac` ile okur
const TAC_KEYS := ["hat", "baski", "genislik", "katilim"]
const TAC_NAMES := {"hat": "SAVUNMA HATTI", "baski": "BASKI", "genislik": "GENİŞLİK", "katilim": "HÜCUMA KATILIM"}
var tac := {"hat": 50, "baski": 50, "genislik": 50, "katilim": 50}

func tac_word(k: String) -> String:
	var v: int = tac[k]
	var w: Array = {"hat": ["DERİN", "ORTA", "YÜKSEK"], "baski": ["BEKLE", "DENGELİ", "ÖNDE BAS"],
		"genislik": ["DAR", "DENGELİ", "GENİŞ"], "katilim": ["TEMKİNLİ", "DENGELİ", "CESUR"]}[k]
	return "%s %d" % [w[0 if v < 40 else (2 if v > 60 else 1)], v]
var home_team := 0
var formalar := [-1, -1]      # 3.36: hızlı maçta seçilen forma (Teams.forma), -1 = kendiliğinden
var away_team := 1
var local_two := false
var two_pads := [-1, -1]
var pad_buttons := [{}, {}]
var pad_axes := [{}, {}]
var pad_down := [{}, {}]
var pad_up := [{}, {}]
var pad_join_open := false
const PAD_JOIN_THRESHOLD := 0.55
const PAD_NEUTRAL_THRESHOLD := 0.25
var pad_rearm := [false, false]
var pad_wait_buttons := [{}, {}]
var pad_wait_axes := [{}, {}]
var pad_baselines := {}
var pad_last_event: InputEvent = null
var pad_last_consumed := false
var pad_last_input := "Henüz giriş yok"
signal pad_pair_changed
var demo := false                 # iki takım da bilgisayar (doğrulama / vitrin)
var human_side := 0               # 0: kullanıcı ev sahibini, 1: deplasmanı yönetir
var comp := ""                    # o anki maç: "league" / "cup" / "" (hızlı maç)
var match_title := ""             # "LİG • 5. HAFTA" gibi; giriş ve sonuç ekranında
var menu_return := ""             # maçtan dönünce açılacak menü sayfası
var commentary_voice := true      # Türkçe sesli yorum (cihazın TTS motoru)
const PAD_LAYOUTS := ["STANDART", "KLASİK"]
var pad_layout := 0               # 0: A pas, X şut, B orta, Y ara pas  1 (PS/FIFA düzeni): A pas, B şut, X orta, Y ara pas
const FPS_NAMES := ["60 FPS", "30 FPS (PİL)", "EKRAN HIZI"]
var fps_mode := 0                 # 2.3.0: varsayılan 60 FPS (120 Hz ekranlarda ısınma/pil)
var vibration := true             # golde telefon (ve kol) titreşimi
var auto_quality := true          # 3.33: maç sürerken 3B çözünürlük telefona göre ayarlanır (perf.gd)
var hiz_goster := false           # hız göstergesi (FPS, kare süresi)
var radar := true                 # 3.36: altta ortada yarı saydam küçük saha haritası (açık gelir)
var yorum_yazi := true           # 3.34: yorum cümleleri ekranda da yazsın
var hiz: Hiz
var _hiz0 := [0, 0]
var league: Dictionary = {}
var cup: Dictionary = {}
var trophies := {"lig": 0, "kupa": 0}
var wins := 0
var draws := 0
var losses := 0
var goals_for := 0
var goals_against := 0
var last_result: Dictionary = {}

func _ready() -> void:
	pad_audit_enabled = OS.has_feature("android") and "--derbi-pad-audit" in OS.get_cmdline_user_args()
	process_mode = Node.PROCESS_MODE_ALWAYS
	home_team = Ligler.varsayilan()[0]
	away_team = Ligler.varsayilan()[1]
	_load()
	_load_career()
	_setup_input()
	Input.joy_connection_changed.connect(_pad_connection)
	for device in Input.get_connected_joypads():
		_install_android_fallback_mapping(device)
	hiz = Hiz.new()
	add_child(hiz)
	hiz.adim = clampi(_hiz0[0], 0, Hiz.OLCEK.size() - 1)
	hiz.ozellik = clampi(_hiz0[1], 0, 2)
	apply_fps()
	if RenderingServer.get_rendering_device() == null and not OS.has_feature("editor") and not _loaded_once:
		quality = 0

var _loaded_once := false

## Kare hızı: 60 FPS (varsayılan), 30 FPS pil tasarrufu, ya da ekran yenileme hızı (fizik adımı ekrana eşit, 90/120 Hz).
## Telefonda 3B sahne düşük/orta kalitede biraz düşük çözünürlükte çizilir (arayüz tam çözünürlükte); kalite kademesine göre, bkz. perf.gd.
func apply_render_scale(v: Viewport, mac: Node = null) -> void:
	hiz.basla(v, mac)

func apply_fps() -> void:
	if OS.has_feature("editor"):
		return
	Engine.max_physics_steps_per_frame = 4   # düşük FPS'te oyun ağır çekime düşmesin
	match fps_mode:
		1:
			Engine.max_fps = 30
			Engine.physics_ticks_per_second = 60
		2:
			Engine.max_fps = 0
			var hz := DisplayServer.screen_get_refresh_rate()
			Engine.physics_ticks_per_second = clampi(int(round(hz)), 60, 120) if hz > 0.0 else 60
		_:
			Engine.max_fps = 60
			Engine.physics_ticks_per_second = 60

func match_seconds() -> float:
	return float(DURATIONS[duration_idx]) * 60.0

func record_result(gf: int, ga: int, won := 0) -> void:
	goals_for += gf
	goals_against += ga
	if gf > ga or won > 0:
		wins += 1
	elif gf == ga and won == 0:
		draws += 1
	else:
		losses += 1
	save()

## Maç sonu (kullanıcının maçıysa): rekor, lig haftası / kupa turu, kupalar.
func on_match_finished(r: Dictionary, human: int) -> void:
	if human < 0 or demo or local_two:
		return
	var won := 0
	if int(r.get("winner", -1)) >= 0 and r.score[0] == r.score[1]:
		won = 1 if int(r.winner) == human else -1
	record_result(int(r.score[human]), int(r.score[1 - human]), won)
	match comp:
		"league":
			var sc := []
			for s: Dictionary in r.scorers:
				sc.append([int(s.team), str(s.name)])
			league_week(r.score, sc)
			menu_return = "league"
		"cup":
			cup_round({"score": r.score, "pens": r.get("pens", []), "et": bool(r.get("et", false))})
			menu_return = "cup"
	comp = ""

func league_week(user_score: Array = [], user_scorers: Array = []) -> void:
	if league.is_empty() or league.done:
		return
	Competition.league_play_week(league, user_score, user_scorers)
	if league.done and Competition.position_of(league, int(league.team)) == 1:
		trophies.lig = int(trophies.lig) + 1
	save_career()

func cup_round(user_res: Dictionary = {}) -> void:
	if cup.is_empty() or cup.done:
		return
	Competition.cup_play_round(cup, user_res)
	if not cup.alive:
		Competition.cup_finish(cup)
	if cup.done and int(cup.champion) == int(cup.team) and cup.alive:
		trophies.kupa = int(trophies.kupa) + 1
	save_career()

func save_career() -> void:
	if demo or not _legacy_archive_ok:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("kariyer", "lig", league)
	cfg.set_value("kariyer", "kupa", cup)
	cfg.set_value("kariyer", "kupalar", trophies)
	cfg.set_value("kariyer", "lig_ad", Competition.anahtarlar(league))
	cfg.set_value("kariyer", "kupa_ad", Competition.anahtarlar(cup))
	cfg.save(CAREER_PATH)

func _load_career() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CAREER_PATH) != OK:
		return
	var l = cfg.get_value("kariyer", "lig", {})
	var c = cfg.get_value("kariyer", "kupa", {})
	var t = cfg.get_value("kariyer", "kupalar", {})
	if l is Dictionary and (l.is_empty() or l.has("fixtures")):
		league = Competition.esle(l, cfg.get_value("kariyer", "lig_ad", {}))
	if c is Dictionary and (c.is_empty() or c.has("rounds")):
		cup = Competition.esle(c, cfg.get_value("kariyer", "kupa_ad", {}))
	# Preserve unsupported legacy real-club careers before an original league replaces them.
	if (l is Dictionary and not l.is_empty() and league.is_empty()) or (c is Dictionary and not c.is_empty() and cup.is_empty()):
		if not FileAccess.file_exists(LEGACY_CAREER_PATH):
			_legacy_archive_ok = cfg.save(LEGACY_CAREER_PATH) == OK
	if t is Dictionary:
		trophies = {"lig": int(t.get("lig", 0)), "kupa": int(t.get("kupa", 0))}

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	_loaded_once = true
	difficulty = int(cfg.get_value("ayar", "zorluk", difficulty))
	# 3.2: süre dakika olarak saklanır; eski sıra numarası (4/6/8/10 dk) yerine bir kez 5 dk ile başlar
	duration_idx = maxi(0, DURATIONS.find(int(cfg.get_value("ayar", "sure_dk", 5))))
	camera_mode = int(cfg.get_value("ayar", "kamera", camera_mode))
	if not bool(cfg.get_value("ayar", "kamera3", false)):
		camera_mode = 0          # 3.0.0: yeni varsayılan TV YAYINI kamerası (yakın konsol yayın açısı)
	quality = int(cfg.get_value("ayar", "kalite", DEFAULT_QUALITY))
	night = bool(cfg.get_value("ayar", "gece", night))
	time_of_day = int(cfg.get_value("ayar", "saat", 2 if night else 0))
	weather = int(cfg.get_value("ayar", "hava", weather))
	user_formation = str(cfg.get_value("taktik", "dizilis", user_formation))
	user_style = str(cfg.get_value("taktik", "anlayis", user_style))
	auto_subs = bool(cfg.get_value("taktik", "oto_degisiklik", auto_subs))
	for k in TAC_KEYS:
		tac[k] = clampi(int(cfg.get_value("taktik", k, 50)), 0, 100)
	commentary_voice = bool(cfg.get_value("ayar", "yorum", commentary_voice))
	pad_layout = clampi(int(cfg.get_value("ayar", "kol_duzeni", pad_layout)), 0, PAD_LAYOUTS.size() - 1)
	fps_mode = clampi(int(cfg.get_value("ayar", "fps", fps_mode)), 0, FPS_NAMES.size() - 1)
	auto_quality = bool(cfg.get_value("ayar", "oto_grafik", auto_quality))
	vibration = bool(cfg.get_value("ayar", "titresim", vibration))
	hiz_goster = bool(cfg.get_value("ayar", "hiz_goster", hiz_goster))
	radar = bool(cfg.get_value("ayar", "harita", radar))
	yorum_yazi = bool(cfg.get_value("ayar", "yorum_yazi", yorum_yazi))
	if int(cfg.get_value("ayar", "hiz_surum", 0)) == VERSION_CODE:
		_hiz0 = [int(cfg.get_value("ayar", "hiz_adim", 0)), int(cfg.get_value("ayar", "hiz_ozellik", 0))]
	# 3.37: takım, kulübün anahtarıyla saklanır (sıra değişse de aynı kulüp gelir); eski kayıtta gerçek takımlarla başlar
	for i in 2:
		var ti := Ligler.bul(str(cfg.get_value("ayar", ["ev_ad", "dep_ad"][i], "")))
		if ti >= 0:
			if i == 0:
				home_team = ti
			else:
				away_team = ti
	wins = int(cfg.get_value("rekor", "g", 0))
	draws = int(cfg.get_value("rekor", "b", 0))
	losses = int(cfg.get_value("rekor", "m", 0))
	goals_for = int(cfg.get_value("rekor", "ag", 0))
	goals_against = int(cfg.get_value("rekor", "yg", 0))
	difficulty = clampi(difficulty, 0, DIFF_NAMES.size() - 1)
	duration_idx = clampi(duration_idx, 0, DURATIONS.size() - 1)
	camera_mode = clampi(camera_mode, 0, CAMERA_NAMES.size() - 1)
	quality = clampi(quality, 0, QUALITY_NAMES.size() - 1)
	time_of_day = clampi(time_of_day, 0, 2)
	weather = clampi(weather, 0, 1)
	night = time_of_day == 2
	home_team = clampi(home_team, 0, Teams.count() - 1)
	away_team = clampi(away_team, 0, Teams.count() - 1)
	if home_team == away_team:
		away_team = (home_team + 1) % Teams.count()

func save() -> void:
	if demo:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("ayar", "zorluk", difficulty)
	cfg.set_value("ayar", "sure_dk", DURATIONS[duration_idx])
	cfg.set_value("ayar", "kamera", camera_mode)
	cfg.set_value("ayar", "kamera2", true)
	cfg.set_value("ayar", "kamera3", true)
	cfg.set_value("ayar", "kalite", quality)
	cfg.set_value("ayar", "gece", time_of_day == 2)
	cfg.set_value("ayar", "saat", time_of_day)
	cfg.set_value("ayar", "hava", weather)
	cfg.set_value("taktik", "dizilis", user_formation)
	cfg.set_value("taktik", "anlayis", user_style)
	cfg.set_value("taktik", "oto_degisiklik", auto_subs)
	for k in TAC_KEYS:
		cfg.set_value("taktik", k, tac[k])
	cfg.set_value("ayar", "yorum", commentary_voice)
	cfg.set_value("ayar", "kol_duzeni", pad_layout)
	cfg.set_value("ayar", "fps", fps_mode)
	cfg.set_value("ayar", "oto_grafik", auto_quality)
	cfg.set_value("ayar", "titresim", vibration)
	cfg.set_value("ayar", "hiz_goster", hiz_goster)
	cfg.set_value("ayar", "harita", radar)
	cfg.set_value("ayar", "yorum_yazi", yorum_yazi)
	cfg.set_value("ayar", "hiz_surum", VERSION_CODE)
	cfg.set_value("ayar", "hiz_adim", hiz.adim if hiz else 0)
	cfg.set_value("ayar", "hiz_ozellik", hiz.ozellik if hiz else 0)
	# Lig/kupa maçı sırasında hızlı maç seçimleri bozulmasın (menü "pick" ile geri yükler)
	var pk: Array = get_meta("pick") if has_meta("pick") else [home_team, away_team]
	cfg.set_value("ayar", "ev_ad", Ligler.anahtar(int(pk[0])))
	cfg.set_value("ayar", "dep_ad", Ligler.anahtar(int(pk[1])))
	cfg.set_value("rekor", "g", wins)
	cfg.set_value("rekor", "b", draws)
	cfg.set_value("rekor", "m", losses)
	cfg.set_value("rekor", "ag", goals_for)
	cfg.set_value("rekor", "yg", goals_against)
	cfg.save(CFG_PATH)

# --- 3.31 titreşim (sahip 2026-12-24: "Gol olunca telefon titresin"). Desen: [saniye, süre ms, güç 0..1]
const BUZZ := {
	"goal": [[0.0, 380, 1.0], [0.52, 180, 0.8], [0.8, 180, 0.8], [1.08, 420, 1.0]],     # kendi golün
	"concede": [[0.0, 260, 0.7]],                                                        # yediğin gol
	"test": [[0.0, 200, 0.9]],
}
var buzz_log: Array = []          # doğrulama: son desenin atımları
var _buzz_id := 0
## Telefonu titretir; bağlı kol varsa kolu da. AYARLAR > TİTREŞİM kapalıysa hiçbir şey yapmaz.
func buzz(kind: String) -> void:
	if not vibration or not BUZZ.has(kind):
		return
	_buzz_id += 1
	var id := _buzz_id
	buzz_log.clear()
	for b: Array in BUZZ[kind]:
		if float(b[0]) > 0.0:
			get_tree().create_timer(float(b[0]), true, false, true).timeout.connect(func(): if id == _buzz_id and vibration: _pulse(int(b[1]), float(b[2])))
		else:
			_pulse(int(b[1]), float(b[2]))

func _pulse(ms: int, amp: float) -> void:
	buzz_log.append([ms, amp])
	Input.vibrate_handheld(ms, amp)
	for d in Input.get_connected_joypads():
		Input.start_joy_vibration(d, amp * 0.6, amp, ms / 1000.0)

# --- Giriş haritası: device = -1 => tüm kollar (TV kumandası 0 olabilir). ---
func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e

func _btn(b: int) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = b
	return e

func _axis(a: int, v: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = a
	e.axis_value = v
	return e

func _bind(action: String, events: Array, deadzone := 0.25) -> void:
	if InputMap.has_action(action):
		InputMap.erase_action(action)
	InputMap.add_action(action, deadzone)
	for e in events:
		InputMap.action_add_event(action, e)

func setup_input() -> void:
	_setup_input()

func _android_digital_triggers() -> bool:
	return OS.has_feature("android") or OS.get_environment("DERBI_DIGITAL_TRIGGER_TEST") == "1"

# Godot Android's stock fallback converts a 0..1 native trigger through
# the signed SDL axis convention, producing 0.50 on physical release.
# Treat this neutral floor as released without changing vendor mappings;
# true 0..1 and digital 0/1 devices still activate on a deliberate press.
func _trigger_press_threshold() -> float:
	return 0.56 if _android_digital_triggers() else 0.35

func _setup_input() -> void:
	_bind("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _btn(JOY_BUTTON_DPAD_LEFT)], 0.2)
	_bind("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _btn(JOY_BUTTON_DPAD_RIGHT)], 0.2)
	_bind("move_up", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _btn(JOY_BUTTON_DPAD_UP)], 0.2)
	_bind("move_down", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _btn(JOY_BUTTON_DPAD_DOWN)], 0.2)
	_bind("pass_ball", [_key(KEY_J), _btn(JOY_BUTTON_A)])
	# Kol düzeni (sahip 2026-12-13): A pas / baskı, X şut / kayarak müdahale, B orta / kafa / ayakta müdahale, Y ara pas; A+X: faulsüz top kapma
	# KLASİK (PS/FIFA düzeni): B şut, X orta
	_bind("shoot", [_key(KEY_K), _btn(JOY_BUTTON_X if pad_layout == 0 else JOY_BUTTON_B)])
	_bind("lob", [_key(KEY_U), _btn(JOY_BUTTON_B if pad_layout == 0 else JOY_BUTTON_X)])
	_bind("through_ball", [_key(KEY_I), _btn(JOY_BUTTON_Y)])
	_bind("switch_player", [_key(KEY_Q), _btn(JOY_BUTTON_LEFT_SHOULDER)])
	_bind("sprint", [_key(KEY_SHIFT), _btn(JOY_BUTTON_RIGHT_SHOULDER)], 0.3)
	var finesse_events := [_key(KEY_E), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)]
	# Android Godot maps canonical digital L2 to raw button 15. Native bridge
	# suppresses the controller Share key which otherwise has that same index.
	if _android_digital_triggers():
		finesse_events.append(_btn(JOY_BUTTON_MISC1))
	_bind("finesse", finesse_events, _trigger_press_threshold() if _android_digital_triggers() else 0.3)
	_bind("pause", [_key(KEY_ESCAPE), _key(KEY_P), _btn(JOY_BUTTON_START)])
	_bind("camera", [_key(KEY_C), _btn(JOY_BUTTON_BACK)])
	# 3.27 (sahip 2026-12-19): R2 çalım (makas, Marsilya, elastiko, taban çekiş, vücut çalımı, geri çekme); depar R1
	var skill_events := [_key(KEY_L), _btn(JOY_BUTTON_RIGHT_STICK), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)]
	if _android_digital_triggers():
		skill_events.append(_btn(JOY_BUTTON_PADDLE1))
	_bind("skill", skill_events, _trigger_press_threshold())
	var right_trigger_events := [_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)]
	if _android_digital_triggers(): right_trigger_events.append(_btn(JOY_BUTTON_PADDLE1))
	_bind("right_trigger", right_trigger_events, _trigger_press_threshold())
	# Menü gezinmesi: Godot varsayılanı yalnız kol 0'ı dinler ve A düğmesi yoktur; Android'de Bluetooth kol başka
	# numara alınca menüler kola hiç tepki vermiyordu. Tüm kollar (device -1) + A/B bağlanır.
	_bind("ui_accept", [_key(KEY_ENTER), _key(KEY_KP_ENTER), _key(KEY_SPACE), _btn(JOY_BUTTON_A)], 0.5)
	_bind("ui_select", [_key(KEY_SPACE), _btn(JOY_BUTTON_Y)], 0.5)
	_bind("ui_cancel", [_key(KEY_ESCAPE), _btn(JOY_BUTTON_B)], 0.5)
	_bind("ui_left", [_key(KEY_LEFT), _btn(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)], 0.5)
	_bind("ui_right", [_key(KEY_RIGHT), _btn(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)], 0.5)
	_bind("ui_up", [_key(KEY_UP), _btn(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)], 0.5)
	_bind("ui_down", [_key(KEY_DOWN), _btn(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)], 0.5)

## Maçta giyilecek iki forma. Lig ve kupada, ya da seçim yapılmadıysa kendiliğinden (renkler karışmaz).
func maclik_formalar() -> Array:
	var h := Teams.kit_for(home_team, false)
	var a := Teams.match_kit(home_team, away_team)
	if comp != "":
		return [h, a]
	if formalar[0] >= 0:
		h = Teams.forma(home_team, formalar[0])
	if formalar[1] >= 0:
		a = Teams.forma(away_team, formalar[1])
	elif formalar[0] > 0:
		for n in 3:
			a = Teams.forma(away_team, n)
			if not Teams.forma_karisir(h, a):
				break
	return [h, a]

# Yerel iki cihaz: InputMap global olaylarından bağımsız, Godot'nun gerçek cihaz ID'si.
func clear_pair() -> void:
	local_two = false
	pad_join_open = false
	two_pads = [-1, -1]
	pad_baselines.clear()
	pad_rearm = [false, false]
	pad_wait_buttons = [{}, {}]
	pad_wait_axes = [{}, {}]
	pad_last_event = null
	pad_last_input = "Henüz giriş yok"
	for side in 2:
		_clear_pad(side)
	pad_pair_changed.emit()

func begin_pair() -> void:
	clear_pair()
	pad_join_open = true
	for device in Input.get_connected_joypads():
		_capture_baseline(device)

func _capture_baseline(device: int) -> void:
	var axes := {}
	for a in JOY_AXIS_MAX:
		var value := Input.get_joy_axis(device, a)
		# Stick neutral is normally zero, but preserve an unmapped trigger's negative idle.
		axes[a] = -1.0 if a >= JOY_AXIS_TRIGGER_LEFT and value < -0.75 else 0.0
	pad_baselines[device] = axes

func _axis_base(device: int, axis: int) -> float:
	return float(pad_baselines.get(device, {}).get(axis, 0.0))

func _axis_delta(device: int, axis: int, value: float) -> float:
	if _android_digital_triggers() and axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		return maxf(0.0, (value - 0.5) * 2.0)
	return absf(value - _axis_base(device, axis))

func _remember_idle(device: int, axis: int, value: float) -> void:
	if axis >= JOY_AXIS_TRIGGER_LEFT and value < -0.75 and not pad_baselines.get(device, {}).has(axis):
		if not pad_baselines.has(device):
			pad_baselines[device] = {}
		pad_baselines[device][axis] = -1.0

func pad_diagnostic() -> String:
	var devices := Input.get_connected_joypads()
	var names: Array[String] = []
	for device in devices:
		var n := Input.get_joy_name(device)
		names.append("#%d %s" % [device, n.left(28) if not n.is_empty() else "Oyun kolu"])
	return "Algılanan cihaz: %d%s\n%s" % [devices.size(), " · " + ", ".join(names) if not names.is_empty() else "", pad_last_input]

func pad_seat_ready(side: int) -> bool:
	return side >= 0 and side < 2 and two_pads[side] >= 0 and not pad_rearm[side]

func _clear_pad(side: int) -> void:
	pad_buttons[side].clear()
	pad_axes[side].clear()
	pad_down[side].clear()
	pad_up[side].clear()

# Godot 4.5's Default Android Gamepad maps D-pad only to a HAT and
# triggers only to analog axes. Generic digital-only/hybrid pads therefore
# lose the canonical Android button indices after Java normalization.
# Extend only the unknown-controller Android fallback, preserving every
# stock analog mapping and all known vendor-specific mappings/seat IDs.
func _install_android_fallback_mapping(device: int) -> void:
	if not OS.has_feature("android") or Input.is_joy_known(device):
		return
	var guid := Input.get_joy_guid(device)
	var name := Input.get_joy_name(device).replace(",", " ")
	if guid.is_empty() or name.is_empty():
		return
	var mapping := "%s,%s,leftx:a0,lefty:a1,dpdown:h0.4,rightstick:b8,rightshoulder:b10,rightx:a2,start:b6,righty:a3,dpleft:h0.8,lefttrigger:a4,x:b2,dpup:h0.1,back:b4,leftstick:b7,leftshoulder:b9,y:b3,a:b0,dpright:h0.2,righttrigger:a5,b:b1,dpup:b11,dpdown:b12,dpleft:b13,dpright:b14,lefttrigger:b15,righttrigger:b16,platform:Android," % [guid, name]
	Input.add_joy_mapping(mapping, true)
	if pad_audit_enabled:
		print("DERBI_PAD_FALLBACK_EXTENDED device=%d" % device)

func _pad_connection(device: int, connected: bool) -> void:
	if connected:
		_install_android_fallback_mapping(device)
		_capture_baseline(device)
		pad_pair_changed.emit()
		return
	pad_baselines.erase(device)
	if device in two_pads:
		var side := two_pads.find(device)
		two_pads[side] = -1
		pad_rearm[side] = false
		pad_wait_buttons[side].clear()
		pad_wait_axes[side].clear()
		_clear_pad(side)
	pad_pair_changed.emit()

func pads_ready() -> bool:
	return pad_seat_ready(0) and pad_seat_ready(1) and two_pads[0] != two_pads[1]

func pad_name(side: int) -> String:
	return Input.get_joy_name(two_pads[side]) if two_pads[side] >= 0 else ""

func _begin_pad_rearm(side: int) -> void:
	var device: int = two_pads[side]
	pad_wait_buttons[side].clear()
	pad_wait_axes[side].clear()
	for b in pad_buttons[side]:
		if pad_buttons[side][b]:
			pad_wait_buttons[side][b] = true
	for a in pad_axes[side]:
		if _axis_delta(device, a, pad_axes[side][a]) > PAD_NEUTRAL_THRESHOLD:
			pad_wait_axes[side][a] = true
	# Snapshot all actual connected-device controls, not only the join event.
	if device in Input.get_connected_joypads():
		for b in JOY_BUTTON_MAX:
			if Input.is_joy_button_pressed(device, b):
				pad_wait_buttons[side][b] = true
		for a in JOY_AXIS_MAX:
			if _axis_delta(device, a, Input.get_joy_axis(device, a)) > PAD_NEUTRAL_THRESHOLD:
				pad_wait_axes[side][a] = true
	_clear_pad(side)
	pad_rearm[side] = true

func _gate_event(side: int, e: InputEvent) -> void:
	if e is InputEventJoypadButton:
		if e.pressed: pad_wait_buttons[side][e.button_index] = true
		else: pad_wait_buttons[side].erase(e.button_index)
	elif e is InputEventJoypadMotion:
		if _axis_delta(e.device, e.axis, e.axis_value) > PAD_NEUTRAL_THRESHOLD:
			pad_wait_axes[side][e.axis] = true
		else: pad_wait_axes[side].erase(e.axis)
	if pad_wait_buttons[side].is_empty() and pad_wait_axes[side].is_empty():
		pad_rearm[side] = false
		_clear_pad(side)
		pad_pair_changed.emit()

func _process(_delta: float) -> void:
	# Real hardware can release while app is in background; recover from current
	# per-device state without inventing a second controller or relying on a release packet.
	if not (pad_join_open or local_two):
		return
	var devices := Input.get_connected_joypads()
	for side in 2:
		var device: int = two_pads[side]
		if not pad_rearm[side] or not device in devices:
			continue
		var neutral := true
		for button in JOY_BUTTON_MAX:
			if Input.is_joy_button_pressed(device, button):
				neutral = false
				break
		if neutral:
			for axis in JOY_AXIS_MAX:
				if _axis_delta(device, axis, Input.get_joy_axis(device, axis)) > PAD_NEUTRAL_THRESHOLD:
					neutral = false
					break
		if neutral:
			pad_wait_buttons[side].clear()
			pad_wait_axes[side].clear()
			pad_rearm[side] = false
			_clear_pad(side)
			pad_pair_changed.emit()

func _input(e: InputEvent) -> void:
	if pad_audit_enabled and (e is InputEventJoypadButton or (e is InputEventJoypadMotion and e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT])):
		var matched := PackedStringArray()
		for a in ["pass_ball", "shoot", "lob", "through_ball", "switch_player", "sprint", "finesse", "skill", "pause", "camera", "move_left", "move_right", "move_up", "move_down", "ui_accept", "ui_cancel"]:
			if e.is_action(a): matched.append(a)
		if e is InputEventJoypadButton:
			print("DERBI_PAD_EVENT device=%d button=%d pressed=%s actions=%s" % [e.device, e.button_index, str(e.pressed), ",".join(matched)])
		else:
			print("DERBI_PAD_AXIS device=%d axis=%d value=%.2f actions=%s" % [e.device, e.axis, e.axis_value, ",".join(matched)])
	route_pad_event(e)

# One shared route for autoload, menu and match: the same InputEvent object is handled once.
# Return true when event must not reach any gameplay or menu action.
func route_pad_event(e: InputEvent) -> bool:
	if not (pad_join_open or local_two):
		return false
	if not (e is InputEventJoypadButton or e is InputEventJoypadMotion) or e.device < 0:
		return false
	if e == pad_last_event:
		return pad_last_consumed
	pad_last_event = e
	pad_last_consumed = true
	var side := two_pads.find(e.device)
	if e is InputEventJoypadMotion:
		_remember_idle(e.device, e.axis, e.axis_value)
		if _axis_delta(e.device, e.axis, e.axis_value) >= PAD_JOIN_THRESHOLD:
			pad_last_input = "Son giriş: #%d · Analog %d (%+.2f)" % [e.device, e.axis, e.axis_value]
	elif e.pressed:
		pad_last_input = "Son giriş: #%d · Tuş %d" % [e.device, e.button_index]
	if side < 0:
		var deliberate: bool = (e is InputEventJoypadButton and e.pressed) or (e is InputEventJoypadMotion and _axis_delta(e.device, e.axis, e.axis_value) >= PAD_JOIN_THRESHOLD)
		if deliberate:
			side = two_pads.find(-1)
			if side >= 0:
				two_pads[side] = e.device
				_begin_pad_rearm(side)
				_gate_event(side, e)
				pad_pair_changed.emit()
		return true
	if pad_rearm[side]:
		_gate_event(side, e)
		return true
	pad_last_consumed = false
	if e is InputEventJoypadButton:
		var before: bool = pad_buttons[side].get(e.button_index, false)
		pad_buttons[side][e.button_index] = e.pressed
		if before != e.pressed:
			(pad_down[side] if e.pressed else pad_up[side])[e.button_index] = true
	elif e is InputEventJoypadMotion:
		var before: float = pad_axes[side].get(e.axis, 0.0)
		pad_axes[side][e.axis] = e.axis_value
		if e.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
			var trigger: int = -100 - e.axis
			var threshold := _trigger_press_threshold()
			if (before > threshold) != (e.axis_value > threshold):
				(pad_down[side] if e.axis_value > threshold else pad_up[side])[trigger] = true
	return false

func flush_pad_edges() -> void:
	for side in 2:
		pad_down[side].clear()
		pad_up[side].clear()

func _pad_action_buttons(action: String) -> Array:
	match action:
		"pass_ball": return [JOY_BUTTON_A]
		"shoot": return [JOY_BUTTON_X if pad_layout == 0 else JOY_BUTTON_B]
		"lob": return [JOY_BUTTON_B if pad_layout == 0 else JOY_BUTTON_X]
		"through_ball": return [JOY_BUTTON_Y]
		"switch_player": return [JOY_BUTTON_LEFT_SHOULDER]
		"sprint": return [JOY_BUTTON_RIGHT_SHOULDER]
		"finesse": return [-100 - JOY_AXIS_TRIGGER_LEFT, JOY_BUTTON_MISC1] if _android_digital_triggers() else [-100 - JOY_AXIS_TRIGGER_LEFT]
		"skill": return [JOY_BUTTON_RIGHT_STICK, -100 - JOY_AXIS_TRIGGER_RIGHT, JOY_BUTTON_PADDLE1] if _android_digital_triggers() else [JOY_BUTTON_RIGHT_STICK, -100 - JOY_AXIS_TRIGGER_RIGHT]
		"right_trigger": return [-100 - JOY_AXIS_TRIGGER_RIGHT, JOY_BUTTON_PADDLE1] if _android_digital_triggers() else [-100 - JOY_AXIS_TRIGGER_RIGHT]
		"pause": return [JOY_BUTTON_START]
		"camera": return [JOY_BUTTON_BACK]
	return []

func pad_action(side: int, action: String, edge := 0) -> bool:
	if not pad_seat_ready(side):
		return false
	for b in _pad_action_buttons(action):
		if edge != 0:
			if (pad_down[side] if edge > 0 else pad_up[side]).get(b, false):
				return true
		elif b < 0:
			if float(pad_axes[side].get(-100 - b, 0.0)) > _trigger_press_threshold():
				return true
		elif pad_buttons[side].get(b, false):
			return true
	return false

# Check actual per-device physical values rather than global InputMap's
# aggregated action states. Two controllers must never complete one chord.
func device_pad_action(device: int, action: String) -> bool:
	for b in _pad_action_buttons(action):
		if b < 0:
			if Input.get_joy_axis(device, -100 - b) > _trigger_press_threshold(): return true
		elif Input.is_joy_button_pressed(device, b):
			return true
	return false

func physical_pad_chord(a: String, b: String, seat: int = -1) -> bool:
	if seat >= 0:
		return pad_action(seat, a) and pad_action(seat, b)
	var any_pad_action := false
	for device in Input.get_connected_joypads():
		var pa := device_pad_action(device, a)
		var pb := device_pad_action(device, b)
		if pa and pb: return true
		any_pad_action = any_pad_action or pa or pb
	# Keep keyboard/touch chords when no physical device is contributing
	# either action. Combining keyboard with a pad is not a pad chord.
	return not any_pad_action and Input.is_action_pressed(a) and Input.is_action_pressed(b)

func pad_vector(side: int) -> Vector2:
	if not pad_seat_ready(side):
		return Vector2.ZERO
	var a: Dictionary = pad_axes[side]
	var b: Dictionary = pad_buttons[side]
	var v := Vector2(a.get(JOY_AXIS_LEFT_X, 0.0), a.get(JOY_AXIS_LEFT_Y, 0.0))
	var d := Vector2(float(b.get(JOY_BUTTON_DPAD_RIGHT, false)) - float(b.get(JOY_BUTTON_DPAD_LEFT, false)), float(b.get(JOY_BUTTON_DPAD_DOWN, false)) - float(b.get(JOY_BUTTON_DPAD_UP, false)))
	if d != Vector2.ZERO:
		return d.limit_length()
	var l := v.length()
	return v.normalized() * clampf((l - 0.20) / 0.80, 0.0, 1.0) if l > 0.20 else Vector2.ZERO

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and local_two:
		# Clear held actions and require physical release before resumed gameplay.
		for side in 2:
			if two_pads[side] >= 0:
				_begin_pad_rearm(side)
				if pad_wait_buttons[side].is_empty() and pad_wait_axes[side].is_empty():
					pad_rearm[side] = false
