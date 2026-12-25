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
var player_lbl: Label
var stamina_bar: ProgressBar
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
var tag_name: Label
var tag_st: ColorRect
var tag_pw: ColorRect
var _sub_pick: Footballer = null
var _tidx := [0, 1]               # kulüp sırası (arma çizimi için)
var opp_box: Control              # sağ alt: rakip oyuncu (top sahibi / topa en yakın)
var my_box: Control               # sol alt: kontrol edilen oyuncu
var opp_lbl: Label
var opp_bar: ProgressBar
var live_badge: Control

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
	var gs := get_node_or_null("/root/GameState")
	if gs:
		_tidx = [gs.home_team, gs.away_team]
	# Skor tabelası (sol üst, yayın tarzı): DERBİ rozeti, arma, kısa ad, skor kutusu, arma, saat
	var bug := HBoxContainer.new()
	bug.position = Vector2(36, 26)
	bug.add_theme_constant_override("separation", 0)
	root.add_child(bug)
	var lg := PanelContainer.new()
	var lsb := _sb(Color(0.02, 0.05, 0.14, 0.9), 0)
	lsb.corner_radius_top_left = 10
	lsb.corner_radius_bottom_left = 10
	lg.add_theme_stylebox_override("panel", lsb)
	lg.custom_minimum_size = Vector2(150, 62)
	bug.add_child(lg)
	var lt := _label(lg, "DERBİ", 30, Color.WHITE)
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lt.add_theme_color_override("font_outline_color", Color(0.85, 0.1, 0.2, 0.9))
	lt.add_theme_constant_override("outline_size", 4)
	bug.add_child(_flag(home, 0))
	home_lbl = _cell(bug, home.short, Color(0.05, 0.08, 0.16, 0.82), 104)
	score_lbl = _cell(bug, "0", Color(0.96, 0.96, 0.97, 0.97), 54, Color(0.08, 0.08, 0.1))
	var dash := _cell(bug, "-", Color(0.96, 0.96, 0.97, 0.97), 18, Color(0.08, 0.08, 0.1))
	dash.add_theme_font_size_override("font_size", 30)
	away_score_lbl = _cell(bug, "0", Color(0.96, 0.96, 0.97, 0.97), 54, Color(0.08, 0.08, 0.1))
	away_lbl = _cell(bug, away.short, Color(0.05, 0.08, 0.16, 0.82), 104)
	bug.add_child(_flag(away, 1))
	var cp := PanelContainer.new()
	var csb := _sb(Color(0.02, 0.05, 0.14, 0.9), 0)
	csb.corner_radius_top_right = 10
	csb.corner_radius_bottom_right = 10
	csb.border_color = Color(0.3, 0.6, 1.0, 0.9)
	csb.border_width_bottom = 4
	cp.add_theme_stylebox_override("panel", csb)
	cp.custom_minimum_size = Vector2(130, 62)
	bug.add_child(cp)
	clock_lbl = _label(cp, "00:00", 34)
	clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clock_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# Sağ üst: canlı yayın rozeti
	live_badge = Control.new()
	live_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	live_badge.anchor_left = 1.0
	live_badge.anchor_right = 1.0
	live_badge.offset_left = -390
	live_badge.offset_right = -160
	live_badge.offset_top = 28
	live_badge.offset_bottom = 96
	root.add_child(live_badge)
	live_badge.offset_left = -1000
	live_badge.offset_right = -140
	live_badge.offset_top = 24
	live_badge.offset_bottom = 88
	live_badge.draw.connect(func():
		var f := ThemeDB.fallback_font
		var w := live_badge.size.x
		var h := 56.0
		var mk: String = str(match_node.match_kind) if match_node else "friendly"
		var comp: String = {"league": "DERBİ LİGİ", "cup": "DERBİ KUPASI", "penalties": "PENALTILAR"}.get(mk, "HAZIRLIK MAÇI")
		var hn: String = str(match_node.team_data[0].get("name", "")) if match_node else ""
		var an: String = str(match_node.team_data[1].get("name", "")) if match_node else ""
		var pts := PackedVector2Array([Vector2(18, 0), Vector2(w, 0), Vector2(w - 18, h), Vector2(0, h)])
		live_badge.draw_colored_polygon(pts, Color(0.03, 0.04, 0.12, 0.88))
		live_badge.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.55, 0.35, 1.0, 0.7), 2.0, true)
		live_badge.draw_rect(Rect2(18, h - 4, w - 36, 4), Color(0.45, 0.25, 0.95, 0.9))
		UiArt.icon(live_badge, "league", Vector2(46, h * 0.5), 34)
		live_badge.draw_string(f, Vector2(74, 37), comp, HORIZONTAL_ALIGNMENT_LEFT, 210, 24, Color.WHITE)
		live_badge.draw_line(Vector2(290, 12), Vector2(290, h - 12), Color(1, 1, 1, 0.35), 2.0)
		live_badge.draw_string(f, Vector2(304, 37), "%s  vs  %s" % [hn, an], HORIZONTAL_ALIGNMENT_LEFT, w - 304 - 160, 21, Color(0.9, 0.92, 1.0))
		var rr := Rect2(w - 128, 12, 104, 32)
		live_badge.draw_colored_polygon(PackedVector2Array([rr.position + Vector2(8, 0), rr.position + Vector2(rr.size.x, 0), rr.end - Vector2(8, 0), rr.position + Vector2(0, rr.size.y)]), Color(0.88, 0.08, 0.16))
		live_badge.draw_string(f, Vector2(rr.position.x, 37), "CANLI", HORIZONTAL_ALIGNMENT_CENTER, rr.size.x, 22, Color.WHITE)
		live_badge.draw_circle(Vector2(w - 140, 28), 5, Color(1, 0.2, 0.25, 0.5 + 0.5 * absf(sin(Time.get_ticks_msec() * 0.003)))))
	# Uzatma: saatin yanında "+3:12" ve dördüncü hakem tabelası "+4"
	extra_lbl = _label(root, "", 28, Color(1, 1, 1))
	extra_lbl.position = Vector2(36 + 150 + 70 * 2 + 104 * 2 + 54 * 2 + 18 + 140, 40)
	added_lbl = _label(root, "", 30, Color(0.3, 1.0, 0.4))
	added_lbl.add_theme_stylebox_override("normal", _sb(Color(0.02, 0.02, 0.03, 0.9), 6, Color(0.3, 1.0, 0.4, 0.8), 2))
	added_lbl.position = Vector2(36 + 150 + 70 * 2 + 104 * 2 + 54 * 2 + 18 + 20, 96)
	added_lbl.visible = false
	# Olay kartları (sarı/kırmızı kart, oyuncu değişikliği) sol orta
	event_box = VBoxContainer.new()
	event_box.position = Vector2(36, 300)
	event_box.add_theme_constant_override("separation", 10)
	event_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(event_box)
	# Banner
	banner_lbl = _label(root, "", 64, Color(1, 0.95, 0.75))
	banner_lbl.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner_lbl.position = Vector2(0, 200)
	banner_lbl.size = Vector2(1920, 90)
	banner_lbl.anchor_left = 0
	banner_lbl.anchor_right = 1
	banner_lbl.offset_left = 0
	banner_lbl.offset_right = 0
	banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 3.10: yayın bandı: yarı saydam koyu şerit + altın çizgiler, kalın kontur (çim ve tribün üstünde okunur)
	var bsb := _sb(Color(0.02, 0.03, 0.08, 0.66), 18, Color(0.95, 0.75, 0.2, 0.85), 3)
	bsb.content_margin_left = 46
	bsb.content_margin_right = 46
	bsb.content_margin_top = 6
	bsb.content_margin_bottom = 10
	banner_lbl.anchor_left = 0.5
	banner_lbl.anchor_right = 0.5
	banner_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner_lbl.add_theme_stylebox_override("normal", bsb)
	banner_lbl.add_theme_constant_override("outline_size", 10)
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
	# Oyuncu adı + kondisyon (sol alt: senin oyuncun; sağ alt: rakip top sahibi / topa en yakın rakip)
	var pb := _name_box(0)
	player_lbl = pb[0]
	stamina_bar = pb[1]
	my_box = pb[2]
	var ob := _name_box(1)
	opp_lbl = ob[0]
	opp_bar = ob[1]
	opp_box = ob[2]
	# Güç çubuğu (alt orta)
	power_bar = _bar(root, Color(1.0, 0.55, 0.1))
	power_bar.anchor_left = 0.4
	power_bar.anchor_right = 0.6
	power_bar.anchor_top = 0.78
	power_bar.anchor_bottom = 0.8
	power_bar.visible = false
	# Oyuncu etiketi (oyuncunun başı üstünde, yayın tarzı)
	tag = Control.new()
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.size = Vector2(200, 46)
	tag.visible = false
	root.add_child(tag)
	tag_name = _label(tag, "", 22)
	tag_name.size = Vector2(200, 28)
	tag_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tag_name.add_theme_constant_override("outline_size", 6)
	var tbg := ColorRect.new()
	tbg.color = Color(0, 0, 0, 0.6)
	tbg.position = Vector2(55, 31)
	tbg.size = Vector2(90, 7)
	tbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tbg)
	tag_st = ColorRect.new()
	tag_st.position = Vector2(56, 32)
	tag_st.size = Vector2(88, 5)
	tag_st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tag_st)
	tag_pw = ColorRect.new()
	tag_pw.color = Color(1.0, 0.78, 0.1)
	tag_pw.position = Vector2(55, 40)
	tag_pw.size = Vector2(0, 6)
	tag_pw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.add_child(tag_pw)
	var tri := Control.new()
	tri.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tri.position = Vector2(100, 52)
	tag.add_child(tri)
	tri.draw.connect(func():
		tri.draw_colored_polygon(PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 20)]), Color(0.2, 0.95, 0.45))
		tri.draw_polyline(PackedVector2Array([Vector2(-14, 0), Vector2(14, 0), Vector2(0, 20), Vector2(-14, 0)]), Color(0, 0.25, 0.1), 2.0, true))
	# Radar (alt orta)
	radar = Control.new()
	radar.anchor_left = 0.5
	radar.anchor_right = 0.5
	radar.anchor_top = 1.0
	radar.anchor_bottom = 1.0
	radar.offset_left = -135
	radar.offset_right = 135
	radar.offset_top = -190
	radar.offset_bottom = -16
	radar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radar.draw.connect(_draw_radar)
	root.add_child(radar)
	replay_lbl = _label(root, "● TEKRAR", 40, Color(1, 0.3, 0.3))
	replay_lbl.position = Vector2(1640, 40)
	replay_lbl.visible = false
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

