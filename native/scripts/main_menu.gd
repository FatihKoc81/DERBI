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
var logo_big: TextureRect
var logo_small: TextureRect
var home_bg: TextureRect
var home_fill: TextureRect
var duo_btn: Button
var duo_panel: PanelContainer
var duo_status: Label
var duo_diag: Label
var duo_diag_elapsed := 0.0
var duo_go: Button
var duo_cancel: Button
# Local selection is a two-seat state machine, never the shared Control focus graph.
var duo_team_ready: Array[bool] = [false, false]
var duo_team_pressed: Array[Dictionary] = [{}, {}]
var duo_team_axis: Array[Dictionary] = [{}, {}]
var duo_team_launching := false
var duo_back_guard := false
var duo_team_hint: Label
var duo_team_start: Button
var duo_team_back: Button
const HOME_W := 1920.0
const HOME_H := 1080.0
const MENU_FONT = preload("res://assets/fonts/InterDisplay-Bold.otf")
const MENU_SUBFONT = preload("res://assets/fonts/InterDisplay-SemiBold.otf")
var home_canvas: Control
var home_brand: Control
var home_atmosphere: Control
var home_intro: Tween
var home_version: Label
var menu_motion_tick := 0.0
var menu_stadium: Node3D
var shade_rect: ColorRect
var hero_root: Node3D
var plan_tab := "mac"
var taktik_don := "main"      # TAKTİK sayfasından dönülecek yer
var squad_team := -1
var squad_view: Control
var cur_page := "main"
var accept_pending := false
var net: Node
var online_status: Label
var online_code: LineEdit
var online_start: Button
var online_home: OptionButton
var online_away: OptionButton

const FONT_BIG := 32

func _sb(c: Color, r := 14, border := Color(0, 0, 0, 0), bw := 0, glow := Color(0, 0, 0, 0), gs := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.anti_aliasing = true
	if bw > 0:
		s.border_color = border
		s.set_border_width_all(bw)
	if gs > 0:
		s.shadow_color = glow
		s.shadow_size = gs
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
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_stylebox_override("normal", _sb(Color(0.04, 0.08, 0.17, 0.86), 14, Color(0.5, 0.7, 1.0, 0.28), 2))
	b.add_theme_stylebox_override("hover", _sb(Color(0.08, 0.2, 0.45, 0.92), 14, Color(0.6, 0.8, 1.0, 0.5), 2))
	b.add_theme_stylebox_override("focus", _sb(Color(0.08, 0.36, 0.88, 0.95), 14, Color(0.7, 0.9, 1.0), 3, Color(0.2, 0.55, 1.0, 0.55), 14))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.1, 0.5, 1.0, 1.0), 14))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.05, 0.06, 0.1, 0.6), 14))
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

## Büyük eylem düğmesi (MAÇA BAŞLA sarı, BAŞLAT mavi, GERİ koyu) + kol tuşu simgesi
func _action_button(parent: Control, text: String, cb: Callable, pos: Vector2, size: Vector2, kind := "yellow", pad := "pad_a") -> Button:
	var b := Button.new()
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.text = "     " + text
	b.add_theme_font_size_override("font_size", 38 if size.y >= 90 else 32)
	var base: Color = {"yellow": Color(1.0, 0.76, 0.08), "blue": Color(0.1, 0.45, 1.0), "green": Color(0.16, 0.68, 0.14), "dark": Color(0.04, 0.07, 0.14, 0.9)}[kind]
	var fc := Color(0.08, 0.06, 0.02) if kind == "yellow" else Color.WHITE
	for st in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(st, fc)
	b.add_theme_stylebox_override("normal", _sb(base.darkened(0.08), 16, base.lightened(0.35), 2))
	b.add_theme_stylebox_override("hover", _sb(base, 16, base.lightened(0.5), 2))
	b.add_theme_stylebox_override("focus", _sb(base.lightened(0.08), 16, Color(1, 1, 1), 4, Color(base, 0.7), 18))
	b.add_theme_stylebox_override("pressed", _sb(base.lightened(0.2), 16))
	b.pressed.connect(cb)
	parent.add_child(b)
	var ic := Control.new()
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2(30, size.y * 0.5 - 22)
	ic.size = Vector2(44, 44)
	b.add_child(ic)
	ic.draw.connect(func(): UiArt.icon(ic, pad, Vector2(22, 22), 42))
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
	net = get_node("/root/OnlineSession")
	if GS.has_meta("online_backup"):
		for k in GS.get_meta("online_backup"):
			GS.set(k, GS.get_meta("online_backup")[k])
		GS.remove_meta("online_backup")
	if net.active: net.leave()
	GS.apply_render_scale(get_viewport())
	get_tree().paused = false
	Engine.time_scale = 1.0
	GS.clear_pair()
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
	menu_stadium = Node3D.new()
	add_child(menu_stadium)
	Stadium.build(menu_stadium, mini(GS.quality, 1))
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 400
	cam.current = true
	add_child(cam)
	var layer := CanvasLayer.new()
	add_child(layer)
	var shade := ColorRect.new()
	shade_rect = shade
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.02, 0.06, 0.5)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	# New original stadium composition. Only the background is a plate; all UI is accessible live controls.
	home_fill = TextureRect.new()
	home_fill.texture = preload("res://assets/menu_2027_stadium.jpg")
	home_fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_fill.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	home_fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	home_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(home_fill)
	home_bg = TextureRect.new()
	home_bg.texture = preload("res://assets/menu_2027_stadium.jpg")
	home_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	home_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	home_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(home_bg)
	get_viewport().size_changed.connect(_layout_home)
	# Menü düzeni 1920 genişliğe göre çizilir; geniş (20:9) ekranda ortalanır
	ui = Control.new()
	ui.anchor_left = 0.5
	ui.anchor_right = 0.5
	ui.anchor_top = 0.0
	ui.anchor_bottom = 1.0
	ui.offset_left = -960
	ui.offset_right = 960
	ui.offset_top = 0
	ui.offset_bottom = 0
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	# Üst bant: büyük DERBİ logosu (ana sayfa ortada), diğer sayfalarda sol üstte küçük logo
	logo_big = TextureRect.new()
	logo_big.texture = load("res://assets/logo_cut.png")
	logo_big.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo_big.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo_big.position = Vector2(700, 0)
	logo_big.size = Vector2(520, 500)
	logo_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(logo_big)
	logo_small = logo_big.duplicate()
	logo_small.position = Vector2(40, 16)
	logo_small.size = Vector2(150, 150)
	ui.add_child(logo_small)
	chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 14)
	chips.anchor_left = 1
	chips.anchor_right = 1
	chips.offset_left = -900
	chips.offset_right = -40
	chips.offset_top = 44
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(chips)
	var ver := _label(ui, "v" + GS.VERSION_NAME, 24, Color(1, 1, 1, 0.6))
	home_version = ver
	ver.anchor_left = 1
	ver.anchor_top = 1
	ver.anchor_right = 1
	ver.anchor_bottom = 1
	ver.offset_left = -160
	ver.offset_top = -60
	_build_main()
	_build_teams()
	_build_forma()
	_page("league")
	_page("cup")
	_page("plan")
	_page("sec")
	_build_tactics()
	_build_settings()
	_page("squad")
	_build_heroes()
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
	if name == "online" and not pages.has("online"):
		_build_online()
	if cur_page == "online" and name != "online" and net and not net.active:
		net.leave()
	if GS.pad_audit_enabled:
		print("DERBI_PAD_MENU page=" + name)
	_confirm = ""
	cur_page = name
	if name == "main":
		_reset_duo_team_selection()
		GS.clear_pair()
		taktik_don = "main"
	match name:
		"league": _build_league()
		"plan": _build_plan()
		"cup": _build_cup()
		"main": _refresh_info()
		"tactics": _refresh_tactics()
		"teams":
			_refresh_teams()
			_duo_team_ui()
		"squad": _build_squad()
		"forma":
			for c: Control in forma_ctl:
				c.queue_redraw()
		"sec": _build_sec()
	for k in pages:
		pages[k].visible = k == name
	if home_bg:
		home_bg.visible = name == "main"
		home_fill.visible = false
	if menu_stadium:
		menu_stadium.visible = name != "main"
	if home_version:
		home_version.visible = name != "main"
	if logo_big:
		logo_big.visible = false
		logo_small.visible = name not in ["main", "teams", "forma", "plan", "squad", "sec"]
		chips.visible = name in ["league", "cup"]
	if name == "main":
		_layout_home()
		_play_home_intro()
	_update_heroes()
	var first: Control = pages[name].get_meta("first") if pages[name].has_meta("first") else null
	if name == "teams" and GS.local_two:
		var focused := get_viewport().gui_get_focus_owner()
		if focused:
			focused.release_focus()
	elif first:
		first.grab_focus()
	if GS.pad_audit_enabled and name == "main" and tiles.has("settings"):
		var p: Vector2 = tiles["settings"].get_global_rect().get_center()
		var vp := get_viewport().get_visible_rect().size
		if vp.x > 0.0 and vp.y > 0.0:
			print("DERBI_SETTINGS_TARGET x=%d y=%d" % [roundi(p.x / vp.x * 10000.0), roundi(p.y / vp.y * 10000.0)])
	if GS.pad_audit_enabled and name == "settings" and update_btn and update_btn.is_visible_in_tree():
		call_deferred("_audit_update_target")
	if GS.pad_audit_enabled and first and first.is_visible_in_tree():
		var center := first.get_global_rect().get_center()
		var area := get_viewport().get_visible_rect().size
		if area.x > 0.0 and area.y > 0.0:
			print("DERBI_PAD_TARGET page=%s x=%d y=%d" % [name, roundi(center.x / area.x * 10000.0), roundi(center.y / area.y * 10000.0)])

