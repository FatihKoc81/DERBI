class_name Updater
extends CanvasLayer
## Tek dokunuşla güvenli güncelleme denetimi, indirme ve Android kurulum onayı.
const RELEASE_TAG := "derbi-test-latest"
const ASSET_NAME := "DERBI-Test.apk"
const EXPECT_PACKAGE := "com.derbi.mobile.test"
const PLAY_PACKAGE := "com.derbi.mobile"
const EXPECT_CERT := "c1ef0a809a527457611a17f662ecf95394ae3d56e71e2af6fd68b78ecd7b0ae0"
const GAME_LABEL := "DERBİ Test"
const USER_AGENT := "DERBI-Android-Updater"
const RELEASES_URL := "https://api.github.com/repos/FatihKoc81/DERBI/releases?per_page=100"
const DOWNLOAD_BASE := "https://github.com/FatihKoc81/DERBI/releases/download/"
const DOWNLOAD_URL := DOWNLOAD_BASE + RELEASE_TAG + "/" + ASSET_NAME
const PLAY_STORE_URL := "https://play.google.com/store/apps/details?id=" + PLAY_PACKAGE
const APK_PATH := "user://derbi-update.apk"
const PART_PATH := APK_PATH + ".part"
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
var _pending: Dictionary = {}
var _manual := false
var _closed_at := -10
var state := "idle"
signal closed

func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	_http = HTTPRequest.new()
	_http.timeout = 20.0
	_http.body_size_limit = 1048576
	add_child(_http)
	_http.request_completed.connect(_on_releases)
	_dl = HTTPRequest.new()
	_dl.download_file = PART_PATH
	_dl.use_threads = true
	_dl.timeout = 600.0
	_dl.body_size_limit = 1073741824
	add_child(_dl)
	_dl.request_completed.connect(_on_downloaded)
	_build_card()

func is_open() -> bool:
	return _panel.visible or Engine.get_process_frames() - _closed_at < 2

static func use_play() -> bool:
	return OS.has_feature("play") or OS.has_feature("google_play")

static func update_route(play_channel: bool) -> String:
	return PLAY_STORE_URL if play_channel else RELEASES_URL

func check_manual() -> void:
	# Play sürümü asla dışarıdan APK denetlemez/indirmez. ARENA gibi resmî mağazayı doğrudan açar.
	if use_play():
		_manual = true
		var err := OS.shell_open(update_route(true))
		if err != OK:
			_title.text = "DERBİ GÜNCELLEMESİ"
			_open()
			_info("Play Store açılamadı. Mağazadan güncellemeyi denetle.")
		return
	if state in ["checking", "downloading", "verifying"]:
		_manual = true
		_open()
		return
	_start_check(true)

func check() -> void:
	if not use_play() and state == "idle":
		_start_check(false)

func _start_check(manual: bool) -> void:
	if use_play():
		return
	_manual = manual
	_pending.clear()
	state = "checking"
	_title.text = GAME_LABEL + " GÜNCELLEMESİ"
	_msg.text = "Güncellemeler denetleniyor…"
	_ok.text = "DENETLENİYOR"
	_ok.disabled = true
	_no.text = "İPTAL"
	_bar.visible = false
	if _manual:
		_open()
		_no.grab_focus()
	_http.cancel_request()
	if _http.request(update_route(false), ["Accept: application/vnd.github+json", "User-Agent: " + USER_AGENT]) != OK:
		_info("Güncelleme denetlenemedi. İnternet bağlantısını kontrol edip tekrar dene.")

func _info(message: String) -> void:
	state = "info" if _manual else "idle"
	if not _manual:
		return
	_msg.text = message
	_ok.text = "TEKRAR DENE"
	_ok.disabled = false
	_bar.visible = false
	_no.text = "KAPAT"
	_ok.grab_focus()

