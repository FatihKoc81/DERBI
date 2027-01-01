class_name MatchHud
extends CanvasLayer
## Yayın tarzı skor tabelası, radar, güç çubuğu, oyuncu adı, yorum bandı, dokunmatik kontroller, duraklatma.

var match_node: Node
var root: Control
var score_lbl: Label
var clock_lbl: Label
var home_lbl: Label
var away_lbl: Label
var away_score_lbl: Label
var banner_lbl: Label
var banner_t := 0.0
var say_lbl: Label
var say_t := 0.0
var context_bubble: Label
var _bubble_subject: Footballer
var _bubble_t := 0.0
var power_bar: ProgressBar
var radar: Control
var replay_lbl: Label
var pause_panel: PanelContainer
var result_panel: PanelContainer
var touch_root: Control
var touch_stick := Vector2.ZERO
var _stick_idx := -1
var _stick_center := Vector2.ZERO
var _knob: Panel
var _stick_base: Panel
var _btns := {}
var _attacking := true
const SKOR_H := 52
var kunye: Control                 # 3.36: altta iki oyuncu künyesi (sen solda, rakip sağda): arma, numara, soyadı, kondisyon
var _kun := [null, null]
# MED/HIGH show the actual fictional footballer's head, rendered once per player/kit.
# LOW and headless retain the inexpensive existing avatar; portraits never affect play state.
var _portrait_vp: SubViewport
var _portrait_world: Node3D
var _portrait_cam: Camera3D
var _portrait_cache := {}
var _portrait_busy := false
var _portrait_next_ms := 0

const STICK_HOME := Vector2(324, 804)
const STICK_R := 110.0
var _home: Dictionary
var _away: Dictionary
var font_big := 46
var added_lbl: Label
var extra_lbl: Label
var event_box: VBoxContainer
var so_panel: PanelContainer
var so_rows: Array = []
var subs_panel: PanelContainer
var tag: Control                 # kontrol edilen oyuncunun üstünde: ad + kondisyon + şut gücü
var _sub_pick: Footballer = null
var _tidx := [0, 1]               # kulüp sırası (arma çizimi için)
var bug_box: HBoxContainer
var passing_mark: Control
var guc: Control                 # vuruş gücü (oyuncunun ayağının altında)
var duo_tag: Label
var duo_wait: PanelContainer
var duo_wait_text: Label
var sayac: Control               # duran topta kalan süre

func _sb(c: Color, r := 10, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	return s

func _label(parent: Control, text: String, size: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l

func setup(home: Dictionary, away: Dictionary) -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_home = home
	_away = away
	_tts_setup()
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var th := Theme.new()
	th.default_font = load("res://assets/fonts/InterDisplay-SemiBold.otf")
	root.theme = th
	var gs := get_node_or_null("/root/GameState")
	if gs:
		_tidx = [gs.home_team, gs.away_team]
	# Tek satırlı yayın skoru. Forma şeridi ve arma aynı tarafta kalır.
	var ink := Color(0.026, 0.050, 0.104, 0.97)
	var mint := Color(0.23, 0.985, 0.785)
	var bug := HBoxContainer.new()
	bug.position = Vector2(104, 32)
	bug.add_theme_constant_override("separation", 0)
	bug.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bug)
	bug_box = bug
	bug.draw.connect(func():
		var shadow := _sb(Color(0.008, 0.014, 0.026, 0.38), 7)
		bug.draw_style_box(shadow, Rect2(-2, 3, bug.size.x + 4, bug.size.y + 2)))
	clock_lbl = _cell(bug, "00:00", Color(0.045, 0.095, 0.143, 0.98), 112, Color.WHITE)
	var clock_bg := clock_lbl.get_parent() as PanelContainer
	var cap := clock_bg.get_theme_stylebox("panel") as StyleBoxFlat
	cap.corner_radius_top_left = 6
	cap.corner_radius_bottom_left = 6
	cap.border_color = mint
	cap.border_width_bottom = 3
	var left := _strip(home.shirt)
	left.custom_minimum_size = Vector2(7, SKOR_H)
	bug.add_child(left)
	bug.add_child(_flag(home, 0))
	home_lbl = _cell(bug, home.short, ink, 76)
	score_lbl = _cell(bug, "0", mint, 43, ink)
	var sep := _cell(bug, "", mint, 6, ink)
	sep.draw.connect(func():
		sep.draw_line(Vector2(3,11),Vector2(3,SKOR_H-11),Color(0.02,0.16,0.15,0.44),2,true))
	away_score_lbl = _cell(bug, "0", mint, 43, ink)
	away_lbl = _cell(bug, away.short, ink, 76)
	bug.add_child(_flag(away, 1))
	var right := _strip(away.shirt)
	right.custom_minimum_size = Vector2(7, SKOR_H)
	bug.add_child(right)
	for l in [clock_lbl, home_lbl, away_lbl, score_lbl, away_score_lbl, sep]:
		l.add_theme_font_override("font", load("res://assets/fonts/InterDisplay-Bold.otf"))
		l.add_theme_font_size_override("font_size", 32 if l == score_lbl or l == away_score_lbl else 27)
		l.add_theme_constant_override("outline_size", 0)
	clock_lbl.add_theme_font_size_override("font_size", 26)
	# Uzatma süresi ve akan uzatma saati
	added_lbl = _label(root, "", 24, ink)
	added_lbl.add_theme_constant_override("outline_size", 0)
	added_lbl.add_theme_stylebox_override("normal", _sb(Color(1.0, 0.8, 0.3), 1))
	added_lbl.position = Vector2(104, 87)
	added_lbl.visible = false
	extra_lbl = _label(root, "", 24)
	extra_lbl.position = Vector2(180, 86)
	extra_lbl.add_theme_stylebox_override("normal", _sb(ink, 1))
	extra_lbl.add_theme_constant_override("outline_size", 0)
	passing_mark = Control.new()
	passing_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	passing_mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	passing_mark.draw.connect(_draw_pass_mark)
	root.add_child(passing_mark)
	# Olay kartları (sarı/kırmızı kart, oyuncu değişikliği) sol orta
	event_box = VBoxContainer.new()
	event_box.position = Vector2(110, 160)
	event_box.add_theme_constant_override("separation", 10)
	event_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(event_box)
	# Banner
	banner_lbl = _label(root, "", 40, Color.WHITE)
	banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_lbl.position = Vector2(0, 200)
	banner_lbl.size = Vector2(1920, 90)
	banner_lbl.anchor_left = 0
	banner_lbl.anchor_right = 1
	banner_lbl.offset_left = 0
	banner_lbl.offset_right = 0
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 3.10: yayın bandı: yarı saydam koyu şerit + altın çizgiler, kalın kontur (çim ve tribün üstünde okunur)
	var bsb := _sb(Color(0.03, 0.04, 0.07, 0.7), 8)
	bsb.content_margin_left = 30
	bsb.content_margin_right = 30
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 10
	banner_lbl.anchor_left = 0.5
	banner_lbl.anchor_right = 0.5
	banner_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_lbl.add_theme_stylebox_override("normal", bsb)
	banner_lbl.add_theme_constant_override("outline_size", 0)
	banner_lbl.visible = false
	# Yorum bandı: yazıya göre genişleyen koyu hap (ortada)
	say_lbl = _label(root, "", 30, Color(0.94, 0.96, 1.0))
	say_lbl.anchor_left = 0.5
	say_lbl.anchor_right = 0.5
	say_lbl.anchor_top = 0.115
	say_lbl.anchor_bottom = 0.115
	say_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	say_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ssb := _sb(Color(0.02, 0.04, 0.1, 0.72), 22, Color(1, 1, 1, 0.12), 1)
	ssb.content_margin_left = 22
	ssb.content_margin_right = 22
	ssb.content_margin_top = 4
	ssb.content_margin_bottom = 6
	say_lbl.add_theme_stylebox_override("normal", ssb)
	say_lbl.add_theme_constant_override("outline_size", 4)
	say_lbl.visible = false
	# Short, event-linked callout. Uses an original cream/navy style; HUD/TTS remains intact.
	context_bubble = _label(root, "", 25, Color(0.07, 0.11, 0.13))
	context_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	context_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	context_bubble.add_theme_constant_override("outline_size", 0)
	var bubble_style := _sb(Color(0.92, 0.94, 0.86, 0.93), 13, Color(0.10, 0.19, 0.18, 0.9), 2)
	bubble_style.content_margin_left = 13
	bubble_style.content_margin_right = 13
	bubble_style.content_margin_top = 4
	bubble_style.content_margin_bottom = 4
	context_bubble.add_theme_stylebox_override("normal", bubble_style)
	context_bubble.visible = false
	# Güç çubuğu (alt orta)
	power_bar = _bar(root, Color(1.0, 0.55, 0.1))
	power_bar.anchor_left = 0.4
	power_bar.anchor_right = 0.6
	power_bar.anchor_top = 0.78
	power_bar.anchor_bottom = 0.8
	power_bar.visible = false
	# 3.34 oyuncu etiketi: beyaz soyadı, altında turkuaz üçgen; rakibin yalnız adı; güç çubuğu ayağın altında
	tag = Control.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size = Vector2(300, 60)
	tag.visible = false
	root.add_child(tag)
	var tri := Control.new()
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tri.position = Vector2(150, 38)
	tag.add_child(tri)
	tri.draw.connect(func():
		tri.draw_colored_polygon(PackedVector2Array([Vector2(-15, 10), Vector2(15, 10), Vector2(0, 35)]), Color(0.02, 0.1, 0.1, 0.8))
		tri.draw_colored_polygon(PackedVector2Array([Vector2(-11.5, 12), Vector2(11.5, 12), Vector2(0, 31)]), Color(0.05, 0.97, 0.8)))
	kunye = Control.new()
	kunye.mouse_filter = Control.MOUSE_FILTER_IGNORE
	kunye.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	kunye.draw.connect(_kunye_ciz)
	root.add_child(kunye)
	guc = Control.new()
	guc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guc.size = Vector2(90, 16)
	guc.visible = false
	root.add_child(guc)
	guc.draw.connect(func():
		var k := clampf(match_node.charge / 1.2, 0.0, 1.0)
		guc.draw_rect(Rect2(0, 0, 90, 16), Color(0.02, 0.03, 0.03, 0.85))
		guc.draw_rect(Rect2(3, 3, 84, 10), Color(0.16, 0.2, 0.16, 0.9))
		guc.draw_rect(Rect2(3, 3, 84 * k, 10), Color(0.55, 0.95, 0.2) if k < 0.62 else (Color(1.0, 0.82, 0.12) if k < 0.86 else Color(1.0, 0.28, 0.16))))
	sayac = Control.new()
	sayac.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sayac.anchor_left = 0.5
	sayac.anchor_right = 0.5
	sayac.offset_left = -36
	sayac.offset_right = 36
	sayac.offset_top = 24
	sayac.offset_bottom = 96
	sayac.visible = false
	root.add_child(sayac)
	sayac.draw.connect(func():
		var kalan := clampf(12.0 - match_node.state_t, 0.0, 12.0)
		var c := Vector2(36, 36)
		sayac.draw_circle(c, 34, Color(0.05, 0.06, 0.1, 0.82))
		sayac.draw_arc(c, 31, -PI * 0.5, -PI * 0.5 + TAU * kalan / 12.0, 48, Color(0.1, 0.92, 0.75), 5.0, true)
		sayac.draw_string(load("res://assets/fonts/InterDisplay-Bold.otf"), Vector2(0, 48), str(ceili(kalan)), HORIZONTAL_ALIGNMENT_CENTER, 72, 34, Color.WHITE))
	# Radar (alt orta)
	radar = Control.new()
	radar.anchor_left = 0.5
	radar.anchor_right = 0.5
	radar.anchor_top = 1.0
	radar.anchor_bottom = 1.0
	radar.offset_left = -132
	radar.offset_right = 132
	radar.offset_top = -196
	radar.offset_bottom = -26
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.draw.connect(_draw_radar)
	radar.visible = gs != null and gs.radar
	root.add_child(radar)
	replay_lbl = _label(root, "TEKRAR", 38, Color.WHITE)
	replay_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	replay_lbl.position = Vector2(120, 34)
	var rsb := _sb(Color(0.05, 0.62, 0.42, 0.95), 0)
	rsb.skew = Vector2(0.22, 0)
	rsb.content_margin_left = 26
	rsb.content_margin_right = 26
	rsb.content_margin_top = 4
	rsb.content_margin_bottom = 4
	replay_lbl.add_theme_stylebox_override("normal", rsb)
	replay_lbl.add_theme_constant_override("outline_size", 0)
	replay_lbl.visible = false
	gec_btn = Control.new()
	gec_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gec_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	gec_btn.offset_left = -520
	gec_btn.offset_right = -120
	gec_btn.offset_top = -132
	gec_btn.offset_bottom = -34
	gec_btn.visible = false
	root.add_child(gec_btn)
	gec_btn.draw.connect(func():
		var s := gec_btn.size
		gec_btn.draw_rect(Rect2(Vector2.ZERO, s), Color(0.06, 0.07, 0.09, 0.82))
		gec_btn.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.12), false, 2.0)
		var c := s * 0.5
		gec_btn.draw_polyline(PackedVector2Array([c + Vector2(-20, -24), c + Vector2(6, 0), c + Vector2(-20, 24)]), Color.WHITE, 8.0, true)
		gec_btn.draw_line(c + Vector2(20, -26), c + Vector2(20, 26), Color.WHITE, 8.0, true))
	_build_touch()
	_build_pause()
	_build_results()
	# Açılış örtüsü: ilk kareler (gölge/şader derlemesi) siyahın arkasında kalır, sonra yumuşakça açılır
	var cover := ColorRect.new()
	cover.color = Color.BLACK
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cover)
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_property(cover, "modulate:a", 0.0, 0.45)
	tw.tween_callback(cover.queue_free)

