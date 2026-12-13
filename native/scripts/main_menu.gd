extends Node3D
## Ana menü: stadyum arka planı; HIZLI MAÇ, LİG, KUPA, PENALTI ATIŞLARI, VİTRİN, TAKTİK, AYARLAR. Kol ile tam gezinilir.

var GS: Node
var cam: Camera3D
var ui: Control
var pages := {}
var t := 0.0
var home_card: Dictionary
var away_card: Dictionary
var opt_btns := {}
var settings_btns := {}
var tactic_btns := {}
var pitch_view: Control
var info_lbl: Label
var chips: HBoxContainer
var tiles := {}
var pick_team := 0            # lig / kupa için kulüp seçimi
var updater: Updater
var update_btn: Button
var _confirm := ""            # "YENİ LİG" gibi geri alınamaz işlem için ikinci basış

const FONT_BIG := 32

func _sb(c: Color, r := 14, border := Color(0, 0, 0, 0), bw := 0) -> StyleBoxFlat:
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
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l

func _button(parent: Control, text: String, cb: Callable, w := 600, h := 74, fs := FONT_BIG) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", fs)
	b.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.08, 0.15, 0.88), 16, Color(1, 1, 1, 0.12), 2))
	b.add_theme_stylebox_override("hover", _sb(Color(0.1, 0.25, 0.55, 0.92), 16, Color(1, 1, 1, 0.3), 2))
	b.add_theme_stylebox_override("focus", _sb(Color(0.08, 0.38, 0.9, 0.95), 16, Color(1, 0.85, 0.2), 4))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.1, 0.5, 1.0, 1.0), 16))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.05, 0.06, 0.1, 0.6), 16))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _panel(parent: Control, pos: Vector2, size: Vector2) -> PanelContainer:
	var p := PanelContainer.new()
	p.position = pos
	p.custom_minimum_size = size
	var sb := _sb(Color(0.02, 0.04, 0.09, 0.86), 22, Color(1, 1, 1, 0.14), 2)
	sb.set_content_margin_all(22)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p

func _ready() -> void:
	GS = get_node("/root/GameState")
	get_tree().paused = false
	Engine.time_scale = 1.0
	GS.comp = ""
	GS.match_title = ""
	if GS.has_meta("pick"):
		var pk: Array = GS.get_meta("pick")
		GS.home_team = pk[0]
		GS.away_team = pk[1]
		GS.match_kind = pk[2]
		GS.remove_meta("pick")
	GS.human_side = 0
	if GS.match_kind not in ["friendly", "cup", "penalties"]:
		GS.match_kind = "friendly"
	pick_team = GS.home_team
	Stadium.night = GS.time_of_day == 2
	Stadium.time_of_day = GS.time_of_day
	Stadium.rain = false
	Stadium.build(self, mini(GS.quality, 1))
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 400
	cam.current = true
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ui)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.02, 0.06, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	# Üst bant: kulüp logosu (sol üst) + kariyer çipleri (sağ üst)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(56, 28)
	logo.size = Vector2(200, 200)
	logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(logo)
	var sub := _label(ui, "FUTBOL  •  16 KULÜP  •  LİG & KUPA", 28, Color(0.62, 0.8, 1.0))
	sub.position = Vector2(284, 108)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 14)
	chips.anchor_left = 1
	chips.anchor_right = 1
	chips.offset_left = -900
	chips.offset_right = -56
	chips.offset_top = 60
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(chips)
	var ver := _label(ui, "v" + GS.VERSION_NAME, 24, Color(1, 1, 1, 0.6))
	ver.anchor_left = 1
	ver.anchor_top = 1
	ver.anchor_right = 1
	ver.anchor_bottom = 1
	ver.offset_left = -160
	ver.offset_top = -60
	_build_main()
	_build_teams()
	_page("league")
	_page("cup")
	_page("plan")
	_build_tactics()
	_build_settings()
	var ret: String = GS.menu_return
	GS.menu_return = ""
	show_page(ret if pages.has(ret) else "main")

func _page(name: String) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(c)
	pages[name] = c
	return c

func _clear(c: Control) -> void:
	for ch in c.get_children():
		c.remove_child(ch)
		ch.queue_free()
	for m in c.get_meta_list():
		c.remove_meta(m)

func show_page(name: String) -> void:
	_confirm = ""
	match name:
		"league": _build_league()
		"plan": _build_plan()
		"cup": _build_cup()
		"main": _refresh_info()
		"tactics": _refresh_tactics()
		"teams": _refresh_teams()
	for k in pages:
		pages[k].visible = k == name
	var first: Control = pages[name].get_meta("first") if pages[name].has_meta("first") else null
	if first:
		first.grab_focus()

# ---------------------------------------------------------------- ana sayfa
func _tile(parent: Control, pos: Vector2, size: Vector2, title: String, accent: Color, icon: String, cb: Callable, tsize := 40) -> Button:
	# Konsol tarzı ana sayfa karosu: renkli degrade, simge, başlık, durum satırı; odakta sarı çerçeve.
	var b := Button.new()
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_ALL
	var base := accent.darkened(0.55)
	base.a = 0.93
	b.add_theme_stylebox_override("normal", _sb(base, 18, Color(1, 1, 1, 0.14), 2))
	b.add_theme_stylebox_override("hover", _sb(accent.darkened(0.4), 18, Color(1, 1, 1, 0.35), 2))
	b.add_theme_stylebox_override("focus", _sb(Color(0, 0, 0, 0), 18, Color(1, 0.84, 0.2), 6))
	b.add_theme_stylebox_override("pressed", _sb(accent.darkened(0.2), 18))
	b.pressed.connect(cb)
	parent.add_child(b)
	var art := Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(art)
	art.draw.connect(func(): _tile_art(art, icon, accent, b.has_focus()))
	b.focus_entered.connect(art.queue_redraw)
	b.focus_exited.connect(art.queue_redraw)
	var t := _label(b, title, tsize)
	t.position = Vector2(28, size.y - tsize - 74)
	var st := _label(b, "", 22, Color(0.85, 0.9, 1.0, 0.9))
	st.position = Vector2(30, size.y - 58)
	st.custom_minimum_size = Vector2(size.x - 60, 0)
	st.clip_text = true
	b.set_meta("status", st)
	tiles[icon] = b
	return b