# ---------------------------------------------------------------- ana sayfa
func _menu_label(parent: Control, text: String, rect: Rect2, fs: int, col: Color, bold := true, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.add_theme_font_override("font", MENU_FONT if bold else MENU_SUBFONT)
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l

func _home_focus(b: Button, art: Control) -> void:
	art.queue_redraw()
	var focused := b.has_focus()
	b.z_index = 5 if focused else 0
	if b.has_meta("focus_tween"):
		var previous: Tween = b.get_meta("focus_tween")
		if previous and previous.is_running():
			previous.kill()
	var target := Vector2.ONE * (1.045 if focused else 1.0)
	if GS.quality == 0:
		b.scale = target
		return
	var tw := create_tween()
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", target, 0.16)
	b.set_meta("focus_tween", tw)

func _tile(parent: Control, pos: Vector2, size: Vector2, title: String, accent: Color, icon: String, cb: Callable, tsize := 36) -> Button:
	var pill := size.y < 120
	var b := Button.new()
	b.name = "home_" + icon
	b.position = pos
	b.size = size
	b.custom_minimum_size = size
	b.pivot_offset = size * 0.5
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = title
	for mode in ["normal", "hover", "focus", "pressed", "disabled"]:
		b.add_theme_stylebox_override(mode, StyleBoxEmpty.new())
	b.pressed.connect(cb)
	parent.add_child(b)
	var art := Control.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.show_behind_parent = true
	b.add_child(art)
	art.draw.connect(func(): _tile_art(art, icon, accent, b.has_focus(), pill, b.is_hovered()))
	b.focus_entered.connect(func(): _home_focus(b, art))
	b.focus_exited.connect(func(): _home_focus(b, art))
	b.mouse_entered.connect(art.queue_redraw)
	b.mouse_exited.connect(art.queue_redraw)
	var title_rect := Rect2(78, 0, size.x - 86, size.y) if pill else Rect2(14, size.y - 98, size.x - 28, 49)
	var heading := _menu_label(b, title, title_rect, tsize, Color(0.97, 0.98, 1), true, HORIZONTAL_ALIGNMENT_CENTER)
	var st := _menu_label(b, "", Rect2(13, size.y - 47, size.x - 26, 30), 22, Color(0.73, 0.83, 0.92), false)
	st.visible = not pill
	b.set_meta("status", st)
	b.set_meta("art", art)
	b.set_meta("title", heading)
	tiles[icon] = b
	return b

func _tile_art(c: Control, icon: String, accent: Color, focused: bool, pill: bool, hovered: bool) -> void:
	var w := c.size.x
	var h := c.size.y
	var highlighted := focused or hovered
	var r := Rect2(Vector2.ZERO, c.size)
	var top := Color(accent.lerp(Color(0.025, 0.06, 0.10), 0.55 if highlighted else 0.75), 0.98)
	var bottom := Color(accent.lerp(Color(0.012, 0.025, 0.045), 0.92), 0.99)
	var edge := Color(accent.lightened(0.45), 0.96 if highlighted else 0.55)
	if focused:
		# Stacked translucent rims produce a glow without post-processing.
		for k in range(3, 0, -1):
			var rim := UiArt.rrect(r.grow(k * 3.0), 18 + k * 3.0)
			c.draw_polyline(rim + PackedVector2Array([rim[0]]), Color(accent.lightened(0.35), 0.10 + (3 - k) * 0.04), 4, true)
	UiArt.glass(c, r, 18, top, bottom, edge, 3.0 if highlighted else 1.6)
	if pill:
		var ip := Vector2(46, h * 0.5)
		if icon == "online":
			# Original globe icon: same pill as every other button, no fake status.
			c.draw_arc(ip, 22, 0, TAU, 36, accent.lightened(0.45), 3.0, true)
			c.draw_arc(ip, 11, -PI * 0.5, PI * 0.5, 18, accent.lightened(0.45), 3.0, true)
			c.draw_arc(ip, 11, PI * 0.5, PI * 1.5, 18, accent.lightened(0.45), 3.0, true)
			c.draw_line(ip + Vector2(-21,0), ip + Vector2(21,0), accent.lightened(0.45), 2.6, true)
		else:
			UiArt.icon(c, icon, ip, 42, accent.lightened(0.4))
		c.draw_line(Vector2(80, 18), Vector2(80, h - 18), Color(accent, 0.25), 1.7, true)
	else:
		var ip := Vector2(w * 0.5, 78)
		if focused:
			c.draw_circle(ip, 62, Color(accent, 0.11))
		c.draw_circle(ip, 50, Color(accent, 0.14))
		c.draw_arc(ip, 49, 0, TAU, 48, Color(accent.lightened(0.35), 0.45), 2, true)
		c.draw_arc(ip, 54, PI * 0.18, PI * 0.82, 20, Color(accent.lightened(0.5), 0.95 if focused else 0.4), 3, true)
		UiArt.icon(c, "ball" if icon == "quick" else icon, ip, 66, accent.lightened(0.55))
		c.draw_rect(Rect2(23, h - 112, w - 46, 1), Color(accent, 0.28))
		# Number-free corner accent and selected chevron.
		c.draw_line(Vector2(20, 17), Vector2(47, 17), Color(accent.lightened(0.4), 0.85), 3.5, true)
		c.draw_line(Vector2(20, 17), Vector2(20, 29), Color(accent.lightened(0.4), 0.85), 3.5, true)
		if focused:
			c.draw_colored_polygon(PackedVector2Array([Vector2(w-36,19),Vector2(w-16,19),Vector2(w-16,39)]), Color(accent.lightened(0.67), 0.95))
	if focused:
		c.draw_rect(Rect2(w*0.25, h-5, w*0.5, 3), accent.lightened(0.45))

func _draw_home_atmosphere() -> void:
	if not home_atmosphere or GS.quality == 0:
		return
	# Thin dust/confetti moving slowly. 2D only, 12 Hz, tiny draw count.
	for j in range(16 if GS.quality > 1 else 8):
		var x := fmod(82.0 + j * 251.3 + t * (4.0 + j % 3), HOME_W)
		var y := 155.0 + fmod(j * 71.7 + t * (7.0 + j % 5), 330.0)
		var opacity := 0.10 + 0.12 * (sin(t * 0.41 + j) + 1.0) * 0.5
		var col := Color(0.60, 0.81, 1.0, opacity) if j % 2 == 0 else Color(1.0, 0.72, 0.43, opacity)
		home_atmosphere.draw_circle(Vector2(x, y), 1.5 + float(j % 3) * 0.5, col)

func _play_home_intro() -> void:
	if not home_brand:
		return
	if home_intro and home_intro.is_running():
		home_intro.kill()
	home_brand.scale = Vector2.ONE
	home_brand.modulate = Color.WHITE
	if GS.quality == 0:
		return
	home_brand.scale = Vector2.ONE * 0.96
	home_brand.modulate.a = 0.45
	home_intro = create_tween().set_parallel()
	home_intro.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	home_intro.tween_property(home_brand, "scale", Vector2.ONE, 0.26)
	home_intro.tween_property(home_brand, "modulate:a", 1.0, 0.26)

func _build_home_brand(parent: Control) -> void:
	home_brand = Control.new()
	home_brand.position = Vector2(728, 37)
	home_brand.size = Vector2(464, 400)
	home_brand.pivot_offset = home_brand.size * 0.5
	home_brand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(home_brand)
	var crest := TextureRect.new()
	crest.texture = preload("res://assets/menu_2027_crest.svg")
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_brand.add_child(crest)
	_menu_label(home_brand, "DERBİ", Rect2(73, 188, 318, 68), 82, Color(0.98, 0.99, 1.0))
	_menu_label(home_brand, "FUTBOL OYUNU", Rect2(82, 259, 300, 31), 25, Color(0.88, 0.91, 0.96), false)
	_menu_label(home_brand, "FK GAME", Rect2(142, 310, 180, 27), 25, Color(0.88, 0.72, 0.39))

func _build_main() -> void:
	var pg := _page("main")
	home_canvas = Control.new()
	home_canvas.name = "home_canvas"
	home_canvas.size = Vector2(HOME_W, HOME_H)
	home_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(home_canvas)
	home_atmosphere = Control.new()
	home_atmosphere.size = home_canvas.size
	home_atmosphere.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_canvas.add_child(home_atmosphere)
	home_atmosphere.draw.connect(_draw_home_atmosphere)
	_build_home_brand(home_canvas)
	_menu_label(home_canvas, "FK GAME  /  FUTBOL", Rect2(75, 48, 530, 38), 23, Color(0.72, 0.82, 0.94), false, HORIZONTAL_ALIGNMENT_LEFT)
	_menu_label(home_canvas, "SAHAYA ÇIK", Rect2(71, 441, 990, 52), 39, Color(0.97, 0.98, 1.0), true, HORIZONTAL_ALIGNMENT_LEFT)
	_menu_label(home_canvas, "OYUN MODUNU SEÇ", Rect2(1180, 449, 669, 34), 22, Color(0.78, 0.83, 0.90), false, HORIZONTAL_ALIGNMENT_RIGHT)
	var y0 := 510.0
	var th := 256.0
	var w := 338.0
	var step := 360.0
	var x0 := 71.0
	var quick := _tile(home_canvas, Vector2(x0, y0), Vector2(w, th), "HIZLI MAÇ", Color("#499bff"), "quick", func():
		if GS.match_kind == "penalties":
			GS.match_kind = "friendly"
		show_page("teams"), 38)
	pg.set_meta("first", quick)
	var online := _tile(home_canvas, Vector2(1582, 43), Vector2(268, 82), "ONLINE", Color("#45d5b5"), "online", func(): show_page("online"), 32)
	online.name = "online_button"
	_tile(home_canvas, Vector2(x0 + step, y0), Vector2(w, th), "LİG", Color("#54ca89"), "league", func(): show_page("league"), 38)
	_tile(home_canvas, Vector2(x0 + step * 2, y0), Vector2(w, th), "KUPA", Color("#f7c05a"), "cup", func(): show_page("cup"), 38)
	_tile(home_canvas, Vector2(x0 + step * 3, y0), Vector2(w, th), "PENALTILAR", Color("#f36c79"), "pens", func():
		GS.match_kind = "penalties"
		show_page("teams"), 34)
	_tile(home_canvas, Vector2(x0 + step * 4, y0), Vector2(w, th), "VİTRİN MAÇI", Color("#a39af8"), "demo", func():
		GS.match_kind = "friendly"
		GS.match_title = ""
		_start(true), 34)
	var bw := 338.0
	var bx := (HOME_W - 4 * bw - 3 * 22.0) * 0.5
	var by := 808.0
	_tile(home_canvas, Vector2(bx, by), Vector2(bw, 92), "TAKTİK", Color("#78abf6"), "tactics", func(): show_page("tactics"), 30)
	_tile(home_canvas, Vector2(bx + bw + 22, by), Vector2(bw, 92), "KADRO", Color("#78abf6"), "squad", func():
		squad_team = _tactic_team()
		show_page("squad"), 30)
	_tile(home_canvas, Vector2(bx + (bw + 22) * 2, by), Vector2(bw, 92), "AYARLAR", Color("#a6b9d5"), "settings", func(): show_page("settings"), 30)
	_tile(home_canvas, Vector2(bx + (bw + 22) * 3, by), Vector2(bw, 92), "ÇIKIŞ", Color("#e28186"), "exit", func(): get_tree().quit(), 30)
	# Explicit gamepad / keyboard / TV arrows. Navigation never relies on changing size.
	var nb := {"quick": ["quick", "league", "online", "tactics"], "league": ["quick", "cup", "online", "tactics"], "cup": ["league", "pens", "online", "squad"],
		"pens": ["cup", "demo", "online", "settings"], "demo": ["pens", "demo", "online", "exit"],
		"tactics": ["tactics", "squad", "quick", "tactics"], "squad": ["tactics", "settings", "cup", "squad"], "settings": ["squad", "exit", "pens", "settings"], "exit": ["settings", "exit", "demo", "exit"],
		"online": ["online", "online", "online", "demo"]}
	for k in nb:
		var tb: Button = tiles[k]
		var arr: Array = nb[k]
		tb.focus_neighbor_left = tb.get_path_to(tiles[arr[0]])
		tb.focus_neighbor_right = tb.get_path_to(tiles[arr[1]])
		tb.focus_neighbor_top = tb.get_path_to(tiles[arr[2]])
		tb.focus_neighbor_bottom = tb.get_path_to(tiles[arr[3]])
	# Keep prior quick->online and online->quick navigation intact.
	online.focus_neighbor_bottom = online.get_path_to(quick)
	var footer := Control.new()
	footer.position = Vector2(71, 962)
	footer.size = Vector2(1778, 58)
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	home_canvas.add_child(footer)
	footer.draw.connect(func():
		footer.draw_line(Vector2(0, 0), Vector2(1778, 0), Color(0.52,0.69,0.88,0.3), 1.0, true)
		UiArt.icon(footer, "pad_a", Vector2(19, 33), 30)
		UiArt.icon(footer, "pad_b", Vector2(280, 33), 30))
	_menu_label(footer, "SEÇ / ONAYLA", Rect2(42, 10, 205, 44), 19, Color(0.8, 0.88, 0.96), false, HORIZONTAL_ALIGNMENT_LEFT)
	_menu_label(footer, "GERİ", Rect2(302, 10, 100, 44), 19, Color(0.8, 0.88, 0.96), false, HORIZONTAL_ALIGNMENT_LEFT)
	_menu_label(footer, "v" + GS.VERSION_NAME, Rect2(1570, 10, 208, 44), 19, Color(0.72, 0.79, 0.88), false, HORIZONTAL_ALIGNMENT_RIGHT)
	info_lbl = _label(home_canvas, _controls_line(), 21, Color.WHITE)
	info_lbl.visible = false

func _layout_home() -> void:
	if not home_canvas:
		return
	var vs := get_viewport().get_visible_rect().size
	var sc := minf(vs.x / HOME_W, vs.y / HOME_H)
	# ui is a fixed 1920-wide central layer; only the home canvas is scaled.
	home_canvas.scale = Vector2.ONE * sc
	home_canvas.position = Vector2((1920.0 - HOME_W * sc) * 0.5, (vs.y - HOME_H * sc) * 0.5)

func _chip(text: String, col: Color) -> void:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.03, 0.06, 0.14, 0.85), 30, col, 2)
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
	tiles["quick"].get_meta("status").text = "Hemen sahaya çık"
	var lg: Dictionary = GS.league
	var ls := "Kendi liginde sezon"
	if not lg.is_empty():
		var tm: String = Teams.get_team(int(lg.team)).short
		ls = ("%s sezonu %d. bitirdi" % [tm, Competition.position_of(lg, int(lg.team))]) if lg.done else ("%s - %d. Hafta - %d. Sıra" % [tm, int(lg.week) + 1, Competition.position_of(lg, int(lg.team))])
	tiles["league"].get_meta("status").text = ls
	var cp: Dictionary = GS.cup
	var cs := "Eleme Usulü Turnuva"
	if not cp.is_empty():
		cs = ("Şampiyon: %s" % Teams.get_team(int(cp.champion)).short) if cp.done else ("%s - %s" % [Teams.get_team(int(cp.team)).short, Competition.cup_round_name(cp).to_upper()])
	tiles["cup"].get_meta("status").text = cs
	tiles["pens"].get_meta("status").text = "Penaltı atışları"
	tiles["demo"].get_meta("status").text = "CPU - CPU maçı izle"
	tiles["quick"].queue_redraw()
	for k in tiles:
		for ch in tiles[k].get_children():
			if ch is Control and not (ch is Label):
				ch.queue_redraw()

# ---------------------------------------------------------------- forma çizimi
# ---------------------------------------------------------------- forma seçimi (3.36)
var forma_ctl: Array = [null, null]
func _build_forma() -> void:
	var pg := _page("forma")
	_ust_yazi(pg, "HIZLI MAÇ", "Formaları seç")
	for i in 2:
		var yan: int = i
		var c := Control.new()
		c.position = Vector2(470 if i == 0 else 970, 300)
		c.size = Vector2(480, 420)
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pg.add_child(c)
		forma_ctl[i] = c
		c.draw.connect(func(): _forma_ciz(c, yan))
		for d in [-1, 1]:
			var yon: int = d
			var b := _button(pg, "◀" if d < 0 else "▶", func(): _forma_degis(yan, yon), 64, 96, 32)
			b.position = c.position + Vector2(-6 if d < 0 else 422, 150)
			b.size = Vector2(64, 96)
			pg.set_meta("ok%d%d" % [i, maxi(d, 0)], b)
	var go := _action_button(pg, "DEVAM", func():
		if GS.match_kind == "penalties":
			_start_quick()
		else:
			plan_tab = "mac"
			show_page("plan"), Vector2(600, 850), Vector2(440, 100), "green", "pad_a")
	var back := _action_button(pg, "GERİ", func(): show_page("teams"), Vector2(1070, 850), Vector2(250, 100), "dark", "pad_b")
	go.focus_neighbor_right = go.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(go)
	go.focus_neighbor_top = go.get_path_to(pg.get_meta("ok01"))
	back.focus_neighbor_top = back.get_path_to(pg.get_meta("ok11"))
	pg.set_meta("first", go)

func _forma_no(yan: int) -> int:
	if GS.formalar[yan] >= 0:
		return GS.formalar[yan]
	var k: Dictionary = GS.maclik_formalar()[yan]
	return 2 if k.get("kit_third", false) else (1 if k.get("kit_away", false) else 0)

func _forma_degis(yan: int, d: int) -> void:
	GS.formalar[yan] = posmod(_forma_no(yan) + d, 3)
	for c: Control in forma_ctl:
		c.queue_redraw()
	_update_heroes()

func _forma_ciz(c: Control, yan: int) -> void:
	var ti: int = GS.home_team if yan == 0 else GS.away_team
	var n := _forma_no(yan)
	var f := ThemeDB.fallback_font
	var w := c.size.x
	c.draw_string(f, Vector2(0, 30), Teams.ad_buyuk(ti), HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color.WHITE)
	c.draw_string(f, Vector2(0, 66), str(Teams.FORMA_ADI[n]) + " forması" if n != 2 else "Üçüncü forma", HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color(0.35, 0.92, 0.85))
	for d in [-1, 1, 0]:
		var k := Teams.forma(ti, posmod(n + d, 3))
		if d == 0:
			k = GS.maclik_formalar()[yan]
		var o := 0.92 if d == 0 else 0.55
		c.draw_set_transform(Vector2(w * 0.5 + d * 122.0, 200.0), 0.0, Vector2(o, o))
		_draw_kit_at(c, Vector2.ZERO, k)
	c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for d in 3:
		c.draw_rect(Rect2(w * 0.5 - 63 + d * 44, 352, 38, 5), Color(0.35, 0.92, 0.85) if d == n else Color(1, 1, 1, 0.28))
	var fl: Array = GS.maclik_formalar()
	if yan == 1 and Teams.forma_karisir(fl[0], fl[1]):
		c.draw_string(f, Vector2(-240, 408), "Bu iki forma sahada birbirine karışır", HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color(1, 0.8, 0.3))

## Sol üst başlık: küçük monogram, bölüm adı ve sayfa
func _ust_yazi(pg: Control, bolum: String, sayfa: String) -> void:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.position = Vector2(-40, 34)
	c.size = Vector2(900, 70)
	pg.add_child(c)
	c.draw.connect(func():
		var f := ThemeDB.fallback_font
		for i in 2:
			var x := 4.0 + i * 24.0
			c.draw_colored_polygon(PackedVector2Array([Vector2(x + 16, 4), Vector2(x + 34, 4), Vector2(x + 18, 48), Vector2(x, 48)]), Color(0.35, 0.92, 0.85) if i == 0 else Color.WHITE)
		c.draw_string(f, Vector2(82, 40), bolum, HORIZONTAL_ALIGNMENT_LEFT, -1, 36, Color.WHITE)
		var bw := f.get_string_size(bolum, HORIZONTAL_ALIGNMENT_LEFT, -1, 36).x
		c.draw_line(Vector2(100 + bw, 8), Vector2(100 + bw, 46), Color(1, 1, 1, 0.55), 3)
		c.draw_string(f, Vector2(120 + bw, 39), sayfa, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color(1, 1, 1, 0.8)))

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
func _team_card(parent: Control, head_text: String, getter: Callable, cycler: Callable, w := 620, form_cycler := Callable(), yan := -1, tus := "") -> Dictionary:
	# Cam kulüp kartı: arma, ad, yıldızlar, GÜÇ, HÜC/ORT/DEF, diziliş (◀ ▶ yalnız kullanıcı takımı), kenarlarda kulüp değiştirme okları.
	var h := 600.0
	var box := Control.new()
	box.custom_minimum_size = Vector2(w, h)
	box.size = Vector2(w, h)
	parent.add_child(box)
	var card := {"box": box, "get": getter, "head": head_text, "w": w}
	box.draw.connect(func(): _draw_team_card(card))
	var arrow := func(txt: String, x: float, d: int) -> Button:
		var b := _button(box, txt, func():
			cycler.call(d)
			_refresh_card(card), 60, 110, 36)
		b.position = Vector2(x, 210)
		b.size = Vector2(60, 110)
		return b
	card["prev"] = arrow.call("◀", -30, -1)
	card["next"] = arrow.call("▶", w - 30, 1)
	if yan >= 0:
		# Ülke, lig ve takım seçme ekranını açar (kolda X / Y; bkz. _sec_ac)
		var sb := _button(box, ("      " if tus != "" else "") + "TAKIM DEĞİŞTİR", func(): _sec_ac(yan), 330, 62, 26)
		sb.position = Vector2((w - 330) * 0.5, 52)
		sb.size = Vector2(330, 62)
		card["sec"] = sb
		if tus != "":
			var ic := Control.new()
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.position = Vector2(14, 11)
			ic.size = Vector2(40, 40)
			sb.add_child(ic)
			ic.draw.connect(func(): UiArt.icon(ic, tus, Vector2(20, 20), 38))
	if form_cycler.is_valid():
		var fp := _button(box, "◀", func():
			form_cycler.call(-1)
			_refresh_card(card), 64, 56, 28)
		fp.position = Vector2(w * 0.5 - 170, h - 84)
		var fn := _button(box, "▶", func():
			form_cycler.call(1)
			_refresh_card(card), 64, 56, 28)
		fn.position = Vector2(w * 0.5 + 106, h - 84)
		card["fprev"] = fp
		card["fnext"] = fn
	return card