## DERBİ işareti: eğik iki kanat (panolardaki çizimle aynı)
func _derbi_isareti(c: CanvasItem, r: Rect2, col: Color) -> void:
	var f := func(a: Array) -> PackedVector2Array:
		var o := PackedVector2Array()
		for v in a:
			o.append(r.position + Vector2(v[0], v[1]) * r.size)
		return o
	c.draw_colored_polygon(f.call([[0, 1], [0.3, 0], [0.745, 0], [0.627, 0.4], [0.46, 0.4], [0.27, 1]]), col)
	c.draw_colored_polygon(f.call([[0.39, 1], [0.525, 0.56], [0.71, 0.56], [0.864, 0], [1, 0], [0.69, 1]]), Color(col, 0.55))

func _isim(parent: Control) -> Label:
	var l := _label(parent, "", 27)
	l.size = Vector2(300, 34)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 0)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _soyad(n: String) -> String:
	return n.get_slice(" ", n.get_slice_count(" ") - 1)

func _flag(_t: Dictionary, side := 0) -> Control:
	# Kulüp arması (forma renklerinden kurgusal arma)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.065, 0.11, 0.93), 0))
	p.custom_minimum_size = Vector2(40, SKOR_H)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	var ti: int = _tidx[side]
	c.draw.connect(func(): UiArt.crest(c, c.size * 0.5, 30, ti, false))
	return p

func _strip(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = Vector2(12, 62)
	return r

func _cell(parent: Control, text: String, bg: Color, w: int, fg := Color.WHITE) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, 0))
	p.custom_minimum_size = Vector2(w, SKOR_H)
	parent.add_child(p)
	var l := _label(p, text, 36, fg)
	if fg.v < 0.5:
		l.add_theme_constant_override("outline_size", 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l

func _bar(parent: Control, c: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.min_value = 0
	b.max_value = 100
	b.show_percentage = false
	b.custom_minimum_size = Vector2(380, 16)
	b.add_theme_stylebox_override("background", _sb(Color(0, 0, 0, 0.6), 8))
	b.add_theme_stylebox_override("fill", _sb(c, 8))
	parent.add_child(b)
	return b

func update_score() -> void:
	score_lbl.text = str(match_node.score[0])
	away_score_lbl.text = str(match_node.score[1])
	for l in [score_lbl, away_score_lbl]:
		l.pivot_offset = l.size * 0.5
		l.scale = Vector2(1.5, 1.5)
		create_tween().tween_property(l, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## 3.34 geçiş perdesi: eğik renkli bant ve DERBİ işareti ekranı süpürür (tekrara giriş/çıkış, tören sonu)
var _perde: Control
var _perde_k := 0.0              # 0 açık, 1 kapalı, 1..2 yana çekilir
func _perde_kur() -> void:
	if _perde:
		return
	_perde = Control.new()
	_perde.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_perde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_perde)
	_perde.draw.connect(func():
		var w := _perde.size.x
		var h := _perde.size.y
		var eg := h * 0.42
		var x0 := lerpf(-eg - 40.0, w + eg, clampf(_perde_k - 1.0, 0.0, 1.0))
		var x1 := lerpf(-eg - 40.0, w + eg, clampf(_perde_k, 0.0, 1.0))
		if x1 - x0 < 1.0:
			return
		var yari := func(a: float, b: float, c: Color) -> void:
			_perde.draw_colored_polygon(PackedVector2Array([Vector2(a + eg, 0), Vector2(b + eg, 0), Vector2(b, h), Vector2(a, h)]), c)
		yari.call(x0 - 90.0, x1 + 90.0, Color(0.03, 0.3, 0.24, 0.9))
		yari.call(x0, x1, Color(0.05, 0.62, 0.42))
		var ic := clampf(1.0 - absf(_perde_k - 1.0) * 3.0, 0.0, 1.0)
		if ic > 0.0:
			var s := h * 0.34
			_derbi_isareti(_perde, Rect2(Vector2(w - s * 1.1, h - s) * 0.5, Vector2(s * 1.1, s)), Color(1, 1, 1, ic)))

func _perde_ayar(k: float) -> void:
	_perde_k = k
	_perde.queue_redraw()

func perde_kapat() -> void:
	_perde_kur()
	if _perde_k > 0.0 and _perde_k < 1.01:
		return
	_perde_k = 0.001
	create_tween().tween_method(_perde_ayar, 0.001, 1.0, 0.2)

func perde() -> void:
	_perde_kur()
	_perde.move_to_front()
	var tw := create_tween()
	_perde_ayar(1.0)
	tw.tween_interval(0.12)
	tw.tween_method(_perde_ayar, 1.0, 2.0, 0.32)
	tw.tween_callback(func(): _perde_ayar(0.0))

## 3.34 kadro kartı: takım başlığı, diziliş ve sahaya dizilmiş ilk 11 (kart: forma, numara, puan, soyadı). t = -1: gizle
var kadro: Control
var _kadro_t := -1
func kadro_karti(t: int, k: float) -> void:
	if t < 0:
		if kadro:
			kadro.visible = false
		_kadro_t = -1
		return
	if kadro == null:
		kadro = Control.new()
		kadro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		kadro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(kadro)
		kadro.draw.connect(_kadro_ciz)
	kadro.visible = true
	kadro.modulate.a = clampf(k * 9.0, 0.0, 1.0)
	if _kadro_t != t:
		_kadro_t = t
		kadro.queue_redraw()

func _kadro_ciz() -> void:
	if _kadro_t < 0:
		return
	var m = match_node
	var td: Dictionary = m.team_data[_kadro_t]
	var f := root.theme.default_font
	var fb: Font = load("res://assets/fonts/InterDisplay-Bold.otf")
	var w := kadro.size.x
	var h := kadro.size.y
	var col: Color = td.shirt if (td.shirt as Color).get_luminance() > 0.08 else (td.trim as Color)
	# saha levhası (hafif eğik üst kenar)
	var P := Rect2(w * 0.5 - 520, 150, 1040, h - 190)
	kadro.draw_rect(P, Color(0.03, 0.05, 0.07, 0.72))
	var cz := Color(1, 1, 1, 0.16)
	kadro.draw_rect(P.grow(-18), cz, false, 2.0)
	kadro.draw_line(Vector2(P.position.x + 18, P.position.y + 60), Vector2(P.end.x - 18, P.position.y + 60), cz, 2.0)
	kadro.draw_arc(Vector2(P.get_center().x, P.position.y + 60), 130, 0, PI, 40, cz, 2.0, true)
	kadro.draw_rect(Rect2(P.get_center().x - 230, P.end.y - 18 - 150, 460, 150), cz, false, 2.0)
	kadro.draw_rect(Rect2(P.get_center().x - 110, P.end.y - 18 - 58, 220, 58), cz, false, 2.0)
	# başlık şeridi
	var y0 := 46.0
	kadro.draw_colored_polygon(PackedVector2Array([Vector2(0, y0), Vector2(860, y0), Vector2(815, y0 + 110), Vector2(0, y0 + 110)]), col.darkened(0.12))
	kadro.draw_colored_polygon(PackedVector2Array([Vector2(560, y0 + 60), Vector2(835, y0 + 60), Vector2(815, y0 + 110), Vector2(540, y0 + 110)]), Color(0.04, 0.05, 0.08, 0.92))
	UiArt.crest(kadro, Vector2(178, y0 + 55), 92, _tidx[_kadro_t], false)
	var yz := Color.WHITE if col.darkened(0.12).get_luminance() < 0.55 else Color(0.05, 0.06, 0.1)
	kadro.draw_string(fb, Vector2(246, y0 + 48), str(td.name), HORIZONTAL_ALIGNMENT_LEFT, 580, 40, yz)
	kadro.draw_string(f, Vector2(246, y0 + 90), "Takım gücü %d" % int(td.rating), HORIZONTAL_ALIGNMENT_LEFT, 300, 27, Color(yz, 0.85))
	kadro.draw_string(fb, Vector2(560, y0 + 97), str(td.formation), HORIZONTAL_ALIGNMENT_CENTER, 260, 30, Color.WHITE)
	var bs: String = m.GS.match_title
	if bs != "":
		kadro.draw_string_outline(f, Vector2(w - 700, y0 + 40), bs, HORIZONTAL_ALIGNMENT_RIGHT, 580, 30, 6, Color(0, 0, 0, 0.6))
		kadro.draw_string(f, Vector2(w - 700, y0 + 40), bs, HORIZONTAL_ALIGNMENT_RIGHT, 580, 30, Color.WHITE)
	# kartlar: kaleci altta, hücum üstte; x yayılımı dizilişten
	for p in m.teams[_kadro_t]:
		var sl: Vector2 = p.slot
		var c := Vector2(P.get_center().x + sl.y / 27.0 * 440.0, lerpf(P.end.y - 92, P.position.y + 92, clampf((sl.x + 50.0) / 45.0, 0.0, 1.0)))
		var r := Rect2(c - Vector2(52, 66), Vector2(104, 112))
		kadro.draw_rect(r.grow(3), Color(0, 0, 0, 0.45))
		kadro.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]), PackedColorArray([col.lightened(0.18), col, col.darkened(0.45), col.darkened(0.35)]))
		kadro.draw_string(fb, r.position + Vector2(0, 74), str(p.number), HORIZONTAL_ALIGNMENT_CENTER, 104, 62, yz)
		kadro.draw_rect(Rect2(r.position, Vector2(38, 28)), Color(0.04, 0.05, 0.08, 0.85))
		kadro.draw_string(fb, r.position + Vector2(0, 21), str(p.overall), HORIZONTAL_ALIGNMENT_CENTER, 38, 19, Color(1, 0.88, 0.4))
		kadro.draw_string(f, r.position + Vector2(0, 103), str(p.pos_label), HORIZONTAL_ALIGNMENT_CENTER, 104, 18, Color(yz, 0.8))
		var ad := _soyad(p.pname)
		kadro.draw_string_outline(f, Vector2(c.x - 90, r.end.y + 24), ad, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, 5, Color(0, 0, 0, 0.7))
		kadro.draw_string(f, Vector2(c.x - 90, r.end.y + 24), ad, HORIZONTAL_ALIGNMENT_CENTER, 180, 22, Color.WHITE)