func _tile_art(c: Control, icon: String, accent: Color, focused: bool) -> void:
	var w := c.size.x
	var h := c.size.y
	# çapraz parlak şerit + üst vurgu çizgisi
	var a1 := accent
	a1.a = 0.35 if focused else 0.22
	c.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.45, 0), Vector2(w * 0.78, 0), Vector2(w * 0.5, h), Vector2(w * 0.17, h)]), a1)
	var a2 := accent.lightened(0.2)
	a2.a = 0.15
	c.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.82, 0), Vector2(w * 0.9, 0), Vector2(w * 0.62, h), Vector2(w * 0.54, h)]), a2)
	c.draw_rect(Rect2(18, 12, w - 36, 5), accent.lightened(0.25))
	var ic := Color(1, 1, 1, 0.9)
	var o := Vector2(w - 110, 92)
	match icon:
		"quick":
			var gi_h := [GS.home_team, Teams.kit_for(GS.home_team, false)]
			var gi_a := [GS.away_team, Teams.match_kit(GS.home_team, GS.away_team)]
			c.draw_set_transform(Vector2(w * 0.3, h * 0.36), 0.0, Vector2(1.05, 1.05))
			_draw_kit_at(c, Vector2.ZERO, gi_h[1])
			c.draw_set_transform(Vector2(w * 0.7, h * 0.36), 0.0, Vector2(1.05, 1.05))
			_draw_kit_at(c, Vector2.ZERO, gi_a[1])
			c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var f := ThemeDB.fallback_font
			c.draw_string_outline(f, Vector2(w * 0.5 - 40, h * 0.4), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 58, 10, Color(0, 0, 0, 0.8))
			c.draw_string(f, Vector2(w * 0.5 - 40, h * 0.4), "VS", HORIZONTAL_ALIGNMENT_LEFT, -1, 58, Color(1, 0.85, 0.2))
			for i in 2:
				var tm := Teams.get_team(GS.home_team if i == 0 else GS.away_team)
				var nm: String = str(tm.short)
				var x := w * (0.3 if i == 0 else 0.7) - 60
				c.draw_string_outline(f, Vector2(x, h * 0.64), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 40, 8, Color(0, 0, 0, 0.8))
				c.draw_string(f, Vector2(x, h * 0.64), nm, HORIZONTAL_ALIGNMENT_CENTER, 120, 40, Color.WHITE)
		"league":
			for i in 5:
				c.draw_rect(Rect2(o + Vector2(-40, -48 + i * 20), Vector2(100, 12)), Color(1, 1, 1, 0.9 - i * 0.14))
				c.draw_rect(Rect2(o + Vector2(-62, -48 + i * 20), Vector2(14, 12)), accent.lightened(0.4))
		"cup":
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(-38, -56), o + Vector2(38, -56), o + Vector2(28, -10), o + Vector2(8, 4), o + Vector2(-8, 4), o + Vector2(-28, -10)]), Color(1, 0.82, 0.25))
			c.draw_arc(o + Vector2(-38, -40), 14, PI * 0.5, PI * 1.5, 12, Color(1, 0.82, 0.25), 6)
			c.draw_arc(o + Vector2(38, -40), 14, -PI * 0.5, PI * 0.5, 12, Color(1, 0.82, 0.25), 6)
			c.draw_rect(Rect2(o + Vector2(-6, 4), Vector2(12, 22)), Color(1, 0.82, 0.25))
			c.draw_rect(Rect2(o + Vector2(-30, 26), Vector2(60, 14)), Color(0.85, 0.65, 0.2))
		"pens":
			c.draw_polyline(PackedVector2Array([o + Vector2(-60, 30), o + Vector2(-60, -40), o + Vector2(60, -40), o + Vector2(60, 30)]), ic, 6)
			for i in 6:
				c.draw_line(o + Vector2(-60 + i * 24, -40), o + Vector2(-60 + i * 24, 30), Color(1, 1, 1, 0.25), 2)
			c.draw_circle(o + Vector2(0, 46), 14, ic)
		"demo":
			c.draw_rect(Rect2(o + Vector2(-62, -46), Vector2(124, 80)), ic, false, 6)
			c.draw_colored_polygon(PackedVector2Array([o + Vector2(-14, -24), o + Vector2(22, -6), o + Vector2(-14, 12)]), ic)
			c.draw_line(o + Vector2(-26, 50), o + Vector2(26, 50), ic, 6)
		"tactics":
			for p in [Vector2(-40, -30), Vector2(0, -40), Vector2(40, -30), Vector2(-24, 6), Vector2(24, 6), Vector2(0, 40)]:
				c.draw_circle(o + p * 0.8 + Vector2(20, 0), 8, ic)
		"settings":
			c.draw_arc(o + Vector2(20, 0), 26, 0, TAU, 24, ic, 8)
			for i in 8:
				var an := TAU * i / 8.0
				c.draw_line(o + Vector2(20, 0) + Vector2.from_angle(an) * 30, o + Vector2(20, 0) + Vector2.from_angle(an) * 44, ic, 9)
		"exit":
			c.draw_line(o + Vector2(0, -28), o + Vector2(40, 12), ic, 8)
			c.draw_line(o + Vector2(40, -28), o + Vector2(0, 12), ic, 8)

