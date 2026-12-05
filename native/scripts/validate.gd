extends SceneTree
## CI doğrulaması: menü, CPU-CPU tam maç simülasyonu (iki yarı), insan kontrolü (sentetik kol olayları).
## godot --headless --fixed-fps 60 --path native --script res://scripts/validate.gd

const HALF_REAL := 75.0

func _initialize() -> void:
	call_deferred("_run")

func _fail(msgs: Array) -> void:
	for m in msgs:
		printerr("FAIL: ", m)
	quit(1)

var _hud

func _touch(i: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = down
	_hud._input(e)   # başsız modda ekran dokunuşu düğümlere ulaşmaz, doğrudan veriliyor

func _drag(i: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = i
	e.position = p
	_hud._input(e)

func _pad_button(b: int, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 3
	e.button_index = b
	e.pressed = pressed
	Input.parse_input_event(e)

func _pad_axis(a: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 3
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.demo = true
	var menu: Node = (load("res://scenes/MainMenu.tscn") as PackedScene).instantiate()
	root.add_child(menu)
	for i in 10:
		await process_frame
	var focus := root.gui_get_focus_owner()
	if not (focus is Button):
		_fail(["Ana menüde odaklı düğme yok (kol gezinmesi)"])
		return
	print("MENU OK: odak '%s'" % focus.text)
	menu.queue_free()
	await process_frame

	# --- CPU - CPU maç
	gs.demo = true
	gs.quality = 0
	var m: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(m)
	await physics_frame
	m.time_rate = m.HALF_GAME / HALF_REAL
	var states := {}
	var holders := 0
	var last_holder = null
	var frames := 0
	var max_frames := int((HALF_REAL * 2.0 + 120.0) * 60.0)
	while m.state != "fulltime" and frames < max_frames:
		await physics_frame
		frames += 1
		states[m.state] = true
		if m.state == "restart":
			states["r_" + m.restart_kind] = true
		if m.holder != last_holder and m.holder != null:
			holders += 1
			last_holder = m.holder
		var b: Vector3 = m.ball.position
		if is_nan(b.x) or is_nan(b.y) or absf(b.x) > 80 or absf(b.z) > 60 or b.y > 60:
			_fail(["Top geçersiz konumda: %s (durum %s)" % [b, m.state]])
			return
	var st: Dictionary = m.stats
	print("SIM: %d kare, skor %d-%d, şut %s, isabet %s, pas %s, faul %s, korner %s, top sahibi değişimi %d" % [frames, m.score[0], m.score[1], st.shots, st.on_target, st.passes, st.fouls, st.corners, holders])
	print("DURUMLAR: ", states.keys())
	var f := []
	if m.state != "fulltime":
		f.append("Maç bitmedi (durum %s)" % m.state)
	if not states.has("halftime"):
		f.append("Devre arası yok")
	if st.passes[0] + st.passes[1] < 40:
		f.append("Çok az pas: %s" % [st.passes])
	if st.shots[0] + st.shots[1] < 2:
		f.append("Çok az şut: %s" % [st.shots])
	if holders < 30:
		f.append("Top sahibi az değişti: %d" % holders)
	if not (states.has("r_throw_in") or states.has("r_goal_kick") or states.has("r_corner") or states.has("r_free_kick") or states.has("goal") or st.on_target[0] + st.on_target[1] > 0):
		f.append("Hiç duran top, gol ya da isabetli şut olmadı")
	if m.hud.result_panel.visible == false:
		f.append("Sonuç ekranı görünmedi")
	if not f.is_empty():
		_fail(f)
		return
	m.queue_free()
	await process_frame
	paused = false

	# --- Derinlik: baraj, kart/ihraç, oyuncu değişikliği, kupa uzatması ve penaltı atışları
	gs.demo = true
	gs.match_kind = "cup"
	var c: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(c)
	for i in 5:
		await physics_frame
	c._begin_restart("free_kick", 0, Vector3(c.dir_of(0) * (c.HX - 22.0), 0, 4.0))
	var wall_n: int = c.wall.size()
	if wall_n < 3:
		_fail(["Serbest vuruşta baraj kurulmadı (%d)" % wall_n])
		return
	print("WALL OK: %d oyuncu" % wall_n)
	var victim: Footballer = null
	for q in c.teams[1]:
		if q.role == "DEF":
			victim = q
			break
	c._give_card(victim, "yellow")
	c._give_card(victim, "yellow")
	if c.teams[1].size() != 10 or c.players.has(victim) or c.cards.size() != 2:
		_fail(["İkinci sarı kart ihraç etmedi (%d oyuncu, %d kart)" % [c.teams[1].size(), c.cards.size()]])
		return
	var sp: Footballer = c.teams[0][6]
	var old_name: String = sp.pname
	c._substitute(sp, 1)
	if sp.pname == old_name or c.bench[0].size() != 6 or c.subs_left[0] != 4:
		_fail(["Oyuncu değişikliği yapılmadı"])
		return
	print("CARDS+SUBS OK: %s → %s" % [old_name, sp.pname])
	for i in 400:
		await physics_frame
		if c.state == "play":
			break
	c.time_rate = 90.0
	c.score = [1, 1]
	c.half = 2
	c.added = [1, 1, 0, 0]
	c.game_time = c.half_end(2) - 5.0
	var cstates := {}
	var cf := 0
	while c.state != "fulltime" and cf < 60 * 260:
		await physics_frame
		cf += 1
		cstates[c.state] = true
		var bb: Vector3 = c.ball.position
		if is_nan(bb.x) or absf(bb.x) > 80 or absf(bb.z) > 60:
			_fail(["Top geçersiz konumda (kupa testi): %s, durum %s" % [bb, c.state]])
			return
	var res: Dictionary = gs.last_result
	var pens: Array = res.get("pens", [])
	print("CUP: %d kare, durumlar %s, skor %s, penaltılar %s, kazanan %s, MOTM %s" % [cf, cstates.keys(), res.get("score"), pens, res.get("winner"), res.get("motm", {}).get("name", "-")])
	if c.state != "fulltime" or not cstates.has("et_break"):
		_fail(["Kupa maçı uzatmaya/sona ulaşmadı (durum %s)" % c.state])
		return
	if res.score[0] == res.score[1] and (pens.size() != 2 or pens[0] == pens[1]):
		_fail(["Beraberlikte penaltı atışları sonuç vermedi: %s" % [pens]])
		return
	if res.get("ratings", []).size() != 2 or res.motm.is_empty():
		_fail(["Oyuncu notları / maçın oyuncusu yok"])
		return
	c.queue_free()
	await process_frame
	paused = false
	# Penaltı atışları (doğrudan)
	var so: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(so)
	for i in 400:
		await physics_frame
		if so.state == "play":
			break
	so._start_shootout()
	var sf := 0
	var max_hist := 0
	while so.state != "fulltime" and sf < 60 * 200:
		await physics_frame
		sf += 1
		max_hist = maxi(max_hist, so.so_hist[0].size() + so.so_hist[1].size())
	var sres: Dictionary = gs.last_result
	var sp2: Array = sres.get("pens", [])
	print("SHOOTOUT: %d kare, atış %d, sonuç %s, geçmiş %s" % [sf, max_hist, sp2, so.so_hist])
	if so.state != "fulltime" or sp2.size() != 2 or sp2[0] == sp2[1] or max_hist < 6:
		_fail(["Penaltı atışları tamamlanmadı (durum %s, %s)" % [so.state, sp2]])
		return
	so.queue_free()
	gs.match_kind = "friendly"
	await process_frame
	paused = false

	# --- İnsan kontrolü
	gs.demo = false
	var h: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(h)
	for i in 5:
		await physics_frame
	if h.controlled == null:
		_fail(["İnsan takımı için kontrol edilen oyuncu yok"])
		return
	# Tanıtım: A ile geç, sonra santra
	if h.state != "intro":
		_fail(["Maç tanıtımla başlamadı (durum %s)" % h.state])
		return
	for i in 40:
		await physics_frame
	_pad_button(JOY_BUTTON_A, true)
	await physics_frame
	await physics_frame
	_pad_button(JOY_BUTTON_A, false)
	for i in 400:
		await physics_frame
		if h.state == "restart" and h.state_t > 1.0:
			break
	if h.state != "restart":
		_fail(["Tanıtım geçilemedi (durum %s)" % h.state])
		return
	print("INTRO SKIP OK")
	_pad_button(JOY_BUTTON_A, true)
	await physics_frame
	await physics_frame
	_pad_button(JOY_BUTTON_A, false)
	for i in 10:
		await physics_frame
	if h.state != "play":
		_fail(["A ile santra yapılamadı (durum %s)" % h.state])
		return
	print("KICKOFF PAD OK")
	var p = h.controlled
	var start: Vector3 = p.position
	_pad_axis(JOY_AXIS_LEFT_X, 1.0)
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, true)
	for i in 60:
		await physics_frame
	_pad_axis(JOY_AXIS_LEFT_X, 0.0)
	_pad_button(JOY_BUTTON_RIGHT_SHOULDER, false)
	var moved: float = (h.controlled.position - start).length() if h.controlled == p else 99.0
	if moved < 4.0:
		_fail(["Kol ile oyuncu hareket etmedi (%.2f m)" % moved])
		return
	print("PAD MOVE OK: %.1f m" % moved)
	# Pause (START) çalışıyor mu
	_pad_button(JOY_BUTTON_START, true)
	await process_frame
	await process_frame
	_pad_button(JOY_BUTTON_START, false)
	await process_frame
	if not paused or not h.hud.pause_panel.visible:
		_fail(["START ile duraklatma açılmadı"])
		return
	if not (root.gui_get_focus_owner() is Button):
		_fail(["Duraklatma menüsünde odak yok"])
		return
	paused = false
	h.hud.pause_panel.visible = false
	print("PAUSE PAD OK")
	# Çoklu dokunuş: analog (parmak 0) basılıyken düğmeye (parmak 1) basılabilmeli
	var hud = h.hud
	_hud = hud
	hud.touch_root.visible = true
	var vp: Vector2 = h.get_viewport().get_visible_rect().size
	_touch(0, Vector2(vp.x * 0.14, vp.y * 0.75), true)
	_drag(0, Vector2(vp.x * 0.14 + 90, vp.y * 0.75))
	var btn: Button = hud._btns[1]
	var want: String = hud.TOUCH_DEFS[1][0] if hud._attacking else hud.TOUCH_DEFS[1][1]
	_touch(1, btn.get_global_rect().get_center(), true)
	var ok_multi: bool = Input.is_action_pressed(want) and hud.touch_stick.length() > 0.5
	_touch(1, btn.get_global_rect().get_center(), false)
	_touch(0, Vector2(vp.x * 0.14 + 90, vp.y * 0.75), false)
	if not ok_multi or Input.is_action_pressed(want):
		_fail(["Analog + düğme aynı anda çalışmadı (%s, analog %.2f)" % [want, hud.touch_stick.length()]])
		return
	print("MULTITOUCH OK: " + want)
	print("VALIDATION PASSED")
	quit(0)