func _flag(t: Dictionary, side := 0) -> Control:
	# Kulüp arması (forma renklerinden kurgusal arma)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.08, 0.16, 0.82), 0))
	p.custom_minimum_size = Vector2(70, 62)
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(c)
	var ti: int = _tidx[side]
	c.draw.connect(func(): UiArt.crest(c, c.size * 0.5, 54, ti, false))
	return p

func _name_box(side: int) -> Array:
	var box := Control.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.anchor_top = 1.0
	box.anchor_bottom = 1.0
	if side == 0:
		box.offset_left = 40
		box.offset_right = 500
	else:
		box.anchor_left = 1.0
		box.anchor_right = 1.0
		box.offset_left = -500
		box.offset_right = -40
	box.offset_top = -104
	box.offset_bottom = -30
	root.add_child(box)
	var kit: Dictionary = _home if side == 0 else _away
	var ti: int = _tidx[side]
	box.draw.connect(func():
		var w := box.size.x
		var h := box.size.y
		var r := Rect2(Vector2(0, 8), Vector2(w, h - 8))
		var col: Color = kit.shirt if kit.shirt.v > 0.3 else kit.trim
		box.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
			PackedColorArray([Color(0.03, 0.06, 0.14, 0.88), Color(0.03, 0.06, 0.14, 0.6), Color(0.03, 0.06, 0.14, 0.6), Color(0.03, 0.06, 0.14, 0.88)]))
		box.draw_rect(Rect2(r.position.x, r.end.y - 4, w, 4), Color(col, 0.9))
		var cx := 40.0 if side == 0 else w - 40.0
		UiArt.crest(box, Vector2(cx, h * 0.5 + 2), 70, ti, false))
	var l := _label(box, "", 26)
	l.position = Vector2(90 if side == 0 else 16, 16)
	l.size = Vector2(354, 32)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if side == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	l.clip_text = true
	var b := ProgressBar.new()
	b.min_value = 0
	b.max_value = 100
	b.show_percentage = false
	b.position = Vector2(90 if side == 0 else 16, 52)
	b.size = Vector2(354, 10)
	b.add_theme_stylebox_override("background", _sb(Color(0, 0, 0, 0.6), 5))
	b.add_theme_stylebox_override("fill", _sb(Color(0.25, 0.9, 0.45), 5))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(b)
	return [l, b, box]

