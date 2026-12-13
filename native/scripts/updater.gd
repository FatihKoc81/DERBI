class_name Updater
extends CanvasLayer
## Uygulama içi güncelleme (sahip 2026-12-13: "Ayarlara güncelleme koy, APEX'teki gibi çalışsın"). AYARLAR → GÜNCELLEMELERİ DENETLE.
## GitHub'daki DERBİ sürümlerine bakar; APK'sı olan ve gövdesinde "versionCode=N" (N > bu sürüm) yazan sürüm varsa APEX tarzı kart:
## lacivert kart, mavi çerçeve, İNDİR VE KUR / ŞİMDİ DEĞİL. İndirme oyun içinde (İNDİRİLİYOR %N + çubuk), bitince Android kurulum
## ekranı açılır (Godot dosyayı FileProvider ile verir); düğme KUR olur. Bilinmeyen kaynak izni yoksa Android izin ekranını gösterir.

const RELEASES_URL := "https://api.github.com/repos/FatihKoc81/DERBI/releases?per_page=20"
const APK_PATH := "user://derbi-update.apk"
const NAVY := Color(0.043, 0.082, 0.157, 0.98)      # #0B1528
const BLUE := Color(0.184, 0.482, 0.898)            # #2F7BE5
const BLUE_TXT := Color(0.306, 0.627, 1.0)          # #4EA0FF
const GREY := Color(0.302, 0.353, 0.439)            # #4D5A70
const BODY := Color(0.788, 0.827, 0.902)            # #C9D3E6

var _http: HTTPRequest
var _dl: HTTPRequest
var _shade: ColorRect
var _panel: PanelContainer
var _title: Label
var _msg: Label
var _bar: ProgressBar
var _ok: Button
var _no: Button
var _apk_url := ""
var _new_name := ""
var state := "idle"   # idle, checking, info, offer, downloading, ready
signal closed

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 15.0
	add_child(_http)
	_http.request_completed.connect(_on_releases)
	_dl = HTTPRequest.new()
	_dl.download_file = APK_PATH
	_dl.use_threads = true
	add_child(_dl)
	_dl.request_completed.connect(_on_downloaded)
	_build_card()

var _closed_at := -10
## Açık ya da bu karede kapandı (aynı B basışı menüde ayrıca "geri" sayılmasın)
func is_open() -> bool:
	return _panel.visible or Engine.get_process_frames() - _closed_at < 2

## AYARLAR'daki düğme: sonuç ne olursa olsun kartta gösterilir
func check_manual() -> void:
	if state == "downloading":
		_open()
		return
	state = "checking"
	_title.text = "DERBİ GÜNCELLEMESİ"
	_msg.text = "Güncellemeler denetleniyor…"
	_ok.text = "DENETLENİYOR"
	_ok.disabled = true
	_no.text = "KAPAT"
	_bar.visible = false
	_open()
	_no.grab_focus()
	_http.cancel_request()
	if _http.request(RELEASES_URL, ["Accept: application/vnd.github+json", "User-Agent: DERBI-Android-Updater"]) != OK:
		_info("Güncelleme denetlenemedi. İnternet bağlantısını kontrol edip tekrar dene.")

func _info(text: String) -> void:
	state = "info"
	_msg.text = text
	_ok.text = "TEKRAR DENETLE"
	_ok.disabled = false
	_ok.grab_focus()

## Sürüm listesinden bu sürümden yeni, APK'lı en yüksek versionCode'u seçer (doğrulama da kullanır).
static func pick_release(list: Array, current: int) -> Dictionary:
	var best := {}
	var best_vc := current
	var re := RegEx.create_from_string("versionCode=(\\d+)")
	for rel in list:
		if not rel is Dictionary or rel.get("draft", false):
			continue
		var m := re.search(str(rel.get("body", "")))
		if m == null:
			continue
		var vc := int(m.get_string(1))
		if vc <= best_vc:
			continue
		for a in rel.get("assets", []):
			if a is Dictionary and str(a.get("name", "")).to_lower().ends_with(".apk"):
				best_vc = vc
				best = {"code": vc, "url": str(a.get("browser_download_url", "")), "name": str(rel.get("name", "yeni sürüm"))}
				break
	return best

