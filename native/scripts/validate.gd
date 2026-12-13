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
	# Menü sayfaları (boş ve dolu lig/kupa) kol ile gezilebilir olmalı
	gs.league = {}
	gs.cup = {}
	var pages_ok := []
	for round_i in 2:
		if round_i == 1:
			gs.league = Competition.league_new(3)
			Competition.league_play_week(gs.league)
			gs.cup = Competition.cup_new(3)
		for pg in ["teams", "plan", "league", "cup", "tactics", "settings", "squad", "main"]:
			menu.show_page(pg)
			await process_frame
			var fo := root.gui_get_focus_owner()
			if not (fo is Button) or not fo.is_visible_in_tree():
				_fail(["Menü sayfasında odak yok: %s (tur %d)" % [pg, round_i]])
				return
			pages_ok.append(pg)
	print("MENU PAGES OK: %d sayfa" % pages_ok.size())
	# Kol ile menü gezinmesi (kol 0 olmayan Bluetooth kol, device 3): sağ -> LİG, A -> sayfa açılır
	menu.show_page("main")
	for i in 3:
		await process_frame
	for step in [[JOY_BUTTON_DPAD_RIGHT, "league_tile"], [JOY_BUTTON_DPAD_LEFT, "quick_tile"], [JOY_BUTTON_A, "teams"], [JOY_BUTTON_A, "plan"], [JOY_BUTTON_B, "teams"]]:
		_pad_button(step[0], true)
		for i in 3:
			await process_frame
		_pad_button(step[0], false)
		for i in 3:
			await process_frame
		var want: String = step[1]
		var ok := false
		if want.ends_with("_tile"):
			ok = root.gui_get_focus_owner() == menu.tiles[want.trim_suffix("_tile")]
		else:
			ok = menu.pages[want].visible and root.gui_get_focus_owner() != null
		if not ok:
			_fail(["Kol ile menü gezinmesi başarısız: %s" % want])
			return
	print("MENU PAD OK")
	# 2.3.0: maç öncesi sekmeleri, kadro sayfası, KLASİK kol düzeni
	for tb in ["taktik", "istatistik", "form", "kadro"]:
		menu.plan_tab = tb
		menu.show_page("plan")
		await process_frame
		if not (root.gui_get_focus_owner() is Button):
			_fail(["Maç öncesi sekmesinde odak yok: %s" % tb])
			return
	gs.pad_layout = 1
	gs.setup_input()
	var shoot_b := -1
	for e in InputMap.action_get_events("shoot"):
		if e is InputEventJoypadButton:
			shoot_b = e.button_index
	gs.pad_layout = 0
	gs.setup_input()
	if shoot_b != JOY_BUTTON_B:
		_fail(["KLASİK kol düzeninde şut B olmalı (%d)" % shoot_b])
		return
	print("MENU 2.3 OK: sekmeler, kadro, kol düzeni")
	# Güncelleme: sürüm seçimi + AYARLAR'daki kart (B kartı kapatır, sayfa değişmez)
	var rels := [
		{"name": "DERBİ Android 9.9.9", "body": "versionCode=%d" % (gs.VERSION_CODE + 5), "assets": []},
		{"name": "DERBİ Android 9.0.0", "body": "x versionCode=%d. y" % (gs.VERSION_CODE + 2), "assets": [{"name": "DERBI-Android.apk", "browser_download_url": "https://x/a.apk"}]},
		{"name": "eski", "body": "versionCode=%d" % gs.VERSION_CODE, "assets": [{"name": "o.apk", "browser_download_url": "https://x/o.apk"}]},
	]
	var pick: Dictionary = Updater.pick_release(rels, gs.VERSION_CODE)
	if pick.get("code", 0) != gs.VERSION_CODE + 2 or not Updater.pick_release([rels[2]], gs.VERSION_CODE).is_empty():
		_fail(["Güncelleme sürüm seçimi yanlış: %s" % pick])
		return
	menu.show_page("settings")
	await process_frame
	menu.update_btn.emit_signal("pressed")
	await process_frame
	if not menu.updater._panel.visible or menu.updater.state != "checking":
		_fail(["Güncelleme kartı açılmadı"])
		return
	menu.updater.state = "info"   # ağ yok: denetim sonucunu bekleme
	_pad_button(JOY_BUTTON_B, true)
	for i in 3:
		await process_frame
	_pad_button(JOY_BUTTON_B, false)
	for i in 3:
		await process_frame
	if menu.updater._panel.visible or not menu.pages["settings"].visible or root.gui_get_focus_owner() != menu.update_btn:
		_fail(["B ile güncelleme kartı kapanmadı / sayfa değişti: açık %s ayarlar %s odak %s" % [menu.updater._panel.visible, menu.pages["settings"].visible, root.gui_get_focus_owner()]])
		return
	print("UPDATER OK")
	menu.queue_free()
	await process_frame

	# --- Lig ve kupa mantığı
	var lg := Competition.league_new(5)
	var guard := 0
	while not lg.done and guard < 40:
		Competition.league_play_week(lg)
		guard += 1
	var tbl := Competition.table(lg)
	var games := 0
	var pts := 0
	var gl := 0
	for r: Dictionary in tbl:
		games += int(r.o)
		pts += int(r.p)
		gl += int(r.ag)
		if int(r.o) != Teams.count() - 1:
			_fail(["Ligde %s %d maç oynadı" % [Teams.get_team(r.team).name, r.o]])
			return
	var sc_total := 0
	for k in lg.scorers:
		sc_total += int(lg.scorers[k])
	var pairs := {}
	for w in lg.fixtures:
		for g in w:
			pairs["%d-%d" % [mini(g[0], g[1]), maxi(g[0], g[1])]] = true
	if not lg.done or games != Teams.count() * (Teams.count() - 1) or pairs.size() != Teams.count() * (Teams.count() - 1) / 2 or sc_total != gl:
		_fail(["Lig tutarsız: bitti %s, maç %d, eşleşme %d, gol %d / golcü %d" % [lg.done, games, pairs.size(), gl, sc_total]])
		return
	print("LEAGUE OK: şampiyon %s %d puan, toplam gol %d, gol kralı %s" % [Teams.get_team(tbl[0].team).name, tbl[0].p, gl, Competition.top_scorers(lg, 1)])
	var cp := Competition.cup_new(5)
	Competition.cup_finish(cp)
	var sizes := []
	for rr in cp.results:
		sizes.append((rr as Array).size())
		for e: Dictionary in rr:
			if e.score[0] == e.score[1] and (e.pens.size() != 2 or e.pens[0] == e.pens[1]):
				_fail(["Kupada beraberlik penaltısız kaldı"])
				return
	if not cp.done or sizes != [8, 4, 2, 1] or int(cp.champion) < 0:
		_fail(["Kupa tamamlanmadı: %s %s" % [cp.done, sizes]])
		return
	print("CUP LOGIC OK: şampiyon %s" % Teams.get_team(cp.champion).name)
	# Maç sonu lig kaydı (kullanıcının maçı)
	gs.demo = false
	gs.league = Competition.league_new(0)
	gs.comp = "league"
	var ug := Competition.league_user_game(gs.league)
	var side := 0 if ug.home == 0 else 1
	var fake := {"score": [2, 1] if side == 0 else [1, 2], "scorers": [{"team": side, "name": "Test Golcü"}], "winner": side, "pens": []}
	gs.on_match_finished(fake, side)
	if int(gs.league.week) != 1 or gs.comp != "" or gs.menu_return != "league" or int(gs.league.scorers.get("0|Test Golcü", 0)) != 1:
		_fail(["Lig maçı sonucu işlenmedi (hafta %d)" % int(gs.league.week)])
		return
	gs.menu_return = ""
	gs.league = {}
	gs.cup = {}
	gs.demo = true
	print("CAREER RESULT OK")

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
	await process_frame
	paused = false
	# Yalnız penaltı modu: tanıtımdan sonra doğrudan seri
	gs.match_kind = "penalties"
	var pm: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(pm)
	var pf := 0
	var pstates := {}
	while pm.state != "fulltime" and pf < 60 * 240:
		await physics_frame
		pf += 1
		pstates[pm.state] = true
	var pres: Dictionary = gs.last_result
	print("PENALTY MODE: %d kare, durumlar %s, penaltılar %s" % [pf, pstates.keys(), pres.get("pens")])
	if pm.state != "fulltime" or pstates.has("play") == false or pres.score != [0, 0] or (pres.pens as Array).size() != 2:
		_fail(["Penaltı modu tamamlanmadı (durum %s)" % pm.state])
		return
	pm.queue_free()
	gs.match_kind = "friendly"
	await process_frame
	paused = false
	# Deplasmanda kullanıcı (lig maçı): insan takımı 1
	gs.demo = false
	gs.human_side = 1
	var aw: Node = (load("res://scenes/Match.tscn") as PackedScene).instantiate()
	root.add_child(aw)
	for i in 5:
		await physics_frame
	if aw.human_team != 1 or aw.controlled == null or aw.controlled.team != 1:
		_fail(["Deplasman takımı kullanıcıya verilmedi"])
		return
	print("AWAY HUMAN OK: %s" % aw.controlled.pname)
	aw.queue_free()
	gs.human_side = 0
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
	# Kol düzeni: A pas, X şut, B orta, Y ara pas
	for pair in [["pass_ball", JOY_BUTTON_A], ["shoot", JOY_BUTTON_X], ["lob", JOY_BUTTON_B], ["through_ball", JOY_BUTTON_Y]]:
		var found := false
		for ev in InputMap.action_get_events(pair[0]):
			if ev is InputEventJoypadButton and ev.button_index == pair[1]:
				found = true
		if not found:
			_fail(["Kol düzeni yanlış: %s" % pair[0]])
			return
	print("PAD LAYOUT OK")
	# A + X: tam güç baskı — rakip top sahibine koşar
	var opp = null
	for q in h.teams[1 - h.human_team]:
		if q.role == "MID":
			opp = q
			break
	var me = h.controlled
	h.holder = opp
	opp.position = me.position + Vector3(9.0, 0, 0)
	opp.vel = Vector3.ZERO
	var d0: float = h.dist2d(me.position, opp.position)
	_pad_button(JOY_BUTTON_A, true)
	_pad_button(JOY_BUTTON_X, true)
	var fp_seen := false
	for i in 30:
		await physics_frame
		fp_seen = fp_seen or h.full_press
	_pad_button(JOY_BUTTON_A, false)
	_pad_button(JOY_BUTTON_X, false)
	var me2 = h.controlled
	var closed: float = d0 - (h.dist2d(me2.position, h.holder.position) if h.holder != null else 0.0)
	if not fp_seen or (h.holder != null and h.holder.team != h.human_team and closed < 2.0) or me2.anim == "slide":
		_fail(["A+X tam güç baskı çalışmadı (baskı %s, yaklaşma %.1f m, anim %s)" % [fp_seen, closed, me2.anim]])
		return
	print("FULL PRESS OK: %.1f m" % closed)
	# X tek başına: kayarak müdahale
	for i in 80:
		await physics_frame
	for i in 600:
		if h.state == "play" and h.controlled != null and h.controlled.role != "GK":
			break
		await physics_frame
	var opp2 = null
	for q in h.teams[1 - h.human_team]:
		if q.role == "MID":
			opp2 = q
	var me3 = h.controlled
	me3.tackle_cd = 0.0
	me3.stun = 0.0
	h.holder = opp2
	opp2.position = me3.position + me3.forward() * 3.0
	opp2.stun = 0.5
	h.switch_cd = 5.0          # otomatik oyuncu değişimi testi bozmasın
	_pad_button(JOY_BUTTON_X, true)
	var slid := false
	for i in 12:
		await physics_frame
		h.switch_cd = 5.0
		slid = slid or me3.anim == "slide"
	_pad_button(JOY_BUTTON_X, false)
	if not slid:
		print("SLIDE debug: state %s, ctrl same %s, cd %.2f" % [h.state, h.controlled == me3, me3.tackle_cd])
		_fail(["X ile kayarak müdahale yapılamadı (anim %s, busy %s)" % [me3.anim, me3.busy()]])
		return
	print("SLIDE X OK")
	for i in 90:
		await physics_frame
	# A+X faulsüz top kapma: arkadan bile denense faul çıkmaz
	var me4 = h.controlled
	var opp3 = null
	for q in h.teams[1 - h.human_team]:
		if q.role == "FWD":
			opp3 = q
	var f0: int = h.stats.fouls[h.human_team]
	var won := 0
	for k in 60:
		me4.tackle_cd = 0.0
		me4.stun = 0.0
		me4.anim = "run"
		h.holder = opp3
		opp3.position = me4.position + me4.forward() * 1.2
		opp3.facing = me4.facing        # sırtı dönük: normalde faul riski en yüksek
		h._try_tackle(me4, false, true)
		if h.holder != opp3:
			won += 1
	if h.stats.fouls[h.human_team] != f0:
		_fail(["A+X temiz müdahale faul yaptı"])
		return
	print("CLEAN TACKLE OK: %d/60 kazanıldı, faul yok" % won)
	# B (orta tuşu) savunmada: kaymadan müdahale (oyun akarken; duran top / taç sonrası beklenir)
	for i in 30:
		await physics_frame
	for i in 900:
		if h.state == "play" and h.controlled != null and h.controlled.role != "GK":
			break
		await physics_frame
	var me5 = h.controlled
	me5.tackle_cd = 0.0
	me5.stun = 0.0
	me5.anim = "run"
	h.switch_cd = 5.0
	h.holder = opp3
	opp3.position = me5.position + me5.forward() * 1.7
	opp3.facing = me5.facing                  # top rakibin ayağında, savunmacıdan uzak tarafta
	opp3.stun = 0.5                           # rakip YZ bu karelerde pas/şut atıp topu bırakmasın
	h.ball.position = opp3.position + me5.forward() * 0.45 + Vector3(0, 0.11, 0)
	h.ball.vel = Vector3.ZERO
	h.pass_target = null
	var kicked := false
	var slid2 := false
	_pad_button(JOY_BUTTON_B, true)
	for i in 6:
		await physics_frame
		h.switch_cd = 5.0
		kicked = kicked or me5.anim == "kick" or me5.tackle_cd > 0.0
		slid2 = slid2 or me5.anim == "slide"
	_pad_button(JOY_BUTTON_B, false)
	if not kicked or slid2:
		_fail(["B ile ayakta müdahale olmadı (anim %s, durum %s, kontrol aynı %s, top sahibi ben %s, top sahibi %s)" % [me5.anim, h.state, h.controlled == me5, h.holder == me5, h.holder.pname if h.holder else "yok"]])
		return
	print("STAND TACKLE B OK")
	for i in 60:
		await physics_frame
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