func _build_main() -> void:
	var pg := _page("main")
	var quick := _tile(pg, Vector2(60, 262), Vector2(840, 540), "HIZLI MAÇ", Color(0.15, 0.45, 1.0), "quick", func():
		if GS.match_kind == "penalties":
			GS.match_kind = "friendly"
		show_page("teams"), 64)
	pg.set_meta("first", quick)
	var x0 := 920.0
	var tw := 450.0
	var th := 260.0
	_tile(pg, Vector2(x0, 262), Vector2(tw, th), "LİG", Color(0.1, 0.7, 0.45), "league", func(): show_page("league"))
	_tile(pg, Vector2(x0 + tw + 20, 262), Vector2(tw, th), "KUPA", Color(0.95, 0.62, 0.12), "cup", func(): show_page("cup"))
	_tile(pg, Vector2(x0, 262 + th + 20), Vector2(tw, th), "PENALTILAR", Color(0.9, 0.2, 0.3), "pens", func():
		GS.match_kind = "penalties"
		show_page("teams"))
	_tile(pg, Vector2(x0 + tw + 20, 262 + th + 20), Vector2(tw, th), "VİTRİN MAÇI", Color(0.55, 0.3, 0.95), "demo", func():
		GS.match_kind = "friendly"
		GS.match_title = ""
		_start(true))
	var bw := (1800.0 - 40.0) / 3.0
	_tile(pg, Vector2(60, 822), Vector2(bw, 140), "TAKTİK", Color(0.2, 0.6, 0.85), "tactics", func(): show_page("tactics"), 34)
	_tile(pg, Vector2(80 + bw, 822), Vector2(bw, 140), "AYARLAR", Color(0.4, 0.45, 0.55), "settings", func(): show_page("settings"), 34)
	_tile(pg, Vector2(100 + bw * 2, 822), Vector2(bw, 140), "ÇIKIŞ", Color(0.45, 0.2, 0.25), "exit", func(): get_tree().quit(), 34)
	# Kol gezinmesi için açık komşuluklar (karolar serbest konumlu; otomatik arama alt sırada sapıyordu)
	var nb := {"quick": ["", "league", "", "tactics"], "league": ["quick", "cup", "", "pens"], "cup": ["league", "", "", "demo"],
		"pens": ["quick", "demo", "league", "settings"], "demo": ["pens", "", "cup", "exit"],
		"tactics": ["", "settings", "quick", ""], "settings": ["tactics", "exit", "pens", ""], "exit": ["settings", "", "demo", ""]}
	for k in nb:
		var tb: Button = tiles[k]
		var arr: Array = nb[k]
		for j in 4:
			var tgt: String = arr[j]
			var path := tb.get_path_to(tiles[tgt]) if tgt != "" else tb.get_path_to(tb)
			match j:
				0: tb.focus_neighbor_left = path
				1: tb.focus_neighbor_right = path
				2: tb.focus_neighbor_top = path
				3: tb.focus_neighbor_bottom = path
	info_lbl = _label(pg, "HÜCUM  A: Pas  X: Şut  B: Orta  Y: Ara pas  RB: Koş  LB: Değiştir     SAVUNMA  A: Baskı  A+X: Faulsüz top kapma  X: Kayarak  B: Ayakta müdahale", 22, Color(0.8, 0.88, 1.0, 0.75))
	info_lbl.position = Vector2(62, 984)

func _chip(text: String, col: Color) -> void:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.02, 0.04, 0.09, 0.85), 30, col, 2)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.add_child(p)
	_label(p, text, 24, Color(1, 1, 1))

func _refresh_info() -> void:
	if chips == null:
		return
	for ch in chips.get_children():
		ch.queue_free()
	_chip("REKOR  %dG  %dB  %dM" % [GS.wins, GS.draws, GS.losses], Color(0.3, 0.6, 1.0, 0.7))
	_chip("GOL  %d - %d" % [GS.goals_for, GS.goals_against], Color(0.3, 0.9, 0.5, 0.7))
	_chip("KUPALAR  %d" % (int(GS.trophies.lig) + int(GS.trophies.kupa)), Color(1, 0.8, 0.2, 0.8))
	if tiles.is_empty():
		return
	tiles["quick"].get_meta("status").text = "Hazırlık maçı  •  Takımını seç ve sahaya çık"
	var lg: Dictionary = GS.league
	var ls := "16 kulüp, 15 hafta: şampiyonluk yarışı"
	if not lg.is_empty():
		var tm: String = Teams.get_team(int(lg.team)).short
		ls = ("%s sezonu %d. bitirdi" % [tm, Competition.position_of(lg, int(lg.team))]) if lg.done else ("%s  •  %d. hafta  •  %d. sıra" % [tm, int(lg.week) + 1, Competition.position_of(lg, int(lg.team))])
	tiles["league"].get_meta("status").text = ls
	var cp: Dictionary = GS.cup
	var cs := "16 takımlı eleme kupası"
	if not cp.is_empty():
		cs = ("Şampiyon: %s" % Teams.get_team(int(cp.champion)).short) if cp.done else ("%s  •  %s" % [Teams.get_team(int(cp.team)).short, Competition.cup_round_name(cp)])
	tiles["cup"].get_meta("status").text = cs
	tiles["pens"].get_meta("status").text = "Sadece penaltı atışları"
	tiles["demo"].get_meta("status").text = "CPU - CPU maçı izle"
	tiles["quick"].queue_redraw()
	for k in tiles:
		for ch in tiles[k].get_children():
			if ch is Control and ch.get_child_count() == 0 and not (ch is Label):
				ch.queue_redraw()

# ---------------------------------------------------------------- forma çizimi
func _shirt_poly(c: Vector2) -> PackedVector2Array:
	return PackedVector2Array([c + Vector2(-60, -60), c + Vector2(-20, -70), c + Vector2(20, -70), c + Vector2(60, -60), c + Vector2(95, -25),
		c + Vector2(70, 0), c + Vector2(55, -15), c + Vector2(55, 70), c + Vector2(-55, 70), c + Vector2(-55, -15), c + Vector2(-70, 0), c + Vector2(-95, -25)])

func _pattern_polys(c: Vector2, pattern: int) -> Array:
	var out := []
	match pattern:
		1:
			for x in range(-52, 56, 22):
				out.append(_rect_poly(c + Vector2(x, -75), Vector2(8, 150)))
		2:
			for y in range(-58, 72, 32):
				out.append(_rect_poly(c + Vector2(-100, y), Vector2(200, 16)))
		3:
			out.append(_rect_poly(c + Vector2(0, -80), Vector2(110, 160)))
		4:
			out.append(PackedVector2Array([c + Vector2(-60, -72), c + Vector2(-30, -72), c + Vector2(62, 72), c + Vector2(32, 72)]))
		5:
			out.append(_rect_poly(c + Vector2(-100, -22), Vector2(200, 26)))
		6:
			for x in range(-50, 56, 40):
				out.append(_rect_poly(c + Vector2(x, -75), Vector2(20, 150)))
		7:
			out.append(PackedVector2Array([c + Vector2(-46, -70), c + Vector2(-30, -70), c + Vector2(0, -28), c + Vector2(30, -70), c + Vector2(46, -70), c + Vector2(0, -10)]))
	return out

func _rect_poly(p: Vector2, s: Vector2) -> PackedVector2Array:
	return PackedVector2Array([p, p + Vector2(s.x, 0), p + s, p + Vector2(0, s.y)])

func _draw_kit_at(ctl: Control, c: Vector2, k: Dictionary) -> void:
	var body := _shirt_poly(c)
	var shorts := PackedVector2Array([c + Vector2(-55, 74), c + Vector2(55, 74), c + Vector2(60, 122), c + Vector2(6, 122), c + Vector2(0, 104), c + Vector2(-6, 122), c + Vector2(-60, 122)])
	ctl.draw_colored_polygon(shorts, k.get("shorts", Color.WHITE))
	ctl.draw_colored_polygon(body, k.shirt)
	for pp: PackedVector2Array in _pattern_polys(c, int(k.get("pattern", 0))):
		for part: PackedVector2Array in Geometry2D.intersect_polygons(pp, body):
			ctl.draw_colored_polygon(part, k.get("shirt2", k.shirt))
	ctl.draw_polyline(body + PackedVector2Array([body[0]]), k.trim, 4.0, true)
	ctl.draw_arc(c + Vector2(0, -70), 18.0, 0.15, PI - 0.15, 12, k.trim, 4.0, true)