func _strip(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = Vector2(12, 62)
	return r

func _cell(parent: Control, text: String, bg: Color, w: int, fg := Color.WHITE) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _sb(bg, 0))
	p.custom_minimum_size = Vector2(w, 62)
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
	banner_lbl.offset_top = 200.0
	banner_lbl.offset_bottom = 290.0
	banner_lbl.visible = text != ""
	_center_lbl(banner_lbl)
	banner_t = t
	banner_lbl.modulate.a = 1.0
	if text != "":
		banner_lbl.pivot_offset = banner_lbl.get_combined_minimum_size() * 0.5
		banner_lbl.scale = Vector2(1.6, 1.6)
		var tw := create_tween()
		tw.tween_property(banner_lbl, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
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
		var f := ThemeDB.fallback_font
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
			var y := 250.0 + i * 62.0
			hp.draw_string(f, Vector2(0, y + 20), str(r[0]).replace("i", "İ").to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(0.75, 0.82, 0.95))
			hp.draw_string(f, Vector2(40, y + 22), str(r[3]), HORIZONTAL_ALIGNMENT_LEFT, 120, 26, Color.WHITE)
			hp.draw_string(f, Vector2(w - 160, y + 22), str(r[4]), HORIZONTAL_ALIGNMENT_RIGHT, 120, 26, Color.WHITE)
			var tot := maxf(float(r[1]) + float(r[2]), 0.001)
			var bw := w - 80.0
			var fa := float(r[1]) / tot if float(r[1]) + float(r[2]) > 0.0 else 0.5
			hp.draw_rect(Rect2(40, y + 34, bw, 10), Color(1, 1, 1, 0.08))
			hp.draw_rect(Rect2(40, y + 34, bw * fa - 2, 10), ca)
			hp.draw_rect(Rect2(40 + bw * fa + 2, y + 34, bw * (1.0 - fa) - 2, 10), cb)
		hp.draw_string(f, Vector2(0, hp.size.y - 22), "İkinci yarı birazdan  •  PAS / A: geç", HORIZONTAL_ALIGNMENT_CENTER, w, 20, Color(1, 1, 1, 0.55)))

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
	banner_lbl.offset_top = 800.0
	banner_lbl.offset_bottom = 890.0