func _draw_team_card(card: Dictionary) -> void:
	var c: Control = card.box
	var gi: Array = card.get.call()
	var ti: int = gi[0]
	var kit: Dictionary = gi[1]
	var form: String = gi[2] if gi.size() > 2 else str(Teams.get_team(ti).formation)
	var tm := Teams.get_team(ti)
	var w := c.size.x
	var h := c.size.y
	var acc: Color = kit.shirt if kit.shirt.v > 0.25 else kit.get("shirt2", kit.trim)
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_colored_polygon(UiArt.rrect(r.grow(10), 34), Color(acc, 0.16))
	UiArt.glass(c, r, 26, Color(acc.darkened(0.45), 0.86), Color(0.02, 0.04, 0.1, 0.92), acc.lightened(0.35), 3.0)
	var f := ThemeDB.fallback_font
	c.draw_string(f, Vector2(0, 38), card.head, HORIZONTAL_ALIGNMENT_CENTER, w, 24, Color(0.75, 0.85, 1.0))
	UiArt.crest(c, Vector2(w * 0.5, 192 if card.has("sec") else 150), 138 if card.has("sec") else 170, ti)
	var nm := Teams.ad_buyuk(ti)
	var ns := _sigan(f, nm, w - 60.0, 40)
	c.draw_string_outline(f, Vector2(0, 302), nm, HORIZONTAL_ALIGNMENT_CENTER, w, ns, 8, Color(0, 0, 0, 0.7))
	c.draw_string(f, Vector2(0, 302), nm, HORIZONTAL_ALIGNMENT_CENTER, w, ns, Color.WHITE)
	_lig_satiri(c, ti, Vector2(w * 0.5, 328), 21)
	var ovr := Teams.team_overall(ti)
	UiArt.stars(c, Vector2(w * 0.5 - 72, 363), 14, ovr)
	c.draw_string(f, Vector2(w * 0.5 + 44, 374), "GÜÇ  %d" % ovr, HORIZONTAL_ALIGNMENT_LEFT, 200, 30, Color(1, 0.9, 0.55))
	var lr := line_ratings(Teams.squad(ti, form))
	var labels := ["HÜC", "ORT", "DEF"]
	for i in 3:
		var x := w * 0.5 + (i - 1) * 120.0
		c.draw_string(f, Vector2(x - 60, 418), labels[i], HORIZONTAL_ALIGNMENT_CENTER, 120, 20, Color(0.7, 0.8, 0.95))
		c.draw_string(f, Vector2(x - 60, 456), str(lr[i]), HORIZONTAL_ALIGNMENT_CENTER, 120, 34, Color.WHITE)
	c.draw_line(Vector2(w * 0.5 - 60, 400), Vector2(w * 0.5 - 60, 462), Color(1, 1, 1, 0.15), 2)
	c.draw_line(Vector2(w * 0.5 + 60, 400), Vector2(w * 0.5 + 60, 462), Color(1, 1, 1, 0.15), 2)
	var fr := Rect2(w * 0.5 - 180, h - 92, 360, 72)
	UiArt.glass(c, fr, 14, Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.5), Color(1, 1, 1, 0.12))
	c.draw_string(f, Vector2(fr.position.x, fr.position.y + 34), form, HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 32, Color.WHITE)
	c.draw_string(f, Vector2(fr.position.x, fr.position.y + 62), str(Teams.STYLES.get(tm.style, "Dengeli")) if not card.has("fprev") else _style_name(ti), HORIZONTAL_ALIGNMENT_CENTER, fr.size.x, 18, Color(0.7, 0.8, 0.95))

## Yazının sığdığı en büyük punto
func _sigan(f: Font, yazi: String, w: float, punto: int) -> int:
	return clampi(int(punto * w / maxf(1.0, f.get_string_size(yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, punto).x)), 14, punto)

## Bayrak + "Türkiye  •  Süper Lig" (ortalanmış)
func _lig_satiri(c: Control, ti: int, orta: Vector2, punto: int) -> void:
	var f := ThemeDB.fallback_font
	var yazi := Ligler.lig_adi(ti)
	var yw := f.get_string_size(yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, punto).x
	var x := orta.x - (yw + punto * 1.9) * 0.5
	UiArt.bayrak(c, Rect2(x, orta.y - punto * 0.5, punto * 1.5, punto), Ligler.ulkeler[int(Ligler.lig_of(ti).ulke)].bayrak)
	c.draw_string(f, Vector2(x + punto * 1.9, orta.y + punto * 0.36), yazi, HORIZONTAL_ALIGNMENT_LEFT, -1, punto, Color(0.75, 0.87, 1.0))

func _style_name(ti: int) -> String:
	if GS.user_style != "" and GS.user_style != "club":
		return str(Teams.STYLES.get(GS.user_style, "Dengeli"))
	return str(Teams.STYLES.get(Teams.get_team(ti).style, "Dengeli"))

func _user_form(ti: int) -> String:
	return GS.user_formation if Teams.FORMATIONS.has(GS.user_formation) else str(Teams.get_team(ti).formation)

func _cycle_user_form(d: int) -> void:
	var fs := [""]
	fs.append_array(Teams.FORMATIONS.keys())
	GS.user_formation = fs[posmod(fs.find(GS.user_formation) + d, fs.size())]
	if tactic_btns.has("dizilis"):
		_refresh_tactics()

func _refresh_card(card: Dictionary) -> void:
	card.box.queue_redraw()
	_update_heroes()

# ---------------------------------------------------------------- hızlı maç / penaltı
func _build_teams() -> void:
	var pg := _page("teams")
	_ust_yazi(pg, "HIZLI MAÇ", "Takımları seç")
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(holder)
	home_card = _team_card(holder, "EV SAHİBİ (SEN)", func(): return [GS.home_team, GS.maclik_formalar()[0], _user_form(GS.home_team)],
		func(d: int): _takim_ver(0, Ligler.kaydir(GS.home_team, d)); _refresh_card(away_card), 540,
		func(d: int): _cycle_user_form(d), 0, "pad_x")
	away_card = _team_card(holder, "DEPLASMAN (CPU)", func(): return [GS.away_team, GS.maclik_formalar()[1]],
		func(d: int): _takim_ver(1, Ligler.kaydir(GS.away_team, d)), 540, Callable(), 1, "pad_y")
	home_card.box.size = Vector2(540, 600)
	home_card.box.position = Vector2(330, 100)
	away_card.box.position = Vector2(1050, 100)
	var vs := Control.new()
	vs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vs.position = Vector2(910, 330)
	vs.size = Vector2(100, 100)
	pg.add_child(vs)
	vs.draw.connect(func():
		var f := ThemeDB.fallback_font
		vs.draw_string_outline(f, Vector2(-10, 70), "VS", HORIZONTAL_ALIGNMENT_CENTER, 120, 76, 14, Color(0.1, 0.05, 0, 0.85))
		vs.draw_string(f, Vector2(-10, 70), "VS", HORIZONTAL_ALIGNMENT_CENTER, 120, 76, Color(1, 0.8, 0.2)))
	var ow := 330.0
	var ox := (1920.0 - 3 * ow - 2 * 22.0) * 0.5
	var i := 0
	for k in ["tur", "saat", "hava"]:
		var key: String = k
		var b := _button(pg, "", func(): _cycle_opt(key), ow, 76, 26)
		b.position = Vector2(ox + i * (ow + 22), 736)
		b.size = Vector2(ow, 76)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var ic := Control.new()
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.position = Vector2(14, 14)
		ic.size = Vector2(48, 48)
		b.add_child(ic)
		ic.draw.connect(func(): UiArt.icon(ic, _opt_icon(key), Vector2(24, 24), 40, Color(1, 0.85, 0.35)))
		b.set_meta("icon", ic)
		opt_btns[key] = b
		i += 1
	var start := _action_button(pg, "DEVAM", func():
		if not GS.local_two:
			show_page("forma"), Vector2(560, 850), Vector2(520, 100), "green", "pad_a")
	var back := _action_button(pg, "GERİ", func():
		if GS.local_two:
			_duo_team_exit()
		else:
			show_page("main"), Vector2(1110, 850), Vector2(250, 100), "dark", "pad_b")
	pg.set_meta("first", start)
	duo_team_start = start
	duo_team_back = back
	duo_team_hint = _label(pg, "", 24, Color(0.77, 0.9, 1.0))
	duo_team_hint.position = Vector2(230, 704)
	duo_team_hint.size = Vector2(1460, 30)
	duo_team_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	duo_team_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	duo_team_hint.visible = false
	GS.pad_pair_changed.connect(_duo_team_connection)
	start.focus_neighbor_right = start.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(start)
	start.focus_neighbor_top = start.get_path_to(opt_btns["saat"])
	# Kolla her düğmeye ulaşılsın: ayarlar -> diziliş okları -> takım okları -> TAKIM DEĞİŞTİR (iki kart yan yana)
	var h := home_card
	var a := away_card
	_komsu(opt_btns["tur"], h.fprev, null, null, opt_btns["saat"])
	_komsu(opt_btns["saat"], h.next, start, opt_btns["tur"], opt_btns["hava"])
	_komsu(opt_btns["hava"], a.next, back, opt_btns["saat"], null)
	_komsu(h.fprev, h.prev, opt_btns["tur"], null, h.fnext)
	_komsu(h.fnext, h.next, opt_btns["saat"], h.fprev, a.prev)
	_komsu(h.prev, h.sec, h.fprev, null, h.next)
	_komsu(h.next, h.sec, h.fnext, h.prev, a.prev)
	_komsu(a.prev, a.sec, opt_btns["hava"], h.next, a.next)
	_komsu(a.next, a.sec, opt_btns["hava"], a.prev, null)
	_komsu(h.sec, null, h.next, h.prev, a.sec)
	_komsu(a.sec, null, a.prev, h.sec, a.next)

## Kol gezinmesi: üst, alt, sol, sağ komşu (null: olduğu yerde kalır)
func _komsu(b: Control, ust: Control, alt: Control, sol: Control, sag: Control) -> void:
	b.focus_neighbor_top = b.get_path_to(ust if ust else b)
	b.focus_neighbor_bottom = b.get_path_to(alt if alt else b)
	b.focus_neighbor_left = b.get_path_to(sol if sol else b)
	b.focus_neighbor_right = b.get_path_to(sag if sag else b)

# Gamepad Plus: controller 1 owns the left card, controller 2 the right.
# The regular quick match and country/team browser keep their original focus navigation.
func _reset_duo_team_selection() -> void:
	duo_team_ready = [false, false]
	duo_team_pressed = [{}, {}]
	duo_team_axis = [{}, {}]
	duo_team_launching = false

func _duo_team_ui() -> void:
	if home_card.is_empty() or not is_instance_valid(duo_team_start):
		return
	var active: bool = GS.local_two and cur_page == "teams"
	for side in 2:
		var card: Dictionary = home_card if side == 0 else away_card
		var ready: bool = active and duo_team_ready[side]
		var connected: bool = GS.pad_seat_ready(side) if active else true
		card.head = ("%d. OYUNCU • %s" % [side + 1, "SOL" if side == 0 else "SAĞ"]) if active else ("EV SAHİBİ (SEN)" if side == 0 else "DEPLASMAN (CPU)")
		for key in ["prev", "next", "sec", "fprev", "fnext"]:
			if not card.has(key):
				continue
			var b: Button = card[key]
			b.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
			b.disabled = active and (not connected or (ready and key != "sec"))
			if key in ["fprev", "fnext"]:
				b.visible = not active
			if key == "sec":
				b.text = ("✓ HAZIR • B İPTAL" if ready else ("A • HAZIR OL" if connected else "KOL BEKLENİYOR")) if active else "      TAKIM DEĞİŞTİR"
				b.add_theme_color_override("font_color", Color(0.55, 1.0, 0.65) if ready else Color.WHITE)
				for icon in b.get_children():
					if icon is Control:
						icon.visible = not active
		_refresh_card(card)
	for b in opt_btns.values():
		b.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
		b.disabled = active and (duo_team_ready[0] or duo_team_ready[1])
	duo_team_start.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
	duo_team_back.focus_mode = Control.FOCUS_NONE if active else Control.FOCUS_ALL
	duo_team_start.disabled = active
	for b in [duo_team_start, duo_team_back]:
		for icon in b.get_children():
			if icon is Control:
				icon.visible = not active
	duo_team_back.text = "GERİ" if active else "     GERİ"
	duo_team_start.text = ("İKİ KOL HAZIR" if duo_team_ready[0] and duo_team_ready[1] else "%d / 2 HAZIR" % (int(duo_team_ready[0]) + int(duo_team_ready[1]))) if active else "     DEVAM"
	duo_team_hint.visible = active
	duo_team_hint.text = "HER KOL KENDİ TARAFINI SEÇER  •  ← → TAKIM  ↑ ↓ LİG  LB/RB ÜLKE  •  A HAZIR  B İPTAL  •  P1 SELECT GERİ"
	if active and duo_team_ready[0] and duo_team_ready[1]:
		duo_team_hint.text = "İKİ OYUNCU HAZIR • TUŞLARI VE ÇUBUKLARI BIRAKIN, MAÇ BAŞLIYOR"
	if active:
		var focused := get_viewport().gui_get_focus_owner()
		if focused:
			focused.release_focus()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(GS) and GS.local_two and cur_page == "teams":
		# Returning from another app is never an implicit confirmation.
		_reset_duo_team_selection()
		_duo_team_ui()

func _duo_team_connection() -> void:
	if not GS.local_two or cur_page != "teams":
		return
	for side in 2:
		if not GS.pad_seat_ready(side):
			duo_team_ready[side] = false
			duo_team_pressed[side].clear()
			duo_team_axis[side].clear()
	_duo_team_ui()

func _duo_team_step(side: int, axis: int, direction: int) -> void:
	if not GS.pad_seat_ready(side) or duo_team_ready[side] or duo_team_launching:
		return
	var ti: int = _takim_al(side)
	match axis:
		0: ti = Ligler.kaydir(ti, direction)
		1:
			var league: int = int(Teams.list()[ti].lig)
			var next_league: Dictionary = Ligler.ligler[posmod(league + direction, Ligler.ligler.size())]
			ti = int(next_league.takimlar[0])
		2:
			var country: int = int(Teams.list()[ti].ulke)
			var next_country: Dictionary = Ligler.ulkeler[posmod(country + direction, Ligler.ulkeler.size())]
			var next_league: Dictionary = Ligler.ligler[int(next_country.ligler[0])]
			ti = int(next_league.takimlar[0])
	_takim_ver(side, ti)
	_refresh_teams()

func _duo_team_confirm(side: int) -> void:
	if duo_team_launching or not GS.pad_seat_ready(side):
		return
	duo_team_ready[side] = not duo_team_ready[side]
	_duo_team_ui()

func _duo_team_input(e: InputEvent) -> void:
	# Consume every controller event before Godot can move or activate global focus.
	var blocked: bool = GS.route_pad_event(e)
	get_viewport().set_input_as_handled()
	if blocked or duo_team_launching:
		return
	var side: int = GS.two_pads.find(e.device)
	if side < 0 or not GS.pad_seat_ready(side):
		return
	if e is InputEventJoypadButton:
		var b: int = e.button_index
		var prior: bool = duo_team_pressed[side].get(b, false)
		duo_team_pressed[side][b] = e.pressed
		if not e.pressed or prior:
			return
		match b:
			JOY_BUTTON_DPAD_LEFT: _duo_team_step(side, 0, -1)
			JOY_BUTTON_DPAD_RIGHT: _duo_team_step(side, 0, 1)
			JOY_BUTTON_DPAD_UP: _duo_team_step(side, 1, -1)
			JOY_BUTTON_DPAD_DOWN: _duo_team_step(side, 1, 1)
			JOY_BUTTON_LEFT_SHOULDER: _duo_team_step(side, 2, -1)
			JOY_BUTTON_RIGHT_SHOULDER: _duo_team_step(side, 2, 1)
			JOY_BUTTON_A, JOY_BUTTON_START:
				if not duo_team_ready[side]:
					_duo_team_confirm(side)
			JOY_BUTTON_B:
				if duo_team_ready[side]:
					_duo_team_confirm(side)
			JOY_BUTTON_BACK:
				if side == 0:
					_duo_team_exit()
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]:
		# Hysteresis prevents drift and repeated movement while an analog stick is held.
		var v: float = e.axis_value
		var last: int = duo_team_axis[side].get(e.axis, 0)
		if absf(v) <= 0.22:
			duo_team_axis[side][e.axis] = 0
		elif absf(v) >= 0.58 and last == 0:
			var d := 1 if v > 0 else -1
			duo_team_axis[side][e.axis] = d
			_duo_team_step(side, 0 if e.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_RIGHT_X] else 1, d)