func _on_releases(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if state != "checking" or use_play():
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_info("Sürüm bilgisi alınamadı (%s). İnterneti kontrol edip tekrar dene." % (str(code) if code > 0 else "bağlantı yok"))
		return
	var releases = JSON.parse_string(body.get_string_from_utf8())
	if not releases is Array:
		_info("Sürüm bilgisi doğrulanamadı.")
		return
	var newest := latest_test_code(releases)
	if newest <= 0:
		_info("Sürüm numarası doğrulanamadı.")
		return
	if newest <= GameState.VERSION_CODE:
		_info("En güncel sürümü kullanıyorsun: %s %s" % [GAME_LABEL, GameState.VERSION_NAME])
		return
	_pending = pick_release(releases, GameState.VERSION_CODE)
	if _pending.is_empty() or int(_pending.code) != newest:
		_info("Yeni sürümün güvenli APK bilgisi eksik. Daha sonra tekrar dene.")
		return
	if _manual:
		_begin_download()
	else:
		state = "offer"
		_msg.text = "%s yeni sürümü hazır." % GAME_LABEL
		_ok.text = "İNDİR VE KUR"
		_ok.disabled = false
		_no.text = "ŞİMDİ DEĞİL"
		_open()
		_ok.grab_focus()

func _begin_download() -> void:
	if use_play() or _pending.is_empty():
		return
	state = "downloading"
	_open()
	_ok.disabled = true
	_ok.text = "İNDİRİLİYOR %0"
	_no.text = "İPTAL"
	_bar.visible = true
	_bar.value = 0
	_msg.text = "%s indiriliyor…" % GAME_LABEL
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PART_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(APK_PATH))
	if _dl.request(str(_pending.url), ["User-Agent: " + USER_AGENT, "Accept-Encoding: identity"]) != OK:
		_fail("İndirme başlatılamadı. Tekrar dene.")

func _process(_d: float) -> void:
	if state == "downloading":
		var got := _dl.get_downloaded_bytes()
		var total := int(_pending.get("size", 0))
		if total > 0:
			var pct := clampi(int(100.0 * got / total), 0, 99)
			_bar.value = pct
			_ok.text = "İNDİRİLİYOR %%%d" % pct

func _on_downloaded(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if state != "downloading":
		return
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_fail("İndirilemedi (%s). İnternet bağlantısını kontrol edip tekrar dene." % str(code))
		return
	state = "verifying"
	_ok.text = "DOĞRULANIYOR"
	_msg.text = "Dosyanın bütünlüğü, paket adı ve imzası denetleniyor…"
	await get_tree().process_frame
	if state != "verifying":
		return
	if not verify_apk(PART_PATH, _pending):
		_fail("APK güvenlik doğrulamasından geçmedi. Kurulum yapılmadı.")
		return
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(PART_PATH), ProjectSettings.globalize_path(APK_PATH)) != OK:
		_fail("APK kaydedilemedi. Boş alanı kontrol et.")
		return
	state = "ready"
	_bar.value = 100
	_ok.text = "KUR"
	_ok.disabled = false
	_no.text = "KAPAT"
	_ok.grab_focus()
	_install()

func _install() -> void:
	if state != "ready" or use_play():
		return
	if not verify_apk(APK_PATH, _pending):
		_fail("APK artık doğrulanamıyor. Tekrar indir.")
		return
	_msg.text = "İndirme tamam (%100). Android kurulum ekranında Güncelle'yi onayla. İzin isterse kaynağa izin ver; geri dönüp KUR'a dokun."
	if not OS.has_feature("android") or OS.shell_open(ProjectSettings.globalize_path(APK_PATH)) != OK:
		_msg.text = "Kurulum ekranı açılamadı. Android ayarlarında bu kaynağın yükleme iznini kontrol et ve KUR'a dokun."

func _on_ok() -> void:
	match state:
		"offer": 
			_manual = true
			_begin_download()
		"ready":
			_install()
		"info":
			check_manual()

func _fail(message: String) -> void:
	_dl.cancel_request()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PART_PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(APK_PATH))
	_manual = true
	_info(message)

func _open() -> void:
	_shade.visible = true
	_panel.visible = true

func close() -> void:
	_http.cancel_request()
	_dl.cancel_request()
	if state != "ready":
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PART_PATH))
	state = "idle"
	_panel.visible = false
	_shade.visible = false
	_closed_at = Engine.get_process_frames()
	closed.emit()

func _close() -> void:
	close()

func _unhandled_input(event: InputEvent) -> void:
	if _panel.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

# Sabit GitHub kanalının SHA-256 özeti + APK içindeki paket/sürüm ve imzacı yaprağı.
# Android Package Installer ayrıca APK'nın gerçek imzasını doğrular ve kullanıcıya onay sorar.
static func release_code(rel: Dictionary) -> int:
	var m := RegEx.create_from_string("versionCode=(\\d+)").search(str(rel.get("body", "")))
	return int(m.get_string(1)) if m != null else 0