var gec_btn: Control             # tören ve tekrarda sağ altta "geç" işareti (ekranın her yerine dokunmak da geçer)

var intro_panel: PanelContainer

func intro_banner(home: Dictionary, away: Dictionary) -> void:
	if home.is_empty():
		if intro_panel:
			var tw := create_tween()
			tw.tween_property(intro_panel, "modulate:a", 0.0, 0.35)
			tw.tween_callback(intro_panel.queue_free)
			intro_panel = null
		return
	intro_panel = PanelContainer.new()
	intro_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.05, 0.1, 0.88), 18, Color(1, 1, 1, 0.25), 2))
	intro_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(intro_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	intro_panel.add_child(col)
	var title: String = match_node.GS.match_title if match_node else ""
	if title != "":
		var tl := _label(col, title, 30, Color(1, 0.85, 0.3))
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 34)
	col.add_child(row)
	row.add_child(_strip(home.shirt))
	var h := _label(row, "%s\n★ %d  %s" % [home.name, home.rating, home.formation], 44)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_label(row, "VS", 58, Color(1, 0.85, 0.3))
	var a := _label(row, "%s\n★ %d  %s" % [away.name, away.rating, away.formation], 44)
	a.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(_strip(away.shirt))
	intro_panel.reset_size()
	var sz := intro_panel.get_combined_minimum_size()
	intro_panel.position = Vector2((root.size.x - sz.x) * 0.5, 640)
	intro_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel()
	tw.tween_property(intro_panel, "modulate:a", 1.0, 0.5)
	tw.tween_property(intro_panel, "position:y", 690.0, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Maç öncesi tören: göz hizası kaydırmada önünden geçilen oyuncunun numarası, adı ve takımı (yayın alt bandı).
var lineup_panel: PanelContainer
var _lineup_main: Label
var _lineup_sub: Label
var _lineup_strip: ColorRect
func lineup_caption(main: String, sub: String, col: Color) -> void:
	if main == "":
		if lineup_panel and lineup_panel.visible:
			lineup_panel.visible = false
		return
	if lineup_panel == null:
		lineup_panel = PanelContainer.new()
		var lsb2 := _sb(Color(0.03, 0.05, 0.1, 0.86), 6, Color(1, 1, 1, 0.22), 2)
		lsb2.content_margin_right = 24
		lineup_panel.add_theme_stylebox_override("panel", lsb2)
		lineup_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(lineup_panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		lineup_panel.add_child(row)
		_lineup_strip = _strip(Color.WHITE)
		_lineup_strip.custom_minimum_size = Vector2(14, 96)
		row.add_child(_lineup_strip)
		var col2 := VBoxContainer.new()
		col2.add_theme_constant_override("separation", 0)
		row.add_child(col2)
		_lineup_main = _label(col2, "", 46)
		_lineup_sub = _label(col2, "", 28, Color(1, 0.85, 0.3))
	if _lineup_main.text != main:
		_lineup_main.text = main
		_lineup_sub.text = sub
		_lineup_strip.color = col
		lineup_panel.reset_size()
		lineup_panel.reset_size.call_deferred()
		lineup_panel.position = Vector2(110, root.size.y - 250)
		lineup_panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(lineup_panel, "modulate:a", 1.0, 0.18)
	lineup_panel.visible = true

## Yazıya göre genişleyen etiketi ekranın ortasına yerleştir (sol kenar eski genişlikte kalmasın).
func _center_lbl(l: Label) -> void:
	var w := l.get_combined_minimum_size().x
	l.offset_left = -w * 0.5
	l.offset_right = w * 0.5

func banner(text: String, t: float) -> void:
	banner_lbl.text = text
	banner_lbl.offset_top = 132.0
	banner_lbl.offset_bottom = 196.0
	banner_lbl.add_theme_font_size_override("font_size", 40)
	banner_lbl.visible = text != ""
	_center_lbl(banner_lbl)
	banner_t = t
	banner_lbl.modulate.a = 1.0
	if text != "":
		banner_lbl.pivot_offset = banner_lbl.get_combined_minimum_size() * 0.5
		banner_lbl.scale = Vector2(1.12, 1.12)
		var tw := create_tween()
		tw.tween_property(banner_lbl, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		banner_lbl.scale = Vector2.ONE

## Devre arası: armalı skor ve iki takımın karşılaştırma çubukları (rows: [ad, ev, dep, metin_ev, metin_dep]).
var half_panel: Control
func halftime_show(title: String, names: Array, score: Array, rows: Array) -> void:
	halftime_hide()
	half_panel = Control.new()
	half_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	half_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	half_panel.offset_left = -430
	half_panel.offset_right = 430
	half_panel.offset_top = -330
	half_panel.offset_bottom = 330
	root.add_child(half_panel)
	half_panel.modulate.a = 0.0
	create_tween().tween_property(half_panel, "modulate:a", 1.0, 0.35)
	var hp := half_panel
	hp.draw.connect(func():
		var f := hp.get_theme_default_font()
		var w := hp.size.x
		UiArt.glass(hp, Rect2(Vector2.ZERO, hp.size), 22, Color(0.04, 0.08, 0.18, 0.93), Color(0.01, 0.02, 0.06, 0.95), Color(0.45, 0.65, 1.0, 0.45))
		hp.draw_rect(Rect2(0, 0, w, 6), Color(0.95, 0.75, 0.15))
		hp.draw_string(f, Vector2(0, 54), title, HORIZONTAL_ALIGNMENT_CENTER, w, 30, Color(1, 0.85, 0.35))
		UiArt.crest(hp, Vector2(120, 130), 80, _tidx[0], false)
		UiArt.crest(hp, Vector2(w - 120, 130), 80, _tidx[1], false)
		hp.draw_string(f, Vector2(0, 150), "%d  -  %d" % [score[0], score[1]], HORIZONTAL_ALIGNMENT_CENTER, w, 64, Color.WHITE)
		hp.draw_string(f, Vector2(30, 205), str(names[0]), HORIZONTAL_ALIGNMENT_LEFT, 360, 22, Color(0.8, 0.88, 1.0))
		hp.draw_string(f, Vector2(w - 390, 205), str(names[1]), HORIZONTAL_ALIGNMENT_RIGHT, 360, 22, Color(0.8, 0.88, 1.0))
		var ca: Color = _kit_col(0)
		var cb: Color = _kit_col(1)
		for i in rows.size():
			var r: Array = rows[i]
			var y := 238.0 + i * 62.0
			hp.draw_string(f, Vector2(0, y + 20), str(r[0]).replace("i", "İ").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.75, 0.82, 0.95))
			hp.draw_string(f, Vector2(40, y + 22), str(r[3]), HORIZONTAL_ALIGNMENT_LEFT, 120, 26, Color.WHITE)
			hp.draw_string(f, Vector2(w - 160, y + 22), str(r[4]), HORIZONTAL_ALIGNMENT_RIGHT, 120, 26, Color.WHITE)
			var tot := maxf(float(r[1]) + float(r[2]), 0.001)
			var bw := w - 80.0
			var fa := float(r[1]) / tot if float(r[1]) + float(r[2]) > 0.0 else 0.5
			hp.draw_rect(Rect2(40, y + 34, bw, 10), Color(1, 1, 1, 0.08))
			hp.draw_rect(Rect2(40, y + 34, maxf(0.0, bw * fa - 2), 10), ca)
			hp.draw_rect(Rect2(40 + bw * fa + 2, y + 34, maxf(0.0, bw * (1.0 - fa) - 2), 10), cb)
		hp.draw_string(f, Vector2(0, hp.size.y - 22), "Devam etmek için dokun veya A tuşuna bas", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(1, 1, 1, 0.55)))

func _kit_col(side: int) -> Color:
	var c: Color = match_node.team_data[side].get("shirt", Color(0.3, 0.5, 1.0)) if match_node else Color(0.3, 0.5, 1.0)
	if c.get_luminance() < 0.12:
		c = c.lightened(0.45)
	return c

func halftime_hide() -> void:
	if half_panel and is_instance_valid(half_panel):
		half_panel.queue_free()
	half_panel = null

func goal_banner(team_short: String, scorer: String, minute: int) -> void:
	banner("GOOOL!  %s\n%s  %d'" % [team_short, scorer, minute], 3.0)
	# 3.31: yazı alt üçte birde: yakın çekimde golü atanın yüzünü kapatmaz
	banner_lbl.add_theme_font_size_override("font_size", 60)
	# sol alt köşe: golü atanın önünü kapatmaz
	banner_lbl.reset_size()
	banner_lbl.offset_left = -root.size.x * 0.5 + 120.0
	banner_lbl.offset_right = banner_lbl.offset_left + banner_lbl.get_combined_minimum_size().x
	banner_lbl.offset_top = root.size.y - 250.0
	banner_lbl.offset_bottom = banner_lbl.offset_top + 160.0
	banner_lbl.pivot_offset = Vector2.ZERO

func say(text: String, important := false, subject: Footballer = null, short_text := "") -> void:
	say_lbl.text = text
	say_lbl.visible = text != "" and match_node.GS.yorum_yazi
	_center_lbl(say_lbl)
	say_t = 3.0
	_bubble_subject = subject
	_bubble_t = 2.6 if is_instance_valid(subject) and not short_text.is_empty() and not important else 0.0
	if context_bubble:
		context_bubble.text = short_text
		context_bubble.reset_size()
		_update_context_bubble(0.0)
	# Sesli yorum: cihazın Türkçe TTS sesi; önemli anlar (gol, kart, devre) konuşmayı keser
	if _tts_voice != "" and not get_tree().paused:
		if important or not DisplayServer.tts_is_speaking():
			DisplayServer.tts_speak(text.replace("GOOOL", "Gooool"), _tts_voice, 90, 1.0, 1.08, 0, important)

var _tts_voice := ""
func _tts_setup() -> void:
	if match_node == null or not match_node.GS.commentary_voice:
		return
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return
	var vs := DisplayServer.tts_get_voices_for_language("tr")
	if vs.size() > 0:
		_tts_voice = vs[0]

func _exit_tree() -> void:
	if _tts_voice != "":
		DisplayServer.tts_stop()

func replay(on: bool) -> void:
	replay_lbl.visible = on
	if on:
		banner("", 0)

var _cine := false
## 3.16.0: seremoni, gol sevinci ve tekrar yayın gibi temiz görünür: mini harita ve oyuncu kutuları gizli (her kare çağrılır).
func cine(on: bool) -> void:
	gec_btn.visible = match_node.state in ["intro", "replay"] and match_node.state_t > 0.6
	bug_box.visible = match_node.state not in ["intro", "replay", "halftime", "fulltime", "et_break"]
	if on == _cine:
		return
	_cine = on
	radar.visible = not on and so_panel == null and match_node.GS.radar
	if on:
		_release_touch()
		for c in [touch_root, tag, guc, power_bar, kunye, passing_mark, sayac, added_lbl, extra_lbl, duo_tag, context_bubble]:
			if c: c.visible = false
	else:
		extra_lbl.visible = true
		_apply_touch_visibility()

func refresh(delta: float) -> void:
	var m = match_node
	var base: float = m.half_end(m.half)
	if m.match_kind == "penalties":
		clock_lbl.text = "PEN"
		extra_lbl.text = ""
	elif m.game_time > base:
		clock_lbl.text = "%02d:00" % int(base / 60.0)
		var over: float = m.game_time - base
		extra_lbl.text = "+%d:%02d" % [int(over / 60.0), int(over) % 60]
	else:
		var minute := int(m.game_time / 60.0)
		var sec := int(m.game_time) % 60
		clock_lbl.text = "%02d:%02d" % [minute, sec]
		extra_lbl.text = ""
	added_lbl.visible = m.added[m.half - 1] > 0 and m.game_time > base - 60.0 and m.state != "fulltime"
	var c: Footballer = m.controlled
	power_bar.visible = m.charging != "" and not guc.visible
	power_bar.value = clampf(m.charge / 1.0, 0.0, 1.2) / 1.2 * 100.0
	_update_tag(m, c)
	if m.local_two:
		_update_duo_tag(m)
	passing_mark.visible = m.preview_receiver != null and m.holder != null and m.preview_owner == m.holder and m.state == "play"
	if passing_mark.visible: passing_mark.queue_redraw()
	# Dokunmatik kontrolleri kapatmadan yayın köşesine al.
	var side := not touch_root.visible
	var anchor := 1.0 if side else 0.5
	if radar.anchor_left != anchor:
		radar.anchor_left = anchor
		radar.anchor_right = anchor
		radar.offset_left = -414 if side else -132
		radar.offset_right = -150 if side else 132
		radar.offset_top = -260 if side else -196
		radar.offset_bottom = -90 if side else -26
	radar.queue_redraw()
	_update_touch_labels(m)

# Aynı kararın göstergesi. Ayak pasında alıcı, ara pasta ayrıca buluşma noktası.
func _draw_pass_mark() -> void:
	var m = match_node
	if m == null or m.state != "play" or m.holder == null or m.holder != m.preview_owner: return
	var rec: Footballer = m.preview_receiver
	if not is_instance_valid(rec) or rec.sent_off or m._seat_value(m.holder.team, "charging") != m.preview_kind: return
	var pt := _ekran(m.camera, rec.position)
	if pt == Vector2.INF: return
	var c := Color(1.0, 0.73, 0.18) if m.preview_danger else Color(0.38, 1.0, 0.85)
	var back := Color(0.015, 0.034, 0.062, 0.83)
	var from := _ekran(m.camera, m.ball.position)
	if from == Vector2.INF: return
	# Ekranın dışında kalan hedefe de yön ver. İşaret yalnız tuş basılıyken çizilir.
	var screen := passing_mark.size
	var safe := Rect2(Vector2(56, 62), screen - Vector2(112, 124))
	if not safe.has_point(pt):
		var delta := pt - from
		var u := delta.normalized()
		var normal := Vector2(-u.y, u.x)
		var edge := safe.end.min(safe.position.max(pt))
		if safe.has_point(from):
			var tx := ((safe.end.x if u.x > 0.0 else safe.position.x) - from.x) / u.x if absf(u.x) > 0.0001 else INF
			var ty := ((safe.end.y if u.y > 0.0 else safe.position.y) - from.y) / u.y if absf(u.y) > 0.0001 else INF
			edge = from + u * minf(tx, ty)
		passing_mark.draw_circle(edge, 21.0, back, true, -1.0, true)
		passing_mark.draw_colored_polygon(PackedVector2Array([edge + u * 13, edge - u * 8 + normal * 11, edge - u * 8 - normal * 11]), c)
		return
	if m.preview_danger:
		var origin := pt + Vector2(0, 28)
		passing_mark.draw_circle(origin, 13, back)
		passing_mark.draw_line(origin - Vector2(0,8), origin + Vector2(0,1), c, 4, true)
		passing_mark.draw_circle(origin + Vector2(0,6), 2, c)
	var radius := clampf(pt.distance_to(_ekran(m.camera, rec.position + Vector3.UP * 1.78)) * 0.41, 18.0, 46.0)
	passing_mark.draw_set_transform(pt, 0.0, Vector2(1.0, 0.42))
	for i in 2:
		var a := PI * i + 0.19
		passing_mark.draw_arc(Vector2.ZERO, radius, a, a + PI - 0.38, 24, back, 8, true)
		passing_mark.draw_arc(Vector2.ZERO, radius, a, a + PI - 0.38, 24, c, 4, true)
	passing_mark.draw_set_transform(Vector2.ZERO)
	if m.preview_kind == "through_ball":
		var meet := _ekran(m.camera, m.preview_point)
		if meet != Vector2.INF and pt.distance_to(meet) > radius * 1.4:
			var length := pt.distance_to(meet)
			var u := pt.direction_to(meet)
			for k in range(ceili(radius), int(length-10), 18):
				passing_mark.draw_circle(pt + u * float(k), 2.3, Color(c,0.85),true,-1.0,true)
			passing_mark.draw_circle(meet, 9.0, back)
			passing_mark.draw_circle(meet, 6.0, c)

func _ekran(cam: Camera3D, wp: Vector3) -> Vector2:
	return Vector2.INF if cam.is_position_behind(wp) else cam.unproject_position(wp)

func _update_tag(m, c: Footballer) -> void:
	var cam: Camera3D = m.camera
	var oyun: bool = cam != null and m.state in ["play", "restart"] and not _cine
	var show: bool = oyun and c != null and not c.sent_off
	var sp := _ekran(cam, c.position + Vector3(0, 2.02 * c.model.scale.y, 0)) if show else Vector2.INF
	tag.visible = show and sp != Vector2.INF
	guc.visible = tag.visible and m.charging != ""
	if tag.visible:
		tag.position = Vector2(sp.x - 150, maxf(sp.y - 76, -6))      # ekranın üstünden taşmasın (uzak taç çizgisi)
		if guc.visible:
			var ap := _ekran(cam, c.position)
			guc.position = Vector2(ap.x - 45, ap.y + 26)
			guc.queue_redraw()
	# rakip: top sahibi, yoksa kontrol ettiğin oyuncuya en yakın rakip
	var o: Footballer = null
	if oyun and m.state == "play":
		if m.holder != null and m.holder != c and (c == null or m.holder.team != c.team):
			o = m.holder
		elif c != null:
			var bd := 11.0
			for p in m.players:
				if p.team != c.team and not p.sent_off:
					var d: float = m.dist2d(p.position, c.position)
					if d < bd:
						bd = d
						o = p
	kunye.visible = oyun
	if oyun:
		if m.local_two:
			o = m.seat_player(1)
		_kun = [c, o if o != null or _kun[1] == null or (c != null and _kun[1].team == c.team) else _kun[1]]
		kunye.queue_redraw()
		_request_portrait()
	var bekle: bool = m.state == "restart" and c != null and m.restart_taker == c and m.state_t > 1.5 and m.human_team >= 0
	sayac.visible = bekle
	if bekle:
		sayac.queue_redraw()

func _update_context_bubble(delta: float) -> void:
	if context_bubble == null: return
	_bubble_t = maxf(0.0, _bubble_t - delta)
	var show := false
	if _bubble_t > 0.0 and is_instance_valid(_bubble_subject) and not _bubble_subject.sent_off and match_node != null and match_node.state == "play" and not _cine and match_node.GS.yorum_yazi and match_node.camera != null:
		var pt := _ekran(match_node.camera, _bubble_subject.position + Vector3.UP * (2.45 * _bubble_subject.model.scale.y))
		var size := context_bubble.get_combined_minimum_size()
		# Projection can run off-screen. Fall back to top commentary rather than lie about an actor.
		if pt != Vector2.INF and Rect2(Vector2(52, 160), root.size - Vector2(104, 320 if touch_root.visible else 246)).has_point(pt):
			var offset := Vector2(32, -size.y-16)
			if _bubble_subject == match_node.controlled: offset.y -= 36.0
			var pos := pt + offset
			context_bubble.position = Vector2(clampf(pos.x, 18.0, maxf(18.0, root.size.x-size.x-18.0)), maxf(124.0, pos.y))
			context_bubble.size = size
			context_bubble.modulate.a = clampf(_bubble_t * 3.0, 0.0, 1.0)
			show = true
	context_bubble.visible = show
	# Keep the original commentary when the speaker is outside the usable screen.
	if show:
		say_lbl.visible = false
	elif _bubble_t > 0.0 and say_t > 0.0 and not _cine and match_node != null and match_node.GS.yorum_yazi:
		say_lbl.visible = true

func _process(delta: float) -> void:
	_duo_connection_ui()
	_update_context_bubble(delta)
	if banner_t > 0.0:
		banner_t -= delta
		banner_lbl.modulate.a = clampf(banner_t * 3.0, 0.0, 1.0)
		if banner_t <= 0.0:
			banner_lbl.text = ""
			banner_lbl.visible = false
	if say_t > 0.0:
		say_t -= delta
		say_lbl.modulate.a = clampf(say_t * 2.0, 0.0, 1.0)
		if say_t <= 0.0:
			say_lbl.visible = false
	if touch_root.visible:
		# Top tuşların arkasına geçtiğinde görüntüyü aç, temas alanı aynı kalsın.
		if match_node and match_node.camera and match_node.state == "play":
			var bp := _ekran(match_node.camera, match_node.ball.position)
			for i in _btns:
				var btn: Button = _btns[i]
				var gap := bp.distance_to(touch_root.size + Vector2(TOUCH_DEFS[i][4])) if bp != Vector2.INF else INF
				var target := 1.0 if _btn_down.has(i) else lerpf(0.30, 1.0, smoothstep(115.0, 216.0, gap))
				btn.modulate.a = move_toward(btn.modulate.a, target, delta * 6.0)
		else:
			for btn in _btns.values(): btn.modulate.a = 1.0
		_dokun_t = 0.0 if _stick_idx >= 0 or not _touch_btn.is_empty() else _dokun_t + delta
		touch_root.modulate.a = move_toward(touch_root.modulate.a, 1.0 if _dokun_t < 2.5 else 0.5, delta * (6.0 if _dokun_t < 2.5 else 0.8))
	if Input.is_action_just_pressed("pause") and match_node and (not match_node.local_two or match_node.online) and match_node.state != "fulltime" and match_node.state != "replay":
		toggle_pause()

func _portrait_key(p: Footballer) -> String:
	return "%d/%d/%d" % [p.get_instance_id(), hash(p.look), hash(p._kit)]

func _request_portrait() -> void:
	if _portrait_busy or DisplayServer.get_name() == "headless" or int(match_node.GS.quality) == 0 or Time.get_ticks_msec() < _portrait_next_ms:
		return
	for p in _kun:
		if is_instance_valid(p):
			var key := _portrait_key(p)
			if not _portrait_cache.has(key):
				_portrait_busy = true
				call_deferred("_capture_portrait", p, key)
				return

func _init_portraits() -> void:
	if is_instance_valid(_portrait_vp): return
	_portrait_vp = SubViewport.new()
	_portrait_vp.size = Vector2i(96, 96)
	_portrait_vp.own_world_3d = true
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_portrait_vp.msaa_3d = Viewport.MSAA_DISABLED
	add_child(_portrait_vp)
	_portrait_world = Node3D.new()
	_portrait_vp.add_child(_portrait_world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.045, 0.07, 0.11)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.91, 0.94, 1.0)
	env.ambient_light_energy = 0.85
	we.environment = env
	_portrait_world.add_child(we)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-32.0, 28.0, 0)
	light.light_energy = 1.10
	light.light_color = Color(1.0, 0.94, 0.86)
	light.shadow_enabled = false
	_portrait_world.add_child(light)
	_portrait_cam = Camera3D.new()
	_portrait_cam.fov = 36.0
	_portrait_cam.near = 0.08
	_portrait_world.add_child(_portrait_cam)
	_portrait_cam.current = true

