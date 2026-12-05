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
var pick_team := 0            # lig / kupa için kulüp seçimi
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
	var title := _label(ui, "DERBİ", 130, Color(1, 1, 1))
	title.position = Vector2(110, 50)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.25, 0.8))
	title.add_theme_constant_override("outline_size", 18)
	var sub := _label(ui, "FUTBOL  •  16 KULÜP  •  LİG & KUPA", 30, Color(0.6, 0.8, 1.0))
	sub.position = Vector2(118, 214)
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
func _build_main() -> void:
	var pg := _page("main")
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 300)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	var b := _button(vb, "HIZLI MAÇ", func():
		if GS.match_kind == "penalties":
			GS.match_kind = "friendly"
		show_page("teams"))
	pg.set_meta("first", b)
	_button(vb, "LİG", func(): show_page("league"))
	_button(vb, "KUPA", func(): show_page("cup"))
	_button(vb, "PENALTI ATIŞLARI", func():
		GS.match_kind = "penalties"
		show_page("teams"))
	_button(vb, "VİTRİN MAÇI (CPU - CPU)", func():
		GS.match_kind = "friendly"
		GS.match_title = ""
		_start(true))
	_button(vb, "TAKTİK", func(): show_page("tactics"))
	_button(vb, "AYARLAR", func(): show_page("settings"))
	_button(vb, "ÇIKIŞ", func(): get_tree().quit())
	var p := _panel(pg, Vector2(1120, 300), Vector2(680, 560))
	info_lbl = _label(p, "", 28, Color(0.88, 0.93, 1.0))
	info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_lbl.custom_minimum_size = Vector2(636, 0)

func _refresh_info() -> void:
	if info_lbl == null:
		return
	var s := "KARİYER\n"
	s += "Rekor: %d G  %d B  %d M\nGol: %d - %d\n" % [GS.wins, GS.draws, GS.losses, GS.goals_for, GS.goals_against]
	s += "Kupalar: Lig %d   •   Kupa %d\n\n" % [int(GS.trophies.lig), int(GS.trophies.kupa)]
	var lg: Dictionary = GS.league
	if not lg.is_empty():
		var tm: String = Teams.get_team(int(lg.team)).name
		if lg.done:
			s += "LİG: %s sezonu %d. bitirdi\n" % [tm, Competition.position_of(lg, int(lg.team))]
		else:
			s += "LİG: %s • %d. hafta • %d. sırada\n" % [tm, int(lg.week) + 1, Competition.position_of(lg, int(lg.team))]
	var cp: Dictionary = GS.cup
	if not cp.is_empty():
		var tm2: String = Teams.get_team(int(cp.team)).name
		if cp.done:
			s += "KUPA: şampiyon %s\n" % Teams.get_team(int(cp.champion)).name
		else:
			s += "KUPA: %s • %s\n" % [tm2, Competition.cup_round_name(cp)]
	s += "\nA: Pas  •  B: Şut  •  X: Orta  •  Y: Ara pas\nRB: Koş  •  LB: Oyuncu değiştir  •  LT: Plase / jokey\nR3: Beceri hareketi  •  Savunmada A baskı, B kayarak"
	info_lbl.text = s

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
	var start := _button(row, "MAÇA BAŞLA", func(): _start_quick(), 620)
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
	if Input.is_action_just_pressed("ui_cancel") and not pages["main"].visible:
		GS.save()
		show_page("main")
