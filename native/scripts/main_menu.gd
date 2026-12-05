extends Node3D
## Ana menü: stadyum arka planı, hızlı maç (takım seçimi), ayarlar, rekorlar. Kol ile tam gezinilir.

var GS: Node
var cam: Camera3D
var ui: Control
var pages := {}
var home_card: Dictionary
var away_card: Dictionary
var settings_btns := {}
var t := 0.0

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

func _button(parent: Control, text: String, cb: Callable, w := 560) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(w, 92)
	b.add_theme_font_size_override("font_size", 36)
	b.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.08, 0.15, 0.88), 16, Color(1, 1, 1, 0.12), 2))
	b.add_theme_stylebox_override("hover", _sb(Color(0.1, 0.25, 0.55, 0.92), 16, Color(1, 1, 1, 0.3), 2))
	b.add_theme_stylebox_override("focus", _sb(Color(0.08, 0.38, 0.9, 0.95), 16, Color(1, 0.85, 0.2), 4))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.1, 0.5, 1.0, 1.0), 16))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _ready() -> void:
	GS = get_node("/root/GameState")
	get_tree().paused = false
	Engine.time_scale = 1.0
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
	shade.color = Color(0.0, 0.02, 0.06, 0.45)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shade)
	var title := _label(ui, "DERBİ", 150, Color(1, 1, 1))
	title.position = Vector2(110, 70)
	title.add_theme_color_override("font_outline_color", Color(0.05, 0.25, 0.8))
	title.add_theme_constant_override("outline_size", 18)
	var sub := _label(ui, "GECE MAÇI  •  FUTBOL", 34, Color(0.6, 0.8, 1.0))
	sub.position = Vector2(120, 250)
	var ver := _label(ui, "v" + GS.VERSION_NAME, 24, Color(1, 1, 1, 0.6))
	ver.anchor_left = 1
	ver.anchor_top = 1
	ver.anchor_right = 1
	ver.anchor_bottom = 1
	ver.offset_left = -160
	ver.offset_top = -60
	_build_main()
	_build_teams()
	_build_settings()
	show_page("main")

func _page(name: String) -> VBoxContainer:
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 360)
	vb.add_theme_constant_override("separation", 18)
	ui.add_child(vb)
	pages[name] = vb
	return vb

func show_page(name: String) -> void:
	for k in pages:
		pages[k].visible = k == name
	var first: Control = pages[name].get_meta("first") if pages[name].has_meta("first") else null
	if first:
		first.grab_focus()

func _build_main() -> void:
	var vb := _page("main")
	var b := _button(vb, "HIZLI MAÇ", func(): show_page("teams"))
	vb.set_meta("first", b)
	_button(vb, "VİTRİN MAÇI (CPU - CPU)", func(): _start(true))
	_button(vb, "AYARLAR", func(): show_page("settings"))
	_button(vb, "ÇIKIŞ", func(): get_tree().quit())
	var rec := _label(vb, "", 28, Color(0.8, 0.88, 1.0))
	rec.text = "Rekor: %d G  %d B  %d M   •   Gol %d - %d" % [GS.wins, GS.draws, GS.losses, GS.goals_for, GS.goals_against]
	var help := _label(vb, "A: Pas  •  B: Şut (basılı = güç)  •  X: Orta/Havadan  •  Y: Ara pas\nRB/RT: Koş  •  LB: Oyuncu değiştir  •  LT+B: Plase  •  Savunma: A baskı, B kayarak", 24, Color(1, 1, 1, 0.7))
	help.position.y += 10

func _team_card(parent: Control, label: String, is_home: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 420)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.05, 0.1, 0.9), 22, Color(1, 1, 1, 0.15), 2))
	parent.add_child(panel)
	var vb := VBoxContainer.new()
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var head := _label(vb, label, 28, Color(0.6, 0.8, 1.0))
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var kit := Control.new()
	kit.custom_minimum_size = Vector2(600, 150)
	vb.add_child(kit)
	var name := _label(vb, "", 42)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _label(vb, "", 26, Color(0.85, 0.9, 1.0))
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 16)
	vb.add_child(hb)
	var card := {"kit": kit, "name": name, "info": info, "home": is_home}
	var prev := _button(hb, "◀", func(): _cycle(card, -1), 140)
	var next := _button(hb, "▶", func(): _cycle(card, 1), 140)
	card["prev"] = prev
	card["next"] = next
	kit.draw.connect(func(): _draw_kit(kit, card))
	return card