## Clone only the exact resting skeleton and visual mesh/materials, not PlayerModel.gd.
## This does not call randf, animate the source, alter its skin, or create another gameplay entity.
func _portrait_mesh(p: Footballer) -> Skeleton3D:
	var model := p.model
	if model == null or model.near_inst == null or model.face_inst == null:
		return null
	var source := model.skel
	var sk := Skeleton3D.new()
	for i in source.get_bone_count(): sk.add_bone(source.get_bone_name(i))
	for i in source.get_bone_count():
		sk.set_bone_parent(i, source.get_bone_parent(i))
		sk.set_bone_rest(i, source.get_bone_rest(i))
	sk.reset_bone_poses()
	for i in source.get_bone_count(): sk.set_bone_pose_scale(i, source.get_bone_pose_scale(i))
	sk.scale = model.scale
	for src in [model.near_inst, model.face_inst] + model.yakin_sac:
		if src == null: continue
		var part := MeshInstance3D.new()
		part.mesh = src.mesh
		part.skin = src.skin
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.material_override = src.material_override.duplicate() if src.material_override != null else null
		if part.material_override is ShaderMaterial:
			if src == model.face_inst:
				part.material_override.set_shader_parameter("face_e", Vector4(0.08, 0.0, 0.12, 0.1))
				part.material_override.set_shader_parameter("head_b", Basis.IDENTITY)
			elif src == model.near_inst:
				part.material_override.set_shader_parameter("flutter", 0.0)
		sk.add_child(part)
		part.skeleton = NodePath("..")
	return sk