func _duo_team_exit() -> void:
	duo_back_guard = true
	_reset_duo_team_selection()
	GS.clear_pair()
	show_page("settings")
	if is_instance_valid(duo_btn):
		duo_btn.grab_focus()

func _duo_team_maybe_start() -> void:
	if duo_team_launching or not GS.pads_ready() or not duo_team_ready[0] or not duo_team_ready[1]:
		return
	# No held selection/confirmation input may reach the kickoff of the new match.
	for side in 2:
		for held in GS.pad_buttons[side].values():
			if held:
				return
		for axis in GS.pad_axes[side]:
			if GS._axis_delta(GS.two_pads[side], axis, GS.pad_axes[side][axis]) > 0.22:
				return
	duo_team_launching = true
	GS.flush_pad_edges()
	_start_quick()

# ---------------------------------------------------------------- takım seçimi (3.37): ülke -> lig -> takım
## Seçimin gideceği yer: 0 ev sahibi, 1 deplasman, 2 lig/kupa kulübü, 3 kadro sayfası
var sec_yan := 0
var sec_don := "teams"
var sec_ulke := 0
var sec_lig := 0
var sec_kolla := false
func _takim_al(yan: int) -> int:
	return [GS.home_team, GS.away_team, pick_team, squad_team][yan]

func _takim_ver(yan: int, ti: int) -> void:
	if yan < 2 and GS.local_two and cur_page == "teams" and (duo_team_ready[yan] or not GS.pad_seat_ready(yan)):
		return
	match yan:
		0: GS.home_team = ti
		1: GS.away_team = ti
		2: pick_team = ti
		3: squad_team = ti
	if yan < 2:
		if GS.local_two and cur_page == "teams":
			GS.formalar[yan] = -1
		else:
			GS.formalar = [-1, -1]
		GS.save()

func _sec_ac(yan: int) -> void:
	if GS.local_two and cur_page == "teams" and yan < 2:
		_duo_team_confirm(yan)
		return
	sec_yan = yan
	sec_don = cur_page
	if yan == 3 and squad_team < 0:
		squad_team = _tactic_team()
	var t2: Dictionary = Teams.list()[_takim_al(yan)]
	sec_ulke = int(t2.ulke)
	sec_lig = int(t2.lig)
	show_page("sec")

func _sec_bitir(ti: int) -> void:
	_takim_ver(sec_yan, ti)
	show_page(sec_don)

func _kaydirma(pos: Vector2, size: Vector2) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.position = pos
	sc.size = size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.follow_focus = true
	sc.scroll_deadzone = 14
	return sc

func _build_sec() -> void:
	var pg: Control = pages["sec"]
	_clear(pg)
	_ust_yazi(pg, "TAKIM SEÇ", ["Ev sahibi (sen)", "Deplasman (bilgisayar)", "Kulübün", "Kadro"][sec_yan])
	var sol := _kaydirma(Vector2(-40, 120), Vector2(430, 830))
	pg.add_child(sol)
	var uv := VBoxContainer.new()
	uv.add_theme_constant_override("separation", 8)
	uv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sol.add_child(uv)
	var ub := []
	for i in Ligler.ulkeler.size():
		var ui2: int = i
		var u: Dictionary = Ligler.ulkeler[i]
		var b := _button(uv, "               " + str(u.ad), func(): _sec_ulke(ui2), 410, 66, 27)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		var by := Control.new()
		by.mouse_filter = Control.MOUSE_FILTER_IGNORE
		by.position = Vector2(18, 15)
		by.size = Vector2(54, 36)
		b.add_child(by)
		by.draw.connect(func(): UiArt.bayrak(by, Rect2(Vector2.ZERO, by.size), str(u.bayrak)))
		b.focus_entered.connect(func():
			if sec_kolla and sec_ulke != ui2:
				_sec_ulke(ui2))
		ub.append(b)
	pg.set_meta("ulkeler", ub)
	pg.set_meta("sol", sol)
	var sag := Control.new()
	sag.position = Vector2(420, 120)
	sag.size = Vector2(1540, 830)
	sag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(sag)
	pg.set_meta("sag", sag)
	var back := _action_button(pg, "GERİ", func(): show_page(sec_don), Vector2(835, 966), Vector2(250, 86), "dark", "pad_b")
	pg.set_meta("geri", back)
	_sec_liste()
	var hb: Array = pg.get_meta("hucre")
	var tl: Array = Ligler.ligler[sec_lig].takimlar
	pg.set_meta("first", hb[maxi(0, tl.find(_takim_al(sec_yan)))])
	sol.ensure_control_visible.call_deferred(ub[sec_ulke])

func _sec_ulke(i: int) -> void:
	sec_ulke = posmod(i, Ligler.ulkeler.size())
	sec_lig = int(Ligler.ulkeler[sec_ulke].ligler[0])
	_sec_liste()

## Sağ taraf: ülkenin ligleri (sekme) ve seçili ligin takımları
func _sec_liste() -> void:
	var pg: Control = pages["sec"]
	var sag: Control = pg.get_meta("sag")
	for ch in sag.get_children():
		# Eski sekme kendi dokunma olayını bitirene kadar ağaçta kalsın.
		# Hemen kaldırılırsa Godot 4.5 olay işleme sırasında can_process hatası verir.
		if ch is Control: ch.hide()
		ch.queue_free()
	var ub: Array = pg.get_meta("ulkeler")
	var ulke: Dictionary = Ligler.ulkeler[sec_ulke]
	for i in ub.size():
		(ub[i] as Button).add_theme_stylebox_override("normal", _sb(Color(0.06, 0.32, 0.78, 0.92) if i == sec_ulke else Color(0.04, 0.08, 0.17, 0.86), 14, Color(0.5, 0.7, 1.0, 0.7 if i == sec_ulke else 0.28), 2))
	var lb := []
	var x := 0.0
	for l: int in ulke.ligler:
		var li: int = l
		var secili := l == sec_lig
		var b := _button(sag, "%s  (%d)" % [Ligler.ligler[l].ad, (Ligler.ligler[l].takimlar as Array).size()], func():
			sec_lig = li
			_sec_liste()
			((pages["sec"].get_meta("ligler") as Array)[(ulke.ligler as Array).find(li)] as Button).grab_focus(), 340, 64, 27)
		b.position = Vector2(x, 0)
		b.size = Vector2(maxf(340.0, b.get_minimum_size().x + 40.0), 64)
		x += b.size.x + 14.0
		if secili:
			b.add_theme_stylebox_override("normal", _sb(Color(0.06, 0.32, 0.78, 0.92), 14, Color(0.7, 0.9, 1.0, 0.8), 2))
		lb.append(b)
	pg.set_meta("ligler", lb)
	var sc := _kaydirma(Vector2(0, 80), Vector2(1540, 750))
	sag.add_child(sc)
	const SUTUN := 5
	var g := GridContainer.new()
	g.columns = SUTUN
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 12)
	sc.add_child(g)
	var hb := []
	var simdi := _takim_al(sec_yan)
	for ti0: int in Ligler.ligler[sec_lig].takimlar:
		var ti: int = ti0
		var b := _button(g, "", func(): _sec_bitir(ti), 296, 178, 24)
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		if ti == simdi:
			b.add_theme_stylebox_override("normal", _sb(Color(0.05, 0.2, 0.5, 0.92), 14, Color(0.35, 0.92, 0.85), 4))
		var c := Control.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.size = Vector2(296, 178)
		b.add_child(c)
		c.draw.connect(func():
			var f := ThemeDB.fallback_font
			var nm := str(Teams.list()[ti].name)
			UiArt.crest(c, Vector2(148, 62), 100, ti, false)
			c.draw_string(f, Vector2(10, 141), nm, HORIZONTAL_ALIGNMENT_CENTER, 276, _sigan(f, nm, 272.0, 25), Color.WHITE)
			UiArt.stars(c, Vector2(148, 160), 9, int(Teams.list()[ti].rating)))
		hb.append(b)
	pg.set_meta("hucre", hb)
	var geri: Button = pg.get_meta("geri")
	for i in hb.size():
		var sut := i % SUTUN
		var alt: int = i + SUTUN
		_komsu(hb[i], hb[i - SUTUN] if i >= SUTUN else lb[mini(sut, lb.size() - 1)], hb[alt] if alt < hb.size() else geri,
			hb[i - 1] if sut > 0 else ub[sec_ulke], hb[i + 1] if sut < SUTUN - 1 and i + 1 < hb.size() else null)
	for i in lb.size():
		_komsu(lb[i], null, hb[mini(i, hb.size() - 1)], lb[i - 1] if i > 0 else ub[sec_ulke], lb[i + 1] if i + 1 < lb.size() else null)
	for i in ub.size():
		_komsu(ub[i], ub[i - 1] if i > 0 else null, ub[i + 1] if i + 1 < ub.size() else geri, null, hb[0])
	_komsu(geri, hb[hb.size() - 1], null, ub[sec_ulke], null)

## Android may deliver Enter only as a logical key or collapse down/up into one frame.
## Activate the focused control once on the real down event, independent of GUI-release timing.
func _menu_accept(e: InputEvent) -> bool:
	if e is InputEventKey:
		return e.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE] or e.physical_keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
	return e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A

func _menu_accept_deferred(button: BaseButton, page: String) -> void:
	accept_pending = false
	if not is_instance_valid(button) or cur_page != page or not button.is_visible_in_tree() or button.disabled:
		return
	if (duo_panel and duo_panel.visible) or (updater and updater.is_open()) or (GS.local_two and cur_page == "teams"):
		return
	button.pressed.emit()

func _input(e: InputEvent) -> void:
	if GS.pad_audit_enabled and (e is InputEventKey or e is InputEventJoypadButton or e is InputEventScreenTouch or e is InputEventMouseButton):
		print("DERBI_PAD_RAW page=" + cur_page + " " + e.as_text())
	if GS.local_two and cur_page == "teams" and not (duo_panel and duo_panel.visible):
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			_duo_team_input(e)
			return
		if e is InputEventKey and e.pressed and (e.keycode == KEY_ESCAPE or e.physical_keycode == KEY_ESCAPE or e.is_action_pressed("ui_cancel")):
			get_viewport().set_input_as_handled()
			_duo_team_exit()
			return
	if duo_panel and duo_panel.visible:
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			var blocked: bool = GS.route_pad_event(e)
			if not blocked and GS.pads_ready() and e is InputEventJoypadButton and e.pressed:
				if e.button_index == JOY_BUTTON_B:
					_close_duo()
				elif e.button_index in [JOY_BUTTON_A, JOY_BUTTON_START]:
					_confirm_duo()
			get_viewport().set_input_as_handled()
		elif e is InputEventKey and e.pressed and (e.keycode == KEY_ESCAPE or e.physical_keycode == KEY_ESCAPE or e.is_action_pressed("ui_cancel")):
			get_viewport().set_input_as_handled()
			_close_duo()
		return
	# Consume a real B/Back press immediately, not only in the frame poll.
	# Slow TV render frames can receive down/up together. The existing guard
	# prevents a single press from cascading through multiple pages.
	if not (updater and updater.is_open()) and e.is_action_pressed("ui_cancel") and not e.is_echo() and cur_page != "main":
		get_viewport().set_input_as_handled()
		duo_back_guard = true
		GS.save()
		show_page("forma" if pages["plan"].visible else ("teams" if pages["forma"].visible else (taktik_don if pages["tactics"].visible else (sec_don if pages["sec"].visible else "main"))))
		return
	if not (updater and updater.is_open()) and not (GS.local_two and cur_page == "teams") and _menu_accept(e):
		get_viewport().set_input_as_handled()
		if e.is_pressed() and not e.is_echo() and not accept_pending:
			var focused := get_viewport().gui_get_focus_owner()
			if focused == null or not focused.is_visible_in_tree():
				focused = pages[cur_page].get_meta("first") if pages[cur_page].has_meta("first") else null
			if focused is BaseButton and not focused.disabled:
				if GS.pad_audit_enabled:
					print("DERBI_PAD_ACCEPT page=" + cur_page)
				accept_pending = true
				_menu_accept_deferred.call_deferred(focused, cur_page)
		return
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		sec_kolla = false
	elif e is InputEventJoypadButton or e is InputEventJoypadMotion or e is InputEventKey:
		sec_kolla = true
	if not (e is InputEventJoypadButton and e.pressed) or (updater and updater.is_open()):
		return
	var b: int = e.button_index
	if (cur_page == "teams" or (cur_page == "plan" and plan_tab == "mac")) and b in [JOY_BUTTON_X, JOY_BUTTON_Y]:
		get_viewport().set_input_as_handled()
		_sec_ac(0 if b == JOY_BUTTON_X else 1)
	elif cur_page == "sec" and b in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		get_viewport().set_input_as_handled()
		_sec_ulke(sec_ulke + (1 if b == JOY_BUTTON_RIGHT_SHOULDER else -1))
		var pg: Control = pages["sec"]
		(pg.get_meta("sol") as ScrollContainer).ensure_control_visible((pg.get_meta("ulkeler") as Array)[sec_ulke])
		((pg.get_meta("hucre") as Array)[0] as Button).grab_focus()

func _opt_icon(k: String) -> String:
	match k:
		"tur": return "whistle"
		"saat": return "moon" if GS.time_of_day == 2 else "sun"
		"hava": return "rain" if GS.weather == 1 else "cloud"
	return "ball"

func _opt_text(k: String) -> String:
	match k:
		"tur":
			return "          TÜR: " + {"friendly": "Hazırlık", "cup": "Kupa maçı", "penalties": "Penaltılar"}.get(GS.match_kind, "Hazırlık")
		"saat":
			return "          SAAT: " + ["Gündüz", "Akşam", "Gece"][GS.time_of_day]
		"hava":
			return "          HAVA: " + ["Açık", "Yağmurlu"][GS.weather]
	return k

func _cycle_opt(k: String) -> void:
	match k:
		"tur":
			var kinds := ["friendly"] if GS.local_two else ["friendly", "cup", "penalties"]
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
		(opt_btns[k].get_meta("icon") as Control).queue_redraw()
	if home_card.is_empty():
		return
	_refresh_card(home_card)
	_refresh_card(away_card)

func _start_quick() -> void:
	if GS.local_two and cur_page == "teams" and not duo_team_launching:
		return
	if GS.local_two and not GS.pads_ready():
		_open_duo(true)
		return
	GS.comp = ""
	GS.human_side = 0
	if GS.match_kind not in ["friendly", "cup", "penalties"]:
		GS.match_kind = "friendly"
	GS.match_title = "GAMEPAD PLUS • YAN YANA" if GS.local_two else {"friendly": "", "cup": "KUPA MAÇI", "penalties": "PENALTI ATIŞLARI"}[GS.match_kind]
	_start(false)

func _start_comp(kind: String, home: int, away: int, mine: int, title: String) -> void:
	GS.clear_pair()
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