func _stars(r: int) -> String:
	var s := ""
	for i in 5:
		s += "★" if r >= 72 + i * 3.5 else "☆"
	return s

# ---------------------------------------------------------------- takım kartı
func _team_card(parent: Control, head_text: String, getter: Callable, cycler: Callable, w := 620) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(w, 400)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.05, 0.1, 0.9), 22, Color(1, 1, 1, 0.15), 2))
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 6)
	panel.add_child(vb)
	var head := _label(vb, head_text, 26, Color(0.6, 0.8, 1.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kit := Control.new()
	kit.custom_minimum_size = Vector2(w - 20, 150)
	vb.add_child(kit)
	var name := _label(vb, "", 40)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _label(vb, "", 24, Color(0.85, 0.9, 1.0))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)
	var card := {"kit": kit, "name": name, "info": info, "get": getter, "head": head}
	card["prev"] = _button(hb, "◀", func():
		cycler.call(-1)
		_refresh_card(card), 130, 70)
	card["next"] = _button(hb, "▶", func():
		cycler.call(1)
		_refresh_card(card), 130, 70)
	kit.draw.connect(func():
		var gi: Array = card.get.call()
		kit.draw_set_transform(Vector2(kit.size.x * 0.5, 56), 0.0, Vector2(0.74, 0.74))
		_draw_kit_at(kit, Vector2.ZERO, gi[1]))
	_refresh_card(card)
	return card

func _refresh_card(card: Dictionary) -> void:
	var gi: Array = card.get.call()
	var tm := Teams.get_team(gi[0])
	card.name.text = str(tm.name).to_upper()
	card.info.text = "%s  •  Güç %d %s\n%s  •  %s" % [tm.city, Teams.team_overall(gi[0]), _stars(Teams.team_overall(gi[0])), tm.formation, Teams.STYLES.get(tm.style, "Dengeli")]
	card.kit.queue_redraw()

# ---------------------------------------------------------------- hızlı maç / penaltı
func _build_teams() -> void:
	var pg := _page("teams")
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 270)
	vb.add_theme_constant_override("separation", 16)
	pg.add_child(vb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 60)
	vb.add_child(hb)
	home_card = _team_card(hb, "EV SAHİBİ (SEN)", func(): return [GS.home_team, Teams.kit_for(GS.home_team, false)],
		func(d: int): GS.home_team = posmod(GS.home_team + d, Teams.count()); _refresh_card(away_card))
	away_card = _team_card(hb, "DEPLASMAN (CPU)", func(): return [GS.away_team, Teams.match_kit(GS.home_team, GS.away_team)],
		func(d: int): GS.away_team = posmod(GS.away_team + d, Teams.count()))
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 24)
	vb.add_child(opts)
	for k in ["tur", "saat", "hava"]:
		var key: String = k
		opt_btns[key] = _button(opts, "", func(): _cycle_opt(key), 410, 70, 28)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	vb.add_child(row)
	var start := _button(row, "MAÇA BAŞLA", func():
		if GS.match_kind == "penalties":
			_start_quick()
		else:
			show_page("plan"), 620)
	_button(row, "GERİ", func(): show_page("main"), 300)
	pg.set_meta("first", start)

func _opt_text(k: String) -> String:
	match k:
		"tur":
			return "TÜR: " + {"friendly": "HAZIRLIK", "cup": "KUPA MAÇI", "penalties": "PENALTILAR"}.get(GS.match_kind, "HAZIRLIK")
		"saat":
			return "SAAT: " + ["GÜNDÜZ", "AKŞAM", "GECE"][GS.time_of_day]
		"hava":
			return "HAVA: " + ["AÇIK", "YAĞMURLU"][GS.weather]
	return k

func _cycle_opt(k: String) -> void:
	match k:
		"tur":
			var kinds := ["friendly", "cup", "penalties"]
			GS.match_kind = kinds[(kinds.find(GS.match_kind) + 1) % kinds.size()]
		"saat":
			GS.time_of_day = (GS.time_of_day + 1) % 3
			GS.night = GS.time_of_day == 2
		"hava":
			GS.weather = (GS.weather + 1) % 2
	_refresh_teams()
	if settings_btns.has("saat"):
		settings_btns["saat"].text = _setting_text("saat")
		settings_btns["hava"].text = _setting_text("hava")
	GS.save()

func _refresh_teams() -> void:
	for k in opt_btns:
		opt_btns[k].text = _opt_text(k)
	if home_card.is_empty():
		return
	_refresh_card(home_card)
	_refresh_card(away_card)

func _start_quick() -> void:
	GS.comp = ""
	GS.human_side = 0
	if GS.match_kind not in ["friendly", "cup", "penalties"]:
		GS.match_kind = "friendly"
	GS.match_title = {"friendly": "", "cup": "KUPA MAÇI", "penalties": "PENALTI ATIŞLARI"}[GS.match_kind]
	_start(false)

func _start_comp(kind: String, home: int, away: int, mine: int, title: String) -> void:
	GS.save()
	GS.set_meta("pick", [GS.home_team, GS.away_team, GS.match_kind])
	GS.home_team = home
	GS.away_team = away
	GS.human_side = 0 if home == mine else 1
	GS.comp = kind
	GS.match_kind = "league" if kind == "league" else "cup"
	GS.match_title = title
	_start(false, false)

# ---------------------------------------------------------------- maç öncesi (kadrolar ve güç karşılaştırması)
static func card_color(ovr: int) -> Color:
	if ovr >= 85:
		return Color(0.95, 0.75, 0.2)
	if ovr >= 80:
		return Color(0.25, 0.65, 1.0)
	if ovr >= 75:
		return Color(0.3, 0.8, 0.5)
	return Color(0.6, 0.62, 0.68)

static func line_ratings(sq: Array) -> Array:
	var sums := {"FWD": [0.0, 0], "MID": [0.0, 0], "DEF": [0.0, 0]}
	for i in 11:
		var p: Dictionary = sq[i]
		var r: String = p.role
		if r == "GK":
			r = "DEF"
		sums[r][0] += float(p.overall)
		sums[r][1] += 1
	var out := []
	for k in ["FWD", "MID", "DEF"]:
		out.append(int(round(sums[k][0] / maxf(1.0, sums[k][1]))))
	return out

