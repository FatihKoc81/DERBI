class_name Hiz
extends CanvasLayer
## 3.33 akıcılık yöneticisi: maç sürerken 3B çizim çözünürlüğünü telefonun yetiştiği yere ayarlar (arayüz hep tam çözünürlükte).
## Yetmezse sırayla gerçek zamanlı gölgeyi, sonra uzak seyircinin bir bölümünü kapatır; sahne yeniden kurulmaz, kullanıcının
## seçtiği kalite adı değişmez. AYARLAR > HIZ GÖSTERGESİ açıkken üstte kare hızı ve süreleri yazar.

const OLCEK := [1.0, 0.88, 0.77, 0.67, 0.58, 0.5]
const SATIR := [620.0, 800.0, 960.0]      # kaliteye göre en çok 3B çizim yüksekliği (piksel)
const EN_AZ := 440.0

var adim := 0                 # OLCEK basamağı
var ozellik := 0              # 0 hepsi açık, 1 gölge kapalı, 2 seyirci seyrek
var tavan := 0                # bu basamağın üstü yavaş çıktı (yeniden denenmez)
var vp: Viewport
var mac: Node = null          # Match (menüde boş)
var _d := PackedFloat32Array()
var _yavas := 0.0
var _rahat := 0.0
var _bekle := 1.5
var _lbl: Label
var _yaz := 0.0
var _ad := ""

func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_lbl = Label.new()
	_lbl.add_theme_font_size_override("font_size", 24)
	_lbl.add_theme_color_override("font_color", Color(0.75, 1.0, 0.8))
	_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	_lbl.add_theme_constant_override("outline_size", 7)
	_lbl.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_lbl.anchor_top = 1.0
	_lbl.anchor_left = 0.0
	_lbl.offset_left = 40
	_lbl.offset_top = -40
	_lbl.offset_bottom = -4
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lbl.visible = false
	add_child(_lbl)

func gs() -> Node:
	return get_parent()

## Kaliteye göre başlangıç ölçeği (1.0 = ekranın kendi çözünürlüğü)
func taban() -> float:
	var h := float(vp.get_visible_rect().size.y) if vp else 1080.0
	if vp is Window:
		h = float((vp as Window).size.y)
	return minf(1.0, SATIR[clampi(gs().quality, 0, 2)] / maxf(h, 1.0))

func olcek() -> float:
	var h := float((vp as Window).size.y) if vp is Window else 1080.0
	return clampf(taban() * OLCEK[adim], minf(1.0, EN_AZ / maxf(h, 1.0)), 1.0)

## Yeni sahne (menü ya da maç): son maçta öğrenilen basamaktan başlar
func basla(v: Viewport, m: Node) -> void:
	vp = v
	mac = m
	_d.clear()
	_yavas = 0.0
	_rahat = 0.0
	_bekle = 2.5
	if vp:
		RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	_uygula()

func sifirla() -> void:
	adim = 0
	tavan = 0
	ozellik = 0
	_uygula()

func _uygula() -> void:
	if vp == null or not is_instance_valid(vp) or not Stadium.phone():
		return
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	var s := olcek()
	if absf(vp.scaling_3d_scale - s) > 0.004:
		vp.scaling_3d_scale = s

func _process(delta: float) -> void:
	_d.append(delta)
	if _d.size() > 240:
		_d = _d.slice(_d.size() - 180)
	_goster(delta)
	if mac == null or not is_instance_valid(mac) or get_tree().paused or not Stadium.phone() or not gs().auto_quality:
		return
	if Engine.time_scale < 0.99:
		return
	ayarla(delta, gpu_ms())

func gpu_ms() -> float:
	return RenderingServer.viewport_get_measured_render_time_gpu(vp.get_viewport_rid()) if vp and is_instance_valid(vp) else 0.0

## Bir karelik ölçüyü işler (deneme betikleri doğrudan çağırır). true: bir şey değişti
func ayarla(delta: float, gpu: float) -> bool:
	_bekle -= delta
	if _bekle > 0.0:
		return false
	var hedef := 1.0 / (30.0 if gs().fps_mode == 1 else 60.0)
	# tek tük takılma ölçüyü bozmasın: 0.12 sn üstü sayılmaz
	if delta > 0.12 and _yavas <= 0.0:
		return false
	if delta > hedef * 1.22:
		_yavas += delta
		_rahat = 0.0
	else:
		_yavas = maxf(0.0, _yavas - delta * 1.6)
		# ekran kartında bol pay varsa (süre bütçenin %55'inden az) çözünürlük geri çıkar
		_rahat = _rahat + delta if gpu > 0.1 and gpu < hedef * 550.0 else maxf(0.0, _rahat - delta)
	if _yavas > 0.7:
		_yavas = 0.0
		_rahat = 0.0
		_bekle = 0.8
		var agir := delta > hedef * 1.9
		if adim < OLCEK.size() - 1 and olcek() > OLCEK[-1] * taban() + 0.001:
			adim = mini(adim + (2 if agir else 1), OLCEK.size() - 1)
			tavan = maxi(tavan, adim)
			_uygula()
			return true
		if ozellik < 2:
			ozellik += 1
			if mac and mac.has_method("hiz_ozellik"):
				mac.hiz_ozellik(ozellik)
			return true
	elif _rahat > 6.0:
		_rahat = 0.0
		_bekle = 0.8
		if adim > 0:
			adim -= 1
			_uygula()
			return true
	return false

func _goster(delta: float) -> void:
	_lbl.visible = gs().hiz_goster
	if not _lbl.visible:
		return
	_yaz -= delta
	if _yaz > 0.0 or _d.size() < 5:
		return
	_yaz = 0.5
	var n := mini(_d.size(), 60)
	var a := Array(_d.slice(_d.size() - n))
	var top := 0.0
	for x in a:
		top += x
	a.sort()
	if _ad == "":
		_ad = RenderingServer.get_video_adapter_name()
	var rid := vp.get_viewport_rid() if vp and is_instance_valid(vp) else RID()
	var cpu := RenderingServer.viewport_get_measured_render_time_cpu(rid) if rid.is_valid() else 0.0
	var boy: Vector2 = Vector2((vp as Window).size) if vp is Window else Vector2.ZERO
	var s := vp.scaling_3d_scale if rid.is_valid() else 1.0
	_lbl.text = "%d FPS   kare %.1f ms (en uzun %.1f)   GPU %.1f   CPU %.1f+%.1f   3B %d×%d   %s%s   %s   %s" % [
		roundi(n / maxf(top, 0.001)), top / n * 1000.0, float(a[-1]) * 1000.0, gpu_ms(), cpu,
		(Performance.get_monitor(Performance.TIME_PROCESS) + Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1000.0,
		roundi(boy.x * s), roundi(boy.y * s), gs().QUALITY_NAMES[gs().quality], ["", " G-", " G- S-"][ozellik], _ad, gs().VERSION_NAME]