func _lineup_list(parent: Control, sq: Array, head: String, kit: Dictionary, right: bool, ti := -1) -> void:
	var p := PanelContainer.new()
	var sb := _sb(Color(0.03, 0.06, 0.14, 0.88), 20, Color(0.5, 0.7, 1.0, 0.3), 2)
	sb.set_content_margin_all(18)
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(560, 640)
	parent.add_child(p)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	p.add_child(vb)
	var hrow := HBoxContainer.new()
	hrow.add_theme_constant_override("separation", 10)
	hrow.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	vb.add_child(hrow)
	if ti >= 0:
		var cr := Control.new()
		cr.custom_minimum_size = Vector2(44, 48)
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hrow.add_child(cr)
		cr.draw.connect(func(): UiArt.crest(cr, Vector2(22, 24), 46, ti, false))
	var h := _label(hrow, head, 28, kit.shirt.lightened(0.35) if kit.shirt.v < 0.5 else kit.shirt)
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
	var hk: Dictionary = GS.maclik_formalar()[0]
	var ak: Dictionary = GS.maclik_formalar()[1]
	_ust_yazi(pg, "SANTRA", {"mac": "Maç önizleme", "kadro": "Kadrolar", "taktik": "Taktik", "istatistik": "İstatistik", "form": "Form"}[plan_tab])
	# Sekmeler
	var tabs := {"mac": "MAÇ", "kadro": "KADROLAR", "taktik": "TAKTİK", "istatistik": "İSTATİSTİK", "form": "FORM"}
	var tx := (1920.0 - 5 * 260.0 - 4 * 14.0) * 0.5
	var tab_btns := []
	var ti := 0
	for k in tabs:
		var key: String = k
		var b := _button(pg, tabs[k], func():
			plan_tab = key
			show_page("plan")
			var tb: Button = pages["plan"].get_meta("tab_" + key)
			tb.grab_focus(), 260, 58, 24)
		b.position = Vector2(tx + ti * 274, 100)
		b.size = Vector2(260, 58)
		if key == plan_tab:
			b.add_theme_stylebox_override("normal", _sb(Color(0.08, 0.38, 0.95, 0.95), 14, Color(0.6, 0.85, 1.0), 2))
		pg.set_meta("tab_" + key, b)
		tab_btns.append(b)
		ti += 1
	var hn := Teams.ad_buyuk(GS.home_team)
	var an := Teams.ad_buyuk(GS.away_team)
	var hf := _user_form(GS.home_team)
	var hb := HBoxContainer.new()
	hb.position = Vector2(60, 184)
	hb.add_theme_constant_override("separation", 24)
	pg.add_child(hb)
	match plan_tab:
		"mac":
			var oz := Control.new()
			oz.custom_minimum_size = Vector2(1800, 700)
			oz.mouse_filter = Control.MOUSE_FILTER_IGNORE
			hb.add_child(oz)
			oz.draw.connect(func():
				var f := ThemeDB.fallback_font
				for i in 2:
					var cx := 520.0 if i == 0 else 1280.0
					var tix: int = GS.home_team if i == 0 else GS.away_team
					oz.draw_string(f, Vector2(cx - 220, 40), "SEN" if i == 0 else "BİLGİSAYAR", HORIZONTAL_ALIGNMENT_CENTER, 440, 26, Color(0.35, 0.92, 0.85))
					UiArt.crest(oz, Vector2(cx, 180), 220, tix)
					var ad: String = hn if i == 0 else an
					oz.draw_string(f, Vector2(cx - 240, 342), ad, HORIZONTAL_ALIGNMENT_CENTER, 480, _sigan(f, ad, 470.0, 38), Color.WHITE)
					_lig_satiri(oz, tix, Vector2(cx, 366), 20)
					UiArt.stars(oz, Vector2(cx, 397), 13, Teams.team_overall(tix))
					var lr := line_ratings(hs if i == 0 else as_)
					for j in 3:
						var x := cx + (j - 1) * 110.0
						oz.draw_string(f, Vector2(x - 55, 440), ["HÜC", "ORT", "DEF"][j], HORIZONTAL_ALIGNMENT_CENTER, 110, 20, Color(0.75, 0.85, 0.95))
						oz.draw_string(f, Vector2(x - 55, 480), str(lr[j]), HORIZONTAL_ALIGNMENT_CENTER, 110, 36, Color.WHITE)
					oz.draw_string(f, Vector2(cx - 220, 540), hf if i == 0 else str(at.formation), HORIZONTAL_ALIGNMENT_CENTER, 440, 30, Color(1, 1, 1, 0.85))
				oz.draw_string(f, Vector2(700, 640), "%s   |   %s   |   %d dakika" % [["Gündüz", "Akşam", "Gece"][GS.time_of_day], ["Hava açık", "Yağmurlu"][GS.weather], GS.DURATIONS[GS.duration_idx]], HORIZONTAL_ALIGNMENT_CENTER, 400, 24, Color(1, 1, 1, 0.75)))
			var y := 0
			for e in [["TAKIMLAR", "teams"], ["FORMALAR", "forma"], ["TAKTİK", "tactics"]]:
				var hedef: String = e[1]
				var mb := _button(oz, e[0], func():
					taktik_don = "plan"
					show_page(hedef), 280, 66, 26)
				mb.position = Vector2(760, 150 + y * 82)
				mb.size = Vector2(280, 66)
				pg.set_meta("m%d" % y, mb)
				y += 1
		"kadro":
			_lineup_list(hb, hs, "%s  •  %s" % [hn, hf], hk, false, GS.home_team)
			var mid := _mid_panel(hb)
			var kits := Control.new()
			kits.custom_minimum_size = Vector2(520, 190)
			mid.add_child(kits)
			kits.draw.connect(func():
				kits.draw_set_transform(Vector2(120, 86), 0.0, Vector2(0.85, 0.85))
				_draw_kit_at(kits, Vector2.ZERO, hk)
				kits.draw_set_transform(Vector2(400, 86), 0.0, Vector2(0.85, 0.85))
				_draw_kit_at(kits, Vector2.ZERO, ak)
				kits.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				var f := ThemeDB.fallback_font
				kits.draw_string_outline(f, Vector2(200, 104), "VS", HORIZONTAL_ALIGNMENT_CENTER, 120, 52, 10, Color(0, 0, 0, 0.8))
				kits.draw_string(f, Vector2(200, 104), "VS", HORIZONTAL_ALIGNMENT_CENTER, 120, 52, Color(1, 0.8, 0.2)))
			var ovr := _label(mid, "%d     GÜÇ     %d" % [Teams.team_overall(GS.home_team), Teams.team_overall(GS.away_team)], 36)
			ovr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_compare_bars(mid, line_ratings(hs), line_ratings(as_), ["HÜCUM", "ORTA SAHA", "SAVUNMA"], hk.shirt, ak.shirt)
			var cond := _label(mid, "%s  •  %s  •  %d DK" % [["Gündüz", "Akşam", "Gece"][GS.time_of_day], ["Hava açık", "Yağmurlu"][GS.weather], GS.DURATIONS[GS.duration_idx]], 24, Color(0.8, 0.88, 1.0))
			cond.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var sty := _label(mid, "%s  ↔  %s" % [_style_name(GS.home_team), Teams.STYLES.get(at.style, "Dengeli")], 22, Color(0.7, 0.8, 0.95))
			sty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_lineup_list(hb, as_, "%s  •  %s" % [an, at.formation], ak, true, GS.away_team)
		"taktik":
			for side in 2:
				var tix: int = GS.home_team if side == 0 else GS.away_team
				var pnl := _mid_panel(hb, 880)
				var nm := _label(pnl, "%s  •  %s  •  %s" % [hn if side == 0 else an, hf if side == 0 else str(at.formation), _style_name(tix) if side == 0 else str(Teams.STYLES.get(at.style, "Dengeli"))], 26, Color(1, 0.85, 0.3))
				nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				var pv := Control.new()
				pv.custom_minimum_size = Vector2(840, 570)
				pnl.add_child(pv)
				var sq: Array = hs if side == 0 else as_
				var kt: Dictionary = hk if side == 0 else ak
				pv.draw.connect(func(): _draw_formation(pv, sq, kt))
		"istatistik":
			var mid := _mid_panel(hb, 1776)
			var t2 := _label(mid, "İLK 11 ORTALAMALARI", 28, Color(1, 0.85, 0.3))
			t2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var keys := ["pace", "shooting", "passing", "dribbling", "defending", "physical", "stamina"]
			var names := ["HIZ", "ŞUT", "PAS", "TOP SÜRME", "SAVUNMA", "FİZİK", "KONDİSYON"]
			_compare_bars(mid, _avg_stats(hs, keys), _avg_stats(as_, keys), names, hk.shirt, ak.shirt, 1736)
			var nb := _label(mid, "%s   ↔   %s" % [hn, an], 24, Color(0.8, 0.88, 1.0))
			nb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		"form":
			var mid := _mid_panel(hb, 1776)
			var lg: Dictionary = GS.league
			if lg.is_empty():
				var l := _label(mid, "Form bilgisi lig maçlarından gelir.\nLİG sayfasından bir sezon başlatınca son 5 maç ve sıralama burada görünür.", 28, Color(0.8, 0.88, 1.0))
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			else:
				var tab := Competition.table(lg)
				for side in 2:
					var tix: int = GS.home_team if side == 0 else GS.away_team
					var row: Dictionary = {}
					var pos := 0
					for i in tab.size():
						if int(tab[i].team) == tix:
							row = tab[i]
							pos = i + 1
					var fr := Control.new()
					fr.custom_minimum_size = Vector2(1736, 220)
					mid.add_child(fr)
					var rr: Dictionary = row
					var pp := pos
					fr.draw.connect(func(): _draw_form_row(fr, tix, rr, pp))
	var go := _action_button(pg, "BAŞLAT", func(): _start_quick(), Vector2(640, 940), Vector2(360, 92), "green", "pad_a")
	var back := _action_button(pg, "GERİ", func(): show_page("forma"), Vector2(1030, 940), Vector2(250, 92), "dark", "pad_b")
	go.focus_neighbor_right = go.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(go)
	for b: Button in tab_btns:
		b.focus_neighbor_bottom = b.get_path_to(go)
	go.focus_neighbor_top = go.get_path_to(pg.get_meta("tab_" + plan_tab))
	back.focus_neighbor_top = back.get_path_to(pg.get_meta("tab_" + plan_tab))
	if plan_tab == "mac":
		go.focus_neighbor_top = go.get_path_to(pg.get_meta("m2"))
		(pg.get_meta("m2") as Button).focus_neighbor_bottom = (pg.get_meta("m2") as Button).get_path_to(go)
	pg.set_meta("first", go)

func _mid_panel(parent: Control, w := 560) -> VBoxContainer:
	var mid := PanelContainer.new()
	var sb := _sb(Color(0.03, 0.06, 0.14, 0.88), 20, Color(0.5, 0.7, 1.0, 0.3), 2)
	sb.set_content_margin_all(18)
	mid.add_theme_stylebox_override("panel", sb)
	mid.custom_minimum_size = Vector2(w, 640)
	parent.add_child(mid)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", 12)
	mid.add_child(mv)
	return mv

func _avg_stats(sq: Array, keys: Array) -> Array:
	var out := []
	for k in keys:
		var s := 0.0
		var n := 0
		for i in 11:
			if sq[i].role == "GK":
				continue
			s += float(sq[i].stats.get(k, 60))
			n += 1
		out.append(roundi(s / maxf(1.0, n)))
	return out

func _compare_bars(parent: Control, hv: Array, av: Array, names: Array, hc: Color, ac: Color, bw := 520) -> void:
	for i in names.size():
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(bw, 58)
		parent.add_child(bar)
		var a: int = hv[i]
		var b: int = av[i]
		var nm: String = names[i]
		bar.draw.connect(func():
			var f := ThemeDB.fallback_font
			var W := bar.size.x
			bar.draw_string(f, Vector2(0, 22), str(a), HORIZONTAL_ALIGNMENT_LEFT, 80, 26, Color.WHITE if a >= b else Color(1, 1, 1, 0.65))
			bar.draw_string(f, Vector2(W - 80, 22), str(b), HORIZONTAL_ALIGNMENT_RIGHT, 80, 26, Color.WHITE if b >= a else Color(1, 1, 1, 0.65))
			bar.draw_string(f, Vector2(W * 0.5 - 150, 22), nm, HORIZONTAL_ALIGNMENT_CENTER, 300, 20, Color(0.75, 0.85, 1.0))
			bar.draw_rect(Rect2(0, 34, W, 12), Color(1, 1, 1, 0.08))
			var hcol := hc if hc.v > 0.3 else hc.lightened(0.45)
			var acol := ac if ac.v > 0.3 else ac.lightened(0.45)
			if Teams.color_dist(hcol, acol) < 0.2:
				acol = Color(0.9, 0.25, 0.25)
			bar.draw_rect(Rect2(W * 0.5 - W * 0.5 * a / 100.0, 34, W * 0.5 * a / 100.0 - 2, 12), hcol)
			bar.draw_rect(Rect2(W * 0.5 + 2, 34, W * 0.5 * b / 100.0 - 2, 12), acol))

func _draw_form_row(c: Control, ti: int, row: Dictionary, pos: int) -> void:
	var f := ThemeDB.fallback_font
	UiArt.glass(c, Rect2(Vector2(0, 8), c.size - Vector2(0, 16)), 16, Color(1, 1, 1, 0.05), Color(0, 0, 0, 0.2), Color(1, 1, 1, 0.1))
	UiArt.crest(c, Vector2(90, c.size.y * 0.5), 150, ti)
	c.draw_string(f, Vector2(190, 70), Teams.ad_buyuk(ti), HORIZONTAL_ALIGNMENT_LEFT, 600, 36, Color.WHITE)
	if row.is_empty():
		return
	c.draw_string(f, Vector2(190, 120), "%d. SIRA   •   %d PUAN   •   %dG %dB %dM   •   GOL %d-%d" % [pos, int(row.p), int(row.g), int(row.b), int(row.m), int(row.ag), int(row.yg)], HORIZONTAL_ALIGNMENT_LEFT, 1000, 26, Color(0.8, 0.88, 1.0))
	var fm: Array = row.form
	var last: Array = fm.slice(maxi(0, fm.size() - 5))
	c.draw_string(f, Vector2(1200, 70), "SON 5 MAÇ", HORIZONTAL_ALIGNMENT_LEFT, 400, 22, Color(0.7, 0.8, 0.95))
	if last.is_empty():
		c.draw_string(f, Vector2(1200, 130), "Henüz maç yok", HORIZONTAL_ALIGNMENT_LEFT, 400, 24, Color(1, 1, 1, 0.6))
	for i in last.size():
		var r: String = last[i]
		var col: Color = {"G": Color(0.2, 0.75, 0.35), "B": Color(0.6, 0.62, 0.68), "M": Color(0.85, 0.2, 0.25)}.get(r, Color.GRAY)
		var rr := Rect2(1200 + i * 92, 92, 80, 80)
		c.draw_colored_polygon(UiArt.rrect(rr, 12), col)
		c.draw_string(f, Vector2(rr.position.x, rr.position.y + 54), r, HORIZONTAL_ALIGNMENT_CENTER, 80, 40, Color.WHITE)

## Diziliş çizimi (dikey saha, oyuncular küçük forma + soyad + güç)
func _draw_formation(c: Control, sq: Array, kit: Dictionary) -> void:
	var w := c.size.x
	var h := c.size.y
	var pw := minf(w - 20, h * 1.0)
	var pr := Rect2(Vector2(w * 0.5 - pw * 0.5, 6), Vector2(pw, h - 12))
	if pr.size.x > w - 20:
		pr = Rect2(Vector2(10, 6), Vector2(w - 20, h - 12))
	for i in 10:
		var sr := Rect2(pr.position + Vector2(0, pr.size.y * i / 10.0), Vector2(pr.size.x, pr.size.y / 10.0))
		c.draw_rect(sr, Color(0.14, 0.45, 0.17) if i % 2 == 0 else Color(0.12, 0.39, 0.15))
	var lc := Color(1, 1, 1, 0.55)
	c.draw_rect(pr, lc, false, 3.0)
	c.draw_arc(pr.position + Vector2(pr.size.x * 0.5, 0), pr.size.x * 0.14, 0.0, PI, 24, lc, 3.0)
	var box := Rect2(pr.position + Vector2(pr.size.x * 0.2, pr.size.y - pr.size.y * 0.17), Vector2(pr.size.x * 0.6, pr.size.y * 0.17))
	c.draw_rect(box, lc, false, 3.0)
	var font := ThemeDB.fallback_font
	for i in 11:
		var p: Dictionary = sq[i]
		var sl: Vector2 = p.slot
		var pos := Vector2(pr.position.x + pr.size.x * 0.5 + sl.y * (pr.size.x / 62.0), pr.end.y - pr.size.y * 0.07 - (sl.x + 50.0) / 46.0 * (pr.size.y * 0.8))
		var k: Dictionary = kit if p.role != "GK" else {"shirt": Color(0.15, 0.75, 0.25), "shirt2": Color(0.1, 0.5, 0.2), "pattern": 0, "trim": Color.WHITE, "shorts": Color(0.1, 0.1, 0.1)}
		c.draw_set_transform(pos, 0.0, Vector2(0.26, 0.26))
		_draw_kit_at(c, Vector2(0, -20), k)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var parts := str(p.name).split(" ")
		var lbl := "%s %d" % [parts[parts.size() - 1], int(p.overall)]
		c.draw_string_outline(font, pos + Vector2(-75, 36), lbl, HORIZONTAL_ALIGNMENT_CENTER, 150, 18, 5, Color(0, 0, 0, 0.85))
		c.draw_string(font, pos + Vector2(-75, 36), lbl, HORIZONTAL_ALIGNMENT_CENTER, 150, 18, Color.WHITE)