# Eski sabit kanal + doğrulanmış değişmez Test sürüm etiketleri. Başka oyun/Play/diagnostic
# sürümleri, taslaklar, yanlış sürüm bilgileri ve serbest URL'ler kabul edilmez.
static func release_channel(rel: Dictionary) -> Dictionary:
	if rel.get("draft", false):
		return {}
	var vc := release_code(rel)
	if vc <= 0 or vc > 2147483647:
		return {}
	var tag := str(rel.get("tag_name", ""))
	if tag == RELEASE_TAG:
		return {"code": vc, "asset": ASSET_NAME, "url": DOWNLOAD_URL}
	var parsed := RegEx.create_from_string("^derbi-test-([0-9]+[.][0-9]+[.][0-9]+)-v([0-9]+)$").search(tag)
	if parsed == null or int(parsed.get_string(2)) != vc:
		return {}
	var asset := "DERBI-" + parsed.get_string(1) + "-Test.apk"
	return {"code": vc, "asset": asset, "url": DOWNLOAD_BASE + tag + "/" + asset}

static func latest_test_code(list: Array) -> int:
	var best := 0
	for rel in list:
		if rel is Dictionary:
			var channel := release_channel(rel)
			if not channel.is_empty():
				best = maxi(best, int(channel.code))
	return best

static func pick_release(list: Array, current: int) -> Dictionary:
	var selected: Dictionary = {}
	for rel in list:
		if not rel is Dictionary:
			continue
		var channel := release_channel(rel)
		if channel.is_empty() or int(channel.code) <= current or int(channel.code) <= int(selected.get("code", 0)):
			continue
		var assets = rel.get("assets", [])
		if not assets is Array:
			continue
		for asset in assets:
			if not asset is Dictionary or asset.get("name", "") != channel.asset or asset.get("browser_download_url", "") != channel.url:
				continue
			var digest := str(asset.get("digest", "")).to_lower()
			var size := int(asset.get("size", 0))
			if asset.get("state", "") != "uploaded" or size < 1024 or size > 1073741824 or not RegEx.create_from_string("^sha256:[0-9a-f]{64}$").search(digest):
				continue
			selected = {"code": channel.code, "url": channel.url, "name": str(rel.get("name", "yeni sürüm")), "sha": digest.substr(7), "size": size}
			break
	return selected

static func _lp(d: PackedByteArray, p: int) -> Dictionary:
	if p < 0 or p + 4 > d.size():
		return {}
	var n := d.decode_u32(p)
	if n > d.size() - p - 4:
		return {}
	return {"data": d.slice(p + 4, p + 4 + n), "end": p + 4 + n}

static func _cert_from_signers(d: PackedByteArray) -> String:
	var seq := _lp(d, 0)
	if seq.is_empty() or seq.end != d.size():
		return ""
	var one := _lp(seq.data, 0)
	if one.is_empty() or one.end != seq.data.size():
		return ""
	var signed := _lp(one.data, 0)
	if signed.is_empty():
		return ""
	var digs := _lp(signed.data, 0)
	if digs.is_empty():
		return ""
	var certs := _lp(signed.data, digs.end)
	if certs.is_empty():
		return ""
	var cert := _lp(certs.data, 0)
	if cert.is_empty() or cert.data.is_empty():
		return ""
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(cert.data)
	return ctx.finish().hex_encode()