func _capture_portrait(p: Footballer, key: String) -> void:
	if not is_instance_valid(p):
		_portrait_busy = false
		return
	var sk := _portrait_mesh(p)
	if sk == null:
		_portrait_busy = false
		_portrait_next_ms = Time.get_ticks_msec() + 500
		return
	_init_portraits()
	_portrait_world.add_child(sk)
	var h := sk.scale.y
	_portrait_cam.look_at_from_position(Vector3(0.12, 1.65 * h, 0.78), Vector3(0, 1.58 * h, 0))
	_portrait_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	# Wait on the main SceneTree process, never on a render-thread signal.
	for i in 4: await get_tree().process_frame
	var im := _portrait_vp.get_texture().get_image()
	if im != null and not im.is_empty():
		if _portrait_cache.size() >= 32:
			_portrait_cache.erase(_portrait_cache.keys()[0])
		_portrait_cache[key] = ImageTexture.create_from_image(im)
		if is_instance_valid(kunye): kunye.queue_redraw()
	sk.queue_free()
	_portrait_next_ms = Time.get_ticks_msec() + 250
	_portrait_busy = false

## Künye: 300x40 yarı saydam kutu, üstünde kondisyon çizgisi, dış ucunda arma. Dokunmatik tuşlar açıkken sağdaki tuşların soluna kayar.
func _kunye_ciz() -> void:
	var f: Font = load("res://assets/fonts/InterDisplay-SemiBold.otf")
	var w := 260.0
	var y := kunye.size.y - 78.0
	for i in 2:
		var p: Footballer = _kun[i]
		if p == null or not is_instance_valid(p):
			continue
		var x := 150.0 if i == 0 else kunye.size.x - 150.0 - w
		if i == 1 and touch_root.visible:
			x = kunye.size.x * 0.5 + 157.0
			w = minf(252.0, kunye.size.x - 680.0 - x)
		if w < 155.0:
			# 16:9 dokunmatik ekranda sağda düğmeye girmeden yalnız ad ve numara.
			w = 158.0
		var r := Rect2(x, y, w, 44)
		kunye.draw_rect(r, Color(0.015, 0.04, 0.085, 0.87))
		var color: Color = _home.shirt if p.team == 0 else _away.shirt
		kunye.draw_rect(Rect2(x if i == 0 else x+w-5, y+5, 5, 39), color)
		var st := clampf(p.stamina, 0.0, 1.0)
		var sc := Color(0.1, 0.86, 0.78) if st > 0.45 else (Color(1.0, 0.76, 0.15) if st > 0.22 else Color(1.0, 0.32, 0.22))
		kunye.draw_rect(Rect2(x, y, w, 5), Color(0, 0, 0, 0.45))
		kunye.draw_rect(Rect2(x + (0.0 if i == 0 else w * (1.0 - st)), y, w * st, 5), sc)
		# Original avatar, generated directly from the player's fictional appearance.
		var portrait_w := 36.0 if w >= 200.0 else 0.0
		if portrait_w > 0.0:
			var pc := Vector2(x + 26.0 if i == 0 else x + w - 26.0, y + 25.0)
			var portrait: Texture2D = _portrait_cache.get(_portrait_key(p))
			if portrait != null:
				kunye.draw_texture_rect(portrait, Rect2(pc - Vector2(17, 17), Vector2(34, 34)), false)
			else:
				var skin: Color = PlayerModel.SKINS[clampi(int(p.look.get("skin", 1)), 0, PlayerModel.SKINS.size() - 1)]
				var hair: Color = PlayerModel.HAIR_COLORS[clampi(int(p.look.get("hair_color", 0)), 0, PlayerModel.HAIR_COLORS.size() - 1)]
				kunye.draw_circle(pc, 17, Color(0.16, 0.22, 0.3))
				kunye.draw_colored_polygon(PackedVector2Array([pc + Vector2(-15, 13), pc + Vector2(-12, 6), pc + Vector2(12, 6), pc + Vector2(15, 13)]), color)
				kunye.draw_rect(Rect2(pc + Vector2(-3, 1), Vector2(6, 7)), skin.darkened(0.12))
				kunye.draw_circle(pc + Vector2(0, -4), 9, skin)
				if int(p.look.get("hair_style", 0)) != 5:
					kunye.draw_arc(pc + Vector2(0, -4), 7.5, PI, TAU, 16, hair, 4.0, true)
				kunye.draw_circle(pc + Vector2(-3, -5), 0.9, hair)
				kunye.draw_circle(pc + Vector2(3, -5), 0.9, hair)
		var nm := _soyad(p.pname).replace("i", "İ").to_upper()
		var ad := "%d   %s" % [p.number, nm] if i == 0 else "%s   %d" % [nm, p.number]
		var fs := 22 if w < 200.0 else 24
		while fs > 15 and f.get_string_size(ad, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w-30-portrait_w:
			fs -= 1
		kunye.draw_string(f, Vector2(x + 14 + (portrait_w if i == 0 else 0.0), y + 25 + fs * 0.34), ad, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, w - 28 - portrait_w, fs, Color(1, 1, 1, 0.98))
		if w > 158.0:
			UiArt.crest(kunye, Vector2(x - 28 if i == 0 else x + w + 28, y + 21), 44, _tidx[p.team], false)

func _draw_radar() -> void:
	var m = match_node
	if m.state == "restart" and (m.restart_kind == "penalty" or (m.restart_kind == "goal_kick" and m.state_t < 1.1) or (m.restart_kind == "free_kick" and not m.wall.is_empty())):
		return      # yakın kamera: harita yok
	if m.state == "restart" and m.restart_kind == "corner" and m.restart_team == m.human_team:
		# kornerde harita yerine iki seçenek (kol tuşuyla)
		radar.modulate.a = 1.0
		var fr := ThemeDB.fallback_font
		var orta := "pad_b" if match_node.GS.pad_layout == 0 else "pad_x"
		var sec := [[orta, "Havadan orta"], ["pad_a", "Kısa korner"]]
		for i in 2:
			var y := 78.0 + i * 46.0
			radar.draw_rect(Rect2(0, y, radar.size.x, 40), Color(0.02, 0.08, 0.06, 0.62))
			if pad_mode:
				UiArt.icon(radar, sec[i][0], Vector2(26, y + 20), 28, Color.WHITE)
			radar.draw_string(fr, Vector2(52 if pad_mode else 20, y + 29), sec[i][1], HORIZONTAL_ALIGNMENT_LEFT, -1, 24, Color.WHITE)
		return
	var w := radar.size.x
	var h := radar.size.y
	# top ekranın altına inince zemin silinir, yalnız işaretler kalır: oyunu kapatmaz
	var sp := _ekran(m.camera, m.ball.position)
	var bx := radar.position + radar.size * 0.5
	var k := clampf((maxf(absf(sp.x - bx.x) / 330.0, absf(sp.y - bx.y) / 230.0) - 0.75) / 0.5, 0.0, 1.0) if sp != Vector2.INF else 1.0
	radar.modulate.a = lerpf(0.55, 1.0, k)
	radar.draw_rect(Rect2(Vector2.ZERO, radar.size), Color(0.015, 0.06, 0.09, 0.45 * k))
	var cz := Color(1, 1, 1, 0.6 * k)
	if k > 0.02:
		radar.draw_rect(Rect2(Vector2(5, 5), radar.size - Vector2(10, 10)), cz, false, 1.5)
		radar.draw_line(Vector2(w * 0.5, 5), Vector2(w * 0.5, h - 5), cz, 1.5)
		radar.draw_arc(Vector2(w, h) * 0.5, 9.15 / 108.0 * w, 0, TAU, 24, cz, 1.5)
		for sx in [0.0, 1.0]:
			var bw := 16.5 / 108.0 * w
			var bh := 40.3 / 70.0 * h
			radar.draw_rect(Rect2(Vector2(5 + sx * (w - bw - 10), (h - bh) * 0.5), Vector2(bw, bh)), cz, false, 1.5)
	var yer := func(v: Vector3) -> Vector2: return Vector2(5 + (v.x / 108.0 + 0.5) * (w - 10), 5 + (v.z / 70.0 + 0.5) * (h - 10))
	for p in m.players:
		if p.sent_off:
			continue
		var pos: Vector2 = yer.call(p.position)
		var col: Color = _home.shirt if p.team == 0 else _away.shirt
		if col.get_luminance() < 0.3:
			col = col.lightened(0.60)
		if p == m.preview_receiver and m.preview_owner == m.holder and m.holder != null:
			radar.draw_arc(pos,10,0,TAU,16,Color(1,0.71,0.12) if m.preview_danger else Color(0.25,1,0.8),2.2,true)
		if m.is_human(p):
			radar.draw_colored_polygon(PackedVector2Array([pos + Vector2(-8, -7), pos + Vector2(8, -7), pos + Vector2(0, 8)]), Color(1.0, 0.7, 0.12) if m.local_two and p.team == 1 else Color(0.05, 0.97, 0.8))
		elif p.team == 0:
			radar.draw_colored_polygon(PackedVector2Array([pos + Vector2(-5.5, 4.5), pos + Vector2(5.5, 4.5), pos + Vector2(0, -5.5)]), col)
		else:
			radar.draw_circle(pos, 4.6, col)
	var bp: Vector2 = yer.call(m.ball.position)
	radar.draw_circle(bp, 6.0, Color(0.02,0.04,0.09,0.9))
	radar.draw_circle(bp, 4.2, Color.WHITE)

# ---------------------------------------------------------------- olaylar
func added_time(n: int) -> void:
	added_lbl.text = "  +%d  " % n
	added_lbl.visible = true
	added_lbl.pivot_offset = Vector2(40, 20)
	added_lbl.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(added_lbl, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _event_panel(team: int, build: Callable) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.05, 0.09, 0.86), 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	p.add_child(hb)
	var strip := ColorRect.new()
	strip.color = (_home if team == 0 else _away).shirt
	strip.custom_minimum_size = Vector2(10, 64)
	hb.add_child(strip)
	build.call(hb)
	event_box.add_child(p)
	p.modulate.a = 0.0
	p.position.x = -60
	var tw := create_tween()
	tw.tween_property(p, "modulate:a", 1.0, 0.3)
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func card_event(team: int, pname: String, color: String, minute: int) -> void:
	_event_panel(team, func(hb: HBoxContainer) -> void:
		var cards := Control.new()
		cards.custom_minimum_size = Vector2(54, 64)
		hb.add_child(cards)
		var cols: Array = [Color(1.0, 0.85, 0.1)] if color == "yellow" else ([Color(1.0, 0.85, 0.1), Color(0.9, 0.1, 0.12)] if color == "second" else [Color(0.9, 0.1, 0.12)])
		for i in cols.size():
			var c := ColorRect.new()
			c.color = cols[i]
			c.size = Vector2(34, 48)
			c.position = Vector2(6 + i * 12, 8 - i * 4)
			c.rotation = 0.12 * i
			cards.add_child(c)
		var title := "SARI KART" if color == "yellow" else ("İKİNCİ SARI • KIRMIZI" if color == "second" else "KIRMIZI KART")
		_label(hb, "%s\n%s  %d'" % [title, pname.replace("i", "İ").to_upper(), minute], 26))

func sub_event(team: int, in_name: String, out_name: String) -> void:
	_event_panel(team, func(hb: HBoxContainer) -> void:
		var vb := VBoxContainer.new()
		hb.add_child(vb)
		_label(vb, "▲ " + in_name.replace("i", "İ").to_upper(), 26, Color(0.35, 1.0, 0.5))
		_label(vb, "▼ " + out_name.replace("i", "İ").to_upper(), 26, Color(1.0, 0.4, 0.4)))

func shootout_show(on: bool) -> void:
	# Seri tablosu alt ortada (yorum ve afiş üstte kalır); seri boyunca mini harita gizli
	radar.visible = not on and match_node.GS.radar
	if not on:
		if so_panel:
			so_panel.queue_free()
			so_panel = null
		return
	if so_panel:
		return
	so_panel = PanelContainer.new()
	so_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.05, 0.09, 0.9), 14, Color(1, 1, 1, 0.2), 2))
	so_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	so_panel.anchor_left = 0.5
	so_panel.anchor_right = 0.5
	so_panel.anchor_top = 1.0
	so_panel.anchor_bottom = 1.0
	so_panel.offset_left = -330
	so_panel.offset_right = 330
	so_panel.offset_top = -190
	so_panel.offset_bottom = -40
	so_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(so_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	so_panel.add_child(vb)
	var title := _label(vb, "PENALTI ATIŞLARI", 24, Color(1, 0.85, 0.4))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	so_rows = []
	for t in 2:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 14)
		vb.add_child(hb)
		var strip := ColorRect.new()
		strip.color = (_home if t == 0 else _away).shirt
		strip.custom_minimum_size = Vector2(10, 44)
		hb.add_child(strip)
		var nm := _label(hb, (_home if t == 0 else _away).short, 32)
		nm.custom_minimum_size = Vector2(100, 0)
		var dots := Control.new()
		dots.custom_minimum_size = Vector2(380, 44)
		dots.set_meta("hist", [])
		dots.draw.connect(func():
			var h: Array = dots.get_meta("hist")
			var n := maxi(5, h.size())
			var step := minf(52.0, 380.0 / n)
			for i in n:
				var c := Vector2(22 + i * step, 22)
				if i < h.size():
					if h[i]:
						dots.draw_circle(c, 16, Color(0.2, 0.85, 0.35))
						dots.draw_circle(c, 7, Color(0.95, 1.0, 0.95))
					else:
						dots.draw_circle(c, 16, Color(0.85, 0.15, 0.15))
						dots.draw_line(c + Vector2(-7, -7), c + Vector2(7, 7), Color.WHITE, 4.0)
						dots.draw_line(c + Vector2(-7, 7), c + Vector2(7, -7), Color.WHITE, 4.0)
				else:
					dots.draw_arc(c, 15, 0, TAU, 24, Color(1, 1, 1, 0.45), 3.0))
		hb.add_child(dots)
		var sc := _label(hb, "0", 36, Color(1, 0.9, 0.4))
		so_rows.append([dots, sc])