# ---------------------------------------------------------------- kadro (oyuncu özellikleri)
func _build_squad() -> void:
	var pg: Control = pages["squad"]
	_clear(pg)
	if squad_team < 0:
		squad_team = _tactic_team()
	var ti := squad_team
	var tm := Teams.get_team(ti)
	var form := _user_form(ti) if ti == _tactic_team() else str(tm.formation)
	var sq := Teams.squad(ti, form)
	var title := _label(pg, "KADRO", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 22)
	title.size = Vector2(1920, 56)
	var prev := _button(pg, "◀", func():
		squad_team = Ligler.kaydir(squad_team, -1)
		show_page("squad")
		(pages["squad"].get_meta("prev") as Button).grab_focus(), 90, 90, 40)
	prev.position = Vector2(60, 96)
	var next := _button(pg, "▶", func():
		squad_team = Ligler.kaydir(squad_team, 1)
		show_page("squad")
		(pages["squad"].get_meta("next") as Button).grab_focus(), 90, 90, 40)
	next.position = Vector2(1770, 96)
	pg.set_meta("prev", prev)
	pg.set_meta("next", next)
	var head := Control.new()
	head.position = Vector2(170, 92)
	head.size = Vector2(1580, 100)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(head)
	head.draw.connect(func():
		var f := ThemeDB.fallback_font
		UiArt.crest(head, Vector2(60, 50), 96, ti, false)
		head.draw_string(f, Vector2(130, 46), Teams.ad_buyuk(ti), HORIZONTAL_ALIGNMENT_LEFT, 800, 38, Color.WHITE)
		head.draw_string(f, Vector2(130, 84), "%s  •  %s  •  %s  •  %s  •  GÜÇ %d" % [Ligler.lig_adi(ti), tm.city, form, Teams.STYLES.get(tm.style, "Dengeli"), Teams.team_overall(ti)], HORIZONTAL_ALIGNMENT_LEFT, 1000, 24, Color(0.75, 0.85, 1.0))
		UiArt.stars(head, Vector2(1400, 50), 16, Teams.team_overall(ti)))
	var tbl := Control.new()
	tbl.position = Vector2(60, 206)
	tbl.size = Vector2(1800, 714)
	tbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(tbl)
	squad_view = tbl
	tbl.draw.connect(func(): _draw_squad_table(tbl, sq, Teams.kit_for(ti, false)))
	var sec := _button(pg, "TAKIM DEĞİŞTİR", func(): _sec_ac(3), 380, 86, 30)
	sec.position = Vector2(1000, 948)
	sec.size = Vector2(380, 86)
	var back := _action_button(pg, "GERİ", func(): show_page("main"), Vector2(720, 948), Vector2(250, 86), "dark", "pad_b")
	prev.focus_neighbor_right = prev.get_path_to(back)
	next.focus_neighbor_left = next.get_path_to(back)
	back.focus_neighbor_left = back.get_path_to(prev)
	back.focus_neighbor_right = back.get_path_to(sec)
	back.focus_neighbor_top = back.get_path_to(next)
	_komsu(sec, next, null, back, next)
	next.focus_neighbor_bottom = next.get_path_to(sec)
	pg.set_meta("first", next)

func _draw_squad_table(c: Control, sq: Array, kit: Dictionary) -> void:
	var f := ThemeDB.fallback_font
	UiArt.glass(c, Rect2(Vector2.ZERO, c.size), 20, Color(0.04, 0.08, 0.17, 0.9), Color(0.02, 0.04, 0.1, 0.92), Color(0.5, 0.7, 1.0, 0.3))
	var cols := [["MEVKİ", 30], ["NO", 150], ["OYUNCU", 230], ["GÜÇ", 690], ["HIZ", 820], ["ŞUT", 930], ["PAS", 1040], ["TOP S.", 1150], ["SAV", 1270], ["FİZ", 1380], ["KOND", 1490], ["AYAK", 1620]]
	for cc in cols:
		c.draw_string(f, Vector2(cc[1], 40), cc[0], HORIZONTAL_ALIGNMENT_LEFT, 140, 20, Color(0.6, 0.75, 1.0))
	var keys := ["pace", "shooting", "passing", "dribbling", "defending", "physical", "stamina"]
	var rh := 36.4
	for i in sq.size():
		var p: Dictionary = sq[i]
		var y := 58.0 + i * rh
		if i == 11:
			c.draw_line(Vector2(20, y - 2), Vector2(c.size.x - 20, y - 2), Color(1, 0.85, 0.3, 0.5), 2)
		if i % 2 == 0:
			c.draw_rect(Rect2(16, y, c.size.x - 32, rh - 2), Color(1, 1, 1, 0.035))
		var ty := y + 26
		var dim := 1.0 if i < 11 else 0.7
		c.draw_string(f, Vector2(30, ty), str(p.pos) if i < 11 else "YDK " + str(p.pos), HORIZONTAL_ALIGNMENT_LEFT, 120, 21, Color(0.75, 0.85, 1.0, dim))
		c.draw_string(f, Vector2(150, ty), str(int(p.number)), HORIZONTAL_ALIGNMENT_LEFT, 60, 22, Color(1, 1, 1, dim))
		c.draw_string(f, Vector2(230, ty), str(p.name), HORIZONTAL_ALIGNMENT_LEFT, 440, 23, Color(1, 1, 1, dim))
		var ov := int(p.overall)
		c.draw_colored_polygon(UiArt.rrect(Rect2(686, y + 3, 64, rh - 8), 6), card_color(ov))
		c.draw_string(f, Vector2(686, ty), str(ov), HORIZONTAL_ALIGNMENT_CENTER, 64, 22, Color(0.04, 0.05, 0.08))
		for j in keys.size():
			var v := int(p.stats.get(keys[j], 0))
			var x: float = cols[4 + j][1]
			var col := Color(0.35, 0.9, 0.45) if v >= 85 else (Color(0.95, 0.85, 0.3) if v >= 72 else (Color(1, 0.6, 0.3) if v >= 60 else Color(0.9, 0.35, 0.35)))
			if p.role == "GK" and keys[j] == "defending":
				v = int(p.stats.get("keeping", 0))
				col = Color(0.4, 0.85, 1.0)
			c.draw_string(f, Vector2(x, ty), str(v), HORIZONTAL_ALIGNMENT_LEFT, 80, 22, Color(col, dim))
		c.draw_string(f, Vector2(1620, ty), "Sol" if p.foot == "L" else "Sağ", HORIZONTAL_ALIGNMENT_LEFT, 120, 21, Color(1, 1, 1, 0.8 * dim))