static func apk_signer_matches(path: String, expected: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var n := f.get_length()
	if n < 46:
		return false
	var tail_n := mini(n, 65557)
	f.seek(n - tail_n)
	var tail := f.get_buffer(tail_n)
	var end := -1
	for i in range(tail.size() - 22, -1, -1):
		if tail.decode_u32(i) == 0x06054b50 and i + 22 + tail.decode_u16(i + 20) == tail.size():
			end = i
			break
	if end < 0:
		return false
	var cd := tail.decode_u32(end + 16)
	if cd < 32 or cd > n - tail_n + end:
		return false
	f.seek(cd - 24)
	var footer := f.get_buffer(24)
	if footer.size() != 24 or footer.slice(8).get_string_from_ascii() != "APK Sig Block 42":
		return false
	var block_n := footer.decode_u64(0)
	if block_n < 24 or block_n > 16777216 or block_n + 8 > cd:
		return false
	f.seek(cd - block_n - 8)
	var block := f.get_buffer(block_n + 8)
	if block.size() != block_n + 8 or block.decode_u64(0) != block_n:
		return false
	var p := 8
	var stop := block.size() - 24
	var found := false
	while p < stop:
		if stop - p < 12:
			return false
		var len_pair := block.decode_u64(p)
		if len_pair < 4 or len_pair > stop - p - 8:
			return false
		var id := block.decode_u32(p + 8)
		if id in [0x7109871a, 0xf05368c0, 0x1b93ad61]:
			if _cert_from_signers(block.slice(p + 12, p + 8 + len_pair)) != expected:
				return false
			found = true
		p += 8 + len_pair
	return found and p == stop

static func _pool_string(pool: PackedByteArray, idx: int) -> String:
	if pool.size() < 28 or idx < 0 or idx >= pool.decode_u32(8):
		return ""
	var header := pool.decode_u16(2)
	var offset := header + 4 * idx
	if offset + 4 > pool.size():
		return ""
	var p := pool.decode_u32(20) + pool.decode_u32(offset)
	if p + 2 > pool.size():
		return ""
	if (pool.decode_u32(16) & 0x100) != 0:
		p += 2 if (pool[p] & 0x80) != 0 else 1
		if p >= pool.size():
			return ""
		var bytes := int(pool[p])
		p += 1
		if (bytes & 0x80) != 0:
			if p >= pool.size():
				return ""
			bytes = ((bytes & 0x7f) << 8) | int(pool[p])
			p += 1
		if bytes > pool.size() - p:
			return ""
		return pool.slice(p, p + bytes).get_string_from_utf8()
	var chars := pool.decode_u16(p)
	p += 2
	if (chars & 0x8000) != 0:
		if p + 2 > pool.size():
			return ""
		chars = ((chars & 0x7fff) << 16) | pool.decode_u16(p)
		p += 2
	if chars > (pool.size() - p) / 2:
		return ""
	return pool.slice(p, p + chars * 2).get_string_from_utf16()

static func apk_manifest_matches(path: String, expected_package: String, expected_code: int) -> bool:
	var zip := ZIPReader.new()
	if zip.open(path) != OK or not zip.file_exists("AndroidManifest.xml"):
		return false
	var xml := zip.read_file("AndroidManifest.xml")
	zip.close()
	if xml.size() < 8 or xml.size() > 2097152 or xml.decode_u16(0) != 3:
		return false
	var p := int(xml.decode_u16(2))
	var pool := PackedByteArray()
	while p >= 8 and p + 8 <= xml.size():
		var chunk := xml.decode_u16(p)
		var head := xml.decode_u16(p + 2)
		var size := xml.decode_u32(p + 4)
		if head < 8 or size < head or size > xml.size() - p:
			return false
		if chunk == 1:
			pool = xml.slice(p, p + size)
		elif chunk == 0x0102:
			if size < 36 or pool.is_empty() or _pool_string(pool, xml.decode_u32(p + 20)) != "manifest":
				return false
			var start := p + 16 + xml.decode_u16(p + 24)
			var stride := xml.decode_u16(p + 26)
			var count := xml.decode_u16(p + 28)
			if start < p + 36 or stride < 20 or start + stride * count > p + size:
				return false
			var pkg := ""
			var vc := -1
			var major := 0
			for i in range(count):
				var a := start + stride * i
				var key := _pool_string(pool, xml.decode_u32(a + 4))
				var ns := _pool_string(pool, xml.decode_u32(a))
				var typ := int(xml[a + 15])
				var value := xml.decode_u32(a + 16)
				if key == "package" and typ == 3 and ns == "":
					pkg = _pool_string(pool, value)
				elif key == "versionCode" and ns == "http://schemas.android.com/apk/res/android" and typ in [16, 17]:
					vc = value
				elif key == "versionCodeMajor" and ns == "http://schemas.android.com/apk/res/android" and typ in [16, 17]:
					major = value
			return pkg == expected_package and vc == expected_code and major == 0
		p += size
	return false

static func verify_apk(path: String, release: Dictionary) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() != int(release.get("size", 0)):
		return false
	f.close()
	return FileAccess.get_sha256(path).to_lower() == release.get("sha", "") and apk_manifest_matches(path, EXPECT_PACKAGE, int(release.get("code", 0))) and apk_signer_matches(path, EXPECT_CERT)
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
	_title.text = GAME_LABEL + " GÜNCELLEMESİ"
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