func _on_releases(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if state != "checking":
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_info("Sunucuya ulaşılamadı (%s). İnternet bağlantısını kontrol edip tekrar dene." % (str(code) if code > 0 else "bağlantı yok"))
		return
	var list = JSON.parse_string(body.get_string_from_utf8())
	if not list is Array:
		_info("Sürüm bilgisi okunamadı.")
		return
	var rel := pick_release(list, GameState.VERSION_CODE)
	if rel.is_empty() or str(rel.url) == "":
		_info("En güncel sürümü kullanıyorsun: DERBİ %s" % GameState.VERSION_NAME)
		return
	_apk_url = rel.url
	_new_name = str(rel.name).trim_prefix("DERBİ").trim_prefix(" Android").strip_edges()
	state = "offer"
	_msg.text = "DERBİ %s sürümü indirilsin ve kurulsun mu?" % _new_name
	_ok.text = "İNDİR VE KUR"
	_ok.disabled = false
	_no.text = "ŞİMDİ DEĞİL"
	_ok.grab_focus()

func _on_ok() -> void:
	match state:
		"offer":
			state = "downloading"
			_ok.disabled = true
			_ok.text = "İNDİRİLİYOR %0"
			_bar.visible = true
			_bar.value = 0
			_msg.text = "DERBİ indiriliyor, oyundan çıkma."
			if _dl.request(_apk_url, ["User-Agent: DERBI-Android-Updater"]) != OK:
				_fail()
		"ready":
			_install()
		"info":
			check_manual()

func _process(_d: float) -> void:
	if state == "downloading":
		var total := _dl.get_body_size()
		var got := _dl.get_downloaded_bytes()
		if total > 0:
			var pct := int(100.0 * got / total)
			_bar.value = pct
			_ok.text = "İNDİRİLİYOR %%%d" % pct
		else:
			_ok.text = "İNDİRİLİYOR… %d MB" % (got / 1048576)

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if state != "downloading":
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail()
		return
	state = "ready"
	_bar.value = 100
	_ok.text = "KUR"
	_ok.disabled = false
	_ok.grab_focus()
	_install()

func _install() -> void:
	_msg.text = "İndirme tamam (%100). Kurulum ekranında “Güncelle”ye dokun. İzin istenirse “Bu kaynaktan izin ver”i açıp geri dön ve KUR'a bas."
	if OS.shell_open(ProjectSettings.globalize_path(APK_PATH)) != OK:
		_msg.text = "Kurulum ekranı açılamadı. Ayarlar → Uygulamalar → DERBİ → Bilinmeyen uygulamaları yükle iznini verip KUR'a bas."

func _fail() -> void:
	state = "offer"
	_ok.disabled = false
	_ok.text = "TEKRAR DENE"
	_bar.visible = false
	_msg.text = "İndirilemedi. İnternet bağlantısını kontrol edip tekrar dene."

func _open() -> void:
	_shade.visible = true
	_panel.visible = true

func close() -> void:
	if state == "downloading":
		_dl.cancel_request()
	if state != "ready":
		state = "idle"
	_panel.visible = false
	_shade.visible = false
	_closed_at = Engine.get_process_frames()
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func _outline(fill: Color, stroke: Color, r: int, bw: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.set_corner_radius_all(r)
	s.border_color = stroke
	s.set_border_width_all(bw)
	return s

func _card_button(text: String, stroke: Color, txt: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 92)
	b.add_theme_font_size_override("font_size", 32)
	b.add_theme_color_override("font_color", txt)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", txt.darkened(0.3))
	b.add_theme_stylebox_override("normal", _outline(Color(0, 0, 0, 0), stroke, 30, 3))
	b.add_theme_stylebox_override("hover", _outline(Color(stroke.r, stroke.g, stroke.b, 0.18), stroke, 30, 3))
	b.add_theme_stylebox_override("focus", _outline(Color(stroke.r, stroke.g, stroke.b, 0.28), Color(1, 0.85, 0.2), 30, 4))
	b.add_theme_stylebox_override("pressed", _outline(Color(stroke.r, stroke.g, stroke.b, 0.4), stroke, 30, 3))
	b.add_theme_stylebox_override("disabled", _outline(Color(0, 0, 0, 0), stroke, 30, 3))
	return b

func _build_card() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0, 0.01, 0.03, 0.62)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(center)
	_panel = PanelContainer.new()
	var sb := _outline(NAVY, BLUE, 40, 4)
	sb.content_margin_left = 44
	sb.content_margin_right = 44
	sb.content_margin_top = 48
	sb.content_margin_bottom = 40
	_panel.add_theme_stylebox_override("panel", sb)
	_panel.custom_minimum_size = Vector2(900, 0)
	_panel.visible = false
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 24)
	_panel.add_child(col)
	_title = Label.new()
	_title.text = "DERBİ GÜNCELLEMESİ"
	_title.add_theme_font_size_override("font_size", 40)
	col.add_child(_title)
	_msg = Label.new()
	_msg.add_theme_font_size_override("font_size", 30)
	_msg.add_theme_color_override("font_color", BODY)
	_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_msg.custom_minimum_size = Vector2(812, 0)
	col.add_child(_msg)
	_bar = ProgressBar.new()
	_bar.min_value = 0
	_bar.max_value = 100
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(0, 16)
	_bar.visible = false
	_bar.add_theme_stylebox_override("background", _outline(Color(0.106, 0.165, 0.278), Color(0, 0, 0, 0), 8, 0))
	_bar.add_theme_stylebox_override("fill", _outline(BLUE, Color(0, 0, 0, 0), 8, 0))
	col.add_child(_bar)
	_ok = _card_button("İNDİR VE KUR", BLUE, BLUE_TXT)
	_ok.pressed.connect(_on_ok)
	col.add_child(_ok)
	_no = _card_button("ŞİMDİ DEĞİL", GREY, BODY)
	_no.pressed.connect(close)
	col.add_child(_no)
	_ok.focus_neighbor_bottom = _ok.get_path_to(_no)
	_no.focus_neighbor_top = _no.get_path_to(_ok)