# ---------------------------------------------------------------- lig
func _picker(pg: Control, head: Callable, start_text: String, on_start: Callable) -> void:
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 270)
	vb.add_theme_constant_override("separation", 18)
	pg.add_child(vb)
	var hl := _label(vb, head.call(), 34, Color(1, 0.85, 0.3))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 40)
	vb.add_child(hb)
	var kart := _team_card(hb, "KULÜBÜNÜ SEÇ", func(): return [pick_team, Teams.kit_for(pick_team, false)], func(d: int):
		pick_team = Ligler.kaydir(pick_team, d)
		hl.text = head.call(), 700, Callable(), 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	vb.add_child(row)
	var b := _button(row, start_text, on_start, 520)
	var gb := _button(row, "GERİ", func(): show_page("main"), 260)
	_komsu(b, kart.next, null, null, gb)
	_komsu(gb, kart.next, null, b, null)
	_komsu(kart.prev, kart.sec, b, null, kart.next)
	_komsu(kart.next, kart.sec, b, kart.prev, null)
	_komsu(kart.sec, null, kart.next, kart.prev, kart.next)
	pg.set_meta("kart", kart)
	pg.set_meta("first", b)

func _build_league() -> void:
	var pg: Control = pages["league"]
	_clear(pg)
	var lg: Dictionary = GS.league
	if lg.is_empty():
		_picker(pg, func() -> String:
			var li := Competition.league_info(pick_team)
			return "%s: %d kulüp, %d hafta" % [Ligler.lig_adi(pick_team), li[0], li[1]], "LİGE BAŞLA", func():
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
	var tbl := Competition.table(lg)
	var sik := tbl.size() > 16            # 18-20 kulüp daha sık satırla sığar, daha kalabalık lig kaydırılır
	if sik:
		grid.add_theme_constant_override("v_separation", {18: 4, 20: 1}.get(tbl.size(), 3))
	var ks: ScrollContainer
	if tbl.size() > 20:
		ks = _kaydirma(Vector2.ZERO, Vector2(896, 716))
		ks.custom_minimum_size = Vector2(896, 716)
		tp.add_child(ks)
		ks.add_child(grid)
	else:
		tp.add_child(grid)
	var ben: Control
	var heads := ["#", "KULÜP", "O", "G", "B", "M", "AV", "P"]
	for h in heads:
		_label(grid, h, 22, Color(0.6, 0.8, 1.0))
	for i in tbl.size():
		var r: Dictionary = tbl[i]
		var col := Color(1, 0.86, 0.3) if int(r.team) == me else (Color(0.6, 1.0, 0.7) if i == 0 else Color(0.92, 0.94, 1.0))
		var cells := [str(i + 1), str(Teams.get_team(int(r.team)).name), str(r.o), str(r.g), str(r.b), str(r.m), "%+d" % (int(r.ag) - int(r.yg)), str(r.p)]
		for k in cells.size():
			var l := _label(grid, cells[k], 23 if not sik or ks else (23 if tbl.size() <= 18 else 21), col)
			if int(r.team) == me:
				ben = l
			if k == 1:
				l.custom_minimum_size = Vector2(300, 0)
			elif k > 1:
				l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				l.custom_minimum_size = Vector2(44, 0)
	if ks and ben:
		(func():
			await get_tree().process_frame
			if is_instance_valid(ks) and is_instance_valid(ben):
				ks.scroll_vertical = int(ben.position.y - 340.0)).call()
	# Sağ sütun
	var vb := VBoxContainer.new()
	vb.position = Vector2(1080, 262)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	var weeks := Competition.league_weeks(lg)
	_label(vb, "SEZON %d  •  %s" % [int(lg.season), Teams.ad_buyuk(me)], 30, Color(1, 0.85, 0.3))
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
	# 3.34 lig haberleri (Antigravity eklemesi): sütun taşmasın diye gol krallığı ilk üçe indi
	var ts := Competition.top_scorers(lg, 3)
	if not ts.is_empty():
		var s := "GOL KRALLIĞI\n"
		for e: Array in ts:
			s += "%d  %s (%s)\n" % [e[2], e[0], Teams.get_team(e[1]).short]
		_label(vb, s.strip_edges(), 22, Color(0.85, 0.9, 1.0))
	var news := Competition.league_news(lg)
	if not news.is_empty():
		var ns := "LİG HABERLERİ\n"
		for item: String in news:
			ns += "• %s\n" % item
		var nl := _label(vb, ns.strip_edges(), 21, Color(0.95, 0.9, 0.7))
		nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		nl.custom_minimum_size = Vector2(740, 0)
		nl.add_theme_constant_override("line_spacing", 0)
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
		_picker(pg, func() -> String:
			return "KUPA: %s, %d kulüp, tek maç eleme (beraberlikte uzatma ve penaltılar)" % [Ligler.ulkeler[int(Ligler.lig_of(pick_team).ulke)].ad, Competition.cup_teams(pick_team).size()], "KUPAYA BAŞLA", func():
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
	_label(vb, "KUPA  •  %s" % Teams.ad_buyuk(me), 30, Color(1, 0.85, 0.3))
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
	var tn: int = (cp.rounds[0] as Array).size()
	var son := 3 - Competition.cup_first(cp)
	for r in son + 1:
		var n := tn >> r
		var title: String = Competition.CUP_ROUNDS[r + Competition.cup_first(cp)]
		c.draw_string(font, Vector2(r * colw, 22), title, HORIZONTAL_ALIGNMENT_LEFT, bw, 20, Color(0.6, 0.8, 1.0))
		for i in n:
			var cy := 34.0 + (i + 0.5) * (H - 34.0) / n
			var box := Rect2(Vector2(r * colw, cy - bh * 0.5), Vector2(bw, bh))
			var tie: Array = cp.rounds[r][i] if r < (cp.rounds as Array).size() else []
			var res: Dictionary = cp.results[r][i] if r < (cp.results as Array).size() else {}
			var mine := not tie.is_empty() and (int(tie[0]) == me or int(tie[1]) == me)
			c.draw_rect(box, Color(0.08, 0.12, 0.22, 0.95) if not mine else Color(0.22, 0.18, 0.05, 0.95))
			c.draw_rect(box, Color(1, 0.85, 0.3, 0.9) if mine else Color(1, 1, 1, 0.15), false, 2.0)
			if r < son:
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
	# TAKTİK & DİZİLİŞ: solda seçimler + hat güçleri, ortada perspektif saha (numaralı formalar), sağda oyun planı kaydırıcıları.
	var pg := _page("tactics")
	var title := _label(pg, "TAKTİK & DİZİLİŞ", 44)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(0, 28)
	title.size = Vector2(1920, 60)
	var vb := VBoxContainer.new()
	vb.position = Vector2(70, 150)
	vb.add_theme_constant_override("separation", 12)
	pg.add_child(vb)
	for k in ["dizilis", "anlayis", "oto"]:
		var key: String = k
		var b := _button(vb, "", func(): _cycle_tactic(key), 400, 76, 24)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tactic_btns[key] = b
		if not pg.has_meta("first"):
			pg.set_meta("first", b)
	var rb := Control.new()
	rb.custom_minimum_size = Vector2(400, 300)
	rb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(rb)
	rb.draw.connect(func():
		var ti := _tactic_team()
		var sq := Teams.squad(ti, GS.user_formation)
		var lr := line_ratings(sq)
		var f := ThemeDB.fallback_font
		UiArt.glass(rb, Rect2(Vector2.ZERO, rb.size), 18, Color(0.05, 0.1, 0.22, 0.88), Color(0.02, 0.04, 0.1, 0.9), Color(0.5, 0.7, 1.0, 0.3))
		rb.draw_string(f, Vector2(22, 46), "TAKIM GÜCÜ", HORIZONTAL_ALIGNMENT_LEFT, 360, 24, Color(1, 0.85, 0.35))
		var nm := ["Hücum", "Orta Saha", "Savunma"]
		for i in 3:
			var y := 84 + i * 66
			rb.draw_string(f, Vector2(22, y + 16), nm[i], HORIZONTAL_ALIGNMENT_LEFT, 200, 24, Color(0.85, 0.9, 1.0))
			rb.draw_string(f, Vector2(290, y + 16), str(lr[i]), HORIZONTAL_ALIGNMENT_RIGHT, 88, 28, Color.WHITE)
			rb.draw_rect(Rect2(22, y + 30, 356, 8), Color(1, 1, 1, 0.1))
			rb.draw_rect(Rect2(22, y + 30, 356 * clampf((lr[i] - 50) / 49.0, 0.05, 1.0), 8), Color(0.25, 0.6, 1.0)))
	pg.set_meta("bars", rb)
	# Orta: saha
	var pp := Control.new()
	pp.position = Vector2(500, 130)
	pp.size = Vector2(900, 790)
	pp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pg.add_child(pp)
	pp.draw.connect(func(): UiArt.glass(pp, Rect2(Vector2.ZERO, pp.size), 22, Color(0.04, 0.09, 0.2, 0.9), Color(0.01, 0.03, 0.08, 0.92), Color(0.5, 0.7, 1.0, 0.35)))
	var tl := _label(pp, "", 28, Color(1, 0.85, 0.3))
	tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tl.position = Vector2(0, 14)
	tl.size = Vector2(900, 40)
	pitch_view = Control.new()
	pitch_view.position = Vector2(20, 64)
	pitch_view.size = Vector2(860, 710)
	pitch_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pp.add_child(pitch_view)
	pitch_view.set_meta("title", tl)
	pitch_view.draw.connect(_draw_pitch)
	# Sağ: oyun planı
	var sp := PanelContainer.new()
	sp.position = Vector2(1430, 130)
	sp.custom_minimum_size = Vector2(420, 790)
	var spb := _sb(Color(0.03, 0.07, 0.16, 0.9), 22, Color(0.5, 0.7, 1.0, 0.35), 2)
	spb.set_content_margin_all(22)
	sp.add_theme_stylebox_override("panel", spb)
	pg.add_child(sp)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sp.add_child(sv)
	_label(sv, "OYUN PLANI", 28, Color(1, 0.85, 0.35))
	for k in GS.TAC_KEYS:
		var key: String = k
		var row := HBoxContainer.new()
		sv.add_child(row)
		var nl := _label(row, str(GS.TAC_NAMES[key]), 22, Color(0.85, 0.92, 1.0))
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vl := _label(row, GS.tac_word(key), 22, Color(1, 0.85, 0.35))
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 5
		sl.value = GS.tac[key]
		sl.custom_minimum_size = Vector2(370, 44)
		sl.focus_mode = Control.FOCUS_ALL
		for st in [["slider", Color(1, 1, 1, 0.16)], ["grabber_area", Color(0.25, 0.6, 1.0)], ["grabber_area_highlight", Color(1.0, 0.8, 0.2)]]:
			var sbx := _sb(st[1], 5)
			sbx.content_margin_top = 5
			sbx.content_margin_bottom = 5
			sl.add_theme_stylebox_override(st[0], sbx)
		sv.add_child(sl)
		sl.value_changed.connect(func(v: float):
			GS.tac[key] = int(v)
			vl.text = GS.tac_word(key))
		tactic_btns["sl_" + key] = sl
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 26)
		sv.add_child(gap)
	var help := _label(sv, "Plan yalnız senin takımına uygulanır;\nmaçta DURAKLAT menüsünden\ndiziliş de değişir.", 19, Color(1, 1, 1, 0.6))
	help.autowrap_mode = TextServer.AUTOWRAP_OFF
	_action_button(pg, "KAYDET", func(): GS.save(); show_page(taktik_don), Vector2(640, 950), Vector2(360, 88), "green", "pad_a")
	_action_button(pg, "GERİ", func(): GS.save(); show_page(taktik_don), Vector2(1030, 950), Vector2(250, 88), "dark", "pad_b")

func _tactic_text(k: String) -> String:
	var tm := Teams.get_team(_tactic_team())
	match k:
		"dizilis":
			return "  DİZİLİŞ:  " + (GS.user_formation if GS.user_formation != "" else "%s (kulüp)" % tm.formation)
		"anlayis":
			return "  TARZ:  " + (str(Teams.STYLES[GS.user_style]) if GS.user_style != "" else "%s (kulüp)" % str(Teams.STYLES.get(tm.style, "Dengeli")))
		"oto":
			return "  OTO DEĞİŞİKLİK:  " + ("AÇIK" if GS.auto_subs else "KAPALI")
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
		if tactic_btns[k] is Button:
			tactic_btns[k].text = _tactic_text(k)
	if pitch_view:
		(pitch_view.get_meta("title") as Label).text = "%s  •  %s" % [Teams.ad_buyuk(_tactic_team()), _user_form(_tactic_team())]
		pitch_view.queue_redraw()
		(pages["tactics"].get_meta("bars") as Control).queue_redraw()

func _draw_pitch() -> void:
	var ti := _tactic_team()
	_draw_formation_persp(pitch_view, Teams.squad(ti, GS.user_formation), Teams.kit_for(ti, false))

## Perspektif yarı saha: u 0..1 enine, v 0 (orta çizgi, uzak) .. 1 (kendi kalen, yakın).
func _persp(c: Control, u: float, v: float) -> Vector2:
	var w := c.size.x
	var h := c.size.y
	var top_w := w * 0.62
	var y := h * 0.04 + (h * 0.92) * (v * (0.82 + 0.18 * v))
	var ww := lerpf(top_w, w * 0.98, v)
	return Vector2(w * 0.5 + (u - 0.5) * ww, y)

func _draw_formation_persp(c: Control, sq: Array, kit: Dictionary) -> void:
	for i in 10:
		var v0 := i / 10.0
		var v1 := (i + 1) / 10.0
		c.draw_colored_polygon(PackedVector2Array([_persp(c, 0, v0), _persp(c, 1, v0), _persp(c, 1, v1), _persp(c, 0, v1)]),
			Color(0.16, 0.5, 0.19) if i % 2 == 0 else Color(0.13, 0.43, 0.16))
	var lc := Color(1, 1, 1, 0.6)
	c.draw_polyline(PackedVector2Array([_persp(c, 0, 0), _persp(c, 1, 0), _persp(c, 1, 1), _persp(c, 0, 1), _persp(c, 0, 0)]), lc, 3.0)
	var arc := PackedVector2Array()
	for k in 25:
		var an := PI * k / 24.0
		arc.append(_persp(c, 0.5 + cos(an) * 0.15, sin(an) * 0.2))
	c.draw_polyline(arc, lc, 3.0)
	c.draw_polyline(PackedVector2Array([_persp(c, 0.2, 1), _persp(c, 0.2, 0.8), _persp(c, 0.8, 0.8), _persp(c, 0.8, 1)]), lc, 3.0)
	c.draw_polyline(PackedVector2Array([_persp(c, 0.37, 1), _persp(c, 0.37, 0.93), _persp(c, 0.63, 0.93), _persp(c, 0.63, 1)]), lc, 2.0)
	var font := ThemeDB.fallback_font
	var order := range(11)
	order.sort_custom(func(a, b): return float(sq[a].slot.x) > float(sq[b].slot.x))
	for i in order:
		var p: Dictionary = sq[i]
		var sl: Vector2 = p.slot
		var u := 0.5 + sl.y / 62.0
		var v := clampf(1.0 - 0.07 - (sl.x + 50.0) / 46.0 * 0.8, 0.04, 0.97)
		var pos := _persp(c, u, v)
		var sc := lerpf(0.24, 0.34, v)
		var k: Dictionary = kit if p.role != "GK" else {"shirt": Color(0.95, 0.8, 0.1), "shirt2": Color(0.8, 0.6, 0.05), "pattern": 0, "trim": Color.BLACK, "shorts": Color(0.1, 0.1, 0.1)}
		c.draw_circle(pos + Vector2(0, 6), 40 * sc / 0.3, Color(0, 0, 0, 0.25))
		c.draw_set_transform(pos, 0.0, Vector2(sc, sc))
		_draw_kit_at(c, Vector2(0, -44), k)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var num := str(int(p.number))
		var nc: Color = Color.BLACK if (k.get("shirt", Color.WHITE) as Color).get_luminance() > 0.55 else Color.WHITE
		c.draw_string_outline(font, pos + Vector2(-40, 12.0 * sc), num, HORIZONTAL_ALIGNMENT_CENTER, 80, int(30 * sc / 0.3), 5, Color(0, 0, 0, 0.4) if nc == Color.WHITE else Color(1, 1, 1, 0.4))
		c.draw_string(font, pos + Vector2(-40, 12.0 * sc), num, HORIZONTAL_ALIGNMENT_CENTER, 80, int(30 * sc / 0.3), nc)
		var parts := str(p.name).split(" ")
		var lbl := "%s %d" % [parts[parts.size() - 1], int(p.overall)]
		c.draw_string_outline(font, pos + Vector2(-80, 34 * sc / 0.3), lbl, HORIZONTAL_ALIGNMENT_CENTER, 160, 19, 5, Color(0, 0, 0, 0.85))
		c.draw_string(font, pos + Vector2(-80, 34 * sc / 0.3), lbl, HORIZONTAL_ALIGNMENT_CENTER, 160, 19, Color.WHITE)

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
		"kol": return "KOL DÜZENİ: " + GS.PAD_LAYOUTS[GS.pad_layout]
		"fps": return "KARE HIZI: " + GS.FPS_NAMES[GS.fps_mode]
		"titresim": return "TİTREŞİM: " + ("AÇIK" if GS.vibration else "KAPALI")
		"oto": return "AKICILIK AYARI: " + ("OTOMATİK" if GS.auto_quality else "KAPALI")
		"radar": return "MİNİ HARİTA: " + ("AÇIK" if GS.radar else "KAPALI")
		"yazi": return "YORUM YAZISI: " + ("AÇIK" if GS.yorum_yazi else "KAPALI")
		"hiz": return "HIZ GÖSTERGESİ: " + ("AÇIK" if GS.hiz_goster else "KAPALI")
	return k

func _build_settings() -> void:
	var pg := _page("settings")
	var vb := VBoxContainer.new()
	vb.position = Vector2(120, 262)
	vb.add_theme_constant_override("separation", 8)
	pg.add_child(vb)
	for k in ["zorluk", "sure", "kamera", "kalite", "saat", "hava", "yorum", "yazi"]:
		var key: String = k
		var b := _button(vb, _setting_text(key), func(): _cycle_setting(key), 680)
		settings_btns[key] = b
		if not pg.has_meta("first"):
			pg.set_meta("first", b)
	_button(vb, "GERİ", func(): GS.save(); show_page("main"), 680)
	# Güncelleme (sahip 2026-12-13: APEX'teki gibi): sağ sütunda, sürüm bilgisiyle
	var vb2 := VBoxContainer.new()
	vb2.position = Vector2(860, 262)
	vb2.add_theme_constant_override("separation", 8)
	pg.add_child(vb2)
	# Controller-related settings share one row, keeping all existing settings visible.
	var pad_row := HBoxContainer.new()
	pad_row.add_theme_constant_override("separation", 8)
	vb2.add_child(pad_row)
	var layout_btn := _button(pad_row, _setting_text("kol"), func(): _cycle_setting("kol"), 442, 74, 28)
	settings_btns["kol"] = layout_btn
	duo_btn = _button(pad_row, "Gamepad Plus", _open_duo, 270, 74, 30)
	duo_btn.name = "gamepad_plus_btn"
	duo_btn.tooltip_text = "Aynı cihazda iki ayrı oyun koluyla karşılıklı maç"
	for k in ["fps", "oto", "hiz", "radar", "titresim"]:
		var key: String = k
		settings_btns[key] = _button(vb2, _setting_text(key), func(): _cycle_setting(key), 720)
	var left_first: Button = settings_btns["zorluk"]
	var next_right: Button = settings_btns["fps"]
	left_first.focus_neighbor_right = left_first.get_path_to(layout_btn)
	layout_btn.focus_neighbor_left = layout_btn.get_path_to(left_first)
	layout_btn.focus_neighbor_right = layout_btn.get_path_to(duo_btn)
	layout_btn.focus_neighbor_bottom = layout_btn.get_path_to(next_right)
	duo_btn.focus_neighbor_left = duo_btn.get_path_to(layout_btn)
	duo_btn.focus_neighbor_right = duo_btn.get_path_to(duo_btn)
	duo_btn.focus_neighbor_bottom = duo_btn.get_path_to(next_right)
	next_right.focus_neighbor_top = next_right.get_path_to(layout_btn)
	var kh := _label(vb2, "", 22, Color(0.75, 0.85, 1.0, 0.85))
	kh.custom_minimum_size = Vector2(720, 96)
	kh.autowrap_mode = TextServer.AUTOWRAP_WORD
	settings_btns["kol_help"] = kh
	_kol_help()
	_build_update_row(vb2)
	_label(vb2, "SÜRÜM %s" % GS.VERSION_NAME, 26, Color(0.75, 0.8, 0.9))
	updater = Updater.new()
	add_child(updater)
	updater.closed.connect(func(): if pages["settings"].visible: update_btn.grab_focus())

func _build_update_row(parent: VBoxContainer, usage_action: Callable = Callable(), usage_label: String = "") -> void:
	# ARENA gibi lacivert/mavi çerçeveli, tek dokunuşluk güncelleme; ölçüm varsa aynı satır.
	var holder: Control = parent
	var width := 720
	var font := FONT_BIG
	if usage_action.is_valid():
		var action_row := HBoxContainer.new()
		action_row.add_theme_constant_override("separation", 8)
		parent.add_child(action_row)
		holder = action_row
		width = 432
		font = 27
	update_btn = _button(holder, "↓ DERBİ GÜNCELLE", _on_update_pressed, width, 74, font)
	update_btn.name = "update_btn"
	update_btn.tooltip_text = "Google Play'de güncellemeyi aç" if Updater.use_play() else "Yeni Test sürümünü denetle, indir ve kur"
	update_btn.add_theme_stylebox_override("normal", _sb(Color(0.043, 0.082, 0.157, 0.98), 24, Color(0.184, 0.482, 0.898), 3))
	update_btn.add_theme_color_override("font_color", Color(0.70, 0.86, 1.0))
	if usage_action.is_valid():
		var usage_btn := _button(holder, usage_label, usage_action, 280, 74, 23)
		usage_btn.name = "usage_btn"
		usage_btn.tooltip_text = "İsteğe bağlı kullanım ölçümü"

func _audit_update_target() -> void:
	await get_tree().process_frame
	if not GS.pad_audit_enabled or cur_page != "settings" or not is_instance_valid(update_btn):
		return
	var center := update_btn.get_global_rect().get_center()
	var area := get_viewport().get_visible_rect().size
	if area.x > 0.0 and area.y > 0.0:
		print("DERBI_UPDATE_TARGET x=%d y=%d" % [roundi(center.x / area.x * 10000.0), roundi(center.y / area.y * 10000.0)])

func _on_update_pressed() -> void:
	if GS.pad_audit_enabled:
		print("DERBI_UPDATE_TAP channel=" + ("play" if Updater.use_play() else "test"))
	updater.check_manual()
	if GS.pad_audit_enabled:
		print("DERBI_UPDATE_RESULT state=%s modal=%s" % [updater.state, str(updater.is_open())])

func _build_online() -> void:
	var pg := _page("online")
	var wrap := PanelContainer.new()
	wrap.position = Vector2(400, 190)
	wrap.size = Vector2(1120, 760)
	wrap.add_theme_stylebox_override("panel", _sb(Color(0.025, 0.07, 0.14, 0.96), 24, Color(0.24, 0.65, 1.0), 2))
	pg.add_child(wrap)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	wrap.add_child(vb)
	var title := _label(vb, "ONLINE • ÖZEL MAÇ", 42)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var detail := _label(vb, "İnternet üzerinden iki gerçek oyuncu. Aynı oda kodunu paylaşın.", 26)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	online_code = LineEdit.new()
	online_code.placeholder_text = "ODA KODU"
	online_code.max_length = 24
	online_code.custom_minimum_size = Vector2(900, 72)
	online_code.add_theme_font_size_override("font_size", 32)
	vb.add_child(online_code)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row)
	var host := _button(row, "ODA OLUŞTUR", func(): net.create_room(), 480, 70, 28)
	host.name = "create_room"
	var join := _button(row, "ODAYA KATIL", func(): net.open_room(online_code.text, 1), 480, 70, 28)
	join.name = "join_room"
	pg.set_meta("first", host)
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(row2)
	_button(row2, "KODU KOPYALA", func(): if not net.code.is_empty(): DisplayServer.clipboard_set(net.code), 480, 70, 28)
	_button(row2, "BAĞLANTIYI KES", func(): net.leave(), 480, 70, 28)
	var teamrow := HBoxContainer.new()
	teamrow.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(teamrow)
	online_home = OptionButton.new()
	online_away = OptionButton.new()
	for opt in [online_home, online_away]:
		opt.custom_minimum_size = Vector2(480, 68)
		opt.add_theme_font_size_override("font_size", 26)
		teamrow.add_child(opt)
		for i in Teams.count():
			opt.add_item(str(Teams.get_team(i).name), i)
	online_home.select(GS.home_team)
	online_away.select(GS.away_team)
	online_start = _button(vb, "MAÇI BAŞLAT • EV SAHİBİ", func(): net.try_start(online_home.get_selected_id(), online_away.get_selected_id()), 960, 72, 30)
	online_status = _label(vb, "Oda oluşturun veya arkadaşınızın koduyla katılın.", 26)
	online_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	online_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(vb, "GERİ", func(): net.leave(); show_page("main"), 960, 68, 28)
	net.changed.connect(_online_changed)
	net.started.connect(_online_start_match)
	_online_changed()

func _online_changed() -> void:
	if online_status == null: return
	if net.seat == 0 and not net.code.is_empty():
		online_code.text = net.code
	online_status.text = net.status if not net.status.is_empty() else "Oda oluşturun veya arkadaşınızın koduyla katılın."
	if net.ping_ms >= 0: online_status.text += "   •   %d ms" % net.ping_ms
	online_start.disabled = not (net.seat == 0 and net.paired and net.connected)
	online_home.disabled = net.seat != 0 and net.seat != -1
	online_away.disabled = online_home.disabled

func _online_start_match(c: Dictionary) -> void:
	if not net.active: return
	var h := clampi(int(c.home), 0, Teams.count() - 1)
	var a := clampi(int(c.away), 0, Teams.count() - 1)
	if h == a:
		net.leave()
		return
	var backup := {}
	for k in ["home_team", "away_team", "match_kind", "duration_idx", "difficulty", "user_formation", "user_style", "time_of_day", "weather", "night", "formalar"]:
		backup[k] = GS.get(k)
	GS.set_meta("online_backup", backup)
	GS.home_team = h
	GS.away_team = a
	GS.match_kind = "friendly"
	GS.duration_idx = 1
	GS.difficulty = 1
	GS.user_formation = ""
	GS.user_style = ""
	GS.time_of_day = 2
	GS.weather = 0
	GS.night = true
	GS.formalar = [-1, -1]
	GS.match_title = "ONLINE • ÖZEL MAÇ"
	_start(false, false)

func _kol_help() -> void:
	var t := "A pas • X şut/kayarak • B orta/ayakta • Y ara pas • A+X baskı • R1 depar" if GS.pad_layout == 0 else "A pas • B şut/kayarak • X orta/ayakta • Y ara pas • A+B baskı • R1 depar"
	var combo := "R2+X" if GS.pad_layout == 0 else "R2+B"
	(settings_btns["kol_help"] as Label).text = t + "\nL1 değiştir • L2 sol / R2 sağ çalım • " + combo + " özel şut • L2/R2 basılı: top koru"
	if info_lbl:
		info_lbl.text = _controls_line()

func _controls_line() -> String:
	if GS.pad_layout == 0:
		return "HÜCUM  A: Pas  X: Şut  B: Orta  Y: Ara pas  RB: Koş  LB: Değiştir     SAVUNMA  A: Baskı  A+X: Faulsüz top kapma  X: Kayarak  B: Ayakta müdahale"
	return "HÜCUM  A: Pas  B: Şut  X: Orta  Y: Ara pas  RB: Koş  LB: Değiştir     SAVUNMA  A: Baskı  A+B: Faulsüz top kapma  B: Kayarak  X: Ayakta müdahale"

func _cycle_setting(k: String) -> void:
	match k:
		"zorluk": GS.difficulty = (GS.difficulty + 1) % GS.DIFF_NAMES.size()
		"sure": GS.duration_idx = (GS.duration_idx + 1) % GS.DURATIONS.size()
		"kamera": GS.camera_mode = (GS.camera_mode + 1) % GS.CAMERA_NAMES.size()
		"kalite":
			GS.quality = (GS.quality + 1) % GS.QUALITY_NAMES.size()
			GS.hiz.sifirla()
		"saat":
			GS.time_of_day = (GS.time_of_day + 1) % 3
			GS.night = GS.time_of_day == 2
		"hava": GS.weather = (GS.weather + 1) % 2
		"yorum": GS.commentary_voice = not GS.commentary_voice
		"kol":
			GS.pad_layout = (GS.pad_layout + 1) % GS.PAD_LAYOUTS.size()
			GS.setup_input()
			_kol_help()
		"fps":
			GS.fps_mode = (GS.fps_mode + 1) % GS.FPS_NAMES.size()
			GS.apply_fps()
		"oto":
			GS.auto_quality = not GS.auto_quality
			GS.hiz.sifirla()
		"radar": GS.radar = not GS.radar
		"yazi": GS.yorum_yazi = not GS.yorum_yazi
		"hiz": GS.hiz_goster = not GS.hiz_goster
		"titresim":
			GS.vibration = not GS.vibration
			GS.buzz("test")
	settings_btns[k].text = _setting_text(k)
	GS.save()

# ---------------------------------------------------------------- maça geçiş
func _start(demo: bool, save_picks := true) -> void:
	if demo:
		GS.clear_pair()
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

# 3.36: takım, forma ve maç sayfalarında iki takımın yıldızı kendi formasıyla sahada durur (3B, maçtaki modelin aynısı);
# arkada karartılmış stadyum, ışık yayı ve çimde turkuaz sis. Maçta hiçbiri yok, hıza etkisi olmaz.
const SAHNE := ["teams", "forma", "plan"]
var kahraman: Array = [null, null]
var kahraman_id := [-1, -1]
var yan_yazi: Array = []
var sahne_perde: MeshInstance3D
func _build_heroes() -> void:
	hero_root = Node3D.new()
	add_child(hero_root)
	sahne_perde = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(16.0, 7.4)
	sahne_perde.mesh = qm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/menu_sahne.gdshader")
	sahne_perde.material_override = sm
	sahne_perde.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hero_root.add_child(sahne_perde)
	var yer := MeshInstance3D.new()          # çimin üstünde aynı sis
	var pm := PlaneMesh.new()
	pm.size = Vector2(16.0, 13.0)
	yer.mesh = pm
	var ym := ShaderMaterial.new()
	ym.shader = load("res://shaders/menu_zemin.gdshader")
	yer.material_override = ym
	yer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	yer.position = Vector3(0, 0.02, Stadium.HZ - 2.5)
	hero_root.add_child(yer)
	for i in 2:
		var l := Label.new()
		l.text = "İÇ SAHA" if i == 0 else "DEPLASMAN"
		l.add_theme_font_size_override("font_size", 96)
		l.add_theme_color_override("font_color", Color(1, 1, 1, 0.92))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.rotation = -PI * 0.5
		ui.get_parent().add_child(l)
		ui.get_parent().move_child(l, ui.get_index())
		yan_yazi.append(l)
	get_viewport().size_changed.connect(_yan_yerlestir)
	_yan_yerlestir()

func _yan_yerlestir() -> void:
	var vs := get_viewport().get_visible_rect().size
	for i in yan_yazi.size():
		var l: Label = yan_yazi[i]
		var s2 := l.get_minimum_size()
		l.size = s2
		l.position = Vector2(26.0 if i == 0 else vs.x - 26.0 - s2.y, vs.y * 0.5 + s2.x * 0.5)

func _star_player(ti: int) -> Dictionary:
	var sq := Teams.squad(ti)
	var best: Dictionary = sq[10]
	for i in 11:
		if sq[i].role == "FWD" and int(sq[i].overall) > int(best.overall):
			best = sq[i]
	return best

func _update_heroes() -> void:
	if hero_root == null:
		return
	var show := cur_page in SAHNE and (cur_page != "plan" or plan_tab == "mac")
	hero_root.visible = show
	if shade_rect:
		shade_rect.color = Color(0.0, 0.02, 0.06, 0.0 if show else 0.5)
	for l: Label in yan_yazi:
		l.visible = show and get_viewport().get_visible_rect().size.x > 2050.0
	if not show:
		return
	var kits: Array = GS.maclik_formalar()
	for i in 2:
		var ti: int = GS.home_team if i == 0 else GS.away_team
		if kahraman[i] == null or kahraman_id[i] != ti:
			if kahraman[i]:
				kahraman[i].queue_free()
			var d := _star_player(ti)
			var fb := Footballer.new()
			hero_root.add_child(fb)
			fb.setup(i, 9, d, kits[i], kits[i])
			fb.set_process(false)
			fb.position = Vector3(-1.62 if i == 0 else 1.62, 0.0, Stadium.HZ - 1.2)
			fb.rotation.y = 0.3 if i == 0 else -0.3
			fb.model.yakin(true)
			kahraman[i] = fb
			kahraman_id[i] = ti
			PlayerModel.plate_flush()
		else:
			kahraman[i].set_kit(kits[i])

func _process(delta: float) -> void:
	if duo_panel and duo_panel.visible and is_instance_valid(duo_diag):
		duo_diag_elapsed += delta
		if duo_diag_elapsed >= 0.25:
			duo_diag_elapsed = 0.0
			duo_diag.text = GS.pad_diagnostic()
	t += delta
	if cur_page == "main" and home_atmosphere and GS.quality > 0:
		menu_motion_tick += delta
		if menu_motion_tick >= 0.083:
			menu_motion_tick = 0.0
			home_atmosphere.queue_redraw()
	if hero_root and hero_root.visible:
		# Kenar çizgisinden, iki yıldız oyuncunun arasından karşı tribüne bakan neredeyse sabit kamera
		cam.fov = 33
		cam.position = Vector3(sin(t * 0.13) * 0.03, 1.16, Stadium.HZ + 2.7)
		cam.look_at(Vector3(0.0, 0.99, Stadium.HZ - 1.2), Vector3.UP)
		sahne_perde.global_transform = Transform3D(cam.global_transform.basis, cam.global_position - cam.global_transform.basis.z * 8.9)
		for i in 2:
			var fb: Footballer = kahraman[i]
			if fb:
				var u := t * 0.55 + i * 2.1
				# 3.38: iki oyuncu hiçbir zaman aynı duruşta değil; duruşlar yumuşakça değişir
				var js: Array = [PlayerModel.J_BELDE, PlayerModel.J_RAHAT, PlayerModel.J_ARMA, PlayerModel.J_ESNE, PlayerModel.J_ARKADA] if i == 0 else [PlayerModel.J_KAVUSUK, PlayerModel.J_TEKEL, PlayerModel.J_FORMA, PlayerModel.J_ARKADA, PlayerModel.J_RAHAT]
				var jt := t + 1.2 + i * 3.7
				var ju := fmod(jt, 8.5)
				fb.model.jest = Vector2(js[int(jt / 8.5) % js.size()], minf(clampf(ju / 0.9, 0.0, 1.0), clampf((8.5 - ju) / 0.9, 0.0, 1.0)))
				fb.model.pose("run", t + i * 1.7, 0.0, 0.0, 1.0, Vector2(sin(u) * 0.012, 0.0), Vector2.ZERO, Vector2(sin(u * 0.6) * 0.25, 0.0), 0)
				fb.model.life(delta, "run", 0.0)
	elif cur_page != "main":
		cam.fov = 50
		var a := t * 0.06
		cam.position = Vector3(sin(a) * 62.0, 24.0 + sin(t * 0.2) * 3.0, cos(a) * 46.0)
		cam.look_at(Vector3(0, 0, 0), Vector3.UP)
	if (duo_panel and duo_panel.visible) or (updater and updater.is_open()):
		return
	if duo_back_guard:
		# The very same Back press must not cascade from the pairing sheet to Settings and then home.
		if not Input.is_action_pressed("ui_cancel"):
			duo_back_guard = false
		return
	if GS.local_two and cur_page == "teams":
		_duo_team_maybe_start()
		return
	if Input.is_action_just_pressed("ui_cancel") and not pages["main"].visible:
		GS.save()
		show_page("forma" if pages["plan"].visible else ("teams" if pages["forma"].visible else (taktik_don if pages["tactics"].visible else (sec_don if pages["sec"].visible else "main"))))


var duo_resume := false
var duo_layer: ColorRect
func _open_duo(resume := false) -> void:
	duo_resume = resume
	if not resume:
		GS.begin_pair()
	else:
		GS.pad_join_open = true
	if not duo_panel:
		duo_layer = ColorRect.new()
		duo_layer.color = Color(0.015, 0.03, 0.06, 0.93)
		duo_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		duo_layer.mouse_filter = Control.MOUSE_FILTER_STOP
		ui.add_child(duo_layer)
		duo_panel = PanelContainer.new()
		duo_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		duo_panel.offset_left = -520
		duo_panel.offset_top = -340
		duo_panel.offset_right = 520
		duo_panel.offset_bottom = 340
		duo_panel.add_theme_stylebox_override("panel", _sb(Color(0.03, 0.07, 0.14), 24, Color(0.25, 0.55, 0.95), 3))
		duo_layer.add_child(duo_panel)
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 24)
		duo_panel.add_child(vb)
		var title := _label(vb, "GAMEPAD PLUS", 52, Color(1, 0.86, 0.4))
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var msg := _label(vb, "USB veya Bluetooth ile iki kol bağlayın.
Önce 1., sonra 2. kolda herhangi bir tuşa basın
veya çubuğu oynatıp bırakın.", 30, Color(0.89, 0.94, 1))
		msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duo_status = _label(vb, "", 33, Color.WHITE)
		duo_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duo_diag = _label(vb, "", 22, Color(0.75, 0.85, 1))
		duo_diag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duo_diag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var note := _label(vb, "İki ayrı cihaz olarak algılanması gerekir. Aynı kol iki oyuncu olamaz.", 24, Color(0.65, 0.79, 0.95))
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		duo_go = _button(vb, "TAKIMLARI SEÇ", _confirm_duo, 740)
		duo_cancel = _button(vb, "GERİ", _close_duo, 740)
		duo_go.focus_neighbor_bottom = duo_go.get_path_to(duo_cancel)
		duo_cancel.focus_neighbor_top = duo_cancel.get_path_to(duo_go)
		GS.pad_pair_changed.connect(_duo_refresh)
	duo_layer.visible = true
	duo_panel.visible = true
	_duo_refresh()
	if duo_go.disabled:
		duo_cancel.grab_focus()
	else:
		duo_go.grab_focus()

func _duo_refresh() -> void:
	if not is_instance_valid(duo_panel) or not duo_panel.visible:
		return
	var names: Array[String] = []
	for i in 2:
		var n: String = GS.pad_name(i)
		names.append("%d. OYUNCU: %s" % [i + 1, "Kol bekleniyor" if GS.two_pads[i] < 0 else ("%s (#%d) · %s" % [n if not n.is_empty() else "Oyun kolu", GS.two_pads[i], "Hazır" if GS.pad_seat_ready(i) else "Tuşu / çubuğu bırak"])])
	duo_status.text = "
".join(names)
	duo_go.disabled = not GS.pads_ready()
	duo_diag.text = GS.pad_diagnostic()
	if not duo_go.disabled:
		duo_go.grab_focus()
	else:
		duo_cancel.grab_focus()

func _close_duo() -> void:
	if duo_panel:
		duo_panel.visible = false
		duo_layer.visible = false
	_duo_team_exit()

func _confirm_duo() -> void:
	if not GS.pads_ready():
		return
	duo_layer.visible = false
	duo_panel.visible = false
	GS.local_two = true
	GS.pad_join_open = false
	GS.flush_pad_edges()
	GS.match_kind = "friendly"
	if duo_resume and cur_page != "teams":
		_start_quick()
	else:
		_reset_duo_team_selection()
		show_page("teams")