func shootout_update(hist: Array, _td: Array) -> void:
	if so_panel == null:
		shootout_show(true)
	for t in 2:
		var dots: Control = so_rows[t][0]
		dots.set_meta("hist", (hist[t] as Array).duplicate())
		dots.queue_redraw()
		(so_rows[t][1] as Label).text = str((hist[t] as Array).count(true))

# ---------------------------------------------------------------- dokunmatik
# Yay şeklinde yuvarlak düğmeler: [saldırı eylemi, savunma eylemi, saldırı yazısı, savunma yazısı, merkez(sağ-alt köşeden), yarıçap, halka rengi]
const TOUCH_DEFS := [
	["shoot", "shoot", "ŞUT", "KAYMA", Vector2(-450, -402), 96, Color(0.93, 0.27, 0.33)],
	["pass_ball", "switch_player", "PAS", "DEĞİŞ", Vector2(-530, -162), 96, Color(0.3, 0.78, 0.36)],
	["through_ball", "pass_ball", "ARA PAS", "BASKI", Vector2(-226, -504), 96, Color(0.92, 0.72, 0.18)],
	["sprint", "sprint", "KOŞU", "KOŞU", Vector2(-230, -180), 124, Color(0.2, 0.62, 0.98)],
	["lob", "lob", "ORTA", "KAFA", Vector2(-700, -360), 70, Color(0.75, 0.78, 0.84)],
]
var _btn_act := {}
var _btn_icons := {}
const DEF_ICONS := ["slide", "switch", "press", "sprint", "head"]
const IKON := {"shoot": 0, "pass_ball": 1, "through_ball": 2, "sprint": 3, "lob": 4, "slide": 5, "switch": 6, "press": 7, "head": 8}
var _ikon_tex: Texture2D = load("res://assets/ui/tus.png")
var _dokun_t := 0.0              # son dokunuştan beri geçen süre: kullanılmayan tuşlar soluklaşır

var _btn_down := {}

## Dokunma alanı ve merkezler sabit. Görünen disk küçük, eylem etiketi yüksek kontrastlı.
func _draw_touch_btn(c: Control, i: int) -> void:
	var d: Array = TOUCH_DEFS[i]
	var r := float(d[5])
	var col: Color = d[6]
	var on := _btn_down.has(i)
	var ctr := Vector2(r, r)
	var ring := r * (0.91 if on else 0.865)
	c.draw_circle(ctr, ring, Color(0.015, 0.038, 0.075, 0.33) if not on else Color(col.darkened(0.52), 0.82), true, -1.0, true)
	c.draw_arc(ctr, ring-1.0, 0, TAU, 64, Color(0.89,0.97,1.0,0.46), 2.6, true)
	c.draw_arc(ctr, ring-1.0, PI*0.27, PI*0.73, 24, Color(col.lightened(0.19),0.97), 5.6 if not on else 8.0, true)
	if on:
		c.draw_arc(ctr, ring+4.0, 0, TAU, 64, Color(col,0.9), 3.0, true)
	var k: String = d[0] if _attacking else DEF_ICONS[i]
	var n: int = IKON[k]
	var s := r * (1.055 if r < 110 else 1.12)
	c.draw_texture_rect_region(_ikon_tex, Rect2(ctr + Vector2(-s * 0.5, -s * 0.67), Vector2(s, s)), Rect2((n % 3) * 256 + 1, (n / 3) * 256 + 1, 254, 254))
	if k == "switch":
		var m := ctr + Vector2(0, -s * 0.1)
		for q in 2:
			var a0 := -PI * 0.3 + q * PI
			c.draw_arc(m, s * 0.4, a0, a0 + PI * 0.6, 20, Color.WHITE, 5.0, true)
			var e := m + Vector2.from_angle(a0 + PI * 0.6) * s * 0.4
			var tg := Vector2.from_angle(a0 + PI * 1.1)
			var nr := Vector2.from_angle(a0 + PI * 0.6)
			c.draw_colored_polygon(PackedVector2Array([e + tg * 16, e + nr * 11, e - nr * 11]), Color.WHITE)
	elif k == "sprint":
		for q in 3:
			c.draw_line(ctr + Vector2(-r * (0.66 - q * 0.04), -r * (0.32 - q * 0.17)), ctr + Vector2(-r * (0.34 - q * 0.02), -r * (0.32 - q * 0.17)), Color(1, 1, 1, 0.5), 4.0, true)
	var f := c.get_theme_default_font()
	var txt: String = d[2] if _attacking else d[3]
	var sat := txt.split("\n")
	var fs := 22 if r >= 90 else 18
	for q in sat.size():
		var pos := Vector2(0, ctr.y + r * 0.59 + q * 19)
		c.draw_string_outline(f, pos, sat[q], HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, 4, Color(0.01,0.05,0.08,0.62))
		c.draw_string(f, pos, sat[q], HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color.WHITE)

func _round_sb(r: int, ring: Color, fill_a: float) -> StyleBoxFlat:
	# Sade yarı saydam tuş: koyu cam dolgu + ince beyaz halka (renk yalnız hafif ton olarak)
	var pressed := ring == Color.WHITE
	var fill := Color(0.06, 0.09, 0.12, 0.28) if not pressed else Color(1, 1, 1, 0.35)
	var rc := Color(1, 1, 1, 0.42).lerp(Color(ring, 0.5), 0.25)
	var sb := _sb(fill, r - 4, rc, 3)
	sb.corner_detail = 16
	return sb

func _build_touch() -> void:
	touch_root = Control.new()
	touch_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_root)
	_stick_base = Panel.new()
	_stick_base.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_stick_base.size = Vector2(252, 252)
	_stick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.add_child(_stick_base)
	var arrows := Control.new()
	arrows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrows.size = Vector2(252, 252)
	_stick_base.add_child(arrows)
	arrows.draw.connect(func():
		var cc := Vector2(126, 126)
		arrows.draw_circle(cc, 116, Color(0.025, 0.05, 0.095, 0.18), true, -1.0, true)
		arrows.draw_arc(cc, 115, 0, TAU, 64, Color(0.9, 1.0, 0.97, 0.43), 3.0, true))
	_knob = Panel.new()
	_knob.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_knob.size = Vector2(180, 180)
	_knob.draw.connect(func():
		var kc := Vector2(90, 90)
		_knob.draw_circle(kc, 62, Color(0.035, 0.069, 0.11, 0.55), true, -1.0, true)
		_knob.draw_arc(kc, 61, 0, TAU, 64, Color(0.88, 0.98, 1.0, 0.66), 3.5, true)
		_derbi_isareti(_knob, Rect2(kc - Vector2(26, 22), Vector2(52, 44)), Color(0.91, 0.99, 0.99, 0.8)))
	_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch_root.add_child(_knob)
	_place_stick(STICK_HOME)
	for i in TOUCH_DEFS.size():
		var d: Array = TOUCH_DEFS[i]
		var r: int = d[5]
		var c: Vector2 = d[4]
		var b := Button.new()
		b.text = d[2]
		b.focus_mode = Control.FOCUS_NONE
		b.anchor_left = 1.0
		b.anchor_right = 1.0
		b.anchor_top = 1.0
		b.anchor_bottom = 1.0
		b.offset_left = c.x - r
		b.offset_top = c.y - r
		b.offset_right = c.x + r
		b.offset_bottom = c.y + r
		b.text = ""
		for stn in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(stn, StyleBoxEmpty.new())
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.size = Vector2(r * 2, r * 2)
		b.add_child(ic)
		var bi := i
		ic.draw.connect(func(): _draw_touch_btn(ic, bi))
		_btn_icons[i] = ic
		touch_root.add_child(b)
		b.pivot_offset = Vector2(r, r)
		_btns[i] = b
	var pause_b := Button.new()
	pause_b.focus_mode = Control.FOCUS_NONE
	pause_b.anchor_left = 1.0
	pause_b.anchor_right = 1.0
	pause_b.offset_left = -224
	pause_b.offset_right = -120
	pause_b.offset_top = 26
	pause_b.offset_bottom = 114
	for stn in ["normal", "hover", "pressed", "focus"]:
		pause_b.add_theme_stylebox_override(stn, _sb(Color(0.04, 0.05, 0.07, 0.62 if stn != "pressed" else 0.9), 4))
	pause_b.draw.connect(func():
		for x in [38, 56]:
			pause_b.draw_rect(Rect2(x, 28, 10, 32), Color.WHITE))
	pause_b.pressed.connect(toggle_pause)
	touch_root.add_child(pause_b)
	_update_touch_visibility()
	Input.joy_connection_changed.connect(func(_d, _c): _update_touch_visibility())

var pad_mode := false   # kol bağlı ya da koldan giriş geldi -> dokunmatik tuşlar gizli

func _update_touch_visibility() -> void:
	pad_mode = not Input.get_connected_joypads().is_empty()
	_apply_touch_visibility()