func say(text: String, important := false) -> void:
	say_lbl.text = text
	say_lbl.visible = text != ""
	_center_lbl(say_lbl)
	say_t = 3.0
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

var _bars: Array = []
func replay(on: bool) -> void:
	replay_lbl.visible = on
	live_badge.visible = not on
	# Sinematik şeritler (tekrarda üst/alt siyah bant)
	if _bars.is_empty():
		for i in 2:
			var r := ColorRect.new()
			r.color = Color.BLACK
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.anchor_right = 1.0
			if i == 1:
				r.anchor_top = 1.0
				r.anchor_bottom = 1.0
			r.size = Vector2(1920, 0)
			root.add_child(r)
			root.move_child(r, 0)
			_bars.append(r)
	for i in 2:
		var r: ColorRect = _bars[i]
		var h := 110.0 if on else 0.0
		var tw := create_tween()
		if i == 0:
			tw.tween_property(r, "offset_bottom", h, 0.35)
		else:
			tw.tween_property(r, "offset_top", -h, 0.35)
	if on:
		banner("", 0)

var _cine := false
## 3.16.0: seremoni, gol sevinci ve tekrar yayın gibi temiz görünür: mini harita ve oyuncu kutuları gizli (her kare çağrılır).
func cine(on: bool) -> void:
	if on == _cine:
		return
	_cine = on
	my_box.visible = not on
	radar.visible = not on and so_panel == null
	if on:
		opp_box.visible = false

func refresh(delta: float) -> void:
	var m = match_node
	live_badge.queue_redraw()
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
	if c:
		player_lbl.text = "%d  %s" % [c.number, c.pname.replace("i", "İ").to_upper()]
		stamina_bar.value = c.stamina * 100.0
		_stamina_col(stamina_bar, c.stamina)
	else:
		player_lbl.text = "BİLGİSAYAR - BİLGİSAYAR"
	# Sağ alt: rakibin top sahibi, yoksa topa en yakın rakip
	var ot: int = 1 if m.human_team != 1 else 0
	var op: Footballer = null
	if m.holder != null and m.holder.team == ot:
		op = m.holder
	else:
		var bd := INF
		for p in m.players:
			if p.team == ot and not p.sent_off:
				var d: float = (p.position - m.ball.position).length_squared()
				if d < bd:
					bd = d
					op = p
	opp_box.visible = op != null and not _cine and not (touch_root != null and touch_root.visible)   # dokunmatik tuşların altında kalmasın
	if op:
		opp_lbl.text = "%d  %s" % [op.number, op.pname.replace("i", "İ").to_upper()]
		opp_bar.value = op.stamina * 100.0
		_stamina_col(opp_bar, op.stamina)
	power_bar.visible = m.charging != "" and not tag.visible
	power_bar.value = clampf(m.charge / 1.0, 0.0, 1.2) / 1.2 * 100.0
	_update_tag(m, c)
	radar.queue_redraw()
	_update_touch_labels(m)

func _stamina_col(b: ProgressBar, st: float) -> void:
	var col := Color(0.25, 0.9, 0.45) if st > 0.5 else (Color(1.0, 0.8, 0.15) if st > 0.25 else Color(1.0, 0.3, 0.2))
	var sb := b.get_theme_stylebox("fill") as StyleBoxFlat
	if sb.bg_color != col:
		sb.bg_color = col

func _update_tag(m, c: Footballer) -> void:
	var cam: Camera3D = m.camera
	var show: bool = c != null and cam != null and m.state in ["play", "restart"] and not c.sent_off
	if show:
		var wp: Vector3 = c.position + Vector3(0, 2.25, 0)
		show = not cam.is_position_behind(wp)
		if show:
			var vp := get_viewport()
			var sp: Vector2 = cam.unproject_position(wp)
			# Görünür alan -> tuval koordinatı (canvas_items ölçeklemesi)
			tag.position = sp - Vector2(100, 66)
	tag.visible = show
	if not show:
		return
	tag_name.text = ("%s. %s" % [c.pname.left(1), c.pname.get_slice(" ", c.pname.get_slice_count(" ") - 1)]) if c.pname.contains(" ") else c.pname
	var st := clampf(c.stamina, 0.0, 1.0)
	tag_st.size.x = 88.0 * st
	tag_st.color = Color(0.25, 0.9, 0.45) if st > 0.5 else (Color(1.0, 0.8, 0.15) if st > 0.25 else Color(1.0, 0.3, 0.2))
	var pw: float = clampf(m.charge / 1.2, 0.0, 1.0) if m.charging != "" else 0.0
	tag_pw.size.x = 90.0 * pw
	tag_pw.color = Color(1.0, 0.78, 0.1) if pw < 0.85 else Color(1.0, 0.3, 0.15)

func _process(delta: float) -> void:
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
	if Input.is_action_just_pressed("pause") and match_node and match_node.state != "fulltime" and match_node.state != "replay":
		toggle_pause()