func _lineup_list(parent: Control, sq: Array, head: String, kit: Dictionary, right: bool) -> void:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.02, 0.04, 0.09, 0.9), 20, Color(1, 1, 1, 0.14), 2)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(560, 640)
	parent.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var h := _label(vb, head, 30, kit.shirt.lightened(0.35) if kit.shirt.v < 0.5 else kit.shirt)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	for i in 11:
		var pl: Dictionary = sq[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		vb.add_child(row)
		var pos := _label(row, str(pl.pos), 22, Color(0.7, 0.8, 0.95))
		pos.custom_minimum_size = Vector2(62, 0)
		var nm := _label(row, "%d  %s" % [int(pl.number), pl.name], 24)
		nm.custom_minimum_size = Vector2(360, 0)
		nm.clip_text = true
		var ov := Label.new()
		ov.text = str(int(pl.overall))
		ov.add_theme_font_size_override("font_size", 24)
		ov.add_theme_color_override("font_color", Color(0.04, 0.05, 0.08))
		ov.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ov.custom_minimum_size = Vector2(58, 0)
		ov.add_theme_stylebox_override("normal", _sb(card_color(int(pl.overall)), 6))
		row.add_child(ov)

func _build_plan() -> void:
	var pg: Control = pages["plan"]
	_clear(pg)
	var hs := Teams.squad(GS.home_team, GS.user_formation)
	var as_ := Teams.squad(GS.away_team)
	var ht := Teams.get_team(GS.home_team)
	var at := Teams.get_team(GS.away_team)
	var hk := Teams.kit_for(GS.home_team, false)
	var ak := Teams.match_kit(GS.home_team, GS.away_team)
	var hb := HBoxContainer.new()
	hb.position = Vector2(60, 250)
	hb.add_theme_constant_override("separation", 24)
	pg.add_child(hb)
	_lineup_list(hb, hs, "%s  •  %s" % [str(ht.name).to_upper(), GS.user_formation if Teams.FORMATIONS.has(GS.user_formation) else ht.formation], hk, false)
	var mid := PanelContainer.new()
	var sb := _sb(Color(0.02, 0.04, 0.09, 0.9), 20, Color(1, 1, 1, 0.14), 2)
	sb.set_content_margin_all(18)
	mid.add_theme_stylebox_override("panel", sb)
	mid.custom_minimum_size = Vector2(560, 640)
	hb.add_child(mid)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 14)
	mid.add_child(mv)
	var t := _label(mv, "MAÇ ÖNCESİ", 32, Color(1, 0.85, 0.25))
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kits := Control.new()
	kits.custom_minimum_size = Vector2(520, 170)
	mv.add_child(kits)
	kits.draw.connect(func():
		kits.draw_set_transform(Vector2(130, 80), 0.0, Vector2(0.8, 0.8))
		_draw_kit_at(kits, Vector2.ZERO, hk)
		kits.draw_set_transform(Vector2(390, 80), 0.0, Vector2(0.8, 0.8))
		_draw_kit_at(kits, Vector2.ZERO, ak)
		kits.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var f := ThemeDB.fallback_font
		kits.draw_string(f, Vector2(220, 98), "VS", HORIZONTAL_ALIGNMENT_CENTER, 80, 44, Color(1, 0.85, 0.2)))
	var ovr := _label(mv, "%d   GÜÇ   %d" % [Teams.team_overall(GS.home_team), Teams.team_overall(GS.away_team)], 34)
	ovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hr := line_ratings(hs)
	var ar := line_ratings(as_)
	var names := ["HÜCUM", "ORTA SAHA", "SAVUNMA"]
	for i in 3:
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(520, 56)
		mv.add_child(bar)
		var a: int = hr[i]
		var b: int = ar[i]
		var nm: String = names[i]
		var hc: Color = hk.shirt
		var ac: Color = ak.shirt
		bar.draw.connect(func():
			var f := ThemeDB.fallback_font
			bar.draw_string(f, Vector2(0, 20), str(a), HORIZONTAL_ALIGNMENT_LEFT, 80, 24, Color.WHITE)
			bar.draw_string(f, Vector2(440, 20), str(b), HORIZONTAL_ALIGNMENT_RIGHT, 80, 24, Color.WHITE)
			bar.draw_string(f, Vector2(160, 20), nm, HORIZONTAL_ALIGNMENT_CENTER, 200, 20, Color(0.75, 0.85, 1.0))
			bar.draw_rect(Rect2(0, 32, 520, 14), Color(1, 1, 1, 0.1))
			var k := clampf(0.5 + (a - b) / 30.0, 0.1, 0.9)
			bar.draw_rect(Rect2(0, 32, 520 * k - 2, 14), hc.lightened(0.15))
			bar.draw_rect(Rect2(520 * k + 2, 32, 520 * (1.0 - k) - 2, 14), ac.lightened(0.15)))
	var tl := _label(mv, "%s  ↔  %s" % [Teams.STYLES.get(ht.style, "Dengeli") if GS.user_style == "" or GS.user_style == "club" else Teams.STYLES.get(GS.user_style, "Dengeli"), Teams.STYLES.get(at.style, "Dengeli")], 22, Color(0.8, 0.88, 1.0))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.add_child(row)
	var go := _button(row, "BAŞLAT", func(): _start_quick(), 250, 70, 30)
	_button(row, "GERİ", func(): show_page("teams"), 200, 70, 30)
	pg.set_meta("first", go)
	_lineup_list(hb, as_, "%s  •  %s" % [str(at.name).to_upper(), at.formation], ak, true)

# ---------------------------------------------------------------- lig
func _picker(pg: Control, head: String, start_text: String, on_start: Callable) -> void:
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 270)
	vb.add_theme_constant_override("separation", 18)
	pg.add_child(vb)
	_label(vb, head, 34, Color(1, 0.85, 0.3))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 40)
	vb.add_child(hb)
	_team_card(hb, "KULÜBÜNÜ SEÇ", func(): return [pick_team, Teams.kit_for(pick_team, false)], func(d: int): pick_team = posmod(pick_team + d, Teams.count()), 700)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	vb.add_child(row)
	var b := _button(row, start_text, on_start, 520)
	_button(row, "GERİ", func(): show_page("main"), 260)
	pg.set_meta("first", b)