func _apply_touch_visibility() -> void:
	if _cine or (match_node and match_node.local_two and not match_node.online) or (match_node and match_node.online and pause_panel and pause_panel.visible):
		touch_root.visible = false
		_release_touch()
		return
	if result_panel != null and result_panel.visible:
		touch_root.visible = false
		return
	touch_root.visible = not pad_mode and (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"))
	if not touch_root.visible:
		_release_touch()

func _release_touch() -> void:
	for f in _touch_btn.keys():
		_touch_up(f)
	_stick_idx = -1
	touch_stick = Vector2.ZERO
	if _knob != null:
		_place_stick(STICK_HOME)

func _place_stick(c: Vector2) -> void:
	_stick_center = c
	_stick_base.position = c - _stick_base.size * 0.5
	_knob.position = c - _knob.size * 0.5

func _input(event: InputEvent) -> void:
	if match_node and match_node.local_two and not match_node.online:
		var gs: Node = match_node.GS
		if (event is InputEventJoypadButton or event is InputEventJoypadMotion) and gs.route_pad_event(event):
			# Joining/rearming/unassigned events never pause or move either player.
			get_viewport().set_input_as_handled()
			return
		if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
			if gs.pads_ready() and event.device in gs.two_pads and match_node.state not in ["fulltime", "replay", "intro"]:
				toggle_pause()
				get_viewport().set_input_as_handled()
				return
		return
	if event is InputEventScreenTouch and event.pressed and match_node:
		match_node.dokun()       # tören ve tekrar tek dokunuşla geçilir
	# Kol girişi tuşları gizler; ekrana dokunmak geri getirir.
	if (event is InputEventJoypadButton and event.pressed) or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		if not pad_mode:
			pad_mode = true
			_apply_touch_visibility()
		return
	if event is InputEventScreenTouch and event.pressed and pad_mode:
		pad_mode = false
		_apply_touch_visibility()
	if not touch_root.visible:
		return
	# Çoklu dokunuş: analog ve düğmeler aynı anda (Godot'nun fare taklidi yalnız ilk parmağı görür).
	var vp := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		var pos: Vector2 = event.position
		if event.pressed:
			for i in _btns:
				var bt: Button = _btns[i]
				var r := bt.get_global_rect()
				if pos.distance_to(r.get_center()) <= r.size.x * 0.56:
					_touch_down(event.index, i)
					get_viewport().set_input_as_handled()
					return
		elif _touch_btn.has(event.index):
			_touch_up(event.index)
			get_viewport().set_input_as_handled()
			return
		if event.pressed and pos.x < vp.x * 0.42 and pos.y > vp.y * 0.35 and _stick_idx < 0:
			_stick_idx = event.index
			_place_stick(pos)
		elif not event.pressed and event.index == _stick_idx:
			_stick_idx = -1
			touch_stick = Vector2.ZERO
			_place_stick(STICK_HOME)
	elif event is InputEventScreenDrag and event.index == _stick_idx:
		var pos2: Vector2 = event.position
		# 3.6: parmak halkanın dışına çıkınca analog tabanı parmağı izler (ters yöne dönmek için geri yürümek gerekmez);
		# küçük ölü bölge, tam hız halkanın %80'inde
		var dv := pos2 - _stick_center
		if dv.length() > STICK_R * 1.1:
			_stick_center = pos2 - dv.normalized() * STICK_R * 1.1
			_stick_base.position = _stick_center - _stick_base.size * 0.5
			dv = pos2 - _stick_center
		var raw := dv.length() / STICK_R
		var mag := clampf((raw - 0.1) / 0.7, 0.0, 1.0)
		touch_stick = dv.normalized() * maxf(mag, 0.09) if raw > 0.1 else Vector2.ZERO
		_knob.position = _stick_center + dv.limit_length(STICK_R) - _knob.size * 0.5

var _touch_btn := {}   # parmak -> düğme

func _touch_down(finger: int, i: int) -> void:
	var act: String = TOUCH_DEFS[i][0] if _attacking else TOUCH_DEFS[i][1]
	_touch_btn[finger] = [i, act]
	Input.action_press(act)
	var bt: Button = _btns[i]
	_btn_down[i] = true
	(_btn_icons[i] as Control).queue_redraw()
	bt.scale = Vector2(0.93, 0.93)

func _touch_up(finger: int) -> void:
	var d: Array = _touch_btn[finger]
	_touch_btn.erase(finger)
	Input.action_release(d[1])
	var i: int = d[0]
	var bt: Button = _btns[i]
	_btn_down.erase(i)
	(_btn_icons[i] as Control).queue_redraw()
	bt.scale = Vector2.ONE

func _update_touch_labels(m) -> void:
	if not touch_root.visible:
		return
	var attacking := _attacking
	var ht: int = maxi(m.human_team, 0)
	if m.holder != null:
		attacking = m.holder.team == ht
	elif m.state == "restart" or m.state == "intro":
		attacking = m.restart_team == ht
	if attacking == _attacking:
		return
	_attacking = attacking
	for i in TOUCH_DEFS.size():
		(_btn_icons[i] as Control).queue_redraw()

# ---------------------------------------------------------------- duraklatma / sonuç
func _menu_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(520, 84)
	b.add_theme_font_size_override("font_size", 34)
	b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.12, 0.2, 0.95), 14))
	b.add_theme_stylebox_override("hover", _sb(Color(0.12, 0.3, 0.6, 0.95), 14))
	b.add_theme_stylebox_override("focus", _sb(Color(0.1, 0.4, 0.85, 0.98), 14, Color(1, 0.85, 0.2), 4))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.1, 0.5, 0.95, 1.0), 14))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _build_pause() -> void:
	pause_panel = PanelContainer.new()
	pause_panel.add_theme_stylebox_override("panel", _sb(Color(0.02, 0.03, 0.06, 0.88), 24, Color(0.3, 0.5, 1.0, 0.6), 3))
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	pause_panel.offset_left = -330
	pause_panel.offset_right = 330
	pause_panel.offset_top = -380
	pause_panel.offset_bottom = 380
	pause_panel.visible = false
	root.add_child(pause_panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 18)
	pause_panel.add_child(vb)
	var t := _label(vb, "ONLINE • MAÇ DEVAM EDİYOR" if match_node.online else "DURAKLATILDI", 38 if match_node.online else 48, Color(1, 0.9, 0.5))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_button(vb, "DEVAM", toggle_pause)
	if match_node.online:
		_menu_button(vb, "ODADAN AYRIL", func(): match_node.quit_to_menu())
		return
	if match_node.human_team >= 0 and not match_node.local_two:
		_menu_button(vb, "OYUNCU DEĞİŞİKLİĞİ", _open_subs)
		var tb := _menu_button(vb, "", func(): pass)
		tb.text = _style_text()
		tb.pressed.connect(func():
			var keys := Teams.STYLES.keys()
			var ht: int = match_node.human_team
			var i := keys.find(match_node.styles[ht])
			match_node.styles[ht] = keys[(i + 1) % keys.size()]
			tb.text = _style_text())
	_menu_button(vb, "KAMERA DEĞİŞTİR", func(): match_node.cycle_camera())
	_menu_button(vb, "MAÇI YENİDEN BAŞLAT", func(): match_node.restart_match())
	_menu_button(vb, "ANA MENÜ", func(): match_node.quit_to_menu())

func _style_text() -> String:
	return "OYUN ANLAYIŞI: " + str(Teams.STYLES.get(match_node.styles[match_node.human_team], "Dengeli")).replace("i", "İ").to_upper()

func _open_subs() -> void:
	if subs_panel:
		subs_panel.queue_free()
	_sub_pick = null
	var m = match_node
	var t: int = m.human_team
	subs_panel = PanelContainer.new()
	subs_panel.add_theme_stylebox_override("panel", _sb(Color(0.02, 0.03, 0.06, 0.96), 20, Color(0.3, 0.5, 1.0, 0.6), 3))
	subs_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	subs_panel.offset_left = -820
	subs_panel.offset_right = 820
	subs_panel.offset_top = -470
	subs_panel.offset_bottom = 470
	root.add_child(subs_panel)
	pause_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	subs_panel.add_child(vb)
	var title := _label(vb, "OYUNCU DEĞİŞİKLİĞİ  •  kalan hak: %d" % (m.subs_left[t] - m.sub_queue[t].size()), 36, Color(1, 0.9, 0.5))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _label(vb, "Önce çıkacak oyuncuyu, sonra yedeği seç.", 24, Color(0.8, 0.85, 0.95))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	cols.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	cols.add_child(left)
	cols.add_child(right)
	var first: Button = null
	for p in m.teams[t]:
		var b := _menu_button(left, "%2d  %-4s %s   ⚡%d%%" % [p.number, p.pos_label, p.pname, roundi(p.energy * 100.0)], func(): pass)
		b.custom_minimum_size = Vector2(760, 56)
		b.add_theme_font_size_override("font_size", 24)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var pp: Footballer = p
		b.pressed.connect(func():
			_sub_pick = pp
			info.text = "%s çıkacak. Şimdi yedeği seç." % pp.pname)
		if first == null:
			first = b
	for i in m.bench[t].size():
		var d: Dictionary = m.bench[t][i]
		var b2 := _menu_button(right, "%2d  %-4s %s   ★%d" % [d.number, d.pos, d.name, d.overall], func(): pass)
		b2.custom_minimum_size = Vector2(760, 56)
		b2.add_theme_font_size_override("font_size", 24)
		b2.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var bi: int = i
		b2.pressed.connect(func():
			if _sub_pick == null:
				info.text = "Önce sahadaki oyunculardan birini seç."
				return
			if m.request_sub(_sub_pick, bi):
				info.text = "Tamam: %s → %s (ilk duran topta)." % [_sub_pick.pname, d.name]
				b2.disabled = true
				_sub_pick = null
			else:
				info.text = "Bu değişiklik yapılamıyor.")
	var back := _menu_button(vb, "GERİ", func():
		subs_panel.queue_free()
		subs_panel = null
		pause_panel.visible = true
		(pause_panel.get_child(0).get_child(1) as Button).grab_focus())
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if first:
		first.grab_focus()

func toggle_pause() -> void:
	if match_node and match_node.online:
		pause_panel.visible = not pause_panel.visible
		_apply_touch_visibility()
		if pause_panel.visible: (pause_panel.get_child(0).get_child(1) as Button).grab_focus()
		return
	var tree := get_tree()
	if subs_panel:
		subs_panel.queue_free()
		subs_panel = null
	tree.paused = not tree.paused
	pause_panel.visible = tree.paused
	if tree.paused and _tts_voice != "":
		DisplayServer.tts_stop()
	if tree.paused:
		(pause_panel.get_child(0).get_child(1) as Button).grab_focus()

func _build_results() -> void:
	result_panel = PanelContainer.new()
	result_panel.add_theme_stylebox_override("panel", _sb(Color(0.02, 0.03, 0.06, 0.92), 24, Color(0.3, 0.5, 1.0, 0.6), 3))
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	result_panel.offset_left = -480
	result_panel.offset_right = 480
	result_panel.offset_top = -420
	result_panel.offset_bottom = 420
	result_panel.visible = false
	root.add_child(result_panel)

func _cards_txt(r: Dictionary, t: int) -> String:
	var y := 0
	var red := 0
	for c in r.get("cards", []):
		if c.team == t:
			if c.color == "yellow":
				y += 1
			else:
				red += 1
	return "%d S / %d K" % [y, red]