func _draw_radar() -> void:
	var m = match_node
	var w := radar.size.x
	var h := radar.size.y
	radar.draw_rect(Rect2(Vector2.ZERO, radar.size), Color(0.02, 0.1, 0.04, 0.4))
	radar.draw_rect(Rect2(Vector2.ZERO, radar.size), Color(1, 1, 1, 0.5), false, 2.0)
	radar.draw_line(Vector2(w * 0.5, 0), Vector2(w * 0.5, h), Color(1, 1, 1, 0.4), 1.5)
	radar.draw_arc(Vector2(w, h) * 0.5, 9.15 / 108.0 * w, 0, TAU, 24, Color(1, 1, 1, 0.4), 1.5)
	for sx in [0.0, 1.0]:
		var bw := 16.5 / 108.0 * w
		var bh := 40.3 / 70.0 * h
		radar.draw_rect(Rect2(Vector2(sx * (w - bw), (h - bh) * 0.5), Vector2(bw, bh)), Color(1, 1, 1, 0.4), false, 1.5)
	for p in m.players:
		var pos := Vector2((p.position.x / 108.0 + 0.5) * w, (p.position.z / 70.0 + 0.5) * h)
		var col: Color = _home.shirt if p.team == 0 else _away.shirt
		if col.get_luminance() < 0.15:
			col = col.lightened(0.35)
		radar.draw_circle(pos, 5.5 if p != m.controlled else 8.0, Color(0, 0, 0, 0.7))
		radar.draw_circle(pos, 4.5 if p != m.controlled else 6.5, col if p != m.controlled else Color(1.0, 0.85, 0.1))
	var b: Vector3 = m.ball.position
	radar.draw_circle(Vector2((b.x / 108.0 + 0.5) * w, (b.z / 70.0 + 0.5) * h), 4.0, Color.WHITE)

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
	radar.visible = not on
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