func _build_league() -> void:
	var pg: Control = pages["league"]
	_clear(pg)
	var lg: Dictionary = GS.league
	if lg.is_empty():
		_picker(pg, "LİG: 16 kulüp, tek devre 15 hafta", "LİGE BAŞLA", func():
			GS.league = Competition.league_new(pick_team)
			GS.save_career()
			show_page("league"))
		return
	var me := int(lg.team)
	# Puan durumu
	var tp := _panel(pg, Vector2(100, 262), Vector2(940, 760))
	var grid := GridContainer.new()
	grid.columns = 8
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 3)
	tp.add_child(grid)
	var heads := ["#", "KULÜP", "O", "G", "B", "M", "AV", "P"]
	for h in heads:
		_label(grid, h, 22, Color(0.6, 0.8, 1.0))
	var tbl := Competition.table(lg)
	for i in tbl.size():
		var r: Dictionary = tbl[i]
		var col := Color(1, 0.86, 0.3) if int(r.team) == me else (Color(0.6, 1.0, 0.7) if i == 0 else Color(0.92, 0.94, 1.0))
		var cells := [str(i + 1), str(Teams.get_team(int(r.team)).name), str(r.o), str(r.g), str(r.b), str(r.m), "%+d" % (int(r.ag) - int(r.yg)), str(r.p)]
		for k in cells.size():
			var l := _label(grid, cells[k], 23, col)
			if k == 1:
				l.custom_minimum_size = Vector2(300, 0)
			elif k > 1:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				l.custom_minimum_size = Vector2(44, 0)
	# Sağ sütun
	var vb := VBoxContainer.new()
	vb.position = Vector2(1080, 262)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	var weeks := Competition.league_weeks(lg)
	_label(vb, "SEZON %d  •  %s" % [int(lg.season), Teams.get_team(me).name.to_upper()], 30, Color(1, 0.85, 0.3))
	var first: Button
	if lg.done:
		var champ: int = int(tbl[0].team)
		_label(vb, "SEZON BİTTİ\nŞampiyon: %s\nSıralaman: %d." % [Teams.get_team(champ).name, Competition.position_of(lg, me)], 30)
		if champ == me:
			_label(vb, "ŞAMPİYONSUN!", 40, Color(0.6, 1.0, 0.7))
		first = _button(vb, "YENİ SEZON", func():
			GS.league = Competition.league_new(me, int(lg.season) + 1)
			GS.save_career()
			show_page("league"), 640)
		_button(vb, "KULÜP DEĞİŞTİR", func():
			pick_team = me
			GS.league = {}
			GS.save_career()
			show_page("league"), 640)
	else:
		var g := Competition.league_user_game(lg)
		var home_s: String = Teams.get_team(g.home).name
		var away_s: String = Teams.get_team(g.away).name
		_label(vb, "%d. HAFTA / %d" % [int(g.round) + 1, weeks], 26, Color(0.75, 0.85, 1.0))
		_label(vb, "%s\n- %s" % [home_s, away_s], 34)
		_label(vb, "İç saha maçı" if g.home == me else "Deplasman maçı", 24, Color(0.75, 0.85, 1.0))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		vb.add_child(hb)
		first = _button(hb, "OYNA", func():
			_start_comp("league", g.home, g.away, me, "LİG  •  %d. HAFTA" % (int(g.round) + 1)), 312)
		_button(hb, "SİMÜLE ET", func():
			GS.league_week()
			show_page("league")
			if pages["league"].has_meta("sim"):
				pages["league"].get_meta("sim").grab_focus(), 312)
		pg.set_meta("sim", hb.get_child(1))
	var last: Dictionary = lg.get("last", {})
	if not last.is_empty():
		_label(vb, "Son maç: %s %d - %d %s" % [Teams.get_team(last.home).short, last.score[0], last.score[1], Teams.get_team(last.away).short], 24, Color(0.85, 0.9, 1.0))
	var ts := Competition.top_scorers(lg, 5)
	if not ts.is_empty():
		var s := "GOL KRALLIĞI\n"
		for e: Array in ts:
			s += "%d  %s (%s)\n" % [e[2], e[0], Teams.get_team(e[1]).short]
		_label(vb, s.strip_edges(), 22, Color(0.85, 0.9, 1.0))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	vb.add_child(row)
	if not lg.done:
		var nb := _button(row, "YENİ LİG", func(): pass, 312, 64, 26)
		nb.pressed.connect(func():
			if _confirm == "league":
				GS.league = {}
				GS.save_career()
				show_page("league")
			else:
				_confirm = "league"
				nb.text = "EMİN MİSİN?")
	_button(row, "GERİ", func(): show_page("main"), 312, 64, 26)
	pg.set_meta("first", first)

# ---------------------------------------------------------------- kupa
func _build_cup() -> void:
	var pg: Control = pages["cup"]
	_clear(pg)
	var cp: Dictionary = GS.cup
	if cp.is_empty():
		_picker(pg, "KUPA: 16 kulüp, tek maç eleme (beraberlikte uzatma ve penaltılar)", "KUPAYA BAŞLA", func():
			GS.cup = Competition.cup_new(pick_team)
			GS.save_career()
			show_page("cup"))
		return
	var me := int(cp.team)
	var bp := _panel(pg, Vector2(100, 262), Vector2(1140, 700))
	var br := Control.new()
	br.custom_minimum_size = Vector2(1096, 656)
	bp.add_child(br)
	br.draw.connect(func(): _draw_bracket(br, cp))
	var vb := VBoxContainer.new()
	vb.position = Vector2(1280, 262)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	_label(vb, "KUPA  •  %s" % Teams.get_team(me).name.to_upper(), 30, Color(1, 0.85, 0.3))
	var first: Button
	if cp.done:
		var champ := int(cp.champion)
		_label(vb, "Şampiyon:\n%s" % Teams.get_team(champ).name, 34)
		if champ == me:
			_label(vb, "KUPA SENİN!", 40, Color(0.6, 1.0, 0.7))
		else:
			_label(vb, "Kupaya veda ettin.", 26, Color(1, 0.6, 0.6))
		first = _button(vb, "YENİ KUPA", func():
			GS.cup = Competition.cup_new(me)
			GS.save_career()
			show_page("cup"), 520)
		_button(vb, "KULÜP DEĞİŞTİR", func():
			pick_team = me
			GS.cup = {}
			GS.save_career()
			show_page("cup"), 520)
	else:
		var g := Competition.cup_user_tie(cp)
		if g.is_empty():
			Competition.cup_finish(cp)
			GS.save_career()
			_build_cup()
			return
		_label(vb, Competition.cup_round_name(cp), 30, Color(0.75, 0.85, 1.0))
		_label(vb, "%s\n- %s" % [Teams.get_team(g.home).name, Teams.get_team(g.away).name], 32)
		first = _button(vb, "OYNA", func():
			_start_comp("cup", g.home, g.away, me, "KUPA  •  %s" % Competition.cup_round_name(cp)), 520)
		_button(vb, "SİMÜLE ET", func():
			GS.cup_round()
			show_page("cup"), 520)
		var nb := _button(vb, "KUPADAN ÇEKİL", func(): pass, 520, 64, 26)
		nb.pressed.connect(func():
			if _confirm == "cup":
				GS.cup = {}
				GS.save_career()
				show_page("cup")
			else:
				_confirm = "cup"
				nb.text = "EMİN MİSİN?")
	_button(vb, "GERİ", func(): show_page("main"), 520, 64, 26)
	pg.set_meta("first", first)

