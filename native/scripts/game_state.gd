extends Node
## Ayarlar, takım seçimi, rekorlar ve giriş haritası (autoload: GameState).

const VERSION_CODE := 6
const VERSION_NAME := "0.5.0"
const CFG_PATH := "user://derbi.cfg"
const DIFF_NAMES := ["KOLAY", "NORMAL", "ZOR", "EFSANE"]
const DURATIONS := [4, 6, 8, 10]          # gerçek dakika (iki yarı toplamı)
const CAMERA_NAMES := ["YAYIN", "YAKIN", "GENİŞ"]
const QUALITY_NAMES := ["DÜŞÜK", "ORTA", "YÜKSEK"]

var difficulty := 1
var duration_idx := 0
var camera_mode := 0
var quality := 2
var night := false
var time_of_day := 2           # 0 gündüz, 1 akşam, 2 gece
var weather := 0               # 0 açık, 1 yağmur
var match_kind := "friendly"   # friendly, league, cup (kupada beraberlik → uzatma + penaltı)
var user_formation := ""       # boş: kulübün dizilişi
var user_style := ""           # boş: kulübün oyun anlayışı
var auto_subs := true          # insan takımında da otomatik oyuncu değişikliği
var home_team := 0
var away_team := 1
var demo := false                 # iki takım da bilgisayar (doğrulama / vitrin)
var wins := 0
var draws := 0
var losses := 0
var goals_for := 0
var goals_against := 0
var last_result: Dictionary = {}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_load()
	_setup_input()
	# Akıcılık: fizik adımı ekran yenileme hızına eşit (90/120 Hz ekranlarda takılma olmaz)
	var hz := DisplayServer.screen_get_refresh_rate()
	if hz > 0.0 and not OS.has_feature("editor"):
		Engine.physics_ticks_per_second = clampi(int(round(hz)), 60, 120)
		Engine.max_physics_steps_per_frame = 4
	if RenderingServer.get_rendering_device() == null and not OS.has_feature("editor") and not _loaded_once:
		quality = 0

var _loaded_once := false

func match_seconds() -> float:
	return float(DURATIONS[duration_idx]) * 60.0

func record_result(gf: int, ga: int) -> void:
	goals_for += gf
	goals_against += ga
	if gf > ga:
		wins += 1
	elif gf == ga:
		draws += 1
	else:
		losses += 1
	save()

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) != OK:
		return
	_loaded_once = true
	difficulty = int(cfg.get_value("ayar", "zorluk", difficulty))
	duration_idx = int(cfg.get_value("ayar", "sure", duration_idx))
	camera_mode = int(cfg.get_value("ayar", "kamera", camera_mode))
	quality = int(cfg.get_value("ayar", "kalite", quality))
	night = bool(cfg.get_value("ayar", "gece", night))
	time_of_day = int(cfg.get_value("ayar", "saat", 2 if night else 0))
	weather = int(cfg.get_value("ayar", "hava", weather))
	user_formation = str(cfg.get_value("taktik", "dizilis", user_formation))
	user_style = str(cfg.get_value("taktik", "anlayis", user_style))
	auto_subs = bool(cfg.get_value("taktik", "oto_degisiklik", auto_subs))
	home_team = int(cfg.get_value("ayar", "ev", home_team))
	away_team = int(cfg.get_value("ayar", "dep", away_team))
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

func save() -> void:
	if demo:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("ayar", "zorluk", difficulty)
	cfg.set_value("ayar", "sure", duration_idx)
	cfg.set_value("ayar", "kamera", camera_mode)
	cfg.set_value("ayar", "kalite", quality)
	cfg.set_value("ayar", "gece", time_of_day == 2)
	cfg.set_value("ayar", "saat", time_of_day)
	cfg.set_value("ayar", "hava", weather)
	cfg.set_value("taktik", "dizilis", user_formation)
	cfg.set_value("taktik", "anlayis", user_style)
	cfg.set_value("taktik", "oto_degisiklik", auto_subs)
	cfg.set_value("ayar", "ev", home_team)
	cfg.set_value("ayar", "dep", away_team)
	cfg.set_value("rekor", "g", wins)
	cfg.set_value("rekor", "b", draws)
	cfg.set_value("rekor", "m", losses)
	cfg.set_value("rekor", "ag", goals_for)
	cfg.set_value("rekor", "yg", goals_against)
	cfg.save(CFG_PATH)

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

func _setup_input() -> void:
	_bind("move_left", [_key(KEY_A), _key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _btn(JOY_BUTTON_DPAD_LEFT)], 0.2)
	_bind("move_right", [_key(KEY_D), _key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _btn(JOY_BUTTON_DPAD_RIGHT)], 0.2)
	_bind("move_up", [_key(KEY_W), _key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _btn(JOY_BUTTON_DPAD_UP)], 0.2)
	_bind("move_down", [_key(KEY_S), _key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _btn(JOY_BUTTON_DPAD_DOWN)], 0.2)
	_bind("pass_ball", [_key(KEY_J), _btn(JOY_BUTTON_A)])
	_bind("shoot", [_key(KEY_K), _btn(JOY_BUTTON_B)])
	_bind("lob", [_key(KEY_U), _btn(JOY_BUTTON_X)])
	_bind("through_ball", [_key(KEY_I), _btn(JOY_BUTTON_Y)])
	_bind("switch_player", [_key(KEY_Q), _btn(JOY_BUTTON_LEFT_SHOULDER)])
	_bind("sprint", [_key(KEY_SHIFT), _btn(JOY_BUTTON_RIGHT_SHOULDER), _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)], 0.3)
	_bind("finesse", [_key(KEY_E), _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)], 0.3)
	_bind("pause", [_key(KEY_ESCAPE), _key(KEY_P), _btn(JOY_BUTTON_START)])
	_bind("camera", [_key(KEY_C), _btn(JOY_BUTTON_BACK)])
	_bind("skill", [_key(KEY_L), _btn(JOY_BUTTON_RIGHT_STICK)])