## Dokunmatik düğme simgeleri (vektör): şut topu, pas, ara pas nişangâhı, koşan adam, orta oku.
func _btn_icon(c: Control, k: String, s: float) -> void:
	var w := Color(1, 1, 1, 0.97)
	var lw := maxf(4.0, s * 0.15)
	match k:
		"shoot":
			_fig(c, s, w, lw, [Vector2(-0.2, -0.62), Vector2(-0.12, -0.42), Vector2(0.0, 0.05)],
				[[Vector2(-0.12, -0.42), Vector2(-0.42, -0.36), Vector2(-0.62, -0.52)], [Vector2(-0.12, -0.42), Vector2(0.18, -0.28), Vector2(0.3, -0.1)],
				[Vector2(0.0, 0.05), Vector2(-0.12, 0.38), Vector2(-0.24, 0.72)], [Vector2(0.0, 0.05), Vector2(0.36, -0.02), Vector2(0.62, -0.2)]])
			c.draw_circle(Vector2(0.8, -0.36) * s, s * 0.13, w)
			c.draw_circle(Vector2(0.8, -0.36) * s, s * 0.05, Color(0.13, 0.17, 0.16))
		"pass_ball":
			var g := Color(1, 1, 1, 0.45)
			_fig(c, s * 0.78, g, lw * 0.8, [Vector2(-0.85, -0.5), Vector2(-0.85, -0.3), Vector2(-0.85, 0.12)],
				[[Vector2(-0.85, -0.3), Vector2(-1.05, -0.02)], [Vector2(-0.85, -0.3), Vector2(-0.65, -0.02)],
				[Vector2(-0.85, 0.12), Vector2(-0.98, 0.62)], [Vector2(-0.85, 0.12), Vector2(-0.72, 0.62)]])
			_fig(c, s, w, lw, [Vector2(0.15, -0.62), Vector2(0.2, -0.42), Vector2(0.25, 0.05)],
				[[Vector2(0.2, -0.42), Vector2(-0.05, -0.25), Vector2(-0.15, -0.05)], [Vector2(0.2, -0.42), Vector2(0.48, -0.3), Vector2(0.62, -0.45)],
				[Vector2(0.25, 0.05), Vector2(0.38, 0.38), Vector2(0.45, 0.72)], [Vector2(0.25, 0.05), Vector2(0.0, 0.32), Vector2(-0.25, 0.48)]])
			c.draw_circle(Vector2(-0.42, 0.6) * s, s * 0.11, w)
		"through_ball":
			var g2 := Color(1, 1, 1, 0.45)
			_fig(c, s * 0.8, g2, lw * 0.8, [Vector2(-0.9, -0.45), Vector2(-0.85, -0.26), Vector2(-0.8, 0.14)],
				[[Vector2(-0.85, -0.26), Vector2(-1.05, -0.05)], [Vector2(-0.85, -0.26), Vector2(-0.62, -0.1)],
				[Vector2(-0.8, 0.14), Vector2(-0.92, 0.62)], [Vector2(-0.8, 0.14), Vector2(-0.5, 0.45)]])
			c.draw_circle(Vector2(-0.3, 0.55) * s, s * 0.11, w)
			_fig(c, s, w, lw, [Vector2(0.35, -0.6), Vector2(0.25, -0.4), Vector2(0.08, 0.05)],
				[[Vector2(0.25, -0.4), Vector2(0.55, -0.28), Vector2(0.72, -0.42)], [Vector2(0.25, -0.4), Vector2(-0.02, -0.25), Vector2(-0.2, -0.38)],
				[Vector2(0.08, 0.05), Vector2(0.42, 0.22), Vector2(0.38, 0.6)], [Vector2(0.08, 0.05), Vector2(-0.12, 0.38), Vector2(-0.38, 0.4)]])
		"sprint":
			c.draw_circle(Vector2(s * 0.18, -s * 0.5), s * 0.13, w)
			c.draw_polyline(PackedVector2Array([Vector2(s * 0.08, -s * 0.32), Vector2(-s * 0.08, s * 0.08)]), w, lw * 1.3, true)
			c.draw_polyline(PackedVector2Array([Vector2(-s * 0.08, s * 0.08), Vector2(s * 0.2, s * 0.3), Vector2(s * 0.12, s * 0.6)]), w, lw, true)
			c.draw_polyline(PackedVector2Array([Vector2(-s * 0.08, s * 0.08), Vector2(-s * 0.3, s * 0.35), Vector2(-s * 0.55, s * 0.32)]), w, lw, true)
			c.draw_polyline(PackedVector2Array([Vector2(-s * 0.35, -s * 0.12), Vector2(-s * 0.05, -s * 0.25), Vector2(s * 0.3, -s * 0.05)]), w, lw, true)
			for i in 3:
				c.draw_line(Vector2(-s * 0.95, -s * 0.2 + i * s * 0.2), Vector2(-s * 0.62, -s * 0.2 + i * s * 0.2), Color(1, 1, 1, 0.55), lw * 0.7)
		"press":
			_fig(c, s, w, lw, [Vector2(0.2, -0.55), Vector2(0.08, -0.32), Vector2(-0.1, 0.1)],
				[[Vector2(0.08, -0.32), Vector2(0.38, -0.2), Vector2(0.55, -0.32)], [Vector2(0.08, -0.32), Vector2(-0.2, -0.15), Vector2(-0.4, -0.3)],
				[Vector2(-0.1, 0.1), Vector2(0.25, 0.3), Vector2(0.2, 0.62)], [Vector2(-0.1, 0.1), Vector2(-0.3, 0.38), Vector2(-0.55, 0.4)]])
		"slide":
			_fig(c, s, w, lw, [Vector2(-0.55, -0.3), Vector2(-0.35, -0.12), Vector2(0.0, 0.2)],
				[[Vector2(-0.35, -0.12), Vector2(-0.55, 0.15), Vector2(-0.62, 0.38)], [Vector2(-0.35, -0.12), Vector2(-0.3, -0.42), Vector2(-0.1, -0.55)],
				[Vector2(0.0, 0.2), Vector2(0.35, 0.33), Vector2(0.68, 0.42)], [Vector2(0.0, 0.2), Vector2(0.1, 0.45), Vector2(0.35, 0.5)]])
			c.draw_circle(Vector2(0.82, 0.3) * s, s * 0.11, w)
			c.draw_line(Vector2(-0.75, 0.6) * s, Vector2(0.85, 0.6) * s, Color(1, 1, 1, 0.4), lw * 0.6, true)
		"switch":
			_fig(c, s * 0.8, w, lw * 0.85, [Vector2(0.0, -0.5), Vector2(0.0, -0.28), Vector2(0.0, 0.12)],
				[[Vector2(0.0, -0.28), Vector2(-0.25, -0.05)], [Vector2(0.0, -0.28), Vector2(0.25, -0.05)],
				[Vector2(0.0, 0.12), Vector2(-0.15, 0.55)], [Vector2(0.0, 0.12), Vector2(0.15, 0.55)]])
			for k2 in 2:
				var a0 := PI * 0.15 + k2 * PI
				c.draw_arc(Vector2.ZERO, s * 0.72, a0, a0 + PI * 0.7, 14, w, lw * 0.8, true)
				var e := Vector2.from_angle(a0 + PI * 0.7) * s * 0.72
				var tg := Vector2.from_angle(a0 + PI * 0.7 + PI / 2)
				var nr := e.normalized()
				c.draw_colored_polygon(PackedVector2Array([e + tg * s * 0.18, e + nr * s * 0.12, e - nr * s * 0.12]), w)
		"head":
			_fig(c, s, w, lw, [Vector2(0.0, -0.3), Vector2(0.0, -0.1), Vector2(0.0, 0.3)],
				[[Vector2(0.0, -0.1), Vector2(-0.35, -0.2), Vector2(-0.45, -0.45)], [Vector2(0.0, -0.1), Vector2(0.35, -0.2), Vector2(0.45, -0.45)],
				[Vector2(0.0, 0.3), Vector2(-0.25, 0.5), Vector2(-0.15, 0.72)], [Vector2(0.0, 0.3), Vector2(0.25, 0.5), Vector2(0.15, 0.72)]])
			c.draw_circle(Vector2(0.0, -0.72) * s, s * 0.14, w)
		"lob":
			c.draw_arc(Vector2(0, s * 0.35), s * 0.6, -PI * 0.92, -PI * 0.12, 16, w, lw, true)
			var tip := Vector2(s * 0.56, s * 0.13)
			c.draw_colored_polygon(PackedVector2Array([tip + Vector2(s * 0.12, s * 0.12), tip + Vector2(-s * 0.2, s * 0.05), tip + Vector2(s * 0.05, -s * 0.22)]), w)