func _draw_bracket(c: Control, cp: Dictionary) -> void:
	var font := c.get_theme_default_font()
	var me := int(cp.team)
	var colw := 272.0
	var bw := 254.0
	var bh := 62.0
	var H := c.size.y
	for r in 4:
		var n := 8 >> r
		var title: String = Competition.CUP_ROUNDS[r]
		c.draw_string(font, Vector2(r * colw, 22), title, HORIZONTAL_ALIGNMENT_LEFT, bw, 20, Color(0.6, 0.8, 1.0))
		for i in n:
			var cy := 34.0 + (i + 0.5) * (H - 34.0) / n
			var box := Rect2(Vector2(r * colw, cy - bh * 0.5), Vector2(bw, bh))
			var tie: Array = cp.rounds[r][i] if r < (cp.rounds as Array).size() else []
			var res: Dictionary = cp.results[r][i] if r < (cp.results as Array).size() else {}
			var mine := not tie.is_empty() and (int(tie[0]) == me or int(tie[1]) == me)
			c.draw_rect(box, Color(0.08, 0.12, 0.22, 0.95) if not mine else Color(0.22, 0.18, 0.05, 0.95))
			c.draw_rect(box, Color(1, 0.85, 0.3, 0.9) if mine else Color(1, 1, 1, 0.15), false, 2.0)
			if r < 3:
				var nx := (r + 1) * colw
				var ny := 34.0 + (floori(i / 2.0) + 0.5) * (H - 34.0) / (n * 0.5)
				c.draw_line(Vector2(r * colw + bw, cy), Vector2(nx - 8, cy), Color(1, 1, 1, 0.2), 2.0)
				c.draw_line(Vector2(nx - 8, cy), Vector2(nx - 8, ny), Color(1, 1, 1, 0.2), 2.0)
			for side in 2:
				var y := box.position.y + 25 + side * 28
				var txt := "?"
				var sc := ""
				var col := Color(0.7, 0.75, 0.85)
				if not tie.is_empty():
					var ti := int(tie[side])
					txt = str(Teams.get_team(ti).name)
					col = Color(1, 0.88, 0.35) if ti == me else Color(0.92, 0.94, 1.0)
					if not res.is_empty():
						sc = str(res.score[side])
						if not (res.pens as Array).is_empty():
							sc += " (%d)" % int(res.pens[side])
						if int(res.winner) != ti:
							col = col.darkened(0.5)
				c.draw_string(font, Vector2(box.position.x + 10, y), txt, HORIZONTAL_ALIGNMENT_LEFT, bw - 62, 18, col)
				if sc != "":
					c.draw_string(font, Vector2(box.position.x + bw - 58, y), sc, HORIZONTAL_ALIGNMENT_RIGHT, 50, 18, col)

# ---------------------------------------------------------------- taktik
func _tactic_team() -> int:
	var lg: Dictionary = GS.league
	if not lg.is_empty() and not lg.done:
		return int(lg.team)
	return GS.home_team

func _build_tactics() -> void:
	var pg := _page("tactics")
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 300)
	vb.add_theme_constant_override("separation", 14)
	pg.add_child(vb)
	for k in ["dizilis", "anlayis", "oto"]:
		var key: String = k
		var b := _button(vb, "", func(): _cycle_tactic(key), 700)
		tactic_btns[key] = b
		if not pg.has_meta("first"):
			pg.set_meta("first", b)
	_button(vb, "GERİ", func(): GS.save(); show_page("main"), 700)
	var help := _label(vb, "Diziliş ve oyun anlayışı senin takımına uygulanır;\nmaç içinde DURAKLAT menüsünden de değişir.", 24, Color(1, 1, 1, 0.7))
	help.position.y += 6
	var pp := _panel(pg, Vector2(1000, 250), Vector2(760, 780))
	var pv := VBoxContainer.new()
	pp.add_child(pv)
	var tl := _label(pv, "", 28, Color(1, 0.85, 0.3))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pitch_view = Control.new()
	pitch_view.custom_minimum_size = Vector2(716, 700)
	pv.add_child(pitch_view)
	pitch_view.set_meta("title", tl)
	pitch_view.draw.connect(_draw_pitch)

func _tactic_text(k: String) -> String:
	var tm := Teams.get_team(_tactic_team())
	match k:
		"dizilis":
			return "DİZİLİŞ: " + (GS.user_formation if GS.user_formation != "" else "KULÜBÜN (%s)" % tm.formation)
		"anlayis":
			return "OYUN: " + (str(Teams.STYLES[GS.user_style]).to_upper() if GS.user_style != "" else "KULÜBÜN (%s)" % str(Teams.STYLES.get(tm.style, "Dengeli")).to_upper())
		"oto":
			return "OTOMATİK DEĞİŞİKLİK: " + ("AÇIK" if GS.auto_subs else "KAPALI")
	return k

func _cycle_tactic(k: String) -> void:
	match k:
		"dizilis":
			var fs := [""]
			fs.append_array(Teams.FORMATIONS.keys())
			GS.user_formation = fs[(fs.find(GS.user_formation) + 1) % fs.size()]
		"anlayis":
			var ss := [""]
			ss.append_array(Teams.STYLES.keys())
			GS.user_style = ss[(ss.find(GS.user_style) + 1) % ss.size()]
		"oto":
			GS.auto_subs = not GS.auto_subs
	_refresh_tactics()
	GS.save()

func _refresh_tactics() -> void:
	for k in tactic_btns:
		tactic_btns[k].text = _tactic_text(k)
	if pitch_view:
		(pitch_view.get_meta("title") as Label).text = "İLK 11  •  " + str(Teams.get_team(_tactic_team()).name).to_upper()
		pitch_view.queue_redraw()