# İki devrenin şutları aynı hücum yönüne dönüştürüldü. Renk takımı, şekil sonucu gösterir.
const REPORT_COLORS := [Color(0.14, 0.94, 0.81), Color(1.0, 0.76, 0.27)]
const REPORT_DIM := Color(0.70, 0.78, 0.86)
func _report_text(c: Control, s: String, x: float, y: float, w: float, sz: int, color := Color.WHITE, align := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var f := c.get_theme_default_font()
	while sz > 17 and f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x > w: sz -= 1
	c.draw_string(f, Vector2(x,y), s, align, w, sz, color)

func _shot_symbol(c: Control, pos: Vector2, outcome: String, col: Color) -> void:
	var bg := Color(0.01,0.06,0.10,0.98)
	c.draw_circle(pos, 11, bg, true, -1, true)
	if outcome == "goal":
		c.draw_circle(pos, 9, col, true, -1, true)
		c.draw_circle(pos, 3, bg, true, -1, true)
	elif outcome == "save":
		c.draw_arc(pos, 7.5, 0, TAU, 24, col, 3.3, true)
	else:
		for side in [-1.0,1.0]:
			var d := Vector2(5.0,side * 5.0)
			c.draw_line(pos - d, pos + d, col, 3.0, true)

func _report_pitch(c: Control, data: Array) -> void:
	var box := Rect2(798,242,564,356)
	var mid := box.get_center()
	var line := Color(0.54,0.80,0.77,0.53)
	_report_text(c,"ŞUT HARİTASI",box.position.x,217,box.size.x,26)
	_report_text(c,"‹  " + str(_home.short),box.position.x,217,122,25,REPORT_COLORS[0],HORIZONTAL_ALIGNMENT_LEFT)
	_report_text(c,str(_away.short) + "  ›",box.end.x-122,217,122,25,REPORT_COLORS[1],HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_rect(box, Color(0.034,0.185,0.192))
	for i in 5:
		c.draw_rect(Rect2(box.position.x + box.size.x * (0.2*i),box.position.y,box.size.x * 0.1,box.size.y),Color(0.08,0.33,0.33,0.33))
	c.draw_rect(box,line,false,2.0)
	c.draw_line(Vector2(mid.x,box.position.y),Vector2(mid.x,box.end.y),line,2)
	c.draw_arc(mid,47,0,TAU,64,line,2,true)
	c.draw_circle(mid,3,line)
	for team in 2:
		var sign_x := -1.0 if team == 0 else 1.0
		var goal := mid + Vector2(box.size.x * 0.5 * sign_x,0)
		for sz in [Vector2(86,205), Vector2(29,94)]:
			c.draw_rect(Rect2(goal - Vector2(sz.x*team, sz.y*0.5),sz),line,false,2)
		c.draw_rect(Rect2(goal.x-10*(1-team),goal.y-19,10,38),line,false,2)
		var dot := goal - Vector2(58*sign_x,0)
		c.draw_circle(dot,2.5,line)
		var ang := PI * team
		c.draw_arc(dot,47,ang-0.93,ang+0.93,22,line,2.0,true)
	for outcome in ["miss","save","goal"]:
		for mark in data:
			if mark.outcome == outcome:
				var location := mid + Vector2(mark.x,mark.z) * box.size * 0.5
				_shot_symbol(c, location, outcome, REPORT_COLORS[mark.team])
	if data.is_empty():
		c.draw_rect(Rect2(mid - Vector2(122,29),Vector2(244,58)),Color(0.04,0.1,0.16,0.92))
		_report_text(c,"Şut çekilmedi",mid.x-116,mid.y+8,232,25)
	for item in [["goal","Gol",844],["save","Kurtarış",978],["miss","Diğer şutlar",1156]]:
		_shot_symbol(c, Vector2(item[2],636),item[0],Color.WHITE)
		_report_text(c,item[1],item[2]+21,644,155,24,REPORT_DIM,HORIZONTAL_ALIGNMENT_LEFT)

func _draw_report(c: Control, r: Dictionary) -> void:
	var mint: Color = REPORT_COLORS[0]
	var gold: Color = REPORT_COLORS[1]
	var line := Color(0.26,0.39,0.50,0.45)
	c.draw_rect(Rect2(38,0,686,5),mint)
	c.draw_rect(Rect2(724,0,686,5),gold)
	var title := str(r.get("title",""))
	if title == "": title = "MAÇ SONUCU"
	var pens: Array = r.get("pens",[])
	if not pens.is_empty():
		title += "   •   Penaltılar  %d – %d" % [pens[0],pens[1]]
	elif r.get("et",false):
		title += "   •   Uzatmalar sonunda"
	_report_text(c,title,64,52,1320,28,REPORT_DIM)
	for i in 2:
		UiArt.crest(c,Vector2(525 if i == 0 else 923,106),84,_tidx[i],false)
		_report_text(c,r.home if i == 0 else r.away,38 if i == 0 else 990,121,420,42,Color.WHITE,HORIZONTAL_ALIGNMENT_RIGHT if i == 0 else HORIZONTAL_ALIGNMENT_LEFT)
	_report_text(c,"%d  –  %d" % [r.score[0],r.score[1]],572,132,304,74)
	c.draw_line(Vector2(54,164),Vector2(1394,164),line,2)
	c.draw_line(Vector2(722,196),Vector2(722,650),line,2)
	var ok: Array = r.get("completed",[0,0])
	var save: Array = r.get("saves",[0,0])
	var cards := [0,0]
	for card in r.get("cards",[]): cards[card.team] += 1
	var rows := [
		["Topla oynama",r.poss,"%%%d" % r.poss[0],"%%%d" % r.poss[1]],
		["Şut",r.shots], ["İsabetli şut",r.on_target], ["Kurtarış",save],
		["Başarılı pas",ok,"%d/%d" % [ok[0], r.passes[0]],"%d/%d" % [ok[1], r.passes[1]]],
		["Korner",r.corners], ["Faul",r.fouls], ["Kart",cards,_cards_txt(r,0),_cards_txt(r,1)]]
	for i in rows.size():
		var row: Array = rows[i]
		var values: Array = row[1]
		var y := 218.0 + 58.5*i
		_report_text(c,row[0],206,y,310,26,REPORT_DIM)
		for t in 2:
			var value := str(row[2+t]) if row.size()>2 else str(values[t])
			_report_text(c,value,60 if t == 0 else 527,y,138,29,Color.WHITE,HORIZONTAL_ALIGNMENT_LEFT if t == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
		c.draw_rect(Rect2(60,y+12,605,6),line)
		var total := float(values[0])+float(values[1])
		if total>0:
			var a := 605.0*float(values[0])/total
			if a>0: c.draw_rect(Rect2(60,y+12,maxf(1,a-2),6),mint)
			if a<605: c.draw_rect(Rect2(62+a,y+12,maxf(1,603-a),6),gold)
	_report_pitch(c,r.get("shot_map",[]))
	c.draw_line(Vector2(54,682),Vector2(1394,682),line,2)
	var best: Dictionary = r.get("motm",{})
	if not best.is_empty():
		_report_text(c,"MAÇIN OYUNCUSU",60,721,466,22,REPORT_DIM,HORIZONTAL_ALIGNMENT_LEFT)
		_report_text(c,"%s   %.1f" % [best.name,best.rating],60,761,514,32,REPORT_COLORS[best.team],HORIZONTAL_ALIGNMENT_LEFT)
	if r.scorers.is_empty():
		_report_text(c,"Gol olmadı",598,745,790,26,REPORT_DIM,HORIZONTAL_ALIGNMENT_RIGHT)

func _match_report(r: Dictionary) -> void:
	result_panel.offset_left = -730
	result_panel.offset_right = 730
	result_panel.offset_top = -454
	result_panel.offset_bottom = 454
	result_panel.add_theme_stylebox_override("panel",_sb(Color(0.027,0.058,0.103,0.975),28,Color(0.17,0.29,0.40),2))
	var sheet := Control.new()
	sheet.custom_minimum_size = Vector2(1448,894)
	result_panel.add_child(sheet)
	sheet.draw.connect(_draw_report.bind(sheet,r))
	if not r.scorers.is_empty():
		var scroll := ScrollContainer.new()
		scroll.position = Vector2(594,699)
		scroll.size = Vector2(798,79)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sheet.add_child(scroll)
		var goals := PackedStringArray()
		for g in r.scorers:
			goals.append("%d′   %s   ·   %s" % [g.minute,g.name,_home.short if g.team==0 else _away.short])
		var gl := _label(scroll,"\n".join(goals),25)
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		gl.add_theme_constant_override("outline_size",0)
		gl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hb := HBoxContainer.new()
	hb.position = Vector2(54,795)
	hb.size = Vector2(1340,86)
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation",24)
	sheet.add_child(hb)
	_result_buttons(hb,r)

func _result_buttons(hb: HBoxContainer, r: Dictionary) -> void:
	var b1: Button
	if match_node.online or str(r.get("comp","")) != "":
		b1 = _menu_button(hb,"DEVAM",func(): match_node.quit_to_menu())
	else:
		b1 = _menu_button(hb,"RÖVANŞ",func(): match_node.restart_match())
		b1.custom_minimum_size = Vector2(380,84)
		var b2 := _menu_button(hb,"ANA MENÜ",func(): match_node.quit_to_menu())
		b2.custom_minimum_size = Vector2(380,84)
	for b in hb.get_children():
		b.add_theme_stylebox_override("focus",_sb(REPORT_COLORS[0],14))
		b.add_theme_color_override("font_focus_color",Color(0.025,0.08,0.13))
	result_panel.visible = true
	b1.grab_focus()
	touch_root.visible = false

func show_results(r: Dictionary) -> void:
	for c in result_panel.get_children():
		result_panel.remove_child(c)
		c.queue_free()
	banner("",0)
	say_lbl.visible = false
	if r.get("kind","") != "penalties":
		_match_report(r)
		return
	result_panel.offset_left = -534
	result_panel.offset_right = 534
	result_panel.offset_top = -242
	result_panel.offset_bottom = 242
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation",36)
	result_panel.add_child(vb)
	var title := _label(vb,"PENALTI ATIŞLARI",36,REPORT_DIM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pens: Array = r.get("pens",[])
	if pens.is_empty(): pens = r.score
	var score_line := _label(vb,"%s    %d – %d    %s" % [_home.short,pens[0],pens[1],_away.short],64)
	score_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation",22)
	vb.add_child(hb)
	_result_buttons(hb,r)

func _update_duo_tag(m: Node) -> void:
	if not duo_tag:
		duo_tag = _label(root, "", 24, Color(1.0, 0.72, 0.18))
		duo_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duo_tag.custom_minimum_size = Vector2(210, 42)
		duo_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var p: Footballer = m.seat_player(1)
	var show: bool = m.state in ["play", "restart"] and p != null and not p.sent_off
	var sp: Vector2 = _ekran(m.camera, p.position + Vector3(0, 2.02 * p.model.scale.y, 0)) if show else Vector2.INF
	duo_tag.visible = show and sp != Vector2.INF
	if duo_tag.visible:
		duo_tag.position = Vector2(sp.x - 105.0, maxf(sp.y - 62.0, 0.0))
		duo_tag.text = "2 • %s ▼" % p.pname
		var charging: String = m._seat_value(1, "charging")
		if charging != "":
			duo_tag.text += "  %d%%" % roundi(100.0 * clampf(float(m._seat_value(1, "charge")) / 1.2, 0, 1))

func _duo_connection_ui() -> void:
	if not match_node or not match_node.local_two:
		return
	var gs: Node = match_node.GS
	var ready: bool = match_node.net.game_ready() if match_node.online else gs.pads_ready()
	if ready or match_node.state == "fulltime":
		if duo_wait:
			duo_wait.visible = false
		return
	if not duo_wait:
		duo_wait = PanelContainer.new()
		duo_wait.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.06, 0.12, 0.96), 20, Color(0.85, 0.62, 0.12), 2))
		duo_wait.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		duo_wait.offset_left = -410
		duo_wait.offset_top = -216
		duo_wait.offset_right = 410
		duo_wait.offset_bottom = 216
		root.add_child(duo_wait)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		duo_wait.add_child(vb)
		duo_wait_text = _label(vb, "", 31)
		duo_wait_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_menu_button(vb, "ANA MENÜ", func(): match_node.quit_to_menu())
	duo_wait.visible = true
	if match_node.online:
		duo_wait_text.text = "ONLINE • MAÇ BEKLİYOR\n" + ("Rakibin oyun bağlantısı hazırlanıyor." if match_node.net.paired else match_node.net.status)
		return
	var missing: int = gs.two_pads.find(-1)
	var instruction := "%d. kolu bağlayın; herhangi bir tuşa basın veya çubuğu oynatıp bırakın." % (missing + 1) if missing >= 0 else "Tuşları ve çubukları bırakın."
	duo_wait_text.text = "OYUN DURAKLATILDI\n%s\n%s" % [instruction, gs.pad_diagnostic()]