## Oyuncu silüeti: spine = [baş, boyun/omuz, kalça], limbs = kol/bacak çizgileri (s ile ölçekli birim koordinat)
func _fig(c: Control, s: float, w: Color, lw: float, spine: Array, limbs: Array, off := Vector2.ZERO) -> void:
	var hd: Vector2 = spine[0]
	c.draw_circle((hd + off) * s, s * 0.14, w)
	c.draw_line((spine[1] + off) * s, (spine[2] + off) * s, w, lw * 1.9, true)
	for l in limbs:
		var pts := PackedVector2Array()
		for v in l:
			pts.append((v + off) * s)
		c.draw_polyline(pts, w, lw * 1.25, true)
		for v in pts:
			c.draw_circle(v, lw * 0.62, w)

var _btn_down := {}

## Tuş: koyu yarı saydam disk, kalın renkli halka (içte ince koyu çizgi), üstte küçük üçgen, büyük beyaz silüet, altta kalın yazı.
func _draw_touch_btn(c: Control, i: int) -> void:
	var d: Array = TOUCH_DEFS[i]
	var r := float(d[5])
	var col: Color = d[6]
	var on := _btn_down.has(i)
	var ctr := Vector2(r, r)
	c.draw_circle(ctr + Vector2(0, 5), r + 2, Color(0, 0, 0, 0.18))
	c.draw_circle(ctr, r - 4, Color(0.13, 0.17, 0.16, 0.62) if not on else Color(col.darkened(0.35), 0.8))
	c.draw_circle(ctr, r * 0.78, Color(1, 1, 1, 0.035))
	var rw := maxf(5.0, r * 0.075)
	c.draw_arc(ctr, r - rw * 0.5 - 2, 0, TAU, 64, Color(col, 0.95), rw, true)
	c.draw_arc(ctr, r - rw - 3, 0, TAU, 64, Color(0, 0, 0, 0.45), 2.0, true)
	c.draw_arc(ctr, r - 1, -PI * 0.85, -PI * 0.15, 32, Color(1, 1, 1, 0.25), 2.0, true)
	if r >= 90:
		var t := ctr + Vector2(0, -r - 4)
		c.draw_colored_polygon(PackedVector2Array([t + Vector2(-16, 4), t + Vector2(16, 4), t + Vector2(0, -12)]), Color(col, 0.9))
	var txt: String = d[2] if _attacking else d[3]
	var f := c.get_theme_default_font()
	var fs := 24 if r >= 110 else (21 if r >= 90 else 17)
	var lines := txt.split(" ")
	var big := r >= 110 and lines.size() > 1
	var icon_c := ctr + Vector2(0, -r * 0.12)
	_btn_icon_at(c, icon_c, d[0] if _attacking else DEF_ICONS[i], r * 0.5)
	var y := ctr.y + r * 0.66
	c.draw_string_outline(f, Vector2(0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, 5, Color(0, 0, 0, 0.6))
	c.draw_string(f, Vector2(0, y), txt, HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color(1, 1, 1, 0.97))

func _btn_icon_at(c: Control, at: Vector2, k: String, s: float) -> void:
	c.draw_set_transform(at)
	_btn_icon(c, k, s)
	c.draw_set_transform(Vector2.ZERO)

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
		arrows.draw_circle(cc, 126, Color(0.06, 0.1, 0.08, 0.32))
		arrows.draw_circle(cc, 100, Color(0.06, 0.1, 0.08, 0.18))
		arrows.draw_arc(cc, 124, 0, TAU, 64, Color(0, 0, 0, 0.3), 3.0, true))
	_knob = Panel.new()
	_knob.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_knob.size = Vector2(180, 180)
	_knob.draw.connect(func():
		var kc := Vector2(90, 90)
		_knob.draw_circle(kc + Vector2(0, 6), 88, Color(0, 0, 0, 0.22))
		_knob.draw_circle(kc, 86, Color(0.82, 0.84, 0.86))
		_knob.draw_circle(kc + Vector2(0, -6), 78, Color(0.93, 0.94, 0.95))
		_knob.draw_circle(kc + Vector2(-6, -14), 62, Color(1, 1, 1))
		_knob.draw_arc(kc, 86, 0, TAU, 64, Color(0.6, 0.63, 0.66), 3.0, true)
		_knob.draw_arc(kc, 40, 0, TAU, 40, Color(0.78, 0.8, 0.83, 0.7), 5.0, true)
		_knob.draw_arc(kc, 26, -PI * 0.2, PI * 1.2, 30, Color(0.78, 0.8, 0.83, 0.7), 5.0, true))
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
	pause_b.text = "II"
	pause_b.focus_mode = Control.FOCUS_NONE
	pause_b.anchor_left = 1.0
	pause_b.anchor_right = 1.0
	# 3.18.0: kalabalık tribün üstünde görünmüyordu; diğer dokunmatik tuşlar gibi koyu, çerçeveli yuvarlak tuş
	pause_b.offset_left = -126
	pause_b.offset_right = -42
	pause_b.offset_top = 96
	pause_b.offset_bottom = 180
	pause_b.add_theme_font_size_override("font_size", 34)
	pause_b.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	pause_b.add_theme_constant_override("outline_size", 0)
	pause_b.add_theme_stylebox_override("normal", _sb(Color(0.02, 0.04, 0.1, 0.62), 42, Color(1, 1, 1, 0.45), 3))
	pause_b.add_theme_stylebox_override("hover", _sb(Color(0.02, 0.04, 0.1, 0.62), 42, Color(1, 1, 1, 0.45), 3))
	pause_b.add_theme_stylebox_override("pressed", _sb(Color(0.1, 0.14, 0.25, 0.8), 42, Color(1, 1, 1, 0.7), 3))
	pause_b.pressed.connect(toggle_pause)
	touch_root.add_child(pause_b)
	_update_touch_visibility()
	Input.joy_connection_changed.connect(func(_d, _c): _update_touch_visibility())