func _draw_pitch() -> void:
	var c := pitch_view
	var w := c.size.x
	var h := c.size.y
	var pr := Rect2(Vector2(40, 10), Vector2(w - 80, h - 20))
	for i in 10:
		var sr := Rect2(pr.position + Vector2(0, pr.size.y * i / 10.0), Vector2(pr.size.x, pr.size.y / 10.0))
		c.draw_rect(sr, Color(0.13, 0.4, 0.15) if i % 2 == 0 else Color(0.11, 0.35, 0.13))
	var lc := Color(1, 1, 1, 0.55)
	c.draw_rect(pr, lc, false, 3.0)
	c.draw_line(pr.position + Vector2(0, 0), pr.position + Vector2(pr.size.x, 0), lc, 3.0)
	c.draw_arc(pr.position + Vector2(pr.size.x * 0.5, 0), 70.0, 0.0, PI, 24, lc, 3.0)
	var box := Rect2(pr.position + Vector2(pr.size.x * 0.2, pr.size.y - 150), Vector2(pr.size.x * 0.6, 150))
	c.draw_rect(box, lc, false, 3.0)
	c.draw_rect(Rect2(pr.position + Vector2(pr.size.x * 0.36, pr.size.y - 56), Vector2(pr.size.x * 0.28, 56)), lc, false, 3.0)
	var ti := _tactic_team()
	var sq := Teams.squad(ti, GS.user_formation)
	var kit := Teams.get_team(ti)
	var font := c.get_theme_default_font()
	for i in 11:
		var p: Dictionary = sq[i]
		var sl: Vector2 = p.slot
		var pos := Vector2(pr.position.x + pr.size.x * 0.5 + sl.y * (pr.size.x / 62.0), pr.end.y - 64.0 - (sl.x + 50.0) / 46.0 * (pr.size.y - 140.0))
		var shirt: Color = kit.shirt if p.role != "GK" else Color(0.15, 0.75, 0.25)
		c.draw_circle(pos, 25.0, Color(0, 0, 0, 0.35))
		c.draw_circle(pos, 22.0, shirt)
		c.draw_arc(pos, 22.0, 0.0, TAU, 24, kit.trim, 3.0, true)
		var tc := Color(0.05, 0.05, 0.08) if shirt.v > 0.6 else Color.WHITE
		c.draw_string(font, pos + Vector2(-22, 8), str(p.number), HORIZONTAL_ALIGNMENT_CENTER, 44, 22, tc)
		var parts := str(p.name).split(" ")
		var surname: String = parts[parts.size() - 1]
		c.draw_string_outline(font, pos + Vector2(-70, 46), "%s %d" % [surname, int(p.overall)], HORIZONTAL_ALIGNMENT_CENTER, 140, 18, 5, Color(0, 0, 0, 0.8))
		c.draw_string(font, pos + Vector2(-70, 46), "%s %d" % [surname, int(p.overall)], HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color.WHITE)

# ---------------------------------------------------------------- ayarlar
func _setting_text(k: String) -> String:
	match k:
		"zorluk": return "ZORLUK: " + GS.DIFF_NAMES[GS.difficulty]
		"sure": return "MAÇ SÜRESİ: %d DK" % GS.DURATIONS[GS.duration_idx]
		"kamera": return "KAMERA: " + GS.CAMERA_NAMES[GS.camera_mode]
		"kalite": return "GRAFİK: " + GS.QUALITY_NAMES[GS.quality]
		"saat": return "SAAT: " + ["GÜNDÜZ", "AKŞAM", "GECE"][GS.time_of_day]
		"hava": return "HAVA: " + ["AÇIK", "YAĞMURLU"][GS.weather]
		"yorum": return "SESLİ YORUM: " + ("AÇIK" if GS.commentary_voice else "KAPALI")
	return k

func _build_settings() -> void:
	var pg := _page("settings")
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 290)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	for k in ["zorluk", "sure", "kamera", "kalite", "saat", "hava", "yorum"]:
		var key: String = k
		var b := _button(vb, _setting_text(key), func(): _cycle_setting(key), 680)
		settings_btns[key] = b
		if not pg.has_meta("first"):
			pg.set_meta("first", b)
	_button(vb, "GERİ", func(): GS.save(); show_page("main"), 680)
	# Güncelleme (sahip 2026-12-13: APEX'teki gibi): sağ sütunda, sürüm bilgisiyle
	var vb2 := VBoxContainer.new()
	vb2.position = Vector2(860, 290)
	vb2.add_theme_constant_override("separation", 12)
	pg.add_child(vb2)
	update_btn = _button(vb2, "GÜNCELLEMELERİ DENETLE", func(): updater.check_manual(), 720)
	update_btn.name = "update_btn"
	_label(vb2, "SÜRÜM %s" % GS.VERSION_NAME, 26, Color(0.75, 0.8, 0.9))
	updater = Updater.new()
	add_child(updater)
	updater.closed.connect(func(): if pages["settings"].visible: update_btn.grab_focus())

func _cycle_setting(k: String) -> void:
	match k:
		"zorluk": GS.difficulty = (GS.difficulty + 1) % GS.DIFF_NAMES.size()
		"sure": GS.duration_idx = (GS.duration_idx + 1) % GS.DURATIONS.size()
		"kamera": GS.camera_mode = (GS.camera_mode + 1) % GS.CAMERA_NAMES.size()
		"kalite": GS.quality = (GS.quality + 1) % GS.QUALITY_NAMES.size()
		"saat":
			GS.time_of_day = (GS.time_of_day + 1) % 3
			GS.night = GS.time_of_day == 2
		"hava": GS.weather = (GS.weather + 1) % 2
		"yorum": GS.commentary_voice = not GS.commentary_voice
	settings_btns[k].text = _setting_text(k)
	GS.save()

# ---------------------------------------------------------------- maça geçiş
func _start(demo: bool, save_picks := true) -> void:
	GS.demo = demo
	if not demo and save_picks:
		GS.save()
	# Geçişte yarım çizilmiş kare görünmesin: önce tam siyah yükleme ekranı
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cl.add_child(bg)
	var l := Label.new()
	l.text = "YÜKLENİYOR…"
	l.add_theme_font_size_override("font_size", 44)
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.grow_vertical = Control.GROW_DIRECTION_BOTH
	bg.add_child(l)
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/Match.tscn")

func _process(delta: float) -> void:
	t += delta
	var a := t * 0.06
	cam.position = Vector3(sin(a) * 62.0, 24.0 + sin(t * 0.2) * 3.0, cos(a) * 46.0)
	cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	if updater and updater.is_open():
		return
	if Input.is_action_just_pressed("ui_cancel") and not pages["main"].visible:
		GS.save()
		show_page("teams" if pages["plan"].visible else "main")