func _draw_kit(kit: Control, card: Dictionary) -> void:
	var tm := Teams.get_team(GS.home_team if card.home else GS.away_team)
	var c := Vector2(kit.size.x * 0.5, 75)
	var body := PackedVector2Array([c + Vector2(-60, -60), c + Vector2(-20, -70), c + Vector2(20, -70), c + Vector2(60, -60), c + Vector2(95, -25), c + Vector2(70, 0), c + Vector2(55, -15), c + Vector2(55, 70), c + Vector2(-55, 70), c + Vector2(-55, -15), c + Vector2(-70, 0), c + Vector2(-95, -25)])
	kit.draw_colored_polygon(body, tm.shirt)
	kit.draw_polyline(body + PackedVector2Array([body[0]]), tm.trim, 5.0)
	kit.draw_rect(Rect2(c + Vector2(-55, 30), Vector2(110, 10)), tm.trim)

func _cycle(card: Dictionary, d: int) -> void:
	if card.home:
		GS.home_team = posmod(GS.home_team + d, Teams.count())
	else:
		GS.away_team = posmod(GS.away_team + d, Teams.count())
	_refresh_card(card)

func _refresh_card(card: Dictionary) -> void:
	var tm := Teams.get_team(GS.home_team if card.home else GS.away_team)
	card.name.text = tm.name.to_upper()
	var stars := ""
	for i in 5:
		stars += "★" if tm.rating >= 76 + i * 2.5 else "☆"
	card.info.text = "Güç %d  %s  •  %s" % [tm.rating, stars, tm.formation]
	card.kit.queue_redraw()

func _build_teams() -> void:
	var vb := _page("teams")
	vb.position = Vector2(120, 300)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 60)
	vb.add_child(hb)
	home_card = _team_card(hb, "EV SAHİBİ (SEN)", true)
	away_card = _team_card(hb, "DEPLASMAN (CPU)", false)
	_refresh_card(home_card)
	_refresh_card(away_card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	vb.add_child(row)
	var start := _button(row, "MAÇA BAŞLA", func(): _start(false), 620)
	_button(row, "GERİ", func(): show_page("main"), 300)
	vb.set_meta("first", start)

func _setting_text(k: String) -> String:
	match k:
		"zorluk": return "ZORLUK: " + GS.DIFF_NAMES[GS.difficulty]
		"sure": return "MAÇ SÜRESİ: %d DK" % GS.DURATIONS[GS.duration_idx]
		"kamera": return "KAMERA: " + GS.CAMERA_NAMES[GS.camera_mode]
		"kalite": return "GRAFİK: " + GS.QUALITY_NAMES[GS.quality]
		"zaman": return "SAAT: " + ("GECE" if GS.night else "GÜNDÜZ")
	return k

func _build_settings() -> void:
	var vb := _page("settings")
	for k in ["zorluk", "sure", "kamera", "kalite", "zaman"]:
		var key: String = k
		var b := _button(vb, _setting_text(key), func(): _cycle_setting(key), 640)
		settings_btns[key] = b
		if not vb.has_meta("first"):
			vb.set_meta("first", b)
	_button(vb, "GERİ", func(): GS.save(); show_page("main"), 640)

func _cycle_setting(k: String) -> void:
	match k:
		"zorluk": GS.difficulty = (GS.difficulty + 1) % GS.DIFF_NAMES.size()
		"sure": GS.duration_idx = (GS.duration_idx + 1) % GS.DURATIONS.size()
		"kamera": GS.camera_mode = (GS.camera_mode + 1) % GS.CAMERA_NAMES.size()
		"kalite": GS.quality = (GS.quality + 1) % GS.QUALITY_NAMES.size()
		"zaman": GS.night = not GS.night
	settings_btns[k].text = _setting_text(k)
	GS.save()

func _start(demo: bool) -> void:
	GS.demo = demo
	if not demo:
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
	if pages.has("teams") and pages["teams"].visible:
		var f := get_viewport().gui_get_focus_owner()
		for card in [home_card, away_card]:
			if f == card.prev or f == card.next:
				if Input.is_action_just_pressed("ui_left"):
					pass
	if Input.is_action_just_pressed("ui_cancel") and not pages["main"].visible:
		GS.save()
		show_page("main")