var pad_mode := false   # kol bağlı ya da koldan giriş geldi -> dokunmatik tuşlar gizli

func _update_touch_visibility() -> void:
	pad_mode = not Input.get_connected_joypads().is_empty()
	_apply_touch_visibility()

func _apply_touch_visibility() -> void:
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
	var t := _label(vb, "DURAKLATILDI", 48, Color(1, 0.9, 0.5))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_button(vb, "DEVAM", toggle_pause)
	if match_node.human_team >= 0:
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

func show_results(r: Dictionary) -> void:
	for c in result_panel.get_children():
		c.queue_free()
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	result_panel.add_child(vb)
	var t := _label(vb, str(r.get("title", "")) if str(r.get("title", "")) != "" else "MAÇ SONUCU", 40, Color(1, 0.9, 0.5))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pk: bool = r.get("kind", "") == "penalties"
	var s := _label(vb, "%s  %d - %d  %s" % [r.home, r.score[0], r.score[1], r.away], 46)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var pens: Array = r.get("pens", [])
	if pk:
		s.text = "%s  %d - %d  %s" % [r.home, pens[0], pens[1], r.away] if not pens.is_empty() else s.text
	elif not pens.is_empty():
		var pl := _label(vb, "Penaltılar: %d - %d" % [pens[0], pens[1]], 30, Color(1, 0.85, 0.4))
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	elif r.get("et", false):
		var el := _label(vb, "Uzatmalar sonunda", 26, Color(1, 0.85, 0.4))
		el.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var motm: Dictionary = r.get("motm", {})
	if not motm.is_empty() and not pk:
		var ml := _label(vb, "MAÇIN OYUNCUSU: %s  (%.1f)" % [motm.name, motm.rating], 28, Color(0.5, 1.0, 0.7))
		ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var goals := ""
	for g in r.scorers:
		goals += "%s %s %d'\n" % ["◀" if g.team == 0 else "▶", g.name, g.minute]
	if goals != "":
		var gl := _label(vb, goals.strip_edges(), 24, Color(0.85, 0.9, 1.0))
		gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var rows := [] if pk else [["Topla oynama", "%%%d" % r.poss[0], "%%%d" % r.poss[1]], ["Şut", str(r.shots[0]), str(r.shots[1])], ["İsabetli şut", str(r.on_target[0]), str(r.on_target[1])],
			["Pas", str(r.passes[0]), str(r.passes[1])], ["Korner", str(r.corners[0]), str(r.corners[1])], ["Faul", str(r.fouls[0]), str(r.fouls[1])],
			["Kart", _cards_txt(r, 0), _cards_txt(r, 1)]]
	for row in rows:
		var l := _label(vb, "%s     %s     %s" % [row[1], row[0], row[2]], 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 20)
	vb.add_child(hb)
	var b1: Button
	if str(r.get("comp", "")) != "":
		# Lig / kupa maçı tekrar oynanamaz: sonuç işlendi, menüdeki tabloya dönülür
		b1 = _menu_button(hb, "DEVAM", func(): match_node.quit_to_menu())
		b1.custom_minimum_size = Vector2(520, 84)
	else:
		b1 = _menu_button(hb, "RÖVANŞ", func(): match_node.restart_match())
		b1.custom_minimum_size = Vector2(380, 84)
		var b2 := _menu_button(hb, "ANA MENÜ", func(): match_node.quit_to_menu())
		b2.custom_minimum_size = Vector2(380, 84)
	result_panel.visible = true
	b1.grab_focus()
	touch_root.visible = false
